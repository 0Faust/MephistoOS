#!/usr/bin/env python3
"""Unit tests for shell/scripts/umbriel-window-rules.py: the one window-rule editor."""
from __future__ import annotations

import importlib.util
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "shell/scripts/umbriel-window-rules.py"
spec = importlib.util.spec_from_file_location("umbriel_window_rules", SCRIPT)
rules = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rules)

LEGACY = '''[input]
repeat = 300

# ─── MephistoOS Managed Window Rules (UI) ───
[[window_rules]] # mephisto-ui-rule
app_id = "firefox"
workspace = 2
fullscreen = true

[[window_rules]] # mephisto-ui-rule
app_id = "mpv"
floating = true

[appearance]
gap = 4
'''
# accepts a config unless it has the key Umbriel does not know
FAKE_UMBRIEL = """#!/usr/bin/env python3
import sys
if sys.argv[1:2] == ["config"]:
    sys.exit("unknown key: window_rules" if "[[window_rules]]" in open(sys.argv[-1]).read() else 0)
"""


class Render(unittest.TestCase):
    def test_uses_the_keys_umbriel_documents(self):
        block = rules._render_block([{"app_id": "org.foo", "floating": True, "fullscreen": True, "workspace": 3}])
        self.assertIn('match.app_id = "^org\\\\.foo$"', block)
        for line in ("default_floating = true", "default_fullscreen = true", "default_workspace = 3"):
            self.assertIn(line, block.splitlines())
        self.assertIsNone(re.search(r"(?m)^(floating|workspace|fullscreen) =", block))

    def test_round_trip(self):
        block = rules._render_block([{"app_id": "a", "fullscreen": True}])
        self.assertTrue(rules._parse_rules(block)[0]["fullscreen"])


class Migration(unittest.TestCase):
    def test_moves_legacy_rules_and_keeps_the_rest(self):
        text, merged = rules._migrate_legacy(LEGACY)
        self.assertNotIn("window_rules", text)
        self.assertIn("[input]\nrepeat = 300", text)
        self.assertIn("[appearance]\ngap = 4", text)
        self.assertEqual({r["app_id"]: (r["workspace"], r["floating"], r["fullscreen"]) for r in merged},
                         {"firefox": (2, False, True), "mpv": (0, True, False)})

    def test_newer_rule_wins(self):
        new = rules._render_block([{"app_id": "mpv", "blur": True}])
        _, merged = rules._migrate_legacy(LEGACY + "\n" + new)
        mpv = [r for r in merged if r["app_id"] == "mpv"]
        self.assertEqual(len(mpv), 1)
        self.assertTrue(mpv[0]["blur"])
        self.assertFalse(mpv[0]["floating"])

    def test_hand_written_block_is_left_alone(self):
        text = '[[window_rules]]\napp_id = "x"\n'
        self.assertEqual(rules._migrate_legacy(text), (text, []))


class Cli(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        (self.root / "run").mkdir()
        (self.root / "cfg").mkdir()
        umbriel = self.root / "umbriel"
        umbriel.write_text(FAKE_UMBRIEL)
        umbriel.chmod(0o755)
        self.toml = self.root / "cfg/umbriel-desktop.toml"
        self.env = {**os.environ, "HOME": str(self.root), "MEPHISTO_CONFIG_DIR": str(self.root / "cfg"),
                    "MEPHISTO_STATE_DIR": str(self.root / "state"), "XDG_RUNTIME_DIR": str(self.root / "run"),
                    "MEPHISTO_UMBRIEL": str(umbriel), "PYTHONDONTWRITEBYTECODE": "1"}
        for key in ("UMBRIEL_SOCKET", "WAYLAND_DISPLAY"):
            self.env.pop(key, None)

    def tearDown(self):
        self.tmp.cleanup()

    def run_cli(self, *args):
        return subprocess.run([sys.executable, str(SCRIPT), *args], env=self.env, capture_output=True, text=True, timeout=30)

    def test_migrate_then_upsert(self):
        self.toml.write_text(LEGACY)
        done = self.run_cli("migrate")
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertNotIn("window_rules", self.toml.read_text())
        backups = list((self.root / "state/backups").glob("umbriel-desktop.toml.bak.*"))
        self.assertEqual([b.read_text() for b in backups], [LEGACY])
        done = self.run_cli("upsert", "kitty", "--fullscreen")
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("default_fullscreen = true", self.toml.read_text())
        self.assertIn("^firefox$", self.toml.read_text())

    def test_rejected_config_is_an_error_and_changes_nothing(self):
        bad = '[[window_rules]]\napp_id = "x"\n'
        self.toml.write_text(bad)
        done = self.run_cli("upsert", "kitty", "--floating")
        self.assertNotEqual(done.returncode, 0)
        self.assertIn("unknown key", done.stderr)
        self.assertEqual(self.toml.read_text(), bad)


if __name__ == "__main__":
    unittest.main()
