#!/usr/bin/env python3
"""scripts/live-engine.py with a made-up engine: start, crashes, switches, and nothing left behind."""
from __future__ import annotations

import json
import os
import queue
import signal
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/live-engine.py"
ENGINE = r'''#!/usr/bin/env python3
import json, os, signal, socket, sys, time
home = os.environ["HOME"]
def log(**k):
    with open(home + "/calls", "a") as f: f.write(json.dumps({"pid": os.getpid(), **k}) + "\n")
args = sys.argv[1:]
log(args=args)
mode = "ok" if args[0] == "run-music" else open(args[1] + "/mode").read()
if mode == "crash":
    print("Error: no Vulkan\n", file=sys.stderr); sys.exit(1)
if mode == "nolib":
    print("Error: WebKitGTK error: cannot load libgtk-layer-shell.so.0: dlopen failed", file=sys.stderr); sys.exit(1)
if mode == "hang":
    time.sleep(60)
if mode == "stubborn":
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
name = args[args.index("--ready-event") + 1]
s = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
s.sendto(b"1", os.environ["XDG_RUNTIME_DIR"] + "/frame-rust/events/" + name + ".sock")
for line in sys.stdin: log(line=json.loads(line))
time.sleep(60)
'''


def alive(pid):
    try:
        return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0] != "Z"
    except OSError:
        return False


