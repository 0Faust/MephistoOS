#!/usr/bin/env python3
"""Unit tests for adapter/mephisto_outputs.py (formatting and TOML merge)."""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "adapter"))
import mephisto_outputs as mo


class OutputFormatting(unittest.TestCase):
    def test_disabled_output(self):
        block = mo.format_output_block("DP-1", {"off": True})
        self.assertEqual(block, "[output.DP-1]\nenabled = false\n")

    def test_full_block(self):
        block = mo.format_output_block("DP-1", {
            "mode": "2560x1440@120",
            "scale": 1.25,
            "vrr": True,
            "hdr": "auto",
            "transform": "90",
            "x": 1920.4,
            "y": 0,
        })
        self.assertIn('[output.DP-1]\n', block)
        self.assertIn('mode = "2560x1440@120"', block)
        self.assertIn("scale = 1.25", block)
        self.assertIn('vrr = "always"', block)
        self.assertIn('hdr = "auto"', block)
        self.assertIn('transform = "90"', block)
        self.assertIn("position = [1920, 0]", block)

    def test_bool_and_fallback_values(self):
        updates = mo.output_updates({"vrr": False, "hdr": True, "scale": "1.50"})
        self.assertEqual(updates["vrr"], "disabled")
        self.assertEqual(updates["hdr"], "on")
        self.assertEqual(updates["scale"], 1.5)
        weird = mo.output_updates({"vrr": "bogus", "hdr": "bogus", "transform": "normal"})
        self.assertEqual(weird["vrr"], "disabled")
        self.assertEqual(weird["hdr"], "off")
        self.assertIsNone(weird["transform"])

    def test_update_toml_outputs_merges_and_preserves_other_sections(self):
        text = (
            "# desktop config\n"
            "[input]\n"
            "repeat = 300\n"
            "\n"
            "[output.DP-1]\n"
            "mode = \"1920x1080@60\"\n"
            "scale = 1\n"
        )
        out = mo.update_toml_outputs(text, {
            "DP-1": {"mode": "2560x1440@120", "scale": 1.5, "vrr": True},
            "HDMI-A-1": {"off": True},
        })
        self.assertIn("# desktop config", out)
        self.assertIn("[input]\nrepeat = 300", out)
        self.assertIn('mode = "2560x1440@120"', out)
        self.assertIn("scale = 1.5", out)
        # disabled output carries only enabled = false
        self.assertIn("[output.HDMI-A-1]\nenabled = false", out)
        # fresh section for previously unknown output
        self.assertEqual(out.count("[output.DP-1]"), 1)


class BatteryRate(unittest.TestCase):
    """`rate`: the mode held over the config file while the charger is out"""

    def rate(self, payload, now):
        calls = []

        def run(cmd, **_):
            calls.append(cmd[2:])
            return SimpleNamespace(returncode=0, stdout=json.dumps(now), stderr="")

        with tempfile.TemporaryDirectory() as d:
            toml = Path(d) / "u.toml"
            toml.write_text('[output.eDP-1]\nmode = "1920x1080@144"\n')
            with mock.patch.object(mo, "RUNTIME_TOML", toml), mock.patch.object(mo.sp, "run", run), \
                    mock.patch.object(mo.toml_txn, "discover_umbriel_socket", lambda: "/x.sock"):
                result = mo.hold_rate(payload)
            self.assertEqual(toml.read_text(), '[output.eDP-1]\nmode = "1920x1080@144"\n')
        return result, [c for c in calls if c[0] != "get"]

    def test_holds_and_tells_the_configured_mode(self):
        r, calls = self.rate({"output": "eDP-1", "mode": "1920x1080@60.019"}, {"override": False, "value": "1920x1080@144"})
        self.assertEqual(calls, [["set", "output.eDP-1.mode", '"1920x1080@60.019"']])
        self.assertEqual(r, {"ok": True, "held": True, "configured": "1920x1080@144"})

    def test_held_already(self):
        r, calls = self.rate({"output": "eDP-1", "mode": "1920x1080@60.019"}, {"override": True, "value": "1920x1080@60.019"})
        self.assertEqual(calls, [])
        self.assertTrue(r["held"])

    def test_lets_go_only_of_what_is_held(self):
        self.assertEqual(self.rate({"output": "eDP-1", "mode": ""}, {"override": True, "value": "1920x1080@60.019"})[1], [["unset", "output.eDP-1.mode"]])
        self.assertEqual(self.rate({"output": "eDP-1", "mode": ""}, {"override": False, "value": "1920x1080@144"})[1], [])

    def test_strange_input_is_refused(self):
        for bad in ({"output": "a.b", "mode": ""}, {"output": "", "mode": ""}, {"output": "eDP-1", "mode": '60"'}):
            with self.assertRaises(ValueError):
                self.rate(bad, {"override": False})


if __name__ == "__main__":
    unittest.main()
