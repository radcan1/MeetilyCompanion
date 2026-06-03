#!/usr/bin/env python3
"""
Watches ~/Movies/meetily-recordings for completed meetings and exports
full timestamped transcripts to ~/Documents/Meetily Exports/<date>/transcript.md.
"""

import json
import subprocess
import time
from datetime import datetime
from pathlib import Path

RECORDINGS_DIR = Path.home() / "Movies" / "meetily-recordings"
EXPORTS_DIR = Path.home() / "Documents" / "Meetily Exports"
POLL_INTERVAL = 15
MARKER = ".transcript-exported"

def log(msg):
    print(f"{datetime.now().strftime('%Y-%m-%d %H:%M:%S')} {msg}", flush=True)

def notify(msg):
    subprocess.run(["osascript", "-e",
        f'display notification "{msg}" with title "Meetily Transcript"'], capture_output=True)

def format_timestamp(display_time):
    parts = display_time.split(":")
    if len(parts) == 3:
        h, m, s = int(parts[0]), int(parts[1]), int(parts[2])
        return f"{h * 60 + m:02d}:{s:02d}"
    return display_time

def meeting_folder_name(created_at: str, fallback: str) -> str:
    try:
        dt = datetime.fromisoformat(created_at)
        return dt.astimezone().strftime("%Y-%m-%d %H-%M")
    except Exception:
        return fallback

def export_meeting(meeting_dir: Path):
    metadata_path = meeting_dir / "metadata.json"
    transcript_path = meeting_dir / "transcripts.json"
    marker_path = meeting_dir / MARKER

    if marker_path.exists():
        return
    if not metadata_path.exists() or not transcript_path.exists():
        return

    metadata = json.loads(metadata_path.read_text())
    if metadata.get("status") != "completed":
        return

    segments = json.loads(transcript_path.read_text())
    if isinstance(segments, dict):
        segments = segments.get("segments", segments.get("transcripts", []))
    if not segments:
        log(f"No segments in {meeting_dir.name}, skipping")
        return

    meeting_name = metadata.get("meeting_name", meeting_dir.name)
    created_at = metadata.get("created_at", "")
    duration_s = metadata.get("duration_seconds") or 0
    duration_str = f"{int(duration_s // 60)}m {int(duration_s % 60)}s"
    mic = metadata.get("devices", {}).get("microphone", "unknown")

    lines = [
        f"# {meeting_name}",
        f"",
        f"**Date:** {created_at}  ",
        f"**Duration:** {duration_str}  ",
        f"**Microphone:** {mic}  ",
        f"**Segments:** {len(segments)}",
        f"",
        f"## Transcript",
        f"",
    ]

    for seg in segments:
        ts = format_timestamp(seg.get("display_time", ""))
        text = seg.get("text", "").strip()
        if text:
            lines.append(f"**[{ts}]** {text}")
            lines.append("")

    folder_name = meeting_folder_name(created_at, meeting_dir.name)
    out_dir = EXPORTS_DIR / folder_name
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "transcript.md"

    out_path.write_text("\n".join(lines))
    marker_path.touch()
    log(f"Exported {len(segments)} segments → {folder_name}/transcript.md")
    notify(f"Transcript ready: {folder_name}")

def main():
    log(f"Meetily transcript watcher started (polling every {POLL_INTERVAL}s)")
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
