#!/usr/bin/env python3
"""services/BatteryRules.js: the calm refresh rate and the brightness off the charger."""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]
RULES = SHELL / "services/BatteryRules.js"


def modes(*rates, current=0, size=(1920, 1080)):
    return [{"width": size[0], "height": size[1], "refresh_rate": r, "current": i == current} for i, r in enumerate(rates)]


@unittest.skipUnless(shutil.which("node"), "needs node")
class Rules(unittest.TestCase):
    def run_js(self, expr):
        src = re.sub(r"^\.pragma library", "", RULES.read_text(encoding="utf-8"), flags=re.M)
        r = subprocess.run(["node", "-e", f"{src}\nconsole.log(JSON.stringify({expr}))"], capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        return json.loads(r.stdout)

    def calm(self, m):
        return self.run_js(f"calmMode({json.dumps(m)})")

    def test_the_rate_nearest_60_at_the_same_size(self):
        self.assertEqual(self.calm(modes(144003, 60019)), "1920x1080@60.019")
        self.assertEqual(self.calm(modes(165000, 48000, 59940, 120000)), "1920x1080@59.940")

    def test_the_same_answer_when_it_already_runs_at_60(self):
        self.assertEqual(self.calm(modes(144003, 60019, current=1)), "1920x1080@60.019")

    def test_nothing_to_calm(self):
        self.assertEqual(self.calm(modes(60000)), "")
        self.assertEqual(self.calm(modes(144000, 120000)), "")
        self.assertEqual(self.calm([]), "")
        other = modes(144000) + [{"width": 1280, "height": 720, "refresh_rate": 60000, "current": False}]
        self.assertEqual(self.calm(other), "")

    def test_the_laptops_own_screen(self):
        self.assertEqual(self.run_js('innerName(["HDMI-A-1","eDP-1"])'), "eDP-1")
        self.assertEqual(self.run_js('innerName(["HDMI-A-1","DP-2"])'), "")

    def test_what_a_monitor_change_saves_while_the_rate_is_held(self):
        calm = '"1920x1080@60.019"'
        self.assertEqual(self.run_js(f'keptMode("1920x1080@60.019",{calm},"1920x1080@144")'), {"mode": "1920x1080@144", "own": False})
        self.assertEqual(self.run_js(f'keptMode("1920x1080@144.003",{calm},"1920x1080@144")'), {"mode": "1920x1080@144.003", "own": True})
        # no rate in the settings: none is written, the screen keeps its preferred one
        self.assertEqual(self.run_js(f'keptMode("1920x1080@60.019",{calm},"")'), {"mode": "", "own": False})

    def test_brightness_only_goes_down_and_comes_back(self):
        held = self.run_js("dimmed(96000,47040)")
        self.assertEqual(held, {"before": 96000, "set": 47040})
        self.assertIsNone(self.run_js("dimmed(30000,47040)"))
        self.assertIsNone(self.run_js("dimmed(47040,47040)"))
        self.assertEqual(self.run_js(f"restored({json.dumps(held)},47040)"), 96000)

    def test_a_brightness_set_by_hand_stays(self):
        self.assertEqual(self.run_js('restored({"before":96000,"set":47040},60000)'), -1)
        self.assertEqual(self.run_js("restored(null,60000)"), -1)
        self.assertEqual(self.run_js('restored({"before":"x","set":1},1)'), -1)


class Wiring(unittest.TestCase):
    def test_the_old_dead_switch_is_gone(self):
        for f in SHELL.rglob("*.qml"):
            self.assertNotIn("laptop.batteryHz", f.read_text(encoding="utf-8"), f)

    def test_the_switch_is_in_every_battery_panel(self):
        for f in ("modules/bar/parts/BatteryButton.qml", "modules/bar/parts/MosaicBattery.qml", "modules/serp/panels/SerpQuickPanel.qml", "modules/settings/catalog/Battery.qml"):
            self.assertIn("Config.laptop.batteryRate", (SHELL / f).read_text(encoding="utf-8"), f)


if __name__ == "__main__":
    unittest.main()
