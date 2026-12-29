#!/usr/bin/env python3
"""Zero-idle-overhead QR code generator (qrencode) and screen scanner (slurp+grim+zbarimg)."""
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import time


def notify(title: str, body: str, urgency: str = "normal") -> None:
    try:
        subprocess.run(
            ["notify-send", "-a", "MephistoOS QR", "-u", urgency, title, body],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except OSError:
        pass


def get_clipboard() -> str:
    for args in (["wl-paste", "-n"], ["wl-paste", "-p", "-n"]):
        try:
            res = subprocess.run(args, capture_output=True, text=True, timeout=2, check=False)
            if res.returncode == 0 and res.stdout.strip():
                return res.stdout.strip()
        except (OSError, subprocess.TimeoutExpired):
            continue
    return ""


def generate_qr(text: str) -> int:
    payload = text.strip() or get_clipboard()
    if not payload:
        notify("QR-генератор", "Буфер обмена пуст — нечего кодировать", "low")
        print(json.dumps({"ok": False, "error": "empty"}))
        return 1

    runtime = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
    out_path = os.path.join(runtime, f"mephisto-qr-{int(time.time() * 1000)}.png")
    # Clean older temp QR files
    try:
        for fn in os.listdir(runtime):
            if fn.startswith("mephisto-qr-") and fn.endswith(".png"):
                try:
                    os.remove(os.path.join(runtime, fn))
                except OSError:
                    pass
    except OSError:
        pass

    res = subprocess.run(
        ["qrencode", "-s", "10", "-m", "2", "-l", "M", "-o", out_path],
        input=payload,
        text=True,
        capture_output=True,
        check=False,
    )
    if res.returncode != 0 or not os.path.exists(out_path):
        err = (res.stderr or "qrencode failed").strip()
        notify("QR-генератор", err, "critical")
        print(json.dumps({"ok": False, "error": err}))
        return 1

    print(json.dumps({"ok": True, "path": out_path, "text": payload}, ensure_ascii=False))
    return 0


def scan_qr() -> int:
    try:
        slurp = subprocess.run(["slurp"], capture_output=True, text=True, check=False)
    except OSError:
        notify("QR-сканер", "Не найден slurp", "critical")
        return 1
    geom = slurp.stdout.strip()
    if slurp.returncode != 0 or not geom:
        return 0

    with tempfile.NamedTemporaryFile(prefix="mephisto-qrscan-", suffix=".png", delete=False) as tf:
        shot = tf.name
    try:
        grim = subprocess.run(["grim", "-g", geom, shot], capture_output=True, text=True, check=False)
        if grim.returncode != 0:
            notify("QR-сканер", "Не удалось сделать снимок области", "critical")
            return 1
        zbar = subprocess.run(["zbarimg", "-q", "--raw", shot], capture_output=True, text=True, check=False)
        decoded = zbar.stdout.strip()
        if zbar.returncode != 0 or not decoded:
            notify("QR-сканер", "QR-код в выбранной области не найден", "low")
            return 1
        subprocess.run(["wl-copy"], input=decoded, text=True, check=False)
        preview = decoded if len(decoded) <= 140 else decoded[:137] + "…"
        notify("QR-код скопирован", preview)
        print(decoded)
        return 0
    finally:
        try:
            os.remove(shot)
        except OSError:
            pass


def main() -> int:
    args = sys.argv[1:]
    if not args or args[0] == "gen":
        text = " ".join(args[1:]) if len(args) > 1 else ""
        return generate_qr(text)
    if args[0] == "scan":
        return scan_qr()
    return generate_qr(" ".join(args))


if __name__ == "__main__":
    raise SystemExit(main())
