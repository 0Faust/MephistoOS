#!/usr/bin/env python3
"""The game panel's numbers (services/GamePanel), a JSON line a second while the panel is open:

    game-stats.py [WINDOW_JSON]
    {"fps", "low", "cpu", "gpu", "hud": a game with our MangoHud socket runs, "pids": the game's}

fps, low: the average and the worst 1 % of the last 10 s, from MangoHud inside the game (the
launch line comes from game-tune.py frames). It is asked to write its log only meanwhile; the log
is ours and goes when the panel closes. Ends with its parent or when its stdin closes.
"""
from __future__ import annotations

import ctypes
import json
import os
import re
import select
import signal
import socket
import subprocess
import sys
import time
from collections import deque
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path

FRAMES = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "mephistoos" / "frames"
PREFIX = "mephisto-mh-"
SECONDS = 10


class Log:
    """a MangoHud CSV read as it grows: two lines on the system, the columns' names, the frames"""

    def __init__(self, path):
        self.path, self.pos, self.rest, self.column = path, 0, "", None

    def new(self) -> list[float]:
        try:
            with open(self.path, encoding="utf-8", errors="replace") as f:
                f.seek(self.pos)
                text = self.rest + f.read()
                self.pos = f.tell()
        except OSError:
            return []
        *lines, self.rest = text.split("\n")
        out = []
        for line in lines:
            cells = line.split(",")
            if "frametime" in cells:
                self.column = cells.index("frametime")
            elif self.column is not None and len(cells) > self.column:
                try:
                    ms = float(cells[self.column])
                except ValueError:
                    continue
                if 0 < ms < 60000:
                    out.append(ms)
        return out


class Recent:
    def __init__(self, seconds):
        self.seconds, self.parts = seconds, deque()

    def add(self, times, now):
        if times:
            self.parts.append((now, times))

    def at(self, now):
        while self.parts and now - self.parts[0][0] > self.seconds:
            self.parts.popleft()
        return [t for _, part in self.parts for t in part]


def summary(times: list[float]) -> dict:
    if not times:
        return {}
    worst = sorted(times, reverse=True)[:max(1, len(times) // 100)]
    return {"fps": round(1000 * len(times) / sum(times)), "low": round(1000 * len(worst) / sum(worst))}


def sockets(unix: str) -> list[str]:
    return sorted({m for m in re.findall(r" @(%s\d+)$" % PREFIX, unix, re.M)})


class Hud:
    """tells every MangoHud of ours to write; the newest log is the game's"""

    def __init__(self):
        self.links, self.log, self.recent, self.start = {}, None, Recent(SECONDS), time.time()

    def look(self):
        try:
            names = sockets(Path("/proc/net/unix").read_text())
        except OSError:
            names = []
        for name in set(self.links) - set(names):
            self.links.pop(name).close()
        for name in names:
            if name in self.links:
                continue
            s = socket.socket(socket.AF_UNIX)
            s.settimeout(0.5)
            try:
                s.connect("\0" + name)
                s.sendall(b":logging=1;")
                self.links[name] = s
            except OSError:
                s.close()
        logs = [f for f in FRAMES.glob("*.csv") if not f.name.endswith("_summary.csv")] if FRAMES.is_dir() else []
        newest = max(logs, key=lambda f: f.stat().st_mtime, default=None)
        if newest and (self.log is None or self.log.path != newest):
            self.log, self.recent = Log(newest), Recent(SECONDS)
        if self.log:
            self.recent.add(self.log.new(), time.monotonic())

    def read(self) -> dict:
        return {"hud": bool(self.links), **summary(self.recent.at(time.monotonic()))}

    def close(self):
        for s in self.links.values():
            try:
                s.sendall(b":logging=0;")
                s.close()
            except OSError:
                pass
        if self.links:
            time.sleep(0.3)
        clean()


def clean():
    if FRAMES.is_dir():
        for f in FRAMES.glob("*.csv"):
            f.unlink(missing_ok=True)


def hwmon(names) -> Path | None:
    for d in Path("/sys/class/hwmon").glob("hwmon*"):
        try:
            if (d / "name").read_text().strip() in names and (d / "temp1_input").exists():
                return d / "temp1_input"
        except OSError:
            pass
    return None


def degrees(path) -> int | None:
    try:
        return round(int(path.read_text()) / 1000) if path else None
    except (OSError, ValueError):
        return None


def nvidia_awake() -> bool:
    """a sleeping card is left asleep: asking it for its temperature would wake it"""
    for d in Path("/sys/bus/pci/devices").glob("*"):
        try:
            if (d / "vendor").read_text().strip() == "0x10de" and (d / "class").read_text().startswith("0x03"):
                return (d / "power/runtime_status").read_text().strip() != "suspended"
        except OSError:
            pass
    return False


def nvidia_temp() -> int | None:
    try:
        out = subprocess.run(["nvidia-smi", "--query-gpu=temperature.gpu", "--format=csv,noheader,nounits"],
                             capture_output=True, text=True, timeout=3).stdout.split()
        return int(out[0])
    except (OSError, subprocess.SubprocessError, ValueError, IndexError):
        return None


def game_pids(win: dict) -> list[int]:
    spec = spec_from_file_location("game_mode", Path(__file__).with_name("mephisto-game-mode.py"))
    gm = module_from_spec(spec)
    spec.loader.exec_module(gm)
    return sorted({p for root in gm.boost_pids(win) for p in gm.process_tree(root)} | set(gm.boost_pids(win)))


def main() -> int:
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    FRAMES.mkdir(parents=True, exist_ok=True)
    clean()
    pids = []
    if len(sys.argv) > 1:
        try:
            pids = game_pids(json.loads(sys.argv[1]))
        except Exception:  # noqa: BLE001 - the numbers come without them
            pids = []
    cpu, amd = hwmon(("coretemp", "k10temp", "zenpower")), hwmon(("amdgpu",))
    hud, turn, gpu = Hud(), 0, None
    try:
        while True:
            hud.look()
            if turn % 2 == 0:
                gpu = nvidia_temp() if nvidia_awake() else degrees(amd)
            print(json.dumps({"cpu": degrees(cpu), "gpu": gpu, "pids": pids, **hud.read()}), flush=True)
            turn += 1
            if select.select([sys.stdin], [], [], 1)[0] and not sys.stdin.buffer.read1(64):
                return 0
    except BrokenPipeError:
        return 0
    finally:
        hud.close()


if __name__ == "__main__":
    sys.exit(main())
