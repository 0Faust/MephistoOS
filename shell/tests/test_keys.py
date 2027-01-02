"""The keys: what the texts promise is bound, what is bound exists, and new keys reach an
umbriel-desktop.toml that is already there."""
from __future__ import annotations

import contextlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path
from unittest import mock

SHELL = Path(__file__).resolve().parents[1]
REPO = SHELL.parent
TEMPLATE = REPO / "session/umbriel-desktop.toml"
IPC = 'spawn qs -p "$MEPHISTO_SHELL" ipc call mephistoos '
MODS = {"mod": "mod", "super": "mod", "ctrl": "ctrl", "shift": "shift", "alt": "alt"}
NAMES = {"enter": "return", "esc": "escape", "del": "delete", "~": "grave", "=": "equal", "-": "minus", "−": "minus", "/": "slash",
         "←": "left", "→": "right", "↑": "up", "↓": "down"}
# named in a text and bound nowhere on purpose
NOT_OURS = {
    "super+ctrl+shift+u",   # shown only on a compositor with a camera of its own (CursorShake.ownCamera)
    "mod+alt+left",         # the keys of the macOS profile, said only there (Tour.macKeys)
}


def norm(key: str) -> str:
    *mods, last = [p.strip().lower() for p in key.split("+")]
    return "+".join(sorted(MODS[m] for m in mods) + [NAMES.get(last, last)])


def binds() -> dict[str, str]:
    table = tomllib.loads(TEMPLATE.read_text(encoding="utf-8"))["keybinds"]
    return {k: v["action"] if isinstance(v, dict) else v for k, v in table.items()}


class Promises(unittest.TestCase):
    def test_every_key_a_text_names_is_bound(self):
        bound = {norm(k) for k in binds() if not k.startswith("submap")}
        allowed = {norm(k) for k in NOT_OURS}
        key = re.compile(r"(?:Mod|Super)(?: ?\+ ?(?:Ctrl|Shift|Alt))*(?: ?\+ ?)(?:F\d+|Space|Enter|Return|Tab|Esc(?:ape)?|[A-Z0-9](?![A-Za-zА-яё])|[~=/←→↑↓−])")
        missing = []
        texts = [*SHELL.rglob("*.qml"), *REPO.glob("README*.md")]
        for path in texts:
            for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                said = line if path.suffix == ".md" else re.sub(r"(^|\s)//.*$", "", line)
                for found in key.findall(said):
                    if norm(found) not in bound | allowed:
                        missing.append(f"{path.relative_to(REPO)}:{n} {found}")
        self.assertEqual(missing, [])

    def test_the_slash_key_on_the_russian_layout(self):
        """it writes a period there, and the compositor goes by that"""
        self.assertEqual(binds()["Mod+Period"], binds()["Mod+Slash"])

    def test_every_bound_call_exists(self):
        functions = set(re.findall(r"^    function (\w+)\(", (SHELL / "modules/Ipc.qml").read_text(encoding="utf-8"), re.M))
        for key, action in binds().items():
            call = re.search(r"ipc call mephistoos (\w+)", action)
            if call:
                self.assertIn(call.group(1), functions, key)
            script = re.search(r'\$MEPHISTO_SHELL/([\w./-]+)', action)
            if script:
                self.assertTrue((SHELL / script.group(1)).exists(), (key, action))


