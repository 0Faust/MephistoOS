#!/usr/bin/env python3
"""install.sh and the `input` group: asked on a terminal only, never done silently."""
from __future__ import annotations

import os
import pty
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


if __name__ == "__main__":
    unittest.main()
