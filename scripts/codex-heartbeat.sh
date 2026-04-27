#!/bin/zsh
set -u

export PATH="/Applications/Codex.app/Contents/Resources:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

LOG_DIR="$HOME/Library/Logs"
STATE_DIR="$HOME/Library/Application Support/codex-heartbeat"
LOG_FILE="$LOG_DIR/codex-heartbeat.log"
STAMP_FILE="$STATE_DIR/last-success-date"
RAW_LOG_FILE="$STATE_DIR/last-run.raw.log"
LAST_MESSAGE_FILE="$STATE_DIR/last-message.txt"
CODEX="/Applications/Codex.app/Contents/Resources/codex"
PROMPT="${CODEX_HEARTBEAT_PROMPT:-Reply with exactly sayhi. Do not inspect files or run tools.}"
EXPECTED_REPLY="${CODEX_HEARTBEAT_EXPECTED_REPLY:-sayhi}"
MODEL="${CODEX_HEARTBEAT_MODEL:-gpt-5.4-mini}"
REASONING_EFFORT="${CODEX_HEARTBEAT_REASONING_EFFORT:-low}"
TIMEOUT_SECONDS="${CODEX_HEARTBEAT_TIMEOUT_SECONDS:-120}"

/bin/mkdir -p "$LOG_DIR" "$STATE_DIR"

today="$(/bin/date +%Y-%m-%d)"
now="$(/bin/date '+%Y-%m-%d %H:%M:%S %Z')"

if [[ -f "$STAMP_FILE" ]] && [[ "$(/bin/cat "$STAMP_FILE" 2>/dev/null)" == "$today" ]]; then
  /bin/echo "[$now] already succeeded today; skipping" >> "$LOG_FILE"
  exit 0
fi

if [[ ! -x "$CODEX" ]]; then
  CODEX="$(/usr/bin/command -v codex 2>/dev/null || true)"
fi

if [[ -z "$CODEX" || ! -x "$CODEX" ]]; then
  /bin/echo "[$now] codex executable not found" >> "$LOG_FILE"
  exit 127
fi

/bin/rm -f "$RAW_LOG_FILE" "$LAST_MESSAGE_FILE"
/bin/echo "[$now] starting codex heartbeat with $CODEX" >> "$LOG_FILE"
"$CODEX" exec \
  --ephemeral \
  --ignore-user-config \
  --ignore-rules \
  -m "$MODEL" \
  -c "model_reasoning_effort=\"$REASONING_EFFORT\"" \
  --skip-git-repo-check \
  --sandbox read-only \
  --cd "$HOME" \
  --output-last-message "$LAST_MESSAGE_FILE" \
  "$PROMPT" < /dev/null > "$RAW_LOG_FILE" 2>&1 &
codex_pid=$!
deadline=$((SECONDS + TIMEOUT_SECONDS))
exit_status=0

while /bin/kill -0 "$codex_pid" 2>/dev/null; do
  if (( SECONDS >= deadline )); then
    /bin/echo "[$(/bin/date '+%Y-%m-%d %H:%M:%S %Z')] codex heartbeat timed out after ${TIMEOUT_SECONDS}s" >> "$LOG_FILE"
    /bin/kill -TERM "$codex_pid" 2>/dev/null || true
    /bin/sleep 5
    /bin/kill -KILL "$codex_pid" 2>/dev/null || true
    exit_status=124
    break
  fi
  /bin/sleep 2
done

if [[ "$exit_status" -eq 0 ]]; then
  wait "$codex_pid"
  exit_status=$?
fi

finished="$(/bin/date '+%Y-%m-%d %H:%M:%S %Z')"
last_message="$(/usr/bin/sed -e 's/[[:space:]]*$//' "$LAST_MESSAGE_FILE" 2>/dev/null || true)"

if [[ "$last_message" == "$EXPECTED_REPLY" ]]; then
  /bin/echo "$today" > "$STAMP_FILE"
  /bin/echo "[$finished] codex heartbeat succeeded: $EXPECTED_REPLY" >> "$LOG_FILE"
  exit 0
else
  /bin/echo "[$finished] codex heartbeat failed with exit code $exit_status; last message: ${last_message:-<empty>}; raw log: $RAW_LOG_FILE" >> "$LOG_FILE"
fi

exit "$exit_status"
