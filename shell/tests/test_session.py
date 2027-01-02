#!/usr/bin/env python3
"""session/mephistoos-session.sh with stand-ins for Umbriel and Quickshell, in a temporary HOME."""
from __future__ import annotations

import os
import socket
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]

UMBRIEL = '''#!/usr/bin/env python3
import os, signal, socket, sys, time
if sys.argv[1:2] == ["config"]:
    sys.exit(0)
signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
s = socket.socket(socket.AF_UNIX)
name = os.environ["XDG_RUNTIME_DIR"] + "/umbriel-wayland-7.sock"
if os.path.exists(name):
    os.unlink(name)
s.bind(name)
s.listen(20)
print("Xwayland listening on DISPLAY=:77", flush=True)
end = time.time() + 4
while time.time() < end:
    time.sleep(0.1)
'''
QS = '#!/usr/bin/env bash\necho "qs up $WAYLAND_DISPLAY"\nexec -a "qs $*" sleep 300\n'


def session_processes(root: Path) -> list[str]:
    """whatever still runs with this test's HOME"""
    found = []
    for proc in Path("/proc").glob("[0-9]*"):
        try:
            if f"HOME={root}".encode() in (proc / "environ").read_bytes().split(b"\0"):
                found.append((proc / "cmdline").read_bytes().replace(b"\0", b" ").decode())
        except OSError:
            continue
    return [c for c in found if c]


class Renderer(unittest.TestCase):
    def block(self, cards, env=()):
        text = (REPO / "session/mephistoos-session.sh").read_text(encoding="utf-8")
        start = text.index("# No graphics card")
        with tempfile.TemporaryDirectory() as tmp:
            for name in cards:
                (Path(tmp) / name).touch()
            script = text[start:text.index("\nfi\n", start) + 4].replace("/dev/dri", tmp) + 'echo "${WLR_RENDERER_ALLOW_SOFTWARE-none}"'
            return subprocess.run(["bash", "-euc", script], env={"PATH": "/usr/bin", **dict(env)}, capture_output=True, text=True).stdout.strip()

    def test_a_machine_without_a_graphics_card(self):
        """a virtual machine: Umbriel refuses to start unless told that the processor may draw"""
        self.assertEqual(self.block(["card0"]), "1")
        self.assertEqual(self.block(["card0"], {"WLR_RENDERER_ALLOW_SOFTWARE": "0"}), "0")

    def test_a_card_is_used(self):
        self.assertEqual(self.block(["card0", "renderD128"]), "none")


class Session(unittest.TestCase):
    def test_nothing_survives_the_session(self):
        self.check()

    def test_socket_left_by_a_broken_session(self):
        """Umbriel takes the same name again: that one is ours, not another session's"""
        self.check(stale=True)

    def check(self, stale=False):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bin_dir = root / "bin"
            bin_dir.mkdir()
            (root / "run").mkdir(mode=0o700)
            if stale:
                with socket.socket(socket.AF_UNIX) as left:
                    left.bind(str(root / "run/umbriel-wayland-7.sock"))
            for name, text in (("umbriel", UMBRIEL), ("qs", QS), ("dbus-update-activation-environment", "#!/bin/sh\n"),
                               ("systemctl", "#!/bin/sh\n")):
                (bin_dir / name).write_text(text)
                (bin_dir / name).chmod(0o755)
            env = {"PATH": f"{bin_dir}:{os.environ['PATH']}", "HOME": str(root), "XDG_RUNTIME_DIR": str(root / "run"),
                   "LANG": "C.UTF-8", "PYTHONDONTWRITEBYTECODE": "1"}
            proc = subprocess.Popen(["bash", str(REPO / "session/mephistoos-session.sh")], env=env,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            time.sleep(2.5)
            during = session_processes(root)
            out, _ = proc.communicate(timeout=30)
            time.sleep(0.2)
            after = session_processes(root)
            state = root / ".local/state/mephistoos"
            self.assertTrue(any("mephisto_adapter.py" in c and "supervise" not in c for c in during), (during, out))
            self.assertIn("qs up wayland-7", (state / "shell.log").read_text())
            self.assertIn("stopping", (state / "adapter.log").read_text())
            self.assertEqual(after, [], out)


if __name__ == "__main__":
    unittest.main()
