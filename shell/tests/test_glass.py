#!/usr/bin/env python3
"""Serpantinum's glass palette (config/Glass.js): every text and lit plate reads, whatever the wallpaper."""
import json
import re
import shutil
import subprocess
import unittest

from test_mosaic import ACCENTS, SHELL, contrast


@unittest.skipUnless(shutil.which("node"), "node is not installed")
class Glass(unittest.TestCase):
    def test_readable(self):
        tone = re.sub(r"^\.pragma.*$", "", (SHELL / "config/Mosaic.js").read_text(), flags=re.M)
        glass = re.sub(r"^\.(pragma|import).*$", "", (SHELL / "config/Glass.js").read_text(), flags=re.M)
        js = (f"const Tone = (() => {{{tone}\nreturn {{_hsl, _hex, _reading, contrast}};}})();\n{glass}\n"
              f"console.log(JSON.stringify({json.dumps(ACCENTS)}.flatMap(a => [true, false].map(n => [a, n, palette(a, n)]))));")
        out = json.loads(subprocess.run(["node", "-e", js], capture_output=True, text=True, check=True).stdout)
        for accent, night, p in out:
            with self.subTest(accent=accent, night=night):
                for name, c in p.items():
                    for x in c if name == "ansi" else [c]:
                        self.assertRegex(x, r"^#[0-9a-f]{6}$")
                for ground in ("face", "faceAlt"):
                    for ink in ("text", "textDim", "accent", "accent2"):
                        self.assertGreaterEqual(contrast(p[ink], p[ground]), 4.5, (ink, ground))
                for plate in ("accent", "accent2"):
                    self.assertGreaterEqual(contrast(p["selectText"], p[plate]), 4.5, plate)

    def test_wallpaper_tones(self):
        """The wallpaper's four colours: every pair of a ground and bright ones reads; junk gives null."""
        tone = re.sub(r"^\.pragma.*$", "", (SHELL / "config/Mosaic.js").read_text(), flags=re.M)
        glass = re.sub(r"^\.(pragma|import).*$", "", (SHELL / "config/Glass.js").read_text(), flags=re.M)
        sets = [",".join([g, *(ACCENTS[(i + k) % len(ACCENTS)] for k in (0, 1, 2))]) for i, g in enumerate(ACCENTS)]
        js = (f"const Tone = (() => {{{tone}\nreturn {{_hsl, _hex, _reading, contrast}};}})();\n{glass}\n"
              f"console.log(JSON.stringify([{json.dumps(sets)}.flatMap(a => [true, false].map(n => [a, n, wall(a, n)])), wall('', true), wall('#fff,red,x,y', true)]));")
        out, empty, junk = json.loads(subprocess.run(["node", "-e", js], capture_output=True, text=True, check=True).stdout)
        self.assertIsNone(empty)
        self.assertIsNone(junk)
        for tones, night, p in out:
            with self.subTest(tones=tones, night=night):
                for ground in ("face", "faceAlt"):
                    for ink in ("text", "textDim", "accent", "accent2", "accent3"):
                        self.assertGreaterEqual(contrast(p[ink], p[ground]), 4.5, (ink, ground))
                for plate in ("accent", "accent2"):
                    self.assertGreaterEqual(contrast(p["selectText"], p[plate]), 4.5, plate)


if __name__ == "__main__":
    unittest.main()
