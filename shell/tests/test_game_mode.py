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


class GameFile(unittest.TestCase):
    def read(self, text):
        with tempfile.TemporaryDirectory() as tmp:
            f = Path(tmp) / "game"
            if text is not None:
                f.write_text(text, encoding="utf-8")
            with mock.patch.object(gm, "GAME_FLAG", f):
                return gm.read_game()

    def test_reads_what_the_shell_wrote(self):
        self.assertEqual(self.read('{"front": false, "battery": true, "apps": ["cs2", 5]}'),
                         {"front": False, "battery": True, "apps": ["cs2"]})
        self.assertEqual(self.read(None), {"front": False, "battery": False, "apps": []})

    def test_the_empty_file_of_an_older_version_is_a_game(self):
        for text in ("", "{", "[]"):
            self.assertEqual(self.read(text), {"front": True, "battery": False, "apps": []})


class Plan(unittest.TestCase):
    def plan(self, esports=False, cfg=None, **game):
        return gm.plan({"front": False, "battery": False, "apps": [], **game}, esports, cfg or {})

    def test_in_front(self):
        self.assertEqual(self.plan(front=True, apps=["a"]), {"boost": True, "power": True, "gpu": True, "scx": True, "pointer": True})

    def test_open_behind_keeps_only_what_belongs_to_its_window(self):
        self.assertEqual(self.plan(apps=["a"]), {"boost": False, "power": False, "gpu": False, "scx": False, "pointer": True})

    def test_gentle_on_battery(self):
        p = self.plan(front=True, battery=True, apps=["a"])
        self.assertEqual((p["boost"], p["power"], p["gpu"], p["scx"]), (True, False, False, True))
        p = self.plan(front=True, battery=True, cfg={"batteryGentle": False})
        self.assertEqual((p["power"], p["gpu"]), (True, True))

    def test_the_esports_profile_is_the_users_own_choice(self):
        p = self.plan(esports=True, battery=True)
        self.assertEqual((p["boost"], p["power"], p["gpu"]), (True, True, True))

    def test_switches(self):
        p = self.plan(front=True, apps=["a"], cfg={"gpuClocks": False, "scx": False, "pointerLock": False})
        self.assertEqual((p["gpu"], p["scx"], p["pointer"]), (False, False, False))


class Origin(unittest.TestCase):
    def test_who_started_it(self):
        for env, want in ((b"HOME=/h\0SteamAppId=730\0", "steam"), (b"SteamAppId=0\0", ""), (b"HEROIC_APP_NAME=Quail\0SteamAppId=5\0", "heroic"),
                          (b"LUTRIS_GAME_UUID=x\0", "lutris"), (b"UMU_ID=umu-default\0", "faugus"), (b"PATH=SteamAppId=730\0", ""), (b"", "")):
            self.assertEqual(gm.origin_of(env), want, env)


class PointerLock(unittest.TestCase):
    def test_follows_the_apps_the_shell_named(self):
        boost = {}
        with mock.patch.object(gm, "config_get", return_value=([], False)), mock.patch.object(gm, "config_set", return_value=True) as put:
            gm.sync_pointer_lock(True, ["my-game", "my-game"], boost)
        put.assert_called_once_with("window_rule", [{"match": {"app_id": "^(?:my\\-game)$"}, "confine_pointer": True}])
        with mock.patch.object(gm, "config_unset", return_value=True) as drop:
            gm.sync_pointer_lock(True, [], boost)
        drop.assert_called_once_with("window_rule")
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
