#!/usr/bin/env python3
"""The old story's saves, put aside before the shell stops knowing them.

The angel, the demon, the achievements, the diary and the novel are gone from the shell; what a
player had done in them is kept in one file:
    story-archive.py make FILE     write the archive to FILE (never over an existing one)
    story-archive.py once          the same into the state folder, if there is a story and no
                                   archive yet (bin/mephisto, before the shell starts)
Nothing is removed here. The archive is readable by its owner only, and read back before the
script says it is done.
"""
import io
import json
import os
import sys
import tarfile
from pathlib import Path

CONFIG = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or Path.home() / ".config/mephistoos")
STATE = Path(os.environ.get("MEPHISTO_STATE_DIR") or Path.home() / ".local/state/mephistoos")
ARCHIVE = STATE / "archives/story-saves.tar.gz"
FILES = [("config", CONFIG, ("save.json", "settings.json", "reaper.json")),
         ("state", STATE, ("heaven-stars.json", "novel.json", "happiness.json", "lock-stream.json", "chests.json"))]


def members():
    """[(name in the archive, bytes)] of the files there are; a link is not followed"""
    out = []
    for folder, base, names in FILES:
        for name in names:
            path = base / name
            if path.is_file() and not path.is_symlink():
                out.append((f"{folder}/{name}", path.read_bytes()))
    return out


def has_story():
    """a save with more in it than the shell still keeps (the runner's scores)"""
    try:
        save = json.loads((CONFIG / "save.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return any((STATE / n).is_file() for n in ("heaven-stars.json", "novel.json"))
    return isinstance(save, dict) and bool({"player", "hell", "achievements", "phone", "novel"} & set(save))


def make(dest):
    files = members()
    if not files:
        return []
    dest.parent.mkdir(parents=True, exist_ok=True)
    fresh = dest.with_name(dest.name + ".new")
    fresh.unlink(missing_ok=True)
    handle = os.open(fresh, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(handle, "wb") as raw, tarfile.open(fileobj=raw, mode="w:gz") as tar:
        for name, data in files:
            info = tarfile.TarInfo(name)
            info.size, info.mode = len(data), 0o600
            tar.addfile(info, io.BytesIO(data))
    with tarfile.open(fresh) as tar:
        back = [(m.name, tar.extractfile(m).read()) for m in tar]
    if back != files:
        fresh.unlink()
        raise OSError("the archive does not read back as written")
    try:
        os.link(fresh, dest)    # fails when dest is there: an older archive is never lost
    finally:
        fresh.unlink()
    return [name for name, _ in files]


def main(argv):
    if argv == ["once"]:
        if ARCHIVE.exists() or not has_story():
            return 0
        dest = ARCHIVE
    elif len(argv) == 2 and argv[0] == "make":
        dest = Path(argv[1]).expanduser()
    else:
        print(__doc__, file=sys.stderr)
        return 2
    try:
        names = make(dest)
    except OSError as e:
        print(f"story-archive: {e}", file=sys.stderr)
        return 1
    print(f"{dest}: {', '.join(names)}" if names else "nothing to keep")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
