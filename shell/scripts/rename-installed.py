#!/usr/bin/env python3
"""The files the shell once put into the home folder under its old name, moved to the new one.

    rename-installed.py plan           what would change, as JSON {"moved", "removed", "kept"}
    rename-installed.py apply          do it; the session, `mephisto restart` and install.sh run this
                                       before the shell starts. A second run finds nothing.
    --home DIR                         another home folder; the desktop's own settings are left alone

The list is `files` in data/old-names.json, by groups that only work together (a colour file and
the line that reads it). In a group:

    marked   our text files: the marker (`when`, or filesMarker) must be in their first lines
    plain    files and folders known by name alone (pictures, folders, backups)
    links    links we made: they get the new name and point to the new file
    join     a folder whose contents go into the new one; a file that differs there stays
    edit     files of the person's own or of others: only the names above and `words` change in them
    drop     leftovers nothing reads any more

A file that goes ("removed") is put aside in ~/.local/state/mephistoos/backups/old-names-<time>: its
header says it is ours, its other lines may be the person's.

One file changed by hand, or a link to somewhere else, and its whole group stays as it was and is
reported ("kept"). Links are never written through. The old shell's own folders (~/.config/<old>
and its data, state and cache) are not touched here.
"""
import argparse
import filecmp
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from old_names import OLD  # noqa: E402

NEW = OLD["names"]
OLD_WORD = re.compile("|".join(map(re.escape, NEW)))
SKIP = ".uuid"      # fontconfig's own mark of a folder


def renamed(text):
    return OLD_WORD.sub(lambda m: NEW[m.group()], text)


