#!/bin/zsh
set -eu

LABEL="com.codex.heartbeat"
HEARTBEAT_HOUR="${CODEX_HEARTBEAT_HOUR:-7}"
HEARTBEAT_MINUTE="${CODEX_HEARTBEAT_MINUTE:-0}"
WAKE_TIME="${CODEX_HEARTBEAT_WAKE_TIME:-06:58:00}"
WEEKDAYS="${CODEX_HEARTBEAT_WEEKDAYS:-MTWRFSU}"
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
SCRIPT_SRC="$ROOT_DIR/scripts/codex-heartbeat.sh"
PLIST_TEMPLATE="$ROOT_DIR/launchd/com.codex.heartbeat.plist.template"
INSTALL_DIR="$HOME/.local/bin"
SCRIPT_DST="$INSTALL_DIR/codex-heartbeat.sh"
PLIST_DST="$HOME/Library/LaunchAgents/${LABEL}.plist"

if [[ "$(/usr/bin/uname -s)" != "Darwin" ]]; then
  /bin/echo "This installer only supports macOS."
  exit 1
fi

if [[ "$EUID" -eq 0 ]]; then
  /bin/echo "Do not run this installer with sudo. It must install a user LaunchAgent."
  exit 1
fi

if [[ ! -f "$SCRIPT_SRC" || ! -f "$PLIST_TEMPLATE" ]]; then
  /bin/echo "Installer files are missing. Run install.sh from the repository checkout."
  exit 1
fi

if [[ ! -x "/Applications/Codex.app/Contents/Resources/codex" ]] && ! /usr/bin/command -v codex >/dev/null 2>&1; then
  /bin/echo "Codex CLI was not found. Install and sign in to Codex before installing this LaunchAgent."
  exit 1
fi

if ! [[ "$HEARTBEAT_HOUR" =~ '^[0-9]+$' ]] || (( HEARTBEAT_HOUR < 0 || HEARTBEAT_HOUR > 23 )); then
  /bin/echo "CODEX_HEARTBEAT_HOUR must be an integer from 0 to 23."
  exit 1
fi

if ! [[ "$HEARTBEAT_MINUTE" =~ '^[0-9]+$' ]] || (( HEARTBEAT_MINUTE < 0 || HEARTBEAT_MINUTE > 59 )); then
  /bin/echo "CODEX_HEARTBEAT_MINUTE must be an integer from 0 to 59."
  exit 1
fi

/bin/mkdir -p "$INSTALL_DIR" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
/bin/cp "$SCRIPT_SRC" "$SCRIPT_DST"
/bin/chmod 700 "$SCRIPT_DST"

/usr/bin/sed \
  -e "s#__SCRIPT_PATH__#$SCRIPT_DST#g" \
  -e "s#__HOME__#$HOME#g" \
  "$PLIST_TEMPLATE" > "$PLIST_DST"

/usr/bin/plutil -replace StartCalendarInterval.Hour -integer "$HEARTBEAT_HOUR" "$PLIST_DST"
/usr/bin/plutil -replace StartCalendarInterval.Minute -integer "$HEARTBEAT_MINUTE" "$PLIST_DST"
/usr/bin/plutil -lint "$PLIST_DST" >/dev/null

if /bin/launchctl print "gui/$(/usr/bin/id -u)/$LABEL" >/dev/null 2>&1; then
  /bin/launchctl bootout "gui/$(/usr/bin/id -u)" "$PLIST_DST" >/dev/null 2>&1 || true
fi

/bin/launchctl bootstrap "gui/$(/usr/bin/id -u)" "$PLIST_DST"

/bin/echo "Installed $LABEL."
/bin/echo "Heartbeat runs daily at local time $(/usr/bin/printf '%02d:%02d' "$HEARTBEAT_HOUR" "$HEARTBEAT_MINUTE")."
/bin/echo ""
/bin/echo "To let macOS wake before the heartbeat, run this command yourself:"
/bin/echo "  sudo pmset repeat wakeorpoweron $WEEKDAYS $WAKE_TIME"
/bin/echo ""
/bin/echo "Manual test:"
/bin/echo "  launchctl kickstart -k gui\\$(id -u)/$LABEL"
/bin/echo "  tail -n 20 ~/Library/Logs/codex-heartbeat.log"
