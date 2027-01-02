"""Files the shell put into the home folder under its old name follow the new one; what a person
changed or linked from elsewhere stays and is reported."""
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]
SCRIPT = SHELL / "scripts/rename-installed.py"


class RenameInstalled(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name) / "home"
        self.home.mkdir()

    def put(self, rel, text=""):
        path = self.home / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def read(self, rel):
        return (self.home / rel).read_text(encoding="utf-8")

    def has(self, rel):
        return os.path.lexists(self.home / rel)

    def run_it(self, what="apply"):
        r = subprocess.run([sys.executable, str(SCRIPT), what, "--home", str(self.home)], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        out = json.loads(r.stdout)
        self.assertEqual(sorted(out), ["kept", "moved", "removed"])
        return out

    def tree(self):
        return {str(p.relative_to(self.home)): (os.readlink(p) if p.is_symlink() else p.read_bytes() if p.is_file() else None)
                for p in self.home.rglob("*")}

    def gtk(self, css="/* MephistoOS wallpaper / dark (GTK4) — generated */\n"):
        self.put(".config/gtk-4.0/angelos.css", css + '@import url("angelos-decor.css");\na { b: url("angelos-assets/x.svg"); }\n')
        self.put(".config/gtk-4.0/angelos-decor.css", "/* MephistoOS window buttons: off */\n")
        self.put(".config/gtk-4.0/angelos-assets/x.svg", "<svg/>")
        self.put(".config/gtk-4.0/gtk.css", '@import url("angelos.css");\n.mine { color: red; }\n')

    def test_own_file_replaced(self):
        self.put(".config/foot/themes/angelos", "# angelOS wallpaper / dark\n[colors-dark]\n")
        self.put(".config/foot/foot.ini", "[main]\ninclude=~/.config/foot/themes/angelos\n")
        out = self.run_it()
        self.assertFalse(self.has(".config/foot/themes/angelos"))
        self.assertEqual(self.read(".config/foot/themes/mephistoos"), "# MephistoOS wallpaper / dark\n[colors-dark]\n")
        self.assertIn("themes/mephistoos\n", self.read(".config/foot/foot.ini"))
        self.assertEqual(out["kept"], [])

    def test_changed_file_kept_and_reported(self):
        self.gtk(css="/* my own colours */\n")
        before = self.tree()
        out = self.run_it()
        self.assertEqual(self.tree(), before, "nothing of a group with the person's own file moves")
        self.assertEqual(len(out["kept"]), 1, out)
        self.assertIn(".config/gtk-4.0/angelos.css", out["kept"][0])

    def test_gtk_import_line_follows(self):
        self.gtk()
        self.run_it()
        self.assertEqual(self.read(".config/gtk-4.0/gtk.css"), '@import url("mephistoos.css");\n.mine { color: red; }\n')
        self.assertIn('url("mephistoos-decor.css")', self.read(".config/gtk-4.0/mephistoos.css"))
        self.assertIn('url("mephistoos-assets/x.svg")', self.read(".config/gtk-4.0/mephistoos.css"))
        self.assertTrue(self.has(".config/gtk-4.0/mephistoos-assets/x.svg"))
        self.assertFalse([p for p in self.tree() if "angelos" in p])

    def test_second_run_does_nothing(self):
        self.gtk()
        self.assertTrue(self.run_it()["moved"])
        before = self.tree()
        self.assertEqual(self.run_it(), {"moved": [], "removed": [], "kept": []})
        self.assertEqual(self.tree(), before)

    def test_symlink_not_followed(self):
        outside = self.home.parent / "dotfiles.css"
        outside.write_text("/* MephistoOS — generated */\n")
        (self.home / ".config/gtk-3.0").mkdir(parents=True)
        (self.home / ".config/gtk-3.0/angelos.css").symlink_to(outside)
        mine = self.home.parent / "gtk.css"
        mine.write_text('@import url("angelos.css");\n')
        self.gtk()
        (self.home / ".config/gtk-4.0/gtk.css").unlink()
        (self.home / ".config/gtk-4.0/gtk.css").symlink_to(mine)
        out = self.run_it()
        self.assertEqual(outside.read_text(), "/* MephistoOS — generated */\n")
        self.assertEqual(mine.read_text(), '@import url("angelos.css");\n')
        self.assertTrue(self.has(".config/gtk-3.0/angelos.css") and self.has(".config/gtk-4.0/angelos.css"))
        self.assertEqual(len(out["kept"]), 2, out)

    def test_plan_changes_nothing(self):
        self.gtk()
        before = self.tree()
        plan = self.run_it("plan")
        self.assertEqual(self.tree(), before)
        self.assertEqual(plan, self.run_it())

    def test_fresh_file_wins_over_old(self):
        """the new shell has already written its colours: the old ones just go"""
        self.gtk()
        self.put(".config/gtk-4.0/mephistoos.css", "/* MephistoOS fresh */\n")
        out = self.run_it()
        self.assertEqual(self.read(".config/gtk-4.0/mephistoos.css"), "/* MephistoOS fresh */\n")
        self.assertIn("mephistoos.css", self.read(".config/gtk-4.0/gtk.css"))
        self.assertEqual(out["removed"], [".config/gtk-4.0/angelos.css"])

    def test_own_links_point_to_the_new_file(self):
        theme = self.put(".local/share/mephistoos/browsers/firefox/angelos-theme.css", "/* MephistoOS */\n")
        chrome = self.home / ".config/mozilla/firefox/a.default/chrome"
        chrome.mkdir(parents=True)
        (chrome / "angelos-theme.css").symlink_to(theme)
        self.put(".config/mozilla/firefox/a.default/chrome/userChrome.css", '/* MephistoOS begin */\n@import url("angelos-theme.css");\n')
        pixel = self.put(".local/share/icons/angelOS-Pixel/index.theme", "[Icon Theme]\nName=angelOS Pixel\n").parent
        (self.home / ".icons").mkdir()
        (self.home / ".icons/angelOS-Pixel").symlink_to(pixel)
        self.put(".icons/default/index.theme", "[Icon Theme]\nInherits=angelOS-Pixel\n")
        out = self.run_it()
        self.assertEqual(out["kept"], [])
        self.assertEqual((chrome / "mephistoos-theme.css").read_text(), "/* MephistoOS */\n")
        self.assertIn('"mephistoos-theme.css"', (chrome / "userChrome.css").read_text())
        self.assertTrue((self.home / ".icons/MephistoOS-Pixel/index.theme").is_file())
        self.assertIn("Inherits=MephistoOS-Pixel", self.read(".icons/default/index.theme"))

    def test_fonts_join_the_new_folder(self):
        self.put(".local/share/fonts/angelos/cozette/a.ttf", "same")
        self.put(".local/share/fonts/angelos/pixelify/b.ttf", "b")
        self.put(".local/share/fonts/angelos/.uuid", "1")
        self.put(".local/share/fonts/mephistoos/cozette/a.ttf", "same")
        self.put(".local/share/fonts/mephistoos/.uuid", "2")
        out = self.run_it()
        self.assertEqual(out["kept"], [])
        self.assertFalse(self.has(".local/share/fonts/angelos"))
        self.assertEqual(self.read(".local/share/fonts/mephistoos/pixelify/b.ttf"), "b")
        self.assertEqual(self.read(".local/share/fonts/mephistoos/.uuid"), "2")

    def test_different_font_kept(self):
        self.put(".local/share/fonts/angelos/cozette/a.ttf", "mine")
        self.put(".local/share/fonts/mephistoos/cozette/a.ttf", "theirs")
        out = self.run_it()
        self.assertEqual(self.read(".local/share/fonts/angelos/cozette/a.ttf"), "mine")
        self.assertEqual(len(out["kept"]), 1)

    def test_leftovers_of_the_story_go_unless_changed(self):
        self.put(".config/fish/conf.d/angelos-realm.fish", "# MephistoOS: the terminal in hell (Settings)\n")
        self.put(".config/fish/conf.d/mephistoos-realm.fish", "# mine now\n")
        out = self.run_it()
        self.assertEqual(out["removed"], [".config/fish/conf.d/angelos-realm.fish"])
        self.assertTrue(self.has(".config/fish/conf.d/mephistoos-realm.fish"))

    def test_nothing_with_a_persons_lines_is_lost(self):
        """the header is still ours, the lines below may not be: put aside, never deleted"""
        self.gtk()
        mine = "# MephistoOS: the terminal in hell (Settings)\nalias ll 'eza -la'\n"
        self.put(".config/fish/conf.d/angelos-realm.fish", mine)
        self.put(".config/gtk-4.0/mephistoos.css", "/* MephistoOS wallpaper / dark (GTK4) — generated */\n")
        old = self.read(".config/gtk-4.0/angelos.css")
        self.put(".config/strata/actions/angelos-open/action.toml", "# written by MephistoOS\nname = 'mine'\n")
        self.put(".config/strata/actions/mephistoos-open/action.toml", "# written by MephistoOS\n")
        self.run_it()
        aside = [p for p in self.home.glob(".local/state/mephistoos/backups/old-names-*") if p.is_dir()]
        self.assertEqual(len(aside), 1)
        self.assertEqual((aside[0] / ".config/fish/conf.d/angelos-realm.fish").read_text(), mine)
        self.assertEqual((aside[0] / ".config/gtk-4.0/angelos.css").read_text(), old)
        self.assertIn("mine", (aside[0] / ".config/strata/actions/angelos-open/action.toml").read_text())
        self.assertFalse(self.has(".config/fish/conf.d/angelos-realm.fish"))

    def test_second_backup_kept(self):
        """what the person had before the shell is never thrown away"""
        self.put(".config/fastfetch/config.before-angelos.jsonc", "first")
        self.put(".config/fastfetch/config.before-mephistoos.jsonc", "second")
        out = self.run_it()
        self.assertEqual(self.read(".config/fastfetch/config.before-angelos.jsonc"), "first")
        self.assertEqual((out["removed"], len(out["kept"])), ([], 1))

    def test_runs_before_the_shell_starts(self):
        """wherever the settings are moved, the files are renamed too"""
        for rel in ("session/mephistoos-session.sh", "shell/bin/mephisto", "install.sh"):
            self.assertIn("rename-installed.py\" apply", (SHELL.parent / rel).read_text(encoding="utf-8"), rel)

    def test_trial_shell_leaves_the_home_alone(self):
        self.gtk()
        before = self.tree()
        env = dict(os.environ, HOME=str(self.home), MEPHISTO_CONFIG_DIR=str(self.home / "trial"))
        r = subprocess.run([sys.executable, str(SCRIPT), "apply"], env=env, capture_output=True, text=True)
        self.assertEqual((r.returncode, self.tree()), (0, before))

    def test_doctor_reports_kept(self):
        self.gtk(css="/* mine */\n")
        env = dict(os.environ, HOME=str(self.home))
        env.pop("MEPHISTO_CONFIG_DIR", None)
        code = "import sys; sys.path.insert(0, sys.argv[1]); import doctor, json; print(json.dumps(doctor.check_old_names()))"
        r = subprocess.run([sys.executable, "-c", code, str(SHELL / "scripts")], env=env, capture_output=True, text=True)
        found = json.loads(r.stdout or "{}")
        self.assertEqual(found.get("level"), "warn", r.stderr)
        self.assertIn(".config/gtk-4.0/angelos.css", found["detail"])

    def test_old_folders_untouched(self):
        for rel in (".config/angelos/settings.json", ".local/share/angelos/x", ".local/state/angelos/y", ".cache/angelos/z"):
            self.put(rel, "angelos")
        before = self.tree()
        self.assertEqual(self.run_it(), {"moved": [], "removed": [], "kept": []})
        self.assertEqual(self.tree(), before)

    def test_home_folder_of_that_name(self):
        """/home/angelos stays /home/angelos inside the files"""
        self.home = self.home.parent / "angelos"
        self.put(".config/qt6ct/colors/angelos.conf", "[ColorScheme]\n# MephistoOS (scripts/qt-theme.py)\n")
        self.put(".config/qt6ct/qt6ct.conf", f"[Appearance]\ncolor_scheme_path={self.home}/.config/qt6ct/colors/angelos.conf\n")
        self.run_it()
        self.assertIn(f"={self.home}/.config/qt6ct/colors/mephistoos.conf", self.read(".config/qt6ct/qt6ct.conf"))

    def test_mode_kept(self):
        self.put(".config/strata/themes/angelos.toml", "# written by MephistoOS\n")
        path = self.put(".config/strata/settings.toml", 'theme = "angelos"\nnote = "angelosaurus"\n')
        path.chmod(0o600)
        self.run_it()
        self.assertEqual(path.read_text(), 'theme = "mephistoos"\nnote = "angelosaurus"\n')
        self.assertEqual(path.stat().st_mode & 0o777, 0o600)


if __name__ == "__main__":
    unittest.main()
