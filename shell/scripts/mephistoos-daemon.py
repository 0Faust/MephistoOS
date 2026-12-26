#!/usr/bin/env python3
"""Unified lightweight background watcher daemon for MephistoOS.

Runs multiple lightweight Python watchers as daemon threads inside a single
Python interpreter process instead of spawning 10+ separate Python processes
(~120-160 MB RSS saved).

Stdout protocol (JSON lines):
  {"src": "<worker>", "line": "<text>"}
  {"src": "<worker>", "state": "started" | "stopped"}

Stdin protocol (JSON lines):
  {"cmd": "start", "worker": "<name>", "args": [...]}
  {"cmd": "stop", "worker": "<name>"}
  {"dst": "<worker>", "line": "<text>"}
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

# worker_name -> (filename, entry_fn, mode)
# mode:
#   "plain"      -> fn()
#   "stop_argv"  -> fn(argv=args, stop_event=stop_event)
#   "stdin_file" -> fn(args, stdin_file=r_file)
#   "stdin_fd"   -> fn(argv=args, stdin_fd=r_fd)
WORKERS = {
    "cam": ("cam-watch.py", "main", "plain"),
    "caps": ("caps-watch.py", "main", "plain"),
    "usb": ("usb-watch.py", "main", "plain"),
    "waiting": ("waiting.py", "main", "plain"),
    "shots": ("screenshot-sort.py", "watch", "plain"),
    "metatap": ("meta-tap.py", "main", "stop_argv"),
    "gestures": ("gesture-watch.py", "main", "stop_argv"),
    "focusboost": ("mephisto-game-mode.py", "focus_watch", "plain"),
    "peripherals": ("peripherals.py", "main", "stdin_file"),
    "gamma": ("gamma.py", "main", "stdin_fd"),
}

_MOD_LOCK = threading.Lock()
_MOD_CACHE: dict[str, object] = {}


class ThreadMuxWriter:
    """Thread-local line buffer that emits JSON-tagged lines to real stdout."""

    def __init__(self, real_out):
        self._real = real_out
        self._lock = threading.Lock()
        self._local = threading.local()

    def emit_json(self, obj: dict) -> None:
        payload = json.dumps(obj, ensure_ascii=False)
        with self._lock:
            self._real.write(payload + "\n")
            self._real.flush()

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
    with _MOD_LOCK:
        mod = _MOD_CACHE.get(name)
        if mod is None:
            path = HERE / filename
            spec = importlib.util.spec_from_file_location(f"mephisto_worker_{name}", path)
            if not spec or not spec.loader:
                raise RuntimeError(f"cannot load {path}")
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            _MOD_CACHE[name] = mod
    fn = getattr(mod, entry, None)
    if not callable(fn):
        raise RuntimeError(f"{filename} has no callable {entry}()")
    return fn


class WorkerHandle:
    """Manages one worker thread, its stop signal, and optional stdin pipe."""

    def __init__(self, name: str, args: list[str], writer: ThreadMuxWriter, auto_restart: bool = True):
        self.name = name
        self.args = list(args)
        self.writer = writer
        self.auto_restart = auto_restart
        self.stop_event = threading.Event()
        self.w_fd: int | None = None
        self._fd_lock = threading.Lock()
        self._pending: list[bytes] = []
        self.thread = threading.Thread(target=self._run, name=name, daemon=True)

    def start(self) -> None:
        self.thread.start()

    def send_line(self, line: str) -> None:
        data = (line if line.endswith("\n") else line + "\n").encode("utf-8")
        with self._fd_lock:
            if self.w_fd is None:
                self._pending.append(data)
                return
            try:
                os.write(self.w_fd, data)
            except OSError:
                pass

    def stop(self) -> None:
        self.stop_event.set()
        with self._fd_lock:
            if self.w_fd is not None:
                try:
                    os.close(self.w_fd)
                except OSError:
                    pass
                self.w_fd = None

    def _run(self) -> None:
        filename, entry, mode = WORKERS[self.name]
        delay = 2.0
        while not self.stop_event.is_set():
            started = time.monotonic()
            r_fd = None
            r_file = None
            try:
                fn = load_worker(self.name, filename, entry)
                if mode in ("stdin_file", "stdin_fd"):
                    r_fd, w_fd = os.pipe()
                    with self._fd_lock:
                        if self.stop_event.is_set():
                            os.close(r_fd)
                            os.close(w_fd)
                            break
                        self.w_fd = w_fd
                        for chunk in self._pending:
                            try:
                                os.write(w_fd, chunk)
                            except OSError:
                                pass
                        self._pending.clear()
                    self.writer.emit_json({"src": self.name, "state": "started"})
                    if mode == "stdin_file":
                        r_file = os.fdopen(r_fd, "r", encoding="utf-8", buffering=1)
                        r_fd = None  # owned by r_file
                        fn(self.args, stdin_file=r_file)
                    else:
                        fn(argv=self.args, stdin_fd=r_fd)
                elif mode == "stop_argv":
                    self.writer.emit_json({"src": self.name, "state": "started"})
                    fn(argv=self.args, stop_event=self.stop_event)
                else:
                    self.writer.emit_json({"src": self.name, "state": "started"})
                    fn()
            except SystemExit:
                pass
            except Exception as exc:
                print(f"[{self.name}] error {exc}", file=sys.stderr, flush=True)
            finally:
                if r_file is not None:
                    try:
                        r_file.close()
                    except OSError:
                        pass
                if r_fd is not None:
                    try:
                        os.close(r_fd)
                    except OSError:
                        pass
                with self._fd_lock:
                    if self.w_fd is not None:
                        try:
                            os.close(self.w_fd)
                        except OSError:
                            pass
                        self.w_fd = None
            if self.stop_event.is_set() or not self.auto_restart:
                break
            elapsed = time.monotonic() - started
            delay = 2.0 if elapsed > 30.0 else min(60.0, delay * 2.0)
            self.stop_event.wait(delay)
        self.writer.emit_json({"src": self.name, "state": "stopped"})


def die_with_parent() -> None:
    try:
        ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGTERM)  # PR_SET_PDEATHSIG
    except (OSError, AttributeError):
        pass


def main(argv: list[str]) -> int:
    die_with_parent()
    names = [a for a in argv if a in WORKERS] or ["cam", "caps", "usb", "waiting", "shots"]
    real_out = sys.stdout
    writer = ThreadMuxWriter(real_out)
    sys.stdout = writer

    handles: dict[str, WorkerHandle] = {}
    lock = threading.Lock()

    def start_worker(name: str, args: list[str]) -> None:
        if name not in WORKERS:
            return
        with lock:
            old = handles.pop(name, None)
            if old is not None:
                old.stop()
            h = WorkerHandle(name, args, writer)
            handles[name] = h
            h.start()

    def stop_worker(name: str) -> None:
        with lock:
            old = handles.pop(name, None)
            if old is not None:
                old.stop()

    for name in names:
        start_worker(name, [])

    # Main thread reads JSON control / stdin routing lines from QML Daemon.qml
    try:
        for raw in sys.stdin:
            raw = raw.strip()
            if not raw:
                continue
            try:
                msg = json.loads(raw)
            except ValueError:
                continue
            if not isinstance(msg, dict):
                continue
            cmd = msg.get("cmd")
            if cmd == "start":
                w = str(msg.get("worker", ""))
                args = [str(a) for a in (msg.get("args") or [])]
                start_worker(w, args)
            elif cmd == "stop":
                stop_worker(str(msg.get("worker", "")))
            elif "dst" in msg:
                dst = str(msg["dst"])
                with lock:
                    h = handles.get(dst)
                if h is not None:
                    h.send_line(str(msg.get("line", "")))
    except (KeyboardInterrupt, OSError):
        pass
    finally:
        with lock:
            for h in list(handles.values()):
                h.stop()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
