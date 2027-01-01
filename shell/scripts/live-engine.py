#!/usr/bin/env python3
"""Runs the live wallpaper engine for the shell (services/LiveEngine.qml) and looks after it.

stdin, one JSON line per change, always the whole wish:
  {"outputs": ["DP-1", …], "walls": {"DP-1": {"still": PATH, "paused": false}}, "fps": 30, "volume": 50,
   "muted": true, "highPerf": false, "pauseMaximized": true, "pauseBattery": false, "retry": 0,
   "viz": "bars", "backdrop": "blur"}              the last two: the wallpaper of what is playing
stdout, one JSON line per event:
  {"event": "ready" | "stopped" | "failed", "outputs": […], "still": PATH, "error": "…"}

One wallpaper on every screen is one process; different ones get a process each. Volume and pause
go to a running engine; anything else starts it again. The engine dies with this script, and this
script with the shell (end of stdin). Engine commands starting with run- have no --help: it would
start a wallpaper.
"""
from __future__ import annotations

import ctypes
import json
import os
import selectors
import signal
import socket
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import live_library as lib  # noqa: E402
from wl_gpu import compositor_driver  # noqa: E402

RETRIES = [float(s) for s in os.environ.get("MEPHISTO_LIVE_RETRIES", "1,5,15").split(",")]
READY_TIMEOUT = float(os.environ.get("MEPHISTO_LIVE_READY_TIMEOUT", "20"))
STEADY = 60.0                 # this long without a crash: the earlier ones are forgotten
TERM_GRACE = 2.0
PR_SET_PDEATHSIG = 1
LIBC = ctypes.CDLL(None, use_errno=True)


def state_dir() -> Path:
    return lib.home() / ".local/state/mephistoos"


def emit(event: str, job: "Job", error: str = ""):
    print(json.dumps({"event": event, "outputs": job.outputs, "still": job.still, "error": error}, ensure_ascii=False), flush=True)


class Job:
    """One wanted wallpaper: on every screen (monitor "") or on one of them."""

    def __init__(self, monitor: str, still: str, outputs: list[str]):
        self.monitor, self.still, self.outputs = monitor, still, outputs
        self.paused = False
        self.music = False              # the engine's own «what is playing»
        self.proc = None
        self.sock = None
        self.sock_path = None
        self.ready = False
        self.failed = False
        self.started = 0.0
        self.crashes = 0
        self.next_try = 0.0
        self.log = state_dir() / f"live-engine{'-' + lib.clean(monitor).replace('/', '_') if monitor else ''}.log"


