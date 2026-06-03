# Meetily Companion

Automatically start/stop [Meetily](https://meetily.app) recordings when you join a meeting, then export transcripts and AI summaries to Markdown files — all without any manual steps.

Works with **Zoom**, **Google Meet** (Safari, Chrome, Arc, Firefox), and **Microsoft Teams**.

---

## What It Does

### Auto Recording
A background daemon polls every 10 seconds to check if you are in a meeting:

- **Zoom** — detects the `CptHost` process, which only runs during an active Zoom call
- **Google Meet** — checks the current tab URL and title in Safari, Chrome, Arc, and Firefox; skips the pre-join "Ready to join?" screen and only starts once you're inside the call
- **Microsoft Teams** — detects the Teams process and confirms an active call via audio device usage

When a meeting is detected, Meetily starts recording automatically. When the meeting ends, recording stops after a short grace period (default: 5 seconds). Focus is returned to your browser immediately — Meetily never covers your meeting window. Meeting duration is logged when recording stops.

A **watchdog** runs every 30 seconds to detect if the daemon has frozen and restarts it automatically, sending you a notification. The daemon logs a heartbeat every 20 seconds when idle so the watchdog can reliably tell the difference between a frozen and a healthy idle daemon.

### Auto Export
Two Python watchers run in parallel and poll every 15 seconds for completed recordings:

- **Transcript exporter** — converts Meetily's raw JSON transcript segments into a clean timestamped Markdown file (`transcript.md`)
- **Summary exporter** — reads Meetily's AI-generated summary from its SQLite database and exports it as a Markdown file (`summary.md`)

Both files are saved to `~/Documents/Meetily Exports/<date>/`.

---

## Files

| File | Purpose |
|------|---------|
| `meetily-autorecord.sh` | Main daemon — detects meetings and controls Meetily |
| `meetily-watchdog.sh` | Watchdog — restarts the daemon if it freezes |
| `meetily-test.sh` | Health check script |
| `meetily-export-transcript.py` | Exports timestamped transcripts to Markdown |
| `meetily-export-summary.py` | Exports AI summaries to Markdown |
| `com.meetily.autorecord.plist` | LaunchAgent for the auto-record daemon |
| `com.meetily.watchdog.plist` | LaunchAgent for the watchdog |
| `com.meetily.export.plist` | LaunchAgent for both export scripts |
| `CHANGELOG.md` | Full version history |

---

## Installation

### 1. Copy the scripts

```bash
cp meetily-autorecord.sh meetily-watchdog.sh meetily-test.sh ~/Library/Scripts/
cp meetily-export-transcript.py meetily-export-summary.py ~/Library/Scripts/Meetily/
chmod +x ~/Library/Scripts/meetily-autorecord.sh
chmod +x ~/Library/Scripts/meetily-watchdog.sh
chmod +x ~/Library/Scripts/meetily-test.sh
```

### 2. Edit the plists

Open each `.plist` file and replace `/Users/Gaurav_1` with your own home directory path (run `echo $HOME` to find it).

### 3. Install the LaunchAgents

```bash
cp com.meetily.autorecord.plist com.meetily.watchdog.plist com.meetily.export.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.meetily.autorecord.plist
launchctl load ~/Library/LaunchAgents/com.meetily.watchdog.plist
launchctl load ~/Library/LaunchAgents/com.meetily.export.plist
```

### 4. Grant permissions

macOS requires explicit permission for scripts to control other apps:

- **System Settings → Privacy & Security → Accessibility** — add your terminal/shell
- **System Settings → Privacy & Security → Automation** — allow your terminal to control Safari and System Events

---

## Output

After each meeting, two files appear in `~/Documents/Meetily Exports/<YYYY-MM-DD HH-MM>/`:

- `transcript.md` — full timestamped transcript
- `summary.md` — AI-generated summary from Meetily

---

## Configuration

Edit `meetily-autorecord.sh` to adjust:

```bash
POLL_INTERVAL=10    # How often to check for a meeting (seconds)
GRACE_SECONDS=5     # How long to wait after meeting ends before stopping (seconds)
```

Restart the daemon after any changes:

```bash
launchctl unload ~/Library/LaunchAgents/com.meetily.autorecord.plist
launchctl load ~/Library/LaunchAgents/com.meetily.autorecord.plist
```

---

## Health Check

Run at any time to verify the auto-record setup is healthy:

```bash
bash ~/Library/Scripts/meetily-test.sh
```

---

## Logs

| Log | Location |
|-----|----------|
| Auto-record daemon | `~/Library/Logs/meetily-autorecord.log` |
| Watchdog | `~/Library/Logs/meetily-watchdog.log` |
| Export scripts | `~/Library/Logs/meetily-export.log` |

---

## Requirements

- macOS
- [Meetily](https://meetily.app) installed and running as a menu bar app
- Python 3 (pre-installed on macOS)
- Safari, Chrome, Arc, or Firefox for Google Meet detection
