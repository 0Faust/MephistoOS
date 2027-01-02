#!/usr/bin/env python3
"""Mosaic theme: readable colours from any wallpaper accent, and the theme's name known everywhere."""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]
REPO = SHELL.parent
SKINS = ("classic", "relic", "mephisto", "serp", "mosaic")
ACCENTS = ["#000000", "#ffffff", "#808080", "#0a0a12", "#fffbe0", "#cb90ca", "#0078d7", "#ffff00", "#00ff00", "#ff0000",
           "#0000ff", "#3daee9"] + [f"#{r:02x}{g:02x}{b:02x}" for r in (20, 130, 240) for g in (20, 130, 240) for b in (20, 130, 240)]


def lum(c):
    v = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    v = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in v]
    return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]


def contrast(a, b):
    a, b = sorted((lum(a), lum(b)), reverse=True)
    return (a + 0.05) / (b + 0.05)


@unittest.skipUnless(shutil.which("node"), "node is not installed")
class Palette(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        src = re.sub(r"^\.pragma.*$", "", (SHELL / "config/Mosaic.js").read_text(), flags=re.M)
        js = src + f"\nconsole.log(JSON.stringify({json.dumps(ACCENTS)}.flatMap(a => [true, false].map(n => [a, n, palette(a, n), palette(a, n, true)]))));"
        both = json.loads(subprocess.run(["node", "-e", js], capture_output=True, text=True, check=True).stdout)
        cls.all, cls.glass = [x[:3] for x in both], [[*x[:2], x[3]] for x in both]

    def test_readable(self):
        for accent, night, p in self.all:
            for ink, ground in (("text", "face"), ("text", "faceAlt"), ("text", "sunken"), ("textDim", "face"),
                                ("textDim", "faceAlt"), ("selectText", "accent"), ("accent", "face"), ("text", "soft")):
                with self.subTest(accent=accent, night=night, pair=(ink, ground)):
                    self.assertGreaterEqual(contrast(p[ink], p[ground]), 4.5)

    def test_readable_on_glass(self):
        """over any wallpaper: the worst are a white and a black one"""
        def over(top, ground):      # "#aarrggbb" on "#rrggbb"
            a = int(top[1:3], 16) / 255
            return "#" + "".join(f"{round(int(top[i + 2:i + 4], 16) * a + int(ground[i:i + 2], 16) * (1 - a)):02x}" for i in (1, 3, 5))
        for accent, night, p in self.glass:
            for wall in ("#ffffff", "#000000", "#7a7a7a"):
                panel = over(p["panel"], wall)
                for ink, ground in (("text", panel), ("textDim", panel), ("text", over(p["card"], panel)), ("textDim", over(p["card"], panel)), ("text", over(p["softCard"], panel))):
                    with self.subTest(accent=accent, night=night, wall=wall, ink=ink, ground=ground):
                        self.assertGreaterEqual(contrast(p[ink], ground), 4.5)

    def test_glass_lets_the_wallpaper_through(self):
        for _, _, p in self.glass[:4]:
            self.assertLess(int(p["panel"][1:3], 16) / 255, 0.85)

    def test_dark_and_light(self):
        for accent, night, p in self.all:
            self.assertEqual(lum(p["face"]) < 0.1, night, accent)

    def test_has_every_role(self):
        theme = (SHELL / "config/Theme.qml").read_text()
        roles = set(re.findall(r"\bbase\.([A-Za-z0-9]+)", theme))
        for _, _, p in self.all[:2]:
            self.assertEqual(roles - set(p), set())
            self.assertEqual(len(p["ansi"]), 16)


@unittest.skipUnless(shutil.which("node"), "node is not installed")
class Tiles(unittest.TestCase):
    def pack(self, sizes, cols):
        src = re.sub(r"^\.pragma.*$", "", (SHELL / "config/Mosaic.js").read_text(), flags=re.M)
        out = subprocess.run(["node", "-e", src + f"\nconsole.log(JSON.stringify(pack({json.dumps(sizes)}, {cols})));"],
                             capture_output=True, text=True, check=True, timeout=10)
        return json.loads(out.stdout)

    def test_small_ones_fill_the_holes(self):
        got = self.pack([[2, 2], [4, 2], [2, 2], [1, 1], [1, 1], [1, 1], [1, 1], [2, 2]], 6)
        self.assertEqual(got, {"at": [[0, 0], [2, 0], [0, 2], [2, 2], [3, 2], [4, 2], [5, 2], [2, 3]], "rows": 5})

    def test_never_overlap(self):
        sizes = [[4, 2], [1, 1], [2, 2], [4, 2], [1, 1], [2, 2], [1, 1]] * 3
        got = self.pack(sizes, 6)
        cells = [(x + i, y + j) for (w, h), (x, y) in zip(sizes, got["at"]) for i in range(w) for j in range(h)]
        self.assertEqual(len(cells), len(set(cells)))
        self.assertLess(max(x for x, _ in cells), 6)

    def test_nothing_and_too_wide(self):
        self.assertEqual(self.pack([], 6), {"at": [], "rows": 0})
        self.assertEqual(self.pack([[4, 2]], 3)["at"], [[0, 0]])


@unittest.skipUnless(shutil.which("node"), "node is not installed")
class StartGroups(unittest.TestCase):
    """Start's groups of tiles: [{name, ids}] as saved, with the tiles that are away kept in place"""
    SAVED = [{"name": "~now", "ids": ["~clock", "~music", "~event"]}, {"name": "Игры", "ids": ["steam"]}, {"name": "~apps", "ids": ["a", "b", "c"]}]

    def js(self, call):
        src = re.sub(r"^\.pragma.*$", "", (SHELL / "config/Mosaic.js").read_text(), flags=re.M)
        out = subprocess.run(["node", "-e", src + f"\nconst S={json.dumps(self.SAVED)};console.log(JSON.stringify({call}));"], capture_output=True, text=True, check=True).stdout
        return json.loads(out)

    def short(self, groups):
        return [g["name"] + ":" + ",".join(g["ids"]) for g in groups]

    def test_first_time(self):
        self.assertEqual(self.short(self.js('grouped([], ["~clock","a","~music","b"])')), ["~now:~clock,~music", "~apps:a,b"])

    def test_new_tiles_join_their_kind_and_the_away_stay(self):
        got = self.js('grouped(S, ["~clock","~event","~agents","steam","a","b","c","d"])')
        self.assertEqual(self.short(got), ["~now:~clock,~music,~event,~agents", "Игры:steam", "~apps:a,b,c,d"])
        seen = self.js('present(grouped(S, ["~clock","~event","a"]), ["~clock","~event","a"])')
        self.assertEqual(self.short(seen), ["~now:~clock,~event", "~apps:a"])
        self.assertEqual([g["at"] for g in seen], [0, 2])

    def test_renamed_groups_still_take_new_tiles(self):
        got = self.js('grouped([{name:"Моё",ids:["~clock"]},{name:"Всё",ids:["a"]}], ["~clock","a","~music","b"])')
        self.assertEqual(self.short(got), ["Моё:~clock,~music", "Всё:a,b"])
        self.assertEqual(self.short(self.js('grouped([{name:"x",ids:["a","a"]}, null, {name:"y",ids:["a","~b"]}], ["a","~b"])')), ["x:a", "y:~b"])

    def test_move(self):
        self.assertEqual(self.short(self.js('moved(S, "c", 2, "a")')), ["~now:~clock,~music,~event", "Игры:steam", "~apps:c,a,b"])
        self.assertEqual(self.short(self.js('moved(S, "a", 1, "")')), ["~now:~clock,~music,~event", "Игры:steam,a", "~apps:b,c"])
        # the last tile leaves: the group is gone
        self.assertEqual(self.short(self.js('moved(S, "steam", 2, "b")')), ["~now:~clock,~music,~event", "~apps:a,steam,b,c"])
        # below all: a new group
        self.assertEqual(self.short(self.js('moved(S, "b", -1, "", "Новая")')), ["~now:~clock,~music,~event", "Игры:steam", "~apps:a,c", "Новая:b"])
        self.assertEqual(self.js("S"), self.SAVED)

    def test_keys(self):
        ids = '["~clock","~event","steam","a","b","c"]'
        step = lambda i, d: self.short(self.js(f'stepped(S, {ids}, "{i}", "{d}", "Новая")'))
        self.assertEqual(step("b", "left")[2], "~apps:b,a,c")
        self.assertEqual(step("b", "right")[2], "~apps:a,c,b")
        self.assertEqual(step("~event", "left")[0], "~now:~event,~clock,~music")     # over the one that is away
        self.assertEqual(step("a", "left"), ["~now:~clock,~music,~event", "Игры:steam,a", "~apps:b,c"])
        self.assertEqual(step("~event", "right"), ["~now:~clock,~music", "Игры:~event,steam", "~apps:a,b,c"])
        self.assertEqual(step("a", "up")[1], "Игры:steam,a")
        self.assertEqual(step("b", "down"), ["~now:~clock,~music,~event", "Игры:steam", "~apps:a,c", "Новая:b"])
        self.assertEqual(step("~clock", "left"), self.short(self.SAVED))
        self.assertEqual(self.short(self.js('stepped([{name:"x",ids:["a"]}], ["a"], "a", "down", "N")')), ["x:a"])

    def test_laid(self):
        got = self.js('laid(present(S, ["~clock","a","b"]), id => id[0]=="~" ? [4,2] : [1,1], {cols:8,cell:10,gap:2,head:20,space:6})')
        self.assertEqual([(h["y"], h["bottom"], h["at"]) for h in got["heads"]], [(0, 48, 0), (48, 84, 2)])
        self.assertEqual(got["at"]["~clock"], {"x": 0, "y": 20, "w": 46, "h": 22, "n": 0, "g": 0})
        self.assertEqual(got["at"]["b"], {"x": 12, "y": 68, "w": 10, "h": 10, "n": 2, "g": 1})
        self.assertEqual(got["end"], 84)
        self.assertEqual(self.js('laid([], id => [1,1], {cols:8,cell:10,gap:2,head:20,space:6})'), {"heads": [], "at": {}, "end": 0})



class Names(unittest.TestCase):
    def test_no_list_forgets_a_skin(self):
        """Every line that names both the first and the last of the older skins names Mosaic too."""
        bad = []
        files = [*SHELL.rglob("*.qml"), *(REPO / "adapter").glob("*.py"), *(REPO / "session").glob("*.py"), SHELL / "scripts/doctor.py"]
        for f in files:
            if "modules/serp/" in str(f) or "circle-root" in str(f):
                continue
            for n, line in enumerate(f.read_text(errors="replace").splitlines(), 1):
                if '"relic"' in line and '"mephisto"' in line and ('"serp"' in line or "skin not in" in line) and '"mosaic"' not in line \
                        and "themeKind" not in line and "skinId" not in line:   # the painted rooms: Mosaic has none
                    bad.append(f"{f.relative_to(REPO)}:{n}")
        self.assertEqual(bad, [])

    def test_adapter_knows_it(self):
        text = (REPO / "adapter/mephisto_adapter.py").read_text()
        self.assertEqual(text.count('"mosaic"'), 7)   # THEMES, the blur behind panels, the animations' accent, the borders, the tabs, the overview, the accent

    def test_lock_and_login_know_the_look(self):
        """The Mosaic lock and login are offered, shown, and built with the icons they draw."""
        read = lambda f: (SHELL / f).read_text()
        for f in ("modules/lock/Lock.qml", "modules/settings/catalog/Lock.qml", "extras/sddm/mephistoos/Main.qml", "scripts/sddm-theme.py"):
            self.assertIn('"mosaic"', read(f), f)
        self.assertIn("MosaicLock {", read("modules/lock/LockScreen.qml"))
        icons = read("widgets/MosaicIcons.js") + read("widgets/MacIcons.js")
        for f in ("modules/lock/MosaicLock.qml", "extras/sddm/mephistoos/MosaicLook.qml"):
            for name in re.findall(r'name: (?:[\w.]+ \? )?"([\w-]+)"', read(f)):
                self.assertIn(f'"{name}":', icons, f"{f}: {name}")
        with tempfile.TemporaryDirectory() as tmp:
            env = {**os.environ, "XDG_CONFIG_HOME": tmp, "XDG_CACHE_HOME": tmp}
            out = Path(tmp) / "theme"
            subprocess.run([sys.executable, str(SHELL / "scripts/sddm-theme.py"), "build", "--look", "mosaic", "--out", str(out)],
                           env=env, check=True, capture_output=True, timeout=60)
            self.assertIn("look=mosaic", (out / "theme.conf").read_text())
            for name in ("MosaicLook.qml", "MosaicIcons.js", "MacIcons.js"):
                self.assertTrue((out / name).is_file(), name)

    def test_every_line_icon_exists(self):
        """What is drawn with MosaicIcon by name has a line icon; a missing one would be empty."""
        icons = (SHELL / "widgets/MosaicIcons.js").read_text() + (SHELL / "widgets/MacIcons.js").read_text()
        names = []
        for f in sorted((SHELL / "modules/desktop/mosaic").glob("*.qml")):
            text = f.read_text()
            for line in re.findall(r"^\s*(?:name|icon): (.+)$", text, re.M):
                names += [(f.name, n) for n in re.findall(r'"([\w-]+)"', line)]
            names += [(f.name, n) for n in re.findall(r'"[A-Z]+": "([\w-]+)"', text)]
        self.assertGreater(len(names), 10)
        self.assertEqual([n for n in names if not re.search(rf'"?{re.escape(n[1])}"?:', icons)], [])

    def test_one_arrow_on_the_bar(self):
        """The folded widgets are always reachable: in the tray's panel or behind the more key."""
        bar = (SHELL / "modules/bar/BarItem.qml").read_text()
        self.assertIn("BarLayout.moreCount >= 2 && !BarLayout.moreInTray", bar)
        layout = (SHELL / "services/BarLayout.qml").read_text()
        rule = re.search(r"moreInTray: (.+)", layout).group(1)
        for part in ("Theme.mosaic", "!vertical", '"tray"'):
            self.assertIn(part, rule)
        self.assertIn("FoldedWidgets.qml", (SHELL / "modules/bar/parts/Tray.qml").read_text())

    def test_tray_menu_hangs_on_the_tray(self):
        """An app's menu opens from the tray's panel, which stays open under it."""
        tray = (SHELL / "modules/bar/parts/Tray.qml").read_text()
        self.assertLess(tray.index("BarPopup {"), tray.index("TrayMenu {"))
        for part in ("hostPopup: popup", "menu.anchorItem = cell"):
            self.assertIn(part, tray)
        self.assertIn("PopupManager.active !== hostPopup", (SHELL / "widgets/PxMenu.qml").read_text())

    def test_overview_offers_real_layouts(self):
        """The overview's layout key walks the layouts the bar's own key knows, from the desk's current one."""
        mission = (SHELL / "modules/mission/MissionControl.qml").read_text()
        for name in ("scrolling", "master", "dwindle", "stacking"):
            self.assertIn(f'"{name}"', mission)
        self.assertNotIn("monocle", mission.lower())
        self.assertRegex((SHELL / "services/Niri.qml").read_text(), r'"layout": ')

    def test_quick_settings_keep_every_action(self):
        # Mosaic hides the header of the quick panel: its row under the sliders must do the same
        header, rest = (SHELL / "modules/bar/QuickPanel.qml").read_text().split("// ---- 2. Hero", 1)
        mine = (SHELL / "modules/bar/MosaicQuickExtras.qml").read_text()
        for act in re.findall(r"(\w+\.\w+)\(\);", header.split("// ---- 1. Live", 1)[1]):
            self.assertIn(act + "()", mine, act)
        self.assertEqual(rest.count("visible: root.full\n"), 3)     # tabs, their deck, the footer: behind «More»

    def test_light_leaves_the_pointer_to_the_window(self):
        # a HoverHandler on the lamp, which lies over the window, kept a hidden taskbar from coming out
        handler = (SHELL / "services/Light.qml").read_text().split("HoverHandler {", 1)[1]
        self.assertIn("parent: self.parent", handler.split("onPointChanged", 1)[0])

    def test_found_files_have_names(self):
        # the launcher draws a row's `r` and `builtin`: only row() fills them in ("f png" showed blanks)
        search = (SHELL / "services/Search.qml").read_text()
        self.assertNotIn('"kind": "file"', search)

    def test_lock_shows_what_is_next_only_when_allowed(self):
        lock = (SHELL / "modules/lock/MosaicLock.qml").read_text()
        block = lock.split("MosaicLockNext {", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("Config.lock.notifs", block)
        self.assertIn("!StreamMode.onAir", block)
        self.assertIn("Config.lock.notifsText ? root.event.text", (SHELL / "modules/lock/MosaicLockNext.qml").read_text())

    def test_bar_panels_have_their_own_drawing(self):
        """Battery and equalizer: the Mosaic panel is built only in Mosaic, the old one hides there."""
        parts = SHELL / "modules/bar/parts"
        for button, view, rule in (("BatteryButton", "MosaicBattery", "root.mosaicBattery"), ("EqButton", "MosaicEq", "Theme.mosaic")):
            text = (parts / f"{button}.qml").read_text()
            self.assertTrue((parts / f"{view}.qml").is_file())
            self.assertRegex(text, rf"active: {re.escape(rule)}\s+width: parent.width\s+sourceComponent: {view}")
            self.assertIn(f"visible: !{rule}", text)


@unittest.skipUnless(shutil.which("node"), "node is not installed")
class Signs(unittest.TestCase):
    """a sign written into a label becomes a line icon; anything else stays as it was written"""

    def test_marked(self):
        src = re.sub(r"^\.(pragma|import).*$", "", (SHELL / "widgets/MosaicIcons.js").read_text(), flags=re.M)
        want = {"×": ["x", "", ""], "Фильтры ▾": ["", "Фильтры", "chevron-down"], "★ сверху": ["star!", "сверху", ""],
                "Поставить  ⏎": ["", "Поставить", "enter"], "ctrl  ✕": ["", "ctrl", "x"], "1920×1080": ["", "1920×1080", ""],
                "↑  вверх": ["", "↑  вверх", ""], "A B": ["", "A B", ""], " ": ["", " ", ""], "": ["", "", ""], "▸": ["chevron-right", "", ""]}
        js = src + f"\nconsole.log(JSON.stringify({json.dumps(list(want))}.map(t => {{ const m = marked(t); return [m.lead, m.text, m.tail]; }})))"
        got = json.loads(subprocess.run(["node", "-e", js], capture_output=True, text=True, check=True).stdout)
        self.assertEqual(dict(zip(want, got)), want)

    def test_every_sign_has_its_icon(self):
        src = (SHELL / "widgets/MosaicIcons.js").read_text()
        lines = (SHELL / "widgets/MacIcons.js").read_text()
        for name in re.findall(r'"[^"]": "([a-z-]+)!?"', src[src.index("var marks"):src.index("function marked")]):
            self.assertTrue(f'"{name}":' in src or f'"{name}":' in lines, name)


class Taskbar(unittest.TestCase):
    """An auto-hiding bar comes out over windows: the blur behind it holds the wallpaper only."""

    def test_over_windows_nothing_shows_through(self):
        bar = (SHELL / "modules/bar/TaskbarWindow.qml").read_text()
        self.assertIn("readonly property bool solid: Theme.mosaic && autoHide", bar)
        self.assertRegex(bar, r"color: .*win\.solid \? Theme\.face : Theme\.glassPanel")
        self.assertRegex(bar, r"blurRegion: .*!win\.solid.*\? blurRegion : null")


if __name__ == "__main__":
    unittest.main()
