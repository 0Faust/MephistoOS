"""The five themes' own cursor sets: complete, pointing where they look to, built again when
the pictures or the wallpaper's colour change."""
import importlib.util
import os
import struct
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO = Path(__file__).resolve().parents[2]
THEMES = {"classic", "relic", "mephisto", "serp", "mosaic"}
SKINS = THEMES | {t + "-dark" for t in THEMES}
# what toolkits and the compositor ask for by name (CSS, and X11's older names)
NEEDED = """default pointer text vertical-text wait progress grab grabbing crosshair cell move all-scroll help copy alias
context-menu not-allowed no-drop zoom-in zoom-out col-resize row-resize n-resize e-resize s-resize w-resize ne-resize
nw-resize se-resize sw-resize ew-resize ns-resize nesw-resize nwse-resize left_ptr hand2 xterm watch left_ptr_watch
closedhand openhand fleur sb_h_double_arrow sb_v_double_arrow top_left_corner bottom_right_corner""".split()


def images(path):
    data = path.read_bytes()
    _, head, _, count = struct.unpack("<4s3I", data[:16])
    for i in range(count):
        _, nominal, at = struct.unpack("<3I", data[head + 12 * i:head + 12 * i + 12])
        _, _, _, _, w, h, xh, yh, delay = struct.unpack("<9I", data[at:at + 36])
        yield nominal, w, h, xh, yh, delay, data[at + 36:at + 36 + w * h * 4]


class CursorSets(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        home = Path(cls.tmp.name)
        with mock.patch.dict(os.environ, {"HOME": str(home), "MEPHISTO_CACHE_DIR": str(home / "cache")}):
            spec = importlib.util.spec_from_file_location("cursors", REPO / "shell/scripts/cursors.py")
            cls.m = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(cls.m)
        cls.sets = {e.get("art", e["skin"]): e for e in cls.m.CATALOG if e.get("skin")}
        for e in cls.sets.values():
            cls.m.build_bundled(e, accent="#3366cc")

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def folder(self, skin):
        return self.m.ICONS / self.sets[skin]["theme"] / "cursors"

    def test_every_theme_has_one(self):
        self.assertEqual(set(self.sets), SKINS)
        self.assertEqual(len({e["theme"] for e in self.sets.values()}), 10)

    def test_every_name_is_there(self):
        for skin in SKINS:
            for name in NEEDED:
                self.assertTrue((self.folder(skin) / name).is_file(), f"{skin}: {name}")

    def test_sizes_and_hot_spots(self):
        for skin in SKINS:
            for f in self.folder(skin).iterdir():
                if f.is_symlink():
                    continue
                got = list(images(f))
                self.assertEqual({g[0] for g in got}, {24, 32, 36, 48, 64, 72, 96}, f"{skin}/{f.name}")
                for nominal, w, h, xh, yh, delay, px in got:
                    self.assertTrue(xh < w and yh < h)
                    self.assertTrue(any(px[3::4]), f"{skin}/{f.name} {nominal}: empty")
                if len(got) > 7:
                    self.assertTrue(all(g[5] for g in got), f"{skin}/{f.name}: frames without a delay")

    def test_the_arrow_points_with_its_tip(self):
        for skin in SKINS:
            for nominal, w, _h, xh, yh, _d, px in images(self.folder(skin) / "default"):
                near = 2 * nominal / 24
                solid = [(i % w, i // w) for i in range(len(px) // 4) if px[i * 4 + 3] > 127]
                self.assertTrue(any(abs(x - xh) <= near and abs(y - yh) <= near for x, y in solid), f"{skin} {nominal}")
                # and nothing of the arrow sticks out above it
                self.assertGreaterEqual(min(x + y for x, y in solid), xh + yh - 2 * near, f"{skin} {nominal}")

    def test_the_colour_follows_the_wallpaper(self):
        for skin in ("serp", "mosaic", "serp-dark", "mosaic-dark"):
            e = self.sets[skin]
            path = self.folder(skin) / "wait"
            before = path.read_bytes()
            self.assertEqual(self.m.installed_mark(e["theme"]), (self.m.bundled_mark(skin), "#3366cc"))
            self.m.build_bundled(e, accent="#cc3333")
            self.assertNotEqual(path.read_bytes(), before)
            px = b"".join(g[6] for g in images(path) if g[0] == 48)
            self.assertGreater(sum(px[2::4]), sum(px[0::4]), f"{skin}: red is not red")
            self.assertEqual(self.m.installed_mark(e["theme"])[1], "#cc3333")

    def test_dark_is_dark(self):
        def body(skin):     # the middle of the arrow
            _, w, _, xh, yh, _, px = next(g for g in images(self.folder(skin) / "default") if g[0] == 48)
            at = ((yh + 16) * w + xh + 6) * 4
            return sum(px[at:at + 3]) / 3
        for theme in THEMES:
            self.assertLess(body(theme + "-dark"), 90, theme)
            self.assertGreater(body(theme), 150, theme)

    def test_a_dark_colour_stays_visible(self):
        r, g, b = self.m.visible_accent("#000010")
        self.assertGreater(.299 * r + .587 * g + .114 * b, 100)
        self.assertEqual(self.m.visible_accent("#ffcc88"), (255, 204, 136))

    def test_old_pictures_are_noticed(self):
        e = self.sets["relic"]
        index = self.m.ICONS / e["theme"] / "index.theme"
        item = lambda: next(i for i in self.m.listing()["catalog"] if i["id"] == e["id"])
        with mock.patch.object(self.m, "status", lambda: {}):
            self.assertFalse(item()["stale"])
            self.assertTrue(Path(item()["preview"]).is_file())
            index.write_text(index.read_text().replace("Build=", "Build=0"))
            self.assertTrue(item()["stale"])

    def test_the_shell_knows_them(self):
        qml = (REPO / "shell/services/Cursors.qml").read_text(encoding="utf-8")
        for e in self.sets.values():
            self.assertIn(f'"skin-{e["skin"]}"', qml)
            self.assertIn(f'"{e["skin"]}"', qml)
        first = self.sets["classic"]["theme"]
        self.assertIn(f'theme = "{first}"', (REPO / "session/umbriel-desktop.toml").read_text(encoding="utf-8"))
        self.assertIn(f"apply {first} 36", (REPO / "install.sh").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
