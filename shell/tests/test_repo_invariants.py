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


if __name__ == "__main__":
    unittest.main()
