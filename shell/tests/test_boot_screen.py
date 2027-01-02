#!/usr/bin/env python3
"""The boot screen (modules/y2k/BootScreen): there from the shell's first moment, one look per theme."""
from __future__ import annotations

import json
import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]
Y2K = SHELL / "modules/y2k"
LOOKS = {"serp": "modules/serp/SerpBoot.qml", "mosaic": "modules/y2k/MosaicBoot.qml", "relic": "modules/y2k/RelicBoot.qml",
         "mephisto": "modules/y2k/MephistoBoot.qml", "classic": "modules/y2k/ClassicBoot.qml"}


def read(p):
    return (SHELL / p).read_text(encoding="utf-8")


class BootScreen(unittest.TestCase):
    def test_is_not_behind_a_loader(self):
        # it starts the login's show itself: a loader waiting for the show never built it, and
        # «Show it now» stood still on the first frame (2026-12-27 … 2027-01-02)
        root = read("shell.qml")
        self.assertRegex(root, r"(?m)^    BootScreen \{\}$")     # a direct child of ShellRoot
        for f in SHELL.rglob("*.qml"):
            if f.name != "shell.qml":
                self.assertNotRegex(f.read_text(encoding="utf-8"), r"\bBootScreen \{", str(f))

    def test_popups_wait_for_it(self):
        line = next(x for x in read("shell.qml").splitlines() if "Notifs.popups.length > 0" in x)
        self.assertIn("!Shell.bootOpen", line)
        self.assertIn("!Shell.bootCover", line)

    def test_every_theme_has_its_own_look(self):
        src = read("modules/y2k/BootScreen.qml")
        look = next(x for x in src.splitlines() if "property string look" in x)
        self.assertEqual({(Y2K / n).resolve() for n in re.findall(r'"([^"]+\.qml)"', look)}, {(SHELL / p).resolve() for p in LOOKS.values()})
        for p in LOOKS.values():
            text = read(p)
            for need in ("property real p:", "property string screenName", "property bool opensDesktop", "BootWords {"):
                self.assertIn(need, text, p)

    def test_shaders_are_compiled(self):
        for p in LOOKS.values():
            for frag in re.findall(r'"(shaders/[^"]+\.qsb)"', read(p)):
                qsb = (SHELL / p).parent / frag
                self.assertTrue(qsb.is_file(), qsb)
                self.assertTrue(qsb.with_suffix("").is_file(), f"no source of {qsb}")

    def test_the_greeting_can_be_switched_off(self):
        self.assertIn("Config.boot.greeting", read("modules/y2k/BootWords.qml"))
        self.assertIn("boot.greeting", read("modules/settings/catalog/Y2k.qml"))


class Sponsor(unittest.TestCase):
    def test_no_link_no_button(self):
        self.assertEqual(json.loads(read("data/sponsor.json")).get("donate"), "")
        self.assertIn('Telemetry.donateUrl !== ""', read("modules/settings/catalog/Sponsor.qml"))


if __name__ == "__main__":
    unittest.main()
