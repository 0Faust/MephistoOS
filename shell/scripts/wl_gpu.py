#!/usr/bin/env python3
"""The graphics card the compositor draws with (zwp_linux_dmabuf_v1's main device), e.g. "nvidia"."""
import os, socket, struct, time


def compositor_driver(timeout: float = 1.0) -> str:
    """Its kernel driver's name, "" when the compositor does not say. Reads only, makes no window."""
    try:
        name = os.environ["WAYLAND_DISPLAY"]
        path = name if name.startswith("/") else os.path.join(os.environ["XDG_RUNTIME_DIR"], name)
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(timeout)
            s.connect(path)
            return _driver(_main_device(s, time.monotonic() + timeout))
    except (OSError, KeyError, ValueError, struct.error):
        return ""


def _driver(dev) -> str:
    if not dev:
        return ""
    return os.path.basename(os.readlink(f"/sys/dev/char/{os.major(dev)}:{os.minor(dev)}/device/driver"))


def _main_device(s, deadline):
    def send(obj, op, body=b""):
        s.sendall(struct.pack("=II", obj, (8 + len(body)) << 16 | op) + body)

    send(1, 1, struct.pack("=I", 2))            # wl_display.get_registry -> 2
    send(1, 0, struct.pack("=I", 3))            # wl_display.sync -> 3
    buf, asked = b"", False
    while time.monotonic() < deadline:
        # a format table comes as a file with the message: closed unread
        data, fds, _, _ = socket.recv_fds(s, 65536, 8)
        for fd in fds:
            os.close(fd)
        if not data:
            return None
        buf += data
        while len(buf) >= 8:
            obj, word = struct.unpack_from("=II", buf)
            size, op = word >> 16, word & 0xFFFF
            if size < 8 or len(buf) < size:
                break
            body, buf = buf[8:size], buf[size:]
            if obj == 2 and op == 0:            # registry.global(name, interface, version)
                name, n = struct.unpack_from("=II", body)
                iface = body[8:8 + n - 1]
                version = struct.unpack_from("=I", body, 8 + (n + 3) // 4 * 4)[0]
                if iface == b"zwp_linux_dmabuf_v1" and version >= 4:
                    send(2, 0, struct.pack("=II", name, n) + body[8:8 + (n + 3) // 4 * 4] + struct.pack("=II", 4, 4))
                    send(4, 2, struct.pack("=I", 5))        # get_default_feedback -> 5
                    send(1, 0, struct.pack("=I", 6))
                    asked = True
            elif obj == 5 and op == 2:          # feedback.main_device(array of dev_t)
                return struct.unpack_from("=Q", body, 4)[0]
            elif obj == 6 or obj == 3 and not asked or obj == 1 and op == 0:
                return None
    return None


if __name__ == "__main__":
    print(compositor_driver())
