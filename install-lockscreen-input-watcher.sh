#!/bin/zsh
set -euo pipefail

readonly LABEL="local.lockscreen-input-watcher"
source_id=""

die() {
  print -u2 -- "error: $*"
  exit 1
}

usage() {
  cat <<'EOF'
Usage:
  ./install-lockscreen-input-watcher.sh --source INPUT_SOURCE_ID

Use ./lockscreen-input-watcher --list-sources to list available source IDs.
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --source)
      (( $# >= 2 )) || die "--source requires a value"
      source_id="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "unknown option: $1"
      ;;
  esac
done

repo_dir="${0:A:h}"
swift_file="$repo_dir/lockscreen-input-watcher.swift"
binary="$repo_dir/lockscreen-input-watcher"
launch_agents_dir="$HOME/Library/LaunchAgents"
plist="$launch_agents_dir/$LABEL.plist"
log_dir="$HOME/Library/Logs"
uid="$(/usr/bin/id -u)"

[[ -f "$swift_file" ]] || die "missing $swift_file"

if [[ ! -x "$binary" || "$swift_file" -nt "$binary" ]]; then
  /bin/mkdir -p "$repo_dir/.module-cache"
  /usr/bin/swiftc -module-cache-path "$repo_dir/.module-cache" "$swift_file" -o "$binary"
fi

if [[ -z "$source_id" ]]; then
  print -u2 -- "Available input sources:"
  "$binary" --list-sources >&2 || true
  die "choose one and rerun with --source INPUT_SOURCE_ID"
fi

"$binary" --source "$source_id" --once >/dev/null

/bin/mkdir -p "$launch_agents_dir" "$log_dir"

/bin/cat > "$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$binary</string>
    <string>--source</string>
    <string>$source_id</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>OS_ACTIVITY_MODE</key>
    <string>disable</string>
  </dict>
  <key>KeepAlive</key>
  <true/>
  <key>RunAtLoad</key>
  <true/>
  <key>LimitLoadToSessionType</key>
  <string>Aqua</string>
  <key>StandardErrorPath</key>
  <string>$log_dir/$LABEL.err.log</string>
</dict>
</plist>
EOF

/bin/chmod 0644 "$plist"
/usr/bin/plutil -lint "$plist" >/dev/null

/bin/launchctl bootout "gui/$uid" "$plist" >/dev/null 2>&1 || true
/bin/launchctl bootstrap "gui/$uid" "$plist"
/bin/launchctl enable "gui/$uid/$LABEL"
/bin/launchctl kickstart -k "gui/$uid/$LABEL"

print -- "Installed and started $LABEL"
print -- "LaunchAgent: $plist"
print -- "Error log: $log_dir/$LABEL.err.log"