class AltWatch(unittest.TestCase):
    """Shift next to Alt: with Alt+Shift switching the layout (the template's option) the
    compositor sees no Shift and runs the plain Alt+Tab bind"""

    def watch(self, *states, flags=("--shift",)):
        """its lines when the keyboard holds `states`, one after another"""
        sys.path.insert(0, str(SHELL / "scripts"))
        watch = __import__("alt-watch")
        left, out = list(states), io.StringIO()

        def keys(fd, request, buf):
            for code in left[0]:
                buf[code // 8] |= 1 << code % 8

        def wait(*_):
            left.pop(0)
            return [], [], []      # as after half a second: the state is read again

        with mock.patch.object(watch.glob, "glob", return_value=["/sys/class/input/event0"]), mock.patch.object(watch, "has_keys", return_value=True), \
                mock.patch.object(watch.os, "open", return_value=99), mock.patch.object(watch.os, "read", return_value=b""), \
                mock.patch.object(watch.fcntl, "ioctl", keys), mock.patch.object(watch.select, "select", wait), \
                mock.patch.object(sys, "argv", ["alt-watch.py", *flags]), contextlib.redirect_stdout(out):
            watch.main()
        return out.getvalue().split()

    def test_shift_is_told_before_alt(self):
        self.assertEqual(self.watch({56, 42}, {56}, {56, 54}, set()), ["shift", "down", "noshift", "shift", "up"])

    def test_without_shift(self):
        self.assertEqual(self.watch({56}, set()), ["down", "up"])

    def test_others_are_not_told(self):
        self.assertEqual(self.watch({56, 42}, set(), flags=()), ["down", "up"])


@unittest.skipUnless(shutil.which("node"), "node runs the shell's .js")
class TabKey(unittest.TestCase):
    """Mod+W: what it asks of the compositor"""

    def plan(self, windows, layout="scrolling", joined=None):
        js = (SHELL / "services/TabKey.js").read_text(encoding="utf-8").replace(".pragma library", "")
        js += "\nconsole.log(JSON.stringify(plan(...JSON.parse(process.argv[1]))));"
        return json.loads(subprocess.run(["node", "-e", js, json.dumps([windows, layout, joined or {}])],
                                         capture_output=True, text=True, check=True).stdout)

    @staticmethod
    def win(name, column=-1, x=0, **more):
        return {"id": name, "column": column, "x": x, "w": 900, "focused": False, "floating": False, "tabbed": False, **more}

    def test_a_lone_window_joins_the_one_on_its_left(self):
        p = self.plan([self.win("a", 0), self.win("b", 1, focused=True)])
        self.assertEqual(p["actions"], ["window-consume-left", "tabs"])
        self.assertEqual(p["joined"], {"b": "right", "a": "left"})

    def test_the_first_window_joins_the_one_on_its_right(self):
        p = self.plan([self.win("a", 0, focused=True), self.win("b", 1)])
        self.assertEqual(p["actions"], ["window-consume-right", "tabs"])
        self.assertEqual(p["joined"], {"a": "left", "b": "right"})

    def test_again_takes_it_back_out(self):
        two = [self.win("a", 0, tabbed=True), self.win("b", 0, tabbed=True, focused=True)]
        p = self.plan(two, joined={"b": "right", "a": "left"})
        self.assertEqual(p["actions"], ["window-consume-or-expel-right"])
        self.assertEqual(p["joined"], {})

    def test_joining_tabs_that_were_there_marks_only_the_newcomer(self):
        p = self.plan([self.win("a", 0, tabbed=True), self.win("b", 0, tabbed=True), self.win("c", 1, focused=True)])
        self.assertEqual(p["joined"], {"c": "right"})

    def test_a_stack_made_by_hand_turns_into_tabs_and_back(self):
        for tabbed in (False, True):
            p = self.plan([self.win("a", 0, tabbed=tabbed), self.win("b", 0, tabbed=tabbed, focused=True)])
            self.assertEqual(p["actions"], ["column-toggle-tabbed"])

    def test_master_layout_goes_by_place(self):
        p = self.plan([self.win("a", x=10), self.win("b", x=920, focused=True)], "master")
        self.assertEqual(p["actions"], ["window-consume-left", "tabs"])

    def test_nothing_to_join_shows_all_windows(self):
        alone = [self.win("a", 0, focused=True)]
        floating = [self.win("a", 0), self.win("b", floating=True, focused=True)]
        two = [self.win("a", 0, focused=True), self.win("b", 1)]
        for windows, layout in ((alone, "scrolling"), ([], "scrolling"), (floating, "scrolling"), (two, "stacking"), (two, "dwindle")):
            self.assertTrue(self.plan(windows, layout)["mission"], (layout, windows))


class NewKeys(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.toml = self.root / "config/umbriel-desktop.toml"
        self.toml.parent.mkdir()

    def old(self, *more):
        """the file as it was before the new keys"""
        period = '"Mod+Period" = "window-consume-or-expel-right"'
        more = (period, *more)
        new = ("Mod+Ctrl+A", "Mod+Ctrl+P", "Mod+P", "XF86Display", "Mod+Ctrl+X", "Mod+Ctrl+Shift+X", "Mod+G", "Mod+W", "Mod+Period")
        lines = [l for l in TEMPLATE.read_text(encoding="utf-8").splitlines() if not l.startswith(tuple(f'"{k}"' for k in new))]
        at = lines.index("[keybinds]") + 1
        lines[at:at] = ['"Mod+W" = { action = "column-toggle-tabbed", repeat = false }', *more]
        self.toml.write_text("\n".join(lines) + "\n", encoding="utf-8")

    def run_it(self):
        umbriel = self.root / "umbriel"
        umbriel.write_text("#!/bin/sh\nexit 0\n")
        umbriel.chmod(0o755)
        env = {**os.environ, "MEPHISTO_CONFIG_DIR": str(self.toml.parent), "MEPHISTO_STATE_DIR": str(self.root / "state"),
               "XDG_RUNTIME_DIR": str(self.root), "MEPHISTO_UMBRIEL": str(umbriel)}
        env.pop("UMBRIEL_SOCKET", None)
        env.pop("MEPHISTO_UMBRIEL_CONFIG", None)
        subprocess.run([sys.executable, str(SHELL / "scripts/keys-add.py")], env=env, check=True, capture_output=True, text=True)
        return {k: v["action"] if isinstance(v, dict) else v
                for k, v in tomllib.loads(self.toml.read_text(encoding="utf-8"))["keybinds"].items()}

    def test_added_as_in_the_template(self):
        self.old()
        self.assertEqual(self.run_it(), binds())

    def test_a_key_already_taken_stays(self):
        self.old('"Shift+Mod+Ctrl+x" = "spawn mine"', '"Mod+P" = "spawn mine"')
        got = self.run_it()
        self.assertEqual(got["Mod+P"], "spawn mine")
        self.assertNotIn("Mod+Ctrl+Shift+X", got)

    def test_a_changed_mod_w_stays(self):
        self.old()
        self.toml.write_text(self.toml.read_text().replace('"column-toggle-tabbed"', '"spawn mine"'))
        self.assertEqual(self.run_it()["Mod+W"], "spawn mine")

    def test_a_changed_mod_period_stays(self):
        self.old()
        self.toml.write_text(self.toml.read_text().replace('"Mod+Period" = "window-consume-or-expel-right"', '"Mod+Period" = "spawn mine"'))
        self.assertEqual(self.run_it()["Mod+Period"], "spawn mine")

    def test_the_key_of_the_removed_theme_studio_goes(self):
        self.old('"Mod+Ctrl+D" = { action = "spawn qs -p \\"$MEPHISTO_SHELL\\" ipc call mephistoos themestudio", repeat = false }')
        self.assertNotIn("Mod+Ctrl+D", self.run_it())

    def test_the_same_key_with_an_action_of_ones_own_stays(self):
        self.old('"Mod+Ctrl+D" = "spawn mine"')
        self.assertEqual(self.run_it()["Mod+Ctrl+D"], "spawn mine")

    def test_a_deleted_key_does_not_come_back(self):
        self.old()
        self.run_it()
        self.toml.write_text("\n".join(l for l in self.toml.read_text().splitlines() if not l.startswith('"Mod+Ctrl+A"')) + "\n")
        before = self.toml.read_bytes()
        self.assertNotIn("Mod+Ctrl+A", self.run_it())
        self.assertEqual(self.toml.read_bytes(), before)


if __name__ == "__main__":
    unittest.main()
