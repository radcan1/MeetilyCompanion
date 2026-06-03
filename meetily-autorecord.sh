#!/bin/bash
# Meetily auto-record: watches for Zoom, Teams, Google Meet and starts/stops Meetily accordingly.

POLL_INTERVAL=10       # seconds between checks
GRACE_SECONDS=5       # seconds to wait after meeting ends before stopping

in_meeting=false
grace_countdown=0      # counts down from GRACE_SECONDS when meeting ends

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*"
}

notify() {
    osascript -e "display notification \"$1\" with title \"Meetily\""
    afplay "/System/Library/Sounds/${2:-Tink}.aiff" --volume 10 &
}

# Run an osascript file with a hard timeout — kills the process if it doesn't finish in time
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

is_in_meeting() {
    # Zoom — CptHost only spawns when zoom.us has an active meeting
    if pgrep -x "CptHost" > /dev/null 2>&1; then
        return 0
    fi

    # Microsoft Teams
    if pgrep -x "MSTeams" > /dev/null 2>&1 || pgrep -x "Teams" > /dev/null 2>&1; then
        local teams_pid
        teams_pid=$(pgrep -x "MSTeams" 2>/dev/null || pgrep -x "Teams" 2>/dev/null | head -1)
        if [ -n "$teams_pid" ] && lsof -p "$teams_pid" 2>/dev/null | grep -q "AppleH"; then
            return 0
        fi
    fi

    # Google Meet in Safari
    if pgrep -x "Safari" > /dev/null 2>&1; then
        local tmp url
        tmp=$(mktemp /tmp/meetily-XXXXXX)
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
            return 0
        fi
    fi

    # Google Meet in Chromium-based browsers and Firefox
    for app in "Google Chrome" "Arc" "Firefox"; do
        if pgrep -x "$app" > /dev/null 2>&1; then
            local tmp url
            tmp=$(mktemp /tmp/meetily-XXXXXX)
            cat > "$tmp" <<OSASCRIPT
tell application "$app"
    if it is running then
        try
            repeat with w in windows
                repeat with t in tabs of w
                    if URL of t contains "meet.google.com" then
                        return URL of t
                    end if
                end repeat
            end repeat
        end try
    end if
end tell
OSASCRIPT
            url=$(run_osascript 5 "$tmp")
            rm -f "$tmp"
            if [[ "$url" == *"meet.google.com"* ]]; then
                return 0
            fi
        fi
    done

    return 1
}

meetily_menu_items() {
    local tmp
    tmp=$(mktemp /tmp/meetily-XXXXXX)
    cat > "$tmp" <<'OSASCRIPT'
tell application "System Events"
    tell process "meetily"
        set names to {}
        repeat with m in every menu item of menu 1 of menu bar item 1 of menu bar 2
            set end of names to name of m
        end repeat
        return names as text
    end tell
end tell
OSASCRIPT
    run_osascript 5 "$tmp"
    rm -f "$tmp"
}

meetily_is_recording() {
    meetily_menu_items | grep -q "Stop Recording"
}

meetily_click_menu_item() {
    local item_name="$1"
    local tmp
    tmp=$(mktemp /tmp/meetily-XXXXXX)
    cat > "$tmp" <<OSASCRIPT
tell application "System Events"
    tell process "meetily"
        click menu item "$item_name" of menu 1 of menu bar item 1 of menu bar 2
    end tell
end tell
OSASCRIPT
    run_osascript 5 "$tmp"
    rm -f "$tmp"
}

meetily_start() {
    if ! pgrep -x "meetily" > /dev/null 2>&1; then
        open -gj -a meetily   # -g: don't activate, -j: launch hidden
        sleep 3
    fi
    if meetily_is_recording; then
        log "Meetily already recording — skipping start"
    else
        meetily_click_menu_item "Start Recording"
        log "Recording started"
        notify "Recording started" "Tink"
        # Return focus to Safari so the Meet tab stays in front
        osascript -e 'tell application "Safari" to activate' 2>/dev/null &
    fi
}

meetily_stop() {
    if meetily_is_recording; then
        meetily_click_menu_item "⏹ Stop Recording"
        log "Recording stopped"
        notify "Recording stopped" "Pop"
    else
        log "Meetily not recording — skipping stop"
    fi
}

log "Meetily auto-record daemon started (grace period: ${GRACE_SECONDS}s)"

# Log current Meetily menu items on startup so menu renames are caught early
if pgrep -x "meetily" > /dev/null 2>&1; then
    menu_snapshot=$(meetily_menu_items)
    log "Meetily menu items: ${menu_snapshot}"
    # Only warn if neither Start nor Stop Recording is present (truly unexpected menu)
    if ! echo "$menu_snapshot" | grep -q "Start Recording" && ! echo "$menu_snapshot" | grep -q "Stop Recording"; then
        log "WARNING: Neither 'Start Recording' nor 'Stop Recording' found in menu — check Meetily version"
        notify "Meetily menu mismatch — check autorecord script" "Basso"
    fi
fi

while true; do
    if is_in_meeting; then
        grace_countdown=0
        if ! $in_meeting; then
            in_meeting=true
            log "Meeting detected — starting Meetily"
            meetily_start
        fi
    else
        if $in_meeting; then
            grace_countdown=$((grace_countdown + POLL_INTERVAL))
            log "No meeting detected — grace ${grace_countdown}/${GRACE_SECONDS}s"
            if [ "$grace_countdown" -ge "$GRACE_SECONDS" ]; then
                in_meeting=false
                grace_countdown=0
                log "Grace period elapsed — stopping Meetily"
                meetily_stop
            fi
        fi
    fi

    sleep "$POLL_INTERVAL"
done
