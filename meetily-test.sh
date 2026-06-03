#!/bin/bash
# Meetily auto-record test: verifies the full setup is healthy.

pass() { echo "  PASS: $*"; }
fail() { echo "  FAIL: $*"; FAILED=true; }
FAILED=false

run_osascript() {
    local secs=$1 script=$2
    osascript "$script" 2>/dev/null &
    local pid=$!
    ( sleep "$secs" && kill "$pid" 2>/dev/null ) &
    local killer=$!
    wait "$pid" 2>/dev/null
    local rc=$?
    kill "$killer" 2>/dev/null
    wait "$killer" 2>/dev/null
    return $rc
}

echo "=== Meetily Auto-Record Test ==="
echo ""

# 1. Daemon running
echo "[1] Daemon running"
if launchctl list | grep -q "com.meetily.autorecord"; then
    pass "com.meetily.autorecord is loaded"
else
    fail "com.meetily.autorecord is NOT loaded"
    echo "       Fix: launchctl load ~/Library/LaunchAgents/com.meetily.autorecord.plist"
fi

# 2. Watchdog running
echo "[2] Watchdog running"
if launchctl list | grep -q "com.meetily.watchdog"; then
    pass "com.meetily.watchdog is loaded"
else
    fail "com.meetily.watchdog is NOT loaded"
    echo "       Fix: launchctl load ~/Library/LaunchAgents/com.meetily.watchdog.plist"
fi

# 3. Log freshness
echo "[3] Daemon log freshness"
LOG=/Users/Gaurav_1/Library/Logs/meetily-autorecord.log
if [ -f "$LOG" ]; then
    age=$(( $(date +%s) - $(stat -f %m "$LOG") ))
    if [ "$age" -lt 120 ]; then
        pass "Log written ${age}s ago — daemon is alive"
    else
        fail "Log is ${age}s stale — daemon may be frozen (watchdog will restart it within 60s)"
    fi
else
    fail "Log file not found: $LOG"
fi

# 4. Menu items from startup log
echo "[4] Meetily menu item names (from daemon log)"
menu_line=$(grep "Meetily menu items:" "$LOG" 2>/dev/null | tail -1)
if [ -z "$menu_line" ]; then
    fail "No menu snapshot in log — restart the daemon with Meetily open to capture it"
else
    pass "Snapshot: $menu_line"
    # One of Start or Stop Recording must be present (depends on whether Meetily is recording)
    if echo "$menu_line" | grep -q "Start Recording"; then
        pass "'Start Recording' found (Meetily is idle)"
    elif echo "$menu_line" | grep -q "Stop Recording"; then
        pass "'Stop Recording' found (Meetily is recording)"
    else
        fail "Neither 'Start Recording' nor 'Stop Recording' in snapshot — menu names may have changed in a Meetily update"
    fi
    # Flag the old wrong name that previously caused silent failures
    echo "$menu_line" | grep -q "▶ Start Recording" && fail "Old '▶ Start Recording' name still in use — fix script" || true
fi

# 5. Warnings since last daemon start
echo "[5] Warnings since last daemon start"
last_start_line=$(grep -n "daemon started" "$LOG" 2>/dev/null | tail -1 | cut -d: -f1)
if [ -n "$last_start_line" ]; then
    warnings=$(awk -v start="$last_start_line" 'NR >= start && /WARNING/' "$LOG" 2>/dev/null | head -5)
else
    warnings=""
fi
if [ -z "$warnings" ]; then
    pass "No warnings since last daemon start"
else
    fail "Warnings since last start:"
    echo "$warnings" | sed 's/^/         /'
fi

# 6. Safari URL detection
echo "[6] Safari Google Meet detection"
if ! pgrep -x "Safari" > /dev/null 2>&1; then
    echo "  SKIP: Safari not running"
else
    tmp=$(mktemp /tmp/meetily-test-XXXXXX)
    cat > "$tmp" <<'OSASCRIPT'
tell application "Safari"
    if it is running then
        try
            repeat with w in windows
                set tabURL to URL of current tab of w
                if tabURL contains "meet.google.com" then
                    return tabURL
                end if
            end repeat
        end try
    end if
end tell
OSASCRIPT
    url=$(run_osascript 5 "$tmp")
    rm -f "$tmp"
    if [[ "$url" == *"meet.google.com"* ]]; then
        pass "Active Google Meet detected: $url"
    else
        pass "No active Google Meet in Safari (expected if not in a meeting)"
    fi
fi

# 7. Watchdog log
echo "[7] Watchdog activity"
WLOG=/Users/Gaurav_1/Library/Logs/meetily-watchdog.log
if [ -f "$WLOG" ]; then
    restarts=$(grep -c "Daemon restarted" "$WLOG" 2>/dev/null || echo 0)
    last=$(tail -1 "$WLOG")
    pass "Watchdog log exists — $restarts restart(s) recorded. Last: $last"
else
    echo "  INFO: Watchdog log not yet created (runs every 60s)"
fi

echo ""
if [ "$FAILED" = true ]; then
    echo "=== Result: FAILED — see items above ==="
    exit 1
else
    echo "=== Result: ALL PASSED ==="
fi