class Engine(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.home = Path(tmp.name)
        self.addCleanup(tmp.cleanup)
        d = self.home / ".local/opt/frame-rust"
        d.mkdir(parents=True)
        (d / "frame-tools").write_text(ENGINE)
        (d / "frame-tools").chmod(0o755)
        (self.home / "run").mkdir()
        env = {**os.environ, "HOME": tmp.name, "XDG_RUNTIME_DIR": str(self.home / "run"), "WAYLAND_DISPLAY": "none",
               "MEPHISTO_LIVE_RETRIES": "0.05,0.1", "MEPHISTO_LIVE_READY_TIMEOUT": "1.5"}
        self.proc = subprocess.Popen([sys.executable, str(SCRIPT)], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
        self.events = queue.Queue()
        threading.Thread(target=lambda: [self.events.put(json.loads(line)) for line in self.proc.stdout], daemon=True).start()
        self.addCleanup(self.finish)

    def finish(self):
        self.proc.kill()
        self.proc.wait()
        self.proc.stdin.close()
        for c in self.calls():
            if alive(c["pid"]):
                os.kill(c["pid"], signal.SIGKILL)

    def wall(self, name, mode="ok"):
        src = self.home / f"src-{name}"
        src.mkdir()
        (src / "mode").write_text(mode)
        d = self.home / "live" / name
        d.mkdir(parents=True)
        (d / "live.json").write_text(json.dumps({"source": str(src)}))
        return str(d / "still.png")

    def say(self, walls, outputs=None, **k):
        wish = {"outputs": outputs or list(walls), "fps": 30, "volume": 40, "muted": True, **k,
                "walls": {o: w if isinstance(w, dict) else {"still": w, "paused": False} for o, w in walls.items()}}
        self.proc.stdin.write(json.dumps(wish) + "\n")
        self.proc.stdin.flush()

    def event(self, kind, timeout=5):
        e = self.events.get(timeout=timeout)
        self.assertEqual(e["event"], kind, e)
        return e

    def calls(self):
        try:
            return [json.loads(line) for line in (self.home / "calls").read_text().splitlines()]
        except OSError:
            return []

    def starts(self):
        return [c for c in self.calls() if "args" in c]

    def until(self, check, seconds=5):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            if check():
                return True
            time.sleep(0.02)
        return False

    def test_ready_then_sound_and_pause_without_a_restart(self):
        a = self.wall("a")
        self.say({"DP-1": a})
        self.assertEqual(self.event("ready"), {"event": "ready", "outputs": ["DP-1"], "still": a, "error": ""})
        args = self.starts()[0]["args"]
        self.assertIn("--mute", args)
        self.assertIn("--all-displays", args)
        self.assertEqual(args[args.index("--fps") + 1], "30")
        for v in range(41, 61):
            self.say({"DP-1": a}, volume=v, muted=False)
        self.say({"DP-1": {"still": a, "paused": True}}, volume=60, muted=False)
        self.assertTrue(self.until(lambda: {"pause": True} in [c.get("line") for c in self.calls()]))
        lines = [c["line"] for c in self.calls() if "line" in c]
        self.assertIn({"sound": {"volume": 60, "muted": False}}, lines)
        self.assertEqual(len(self.starts()), 1)

    def test_paused_from_the_start_is_told_when_ready(self):
        self.say({"DP-1": {"still": self.wall("a"), "paused": True}})
        self.event("ready")
        self.assertTrue(self.until(lambda: {"pause": True} in [c.get("line") for c in self.calls()]))

    def test_crashes_end_in_one_plain_failure_and_retry_starts_over(self):
        a = self.wall("a", "crash")
        self.say({"DP-1": a})
        self.assertIn("no Vulkan", self.event("failed")["error"])
        self.assertEqual(len(self.starts()), 3)
        (self.home / "src-a/mode").write_text("ok")
        self.say({"DP-1": a}, volume=10)
        time.sleep(0.3)
        self.assertEqual(len(self.starts()), 3)
        self.say({"DP-1": a}, retry=1)
        self.event("ready")

    def test_a_crash_while_playing_says_stopped_and_comes_back(self):
        self.say({"DP-1": self.wall("a")})
        self.event("ready")
        os.kill(self.starts()[0]["pid"], signal.SIGKILL)
        self.event("stopped")
        self.event("ready")

    def test_an_engine_that_never_gets_ready_is_a_failure(self):
        self.say({"DP-1": self.wall("a", "hang")})
        self.assertEqual(self.event("failed", 12)["error"], "timeout")
        self.assertTrue(self.until(lambda: not any(alive(c["pid"]) for c in self.starts())))

    def test_a_missing_library_is_said_at_once(self):
        self.say({"DP-1": self.wall("a", "nolib")})
        self.assertIn("gtk-layer-shell", self.event("failed")["error"])
        self.assertEqual(len(self.starts()), 1)

    def test_switch_and_off(self):
        a, b = self.wall("a"), self.wall("b", "stubborn")
        self.say({"DP-1": a})
        self.event("ready")
        self.say({"DP-1": b})
        self.event("stopped")
        self.assertEqual(self.event("ready")["still"], b)
        self.say({}, outputs=["DP-1"])
        self.event("stopped")
        self.assertTrue(self.until(lambda: not any(alive(c["pid"]) for c in self.starts())))

    def test_two_screens(self):
        a, b = self.wall("a"), self.wall("b")
        self.say({"DP-1": a, "DP-2": a})
        self.assertEqual(self.event("ready")["outputs"], ["DP-1", "DP-2"])
        self.say({"DP-1": {"still": a, "paused": True}, "DP-2": a})
        self.say({"DP-1": a, "DP-2": b})
        self.event("stopped")
        self.assertEqual({self.event("ready")["outputs"][0], self.event("ready")["outputs"][0]}, {"DP-1", "DP-2"})
        self.assertEqual(len(self.starts()), 3)
        self.assertIn("--monitor", self.starts()[1]["args"])

    def test_source_gone_fails_at_once(self):
        a = self.wall("a")
        (self.home / "src-a/mode").unlink()
        (self.home / "src-a").rmdir()
        self.say({"DP-1": a})
        self.assertEqual(self.event("failed")["error"], "gone")
        self.assertEqual(self.starts(), [])

    def test_nothing_stays_when_the_shell_goes(self):
        for how in ("eof", "kill"):
            with self.subTest(how):
                self.say({"DP-1": self.wall(how)})
                self.event("ready")
                if how == "eof":
                    self.proc.stdin.close()
                    self.proc.wait(5)
                else:
                    self.proc.kill()
                self.assertTrue(self.until(lambda: not any(alive(c["pid"]) for c in self.starts())))
                if how == "eof":
                    self.finish()
                    self.setUp()

    def test_garbage_lines_are_skipped(self):
        self.proc.stdin.write("nonsense\n[1]\n")
        self.say({"DP-1": self.wall("a")})
        self.event("ready")


    def test_what_is_playing_has_its_own_command_and_looks(self):
        a, d = self.wall("a"), self.home / "live/music"
        d.mkdir()
        (d / "live.json").write_text(json.dumps({"source": "music:", "type": "music"}))
        walls = {"DP-1": str(d / "still.png"), "DP-2": a}
        self.say(walls, viz="bars", backdrop="blur")
        self.event("ready"), self.event("ready")
        music = next(c["args"] for c in self.starts() if c["args"][0] == "run-music")
        self.assertEqual(music[music.index("--viz-style") + 1], "bars")
        self.assertEqual(music[music.index("--monitor") + 1], "DP-1")
        self.assertNotIn("--volume", music)
        self.say(walls, viz="off", backdrop="minimal")
        self.assertTrue(self.until(lambda: len(self.starts()) == 3))
        again = self.starts()[-1]["args"]
        self.assertEqual(again[0], "run-music")         # the other wallpaper plays on
        self.assertIn("--no-visualizer", again)
        self.assertEqual(again[again.index("--backdrop") + 1], "minimal")


if __name__ == "__main__":
    unittest.main()
