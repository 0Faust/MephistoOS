#!/usr/bin/env python3
"""Repository invariants: plugin manifests, settings tree, documented themes."""
from __future__ import annotations

import json
import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]
REPO = SHELL.parent


class PluginManifests(unittest.TestCase):
    def manifests(self):
        return sorted((SHELL / "plugins").glob("*/manifest.json"))

    def test_manifests_are_valid_json_and_ids_match_folders(self):
        files = self.manifests()
        self.assertGreater(len(files), 5)
        for path in files:
            with self.subTest(plugin=path.parent.name):
                data = json.loads(path.read_text(encoding="utf-8"))
                self.assertIsInstance(data, dict)
                # _template uses placeholders replaced by plugin-create.py
                if path.parent.name != "_template":
                    self.assertEqual(data.get("id"), path.parent.name)

    def test_themes_are_only_classic_and_relic(self):
        names = {"classic", "relic"}
        for path in self.manifests():
            with self.subTest(plugin=path.parent.name):
                data = json.loads(path.read_text(encoding="utf-8"))
                themes = data.get("themes")
                self.assertIsInstance(themes, list)
                self.assertTrue(themes)
                self.assertTrue(set(themes) <= names, f"unexpected themes: {themes}")
                self.assertNotIn("mac", themes)
                self.assertNotIn("pixel", themes)

    def test_entry_points_exist_and_are_qml(self):
        keys = ("main", "barWidget", "desktopWidget", "sidebarWidget", "menuComponent",
                "launcher", "settings")
        for path in self.manifests():
            with self.subTest(plugin=path.parent.name):
                data = json.loads(path.read_text(encoding="utf-8"))
                for key in keys:
                    rel = data.get(key)
                    if rel is None:
                        continue
                    self.assertIsInstance(rel, str)
                    self.assertTrue(rel.endswith(".qml"), f"{key}: {rel}")
                    self.assertTrue((path.parent / rel).is_file(), f"missing {key}: {rel}")

    def test_realms_only_heaven_and_hell(self):
        for path in self.manifests():
            data = json.loads(path.read_text(encoding="utf-8"))
            realms = data.get("realms")
            if realms is not None:
                with self.subTest(plugin=path.parent.name):
                    self.assertIsInstance(realms, list)
                    self.assertTrue(set(realms) <= {"heaven", "hell"})

    def test_docs_exist_and_mention_theme_api(self):
        doc = (REPO / "docs/PLUGINS.md").read_text(encoding="utf-8")
        for needle in ("classic", "relic", "realms", "Theme API", "plugin.set", "manifest.json"):
            self.assertIn(needle, doc)

    def test_no_removed_themes_in_manifest_names(self):
        for path in self.manifests():
            text = path.read_text(encoding="utf-8")
            self.assertNotRegex(text, r'"themes"\s*:\s*\[[^\]]*"mac"')


class SettingsTree(unittest.TestCase):
    def test_tree_json_valid_and_blocks_reference_catalog_files(self):
        tree = json.loads((SHELL / "modules/settings/tree.json").read_text(encoding="utf-8"))
        self.assertIsInstance(tree, dict)
        self.assertIn("categories", tree)
        catalog = SHELL / "modules/settings/catalog"
        files = {p.name.lower() for p in catalog.glob("*.qml")}
        sources = set()

        def walk(node):
            if isinstance(node, dict):
                for key, value in node.items():
                    if key in ("blocks", "more") and isinstance(value, list):
                        for block in value:
                            src = str(block).split("/")[0]
                            if not src.startswith("@"):
                                sources.add(src)
                    else:
                        walk(value)
            elif isinstance(node, list):
                for item in node:
                    walk(item)

        walk(tree)
        self.assertGreater(len(sources), 20)
        for src in sorted(sources):
            self.assertIn(src.lower() + ".qml", files, f"tree block source has no catalog file: {src}")

    def test_tree_has_no_mac_tree(self):
        tree = json.loads((SHELL / "modules/settings/tree.json").read_text(encoding="utf-8"))
        self.assertNotIn("mac", tree)


