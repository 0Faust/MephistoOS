#!/usr/bin/env python3
"""shell/scripts/umbriel_state.py and what reads it; no live calls to niri are left."""
from __future__ import annotations

import importlib.util
import json
import os
import re
import socket
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path
from unittest import mock

REPO = Path(__file__).resolve().parents[2]
SCRIPTS = REPO / "shell/scripts"
sys.path.insert(0, str(SCRIPTS))
import umbriel_state

STATE = {
    "type": "state", "connected": True, "focused_window": {"pid": 7},
    "windows": [{"id": "w1", "pid": 7, "app_id": "kitty", "workspace": "a", "visible": True}],
    "workspaces": [{"id": "a", "active": True}],
    "outputs": [
        {"name": "eDP-1", "enabled": True, "scale": 1.0, "make": "Chimei", "model": "X", "serial": None,
         "modes": [{"width": 1920, "height": 1080, "refresh_mhz": 60000, "current": True},
                   {"width": 1920, "height": 1080, "refresh_mhz": 144003, "current": False},
                   {"width": 1280, "height": 720, "refresh_mhz": 240000, "current": False}]},
        {"name": "DP-1", "enabled": False, "modes": []},
    ],
}


def load(name):
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), SCRIPTS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class FakeAdapter(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        path = Path(self.tmp.name) / "control.sock"
        self.state = STATE
        self.server = socket.socket(socket.AF_UNIX)
        self.server.bind(str(path))
        self.server.listen(5)
        threading.Thread(target=self._serve, daemon=True).start()
        patch = mock.patch.dict(os.environ, {"MEPHISTO_ADAPTER_SOCKET": str(path)})
        patch.start()
        self.addCleanup(patch.stop)

    def _serve(self):
        while True:
            try:
                conn, _ = self.server.accept()
            except OSError:
                return
            with conn:
                conn.sendall((json.dumps(self.state) + "\n").encode())

    def tearDown(self):
        self.server.close()
        self.tmp.cleanup()

    def test_snapshot_and_modes(self):
        listed = umbriel_state.outputs()
        now, top = umbriel_state.modes(listed[0])
        self.assertEqual((now["refresh_mhz"], top["refresh_mhz"]), (60000, 144003))
        self.assertIsNone(umbriel_state.modes(listed[1]))

    def test_disconnected_compositor_is_unknown(self):
        self.state = {**STATE, "connected": False}
        self.assertEqual(umbriel_state.snapshot(), {})

    def test_readers(self):
        self.assertEqual(load("telemetry").screens(), [{"mode": "1920x1080@60", "scale": 1.0}])
        self.assertEqual(load("sddm-theme").primary_keys("eDP-1")["primaryMake"], "Chimei")

    def test_no_adapter(self):
        with mock.patch.dict(os.environ, {"MEPHISTO_ADAPTER_SOCKET": "/nonexistent/sock"}):
            self.assertEqual(umbriel_state.outputs(), [])


class AppSleep(unittest.TestCase):
    def test_decisions(self):
        done = subprocess.run([sys.executable, str(SCRIPTS / "app-sleep.py"), "--self-test"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stderr)

    def test_off_until_asked_for(self):
        self.assertIn("property bool sleepUnseen: false", (REPO / "shell/config/SettingsSchema.qml").read_text())


class NoNiri(unittest.TestCase):
    """MephistoOS runs on Umbriel: a call to niri does nothing, or stops the feature around it."""
    # not run on Umbriel, or about other compositors on purpose
    ALLOWED = {
        "shell/modules/capture/LiveCropOverlays.qml",   # LiveCrops.supported is false
        "shell/modules/capture/WindowCropFeed.qml",     # same
        "shell/plugins/claude-companion/shim/mephistoos-mcp.py",   # niri, Hyprland and Sway by name
    }
    CALL = re.compile(r"""["']niri["'],\s*["'](msg|validate|window-crop|--version)|NIRI_SOCKET["']|niri\.service["']|\bniri (msg|validate|--version)[ )]""")

    def test_no_calls(self):
        found = []
        for folder in ("shell", "adapter"):
            for path in (REPO / folder).rglob("*"):
                rel = path.relative_to(REPO).as_posix()
                if path.suffix not in (".qml", ".py", ".sh", ".js") or rel in self.ALLOWED or "/tests/" in rel:
                    continue
                for n, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
                    code = line.split("//")[0] if path.suffix in (".qml", ".js") else line
                    if self.CALL.search(code) and not line.lstrip().startswith("#"):
                        found.append(f"{rel}:{n}: {line.strip()[:110]}")
        self.assertEqual(found, [], "\n".join(found))


class WindowInFront(unittest.TestCase):
    """The shell asks a desk for its active window and a window for its full screen: since the move
    to Umbriel nobody filled them in, and no full-screen window was ever noticed."""

    SHELL = Path(__file__).resolve().parents[1]

    def text(self, rel):
        return (self.SHELL / rel).read_text(encoding="utf-8")

    def body(self, rel, name):
        src = self.text(rel)
        start = src.index(f"function {name}(")
        return src[start:src.index("\n    }\n", start)]

    def test_a_desk_names_its_active_window(self):
        self.assertIn('"active_window_id": ws.focused_window ? _alias(ws.focused_window) : null',
                      self.body("services/Niri.qml", "_mapWorkspace"))

    def test_a_window_tells_its_full_screen(self):
        self.assertIn('"is_fullscreen": !!w.fullscreen', self.body("services/Niri.qml", "_mapWindow"))
        self.assertIn("is_fullscreen", self.body("services/Shell.qml", "fullscreenOn"))

    def test_the_replay_rests_outside_games(self):
        self.assertIn("(Config.capture.replayGames === false || GameWatch.active)", self.text("services/Capture.qml"))

    def test_a_game_in_front_counts_without_full_screen(self):
        self.assertIn("Shell.fullscreenOn(name) || frontOn(name)",
                      self.body("services/GameWatch.qml", "gameOrFullOn"))
        for rel in ("modules/halo/HaloWindow.qml", "services/Halo.qml", "modules/serp/SerpDock.qml", "services/Notifs.qml"):
            src = self.text(rel)
            self.assertIn("GameWatch.gameOrFullOn(", src, rel)
            self.assertNotIn("Shell.fullscreenOn(", src, rel)


if __name__ == "__main__":
    unittest.main()
