"""What people made, set or wrote before the rename keeps working, whichever way the shell starts."""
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
NAMES = json.loads((SHELL / "data/old-names.json").read_text(encoding="utf-8"))["names"]


class Tmp(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)


class Scenes(Tmp):
    def test_scene_of_the_old_name_is_listed(self):
        old = next(iter(NAMES))
        for name in (old, "mephistoos", "someone"):
            d = self.root / "walls" / name
            d.mkdir(parents=True)
            (d / "neutral.png").write_bytes(b"x")
            (d / "scene.json").write_text(json.dumps({"schema": f"{name}.layered-scene.v1", "neutral_pose": {"reference": "neutral.png"}}))
        out = subprocess.run([sys.executable, str(SHELL / "scripts/scene-list.py"), str(self.root / "walls")],
                             capture_output=True, text=True, check=True).stdout
        self.assertEqual([Path(line.split("\t")[0]).name for line in out.splitlines()], [old, "mephistoos"])


@unittest.skipUnless(shutil.which("node"), "node runs the shell's .js")
class CursorNames(unittest.TestCase):
    def test_only_our_own_sets_can_be_gone(self):
        js = (SHELL / "services/CursorNames.js").read_text(encoding="utf-8").replace(".pragma library", "")
        js += "\nconst [names, made, asked] = JSON.parse(process.argv[1]); console.log(JSON.stringify(asked.filter(n => isGone(n, made, names))));"
        made = ["MephistoOS-Pixel", "macOS", "We10XOS"]
        asked = ["MephistoOS-Pixel", "MephistoOS-Frost", list(NAMES)[1] + "-Hell", "macOS", "macOS-BigSur", "We10XOS-dark", "Adwaita", ""]
        say = lambda *a: json.loads(subprocess.run(["node", "-e", js, json.dumps(a)], capture_output=True, text=True, check=True).stdout)
        self.assertEqual(say(NAMES, made, asked), ["MephistoOS-Frost", list(NAMES)[1] + "-Hell"])
        self.assertEqual(say(NAMES, [], asked), [], "nothing is gone before the list is read")


@unittest.skipUnless(shutil.which("qs"), "needs quickshell")
class SettingsInTheShell(Tmp):
    """The shell itself, on settings nobody moved: started by the supervisor after a crash, or
    reloaded, it must not write them back without the sections it doesn't know."""

    def setUp(self):
        super().setUp()
        self.conf = self.root / "config"
        self.conf.mkdir()
        shell = self.root / "shell"
        shell.mkdir()
        for name in ("config", "services", "widgets", "data", "scripts"):
            (shell / name).symlink_to(SHELL / name)
        (shell / "shell.qml").write_text("""
import QtQuick
import Quickshell
import qs.config
ShellRoot {
    Timer {
        running: Config.ready; interval: 1500
        onTriggered: { Config.osd.enabled = Config.osd.enabled; Config.persist(); console.log("VOLUME", Config.sfx.soundVolume); Qt.quit(); }
    }
}
""")
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(("MEPHISTO_", "XDG_", "WAYLAND", "DBUS_", "DISPLAY"))}
        run = self.root / "run"
        run.mkdir(mode=0o700)
        self.env.update(HOME=str(self.root), XDG_RUNTIME_DIR=str(run), MEPHISTO_CONFIG_DIR=str(self.conf), QT_QPA_PLATFORM="offscreen",
                        QT_QUICK_BACKEND="software", DBUS_SESSION_BUS_ADDRESS="unix:path=/nowhere")
        self.shell = shell

    def test_unmoved_settings_survive(self):
        (self.conf / "settings.json").write_text(json.dumps(
            {"y2k": {"soundVolume": 0.123, "boot": "none", "sparkles": False}, "appearance": {"language": "en"}}))
        r = subprocess.run(["qs", "-p", str(self.shell)], env=self.env, capture_output=True, text=True, timeout=40)
        said = r.stdout + r.stderr
        self.assertIn("VOLUME 0.123", said, said[-2000:])
        now = json.loads((self.conf / "settings.json").read_text())
        self.assertEqual(now["sfx"]["soundVolume"], 0.123)
        self.assertNotIn("y2k", now)
        self.assertTrue((self.conf / "settings.json.before-story-removal").exists())


