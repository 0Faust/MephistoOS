#!/usr/bin/env python3
"""Live wallpapers: what there is to play, and the still each one stands for in the shell.

  live_library.py list                          JSON list of wallpapers (Steam Workshop, Wallpaper
                                                Engine's own, downloads, videos added by hand)
  live_library.py prepare SOURCE --size WxH     the still and its live.json; prints the item
  live_library.py remake STILL --size WxH       a lost still again, from its live.json or its Workshop id
  live_library.py remove ID                     out of the list; a downloaded one goes to the trash
  live_library.py foreign                       is the separate Frame Rust app running / at login
  live_library.py release                       quit it and take it out of the login start

A wallpaper that was put up is kept as ~/.local/share/mephistoos/live/<id>/still.png with a
live.json beside it: the shell stores the still's path like any picture's. The engine (Frame Rust's
frame-tools, GPL-3.0, a program of its own) is not part of MephistoOS and is only run.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
from pathlib import Path

ENGINE_VERSION = "3.9.0"
APP = "431960"                       # Wallpaper Engine in Steam
TYPES = {"scene", "video", "web"}
MUSIC = "music:"                     # the source of the engine's own «what is playing» wallpaper
MUSIC_PICTURE = Path(__file__).resolve().parents[1] / "assets/live/music.jpg"
VIDEOS = {".mp4", ".webm", ".mkv", ".mov", ".avi", ".m4v"}
AUTOSTART_ID = "io.github.frame_rust.Manager.desktop"
MAX_JSON = 8 * 1024 * 1024


def home() -> Path:
    return Path(os.environ.get("HOME") or Path.home())


def data_dir() -> Path:
    return home() / ".local/share/mephistoos"


def live_dir() -> Path:
    return data_dir() / "live"


def own_tool() -> Path:
    """yt-dlp of the shell's own, where the system has none (live_sources.py tool)."""
    return data_dir() / "tools/yt-dlp"


# ---- the engine ----

def engine_dir() -> Path | None:
    """The shell's own copy first, so an update or removal of Frame Rust changes nothing here."""
    for d in (data_dir() / "live-engine" / ENGINE_VERSION, home() / ".local/opt/frame-rust"):
        if os.access(d / "frame-tools", os.X_OK):
            return d
    return None


def adopt_engine() -> Path | None:
    """Keep a copy of the engine for the shell; without room for it, the installed one is used."""
    own = data_dir() / "live-engine" / ENGINE_VERSION
    src = engine_dir()
    if src is None or src == own:
        return src
    tmp = own.with_name(f"{own.name}.{os.getpid()}.tmp")
    try:
        tmp.mkdir(parents=True)
        shutil.copy2(src / "frame-tools", tmp / "frame-tools")
        if (src / "lib").is_dir():
            shutil.copytree(src / "lib", tmp / "lib", symlinks=True)
        for lic in src.glob("LICENSE*"):
            if lic.is_file():
                shutil.copy2(lic, tmp / lic.name)
        tmp.rename(own)
        return own
    except OSError:
        shutil.rmtree(tmp, ignore_errors=True)
        return engine_dir()


def engine_env(engine: Path) -> dict:
    env = dict(os.environ)
    lib = engine / "lib"
    if lib.is_dir():
        env["LD_LIBRARY_PATH"] = os.pathsep.join(p for p in (str(lib), env.get("LD_LIBRARY_PATH", "")) if p)
        if (lib / "libmpv.so.2").exists():
            env["FRAME_MPV_DLL"] = str(lib / "libmpv.so.2")
    return env


# ---- what there is ----

def steam_libraries() -> list[Path]:
    """Every Steam library folder (games may be on other disks)."""
    out, seen = [], set()
    for root in (home() / ".local/share/Steam", home() / ".steam/steam",
                 home() / ".var/app/com.valvesoftware.Steam/.local/share/Steam"):
        found = [root]
        try:
            text = (root / "steamapps/libraryfolders.vdf").read_text(errors="replace")
            found += [Path(p.replace("\\\\", "\\")) for p in re.findall(r'"path"\s+"([^"]+)"', text)]
        except OSError:
            pass
        for p in found:
            real = p.resolve()
            if real not in seen and (p / "steamapps").is_dir():
                seen.add(real)
                out.append(p)
    return out


def read_project(folder: Path) -> dict | None:
    try:
        path = folder / "project.json"
        if path.stat().st_size > MAX_JSON:
            return None
        data = json.loads(path.read_text(encoding="utf-8-sig", errors="replace"))
    except (OSError, ValueError, RecursionError):
        return None
    return data if isinstance(data, dict) else None


def clean(text) -> str:
    return " ".join("".join(c if c.isprintable() else " " for c in str(text or "")).split())[:120]


def wall_id(source: Path) -> str:
    parts = source.parts
    if APP in parts and source.name.isdigit():
        return source.name
    return "file-" + hashlib.sha256(str(source).encode("utf-8", "surrogateescape")).hexdigest()[:16]


def still_of(wid: str) -> str:
    p = live_dir() / wid / "still.png"
    return str(p) if p.is_file() else ""


