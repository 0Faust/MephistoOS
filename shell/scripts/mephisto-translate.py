#!/usr/bin/env python3
"""Zero-overhead instant EN <-> RU translator for MephistoOS (Python stdlib only).

Usage:
  mephisto-translate.py                 # translates primary selection (or clipboard)
  mephisto-translate.py --ocr           # slurp -> grim -> tesseract -> translate
  mephisto-translate.py --text "hello"  # translates explicit text
"""

import argparse
import json
import re
import subprocess
import sys
import urllib.parse
import urllib.request


def run_out(cmd: list[str], inp: bytes | None = None) -> str:
    try:
        res = subprocess.run(cmd, input=inp, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=15)
        return res.stdout.decode("utf-8", errors="replace").strip() if res.returncode == 0 else ""
    except Exception:
        return ""


def get_ocr_text() -> str:
    region = run_out(["slurp", "-b", "18121e66", "-c", "e2b25cff", "-w", "2"])
    if not region:
        return ""
    img = subprocess.run(["grim", "-g", region, "-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=10).stdout
    if not img:
        return ""
    langs = "rus+eng" if "rus" in run_out(["tesseract", "--list-langs"]) else "eng"
    return run_out(["tesseract", "stdin", "stdout", "-l", langs, "--psm", "6"], inp=img)


def get_selection_text() -> str:
    txt = run_out(["wl-paste", "--primary", "--no-newline"])
    if not txt:
        txt = run_out(["wl-paste", "--no-newline"])
    return txt


def detect_target(text: str) -> tuple[str, str]:
    cyr = len(re.findall(r"[а-яА-ЯёЁ]", text))
    lat = len(re.findall(r"[a-zA-Z]", text))
    return ("ru", "en") if cyr > lat else ("en", "ru")


def translate_text(text: str) -> tuple[str, str, str]:
    src, dst = detect_target(text)
    q = urllib.parse.quote(text[:1800])
    url = f"https://translate.googleapis.com/translate_a/single?client=gtx&sl={src}&tl={dst}&dt=t&q={q}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=8) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    parts = [seg[0] for seg in (data[0] or []) if seg and seg[0]]
    return "".join(parts).strip(), src.upper(), dst.upper()


def notify(title: str, body: str) -> None:
    try:
        subprocess.Popen(["notify-send", "-a", "MephistoOS Translate", title, body], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception:
        pass


def copy_clip(text: str) -> None:
    try:
        subprocess.run(["wl-copy"], input=text.encode("utf-8"), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
    except Exception:
        pass


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ocr", action="store_true")
    ap.add_argument("--text", default="")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    text = args.text.strip()
    if not text:
        text = get_ocr_text() if args.ocr else get_selection_text()
    if not text:
        if not args.json:
            notify("Переводчик", "Нет текста для перевода")
        return 0

    try:
        translated, src, dst = translate_text(text)
    except Exception as e:
        if args.json:
            print(json.dumps({"error": str(e)}))
        else:
            notify("Переводчик", f"Ошибка сети: {e}")
        return 1

    if args.json:
        print(json.dumps({"src": src, "dst": dst, "original": text, "translated": translated}, ensure_ascii=False))
        return 0

    copy_clip(translated)
    notify(f"Перевод {src} → {dst} (в буфере)", translated[:360])
    return 0


if __name__ == "__main__":
    sys.exit(main())
