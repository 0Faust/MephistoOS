#!/usr/bin/env python3
"""What takes the room on the disks, by kinds of files: games, system, video, photo, music, docs, rest.

For Mosaic's disks widget (services/DiskKinds.qml), once a day in the background. Only sizes and names
are looked at, nothing leaves the computer. Answers in ~/.cache/mephistoos/disk-kinds.json:
  {"at": seconds, "disks": {"/dev/nvme0n1p2": {"games": bytes, ...}}}
Broken off (SIGTERM: a game, the battery), it keeps what it has done and goes on from there next time.
"""
from __future__ import annotations

import importlib.util
import json
import os
import re
import signal
import stat
import sys
import time
from pathlib import Path

CACHE = Path(os.environ.get("MEPHISTO_CACHE_DIR") or Path.home() / ".cache/mephistoos")
OUT = CACHE / "disk-kinds.json"
STATE = CACHE / "disk-kinds.part.json"
KEEP = 3 * 24 * 3600                    # an older half-done count starts over

KINDS = {
    "video": "mp4 mkv webm mov avi m4v wmv flv mpg mpeg ts m2ts vob 3gp ogv",
    "photo": "jpg jpeg png gif webp heic heif avif jxl bmp tif tiff raw cr2 cr3 nef arw dng orf rw2 psd kra xcf svg",
    "music": "mp3 flac ogg opus m4a aac wav wma alac ape aiff mka mid",
    "docs": "pdf doc docx odt rtf txt md xls xlsx ods csv ppt pptx odp epub fb2 djvu mobi azw3 tex",
}
BY_EXT = {e: k for k, names in KINDS.items() for e in names.split()}
# the system: everything at the top of / but these
NOT_SYSTEM = {"home", "mnt", "media", "run", "tmp", "proc", "sys", "dev"}
FILES = {"btrfs", "ext2", "ext3", "ext4", "xfs", "f2fs", "bcachefs", "zfs", "jfs", "reiserfs", "ntfs", "ntfs3", "fuseblk", "exfat", "vfat", "hfsplus", "apfs"}
SKIP = {".snapshots", "timeshift", "lost+found", "$RECYCLE.BIN", "System Volume Information"}


def mounts(text: str) -> tuple[list[tuple[str, str]], set[str]]:
    """The places to count, each part of a disk once: [(source, folder)], and every mount point."""
    found, points = [], set()
    for line in text.splitlines():
        a, sep, b = line.partition(" - ")
        f, g = a.split(), b.split()
        if not sep or len(f) < 5 or len(g) < 2:
            continue
        root, point = (re.sub(r"\\(\d{3})", lambda m: chr(int(m[1], 8)), x) for x in f[3:5])
        points.add(point)
        if g[0] in FILES and not re.match(r"/(boot|efi|snap|var/lib/(docker|containers))(/|$)", point):
            found.append((g[1], root.rstrip("/"), point))
    out, taken = [], []
    # / first, then the nearest: a volume mounted whole beside its parts, or a folder bound twice, is left out
    for source, root, point in sorted(found, key=lambda m: (m[2] != "/", m[2].count("/"), m[2] != "/home", m[2])):
        if any(s == source and (r == root or r.startswith(root + "/") or root.startswith(r + "/")) for s, r in taken):
            continue
        taken.append((source, root))
        out.append((source, point))
    return out, points


def game_dirs() -> set[str]:
    """The folders of the installed games (scripts/game-library.py knows the launchers)."""
    out = set()
    try:
        spec = importlib.util.spec_from_file_location("game_library", Path(__file__).with_name("game-library.py"))
        lib = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(lib)
    except Exception:
        return out
    for name in ("steam", "heroic", "faugus", "lutris"):
        try:
            out |= {os.path.realpath(g["dir"]) for g in getattr(lib, name)() if g.get("dir")}
        except Exception:
            continue
    home = os.path.realpath(Path.home())
    return {d for d in out if d != "/" and not (home + "/").startswith(d + "/")}


def system_dirs() -> set[str]:
    try:
        return {"/" + n for n in os.listdir("/") if n not in NOT_SYSTEM}
    except OSError:
        return {"/usr", "/var", "/opt", "/etc"}


class Count:
    def __init__(self, roots, games, stops, system, state: Path):
        self.games, self.stops, self.system, self.state = games, stops, system, state
        self.key = json.dumps(sorted(roots))
        self.left = [[source, point, "system" if any(point == d or point.startswith(d + "/") for d in system) else ""] for source, point in reversed(roots)]
        self.sums = {source: {} for source, _ in roots}
        self.links: set[tuple[int, int]] = set()
        self.started = time.time()
        self._resume()

    def _resume(self):
        try:
            d = json.loads(self.state.read_text())
            if d["key"] != self.key or not 0 <= time.time() - d["at"] < KEEP:
                return
            left = [[str(a), str(b), str(c)] for a, b, c in d["left"]]
            sums = {str(s): {str(k): int(v) for k, v in kinds.items()} for s, kinds in d["sums"].items()}
            links = {(int(a), int(b)) for a, b in d["links"]}
        except (OSError, ValueError, KeyError, TypeError, AttributeError):
            return
        if all(a in self.sums for a, _, _ in left):
            self.left, self.links, self.started = left, links, d["at"]
            self.sums.update(sums)

    def save(self):
        write(self.state, {"key": self.key, "at": self.started, "left": self.left, "sums": self.sums, "links": list(self.links)})

    def run(self, stop=lambda: False) -> bool:
        """Count to the end (True) or until stop() says so (False: what is left is kept)."""
        kept = time.monotonic()
        while self.left:
            if stop():
                self.save()
                return False
            self.folder(*self.left.pop())
            if time.monotonic() - kept > 20:
                self.save()
                kept = time.monotonic()
        self.state.unlink(missing_ok=True)
        return True

    def folder(self, source, path, kind):
        sums = self.sums[source]
        try:
            entries = os.scandir(path)
        except OSError:
            return
        with entries:
            while True:
                try:
                    e = next(entries)
                except StopIteration:
                    return
                except OSError:
                    return
                try:
                    st = e.stat(follow_symlinks=False)
                except OSError:
                    continue
                if stat.S_ISDIR(st.st_mode):
                    if e.path in self.stops or e.name in SKIP:
                        continue
                    k = kind
                    if kind != "games":
                        if e.path in self.games or e.name == "steamapps":
                            k = "games"
                        elif e.path in self.system:
                            k = "system"
                    try:
                        e.path.encode()
                    except UnicodeEncodeError:      # a name that is no text can't be kept in the state
                        continue
                    self.left.append([source, e.path, k])
                elif stat.S_ISREG(st.st_mode):
                    if st.st_nlink > 1:
                        link = (st.st_dev, st.st_ino)
                        if link in self.links:
                            continue
                        self.links.add(link)
                    k = kind or BY_EXT.get(e.name.rpartition(".")[2].lower(), "rest")
                    sums[k] = sums.get(k, 0) + st.st_blocks * 512


def write(path: Path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False))
    os.chmod(tmp, 0o600)
    os.replace(tmp, path)


def main() -> int:
    asked = []
    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(s, lambda *_: asked.append(1))
    roots, stops = mounts(Path("/proc/self/mountinfo").read_text())
    c = Count(roots, game_dirs(), stops, system_dirs(), STATE)
    if not c.run(stop=lambda: bool(asked)):
        return 3
    write(OUT, {"at": int(time.time()), "disks": c.sums})
    return 0


if __name__ == "__main__":
    sys.exit(main())
