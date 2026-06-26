# English Lock Screen Input Source

Keeps the macOS locked-session password field on an English keyboard layout
while leaving Hebrew available after unlock.

The working fix is a small user-session watcher. It listens for macOS
lock/screensaver notifications and switches the current input source to Dvorak
when the screen locks.

## Current Setup

The installed LaunchAgent runs the compiled watcher from this directory:

```text
lockscreen-input-watcher --source com.apple.keylayout.Dvorak
```

It runs in the user GUI session as:

```text
local.lockscreen-input-watcher
```

Hebrew remains enabled in the normal unlocked session.

## Install Or Reinstall

```sh
./install-lockscreen-input-watcher.sh
```

The installer:

- builds `lockscreen-input-watcher` from the Swift source if needed
- validates the selected input source with a one-time switch
- writes `~/Library/LaunchAgents/local.lockscreen-input-watcher.plist`
- starts or restarts the LaunchAgent

Default source:

```text
com.apple.keylayout.Dvorak
```

To use a different source:

```sh
./lockscreen-input-watcher --list-sources
./install-lockscreen-input-watcher.sh --source INPUT_SOURCE_ID
```

## Manual Testing

List available input sources:

```sh
./lockscreen-input-watcher --list-sources
```

Switch once and exit:

```sh
./lockscreen-input-watcher --source com.apple.keylayout.Dvorak --once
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
