#!/usr/bin/env python3
"""install.sh and the `input` group: asked on a terminal only, never done silently."""
from __future__ import annotations

import os
import pty
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
TEXT = (REPO / "install.sh").read_text(encoding="utf-8")


def block():
    start = TEXT.index("# Umbriel tells the shell when a key goes down")
    return TEXT[start:TEXT.index('if [[ "$ENABLE_SDDM" -eq 1 ]]; then', start)]


def helper():
    start = TEXT.index("in_input_group() {")
    return TEXT[start:TEXT.index("\n", start)]


class InputGroup(unittest.TestCase):
    def run_block(self, answer=None, groups="wheel", ask=1, no_session=0):
        """the sudo calls made; answer None: no terminal"""
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / "log"
            log.touch()
            script = Path(tmp) / "run.sh"
            script.write_text("set -euo pipefail\nME=me\n"
                              f"INPUT_GROUP={ask}\nNO_SESSION={no_session}\n"
                              f"id() {{ echo '{groups}'; }}\nsudo() {{ echo \"$*\" >>'{log}'; }}\n"
                              + helper() + "\n" + block() + "echo END\n", encoding="utf-8")
            if answer is None:
                r = subprocess.run(["bash", script], stdin=subprocess.DEVNULL, capture_output=True,
                                   text=True, start_new_session=True, timeout=10)
                self.assertEqual(r.returncode, 0, r.stderr)
                return log.read_text()
            pid, fd = pty.fork()
            if pid == 0:
                os.execvp("bash", ["bash", str(script)])
            os.write(fd, answer.encode() + b"\n")
            out = b""
            while True:
                try:
                    part = os.read(fd, 4096)
                except OSError:
                    break
                if not part:
                    break
                out += part
            self.assertEqual(os.waitpid(pid, 0)[1], 0, out)
            self.assertIn(b"END", out)
            return log.read_text()

    def test_yes(self):
        for answer in ("", "y", "да"):
            self.assertEqual(self.run_block(answer), "usermod -aG input me\n", answer)

    def test_no(self):
        self.assertEqual(self.run_block("n"), "")

    def test_never_without_a_terminal(self):
        self.assertEqual(self.run_block(None), "")

    def test_not_asked(self):
        self.assertEqual(self.run_block("y", groups="wheel input"), "")
        self.assertEqual(self.run_block("y", ask=0), "")
        self.assertEqual(self.run_block("y", no_session=1), "")


class Fonts(unittest.TestCase):
    """the faces a theme starts with are there after a fresh install (Pixeloid comes only by hand)"""
    def test_default_faces_are_installed(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location("fonts", REPO / "shell/scripts/fonts.py")
        fonts = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(fonts)
        asked = re.search(r"for font in ([a-z ]+); do", TEXT)
        self.assertIsNotNone(asked, "install.sh names the fonts it downloads")
        have = {family for f in fonts.CATALOG if f["id"] in asked[1].split() and f["assets"] for family in f["families"]}
        theme = (REPO / "shell/config/Theme.qml").read_text(encoding="utf-8")
        chains = re.findall(r"firstFont\(\[([^\]]+)\]\)", theme)
        self.assertEqual(len(chains), 2, "the title and the monospace face")
        for chain in chains:
            last = re.findall(r'"([^"]+)"', chain)
            self.assertTrue(len(last) > 1 and set(last[1:]) <= have, f"{last}: {have}")


class OneCommand(unittest.TestCase):
    """a fresh Arch has no git: the script puts it in itself, before it clones"""
    def run_it(self, *args, git_after=False):
        with tempfile.TemporaryDirectory() as tmp:
            bin_dir, log = Path(tmp) / "bin", Path(tmp) / "log"
            bin_dir.mkdir()
            for tool in ("bash", "id", "grep", "cat", "env", "chmod"):
                (bin_dir / tool).symlink_to(shutil.which(tool))
            fake = f'#!/usr/bin/env bash\necho "$(basename "$0") $*" >>"{log}"\n'
            git = fake + 'if [[ "$1" == clone ]]; then echo clone; exit 3; fi\n'
            (bin_dir / "pacman").write_text(fake)
            (bin_dir / "sudo").write_text(fake + (f"cat >'{bin_dir}/git' <<'G'\n{git}G\nchmod +x '{bin_dir}/git'\n" if git_after else ""))
            (bin_dir / "basename").symlink_to(shutil.which("basename"))
            for tool in ("pacman", "sudo"):
                (bin_dir / tool).chmod(0o755)
            pid, fd = pty.fork()
            if pid == 0:
                os.execve(shutil.which("bash"), ["bash", str(REPO / "install-one-command.sh"), *args],
                          {"PATH": str(bin_dir), "HOME": tmp})
            out = b""
            while True:
                try:
                    part = os.read(fd, 4096)
                except OSError:
                    break
                if not part:
                    break
                out += part
            code = os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1])
            return code, out.decode(), log.read_text() if log.exists() else ""

    @unittest.skipUnless(Path("/etc/arch-release").exists(), "Arch only")
    def test_git_comes_with_the_packages(self):
        code, out, log = self.run_it(git_after=True)
        self.assertIn("sudo pacman -Syu --needed git ", log, out)
        self.assertIn("git clone", log, out)
        self.assertEqual(code, 3, out)

    @unittest.skipUnless(Path("/etc/arch-release").exists(), "Arch only")
    def test_dry_run_without_git(self):
        code, out, log = self.run_it("--dry-run")
        self.assertEqual((code, log), (0, ""), out)

    @unittest.skipUnless(Path("/etc/arch-release").exists(), "Arch only")
    def test_skip_packages_needs_git(self):
        code, out, _ = self.run_it("--skip-packages")
        self.assertEqual(code, 1, out)
        self.assertIn("git", out)


if __name__ == "__main__":
    unittest.main()