class ScriptsAndPaths(unittest.TestCase):
    def test_scripts_referenced_by_manifest_studio_exist(self):
        root = SHELL / "scripts"
        for name in ("plugin-studio.py", "plugin-create.py", "doctor.py", "qml-check.sh",
                     "static-checks.sh", "soundlib.py", "classic-sounds.py", "pc2k-sounds.py"):
            with self.subTest(script=name):
                self.assertTrue((root / name).is_file(), f"missing {name}")

    def test_scripts_do_not_reference_removed_mac_helpers(self):
        removed = ("mac-sounds.py", "mac-icons.py", "goldengate-wallpaper.py")
        offenders = []
        for pattern in ("shell/**/*.qml", "shell/**/*.py", "shell/**/*.sh"):
            for path in SHELL.glob(pattern.replace("shell/", "")):
                if "tests" in path.parts:
                    continue
                text = path.read_text(encoding="utf-8", errors="ignore")
                for name in removed:
                    # comments documenting the historical removal are fine only in docs
                    for m in re.finditer(re.escape(name), text):
                        line = text[:m.start()].count("\n") + 1
                        offenders.append(f"{path.relative_to(SHELL)}:{line} references {name}")
        self.assertEqual(offenders, [], "\n".join(offenders))

    def test_motion_does_not_rerun_game_mode_for_gaming_or_eco(self):
        # gaming/eco already run mephisto-game-mode.py from Shell/Power; Motion's old
        # onStillChanged also fired for them and ran it a second time concurrently,
        # which made scxctl ask for the polkit password twice per game start/exit.
        text = (SHELL / "config/Motion.qml").read_text(encoding="utf-8")
        self.assertNotIn("onStillChanged", text)
        self.assertRegex(text, r"onSettingStillChanged:\s*if \(Config\.ready")

    def test_no_legacy_angelos_user_data_paths(self):
        # MephistoOS keeps its config/state/cache/data in *mephistoos dirs. The legacy
        # angelos paths below are only allowed where the code intentionally reads or
        # cleans up the old AngelOS layout, or where the name is an artifact/runtime ABI.
        exempt = {
            "install.sh",
            "session/mephistoos-session.sh",
            "session/copy_config.py",
            "session/run.fish",
            "README.md",
            "shell/scripts/fastfetch_style.py",  # user-owned file, not migrated
        }
        allowed_lines = {
            ("shell/extras/gpu-intel/install.sh", "/usr/local/lib/angelos/"),
            ("shell/scripts/mephisto-game-mode.py", "/usr/local/lib/angelos/gpu-clocks"),
            ("shell/scripts/dotfiles-update.sh", "quickshell/angelos"),
            ("shell/scripts/bt-agent.py", "/org/angelos/BluetoothAgent"),
            ("shell/services/LockStream.qml", "angelos/i.test"),
            ("shell/scripts/sound-watch.py", "/a/angelos/sounds"),
            ("shell/scripts/capture_save.py", "angelos/settings.json"),
            ("shell/scripts/mephisto-screenshot-region.py", "angelos/settings.json"),
            ("shell/scripts/cursors.py", "angelos/session.env"),
            ("shell/services/Minimize.qml", "/.local/lib/angelos/$LIB/"),
            # Group 3 migrations (mephistoos paths replace angelos):
            ("shell/scripts/backups-tidy.py", "MEPHISTO_STATE_DIR"),
            ("shell/scripts/care.py", "mephistoos-archive"),
            ("shell/scripts/mephisto-record-overlay.py", "capture_skins"),
            ("shell/scripts/mephisto-record-region.sh", "MEPHISTO_CONFIG_DIR"),
            ("shell/scripts/terminal-hell.py", "mephistoos-realm.fish"),
            ("shell/templates/templates.json", "mephistoos-realm.fish"),
            ("shell/extras/nautilus/mephistoos_mediafix.py", "MEPHISTO_SHELL_DIR"),
            ("shell/extras/nautilus/mephistoos_open_terminal.py", "MEPHISTO_CONFIG_DIR"),
            ("shell/extras/nautilus/mephistoos_share.py", "MEPHISTO_SHELL_DIR"),
            ("shell/scripts/author-tools.sh", "MEPHISTO_CONFIG_DIR"),
            ("shell/scripts/owner-check.sh", "MEPHISTO_CACHE_DIR"),
            ("shell/scripts/fork-sync-upstream.sh", "MEPHISTO_DATA_DIR"),
            ("shell/scripts/game-setup.sh", "MEPHISTO_STATE_DIR"),
            ("shell/scripts/qt-egl-fix.sh", "MEPHISTO_DATA_DIR"),
            ("shell/scripts/rescue.sh", "MEPHISTO_CONFIG_DIR"),
            ("shell/extras/discord-shield/90-mephistoos-discord-shield.conf", "mephistoos"),
            ("shell/extras/discord-shield/discord-shield.lua", "s-mephistoos"),
            ("shell/extras/discord-shield/test.sh", "mephistoos"),
            ("shell/extras/discord-shield/README.md", "mephistoos"),
            ("shell/scripts/switch.py", "themes/angelos"),
            ("shell/scripts/author-tools.sh", "shell/scripts/author-tools.sh"),
        }
        patterns = (
            re.compile(r"quickshell/angelos(?=[/'\"\s)]|$)"),
            re.compile(r"angelos/"),
            re.compile(r"(?:XDG_(?:CONFIG|STATE|CACHE|DATA)_HOME|\.config|\.local/state|\.cache|\.local/share|\$HOME)[^\s\"'`]*?/angelos(?=[/'\"\s`)]|$)"),
            re.compile(r"/\s*[\"']angelos[\"']"),
        )
        offenders = []
        for suffix in ("*.py", "*.sh", "*.qml", "*.fish", "*.kdl"):
            for path in REPO.rglob(suffix):
                rel = path.relative_to(REPO).as_posix()
                if rel in exempt or any(part in (".git", ".planning", "tests", "__pycache__", "audit") for part in path.parts):
                    continue
                for lineno, line in enumerate(path.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
                    if not any(p.search(line) for p in patterns):
                        continue
                    if any(rel == r and needle in line for r, needle in allowed_lines):
                        continue
                    offenders.append(f"{rel}:{lineno}: {line.strip()[:160]}")
        self.assertEqual(offenders, [], "legacy angelos paths:\n" + "\n".join(offenders))

    def test_halo_sheets_match_what_draws_them(self):
        def size(name):
            head = (SHELL / "assets" / name).read_bytes()[16:24]
            return int.from_bytes(head[:4], "big"), int.from_bytes(head[4:], "big")

        halo = (SHELL / "modules/halo/HaloWindow.qml").read_text(encoding="utf-8")
        w, h = size("mephisto/halo_demon_sheet.png")
        self.assertIn(f"sourceSize: Qt.size({w}, {h})", halo)
        self.assertIn(f"width: mephistoDemon.width * {w // 96}", halo)
        self.assertEqual((w % 96, size("mephisto/halo_plaque.png")), (0, (192, 40)))
        seal = (SHELL / "widgets/RelicHaloSeal.qml").read_text(encoding="utf-8")
        w, h = size("relic/halo_sun.png")
        self.assertIn(f"readonly property int side: {h}\n", seal)
        self.assertIn(f"readonly property int frames: {w // h}\n", seal)
        self.assertEqual(size("relic/halo_plaque.png")[1], 34)


class PowerActionsInSearch(unittest.TestCase):
    """People type «откл», «рестарт», "shutdown": every power action answers to such words."""

    WORDS = {
        "poweroff": ("откл", "выключить", "shutdown"),
        "reboot": ("перезагр", "рестарт", "restart"),
        "sleep": ("сон", "усыпить", "suspend"),
        "logout": ("выйти", "log out"),
        "lock": ("заблок", "lock"),
    }

    def test_power_actions_have_words(self):
        start = (SHELL / "services/StartItems.qml").read_text(encoding="utf-8")
        self.assertRegex(start, r'"poweroff": \{[^}]*Shell\.sessionAction\("poweroff"\)')
        search = (SHELL / "services/Search.qml").read_text(encoding="utf-8")
        table = re.search(r"powerWords: \(\{(.*?)\}\)", search, re.S)
        self.assertIsNotNone(table)
        for action, words in self.WORDS.items():
            line = re.search(rf'"{action}": "([^"]*)"', table.group(1))
            self.assertIsNotNone(line, action)
            for word in words:
                self.assertIn(word, line.group(1))


class ReleaseVersion(unittest.TestCase):
    def test_release_matches_changelog(self):
        """What "About" and the wallpaper say is the newest release the changelog names."""
        newest = re.search(r"^## \[(\d+\.\d+\.\d+)\] - (\d{4}-\d\d-\d\d)$",
                           (REPO / "CHANGELOG.md").read_text(encoding="utf-8"), re.M)
        release = json.loads((SHELL / "data/release.json").read_text(encoding="utf-8"))
        self.assertEqual((release.get("version"), release.get("date")), newest.groups())


if __name__ == "__main__":
    unittest.main()
