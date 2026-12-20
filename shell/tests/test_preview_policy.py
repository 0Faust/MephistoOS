#!/usr/bin/env python3
"""Unit tests for session/preview_policy.py: privacy capture rules."""
from __future__ import annotations

import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "session"))
import preview_policy as pp  # noqa: E402


class PreviewPolicy(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.old_rt = os.environ.get("XDG_RUNTIME_DIR")
        os.environ["XDG_RUNTIME_DIR"] = str(self.root)

    def tearDown(self):
        if self.old_rt is None:
            os.environ.pop("XDG_RUNTIME_DIR", None)
        else:
            os.environ["XDG_RUNTIME_DIR"] = self.old_rt
        self.tmp.cleanup()

    def test_privacy_flag(self):
        profile = self.root / "privacy.json"
        self.assertFalse(pp.privacy_enabled(profile))
        (self.root / "mephistoos-privacy.on").write_text("")
        self.assertTrue(pp.privacy_enabled(profile))

    def test_private_apps_defaults_and_probe(self):
        profile = self.root / "missing.json"
        apps = pp.private_apps(profile)
        self.assertIn("discord", apps)
        self.assertIn("mephisto-probe-private", apps)
        self.assertNotIn("mephisto-probe-private", pp.private_apps(profile, include_probe=False))
        self.assertEqual(apps, sorted(set(apps)))

    def test_private_apps_reads_profile_and_respects_toggles(self):
        profile = self.root / "privacy.json"
        profile.write_text(json.dumps({"apps": [
            {"id": "discord", "on": True},
            {"id": "telegram", "on": False},
            {"id": "helium", "on": True},
            {"on": True},
        ]}))
        apps = pp.private_apps(profile, include_probe=False)
        self.assertEqual(apps, ["discord", "helium"])

    def test_private_apps_hides_shown_apps(self):
        profile = self.root / "privacy.json"
        profile.write_text(json.dumps({"apps": [{"id": "discord"}, {"id": "helium"}]}))
        rt = self.root / "mephistoos"
        rt.mkdir()
        (rt / "privacy-shown.json").write_text(json.dumps({"shown": ["discord"]}))
        self.assertEqual(pp.private_apps(profile, include_probe=False), ["helium"])

        # malformed shown file is ignored, not fatal
        (rt / "privacy-shown.json").write_text("{broken")
        self.assertEqual(pp.private_apps(profile, include_probe=False), ["discord", "helium"])

    def test_materialize_shaders_resolves_relative_paths(self):
        tpl_dir = self.root / "tpl"
        tpl_dir.mkdir()
        rules = (
            '[[effects.preset.a]]\n'
            '    shader = "shaders/a.frag"\n'
            '[[effects.preset.b]]\n'
            'shader = "/abs/b.frag"\n'
        )
        out = pp.materialize_shaders(rules, tpl_dir)
        self.assertIn(json.dumps(str((tpl_dir / "shaders/a.frag").resolve())), out)
        self.assertIn('shader = "/abs/b.frag"', out)
        self.assertIn("    shader = ", out)  # indentation kept


if __name__ == "__main__":
    unittest.main()
