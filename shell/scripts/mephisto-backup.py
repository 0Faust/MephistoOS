#!/usr/bin/env python3
"""1-click backup and restore for MephistoOS user configuration and shaders.

Usage:
  mephisto-backup.py create [label]
  mephisto-backup.py list
  mephisto-backup.py restore <archive-path-or-name>
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tarfile
import time
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

CONFIG_DIR = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (Path.home() / ".config/mephistoos"))
STATE_DIR = Path(os.environ.get("MEPHISTO_STATE_DIR") or (Path.home() / ".local/state/mephistoos"))
ARCHIVE_DIR = STATE_DIR / "archives"

CONFIG_ITEMS = ("settings.json", "umbriel-desktop.toml", "privacy.json", "shaders")
STATE_ITEMS = ("modes.json", "layouts.json")


def _safe_label(raw: str) -> str:
    clean = "".join(ch if (ch.isalnum() or ch in "-_") else "-" for ch in raw.strip())
    return clean.strip("-")[:32]


def create_archive(label: str = "") -> Path:
    ARCHIVE_DIR.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    suffix = f"-{_safe_label(label)}" if _safe_label(label) else ""
    dest = ARCHIVE_DIR / f"mephisto-backup-{stamp}{suffix}.tar.gz"
    with tarfile.open(dest, "w:gz") as tar:
        for rel in CONFIG_ITEMS:
            p = CONFIG_DIR / rel
            if p.exists():
                tar.add(p, arcname=f"config/{rel}")
        for rel in STATE_ITEMS:
            p = STATE_DIR / rel
            if p.exists():
                tar.add(p, arcname=f"state/{rel}")
    return dest


def list_archives() -> list[dict]:
    if not ARCHIVE_DIR.exists():
        return []
    out: list[dict] = []
    for p in sorted(ARCHIVE_DIR.glob("*.tar.gz"), key=lambda x: x.stat().st_mtime, reverse=True):
        st = p.stat()
        out.append(
            {
                "name": p.name,
                "path": str(p),
                "size_kb": max(1, round(st.st_size / 1024)),
                "mtime": time.strftime("%Y-%m-%d %H:%M", time.localtime(st.st_mtime)),
            }
        )
    return out


def restore_archive(target_ref: str) -> Path:
    candidate = Path(target_ref)
    if not candidate.exists():
        candidate = ARCHIVE_DIR / target_ref
    if not candidate.exists() or not candidate.is_file():
        raise FileNotFoundError(f"backup archive not found: {target_ref}")

    # Safety snapshot before overwriting anything
    create_archive("pre-restore")

    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    with tarfile.open(candidate, "r:gz") as tar:
        for member in tar.getmembers():
            name = member.name.lstrip("./")
            if ".." in Path(name).parts or member.issym() or member.islnk():
                continue
            if name.startswith("config/"):
                rel = name[len("config/") :]
                dest = CONFIG_DIR / rel
            elif name.startswith("state/"):
                rel = name[len("state/") :]
                dest = STATE_DIR / rel
            else:
                continue
            if member.isdir():
                dest.mkdir(parents=True, exist_ok=True)
            elif member.isfile():
                dest.parent.mkdir(parents=True, exist_ok=True)
                src = tar.extractfile(member)
                if src is not None:
                    dest.write_bytes(src.read())

    # an archive from before the story went away has its settings in the old places
    subprocess.run([sys.executable, str(Path(__file__).resolve().with_name("settings-move.py"))],
                   env=dict(os.environ, MEPHISTO_CONFIG_DIR=str(CONFIG_DIR)))

    # Validate restored umbriel-desktop.toml and reload compositor if valid
    toml_path = CONFIG_DIR / "umbriel-desktop.toml"
    if toml_path.exists():
        umbriel_bin = toml_txn._default_umbriel()
        ok, err = toml_txn.validate_toml(umbriel_bin, toml_path)
        if not ok:
            raise RuntimeError(f"restored umbriel-desktop.toml failed validation: {err}")
        try:
            toml_txn.reload_compositor(umbriel_bin, toml_path)
        except (OSError, RuntimeError):
            pass
    return candidate


def main() -> int:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="cmd", required=True)
    p_c = sub.add_parser("create")
    p_c.add_argument("label", nargs="?", default="")
    sub.add_parser("list")
    p_r = sub.add_parser("restore")
    p_r.add_argument("archive")

    args = parser.parse_args()
    if args.cmd == "create":
        dest = create_archive(args.label)
        print(json.dumps({"ok": True, "path": str(dest), "name": dest.name}, ensure_ascii=False))
        return 0
    if args.cmd == "list":
        print(json.dumps(list_archives(), ensure_ascii=False))
        return 0
    if args.cmd == "restore":
        restored = restore_archive(args.archive)
        print(json.dumps({"ok": True, "restored": restored.name}, ensure_ascii=False))
        return 0
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
