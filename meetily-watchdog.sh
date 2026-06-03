#!/bin/bash
# Meetily watchdog: restarts the autorecord daemon if its log goes stale.

LOG=/Users/Gaurav_1/Library/Logs/meetily-autorecord.log
PLIST=~/Library/LaunchAgents/com.meetily.autorecord.plist
MAX_STALE=60   # seconds before we consider the daemon frozen

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [watchdog] $*" >> /Users/Gaurav_1/Library/Logs/meetily-watchdog.log
}

if [ ! -f "$LOG" ]; then
    log "Log file missing — nothing to watch yet"
    exit 0
fi

last_modified=$(stat -f %m "$LOG")
now=$(date +%s)
age=$((now - last_modified))

if [ "$age" -gt "$MAX_STALE" ]; then
    log "Log stale for ${age}s — restarting daemon"
    launchctl unload "$PLIST" 2>/dev/null
    sleep 1
    launchctl load "$PLIST"
    osascript -e 'display notification "Auto-record daemon was frozen and has been restarted." with title "Meetily Watchdog"'
    log "Daemon restarted"
fi
