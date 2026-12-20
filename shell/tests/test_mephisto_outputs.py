#!/usr/bin/env python3
"""Unit tests for adapter/mephisto_outputs.py (formatting and TOML merge)."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "adapter"))
import mephisto_outputs as mo  # noqa: E402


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


if __name__ == "__main__":
    unittest.main()
