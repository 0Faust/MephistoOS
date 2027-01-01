#!/usr/bin/env python3
"""scripts/dotfiles-update.sh end to end: real git repositories, stand-ins for Umbriel and the installer."""
from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
INSTALL = '''#!/usr/bin/env bash
# like the real one: without a terminal there is nobody to give sudo a password
[[ " $* " == *" --no-session "* ]] || { echo "sudo: a terminal is required"; exit 1; }
mkdir -p "$HOME/.config/mephistoos"; echo "new = 1" >"$HOME/.config/mephistoos/umbriel-desktop.toml"
'''
UMBRIEL = '#!/usr/bin/env bash\n[[ "$1 $2" == "config validate" ]] || exit 2\n[[ ! -e "$HOME/refuse" ]] || grep -q old "$4" || { echo "error: bad key"; exit 1; }\n'


class Update(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name)
        (self.home / "bin").mkdir()
        conf = self.home / ".config/mephistoos"
        conf.mkdir(parents=True)
        self.toml = conf / "umbriel-desktop.toml"
        self.toml.write_text("old = 1\n")
        self._tool("umbriel", UMBRIEL)
        self.env = {"HOME": str(self.home), "PATH": f"{self.home}/bin:/usr/bin:/bin", "LANG": "C.UTF-8",
                    "SYSTEM_UPGRADE": "0", "XDG_RUNTIME_DIR": str(self.home), "PYTHONDONTWRITEBYTECODE": "1",
                    "GIT_CONFIG_GLOBAL": "/dev/null", **{f"GIT_{w}_{k}": "t@t" for w in ("AUTHOR", "COMMITTER") for k in ("NAME", "EMAIL")}}
        origin = self.home / "origin"
        (origin / "shell/scripts").mkdir(parents=True)
        (origin / "install.sh").write_text(INSTALL)
        for name in ("dotfiles-update.sh", "update-txn.py"):
            shutil.copy(REPO / "shell/scripts" / name, origin / "shell/scripts" / name)
        self.git(origin, "init", "-q", "-b", "main")
        self.commit(origin, "one")
        self.clone = self.home / "MephistoOS"
        self.git(self.home, "clone", "-q", str(origin), str(self.clone))
        (conf / "dotfiles-source").write_text(f"repo={self.clone}\nremote={origin}\n")
        self.old = self.git(self.clone, "rev-parse", "HEAD")
        (origin / "new.txt").write_text("x")
        self.commit(origin, "two")
        self.new = self.git(origin, "rev-parse", "HEAD")

    def tearDown(self):
        self.tmp.cleanup()

    def _tool(self, name, text):
        (self.home / "bin" / name).write_text(text)
        (self.home / "bin" / name).chmod(0o755)

    def git(self, where, *args):
        return subprocess.run(["git", "-C", str(where), *args], env=self.env, check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, where, message):
        self.git(where, "add", "-A")
        self.git(where, "commit", "-q", "-m", message)

    def script(self, *args):
        return subprocess.run(["bash", str(REPO / "shell/scripts/dotfiles-update.sh"), *args], env=self.env,
                              stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)

    def test_update_goes_through(self):
        done = self.script(str(self.clone))
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn(f"UPDATED {self.old} {self.new} 1", done.stdout)

    def test_refused_config_fails_and_restore_brings_everything_back(self):
        (self.home / "refuse").touch()
        done = self.script(str(self.clone))
        self.assertEqual(done.returncode, 12, done.stdout + done.stderr)
        self.assertIn("FAILED umbriel-validate", done.stdout)
        backup = next(line.split(" ", 1)[1] for line in done.stdout.splitlines() if line.startswith("BACKUP "))
        back = self.script("--restore", backup)
        self.assertEqual(back.returncode, 0, back.stdout + back.stderr)
        self.assertEqual(self.toml.read_text(), "old = 1\n")
        self.assertEqual(self.git(self.clone, "rev-parse", "HEAD"), self.old)


if __name__ == "__main__":
    unittest.main()
