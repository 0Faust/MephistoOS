"""The story AngelOS came with is gone: its names and files must not come back, and the saves of
people who played it are kept aside."""
import importlib.util
import io
import json
import os
import re
import shutil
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
    "Angel", "StreamAngel", "Story", "HellLook", "HellFx", "HellToys", "HellAmbient", "CircleFx", "Cracks",
    "AngelHelper", "AngelSprite", "DemonSprite", "ScreenCracks", "HellDress", "StartHell", "SetupPrequel",
    "GameDebug", "AppDuck", "AngelCam", "hellBar",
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
    "story", "services/Angel.qml", "services/StreamAngel.qml", "services/Story.qml", "config/HellLook.qml",
    "modules/y2k/sprites", "modules/y2k/AngelHelper.qml", "modules/background/circles", "modules/bar/StartHell.qml",
    "modules/settings/p5/dolls", "modules/settings/SetupPrequel.qml", "data/sounds/hell", "data/sounds/intro",
    "scripts/hell-sounds.py", "scripts/hell-wallpaper.py", "scripts/terminal-hell.py",
    "extras/sddm/mephistoos/AngelCam.qml", "extras/boot-cover/lines-lore.json",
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


# where the old name may stand: the licence, the credits, the record of what was, and the list
# the installed files are renamed by
ALLOWED_OLD_NAME = {
    "LICENSE", "CREDITS.md", "THIRD-PARTY.md", "CHANGELOG.md", "PROGRESS.md", "PARITY.md", "audit/", "docs/superpowers/",
    "shell/data/old-names.json", "shell/tests/test_no_legacy.py", "shell/tests/test_rename_installed.py",
    ".agents/skills/mephistoos/SKILL.md",
}


class OldName(unittest.TestCase):
    def test_old_name_only_where_allowed(self):
        listed = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=SHELL.parent, capture_output=True, text=True)
        if listed.returncode:
            self.skipTest("not a git checkout")
        found = []
        for rel in listed.stdout.splitlines():
            path = SHELL.parent / rel
            if rel.startswith(tuple(ALLOWED_OLD_NAME)) or not path.is_file():
                continue
            if "angelos" in rel.lower():
                found.append(rel)
            data = path.read_bytes()
            if b"\0" in data and path.suffix != ".qsb":
                continue
            for number, line in enumerate(data.split(b"\n"), 1):
                if b"angelos" in line.lower():
                    found.append(f"{rel}:{number}: {line.strip()[:90].decode(errors='replace')}")
        self.assertEqual(found, [], f"{len(found)} left")

    @unittest.skipUnless(shutil.which("node"), "node runs the shell's .js")
    def test_plugin_command_translated(self):
        js = (SHELL / "services/PluginCommand.js").read_text(encoding="utf-8").replace(".pragma library", "")
        js += """
const names = JSON.parse(process.argv[1]), dir = "/opt/Mephisto OS/shell";
console.log(JSON.stringify(JSON.parse(process.argv[2]).map(c => command(c, names, dir))));"""
        names = json.loads((SHELL / "data/old-names.json").read_text(encoding="utf-8"))["shell"]
        here = "qs -p '/opt/Mephisto OS/shell' ipc call "
        cases = {
            "qs -c angelos ipc call opencode resume": here + "opencode resume",
            "sleep 1; qs -c angelos ipc call x say \"it's a 'test'\" && true": "sleep 1; " + here + "x say \"it's a 'test'\" && true",
            "quickshell --config angelos ipc call a b": here + "a b",
            "qs -c angelos ipc call angelos settings": here + "mephistoos settings",
            "qs -c angelos ipc call angelos2 x": here + "angelos2 x",
            "qs -c mine ipc call a b": "qs -c mine ipc call a b",
            "echo qs -c angelos2 ipc call": "echo qs -c angelos2 ipc call",
            "notify-send hi": "notify-send hi",
        }
        out = subprocess.run(["node", "-e", js, json.dumps(names), json.dumps(list(cases))], capture_output=True, text=True)
        self.assertEqual(out.stderr, "")
        self.assertEqual(json.loads(out.stdout), list(cases.values()))


