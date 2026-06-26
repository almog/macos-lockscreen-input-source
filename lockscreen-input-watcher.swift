import Carbon
import Darwin
import Foundation

enum WatcherError: Error, CustomStringConvertible {
    case inputSourceNotFound(String)
    case missingValue(String)
    case missingSource
    case invalidArgument(String)

    var description: String {
        switch self {
        case .inputSourceNotFound(let query):
            return "input source not found: \(query)"
        case .missingValue(let option):
            return "\(option) requires a value"
        case .missingSource:
            return "--source is required unless --list-sources is used"
        case .invalidArgument(let argument):
            return "unknown argument: \(argument)"
        }
    }
}

struct InputSource {
    let tis: TISInputSource
    let id: String
    let name: String
}

func withStderrSuppressed<T>(_ work: () -> T) -> T {
    fflush(stderr)

    let originalStderr = dup(STDERR_FILENO)
    let devNull = open("/dev/null", O_WRONLY)

    guard originalStderr >= 0, devNull >= 0 else {
        if originalStderr >= 0 {
            close(originalStderr)
        }
        if devNull >= 0 {
            close(devNull)
        }
        return work()
    }

    dup2(devNull, STDERR_FILENO)
    close(devNull)

    let result = work()

    fflush(stderr)
    dup2(originalStderr, STDERR_FILENO)
    close(originalStderr)

    return result
}

final class LockInputWatcher {
    private let source: InputSource
    private let verbose: Bool
    private let notificationCenter = DistributedNotificationCenter.default()

    init(source: InputSource, verbose: Bool) {
        self.source = source
        self.verbose = verbose
    }

    func run() {
        selectSource(reason: "startup")

        let names = [
            "com.apple.screenIsLocked",
            "com.apple.screensaver.didstart",
            "com.apple.screensaver.didlaunch"
        ]

        for name in names {
            notificationCenter.addObserver(
                self,
                selector: #selector(handleNotification(_:)),
                name: NSNotification.Name(name),
                object: nil,
                suspensionBehavior: .deliverImmediately
            )
        }

        log("watching for lock notifications; selecting \(source.name) (\(source.id))")
        RunLoop.main.run()
    }

    @objc private func handleNotification(_ notification: Notification) {
        selectSourceBurst(reason: notification.name.rawValue)
    }

    private func selectSourceBurst(reason: String) {
        let delays: [TimeInterval] = [0.0, 0.2, 0.75, 1.5, 3.0]
        for delay in delays {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.selectSource(reason: reason)
            }
        }
    }

    private func selectSource(reason: String) {
        if selectInputSource(source) {
            log("selected \(source.name) for \(reason)")
        }
    }

    private func log(_ message: String) {
        if verbose {
            let timestamp = ISO8601DateFormatter().string(from: Date())
            print("[\(timestamp)] \(message)")
            fflush(stdout)
        }
    }
}

func propertyString(_ source: TISInputSource, _ key: CFString) -> String? {
    guard let pointer = TISGetInputSourceProperty(source, key) else {
        return nil
    }
    return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
}

func allKeyboardInputSources() -> [InputSource] {
    withStderrSuppressed {
        let properties = [
            kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource
        ] as CFDictionary

        guard let list = TISCreateInputSourceList(properties, false)?.takeRetainedValue() as? [TISInputSource] else {
            return []
        }

        return list.compactMap { source in
            guard let id = propertyString(source, kTISPropertyInputSourceID),
                  let name = propertyString(source, kTISPropertyLocalizedName) else {
                return nil
            }
            return InputSource(tis: source, id: id, name: name)
        }
    }
}

func findInputSource(query: String) throws -> InputSource {
    let sources = allKeyboardInputSources()

    if let source = sources.first(where: { $0.id == query }) {
        return source
    }

    if let source = sources.first(where: { $0.name == query }) {
        return source
    }

    if let source = sources.first(where: {
        $0.id.localizedCaseInsensitiveContains(query) ||
            $0.name.localizedCaseInsensitiveContains(query)
    }) {
        return source
    }

    throw WatcherError.inputSourceNotFound(query)
}

@discardableResult
func selectInputSource(_ source: InputSource) -> Bool {
    let status = withStderrSuppressed {
        TISSelectInputSource(source.tis)
    }
    if status != noErr {
        fputs("failed to select \(source.name): OSStatus \(status)\n", stderr)
        return false
    }
    return true
}

func printSources() {
    for source in allKeyboardInputSources().sorted(by: { $0.name < $1.name }) {
        print("\(source.name)\t\(source.id)")
    }
}

func usage() {
    print("""
    Usage:
      lockscreen-input-watcher --source SOURCE [--once] [--verbose]
      lockscreen-input-watcher --list-sources

    SOURCE may be an input-source ID, exact localized name, or substring.
    Use --list-sources to see installed source IDs.
    """)
}

func main() throws {
    var sourceQuery: String?
    var once = false
    var verbose = false

    var index = 1
    while index < CommandLine.arguments.count {
        let argument = CommandLine.arguments[index]

        switch argument {
        case "--source":
            guard index + 1 < CommandLine.arguments.count else {
                throw WatcherError.missingValue(argument)
            }
            sourceQuery = CommandLine.arguments[index + 1]
            index += 2
        case "--once":
            once = true
            index += 1
        case "--verbose":
            verbose = true
            index += 1
        case "--list-sources":
            printSources()
            return
        case "-h", "--help":
            usage()
            return
        default:
            throw WatcherError.invalidArgument(argument)
        }
    }

    guard let sourceQuery = sourceQuery, !sourceQuery.isEmpty else {
        throw WatcherError.missingSource
    }

    let source = try findInputSource(query: sourceQuery)
    let watcher = LockInputWatcher(source: source, verbose: verbose)

    if once {
        if !selectInputSource(source) {
            exit(1)
        }
    } else {
        watcher.run()
    }
}

do {
    try main()
} catch {
    fputs("error: \(error)\n", stderr)
    exit(1)
}
