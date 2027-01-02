#!/usr/bin/env python3
"""Mosaic's widgets as stained glass: the wallpaper's three colours (wallpaper-color.py --panes),
the panes' colours and a disk cut into panes (config/Panes.js)."""
from __future__ import annotations

import colorsys
import importlib.util
import json
import re
import shutil
import subprocess
import unittest
from pathlib import Path

from PIL import Image

SHELL = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("wallpaper_color", SHELL / "scripts/wallpaper-color.py")
wall = importlib.util.module_from_spec(spec)
spec.loader.exec_module(wall)


def hls(hexa):
    return colorsys.rgb_to_hls(*(int(hexa[i:i + 2], 16) / 255 for i in (1, 3, 5)))


def picture(ground, *spots):
    im = Image.new("RGB", (320, 180), ground)
    for colour, box in spots:
        im.paste(colour, box)
    return im


class Tones(unittest.TestCase):
    def hue(self, hexa):
        return round(hls(hexa)[0] * 360)

    def test_a_small_red_light_on_black_is_the_colour_and_the_second_is_a_cold_grey(self):
        a, b, c = wall.pane_tones(picture((6, 7, 10), ((200, 10, 15), (150, 120, 170, 180)), ((190, 196, 205), (150, 60, 170, 90))))
        self.assertTrue(self.hue(a) <= 15 or self.hue(a) >= 345, a)
        self.assertGreater(hls(a)[2], 0.5)
        self.assertLess(hls(b)[2], 0.25, "no colour that isn't in the picture")

    def test_two_colours_of_the_picture(self):
        a, b, _ = wall.pane_tones(picture((200, 130, 70), ((40, 60, 160), (0, 0, 320, 70))))
        self.assertLess(abs(self.hue(a) - 28), 15)
        self.assertLess(abs(self.hue(b) - 230), 15)

    def test_no_colour_at_all_is_a_calm_blue(self):
        for g in ((0, 0, 0), (255, 255, 255), (120, 120, 120)):
            a = wall.pane_tones(picture(g))[0]
            self.assertTrue(195 <= self.hue(a) <= 225, a)
            self.assertLess(hls(a)[2], 0.5)


@unittest.skipUnless(shutil.which("node"), "needs node")
class Panes(unittest.TestCase):
    def js(self, expr):
        src = re.sub(r"^\.pragma library", "", (SHELL / "config/Panes.js").read_text(encoding="utf-8"), flags=re.M)
        r = subprocess.run(["node", "-e", f"{src}\nconsole.log(JSON.stringify({expr}))"], capture_output=True, text=True, timeout=30)
        self.assertEqual(r.returncode, 0, r.stderr)
        return json.loads(r.stdout)

    def test_every_word_reads_on_every_pane_whatever_is_behind(self):
        bad = self.js("""(() => { const bad = [];
          for (let h = 0; h < 360; h += 15) for (const s of [0, 0.2, 0.5, 0.8]) for (const dark of [true, false]) for (const calm of [true, false]) for (const solid of [true, false]) {
            const t = hex(fromHsl(h, s, 0.5)), p = colours([t, t, t], dark, calm, solid);
            for (const k of ["a", "b", "c", "ta", "tb", "tc", "glass"]) for (const end of ["top", "end"]) for (const under of [WHITE, BLACK]) {
              const g = over(rgb(p[k][end]), p[k].alpha, under);
              for (const ink of ["ink", "dim"]) if (contrast(rgb(p[k][ink]), g) < 4.5) bad.push([h, s, dark, calm, solid, k, end, ink, contrast(rgb(p[k][ink]), g)]);
            }
            for (const ink of ["ink", "dim"]) if (contrast(rgb(p.ta[ink]), rgb(p.level)) < 4.5) bad.push(["level", h, s, dark, ink]);
            } return bad.slice(0, 5); })()""")
        self.assertEqual(bad, [])

    def test_solid_shows_nothing_through_and_junk_still_gives_colours(self):
        p = self.js('colours(["#c02020"], true, false, true)')
        self.assertEqual({p[k]["alpha"] for k in ("a", "ta", "glass")}, {1})
        self.assertEqual(len(self.js("colours(null, true, false, false).a.top")), 7)

    def test_a_disk_is_covered_once_and_areas_are_sizes(self):
        got = self.js('disk([{id:"games",size:248},{id:"system",size:82},{id:"video",size:36},{id:"photo",size:24}],606,996)')
        self.assertEqual([p["id"] for p in got], ["games", "system", "video", "photo", "free"])
        self.assertAlmostEqual(sum(p["w"] * p["h"] for p in got), 1, 5)
        for p in got:
            self.assertAlmostEqual(p["w"] * p["h"], p["size"] / 996, 5)

    def test_crumbs_and_the_uncounted_are_the_rest(self):
        got = {p["id"]: p["size"] for p in self.js('disk([{id:"games",size:300},{id:"music",size:3}],500,1000)')}
        self.assertEqual(got, {"games": 300, "rest": 200, "free": 500})

    def test_nothing_counted_yet_full_empty_and_unknown(self):
        self.assertEqual([p["id"] for p in self.js("disk([],600,1000)")], ["rest", "free"])
        self.assertEqual([p["id"] for p in self.js("disk([],0,1000)")], ["rest"])
        self.assertEqual([p["id"] for p in self.js("disk([],1000,1000)")], ["free"])
        self.assertEqual(self.js("disk([],0,0)"), [])

    def test_more_counted_than_used(self):
        got = self.js('disk([{id:"games",size:900}],800,1000)')
        self.assertAlmostEqual(next(p["size"] for p in got if p["id"] == "games"), 200)


if __name__ == "__main__":
    unittest.main()
