#!/usr/bin/env python3
"""The game panel's numbers: MangoHud's log as it grows, the launch line that turns it on."""
from __future__ import annotations

import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import time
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


class Counter(unittest.TestCase):
    """the files MangoHud watches: counting only while the panel is open"""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        d = Path(tmp.name)
        for name, value in (("FRAMES", d / "cache"), ("SWITCH", d / "state"), ("OWN", d / "MangoHud.conf")):
            p = mock.patch.object(gs, name, value)
            p.start()
            self.addCleanup(p.stop)
        self.d = d

    def text(self, name):
        return (self.d / "state" / name).read_text()

    def test_quiet_until_asked(self):
        gs.switch(False)
        self.assertEqual(self.text("hidden.conf"), "no_display\n")
        self.assertNotIn("autostart_log", self.text("shown.conf"))

    def test_counts_every_frame_and_shows_nothing(self):
        gs.switch(True)
        t = self.text("hidden.conf")
        for need in ("autostart_log=1\n", "log_interval=0\n", "output_folder=%s\n" % (self.d / "cache"), "alpha=0\n", "background_alpha=0\n", "fps=0\n"):
            self.assertIn(need, t)
        # MangoHud doesn't count at all with its picture switched off this way
        self.assertNotIn("no_display", t)

    def test_a_shown_hud_keeps_the_users_look(self):
        (self.d / "MangoHud.conf").write_text("fps_limit=60\nposition=top-right")
        gs.switch(True)
        self.assertTrue(self.text("shown.conf").startswith("fps_limit=60\nposition=top-right\nautostart_log=1\n"))
        gs.switch(False)
        self.assertEqual(self.text("shown.conf"), "fps_limit=60\nposition=top-right\n")

    def test_the_same_file_is_written_again(self):
        # MangoHud watches the file itself: a replaced one it would lose
        gs.switch(False)
        before = (self.d / "state/hidden.conf").stat().st_ino
        gs.switch(True)
        self.assertEqual((self.d / "state/hidden.conf").stat().st_ino, before)

    def test_closing_stops_it_and_takes_the_logs_away(self):
        hud = gs.Hud([])
        self.assertIn("autostart_log", self.text("hidden.conf"))
        (self.d / "cache/Game.csv").write_text(HEAD + "100,10.0,5\n")
        hud.look()
        self.assertEqual(hud.read(), {"hud": True, "fps": 100, "low": 100})
        hud.close()
        self.assertEqual(self.text("hidden.conf"), "no_display\n")
        self.assertEqual(list((self.d / "cache").glob("*.csv")), [])

    def test_knows_a_game_started_with_it(self):
        env = {**os.environ, "MANGOHUD_CONFIGFILE": str(self.d / "state/hidden.conf")}
        with subprocess.Popen(["sleep", "5"], env=env) as p, subprocess.Popen(["sleep", "5"]) as other:
            try:
                time.sleep(0.2)
                self.assertTrue(gs.ours([other.pid, p.pid]))
                self.assertFalse(gs.ours([other.pid, 2 ** 22 + 1]))
            finally:
                p.kill()
                other.kill()


class Temperature(unittest.TestCase):
    def test_whole_and_with_a_fraction(self):
        # NVIDIA's driver 620 prints 50.46
        for said, want in (("50\n", 50), ("50.46\n", 50), ("[N/A]\n", None), ("", None)):
            with mock.patch.object(gs.subprocess, "run", return_value=mock.Mock(stdout=said)):
                self.assertEqual(gs.nvidia_temp(), want, said)