class OldSaves(unittest.TestCase):
    """What people kept under the old name is still found."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.env = {"HOME": str(self.home), "PATH": f"{self.home}/bin:/usr/bin:/bin", "MEPHISTO_LANG": "en"}
        (self.home / "bin").mkdir()

    def test_old_recovery_file_restored(self):
        save = self.home / "save.tar.gz"
        with tarfile.open(save, "w:gz") as tar:
            for name, text in {"angelos-recovery.json": '{"angelos": "recovery", "files": []}',
                               ".config/mephistoos/settings.json": '{"y2k": {"soundVolume": 0.3}}'}.items():
                info = tarfile.TarInfo(name)
                info.size = len(text)
                tar.addfile(info, io.BytesIO(text.encode()))
        ran = subprocess.run([sys.executable, str(SHELL / "scripts/recovery.py"), "import", str(save)], env=self.env, capture_output=True, text=True)
        self.assertEqual(ran.returncode, 0, ran.stderr)
        self.assertEqual(json.loads((self.home / ".config/mephistoos/settings.json").read_text()), {"sfx": {"soundVolume": 0.3}})

    def test_old_keyring_entry_found_and_cleared(self):
        tool = self.home / "bin/secret-tool"
        tool.write_text("""#!/bin/sh
echo "$*" >> "$HOME/calls"
[ "$1" = lookup ] && { [ "$3" = angelos-vault ] && echo kept || exit 1; }
exit 0
""")
        tool.chmod(0o755)
        code = f"import sys; sys.path.insert(0, {str(SHELL / 'scripts')!r}); import vault_support as v; " \
               "print(v.keyring('lookup', 'rbw', 'x')); v.keyring('clear', 'rbw', 'x'); v.keyring('store', 'rbw', 'x', 'new')"
        ran = subprocess.run([sys.executable, "-c", code], env=self.env, capture_output=True, text=True)
        self.assertEqual(ran.stdout.strip(), "(True, 'kept\\n')", ran.stderr)
        calls = (self.home / "calls").read_text()
        self.assertIn("clear service angelos-vault", calls)
        self.assertIn("clear service mephistoos-vault", calls)
        self.assertNotIn("store --label MephistoOS: x service angelos-vault", calls)

    def test_saved_values_renamed(self):
        config = self.home / ".config/mephistoos"
        config.mkdir(parents=True)
        (config / "settings.json").write_text(json.dumps({
            "appearance": {"iconStyle": "angelos"}, "bar": {"startLabel": "angelOS"}, "cursor": {"theme": "angelOS-Glitter", "size": 32}}))
        subprocess.run([sys.executable, str(SHELL / "scripts/settings-move.py")], env=self.env, check=True)
        self.assertEqual(json.loads((config / "settings.json").read_text()), {
            "appearance": {"iconStyle": "mephisto"}, "bar": {"startLabel": "MephistoOS"}, "cursor": {"theme": "MephistoOS-Glitter", "size": 32}})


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


class SettingsMove(unittest.TestCase):
    """What lived beside the angel's settings (sounds, the boot screen, sparkles) has its own places."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.config = Path(self.tmp.name)
        self.file = self.config / "settings.json"
        self.copy = self.config / "settings.json.before-story-removal"

    def move(self):
        r = subprocess.run([sys.executable, str(SHELL / "scripts/settings-move.py")], capture_output=True, text=True,
                           env=dict(os.environ, MEPHISTO_CONFIG_DIR=str(self.config)), timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)

    def write(self, data):
        self.file.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")

    def read(self):
        return json.loads(self.file.read_text(encoding="utf-8"))

    def test_y2k_values_move(self):
        self.write({"y2k": {"soundVolume": 0.3, "soundPack": "pc2k", "boot": False, "bootScreens": ["eDP-1"],
                            "sparkles": False, "character": "demon", "pranks": [{"id": "x"}]},
                    "desktop": {"snap": False}, "game": {"enabled": True, "calm": True},
                    "appearance": {"language": "ru", "motion": "full"}, "bar": {"startLabel": "пуск"}})
        before = self.file.read_bytes()
        self.move()
        self.assertEqual(self.read(), {
            "sfx": {"soundVolume": 0.3, "soundPack": "pc2k"}, "boot": {"screen": False, "screens": ["eDP-1"]},
            "desktop": {"snap": False, "sparkles": False}, "appearance": {"language": "ru", "motion": "calm"},
            "bar": {"startLabel": "пуск"}})
        self.assertEqual(self.copy.read_bytes(), before)
        moved = self.file.read_bytes()
        self.move()
        self.assertEqual(self.file.read_bytes(), moved)
        self.assertEqual(self.copy.read_bytes(), before)

    def test_newer_values_win(self):
        self.write({"y2k": {"sounds": True, "soundVolume": 0.3}, "sfx": {"sounds": False}})
        self.move()
        self.assertEqual(self.read(), {"sfx": {"sounds": False, "soundVolume": 0.3}})

    def test_second_old_file_keeps_first_copy(self):
        self.write({"y2k": {"sounds": False}})
        self.move()
        first = self.copy.read_bytes()
        self.write({"y2k": {"sounds": True}})       # an old backup restored later
        self.move()
        self.assertEqual(self.copy.read_bytes(), first)
        self.assertEqual(self.read(), {"sfx": {"sounds": True}})

    def test_gone_cursor_gives_way(self):
        self.write({"cursor": {"theme": "angelOS-Hell-Claw", "beforeHell": "Pixel-Golden", "beforeHellSize": 32,
                               "hell": "circle", "size": 24}})
        self.move()
        self.assertEqual(self.read(), {"cursor": {"theme": "Pixel-Golden", "size": 32}})
        self.write({"cursor": {"theme": "Pixel-Golden", "hellPick": "angelOS-Hell", "beforeHell": "", "size": 24}})
        self.move()
        self.assertEqual(self.read(), {"cursor": {"theme": "Pixel-Golden", "size": 24}})

    def test_odd_files_left_alone(self):
        for text in ("{\"y2k\": {", "[]", "{\"bar\": {\"edge\": \"top\"}}"):
            self.file.write_text(text)
            self.move()
            self.assertEqual(self.file.read_text(), text)
        self.assertFalse(self.copy.exists())
        self.write({"y2k": None, "game": 3, "cursor": [], "desktop": "x"})
        self.move()
        self.assertEqual(self.read(), {"cursor": [], "desktop": "x"})
        self.file.unlink()
        self.move()
        self.assertFalse(self.file.exists())

    def test_link_mode_and_last_good(self):
        real = self.config / "elsewhere.json"
        real.write_text('{"y2k": {"boot": false}}')
        real.chmod(0o600)
        self.file.symlink_to(real)
        good = self.config / "settings.json.last-good"
        good.write_text('{"y2k": {"boot": false}}')
        self.move()
        self.assertTrue(self.file.is_symlink())
        self.assertEqual(stat.S_IMODE(real.stat().st_mode), 0o600)
        self.assertEqual(self.read(), {"boot": {"screen": False}})
        self.assertEqual(json.loads(good.read_text()), {"boot": {"screen": False}})

    def test_own_presets_follow(self):
        presets = self.config / "presets.json"
        presets.write_text(json.dumps({"presets": [{"id": "my-a", "name": "A", "set": {
            "y2k.sounds": False, "y2k.boot": False, "y2k.sparkles": True, "y2k.character": "demon", "bar.edge": "top"}}]}))
        self.move()
        self.assertEqual(json.loads(presets.read_text())["presets"][0]["set"], {
            "sfx.sounds": False, "boot.screen": False, "desktop.sparkles": True, "bar.edge": "top"})

    def test_moved_keys_exist(self):
        spec = importlib.util.spec_from_file_location("settings_move", SHELL / "scripts/settings-move.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        schema = (SHELL / "config/SettingsSchema.qml").read_text(encoding="utf-8")
        for section, keys in mod.MOVED.items():
            body = schema.split(f"property JsonObject {section}: JsonObject {{", 1)[1].split("\n    }\n", 1)[0]
            for old, new in keys.items():
                self.assertRegex(body, rf"property \w+ {new}:", f"{section}.{new}")
        self.assertNotIn("property JsonObject y2k", schema)
        for start in ("bin/mephisto", "../session/mephistoos-session.sh", "scripts/recovery.py", "scripts/mephisto-backup.py"):
            self.assertIn("settings-move.py", (SHELL / start).read_text(encoding="utf-8"), start)


if __name__ == "__main__":
    unittest.main()
