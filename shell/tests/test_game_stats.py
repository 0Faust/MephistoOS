#!/usr/bin/env python3
"""The game panel's numbers: MangoHud's log as it grows, the launch line that turns it on."""
from __future__ import annotations

import importlib.util
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / file)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


gs = load("game_stats_test", "game-stats.py")
sys.path.insert(0, str(SCRIPTS))
gt = load("game_tune_frames_test", "game-tune.py")

HEAD = "os,cpu,gpu,ram\nArch,i7,RTX,16\nfps,frametime,cpu_load\n"


class Log(unittest.TestCase):
    def test_reads_only_what_is_new_and_whole(self):
        with tempfile.TemporaryDirectory() as tmp:
            f = Path(tmp) / "g.csv"
            f.write_text(HEAD + "100,10.0,5\n50,20.0,5\n33,3")
            log = gs.Log(f)
            self.assertEqual(log.new(), [10.0, 20.0])
            with f.open("a") as h:
                h.write("0.0,5\nbroken\n")
            self.assertEqual(log.new(), [30.0])
            self.assertEqual(log.new(), [])

    def test_average_and_the_worst(self):
        self.assertEqual(gs.summary([10.0] * 99 + [50.0]), {"fps": 96, "low": 20})
        self.assertEqual(gs.summary([]), {})

    def test_the_window_is_ten_seconds(self):
        r = gs.Recent(10)
        r.add([20.0] * 5, 0)
        r.add([10.0] * 5, 8)
        self.assertEqual(len(r.at(9)), 10)
        self.assertEqual(r.at(11), [10.0] * 5)


class Sockets(unittest.TestCase):
    def test_only_ours(self):
        text = ("Num RefCount Protocol Flags Type St Inode Path\n"
                "0: 2 0 10000 1 1 5 @mephisto-mh-123\n0: 2 0 10000 1 1 5 @mangohud\n0: 2 0 10000 1 1 5\n0: 2 0 10000 1 1 5 @mephisto-mh-123\n")
        self.assertEqual(gs.sockets(text), ["mephisto-mh-123"])


class LaunchLine(unittest.TestCase):
    def test_added_quietly(self):
        line = gt.frames_line("")
        self.assertTrue(line.startswith("MANGOHUD=1 MANGOHUD_CONFIG=no_display,control=mephisto-mh-%p,log_interval=0,output_folder="), line)
        self.assertTrue(line.endswith(" %command%"), line)

    def test_keeps_the_users_own_line(self):
        line = gt.frames_line("FOO=1 gamemoderun %command% -novid")
        self.assertIn("FOO=1", line)
        self.assertTrue(line.endswith("gamemoderun %command% -novid"), line)
        self.assertTrue(gt.frames_line("-novid").endswith("%command% -novid"))

    def test_a_hud_the_user_shows_stays_shown(self):
        for now in ("mangohud %command%", "MANGOHUD=1 %command%"):
            line = gt.frames_line(now)
            self.assertIn("MANGOHUD_CONFIG=read_cfg,control=", line)
            self.assertNotIn("no_display", line)
        line = gt.frames_line("MANGOHUD=1 MANGOHUD_CONFIG=fps_limit=60 %command%")
        self.assertIn("MANGOHUD_CONFIG=fps_limit=60,control=mephisto-mh-%p", line)

    def test_twice_is_once_and_off_takes_it_back(self):
        for now in ("", "FOO=1 gamemoderun %command% -novid", "-novid", "mangohud %command%"):
            once = gt.frames_line(now)
            self.assertEqual(gt.frames_line(once), once)
            self.assertTrue(gt.has_frames(once))
            self.assertFalse(gt.has_frames(now))

    def test_an_unreadable_line_is_left_alone(self):
        self.assertIsNone(gt.frames_line('FOO="a %command%'))


class RecordScript(unittest.TestCase):
    """mephisto-record-region.sh with a stand-in recorder"""

    def record(self, body, **env):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        d = Path(tmp.name)
        for name, text in (("wf-recorder", body), ("notify-send", 'echo "$@" >> "$OUT/told"'), ("qs", ""), ("pactl", ""), ("pkill", "")):
            f = d / "bin" / name
            f.parent.mkdir(exist_ok=True)
            f.write_text("#!/bin/sh\n" + text + "\n")
            f.chmod(0o755)
        (d / "settings.json").write_text('{"capture": {"recordDir": "%s/rec"}}' % d)
        # only what the script needs, so that a real gpu-screen-recorder is not found
        for tool in ("bash", "env", "python3", "mkdir", "date", "rm", "cat", "tail", "head", "tr", "cut", "sleep", "wc", "dirname", "basename", "mktemp"):
            (d / "bin" / tool).symlink_to(next(p for p in (Path(x) / tool for x in ("/usr/bin", "/bin")) if p.exists())) if not (d / "bin" / tool).exists() else None
        r = subprocess.run(["bash", str(SCRIPTS / "mephisto-record-region.sh"), "--geometry", "0,0 100x50"], capture_output=True, text=True, timeout=20,
                           env={"PATH": str(d / "bin"), "HOME": str(d), "OUT": str(d), "XDG_RUNTIME_DIR": str(d), "MEPHISTO_CONFIG_DIR": str(d), **env})
        told = (d / "told").read_text() if (d / "told").exists() else ""
        args = (d / "args").read_text() if (d / "args").exists() else ""
        return r, told, args, d

    def test_a_recorder_that_dies_is_no_recording(self):
        r, told, _, d = self.record("echo no device >&2; exit 1")
        self.assertEqual(r.returncode, 1, r.stderr)
        self.assertIn("Запись не началась", told)
        self.assertFalse((d / "niri-record-region.pid").exists())

    @unittest.skipUnless(list(Path("/dev/dri").glob("renderD*")), "needs a render node")
    def test_the_hidden_nvidia_card_is_not_asked(self):
        r, told, args, _ = self.record('echo "$@" > "$OUT/args"; exec sleep 3', CUDA_VISIBLE_DEVICES="")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("h264_vaapi", args)
        self.assertIn("-g 0,0 100x50", args)


if __name__ == "__main__":
    unittest.main()
