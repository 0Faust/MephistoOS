"""The story AngelOS came with is gone: its names and files must not come back, and the saves of
people who played it are kept aside."""
import importlib.util
import json
import os
import re
import stat
import subprocess
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]
# QML types and singletons that no longer exist (whole words, comments included)
GONE_NAMES = {
    "Novel", "NovelHost", "Diary", "DiaryBook", "DiaryPage", "DiaryTab",
    "PhoneLine", "PhoneScreen", "PhoneLore", "PhoneScripts", "PhoneCall", "PhoneKeys", "PhoneSnake",
    "Cobweb", "CobwebBadge", "CobwebOverlay", "CobwebView", "CobwebPreview", "CobwebQte", "PixelSpider",
    "ReaperWindow", "ReaperCore", "ReaperLines", "ReaperArt", "Reaper", "Happiness",
    "Achievements", "AchievementToast", "HeavenStars", "Chests", "ChestOverlay", "StreamGoals",
}
# files and folders under shell/
GONE_PATHS = {
    "services/Novel.qml", "services/Diary.qml", "modules/novel", "modules/diary", "story/diary.json",
    "modules/sidebar/Phone.qml", "services/PhoneLine.qml", "services/PhoneLore.js", "services/PhoneScripts.js",
    "scripts/phone-sounds.py",
    "modules/cobweb", "services/Cobweb.qml", "services/CobwebWeb.js", "services/CobwebLayout.js",
    "widgets/CobwebBadge.qml", "widgets/PixelSpider.qml",
    "modules/reaper", "modules/happiness", "services/Reaper.qml", "services/Happiness.qml",
    "services/Achievements.qml", "services/Heaven.qml", "services/HeavenStars.qml", "services/Chests.qml",
    "modules/chest", "modules/y2k/AchievementToast.qml", "modules/lock/StreamGoals.qml", "data/chest",
    "scripts/chest-art.py", "story/achievements.json", "story/items.json",
}


class Gone(unittest.TestCase):
    def test_gone_names_unused(self):
        word = re.compile(r"(?<![\w-])(" + "|".join(sorted(GONE_NAMES)) + r")(?![\w-])")
        found = []
        for path in SHELL.rglob("*"):
            if path.suffix not in (".qml", ".js", ".py") or path.resolve() == Path(__file__).resolve():
                continue
            for number, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
                if word.search(line):
                    found.append(f"{path.relative_to(SHELL)}:{number}: {line.strip()[:90]}")
        self.assertEqual(found, [], f"{len(found)} left")

    def test_gone_paths_absent(self):
        self.assertEqual([p for p in sorted(GONE_PATHS) if (SHELL / p).exists()], [])


class OldPlugins(unittest.TestCase):
    """A plugin written when there were achievements still loads and its calls do no harm."""

    def test_plugin_with_achievements_loads(self):
        spec = importlib.util.spec_from_file_location("plugin_studio", SHELL / "scripts/plugin-studio.py")
        studio = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(studio)
        manifest = {"id": "old-one", "name": "Old", "menu": [{"label": "x", "exec": "true"}],
                    "achievements": [{"id": "poke", "goal": 3}]}
        with tempfile.TemporaryDirectory() as tmp:
            _, errors = studio.validate_files({"manifest.json": json.dumps(manifest)}, Path(tmp),
                                              {"id": "old-one", "kind": "menu"}, set(), edit=True)
        self.assertEqual([e for e in errors if "qmlformat" not in e], [])
        context = (SHELL / "services/Plugins.qml").read_text(encoding="utf-8")
        for call in ('"achieve": () => false', '"progress": () => 0', '"achieved": () => false'):
            self.assertIn(call, context)


class StoryArchive(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.config, self.state = self.home / "config", self.home / "state"
        self.config.mkdir()
        self.state.mkdir()

    def run_script(self, *args):
        env = dict(os.environ, MEPHISTO_CONFIG_DIR=str(self.config), MEPHISTO_STATE_DIR=str(self.state))
        return subprocess.run([sys.executable, str(SHELL / "scripts/story-archive.py"), *args],
                              env=env, capture_output=True, text=True, timeout=20)

    def test_archive_roundtrip(self):
        (self.config / "save.json").write_text('{"player": {"trust": 3}}')
        (self.state / "novel.json").write_text("{}")
        dest = self.home / "out/story.tar.gz"
        self.assertEqual(self.run_script("make", str(dest)).returncode, 0)
        self.assertEqual(stat.S_IMODE(dest.stat().st_mode), 0o600)
        with tarfile.open(dest) as tar:
            self.assertEqual(sorted(tar.getnames()), ["config/save.json", "state/novel.json"])
            self.assertEqual(json.load(tar.extractfile("config/save.json")), {"player": {"trust": 3}})
        before = dest.read_bytes()
        self.assertEqual(self.run_script("make", str(dest)).returncode, 1)
        self.assertEqual(dest.read_bytes(), before)
        self.assertEqual([p.name for p in dest.parent.iterdir()], ["story.tar.gz"])

    def test_once_only_for_a_story(self):
        archive = self.state / "archives/story-saves.tar.gz"
        self.assertEqual(self.run_script("once").returncode, 0)
        (self.config / "save.json").write_text('{"version": 1, "runner": {"runs": 2}}')
        self.assertEqual(self.run_script("once").returncode, 0)
        self.assertFalse(archive.exists())
        (self.config / "save.json").write_text('{"version": 1, "player": {}}')
        self.assertEqual(self.run_script("once").returncode, 0)
        self.assertTrue(archive.exists())
        self.assertEqual(self.run_script("once").returncode, 0)


if __name__ == "__main__":
    unittest.main()
