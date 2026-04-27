#!/bin/zsh
set -eu

LABEL="com.codex.heartbeat"
SCRIPT_DST="$HOME/.local/bin/codex-heartbeat.sh"
PLIST_DST="$HOME/Library/LaunchAgents/${LABEL}.plist"
STATE_DIR="$HOME/Library/Application Support/codex-heartbeat"

if [[ "$(/usr/bin/uname -s)" != "Darwin" ]]; then
  /bin/echo "This uninstaller only supports macOS."
  exit 1
fi

if [[ "$EUID" -eq 0 ]]; then
  /bin/echo "Do not run this uninstaller with sudo."
  exit 1
fi

if /bin/launchctl print "gui/$(/usr/bin/id -u)/$LABEL" >/dev/null 2>&1; then
  /bin/launchctl bootout "gui/$(/usr/bin/id -u)" "$PLIST_DST" >/dev/null 2>&1 || true
fi

/bin/rm -f "$PLIST_DST" "$SCRIPT_DST"

/bin/echo "Removed $LABEL LaunchAgent and script."
/bin/echo ""
/bin/echo "This did not remove logs or state:"
/bin/echo "  ~/Library/Logs/codex-heartbeat.log"
/bin/echo "  $STATE_DIR"
/bin/echo ""
/bin/echo "If you configured a repeating wake event for this tool, review current power events:"
/bin/echo "  pmset -g sched"
/bin/echo ""
/bin/echo "To clear all repeating power events, macOS provides:"
/bin/echo "  sudo pmset repeat cancel"
/bin/echo "Only run that if you are sure you do not need other repeating power events."