class LaunchLine(unittest.TestCase):
    OLD = "MANGOHUD=1 MANGOHUD_CONFIG=%s,control=mephisto-mh-%%p,log_interval=0,output_folder=/home/u/.cache/mephistoos/frames "

    def test_added_quietly(self):
        line = gt.frames_line("")
        self.assertEqual(line, "MANGOHUD=1 MANGOHUD_CONFIGFILE=%s/hidden.conf %%command%%" % gt.FRAMES_SWITCH)

    def test_both_scripts_mean_the_same_files(self):
        self.assertEqual(gt.FRAMES_SWITCH, gs.SWITCH)

    def test_keeps_the_users_own_line(self):
        line = gt.frames_line("FOO=1 gamemoderun %command% -novid")
        self.assertIn("FOO=1", line)
        self.assertTrue(line.endswith("gamemoderun %command% -novid"), line)
        self.assertTrue(gt.frames_line("-novid").endswith("%command% -novid"))

    def test_a_hud_the_user_shows_stays_shown(self):
        for now in ("mangohud %command%", "MANGOHUD=1 %command%"):
            line = gt.frames_line(now)
            self.assertIn("/shown.conf", line)
            self.assertNotIn("MANGOHUD_CONFIG=", line)
        line = gt.frames_line("MANGOHUD=1 MANGOHUD_CONFIG=fps_limit=60 %command%")
        self.assertIn("MANGOHUD_CONFIG=fps_limit=60,read_cfg ", line)
        self.assertIn("/shown.conf", line)

    def test_the_line_of_1_2_0_is_renewed(self):
        # it never counted in DirectX 12 games
        for first, file, own in (("no_display", "hidden", None), ("read_cfg", "shown", None), ("fps_limit=60", "shown", "fps_limit=60,read_cfg")):
            line = gt.frames_line(self.OLD % first + "FOO=1 gamemoderun %command%")
            self.assertFalse(gt.has_frames(self.OLD % first))
            self.assertNotIn("mephisto-mh-", line)
            self.assertIn("/%s.conf" % file, line)
            self.assertTrue(line.endswith("FOO=1 gamemoderun %command%"), line)
            self.assertEqual("MANGOHUD_CONFIG=" in line, own is not None)
            if own:
                self.assertIn("MANGOHUD_CONFIG=" + own, line)

    def test_twice_is_once_and_off_takes_it_back(self):
        for now in ("", "FOO=1 gamemoderun %command% -novid", "-novid", "mangohud %command%"):
            once = gt.frames_line(now)
            self.assertEqual(gt.frames_line(once), once)
            self.assertTrue(gt.has_frames(once))
            self.assertFalse(gt.has_frames(now))

    def test_an_unreadable_line_or_a_file_of_their_own_is_left_alone(self):
        self.assertIsNone(gt.frames_line('FOO="a %command%'))
        self.assertIsNone(gt.frames_line("MANGOHUD=1 MANGOHUD_CONFIGFILE=/home/u/my.conf %command%"))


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


class History(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        p = mock.patch.object(gs, "HISTORY", Path(tmp.name) / "deep/game-frames.json")
        p.start()
        self.addCleanup(p.stop)

    def saved(self):
        return json.loads(gs.HISTORY.read_text()) if gs.HISTORY.exists() else {}

    def test_one_line_a_look(self):
        gs.remember("steam_app_10", [{"fps": 100, "low": 50}] * 5 + [{"fps": 120, "low": 70}] * 5)
        self.assertEqual([r[1:] for r in self.saved()["steam_app_10"]], [[110, 60]])

    def test_a_glance_or_no_game_is_not_kept(self):
        gs.remember("steam_app_10", [{"fps": 100, "low": 50}] * 9)
        gs.remember("", [{"fps": 100, "low": 50}] * 30)
        self.assertEqual(self.saved(), {})

    def test_the_last_twenty_and_a_broken_file(self):
        gs.HISTORY.parent.mkdir()
        gs.HISTORY.write_text("{")
        for i in range(25):
            gs.remember("a", [{"fps": i, "low": i}] * 10)
        self.assertEqual([r[1] for r in self.saved()["a"]], list(range(5, 25)))


if __name__ == "__main__":
    unittest.main()
