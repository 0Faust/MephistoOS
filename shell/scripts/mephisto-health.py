#!/usr/bin/env python3
"""On-demand system health snapshot (Umbriel/Voxtype/PipeWire, sched_ext, Top-5 RAM processes)."""
from __future__ import annotations

import json
import pathlib
import subprocess


def is_up(unit: str) -> bool:
    return subprocess.run(["systemctl", "--user", "is-active", "--quiet", unit], check=False).returncode == 0


def has_proc(name: str) -> bool:
    return subprocess.run(["pgrep", "-x", name], stdout=subprocess.DEVNULL, check=False).returncode == 0


def main() -> int:
    svcs = [
        ("Umbriel", has_proc("umbriel")),
        ("Voxtype", is_up("voxtype.service")),
        ("PipeWire", is_up("pipewire.service")),
    ]
    scx_path = pathlib.Path("/sys/kernel/sched_ext/state")
    scx_state = scx_path.read_text(encoding="utf-8").strip() if scx_path.exists() else "unsupported"
    scx_ops = ""
    try:
        scx_ops = subprocess.check_output(["scxctl", "get"], text=True, stderr=subprocess.DEVNULL, timeout=2).strip()
    except Exception:
        pass

    ps_lines = subprocess.check_output(["ps", "-eo", "pid,rss,pcpu,comm", "--sort=-rss"], text=True).splitlines()[1:6]
    procs = []
    for ln in ps_lines:
        parts = ln.split(None, 3)
        if len(parts) == 4:
            procs.append({
                "pid": int(parts[0]),
                "mb": round(int(parts[1]) / 1024),
                "cpu": parts[2],
                "name": parts[3],
            })

    print(json.dumps({
        "svcs": "  ·  ".join(f"{k}: {'ON' if v else 'SLEEP'}" for k, v in svcs),
        "scx": scx_ops or f"sched_ext: {scx_state}",
        "procs": procs,
    }))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
