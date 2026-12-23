#!/usr/bin/env python3
"""Regression tests for the gaming helpers: focus choices, stretch lifecycle, mouse rate."""
from __future__ import annotations

import importlib.util
import os
import signal
import subprocess
import sys
import tempfile
import time
import types
import unittest
from pathlib import Path
from unittest import mock

REPO = Path(__file__).resolve().parents[2]
SCRIPTS = REPO / "shell" / "scripts"


def load(name: str, filename: str):
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / filename)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


try:
    import evdev  # noqa: F401
except ImportError:
    evdev = types.ModuleType("evdev")
    ecodes = types.ModuleType("evdev.ecodes")
    evdev.ecodes = ecodes
    sys.modules["evdev"] = evdev
    sys.modules["evdev.ecodes"] = ecodes

gm = load("mephisto_game_mode_test", "mephisto-game-mode.py")
mc = load("mouse_coalesce_test", "mouse-coalesce.py")


class FocusWatch(unittest.TestCase):
    def test_uses_active_window_not_stale_focused_flag(self):
        wins = [
            {"id": 1, "focused": True, "active": False, "pid": 101},
            {"id": 2, "focused": True, "active": True, "pid": 202},
        ]
        self.assertEqual(gm.active_window(wins), wins[1])
        self.assertIsNone(gm.active_window([{"id": 1, "focused": True}]))

    def test_watcher_exits_when_its_parent_shell_dies(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ)
            env.update({
                "XDG_RUNTIME_DIR": tmp,
                "MEPHISTO_CONFIG_DIR": str(Path(tmp) / "config"),
                "PATH": "/nonexistent",
            })
            parent = (
                "import subprocess, sys, time\n"
                "p = subprocess.Popen([sys.executable, sys.argv[1], '--focus-watch'],\n"
                "                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n"
                "print(p.pid, flush=True)\n"
                "time.sleep(0.5)\n"
            )
            r = subprocess.run([sys.executable, "-c", parent, str(SCRIPTS / "mephisto-game-mode.py")],
                               env=env, capture_output=True, text=True, timeout=10)
            self.assertEqual(r.returncode, 0, r.stderr)
            pid = int(r.stdout.strip())
            deadline = time.monotonic() + 2.0
            try:
                while time.monotonic() < deadline and Path(f"/proc/{pid}").exists():
                    time.sleep(0.05)
                self.assertFalse(Path(f"/proc/{pid}").exists(), "focus watcher outlived its parent")
            finally:
                if Path(f"/proc/{pid}").exists():
                    os.kill(pid, signal.SIGKILL)


class StretchLifecycle(unittest.TestCase):
    def test_stops_when_game_window_closes(self):
        boost = {"stretch": {"game": "cs2", "pid": 4242}}
        with mock.patch.object(gm, "pid_alive", return_value=True), \
             mock.patch.object(gm, "STRETCH", Path(__file__)), \
             mock.patch.object(gm.os, "kill") as kill, \
             mock.patch.dict(os.environ, {"DISPLAY": ":1"}):
            gm.sync_stretch(True, [], boost)
        kill.assert_called_once_with(4242, signal.SIGTERM)
        self.assertNotIn("stretch", boost)

    def test_switches_to_the_new_game(self):
        boost = {"stretch": {"game": "cs2", "pid": 4242}}
        proc = types.SimpleNamespace(pid=9999)
        with mock.patch.object(gm, "pid_alive", return_value=True), \
             mock.patch.object(gm, "STRETCH", Path(__file__)), \
             mock.patch.object(gm, "STRETCH_GAMES", ("cs2", "dota2")), \
             mock.patch.object(gm.os, "kill") as kill, \
             mock.patch.object(gm.subprocess, "Popen", return_value=proc) as popen, \
             mock.patch.dict(os.environ, {"DISPLAY": ":1"}):
            gm.sync_stretch(True, [{"app_id": "dota2"}], boost)
        kill.assert_called_once_with(4242, signal.SIGTERM)
        self.assertEqual(popen.call_args.args[0][-1], "dota2")
        self.assertEqual(boost["stretch"], {"game": "dota2", "pid": 9999})


class GpuClocks(unittest.TestCase):
    def test_uses_the_helper_an_older_install_left(self):
        with tempfile.TemporaryDirectory() as tmp:
            legacy = Path(tmp) / "gpu-clocks"
            legacy.write_text("#!/bin/sh\n", encoding="utf-8")
            legacy.chmod(0o755)
            boost = {}
            with mock.patch.object(gm, "GPU_CLOCKS", (Path(tmp) / "new", legacy)), \
                 mock.patch.object(gm, "run_cmd", return_value=types.SimpleNamespace(returncode=0)) as run:
                gm.sync_gpu_clocks(True, boost)
            run.assert_called_once_with("sudo", "-n", str(legacy), "game")
            self.assertEqual(boost, {"gpu_clocks": True})
            with mock.patch.object(gm, "GPU_CLOCKS", (Path(tmp) / "new", legacy)), \
                 mock.patch.object(gm, "run_cmd", return_value=types.SimpleNamespace(returncode=0)) as run:
                gm.sync_gpu_clocks(False, boost)
            run.assert_called_once_with("sudo", "-n", str(legacy), "reset")
            self.assertEqual(boost, {})


class MouseRate(unittest.TestCase):
    class Stop(Exception):
        pass

    def test_explicit_zero_rate_leaves_the_mouse_alone(self):
        args = types.SimpleNamespace(rate=0, device=None, state=Path("/nonexistent"))
        with mock.patch.object(mc, "in_game", return_value=True), \
             mock.patch.object(mc, "setting_rate", side_effect=AssertionError("used the setting")), \
             mock.patch.object(mc, "hw_game", side_effect=AssertionError("took the mouse")), \
             mock.patch.object(mc, "time", mock.Mock(sleep=mock.Mock(side_effect=self.Stop))):
            with self.assertRaises(self.Stop):
                mc.run(args)

    def test_missing_rate_uses_the_setting(self):
        args = types.SimpleNamespace(rate=None, device=None, state=Path("/nonexistent"))
        setting = mock.Mock(return_value=0)
        with mock.patch.object(mc, "in_game", return_value=True), \
             mock.patch.object(mc, "setting_rate", setting), \
             mock.patch.object(mc, "hw_game", side_effect=AssertionError("took the mouse")), \
             mock.patch.object(mc, "time", mock.Mock(sleep=mock.Mock(side_effect=self.Stop))):
            with self.assertRaises(self.Stop):
                mc.run(args)
        setting.assert_called_once()


if __name__ == "__main__":
    unittest.main()
