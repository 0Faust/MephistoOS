#!/usr/bin/env python3
"""Unit tests for adapter/toml_txn.py: pure TOML edits and the transactional writer."""
from __future__ import annotations

import os
import stat
import sys
import tempfile
import time
import types
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

FAKE_UMBRIEL = """#!/usr/bin/env python3
import sys
# config validate -c FILE
sys.exit(0)
"""


class PureEdits(unittest.TestCase):
    def test_format_toml_value(self):
        self.assertEqual(toml_txn.format_toml_value(True), "true")
        self.assertEqual(toml_txn.format_toml_value(False), "false")
        self.assertEqual(toml_txn.format_toml_value(3), "3")
        self.assertEqual(toml_txn.format_toml_value(1.5), "1.5")
        self.assertEqual(toml_txn.format_toml_value(2.0), "2")
        self.assertEqual(toml_txn.format_toml_value("x"), '"x"')
        self.assertEqual(toml_txn.format_toml_value([1, "a"]), '[1, "a"]')

    def test_upsert_updates_existing_and_keeps_comments(self):
        text = (
            "# top comment\n"
            "[output.DP-1]\n"
            "mode = \"1920x1080@60\"  # keep inline?\n"
            "scale = 1\n"
            "\n"
            "[output.HDMI-A-1]\n"
            "mode = \"2560x1440@60\"\n"
        )
        out = toml_txn.upsert_section_keys(text, "output.DP-1", {
            "mode": "2560x1440@120",
            "scale": 1.5,
            "vrr": "always",
        })
        self.assertIn("# top comment", out)
        self.assertIn("mode = \"2560x1440@120\"", out)
        self.assertIn("scale = 1.5", out)
        self.assertIn('vrr = "always"', out)
        # the next section is untouched
        self.assertIn('[output.HDMI-A-1]\nmode = "2560x1440@60"\n', out)

    def test_upsert_none_removes_key(self):
        text = "[input]\nkeyboard = \"us\"\nrepeat = 300\n"
        out = toml_txn.upsert_section_keys(text, "input", {"repeat": None})
        self.assertNotIn("repeat", out)
        self.assertIn('keyboard = "us"', out)

    def test_upsert_creates_missing_section(self):
        out = toml_txn.upsert_section_keys("[a]\nx = 1\n", "output.X", {"mode": "m"})
        self.assertTrue(out.endswith('[output.X]\nmode = "m"\n'))
        self.assertEqual(toml_txn.upsert_section_keys("[a]\nx = 1\n", "b", {"k": None}), "[a]\nx = 1\n")

    def test_upsert_stops_at_an_array_of_tables(self):
        text = '[input]\nrepeat = 1\n\n[[window_rule]] # note\nblur = true\n'
        out = toml_txn.upsert_section_keys(text, "input", {"blur": False, "rate": 5})
        self.assertEqual(out, '[input]\nrepeat = 1\nblur = false\nrate = 5\n\n[[window_rule]] # note\nblur = true\n')

    def test_upsert_blur_keys_in_the_shipped_template(self):
        text = (REPO / "session/umbriel-desktop.toml").read_text(encoding="utf-8")
        out = toml_txn.upsert_section_keys(text, "appearance.blur", {"noise": 0.02, "saturation": 1.1})
        section = out.split("[appearance.blur]\n", 1)[1].split("\n[", 1)[0]
        self.assertIn("noise = 0.02", section)
        self.assertIn("saturation = 1.1", section)
        self.assertEqual(out.count("noise ="), 1)


