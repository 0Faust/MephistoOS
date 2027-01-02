#!/usr/bin/env python3
"""The shell's own packages: one list (data/shell-packages.json) for the installer, the wizard and
the offer after an update, and the code in step with it."""
from __future__ import annotations

import importlib.util
import json
import re
import shutil
import tempfile
import tomllib
import unittest
from pathlib import Path
from unittest import mock

SHELL = Path(__file__).resolve().parents[1]
REPO = SHELL.parent
DATA = json.loads((SHELL / "data/shell-packages.json").read_text(encoding="utf-8"))
PARTS = DATA["parts"]


def load():
    spec = importlib.util.spec_from_file_location("apps_install", SHELL / "scripts/apps-install.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def listed():
    return {n for p in PARTS for n in p["pacman"]} | set(DATA["starter"])


class TheList(unittest.TestCase):
    def test_items_are_whole(self):
        ids = [p["id"] for p in PARTS]
        self.assertEqual(len(ids), len(set(ids)))
        for p in PARTS:
            with self.subTest(part=p["id"]):
                self.assertTrue(p["id"].startswith("part-"))
                self.assertIn(p["need"], ("base", "yes", "maybe"))
                self.assertIn(p.get("when", "laptop"), ("laptop",))
                for key in ("ru", "en", "hintRu", "hintEn", "icon", "pacman"):
                    self.assertTrue(p.get(key), key)
                self.assertTrue(set(p.get("have", {})) <= set(p["pacman"]))
        self.assertEqual([p["id"] for p in PARTS if p["need"] == "base"], ["part-base"])

    def test_icons_exist(self):
        names = set(re.findall(r'^\s*"?([A-Za-z0-9]+)"?: \[', (SHELL / "widgets/Icons.js").read_text(encoding="utf-8"), re.M))
        for p in PARTS:
            self.assertIn(p["icon"], names)

    def test_no_package_twice(self):
        names = [n for p in PARTS for n in p["pacman"]] + DATA["starter"]
        self.assertEqual(sorted(names), sorted(set(names)))

    def test_one_command_installer_has_the_same(self):
        text = (REPO / "install-one-command.sh").read_text(encoding="utf-8")
        packages = re.search(r"^PACKAGES=\((.*?)\)", text, re.S | re.M).group(1).split()
        want = {n for p in PARTS if p["need"] != "maybe" for n in p["pacman"]} | set(DATA["starter"])
        self.assertEqual(sorted(packages), sorted(want))

    def test_what_the_shell_asks_for_is_listed(self):
        """«sudo pacman -S NAME» in the shell's words: NAME is in the list or is an app of the catalog"""
        catalog = json.loads((SHELL / "data/apps-catalog.json").read_text(encoding="utf-8"))
        apps = set()
        for a in catalog["apps"]:
            for key in ("pacman", "aur", "extra"):
                v = a.get(key) or []
                apps |= {v} if isinstance(v, str) else set(v)
            apps |= {n for names in (a.get("onArch") or {}).values() for n in names}
        # asked for where they are used, by those who use them: a one-off tool is no part of the shell
        elsewhere = {"openai-codex", "protonplus", "ufw", "wlsunset"}
        asked = {}
        for path in [*(SHELL / "modules").rglob("*.qml"), *(SHELL / "services").glob("*.qml"), *(SHELL / "plugins").rglob("*.qml")]:
            for name in re.findall(r"sudo pacman -S (?:--needed )?([a-z0-9][a-z0-9+._-]*[a-z0-9])", path.read_text(encoding="utf-8")):
                asked.setdefault(name, path.name)
        self.assertGreater(len(asked), 5)
        self.assertEqual({n: f for n, f in asked.items() if n not in listed() | apps | elsewhere}, {})


class TheScript(unittest.TestCase):
    def setUp(self):
        self.mod = load()
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.mod.STATE = Path(tmp.name) / "apps.json"
        self.gone = {"cava", "hunspell-ru", "ddcutil"}
        self.calls = []

        def run(cmd, **_):
            self.calls.append(cmd)
            out = ""
            if cmd[:2] == ["pacman", "-T"]:
                out = "\n".join(n for n in cmd[2:] if n in self.gone)
            elif cmd[:2] == ["pacman", "-Slq"]:
                out = "\n".join(sorted(listed() | {"steam"}))
            return mock.Mock(stdout=out, returncode=1 if out and cmd[1] == "-T" else 0)

        for target, value in (("run", run), ("arch_without_repos", lambda: False)):
            p = mock.patch.object(self.mod, target, value)
            p.start()
            self.addCleanup(p.stop)
        p = mock.patch.object(shutil, "which", lambda name, *_, **__: "/usr/bin/" + name)
        p.start()
        self.addCleanup(p.stop)

    def test_missing_and_way(self):
        by = self.mod.parts()
        self.assertEqual(self.mod.part_missing(by["part-spell"]), ["hunspell-ru"])
        self.assertEqual(self.mod.resolve(by["part-spell"]), (False, "pacman"))
        self.assertEqual(self.mod.resolve(by["part-base"]), (True, ""))

    def test_a_command_stands_in_for_its_package(self):
        self.gone.add("yt-dlp")
        self.assertEqual(self.mod.part_missing(self.mod.parts()["part-video"]), [])

    def test_pending_offers_the_needed_once(self):
        self.assertEqual(self.mod.pending("")["parts"], ["part-music", "part-spell"])
        self.mod.ack("")
        self.assertEqual(self.mod.pending("")["parts"], [])

    def test_a_new_package_of_a_known_part_is_offered(self):
        self.mod.ack("")
        st = self.mod.load_state()
        st["knownParts"].remove("hunspell-ru")
        self.mod.save_state(st)
        self.assertEqual(self.mod.pending("")["parts"], ["part-spell"])

    def test_parts_are_not_remembered_as_apps(self):
        self.mod.remember(["steam", "part-music"])
        st = self.mod.load_state()
        self.assertEqual(st["apps"], ["steam"])
        self.assertFalse([i for i in st["known"] if i.startswith("part-")])

    def test_install_takes_only_what_is_missing_and_there(self):
        self.gone.add("hunspell")
        ran = []
        with mock.patch.object(self.mod, "repo_names", lambda: {"hunspell-ru"}), \
                mock.patch.object(self.mod.subprocess, "run", lambda cmd, **_: ran.append(cmd)):
            self.mod._install_one(self.mod.parts()["part-spell"], "pacman", [])
        self.assertEqual(ran, [["sudo", "pacman", "-S", "--needed", "--noconfirm", "hunspell-ru"]])

    def test_a_listing_asks_pacman_once(self):
        with mock.patch("builtins.print"), mock.patch.object(self.mod, "flatpak_apps", lambda: frozenset()):
            self.mod.status()
        self.assertEqual(len([c for c in self.calls if c[:2] == ["pacman", "-T"]]), 1)


class AppPictures(unittest.TestCase):
    def test_an_app_without_a_picture_says_so(self):
        """else the wizard looks for it again and again (widgets/AppGlyph)"""
        apps = json.loads((SHELL / "data/apps-catalog.json").read_text(encoding="utf-8"))["apps"]
        wrong = [a["id"] for a in apps if (SHELL / f"data/app-icons/{a['id']}.png").exists() == bool(a.get("plain"))]
        self.assertEqual(wrong, [])


class TheWizardsWords(unittest.TestCase):
    def test_keys_it_names_are_bound(self):
        binds = {k.lower() for k in tomllib.loads((REPO / "session/umbriel-desktop.toml").read_text(encoding="utf-8"))["keybinds"]}
        names = {"/": "slash", "esc": "escape", "enter": "return", "←": "left", "→": "right"}
        for file in ("modules/settings/SetupAssistant.qml", "modules/settings/SetupFlow.qml", "modules/background/GateScene.qml", "data/apps-catalog.json"):
            text = (SHELL / file).read_text(encoding="utf-8")
            text = re.sub(r"^\s*//.*$", "", text, flags=re.M)
            said = set(re.findall(r"\bMod(?:\+(?:Shift|Ctrl|Alt))*\+(?:[A-Z][a-z]+|[A-Z]|/)(?![A-Za-z+])", text))
            for row in re.findall(r'\[((?:"[^"]+", )*"Mod"(?:, "[^"]+")+)\], I18n', text):
                caps = re.findall(r'"([^"]+)"', row)
                mods = [c for c in caps if c in ("Mod", "Shift", "Ctrl", "Alt")]
                said |= {"+".join(mods + [k]) for k in caps if k not in mods}
            for combo in said:
                with self.subTest(file=file, keys=combo):
                    *mods, key = combo.lower().split("+")
                    self.assertIn("+".join(mods + [names.get(key, key)]), binds)

    def test_every_theme_is_offered(self):
        picker = (SHELL / "widgets/SettingsSkinPicker.qml").read_text(encoding="utf-8")
        skins = json.loads(re.search(r"skins: (\[[^\]]+\])", picker).group(1))
        self.assertEqual(len(skins), 5)
        for s in skins:
            self.assertTrue((SHELL / f"assets/skins/{s}.jpg").is_file())


if __name__ == "__main__":
    unittest.main()
