#!/usr/bin/env python3
"""services/WellbeingLines.js: the old second counter's days join the one that stays."""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import unittest
from pathlib import Path

LINES = Path(__file__).resolve().parents[1] / "services/WellbeingLines.js"


@unittest.skipUnless(shutil.which("node"), "needs node")
class Merge(unittest.TestCase):
    def merge(self, days, old):
        src = re.sub(r"^\.pragma library", "", LINES.read_text(encoding="utf-8"), flags=re.M)
        r = subprocess.run(["node", "-e", f"{src}\nconst d={json.dumps(days)};console.log(JSON.stringify([merge(d,{json.dumps(old)}),d]))"],
                           capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        return json.loads(r.stdout)

    def test_only_the_days_it_lacks(self):
        took, days = self.merge({"2026-12-02": {"s": 50, "h": [50]}, "2026-12-03": {"s": 0, "h": [], "water": 2}},
                                {"2026-12-01": {"kitty": 60, "foot": 30}, "2026-12-02": {"kitty": 999}, "2026-12-03": {"a": 5}, "junk": {"a": 1}, "2026-12-04": {}})
        self.assertTrue(took)
        self.assertEqual(days["2026-12-01"], {"h": [], "s": 90, "apps": {"kitty": 60, "foot": 30}})
        self.assertEqual(days["2026-12-02"], {"s": 50, "h": [50]})
        self.assertEqual(days["2026-12-03"], {"s": 5, "h": [], "water": 2, "apps": {"a": 5}})
        self.assertEqual(sorted(days), ["2026-12-01", "2026-12-02", "2026-12-03"])

    def test_nothing_to_take(self):
        self.assertEqual(self.merge({}, None), [False, {}])
        self.assertEqual(self.merge({"2026-12-02": {"s": 5}}, {"2026-12-02": {"a": 9}})[0], False)


if __name__ == "__main__":
    unittest.main()
