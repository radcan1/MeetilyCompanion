#!/usr/bin/env python3
"""
Watches ~/Movies/meetily-recordings for completed meetings and exports
AI summaries (from Meetily's SQLite DB) to ~/Documents/Meetily Summaries/.
"""

import json
import sqlite3
import subprocess
import time
from datetime import datetime
from pathlib import Path

RECORDINGS_DIR = Path.home() / "Movies" / "meetily-recordings"
EXPORTS_DIR = Path.home() / "Documents" / "Meetily Exports"
DB_PATH = Path.home() / "Library" / "Application Support" / "com.meetily.ai" / "meeting_minutes.sqlite"
POLL_INTERVAL = 15
MARKER = ".summary-exported"

def log(msg):
    print(f"{datetime.now().strftime('%Y-%m-%d %H:%M:%S')} {msg}", flush=True)

def notify(msg):
    subprocess.run(["osascript", "-e",
        f'display notification "{msg}" with title "Meetily Summary"'], capture_output=True)

def fetch_summary(meeting_id: str, meeting_dir_name: str) -> str:
    if not DB_PATH.exists():
        return ""
    try:
        con = sqlite3.connect(f"file:{DB_PATH}?mode=ro", uri=True)

        # Try by exact meeting ID first
        if meeting_id:
            rows = con.execute(
                "SELECT result FROM summary_processes "
                "WHERE meeting_id = ? AND status = 'completed' "
                "ORDER BY created_at DESC LIMIT 1",
                (meeting_id,)
            ).fetchall()
            if rows and rows[0][0]:
                con.close()
                return json.loads(rows[0][0]).get("markdown", "")

        # Fallback: match by folder path
        rows = con.execute(
            "SELECT sp.result FROM summary_processes sp "
            "JOIN meetings m ON sp.meeting_id = m.id "
            "WHERE sp.status = 'completed' "
            "AND m.folder_path LIKE ? "
            "ORDER BY sp.created_at DESC LIMIT 1",
            (f"%{meeting_dir_name}%",)
        ).fetchall()
        con.close()
        if rows and rows[0][0]:
            return json.loads(rows[0][0]).get("markdown", "")
    except Exception as e:
        log(f"DB read error: {e}")
    return ""

def export_meeting(meeting_dir: Path):
    metadata_path = meeting_dir / "metadata.json"
    marker_path = meeting_dir / MARKER

    if marker_path.exists():
        return
    if not metadata_path.exists():
        return

    metadata = json.loads(metadata_path.read_text())
    if metadata.get("status") != "completed":
        return

    meeting_name = metadata.get("meeting_name", meeting_dir.name)
    created_at = metadata.get("created_at", "")
    duration_s = metadata.get("duration_seconds") or 0
    duration_str = f"{int(duration_s // 60)}m {int(duration_s % 60)}s"
    meeting_id = metadata.get("meeting_id", "")

    summary = fetch_summary(meeting_id, meeting_dir.name)
    if not summary:
        # Summary not ready yet — don't mark as exported, try again next poll
        log(f"Summary not yet available for {meeting_dir.name}, will retry")
        return

    lines = [
        f"# {meeting_name}",
        f"",
        f"**Date:** {created_at}  ",
        f"**Duration:** {duration_str}",
        f"",
        summary,
    ]

    try:
        dt = datetime.fromisoformat(created_at)
        folder_name = dt.astimezone().strftime("%Y-%m-%d %H-%M")
    except Exception:
        folder_name = meeting_dir.name

    out_dir = EXPORTS_DIR / folder_name
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "summary.md"

    out_path.write_text("\n".join(lines))
    marker_path.touch()
    log(f"Exported AI summary → {folder_name}/summary.md")
    notify(f"Summary ready: {folder_name}")

def main():
    log(f"Meetily summary watcher started (polling every {POLL_INTERVAL}s)")
    EXPORTS_DIR.mkdir(parents=True, exist_ok=True)
    for meeting_dir in sorted(RECORDINGS_DIR.iterdir()):
        if meeting_dir.is_dir():
            export_meeting(meeting_dir)
    while True:
        time.sleep(POLL_INTERVAL)
        for meeting_dir in sorted(RECORDINGS_DIR.iterdir()):
            if meeting_dir.is_dir():
                export_meeting(meeting_dir)

if __name__ == "__main__":
    main()
