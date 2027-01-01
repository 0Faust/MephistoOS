#!/usr/bin/env python3
"""MephistoOS's own log history: only the last five logs of a session part are kept, so each
finished day goes into one compressed file:

  ~/.local/state/mephistoos/logs/YYYY-MM-DD.log.zst   (.log.gz without zstd)

  log-archive.py [--days-back 3]     the finished days not kept yet; quiet, idempotent, run by the shell daily
Files are only added; nothing is ever removed here.
"""
import argparse
import datetime
import gzip
import os
import shutil
import subprocess
from pathlib import Path

STATE = Path(os.environ.get("MEPHISTO_STATE_DIR") or (Path.home() / ".local/state/mephistoos")) / "logs"
LOGS = ("session", "compositor", "adapter", "shell")


def day_log(day):
    """the session's own logs last written that day (session/supervise.sh keeps five old ones)"""
    parts = []
    for name in LOGS:
        for path in sorted(STATE.parent.glob(name + ".log*"), key=lambda p: p.stat().st_mtime):
            if datetime.date.fromtimestamp(path.stat().st_mtime) == day:
                parts.append(f"==> {path.name} <==\n" + path.read_text(errors="replace"))
    return "\n".join(parts)


def keep(day, text):
    STATE.mkdir(parents=True, exist_ok=True)
    if shutil.which("zstd"):
        dest = STATE / (day.isoformat() + ".log.zst")
        tmp = dest.with_suffix(".tmp")
        subprocess.run(["zstd", "-q", "-19", "-o", str(tmp), "-"], input=text.encode(), check=True)
    else:
        dest = STATE / (day.isoformat() + ".log.gz")
        tmp = dest.with_suffix(".tmp")
        with gzip.open(tmp, "wt") as f:
            f.write(text)
    os.replace(tmp, dest)
    return dest


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--days-back", type=int, default=3)
    a = ap.parse_args()
    today = datetime.date.today()
    for n in range(a.days_back, 0, -1):
        day = today - datetime.timedelta(days=n)
        if any((STATE / (day.isoformat() + ext)).exists() for ext in (".log.zst", ".log.gz")):
            continue
        text = day_log(day)
        if text:
            print(keep(day, text))


if __name__ == "__main__":
    main()