def inside(folder: Path, name) -> Path | None:
    """A file a project names, never one outside its folder."""
    if not isinstance(name, str) or not name:
        return None
    p = (folder / name).resolve()
    return p if p.is_relative_to(folder.resolve()) and p.is_file() else None


def item_of(source: Path, origin: str) -> dict | None:
    if source.is_file():
        if source.suffix.lower() not in VIDEOS:
            return None
        wid = wall_id(source)
        small = source.with_suffix(".jpg")      # a downloaded one comes with a picture (live_sources.get)
        # one from YouTube keeps its id in the name, not in the title
        title = re.sub(r" \[[\w-]{11}\]$", "", source.stem) if origin == "download" else source.stem
        return {"id": wid, "title": clean(title) or wid, "type": "video", "source": str(source), "origin": origin,
                "preview": str(small) if origin == "download" and small.is_file() else "",
                "playable": True, "reason": "", "music": False, "still": still_of(wid)}
    project = read_project(source)
    if project is None:
        return None
    kind = str(project.get("type") or "").lower()
    reason, heard = "", hears(project)
    dep = str(project.get("dependency") or "")
    if kind not in TYPES and dep:
        # a preset: another wallpaper with settings of its own
        base = read_project(source.parent / dep) if dep.isdigit() else None
        if base is None:
            kind, reason = "scene", "base"
        else:
            kind, heard = str(base.get("type") or "").lower(), heard or hears(base)
    if kind not in TYPES:
        return None
    wid = wall_id(source)
    preview = inside(source, project.get("preview"))
    return {"id": wid, "title": clean(project.get("title")) or wid, "type": kind, "source": str(source),
            "origin": origin, "preview": str(preview or ""), "playable": not reason, "reason": reason,
            "music": heard, "still": still_of(wid)}


def hears(project: dict) -> bool:
    """It moves to what the computer plays."""
    general = project.get("general")
    return isinstance(general, dict) and general.get("supportsaudioprocessing") is True


def music_item() -> dict:
    """What is playing: cover, title, spectrum. The engine draws it, there are no files."""
    return {"id": "music", "title": "Now playing", "type": "music", "source": MUSIC, "origin": "builtin",
            "preview": str(MUSIC_PICTURE), "playable": True, "reason": "", "music": True, "still": still_of("music")}


def roots() -> list[tuple[Path, str]]:
    out = []
    for lib in steam_libraries():
        out.append((lib / "steamapps/workshop/content" / APP, "workshop"))
        for sub in ("defaultprojects", "myprojects"):
            out.append((lib / "steamapps/common/wallpaper_engine/projects" / sub, "engine"))
    out.append((home() / ".local/share/frame-rust/downloads", "download"))
    out.append((live_dir() / "downloads", "download"))
    return out


def library() -> list[dict]:
    items, seen = [], set()

    def add(item):
        if item and item["id"] not in seen:
            seen.add(item["id"])
            items.append(item)

    if engine_dir():
        add(music_item())
    for root, origin in roots():
        try:
            entries = sorted(root.iterdir())
        except OSError:
            continue
        for e in entries:
            try:
                add(item_of(e, origin))
            except (OSError, ValueError):
                continue
    # videos added by hand, and what was put up once and is gone from Steam since
    for meta in sorted(live_dir().glob("*/live.json")):
        try:
            d = json.loads(meta.read_text())
            if d["source"] == MUSIC:
                continue
            src = Path(d["source"])
            if src.exists():
                add(item_of(src, "file"))
            elif d["id"] == meta.parent.name:
                add({**d, "preview": "", "playable": False, "reason": "gone", "still": still_of(d["id"])})
        except (OSError, ValueError, KeyError, TypeError):
            continue
    return sorted(items, key=lambda i: (not i["playable"], i["id"] != "music", i["origin"] == "engine", i["title"].casefold()))


# ---- the still ----

