#!/usr/bin/env python3
"""Old copies of built-in plugins in ~/.config/mephistoos/plugins.

Up to v1.0 the installer and the session copied every built-in plugin there. A user plugin hides
the built-in one with the same id, so those copies also hid every later update.

  plugin-copies.py retire   move the untouched copies to ~/.local/state/mephistoos/bundled-plugin-copies/
                            (and the plugins of removed themes)
  plugin-copies.py status   JSON: {"stale": [...], "edited": [...]}
  plugin-copies.py build    (repository) write data/bundled-plugin-files.json from the git history

A copy is untouched when each of its files is byte for byte a version this repository once had
under that name (git blob ids, so a mix of versions counts too). Anything else is the user's and stays.
"""
from __future__ import annotations

import hashlib
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]
BUNDLED = SHELL / "plugins"
KNOWN = SHELL / "data/bundled-plugin-files.json"
REMOVED = ("mac-eq", "skin-morph")   # built-in once, gone with the themes they were for


def config_dir() -> Path:
    return Path(os.environ.get("MEPHISTO_CONFIG_DIR") or Path.home() / ".config/mephistoos")


def state_dir() -> Path:
    return Path(os.environ.get("MEPHISTO_STATE_DIR") or Path.home() / ".local/state/mephistoos")


def blob_id(data: bytes) -> str:
    return hashlib.sha1(b"blob %d\0" % len(data) + data, usedforsecurity=False).hexdigest()


def untouched(folder: Path, known: dict[str, list[str]]) -> bool:
    files = 0
    for path in folder.rglob("*"):
        if path.is_symlink():
            return False
        if path.is_dir() or path.suffix == ".pyc":
            continue
        if blob_id(path.read_bytes()) not in known.get(path.relative_to(folder).as_posix(), ()):
            return False
        files += 1
    return files > 0


def scan() -> tuple[list[Path], list[Path]]:
    """(untouched, edited) copies of plugins that are built in"""
    known = json.loads(KNOWN.read_text(encoding="utf-8"))
    stale: list[Path] = []
    edited: list[Path] = []
    plugins = config_dir() / "plugins"
    if not plugins.is_dir():
        return stale, edited
    for folder in sorted(plugins.iterdir()):
        if folder.is_symlink() or not folder.is_dir():
            continue
        if folder.name not in REMOVED and not (BUNDLED / folder.name).is_dir():
            continue
        (stale if folder.name in REMOVED or untouched(folder, known.get(folder.name, {})) else edited).append(folder)
    return stale, edited


def retire() -> None:
    stale, _ = scan()
    if not stale:
        return
    target = state_dir() / "bundled-plugin-copies" / time.strftime("%Y%m%d-%H%M%S")
    target.mkdir(mode=0o700, parents=True, exist_ok=True)
    for folder in stale:
        shutil.move(str(folder), str(target / folder.name))
    print(f"{len(stale)} old built-in plugin copies moved to {target}")


def build() -> None:
    raw = subprocess.run(
        ["git", "-C", str(SHELL.parent), "log", "--format=", "--raw", "--no-abbrev", "--no-renames", "-z", "HEAD", "--", "shell/plugins"],
        check=True, capture_output=True, text=True).stdout
    fields = raw.replace("\n", "").split("\0")
    known: dict[str, dict[str, set[str]]] = {}
    for meta, name in zip(fields[::2], fields[1::2], strict=False):
        plugin, _, rel = name.removeprefix("shell/plugins/").partition("/")
        blob = meta.split()[3]
        if rel and blob.strip("0"):
            known.setdefault(plugin, {}).setdefault(rel, set()).add(blob)
    out = {p: {f: sorted(ids) for f, ids in sorted(files.items())} for p, files in sorted(known.items())}
    KNOWN.write_text(json.dumps(out, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{len(out)} plugins, {sum(map(len, out.values()))} files")


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) == 2 else ""
    if cmd == "retire":
        retire()
    elif cmd == "status":
        stale, edited = scan()
        print(json.dumps({"stale": [p.name for p in stale], "edited": [p.name for p in edited]}))
    elif cmd == "build":
        build()
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
