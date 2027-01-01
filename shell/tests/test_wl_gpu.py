#!/usr/bin/env python3
"""scripts/wl_gpu.py against a made-up compositor: answers, silence, an old one, rubbish."""
from __future__ import annotations

import os
import socket
import struct
import sys
import tempfile
import threading
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import wl_gpu  # noqa: E402


def msg(obj, op, body=b""):
    return struct.pack("=II", obj, (8 + len(body)) << 16 | op) + body


def glob(name, iface, version):
    raw = iface + b"\0"
    return msg(2, 0, struct.pack("=II", name, len(raw)) + raw.ljust((len(raw) + 3) // 4 * 4, b"\0") + struct.pack("=I", version))


class Gpu(unittest.TestCase):
    def ask(self, first, second=b""):
        with tempfile.TemporaryDirectory() as tmp, socket.socket(socket.AF_UNIX) as srv:
            srv.bind(tmp + "/wl")
            srv.listen()

            def serve():
                c, _ = srv.accept()
                with c:
                    # as a real one: both first requests read, then an answer; then the next one
                    got = 0
                    while got < 24:
                        got += len(c.recv(4096))
                    c.sendall(first)
                    if second and c.recv(4096):
                        c.sendall(second)
                    while c.recv(4096):
                        pass
            t = threading.Thread(target=serve, daemon=True)
            t.start()
            with mock.patch.dict(os.environ, {"WAYLAND_DISPLAY": "wl", "XDG_RUNTIME_DIR": tmp}), \
                    mock.patch.object(wl_gpu, "_driver", lambda dev: str(dev)):
                out = wl_gpu.compositor_driver(0.3)
            t.join(2)
            return out

    def test_main_device(self):
        first = glob(1, b"wl_compositor", 6) + glob(9, b"zwp_linux_dmabuf_v1", 5)
        self.assertEqual(self.ask(first, msg(5, 2, struct.pack("=IQ", 8, 777))), "777")

    def test_old_silent_and_broken(self):
        self.assertEqual(self.ask(glob(9, b"zwp_linux_dmabuf_v1", 3) + msg(3, 0, b"\0" * 4)), "None")
        self.assertEqual(self.ask(b"\xff" * 64), "")
        with mock.patch.dict(os.environ, {"WAYLAND_DISPLAY": "/nowhere"}):
            self.assertEqual(wl_gpu.compositor_driver(0.1), "")


if __name__ == "__main__":
    unittest.main()