def run_quiet(cmd, env=None, timeout=60) -> bool:
    try:
        return subprocess.run(cmd, env=env, timeout=timeout, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def to_png(src: Path, out: Path, size: str, run, at: str = "") -> bool:
    w, h = size.split("x")
    fit = f"scale={w}:{h}:force_original_aspect_ratio=increase,crop={w}:{h}"
    seek = ["-ss", at] if at else []
    return run(["ffmpeg", "-nostdin", "-v", "error", "-y", *seek, "-i", str(src), "-frames:v", "1", "-vf", fit, str(out)]) \
        and out.is_file() and out.stat().st_size > 0


def video_of(source: Path) -> Path | None:
    if source.is_file():
        return source
    project = read_project(source) or {}
    found = inside(source, project.get("file"))
    if found or not project.get("dependency"):
        return found
    base = source.parent / str(project["dependency"])
    return inside(base, (read_project(base) or {}).get("file"))


def prepare(source: Path, size: str, run=run_quiet) -> dict:
    if not re.fullmatch(r"[1-9]\d{1,4}x[1-9]\d{1,4}", size):
        raise ValueError("size")
    if str(source) == MUSIC:
        item = music_item()
    else:
        source = Path(os.path.abspath(source))
        item = item_of(source, "file")
    if item is None:
        raise ValueError("unknown")
    if not item["playable"]:
        raise ValueError(item["reason"])
    folder = live_dir() / item["id"]
    folder.mkdir(parents=True, exist_ok=True)
    still, tmp = folder / "still.png", folder / f"still.{os.getpid()}.tmp.png"
    engine = adopt_engine()
    try:
        ok = False
        if item["type"] == "scene" and engine:
            ok = run([str(engine / "frame-tools"), "render-scene", str(source), "--out", str(tmp), "--size", size], env=engine_env(engine)) and tmp.is_file() and tmp.stat().st_size > 0
        elif item["type"] == "video":
            video = video_of(source)
            # a second in: many videos open with a black frame; a shorter one gives its first
            ok = bool(video) and (to_png(video, tmp, size, run, "1") or to_png(video, tmp, size, run))
        if not ok and item["preview"]:
            ok = to_png(Path(item["preview"]), tmp, size, run)
        if ok:
            os.replace(tmp, still)
        elif not still.is_file():
            raise ValueError("still")
    finally:
        tmp.unlink(missing_ok=True)
    w, h = size.split("x")
    meta = {"id": item["id"], "source": str(source), "type": item["type"], "title": item["title"],
            "origin": item["origin"], "width": int(w), "height": int(h)}
    part = folder / f"live.{os.getpid()}.tmp"
    part.write_text(json.dumps(meta, ensure_ascii=False, indent=1))
    os.replace(part, folder / "live.json")
    return {**item, "still": str(still)}


def remake(still: Path, size: str, run=run_quiet) -> dict:
    wid = still.parent.name
    if still != live_dir() / wid / "still.png":
        raise ValueError("unknown")
    try:
        return prepare(Path(json.loads(still.with_name("live.json").read_text())["source"]), size, run)
    except (OSError, ValueError, KeyError, TypeError):
        pass
    for root, _ in roots():
        if wid.isdigit() and (root / wid).is_dir():
            return prepare(root / wid, size, run)
    raise ValueError("gone")


def remove(wid: str, run=run_quiet) -> dict:
    """Forget a wallpaper. Only what was downloaded for it is trashed: Steam's files are Steam's
    (it would fetch them again), and a video added by hand stays where its owner keeps it."""
    item = next((i for i in library() if i["id"] == wid), None)
    if item is None:
        raise ValueError("unknown")
    if item["reason"] != "gone" and item["origin"] in ("workshop", "engine", "builtin"):
        raise ValueError("steam")
    if item["reason"] != "gone" and item["origin"] == "download":
        source = Path(item["source"])
        files = [str(source)] + ([item["preview"]] if source.is_file() and item["preview"] else [])
        if not run(["gio", "trash", "--", *files]):
            raise ValueError("trash")
    folder = live_dir() / wid
    for name in ("still.png", "live.json"):
        (folder / name).unlink(missing_ok=True)
    try:
        folder.rmdir()
    except OSError:
        pass                            # never there, or something else is kept in it
    return {"id": wid}


# ---- the separate Frame Rust app ----

def foreign_pids() -> list[int]:
    out = []
    for p in Path("/proc").iterdir():
        try:
            if p.name.isdigit() and p.stat().st_uid == os.getuid() and (p / "comm").read_text().strip() == "frame-rust":
                out.append(int(p.name))
        except OSError:
            continue
    return out


def foreign() -> dict:
    entry = Path(os.environ.get("XDG_CONFIG_HOME") or home() / ".config") / "autostart" / AUTOSTART_ID
    try:
        text = entry.read_text(errors="replace")
        login = not re.search(r"^\s*(Hidden\s*=\s*true|X-GNOME-Autostart-enabled\s*=\s*false)", text, re.M | re.I)
    except OSError:
        login = False
    return {"running": bool(foreign_pids()), "autostart": login}


def release() -> dict:
    if foreign()["autostart"]:
        script = Path(__file__).with_name("autostart.py")
        subprocess.run([sys.executable, str(script), "off", AUTOSTART_ID], check=True, stdin=subprocess.DEVNULL)
    for pid in foreign_pids():
        try:
            os.kill(pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
    return foreign()


def main(a: list[str]) -> int:
    if a == ["list"]:
        out = {"engine": bool(engine_dir()), "items": library()}
    elif len(a) == 4 and a[0] in ("prepare", "remake") and a[2] == "--size":
        try:
            out = (prepare if a[0] == "prepare" else remake)(Path(a[1]), a[3])
        except (ValueError, OSError) as e:
            print(json.dumps({"error": str(e) if isinstance(e, ValueError) else "disk"}))
            return 1
    elif len(a) == 2 and a[0] == "remove":
        try:
            out = remove(a[1])
        except (ValueError, OSError) as e:
            print(json.dumps({"error": str(e) if isinstance(e, ValueError) else "trash"}))
            return 1
    elif a == ["foreign"]:
        out = foreign()
    elif a == ["release"]:
        out = release()
    else:
        print(__doc__, file=sys.stderr)
        return 2
    print(json.dumps(out, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
