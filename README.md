# Codex Heartbeat Wake

Wake a macOS machine before your day starts and send a tiny Codex CLI heartbeat.

This project installs a user `launchd` agent that runs once per day and asks Codex to reply with exactly `sayhi`. It is intended for a Mac that has already logged in to the current user session and can wake from sleep before the scheduled run.

## Requirements

- macOS.
- Codex Desktop or Codex CLI installed and signed in.
- The current macOS user has logged in at least once before the machine sleeps.
- Recommended physical state: plugged in, Wi-Fi available, locked screen is fine, lid closed is usually fine on a MacBook.

## Install

```bash
git clone https://github.com/akfc58/codex-heartbeat-wake.git
cd codex-heartbeat-wake
./install.sh
```

The installer creates:

```text
~/.local/bin/codex-heartbeat.sh
~/Library/LaunchAgents/com.codex.heartbeat.plist
```

Then configure macOS to wake two minutes before the heartbeat:

```bash
sudo pmset repeat wakeorpoweron MTWRFSU 06:58:00
```

`pmset` is a system power setting and requires an administrator password. The installer does not run `sudo` for you.

## Default Schedule

- `06:58` local time: macOS tries to wake or power on.
- `07:00` local time: `launchd` runs the heartbeat script.

Both `pmset repeat` and `launchd StartCalendarInterval` use the Mac's local timezone, not UTC.

## Manual Test

Trigger the LaunchAgent now:

```bash
launchctl kickstart -k gui/$(id -u)/com.codex.heartbeat
```

Check the result:

```bash
tail -n 20 ~/Library/Logs/codex-heartbeat.log
cat ~/Library/Application\ Support/codex-heartbeat/last-message.txt
cat ~/Library/Application\ Support/codex-heartbeat/last-success-date
```

If the heartbeat already succeeded today, the script skips:

```text
[2026-04-27 07:00:00 CST] already succeeded today; skipping
```

To force one more test on the same day:

```bash
rm ~/Library/Application\ Support/codex-heartbeat/last-success-date
launchctl kickstart -k gui/$(id -u)/com.codex.heartbeat
```

## Configuration

Set environment variables when running `install.sh`:

```bash
CODEX_HEARTBEAT_HOUR=7 CODEX_HEARTBEAT_MINUTE=0 ./install.sh
```

Set these environment variables in your shell or edit the installed script if you want to change runtime behavior:

```text
CODEX_HEARTBEAT_PROMPT
CODEX_HEARTBEAT_EXPECTED_REPLY
CODEX_HEARTBEAT_MODEL
CODEX_HEARTBEAT_REASONING_EFFORT
CODEX_HEARTBEAT_TIMEOUT_SECONDS
```

Defaults:

```text
Prompt: Reply with exactly sayhi. Do not inspect files or run tools.
Expected reply: sayhi
Model: gpt-5.4-mini
Reasoning effort: low
Timeout: 120 seconds
```

## Logs And State

Summary log:

```text
~/Library/Logs/codex-heartbeat.log
```

LaunchAgent stdout and stderr:

```text
~/Library/Logs/codex-heartbeat.launchd.log
~/Library/Logs/codex-heartbeat.launchd.err.log
```

State and latest raw Codex output:

```text
~/Library/Application Support/codex-heartbeat/last-success-date
~/Library/Application Support/codex-heartbeat/last-message.txt
~/Library/Application Support/codex-heartbeat/last-run.raw.log
```

Example summary log:

```text
[2026-04-27 07:00:01 CST] starting codex heartbeat with /Applications/Codex.app/Contents/Resources/codex
[2026-04-27 07:00:14 CST] codex heartbeat succeeded: sayhi
[2026-04-27 07:05:00 CST] already succeeded today; skipping
```

## Uninstall

```bash
./uninstall.sh
```

The uninstaller removes the LaunchAgent and installed script. It does not delete logs or state.

Review power events:

```bash
pmset -g sched
```

To clear repeating power events:

```bash
sudo pmset repeat cancel
```

Only run that if you are sure you do not need other repeating power events.

## Limitations

This cannot guarantee wake and network access in every physical state. It may fail if the Mac is shut down, out of battery, stuck before FileVault unlock, logged out of the user session, updating macOS, missing network connectivity, or no longer signed in to Codex.

`pmset repeat` also has limited repeating power-event support. Review `pmset -g sched` before changing power schedules on machines that already use repeating wake, sleep, startup, or shutdown events.

## Security

Do not publish local logs, Codex session files, tokens, cookies, API keys, authorization headers, or any file under:

```text
~/Library/Application Support/codex-heartbeat/
```

The heartbeat runs Codex with:

```text
--ephemeral
--ignore-user-config
--ignore-rules
--sandbox read-only
```

This keeps the heartbeat narrow and avoids loading project-specific instructions.
