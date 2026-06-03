# Changelog

## [1.1.0] - 2026-06-03

### Added
- **Pre-join screen detection** — recording no longer starts while on the Google Meet "Ready to join?" waiting screen; only triggers once inside the active call (checks tab title to distinguish pre-join from in-call)
- **Meeting duration logging** — when a recording stops, the log now shows how long the meeting lasted (e.g. `Recording stopped (duration: 42m 17s)`)
- **Log rotation** — the daemon log automatically trims itself to the last 1000 lines when it exceeds 2000, preventing unbounded growth
- **Idle heartbeat** — daemon logs `Heartbeat — idle` every 20 seconds when no meeting is active, so the watchdog can reliably distinguish a frozen daemon from an idle one
- **Watchdog tightened** — stale threshold reduced from 60s to 30s, so a frozen daemon is detected and restarted faster

### Fixed
- Menu item names corrected: `Start Recording` (no symbol) and `⏹ Stop Recording` (with symbol) — the original script used wrong names causing silent click failures
- Safari osascript calls now use a hard background-process timeout (kill after 5s) instead of `perl alarm` which did not reliably survive `exec` on macOS
- Replaced `timeout` command (not available on macOS without Homebrew) with a native shell background-kill pattern throughout
- Fixed `mktemp` template: macOS requires X's at the end of the template string; `.applescript` extension after X's was causing `mkstemp` failures
- Removed Velja browser picker ghost registration that was intercepting Google Meet links and opening Zoom instead of Safari

### Changed
- Grace period reduced from 20s → 10s → 5s (configurable via `GRACE_SECONDS`)
- Meetily launched with `-gj` flags so it never steals focus when auto-starting
- Safari is re-activated immediately after recording starts, keeping the Meet tab in front
- Watchdog MAX_STALE reduced from 60s to 30s

---

## [1.0.0] - 2026-06-02

### Added
- `meetily-autorecord.sh` — background daemon that detects Zoom (`CptHost` process), Google Meet (Safari/Chrome/Arc/Firefox tab URL), and Microsoft Teams (process + audio device check), then starts and stops Meetily automatically
- `meetily-watchdog.sh` — companion watchdog that restarts the daemon if its log goes stale
- `meetily-test.sh` — health check script to verify the full setup
- `meetily-export-transcript.py` — watches `~/Movies/meetily-recordings` for completed meetings and exports timestamped transcripts to `~/Documents/Meetily Exports/<date>/transcript.md`
- `meetily-export-summary.py` — reads Meetily's AI summaries from its SQLite database and exports them to `~/Documents/Meetily Exports/<date>/summary.md`
- LaunchAgents for all three daemons (`com.meetily.autorecord.plist`, `com.meetily.watchdog.plist`, `com.meetily.export.plist`)
