#!/usr/bin/env python3
"""The three colours of a wallpaper for Mosaic's widgets (wallpaper-color.py --panes)."""
from __future__ import annotations

import colorsys
import importlib.util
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


if __name__ == "__main__":
    unittest.main()
