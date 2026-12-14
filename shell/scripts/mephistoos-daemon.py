#!/usr/bin/env python3
"""Unified lightweight background watcher daemon for MephistoOS.

Runs multiple tiny stdlib-only watchers (cam-watch, caps-watch, usb-watch,
waiting, screenshot-sort) as daemon threads inside a single Python interpreter
process instead of spawning 5 separate Python processes (~60-80 MB RSS saved).

Each worker's stdout lines are tagged and multiplexed as JSON lines:
  {"src": "<worker>", "line": "<text>"}
"""
from __future__ import annotations

import ctypes
import importlib.util
import json
import os
import signal
import sys
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent

WORKERS = {
    "cam": ("cam-watch.py", "main"),
    "caps": ("caps-watch.py", "main"),
    "usb": ("usb-watch.py", "main"),
    "waiting": ("waiting.py", "main"),
    "shots": ("screenshot-sort.py", "watch"),
}


class ThreadMuxWriter:
    """Thread-local line buffer that emits JSON-tagged lines to real stdout."""

    def __init__(self, real_out):
        self._real = real_out
        self._lock = threading.Lock()
        self._local = threading.local()

    def write(self, s: str) -> int:
        if not s:
            return 0
        buf = getattr(self._local, "buf", "") + s
        if "\n" not in buf:
            self._local.buf = buf
            return len(s)
        lines = buf.split("\n")
        self._local.buf = lines.pop()
        src = threading.current_thread().name
        with self._lock:
            for line in lines:
                payload = json.dumps({"src": src, "line": line}, ensure_ascii=False)
                self._real.write(payload + "\n")
            self._real.flush()
        return len(s)

    def flush(self) -> None:
        buf = getattr(self._local, "buf", "")
        if buf:
            self._local.buf = ""
            src = threading.current_thread().name
            with self._lock:
                payload = json.dumps({"src": src, "line": buf}, ensure_ascii=False)
                self._real.write(payload + "\n")
                self._real.flush()

    def isatty(self) -> bool:
        return False


def load_worker(name: str, filename: str, entry: str):
    path = HERE / filename
    spec = importlib.util.spec_from_file_location(f"angelos_worker_{name}", path)
    if not spec or not spec.loader:
        raise RuntimeError(f"cannot load {path}")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    fn = getattr(mod, entry, None)
    if not callable(fn):
        raise RuntimeError(f"{path} has no callable {entry}()")
    return fn


def run_worker(name: str, filename: str, entry: str) -> None:
    delay = 2.0
    while True:
        started = time.monotonic()
        try:
            fn = load_worker(name, filename, entry)
            fn()
        except SystemExit:
            pass
        except Exception as exc:
            print(f"error {exc}", file=sys.stderr, flush=True)
        elapsed = time.monotonic() - started
        delay = 2.0 if elapsed > 30.0 else min(60.0, delay * 2.0)
        time.sleep(delay)


def die_with_parent() -> None:
    try:
        ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGTERM)  # PR_SET_PDEATHSIG
    except (OSError, AttributeError):
        pass


def main(argv: list[str]) -> int:
    die_with_parent()
    names = [a for a in argv if a in WORKERS] or list(WORKERS.keys())
    real_out = sys.stdout
    sys.stdout = ThreadMuxWriter(real_out)

    threads = []
    for name in names:
        filename, entry = WORKERS[name]
        t = threading.Thread(target=run_worker, args=(name, filename, entry), name=name, daemon=True)
        t.start()
        threads.append(t)

    try:
        while any(t.is_alive() for t in threads):
            time.sleep(5.0)
    except (KeyboardInterrupt, SystemExit):
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