class Supervisor:
    def __init__(self):
        self.jobs: dict[tuple[str, str], Job] = {}
        self.dying: list[tuple[subprocess.Popen, float]] = []
        self.wish: dict = {}
        self.launch_key = self.music_key = None
        self.sound = None
        self.retry = 0
        self.seq = 0
        self.sel = selectors.DefaultSelector()

    # ---- the wish ----
    def apply(self, wish: dict):
        walls = {o: w for o, w in (wish.get("walls") or {}).items() if isinstance(w, dict) and w.get("still")}
        outputs = list(wish.get("outputs") or walls)
        stills = {w["still"] for w in walls.values()}
        wanted: dict[tuple[str, str], tuple[list[str], bool]] = {}
        if len(stills) == 1 and set(outputs) <= set(walls):
            wanted["", stills.pop()] = (outputs, all(w.get("paused") for w in walls.values()))
        else:
            for o, w in walls.items():
                wanted[o, w["still"]] = ([o], bool(w.get("paused")))

        launch_key = tuple(wish.get(k) for k in ("fps", "highPerf", "pauseMaximized", "pauseBattery"))
        again = launch_key != self.launch_key
        music_key = (wish.get("viz"), wish.get("backdrop"))
        music_again, self.music_key = music_key != self.music_key, music_key
        retry = wish.get("retry", 0) != self.retry
        self.wish, self.launch_key, self.retry = wish, launch_key, wish.get("retry", 0)
        sound = (max(0, min(100, int(wish.get("volume", 0)))), bool(wish.get("muted", True)))
        if again:
            self.write_config()
        for key, job in list(self.jobs.items()):
            if key not in wanted:
                self.stop(job)
                del self.jobs[key]
            elif again or (retry and job.failed) or (music_again and job.music):
                self.stop(job)
                job.crashes, job.failed, job.next_try = 0, False, 0.0
        for key, (outs, paused) in wanted.items():
            job = self.jobs.get(key)
            if job is None:
                job = self.jobs[key] = Job(key[0], key[1], outs)
            elif job.outputs != outs:
                job.outputs = outs
                if job.ready:
                    emit("ready", job)          # a screen came: the engine draws on it by itself
            if job.paused != paused:
                job.paused = paused
                self.tell(job, {"pause": paused})
            if sound != self.sound:
                self.tell(job, self.sound_line(sound))
        self.sound = sound
        for job in self.jobs.values():
            if not job.proc and not job.failed and not job.next_try:
                self.start(job)

    @staticmethod
    def sound_line(sound):
        return {"sound": {"volume": sound[0], "muted": sound[1]}}

    def config_path(self) -> Path:
        return state_dir() / "live-engine.json"

    def write_config(self):
        """The engine's settings, in a file of the shell's own (Frame Rust's is not touched)."""
        w = self.wish
        config = {"version": 1, "target_fps": w.get("fps", 30), "pause_on_fullscreen": True,
                  "pause_on_maximized": bool(w.get("pauseMaximized", True)), "pause_on_battery_saver": True,
                  "pause_on_battery": bool(w.get("pauseBattery", False)), "check_for_updates": False}
        path = self.config_path()
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(".tmp")
        tmp.write_text(json.dumps(config))
        os.replace(tmp, path)

    # ---- one engine ----
    def start(self, job: Job):
        job.next_try = 0.0
        try:
            meta = json.loads(Path(job.still).with_name("live.json").read_text())
            source = meta["source"]
        except (OSError, ValueError, KeyError, TypeError):
            return self.give_up(job, "gone")
        job.music = source == lib.MUSIC
        if not job.music and not Path(source).exists():
            return self.give_up(job, "gone")
        engine = lib.engine_dir()
        if engine is None:
            return self.give_up(job, "noengine")
        self.seq += 1
        name = f"mephistoos-{os.getpid()}-{self.seq}"
        try:
            events = Path(os.environ["XDG_RUNTIME_DIR"]) / "frame-rust/events"
            events.mkdir(parents=True, exist_ok=True, mode=0o700)
            job.sock_path = events / f"{name}.sock"
            job.sock = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM | socket.SOCK_NONBLOCK)
            job.sock.bind(str(job.sock_path))
            self.sel.register(job.sock, selectors.EVENT_READ, job)
        except (OSError, KeyError) as e:
            self.close_sock(job)
            return self.give_up(job, str(e))
        volume, muted = self.sound
        common = ["--no-tray", "--config", str(self.config_path()), "--fps", str(int(self.wish.get("fps", 30))),
                  "--ready-event", name, "--live-changes"]
        if job.music:
            viz, backdrop = self.music_key
            cmd = [str(engine / "frame-tools"), "run-music", *common, "--source", "all"]
            cmd += ["--viz-style", viz] if viz in ("bars", "mirror") else ["--no-visualizer"]
            cmd += ["--backdrop", backdrop if backdrop in ("blur", "gradient", "minimal") else "blur"]
        else:
            cmd = [str(engine / "frame-tools"), "run-wallpaper", source, *common, "--volume", str(volume),
                   "--mute" if muted else "--unmute"]
        # without a monitor the music wallpaper is on all of them by itself
        cmd += ["--monitor", job.monitor] if job.monitor else [] if job.music else ["--all-displays"]
        # a video decoded on the other card comes out black on a compositor that draws with NVIDIA
        if not job.music and self.wish.get("highPerf") or meta.get("type") == "video" and compositor_driver() == "nvidia":
            cmd.append("--high-perf")
        me = os.getpid()

        def die_with_us():
            LIBC.prctl(PR_SET_PDEATHSIG, signal.SIGTERM)
            if os.getppid() != me:
                os._exit(1)

        try:
            job.log.parent.mkdir(parents=True, exist_ok=True)
            with open(job.log, "wb") as log:
                job.proc = subprocess.Popen(cmd, env=lib.engine_env(engine), stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                                            stderr=log, cwd="/", preexec_fn=die_with_us)
        except (OSError, subprocess.SubprocessError) as e:
            self.close_sock(job)
            return self.give_up(job, str(e))
        # a pause is told once it is ready (heard): paused before its first frame it never would be
        job.started, job.ready = time.monotonic(), False

    def tell(self, job: Job, change: dict):
        if not job.proc or not job.ready and "pause" in change:
            return
        try:
            job.proc.stdin.write(json.dumps(change).encode() + b"\n")
            job.proc.stdin.flush()
        except OSError:
            pass                                # it is gone: reap() sees to it

    def close_sock(self, job: Job):
        if job.sock:
            try:
                self.sel.unregister(job.sock)
            except KeyError:
                pass
            job.sock.close()
            job.sock = None
        if job.sock_path:
            job.sock_path.unlink(missing_ok=True)
            job.sock_path = None

    def stop(self, job: Job):
        self.close_sock(job)
        was, job.ready = job.ready, False
        if job.proc:
            self.end(job.proc)
            job.proc = None
        if was:
            emit("stopped", job)

    def end(self, proc):
        try:
            proc.stdin.close()
        except OSError:
            pass
        if proc.poll() is None:
            proc.terminate()
            self.dying.append((proc, time.monotonic() + TERM_GRACE))

    def give_up(self, job: Job, error: str):
        job.failed = True
        emit("failed", job, error)

    def last_error(self, job: Job) -> str:
        try:
            lines = job.log.read_text(errors="replace").splitlines()
        except OSError:
            return ""
        lines = [line.strip() for line in lines if line.strip()]
        marked = [line for line in lines if "error" in line.lower() or "panic" in line.lower()]
        return lib.clean((marked or lines or [""])[-1].removeprefix("Error: "))

    def crashed(self, job: Job, error: str):
        if job.ready and time.monotonic() - job.started > STEADY:
            job.crashes = 0
        self.stop(job)
        # a library it needs is not installed: trying again in a moment changes nothing
        if job.crashes >= len(RETRIES) or "cannot load lib" in error:
            return self.give_up(job, error)
        job.next_try = time.monotonic() + RETRIES[job.crashes]
        job.crashes += 1

    # ---- the loop ----
    def tick(self):
        now = time.monotonic()
        for job in list(self.jobs.values()):
            if job.proc and job.proc.poll() is not None:
                job.proc.stdin.close()
                job.proc = None
                self.crashed(job, self.last_error(job))
            elif job.proc and not job.ready and now - job.started > READY_TIMEOUT:
                self.crashed(job, "timeout")
            elif not job.proc and job.next_try and now >= job.next_try:
                self.start(job)
        for proc, deadline in self.dying[:]:
            if proc.poll() is not None:
                self.dying.remove((proc, deadline))
            elif now >= deadline:
                proc.kill()

    def wait_time(self) -> float | None:
        """Until something is due; None with everything steady, so an idle desktop is never woken."""
        now, due = time.monotonic(), []
        for job in self.jobs.values():
            if job.proc and not job.ready:
                due.append(job.started + READY_TIMEOUT)
            elif job.next_try:
                due.append(job.next_try)
        due += [d for _, d in self.dying]
        return max(0.01, min(due) - now + 0.005) if due else None

    def heard(self, job: Job):
        try:
            job.sock.recv(16)
        except OSError:
            return
        self.close_sock(job)
        job.ready = True
        emit("ready", job)
        if job.paused:
            self.tell(job, {"pause": True})

    def run(self):
        wake_r, wake_w = os.pipe2(os.O_NONBLOCK | os.O_CLOEXEC)
        signal.set_wakeup_fd(wake_w, warn_on_full_buffer=False)
        signal.signal(signal.SIGCHLD, lambda *_: None)
        stop = []
        for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
            signal.signal(s, lambda *_: stop.append(1))
        os.set_blocking(0, False)
        self.sel.register(0, selectors.EVENT_READ, "stdin")
        self.sel.register(wake_r, selectors.EVENT_READ, "wake")
        buf = b""
        while not stop:
            for key, _ in self.sel.select(self.wait_time()):
                if key.data == "wake":
                    try:
                        os.read(wake_r, 4096)
                    except BlockingIOError:
                        pass
                elif key.data == "stdin":
                    try:
                        chunk = os.read(0, 65536)
                    except BlockingIOError:
                        continue
                    if not chunk:
                        stop.append(1)
                        break
                    *lines, buf = (buf + chunk).split(b"\n")
                    # only the newest wish counts (a dragged slider sends many)
                    for line in reversed(lines):
                        try:
                            wish = json.loads(line)
                            if isinstance(wish, dict):
                                self.apply(wish)
                                break
                        except (ValueError, TypeError) as e:
                            print(f"live-engine: a line not understood: {e}", file=sys.stderr)
                elif key.data.sock is key.fileobj:
                    self.heard(key.data)
            self.tick()
        for job in self.jobs.values():
            job.ready = False                   # nobody is listening any more
            self.stop(job)
        end = time.monotonic() + TERM_GRACE
        for proc, _ in self.dying:
            try:
                proc.wait(max(0.01, end - time.monotonic()))
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()


if __name__ == "__main__":
    # the shell was killed: stdin closes, and this signal comes as well
    LIBC.prctl(PR_SET_PDEATHSIG, signal.SIGTERM)
    Supervisor().run()
