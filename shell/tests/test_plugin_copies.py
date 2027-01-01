#!/usr/bin/env python3
"""shell/scripts/plugin-copies.py: old copies go, the user's own work stays."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "shell/scripts/plugin-copies.py"
BUNDLED = REPO / "shell/plugins"


class PluginCopies(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.plugins = self.root / "cfg/plugins"
        self.plugins.mkdir(parents=True)
        self.env = {**os.environ, "MEPHISTO_CONFIG_DIR": str(self.root / "cfg"),
                    "MEPHISTO_STATE_DIR": str(self.root / "state"), "PYTHONDONTWRITEBYTECODE": "1"}

    def tearDown(self):
        self.tmp.cleanup()

    def copy(self, name):
        shutil.copytree(BUNDLED / name, self.plugins / name)
        return self.plugins / name

    def run_cli(self, cmd):
        return subprocess.run([sys.executable, str(SCRIPT), cmd], env=self.env, capture_output=True, text=True, check=True).stdout

    def left(self):
        return sorted(p.name for p in self.plugins.iterdir())

    def test_untouched_copy_moves_aside(self):
        copy = self.copy("cat")
        (copy / "__pycache__").mkdir()
        (copy / "__pycache__/x.cpython-314.pyc").write_bytes(b"x")
        self.run_cli("retire")
        self.assertEqual(self.left(), [])
        self.assertEqual(len(list((self.root / "state/bundled-plugin-copies").glob("*/cat/manifest.json"))), 1)

    def test_edited_extra_and_linked_copies_stay(self):
        with (self.copy("cat") / "manifest.json").open("a") as f:
            f.write("\n")
        (self.copy("speedtest") / "mine.txt").write_text("x")
        (self.copy("rbw") / "link").symlink_to("/etc/hostname")
        self.run_cli("retire")
        self.assertEqual(self.left(), ["cat", "rbw", "speedtest"])
        self.assertEqual(json.loads(self.run_cli("status")), {"stale": [], "edited": ["cat", "rbw", "speedtest"]})

    def test_user_plugin_stays_and_removed_theme_plugin_goes(self):
        for name in ("my-own", "mac-eq"):
            (self.plugins / name).mkdir()
            (self.plugins / name / "manifest.json").write_text("{}")
        self.run_cli("retire")
        self.assertEqual(self.left(), ["my-own"])

    def test_nothing_copies_builtin_plugins_any_more(self):
        for name in ("install.sh", "session/mephistoos-session.sh", "shell/bin/mephisto"):
            self.assertNotIn("cp -R \"$_pdir\"", (REPO / name).read_text(), name)


if __name__ == "__main__":
    unittest.main()
