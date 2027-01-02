#!/usr/bin/env python3
"""window-config.py: the task manager's floating rule — written, read back, replaced, removed."""
from __future__ import annotations

import importlib.util
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/window-config.py"
sys.path.insert(0, str(SCRIPT.parent))
spec = importlib.util.spec_from_file_location("window_config", SCRIPT)
wc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(wc)

BASE = "[layout]\ngap = 8\n"


def want(w="fixed 1200", h="fixed 760", place="center"):
    return {"appIds": ["mephistoos.taskmgr", "org.gnome.SystemMonitor"], "width": w, "height": h, "place": place}


class TaskManagerRule(unittest.TestCase):
    def test_round_trip(self):
        for s in (want(), want("proportion 0.4", "proportion 0.9", "corner")):
            text = wc.set_taskmgr_rule(BASE, s)
            self.assertEqual(list(wc.taskmgr_spec(text).items()), list(s.items()))
            self.assertEqual(wc.set_taskmgr_rule(text, s), text)
            self.assertEqual(len(tomllib.loads(text)["window_rule"]), 1)
            self.assertEqual(wc.set_taskmgr_rule(text, None), BASE)

    def test_keeps_what_follows(self):
        text = wc.set_taskmgr_rule(BASE, want()) + "\n[[window_rule]]\nmatch.app_id = \"x\"\n"
        text = wc.set_taskmgr_rule(text, want(place="corner"))
        self.assertEqual(len(tomllib.loads(text)["window_rule"]), 2)

    def test_refuses_nonsense(self):
        for bad in ({}, want("fixed 5"), want("fixed 900", "proportion 0.5"), {**want(), "appIds": ["a\nb"]}):
            with self.assertRaises(ValueError):
                wc.set_taskmgr_rule(BASE, bad)

    @unittest.skipUnless(shutil.which("umbriel"), "no umbriel")
    def test_umbriel_takes_it(self):
        with tempfile.TemporaryDirectory() as tmp:
            for s in (want(), want("proportion 0.4", "proportion 0.9", "corner")):
                f = Path(tmp) / "c.toml"
                f.write_text(wc.set_taskmgr_rule(BASE, s))
                r = subprocess.run(["umbriel", "config", "validate", "-c", str(f)], capture_output=True, text=True)
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)


if __name__ == "__main__":
    unittest.main()
