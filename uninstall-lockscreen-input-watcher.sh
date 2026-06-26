#!/bin/zsh
set -euo pipefail

readonly LABEL="local.lockscreen-input-watcher"

plist="$HOME/Library/LaunchAgents/$LABEL.plist"
log_dir="$HOME/Library/Logs"
uid="$(/usr/bin/id -u)"

/bin/launchctl bootout "gui/$uid" "$plist" >/dev/null 2>&1 || true
/bin/rm -f "$plist"
/bin/rm -f "$log_dir/$LABEL.out.log" "$log_dir/$LABEL.err.log"

print -- "Uninstalled $LABEL"