class Rename:
    def __init__(self, home, act):
        self.home, self.act = home, act
        self.moved, self.removed, self.kept = [], [], []
        self.coming = set()     # where the files of a plan will be
        self.aside = home / ".local/state/mephistoos/backups" / time.strftime("old-names-%Y%m%d-%H%M%S")

    # ---- names -------------------------------------------------------------------------------
    def rel(self, path):
        return str(path.relative_to(self.home))

    def new(self, path):
        return self.home / renamed(self.rel(path))

    def inner(self, text):
        """the new name inside a file; the home folder itself may be called like the old shell"""
        return str(self.home).join(renamed(part) for part in text.split(str(self.home)))

    def find(self, patterns):
        return [p for pattern in patterns for p in sorted(self.home.glob(pattern))]

    def keep(self, path, why):
        self.kept.append(f"{self.rel(path)} — {why}")

    # ---- writing -----------------------------------------------------------------------------
    def write(self, path, text, mode):
        fresh = path.with_name(f".{path.name}.renaming")
        fresh.unlink(missing_ok=True)
        with os.fdopen(os.open(fresh, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w", encoding="utf-8") as f:
            f.write(text)
        fresh.chmod(mode)
        fresh.replace(path)

    def remove(self, path):
        self.removed.append(self.rel(path))
        if not self.act:
            return
        if path.is_symlink() or self.rel(path).startswith(".cache/"):
            return path.unlink() if path.is_symlink() or not path.is_dir() else shutil.rmtree(path)
        there = self.aside / self.rel(path)
        there.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(path, there)

    def move(self, path, text=None):
        new = self.new(path)
        if os.path.lexists(new):        # the new shell has written its own already
            if "before" in path.name:   # a copy of what the person had: never thrown away
                return self.keep(path, f"{new.name} is there too")
            return self.remove(path)
        self.moved.append(f"{self.rel(path)} → {self.rel(new)}")
        self.coming.add(new)
        if not self.act:
            return
        if text is None:
            path.rename(new)
        else:
            self.write(new, self.inner(text), path.stat().st_mode & 0o777)
            path.unlink()

    # ---- a group -----------------------------------------------------------------------------
    def marker(self, path, when):
        """the text of our own file, or None"""
        try:
            text = path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            return None
        return text if re.search(when, "\n".join(text.splitlines()[:5]), re.M) else None

    def words(self, group):
        """the old names that may change in the files of `edit`"""
        names = [Path(p).name for kind in ("marked", "plain", "links") for p in group.get(kind, [])]
        names = [re.escape(n).replace(r"\*", r"[\w.-]*") for n in names if re.search(r"[.-]", n)]
        names += [re.escape(w) for w in group.get("words", [])]
        return re.compile(r"(?<![\w-])(?:" + "|".join(names) + r")(?![\w-])") if names else None

    def group(self, group):
        when = group.get("when", OLD["filesMarker"])
        for path in self.find(group.get("drop", [])):
            if path.is_symlink() or not path.is_file() or (when and self.marker(path, when) is None):
                self.keep(path, "changed by hand")
            else:
                self.remove(path)

        marked, plain, links = (self.find(group.get(kind, [])) for kind in ("marked", "plain", "links"))
        words = self.words(group)
        texts, problem = {}, None
        for path in marked + plain:
            if path.is_symlink():
                problem = path, "a link to somewhere else"
            elif path in marked:
                texts[path] = self.marker(path, when)
                new = self.new(path)
                if texts[path] is None:
                    problem = path, "changed by hand"
                elif os.path.lexists(new) and self.marker(new, when) is None:
                    problem = path, f"{new.name} next to it is someone's own"
            if problem:
                break
        for path in links if not problem else ():
            target = self.target(path)
            if not path.is_symlink() or not (target.exists() or target in self.coming):
                problem = path, "not the shell's link"
                break
        for path in self.find(group.get("edit", [])) if not problem and words else ():
            if path.is_symlink() and words.search(self.read(path)):
                problem = path, "a link to somewhere else with the old name inside"
                break
        if problem:
            return self.keep(*problem)

        for path in marked:
            self.move(path, texts[path])
        for path in plain:
            self.move(path)
        for path in links:
            self.relink(path)
        for path in self.find(group.get("join", [])):
            self.join(path)
        if self.act and words and (marked or plain or links or self.settled(group)):
            self.edit(group, words)

    def settled(self, group):
        """only words to change, or the files were moved by a run that stopped half-way"""
        ours = [p for kind in ("marked", "plain", "links") for p in group.get(kind, [])]
        return not ours or bool(self.find([renamed(p) for p in ours]))

    def read(self, path):
        try:
            return path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            return ""

    def edit(self, group, words):
        for path in self.find(group.get("edit", [])):
            if path.is_symlink() or not path.is_file():
                continue
            text = self.read(path)
            new = words.sub(lambda m: renamed(m.group()), text)
            if new != text:
                self.write(path, new, path.stat().st_mode & 0o777)

    def target(self, path):
        try:
            return path.parent / self.inner(os.readlink(path))
        except OSError:
            return path

    def relink(self, path):
        new = self.new(path)
        if os.path.lexists(new):
            return self.remove(path)
        self.moved.append(f"{self.rel(path)} → {self.rel(new)}")
        if self.act:
            new.symlink_to(self.inner(os.readlink(path)))
            path.unlink()

    def join(self, folder):
        new = self.new(folder)
        if folder.is_symlink() or new.is_symlink() or not folder.is_dir():
            return self.keep(folder, "a link to somewhere else")
        if not new.exists():
            return self.move(folder)
        left = False
        for path in sorted(folder.rglob("*")):
            if path.is_dir() and not path.is_symlink():
                continue
            there = new / path.relative_to(folder)
            if path.name == SKIP:
                if self.act:
                    path.unlink()
            elif not os.path.lexists(there):
                self.moved.append(f"{self.rel(path)} → {self.rel(there)}")
                if self.act:
                    there.parent.mkdir(parents=True, exist_ok=True)
                    path.rename(there)
            elif there.is_file() and path.is_file() and not path.is_symlink() and filecmp.cmp(path, there, shallow=False):
                self.removed.append(self.rel(path))     # the very same file is in the new folder
                if self.act:
                    path.unlink()
            else:
                left = True
                self.keep(path, "differs from the one in the new folder")
        if self.act:
            for path in sorted((p for p in folder.rglob("*") if p.is_dir() and not p.is_symlink()), reverse=True):
                if not any(path.iterdir()):
                    path.rmdir()
            if not left:
                folder.rmdir()

    def run(self):
        for group in OLD["files"]:
            try:
                self.group(group)
            except OSError as e:
                self.kept.append(f"{os.path.relpath(e.filename, self.home) if e.filename else '?'} — {e.strerror}")
        return {"moved": self.moved, "removed": self.removed, "kept": self.kept}


def desktop_settings():
    """the cursor and the icons the desktop is told about, by their new names"""
    for key in OLD["gsettings"]:
        try:
            said = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", key], capture_output=True, text=True, timeout=5)
            value = said.stdout.strip().strip("'")
            if said.returncode == 0 and OLD_WORD.search(value):
                subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", key, renamed(value)], capture_output=True, timeout=5)
        except (OSError, subprocess.TimeoutExpired):
            return


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", choices=("plan", "apply"))
    ap.add_argument("--home", type=Path)
    a = ap.parse_args()
    home = (a.home or Path.home()).absolute()
    config = os.environ.get("MEPHISTO_CONFIG_DIR")
    if not a.home and config and Path(config).resolve() != (home / ".config/mephistoos").resolve():
        print(json.dumps({"moved": [], "removed": [], "kept": []}))     # a trial shell with settings of its own
        return 0
    rename = Rename(home, a.what == "apply")
    done = rename.run()
    if not a.home:
        done["kept"] += [f"{path} — {what}" for path, what in OLD["filesLeft"].items() if os.path.lexists(path)]
        if a.what == "apply" and done["moved"]:
            desktop_settings()
            if any("/fonts/" in m for m in done["moved"]) and shutil.which("fc-cache"):
                subprocess.run(["fc-cache"], capture_output=True, timeout=60)
    print(json.dumps(done, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
