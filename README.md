# Meetily Companion

Automatically start and stop [Meetily](https://meetily.app) recordings whenever you join a meeting — no manual clicks required.

Works with **Zoom**, **Google Meet** (Safari, Chrome, Arc, Firefox), and **Microsoft Teams**.

---

## How It Works

A background daemon polls every 10 seconds to check if you are in a meeting:

- **Zoom** — detects the `CptHost` process, which only runs during an active Zoom call
- **Google Meet** — checks the current tab URL in Safari, Chrome, Arc, and Firefox for `meet.google.com`
- **Microsoft Teams** — detects the Teams process and confirms an active call via audio device usage

When a meeting is detected, Meetily starts recording automatically. When the meeting ends, recording stops after a short grace period (default: 5 seconds).

A **watchdog** runs every 60 seconds to detect if the daemon has frozen and restarts it automatically.

---

## Files

| File | Purpose |
|------|---------|
| `meetily-autorecord.sh` | Main daemon — detects meetings and controls Meetily |
| `meetily-watchdog.sh` | Watchdog — restarts the daemon if it freezes |
| `meetily-test.sh` | Health check script |
| `com.meetily.autorecord.plist` | LaunchAgent for the daemon |
| `com.meetily.watchdog.plist` | LaunchAgent for the watchdog |

---

## Installation

### 1. Copy the scripts

```bash
cp meetily-autorecord.sh ~/Library/Scripts/
cp meetily-watchdog.sh ~/Library/Scripts/
cp meetily-test.sh ~/Library/Scripts/
chmod +x ~/Library/Scripts/meetily-autorecord.sh
chmod +x ~/Library/Scripts/meetily-watchdog.sh
chmod +x ~/Library/Scripts/meetily-test.sh
```

### 2. Edit the plists

Open `com.meetily.autorecord.plist` and `com.meetily.watchdog.plist` and replace `/Users/Gaurav_1` with your own home directory path.

### 3. Install the LaunchAgents

```bash
cp com.meetily.autorecord.plist ~/Library/LaunchAgents/
cp com.meetily.watchdog.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.meetily.autorecord.plist
launchctl load ~/Library/LaunchAgents/com.meetily.watchdog.plist
```

### 4. Grant permissions

macOS requires explicit permission for the daemon to control Meetily via Accessibility:

- Open **System Settings → Privacy & Security → Accessibility**
- Add and enable **Meetily**
- Open **System Settings → Privacy & Security → Automation**
- Ensure your shell/terminal can control **Safari** and **System Events**

---

## Configuration

Edit `meetily-autorecord.sh` to adjust these values at the top:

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

Run at any time to verify everything is working:

```bash
bash ~/Library/Scripts/meetily-test.sh
```

This checks that both LaunchAgents are loaded, the daemon log is fresh, Meetily's menu item names are correct, and Safari detection is working.

---

## Logs

| Log | Location |
|-----|----------|
| Daemon | `~/Library/Logs/meetily-autorecord.log` |
| Watchdog | `~/Library/Logs/meetily-watchdog.log` |

---

## Requirements

- macOS
- [Meetily](https://meetily.app) installed and running as a menu bar app
- Safari, Chrome, Arc, or Firefox for Google Meet detection
- Zoom, or Microsoft Teams for those respective platforms