class Cli(Tmp):
    """`mephisto WORD` as the shell's own texts, menus and help name it."""

    def setUp(self):
        super().setUp()
        self.calls = self.root / "calls"
        (self.root / "bin").mkdir()
        qs = self.root / "bin/qs"
        # the shell's own list of functions, and a record of what was called
        listed = ["target serp", "  function other(): void", "target mephistoos"] + [
            f"  function {n}({a}): {r}" for n, a, r in
            re.findall(r"^    function (\w+)\((.*?)\): (\w+)", (SHELL / "modules/Ipc.qml").read_text(encoding="utf-8"), re.M)]
        (self.root / "listed").write_text("\n".join(listed) + "\n")
        qs.write_text(f'''#!/usr/bin/env bash
if [[ "$*" == *" ipc show" ]]; then cat "{self.root}/listed"; exit 0; fi
printf '%s\\0' "${{@:3}}" >>"{self.calls}"; printf '\\n' >>"{self.calls}"
''')
        qs.chmod(0o755)
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("MEPHISTO_")}
        self.env.update(HOME=str(self.root), XDG_RUNTIME_DIR=str(self.root), PATH=f"{self.root}/bin:{os.environ['PATH']}")

    def say(self, *args):
        self.calls.write_text("")
        r = subprocess.run(["bash", str(SHELL / "bin/mephisto"), *args], env=self.env, cwd=self.root, capture_output=True, text=True)
        return r.returncode, [c.split("\0")[3:-1] for c in self.calls.read_text().split("\n") if c]

    def test_the_file_menus_commands(self):
        (self.root / "a b.mp4").touch()
        a, b = str(self.root / "a b.mp4"), str(self.root / "c.mp4")
        Path(b).touch()
        self.assertEqual(self.say("quicklook", "a b.mp4"), (0, [["quicklook", a]]))
        self.assertEqual(self.say("discord", a, b), (0, [["discord", a], ["discord", b]]))

    def test_share_sends_all_files_at_once(self):
        (self.root / "x").touch()
        (self.root / "y").touch()
        self.calls.write_text("")
        subprocess.run(["bash", str(SHELL / "bin/mephisto"), "share", "x", "y"], env=self.env, cwd=self.root, check=True)
        self.assertEqual(self.calls.read_text().split("\0")[3:-1], ["share", f"{self.root}/x\n{self.root}/y"])

    def test_any_function_of_the_shell(self):
        self.assertEqual(self.say("preset", "apply", "calm"), (0, [["preset", "apply calm"]]))
        self.assertEqual(self.say("lock"), (0, [["lock"]]))
        self.assertEqual(self.say("vault"), (0, [["vault", ""]]))

    def test_unknown_word(self):
        self.assertEqual(self.say("nonsense"), (2, []))
        self.assertEqual(self.say("other"), (2, []), "another handler's function")

    def test_scripts_behind_a_word(self):
        cli = (SHELL / "bin/mephisto").read_text(encoding="utf-8")
        for script in ("updates-cli.py", "devices.py"):
            self.assertTrue(f"shell/scripts/{script}" in cli, script)
        r = subprocess.run(["bash", str(SHELL / "bin/mephisto"), "devices", "--help"], env=self.env, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)

    def test_updates_asks_the_running_shell(self):
        self.say("updates", "status")
        self.assertEqual(self.calls.read_text().split("\n")[0].split("\0")[1:-1], ["call", "mephistoos", "updates", "status"])

    def test_nautilus_menus_find_the_shell(self):
        for name in ("share", "mediafix"):
            text = (SHELL / f"extras/nautilus/mephistoos_{name}.py").read_text(encoding="utf-8")
            code = text[text.index("SHELL_DIR ="):text.index("\n\n", text.index("SHELL_DIR ="))]
            (self.root / ".local/bin").mkdir(parents=True, exist_ok=True)
            link = self.root / ".local/bin/mephisto"
            if not link.is_symlink():
                link.symlink_to(SHELL / "bin/mephisto")
            r = subprocess.run([sys.executable, "-c", f"import os\n{code}\nprint(globals().get('MEPHISTO') or SETUP)"],
                               env=self.env, capture_output=True, text=True, check=True)
            self.assertTrue(Path(r.stdout.strip()).is_file(), r.stdout)


if __name__ == "__main__":
    unittest.main()
