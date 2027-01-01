import importlib.util
import pathlib
import unittest

from PIL import Image


def _load_module():
    path = pathlib.Path(__file__).resolve().parents[1] / "scripts" / "wallpaper-color.py"
    spec = importlib.util.spec_from_file_location("wallpaper_color", path)
    mod = importlib.util.module_from_spec(spec)
    assert spec and spec.loader
    spec.loader.exec_module(mod)
    return mod


class WallpaperColorOklchTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = _load_module()

    def test_two_tone_wallpaper_extracts_warm_and_cool_clusters(self):
        img = Image.new("RGB", (120, 80), (185, 42, 48))
        for y in range(20, 60):
            for x in range(85, 115):
                img.putpixel((x, y), (45, 200, 215))
        out = self.mod.extract_palette(img)
        self.assertRegex(out["accent"], r"^#[0-9a-f]{6}$")
        self.assertRegex(out["accent2"], r"^#[0-9a-f]{6}$")
        r1, g1, b1 = (int(out["accent"][i : i + 2], 16) for i in (1, 3, 5))
        r2, g2, b2 = (int(out["accent2"][i : i + 2], 16) for i in (1, 3, 5))
        _, c1, h1 = self.mod.rgb_to_oklch(r1, g1, b1)
        _, c2, h2 = self.mod.rgb_to_oklch(r2, g2, b2)
        self.assertGreater(c1, 0.08)
        self.assertGreater(c2, 0.07)
        self.assertGreaterEqual(self.mod._hue_dist(h1, h2), 50.0)

    def test_monochrome_wallpaper_uses_safe_fallback(self):
        img = Image.new("RGB", (64, 64), (110, 110, 110))
        out = self.mod.extract_palette(img)
        self.assertRegex(out["accent"], r"^#[0-9a-f]{6}$")
        self.assertRegex(out["accent2"], r"^#[0-9a-f]{6}$")
        self.assertNotEqual(out["accent"], out["accent2"])

    def test_dark_and_bright_wallpapers_stay_readable(self):
        for rgb in ((8, 6, 10), (248, 246, 250)):
            img = Image.new("RGB", (64, 64), rgb)
            out = self.mod.extract_palette(img)
            r, g, b = (int(out["accent"][i : i + 2], 16) for i in (1, 3, 5))
            L, _, _ = self.mod.rgb_to_oklch(r, g, b)
            self.assertGreaterEqual(L, 0.60)
            self.assertLessEqual(L, 0.85)

    def test_wall_tones(self):
        img = Image.new("RGB", (120, 80), (24, 34, 78))
        img.paste((210, 40, 40), (0, 0, 30, 30))
        img.paste((240, 200, 60), (60, 0, 80, 20))
        ground, *bright = self.mod.wall_tones(img)
        hue = lambda c: self.mod.rgb_to_oklch(*(int(c[i : i + 2], 16) for i in (1, 3, 5)))[2]  # noqa: E731
        self.assertEqual(len(bright), 3)
        self.assertLess(self.mod._hue_dist(hue(ground), self.mod.rgb_to_oklch(24, 34, 78)[2]), 15)
        for rgb in ((210, 40, 40), (240, 200, 60)):
            self.assertTrue(any(self.mod._hue_dist(hue(c), self.mod.rgb_to_oklch(*rgb)[2]) < 15 for c in bright), rgb)
        for rgb in ((110, 110, 110), (0, 0, 0), (255, 255, 255)):
            tones = self.mod.wall_tones(Image.new("RGB", (64, 64), rgb))
            self.assertEqual(len(tones), 4)
        one = self.mod.wall_tones(Image.new("RGB", (64, 64), (200, 30, 30)))
        self.assertEqual(len(set(one)), 4)


if __name__ == "__main__":
    unittest.main()