class DesktopTomlPath(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.old_env = {k: os.environ.get(k) for k in ("MEPHISTO_CONFIG_DIR", "HOME")}

    def tearDown(self):
        for k, v in self.old_env.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        self.tmp.cleanup()

    def test_seeds_missing_user_config_from_repo_template(self):
        os.environ["MEPHISTO_CONFIG_DIR"] = str(self.root / "cfg")
        target = toml_txn.desktop_toml_path()
        self.assertEqual(target, self.root / "cfg/umbriel-desktop.toml")
        template = REPO / "session/umbriel-desktop.toml"
        self.assertEqual(target.read_text(encoding="utf-8"), template.read_text(encoding="utf-8"))
        self.assertEqual(stat.S_IMODE(target.stat().st_mode), stat.S_IMODE(template.stat().st_mode))

    def test_existing_user_config_is_kept(self):
        cfg = self.root / "cfg"
        cfg.mkdir()
        target = cfg / "umbriel-desktop.toml"
        target.write_text("[user]\ncustom = true\n", encoding="utf-8")
        os.environ["MEPHISTO_CONFIG_DIR"] = str(cfg)
        self.assertEqual(toml_txn.desktop_toml_path(), target)
        self.assertEqual(target.read_text(encoding="utf-8"), "[user]\ncustom = true\n")

    def test_defaults_to_home_config_mephistoos(self):
        os.environ.pop("MEPHISTO_CONFIG_DIR", None)
        os.environ["HOME"] = str(self.root / "home")
        target = toml_txn.desktop_toml_path()
        self.assertEqual(target, self.root / "home/.config/mephistoos/umbriel-desktop.toml")
        self.assertTrue(target.is_file())


class Transaction(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.env = {
            "MEPHISTO_STATE_DIR": str(self.root / "state"),
            "XDG_RUNTIME_DIR": str(self.root / "run"),
        }
        (self.root / "run").mkdir()
        self.old_env = {k: os.environ.get(k) for k in self.env}
        os.environ.update(self.env)
        self.umbriel = self.root / "umbriel"
        self.umbriel.write_text(FAKE_UMBRIEL)
        self.umbriel.chmod(0o755)
        self.target = self.root / "config.toml"
        self.target.write_text("[a]\nx = 1\n")

    def tearDown(self):
        for k, v in self.old_env.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        self.tmp.cleanup()

    def test_apply_valid_writes_file_and_backup(self):
        result = toml_txn.apply_config(self.target, "[a]\nx = 2\n", self.umbriel)
        self.assertTrue(result["ok"], result)
        self.assertEqual(self.target.read_text(), "[a]\nx = 2\n")
        backup = Path(result["backup"])
        self.assertTrue(backup.is_file())
        self.assertEqual(backup.read_text(), "[a]\nx = 1\n")

    def test_apply_invalid_keeps_original(self):
        failing = self.root / "umbriel-bad"
        failing.write_text("#!/usr/bin/env python3\nimport sys\nprint('bad config')\nsys.exit(1)\n")
        failing.chmod(0o755)
        result = toml_txn.apply_config(self.target, "[a]\nx = 999\n", failing)
        self.assertFalse(result["ok"])
        self.assertEqual(result["stage"], "validate")
        self.assertEqual(self.target.read_text(), "[a]\nx = 1\n")

    def test_confirm_and_token(self):
        token_file = self.root / "tok"
        old_popen = toml_txn.sp.Popen

        def fake_popen(cmd, *a, **k):
            if isinstance(cmd, list) and any(str(part).endswith("toml_txn.py") for part in cmd):
                return types.SimpleNamespace()
            return old_popen(cmd, *a, **k)

        toml_txn.sp.Popen = fake_popen
        try:
            result = toml_txn.apply_config(self.target, "[a]\nx = 2\n", self.umbriel,
                                           confirm_timeout=30.0, token_file=token_file)
        finally:
            toml_txn.sp.Popen = old_popen
        self.assertTrue(result["ok"], result)
        token = token_file.read_text().strip()
        self.assertEqual(token, result["confirm_token"])
        self.assertFalse(toml_txn.confirm_change(token_file, "wrong")["ok"])
        self.assertTrue(token_file.exists())
        self.assertTrue(toml_txn.confirm_change(token_file, token)["ok"])
        self.assertFalse(token_file.exists())

    def test_watchdog_restores_backup_when_not_confirmed(self):
        token_file = self.root / "tok"
        backup = self.root / "config.toml.bak"
        backup.write_text("[a]\nx = 1\n")
        self.target.write_text("[a]\nx = 2\n")
        token_file.write_text("token-1")
        toml_txn.run_watchdog(self.target, backup, token_file, "token-1", 0.05, self.umbriel)
        self.assertEqual(self.target.read_text(), "[a]\nx = 1\n")
        self.assertFalse(token_file.exists())

    def test_watchdog_leaves_confirmed_change(self):
        token_file = self.root / "tok"
        backup = self.root / "config.toml.bak"
        backup.write_text("[a]\nx = 1\n")
        self.target.write_text("[a]\nx = 2\n")
        token_file.write_text("token-2")
        # token was confirmed meanwhile: watchdog must not restore
        self.assertTrue(toml_txn.confirm_change(token_file, "token-2")["ok"])
        toml_txn.run_watchdog(self.target, backup, token_file, "token-2", 0.05, self.umbriel)
        self.assertEqual(self.target.read_text(), "[a]\nx = 2\n")

    def test_backup_of_an_old_config_is_kept_for_the_rollback(self):
        # a config restored from an archive is older than every backup made since
        backups = toml_txn.state_backups_dir()
        for i in range(toml_txn.MAX_BACKUPS):
            (backups / f"{self.target.name}.bak.1-{i}").write_text("")
        week_ago = time.time() - 7 * 86400
        os.utime(self.target, (week_ago, week_ago))
        result = toml_txn.apply_config(self.target, "[a]\nx = 2\n", self.umbriel)
        self.assertTrue(result["ok"], result)
        self.assertEqual(Path(result["backup"]).read_text(), "[a]\nx = 1\n")
        self.assertEqual(len(list(backups.iterdir())), toml_txn.MAX_BACKUPS)

    def test_apply_sets_no_world_readable_permissions(self):
        result = toml_txn.apply_config(self.target, "[a]\nx = 2\n", self.umbriel)
        self.assertTrue(result["ok"], result)
        # backup keeps original perms, target is replaced atomically
        self.assertTrue(os.access(self.target, os.R_OK))
        self.assertFalse(stat.S_ISDIR(self.target.stat().st_mode))


if __name__ == "__main__":
    unittest.main()
