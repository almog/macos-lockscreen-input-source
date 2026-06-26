# Lock Screen Input Source Watcher

Keeps the macOS locked-session password field on a chosen keyboard input source.

This is useful when you normally use multiple input sources, but want the lock
screen to switch back to one specific source before you type your password.

## How It Works

`lockscreen-input-watcher` runs in your user GUI session. It listens for macOS
lock/screensaver notifications and selects the configured input source when the
screen locks.

It does not remove or disable any input sources. Your other languages and
layouts remain available after unlock.

## Choose An Input Source

List installed input sources:

```sh
./lockscreen-input-watcher --list-sources
```

Example output:

```text
Source Name    input.source.identifier
Another Source another.input.source.identifier
```

Install using the source ID from the second column:

```sh
./install-lockscreen-input-watcher.sh --source INPUT_SOURCE_ID
```

For the example list above, to use `Another Source`, the source ID is
`another.input.source.identifier`, so the install command would be:

```sh
./install-lockscreen-input-watcher.sh --source another.input.source.identifier
```

The installer:

- builds `lockscreen-input-watcher` from the Swift source if needed
- validates the selected input source with a one-time switch
- writes `~/Library/LaunchAgents/local.lockscreen-input-watcher.plist`
- starts or restarts the LaunchAgent

## Manual Testing

Switch once and exit:

```sh
./lockscreen-input-watcher --source INPUT_SOURCE_ID --once
```

`--once` is only for setup validation or manual testing. It selects the
requested input source immediately and exits. Normal LaunchAgent operation does
not use `--once`; it keeps the watcher running so it can react when the screen
locks.

## Check Status

```sh
launchctl print gui/$(id -u)/local.lockscreen-input-watcher
```

The agent is quiet during normal operation. It keeps only an error log path:

```text
~/Library/Logs/local.lockscreen-input-watcher.err.log
```

## Uninstall

```sh
./uninstall-lockscreen-input-watcher.sh
```

This stops the LaunchAgent, removes its plist, and deletes its logs.

## Notes

This targets the normal locked-session password screen. FileVault's pre-boot
unlock screen is separate and may behave differently.
