#!/usr/bin/env python3
"""Live wallpapers from the internet for the picker's «Живые»: no keys, no accounts, nothing about
the user sent along but the search words.

  live_sources.py search steam <query> <kind> <next>      Steam Workshop (Wallpaper Engine); kind: scene |
                                                          video | web | ""; no query: this week's best
  live_sources.py search motionbgs <query> "" <next>      motionbgs.com, looping videos
  live_sources.py search youtube <query|link> "" <next>   YouTube, through yt-dlp
  live_sources.py get <id> <slug> <hd|4k>                 a MotionBGS or YouTube video into live/downloads
  live_sources.py tool                                    yt-dlp for the shell alone, newest, no password
  live_sources.py wait <id>...                            until Steam has downloaded these

Prints JSON lines:
  search  {"event": "items", "items": [...], "next": "", "engine": bool}, then {"event": "thumb", "id", "file"}
  get     {"event": "progress", "value"}, then {"event": "done", "id", "source"}
  wait    {"event": "arrived", "id", "title", "source"} for each
  any     {"event": "error", "error": "offline" | "changed" | "disk" | "site" |
                               "notool" (no yt-dlp) | "oldtool" (YouTube refused: a newer yt-dlp may help)}

`next` is what to give back for the next page, "" at the end. A Workshop wallpaper is downloaded by
Steam itself once the owner subscribes to it there: the shell never asks for a Steam password.
A YouTube video longer than LONG gives a piece of CLIP seconds: it goes round and round anyway.
"""
from __future__ import annotations

import concurrent.futures
import hashlib
import html
import io
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

import live_library as lib

UA = "MephistoOS-wallpapers/1"
STEAM = "https://steamcommunity.com/workshop/browse/?"
MOTION = "https://motionbgs.com"
KINDS = {"scene": "Scene", "video": "Video", "web": "Web"}
YOUTUBE_PAGE = 24
YOUTUBE_FIRST = "live wallpaper loop 4k"                   # shown before anything is searched
LONG, CLIP, INTRO = 600, 180, 30                            # seconds
TOOL_URL = "https://github.com/yt-dlp/yt-dlp/releases/latest/download/"
TOOL_MAX = 60 * 1024 * 1024
PAGE_MAX = 12 * 1024 * 1024
THUMB_HEADS = (192 * 1024, 1024 * 1024, 6 * 1024 * 1024)    # how much of a preview is read, first try first
THUMBS_KEPT = 900
VIDEO_MAX = 3 * 1024 ** 3
SPARE = 500 * 1024 * 1024
WAIT_S = 30 * 60


class Trouble(Exception):
    """One of the error words above."""


def say(event: str, **more) -> None:
    print(json.dumps({"event": event, **more}, ensure_ascii=False), flush=True)


def opened(url: str, timeout: float = 20):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=timeout)


def page(url: str) -> tuple[str, str]:
    """The text of a page and the address it came from in the end."""
    with opened(url) as r:
        return r.read(PAGE_MAX).decode("utf-8", "replace"), r.url


# ---- Steam Workshop ----

def steam_results(text: str) -> dict:
    """The search result the Workshop page carries for its own scripts."""
    m = re.search(r'<script[^>]*id="valve-ssr-data"[^>]*>(.*?)</script>', text, re.S)
    try:
        queries = json.loads(json.loads(m[1])["renderContext"]["queryData"])["queries"]
        for q in queries:
            if q["queryKey"][0] == "workshop_browse" and isinstance(q["state"]["data"], dict):
                return q["state"]["data"]
    except (TypeError, ValueError, KeyError, IndexError, RecursionError):
        pass
    raise Trouble("changed")


def steam_item(r: dict) -> dict | None:
    wid = str(r.get("publishedfileid") or "")
    tags = {str(t.get("tag")) for t in r.get("tags") or [] if isinstance(t, dict)}
    kind = next((k for k, tag in KINDS.items() if tag in tags), "")
    preview = str(r.get("preview_url") or "")
    if not wid.isdigit() or not kind or r.get("banned") or r.get("content_descriptorids"):
        return None
    sizes = [t.replace(" ", "") for t in tags if re.fullmatch(r"\d{3,5} x \d{3,5}", t)]
    return {"id": wid, "title": lib.clean(r.get("title")) or wid, "type": kind,
            "about": lib.clean(r.get("short_description")), "size": int(r.get("file_size") or 0),
            "picture": sizes[0].replace("x", "×") if sizes else "", "stars": int(r.get("star_rating") or 0),
            "subscribers": int(r.get("subscriptions") or 0), "needs": bool(r.get("children")),
            "preview": preview if preview.startswith("https://") else "",
            "page": "https://steamcommunity.com/sharedfiles/filedetails/?id=" + wid, "source": ""}


def steam(query: str, kind: str, nxt: str) -> dict:
    at = int(nxt) if nxt.isdigit() else 1
    # «Everyone» is the Workshop's own age mark: nothing for adults in the grid
    q = [("appid", lib.APP), ("section", "readytouseitems"), ("numperpage", "30"), ("p", str(at)),
         ("requiredtags[]", "Everyone")]
    if kind in KINDS:
        q.append(("requiredtags[]", KINDS[kind]))
    q += [("searchtext", query), ("browsesort", "textsearch")] if query else [("browsesort", "trend"), ("days", "7")]
    d = steam_results(page(STEAM + urllib.parse.urlencode(q))[0])
    try:
        items = [i for i in map(steam_item, d.get("results") or []) if i]
        return {"items": items, "next": str(at + 1) if at < int(d.get("total_pages") or 0) else ""}
    except (TypeError, ValueError, AttributeError):
        raise Trouble("changed") from None


def steam_engine() -> bool:
    """Wallpaper Engine is in Steam here: without it the Workshop gives nothing."""
    return any((p / f"steamapps/appmanifest_{lib.APP}.acf").is_file() for p in lib.steam_libraries())


# ---- motionbgs.com ----

def downloads() -> Path:
    return lib.live_dir() / "downloads"


def motion_file(slug: str) -> Path:
    return downloads() / (slug.replace("-", " ").title() + ".mp4")


def motion_items(text: str) -> list[dict]:
    items, seen = [], set()
    for a in re.findall(r"<a\b.*?</a>", text, re.S):
        slug = re.search(r'href="?/([a-z0-9]+(?:-[a-z0-9]+)*)"?[\s>]', a)
        title = re.search(r'class="?ttl"?[^>]*>(.*?)</span>', a, re.S)
        shot = re.search(r'src="?(/i/c/\d+x\d+/media/(\d+)/[^\s">]+)', a)
        if not (slug and title and shot) or shot[2] in seen:
            continue
        seen.add(shot[2])
        file = motion_file(slug[1])
        items.append({"id": "mb-" + shot[2], "title": lib.clean(html.unescape(title[1])) or slug[1], "type": "video",
                      "about": "", "size": 0, "picture": "4K" if re.search(r'class="?frm"?[^>]*>\s*4K', a) else "HD",
                      "stars": 0, "subscribers": 0, "needs": False, "preview": MOTION + shot[1],
                      "page": f"{MOTION}/{slug[1]}", "slug": slug[1], "source": str(file) if file.is_file() else ""})
    return items


def motionbgs(query: str, _kind: str, nxt: str) -> dict:
    at = 1
    if nxt:
        m = re.fullmatch(r"/(?:tag:[\w-]+/)?(\d{1,4})/", nxt)
        if not m:
            raise Trouble("changed")
        at, url = int(m[1]), MOTION + nxt
    else:
        url = MOTION + ("/search?" + urllib.parse.urlencode({"q": query}) if query else "/")
    text, _ = page(url)
    items = motion_items(text)
    if not items and "motionbgs" not in text.lower():
        raise Trouble("changed")
    more = re.search(rf'href="?(/(?:tag:[\w-]+/)?{at + 1}/)"?[\s>]', text)
    return {"items": items, "next": more[1] if more and items else ""}


# ---- YouTube ----

def tool() -> str:
    """The system's yt-dlp, or the shell's own (live_sources.py tool)."""
    return shutil.which("yt-dlp") or (str(lib.own_tool()) if os.access(lib.own_tool(), os.X_OK) else "")


def tool_cmd(*args: str) -> list[str]:
    exe = tool()
    if not exe:
        raise Trouble("notool")
    # the owner's yt-dlp settings (cookies, folders) are for the owner's downloads
    cmd = [exe, "--ignore-config", "--no-warnings", "--no-cache-dir", "--socket-timeout", "20"]
    if not shutil.which("deno") and shutil.which("node"):
        cmd += ["--js-runtimes", "node"]
    return cmd + list(args)


def tool_trouble(err: str) -> Trouble:
    offline = ("Failed to resolve", "Name or service not known", "Network is unreachable", "timed out", "Connection refused",
               "Temporary failure in name resolution")
    return Trouble("offline" if any(w in err for w in offline) else "disk" if "No space left" in err else "oldtool")


def video_id(text: str) -> str:
    """The id in a YouTube link, "" for anything else."""
    m = re.match(r"(?:https?://)?(?:www\.|m\.|music\.)?(?:youtube\.com/(?:watch\?(?:[^#\s]*&)?v=|shorts/|live/|embed/)|youtu\.be/)"
                 r"([\w-]{11})(?![\w-])", text.strip())
    return m[1] if m else ""


def clock(seconds: int) -> str:
    h, m, s = seconds // 3600, seconds // 60 % 60, seconds % 60
    return f"{h}:{m:02}:{s:02}" if h else f"{m}:{s:02}"


def youtube_file(vid: str) -> Path | None:
    try:
        return next((p for p in downloads().iterdir() if p.name.endswith(f" [{vid}].mp4")), None)
    except OSError:
        return None


def youtube_item(e: dict) -> dict | None:
    vid = str(e.get("id") or "")
    length = int(e.get("duration") or 0)
    # a stream has no end: nothing to download
    if not re.fullmatch(r"[\w-]{11}", vid) or not length or e.get("live_status") in ("is_live", "is_upcoming"):
        return None
    file = youtube_file(vid)
    return {"id": "yt-" + vid, "title": lib.clean(e.get("title")) or vid, "type": "video",
            "about": lib.clean(e.get("channel") or e.get("uploader")), "size": 0, "picture": clock(length), "stars": 0,
            "subscribers": 0, "needs": False, "preview": f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg", "long": length > LONG,
            "page": "https://www.youtube.com/watch?v=" + vid, "slug": vid, "source": str(file) if file else ""}


def youtube(query: str, _kind: str, nxt: str) -> dict:
    vid = video_id(query)
    at = int(nxt) if nxt.isdigit() and int(nxt) < 500 else 0
    if vid:
        cmd = tool_cmd("--no-playlist", "-J", "--", "https://www.youtube.com/watch?v=" + vid)
    else:
        cmd = tool_cmd("--flat-playlist", "--playlist-items", f"{at + 1}-{at + YOUTUBE_PAGE}", "-J", "--",
                       f"ytsearch{at + YOUTUBE_PAGE}:{query or YOUTUBE_FIRST}")
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=60, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        raise Trouble("offline") from None
    if r.returncode:
        raise tool_trouble(r.stderr)
    try:
        d = json.loads(r.stdout)
        found = [d] if vid else d.get("entries") or []
        items = [i for i in (youtube_item(e) for e in found if isinstance(e, dict)) if i]
    except (ValueError, TypeError, AttributeError):
        raise Trouble("oldtool") from None
    return {"items": items, "next": str(at + YOUTUBE_PAGE) if not vid and len(found) >= YOUTUBE_PAGE else ""}


def get_youtube(vid: str, quality: str) -> None:
    dest = youtube_file(vid)
    if not dest:
        dest = fetch_youtube(vid, quality)
        small = thumb_path("yt-" + vid)
        if small.is_file():
            try:
                shutil.copy2(small, dest.with_suffix(".jpg"))
            except OSError:
                pass
    say("done", id=lib.wall_id(dest), source=str(dest))


def fetch_youtube(vid: str, quality: str) -> Path:
    url = "https://www.youtube.com/watch?v=" + vid
    res = "2160" if quality == "4k" else "1080"
    how = ["--no-playlist", "-f", "bv*+ba/b", "-S", f"res:{res},vcodec:h264,acodec:aac,ext:mp4:m4a"]
    r = subprocess.run(tool_cmd(*how, "-J", "--", url), capture_output=True, text=True, timeout=90, stdin=subprocess.DEVNULL)
    if r.returncode:
        raise tool_trouble(r.stderr)
    try:
        d = json.loads(r.stdout)
        length = int(d.get("duration") or 0)
        size = int(d.get("filesize_approx") or float(d.get("tbr") or 0) * 125 * length)
    except (ValueError, TypeError, AttributeError):
        raise Trouble("oldtool") from None
    if not length:
        raise Trouble("site")
    part = []
    if length > LONG:
        # past the beginning: that is where the titles are
        part = ["--download-sections", f"*{INTRO}-{INTRO + CLIP}"]
        size = size * CLIP // length
    if size > VIDEO_MAX:
        raise Trouble("site")
    title = re.sub(r'[/\\:*?"<>|%]+', " ", lib.clean(d.get("title"))).strip(" .")
    title = " ".join(title.encode()[:150].decode("utf-8", "ignore").split()) or "YouTube"
    dest = downloads() / f"{title} [{vid}].mp4"
    downloads().mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(downloads()).free < size * 2 + SPARE:
        raise Trouble("disk")
    with tempfile.TemporaryDirectory(prefix=".yt-", dir=downloads()) as tmp, tempfile.TemporaryFile("w+") as err:
        cmd = tool_cmd(*how, *part, "--merge-output-format", "mp4", "--remux-video", "mp4", "--no-mtime", "--quiet", "--no-progress",
                       "-P", tmp, "-o", "video.%(ext)s", "--", url)
        # a group of its own: cancelled, its ffmpeg goes with it
        p = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=err, start_new_session=True)
        try:
            while p.poll() is None:
                # a piece is cut by ffmpeg, which tells yt-dlp nothing: the files themselves say how far it is
                got = 0
                for f in Path(tmp).iterdir():
                    try:
                        got += f.stat().st_size
                    except OSError:
                        pass
                if size:
                    say("progress", value=round(min(0.99, got / size), 3))
                time.sleep(0.4)
        finally:
            if p.poll() is None:
                os.killpg(p.pid, signal.SIGTERM)
                p.wait()
        made = Path(tmp) / "video.mp4"
        if p.returncode or not made.is_file():
            err.seek(0)
            raise tool_trouble(err.read())
        os.replace(made, dest)
    return dest


def get_tool() -> None:
    """The newest yt-dlp into the shell's own folder, checked against the sums published with it."""
    dest = lib.own_tool()
    dest.parent.mkdir(parents=True, exist_ok=True)
    with opened(TOOL_URL + "SHA2-256SUMS") as r:
        sums = r.read(65536).decode("utf-8", "replace")
    want = re.search(r"^([0-9a-f]{64})\s+\*?yt-dlp$", sums, re.M)
    if not want:
        raise Trouble("changed")
    with opened(TOOL_URL + "yt-dlp", 60) as r:
        data = r.read(TOOL_MAX)
    if hashlib.sha256(data).hexdigest() != want[1]:
        raise Trouble("changed")
    tmp = dest.with_name(f"{dest.name}.{os.getpid()}.tmp")
    try:
        tmp.write_bytes(data)
        tmp.chmod(0o755)
        os.replace(tmp, dest)
    except OSError:
        raise Trouble("disk") from None
    finally:
        tmp.unlink(missing_ok=True)
    say("tool")


def get(wid: str, slug: str, quality: str) -> None:
    if wid.startswith("yt-"):
        if not re.fullmatch(r"yt-[\w-]{11}", wid):
            raise ValueError("id")
        return get_youtube(wid[3:], quality)
    number = wid.removeprefix("mb-")
    if not number.isdigit() or not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", slug):
        raise ValueError("id")
    dest = motion_file(slug)
    if not dest.is_file():
        # not every video marked 4K has its 4K file
        for q in (["4k", "hd"] if quality == "4k" else ["hd"]):
            try:
                fetch_video(f"{MOTION}/dl/{q}/{number}/", dest)
                break
            except urllib.error.HTTPError:
                if q == "hd":
                    raise
        small = thumb_path(wid)
        if small.is_file():
            try:
                shutil.copy2(small, dest.with_suffix(".jpg"))
            except OSError:
                pass
    say("done", id=lib.wall_id(dest), source=str(dest))


def fetch_video(url: str, dest: Path) -> None:
    part = dest.with_name(f"{dest.name}.{os.getpid()}.part")
    with opened(url, 30) as r:
        total = int(r.headers.get("Content-Length") or 0)
        if not r.headers.get("Content-Type", "").startswith("video/") or total > VIDEO_MAX:
            raise Trouble("site")
        dest.parent.mkdir(parents=True, exist_ok=True)
        if shutil.disk_usage(dest.parent).free < total + SPARE:
            raise Trouble("disk")
        try:
            done, last = 0, 0.0
            with open(part, "wb") as f:
                while chunk := r.read(128 * 1024):
                    done += len(chunk)
                    if done > VIDEO_MAX:
                        raise Trouble("site")
                    try:
                        f.write(chunk)
                    except OSError:
                        raise Trouble("disk") from None
                    if total and time.monotonic() - last > 0.2:
                        last = time.monotonic()
                        say("progress", value=round(done / total, 3))
            if not done or (total and done != total):
                raise Trouble("offline")
            os.replace(part, dest)
        finally:
            part.unlink(missing_ok=True)


# ---- small pictures ----

def thumb_dir() -> Path:
    base = os.environ.get("MEPHISTO_CACHE_DIR") or Path(os.environ.get("XDG_CACHE_HOME") or lib.home() / ".cache") / "mephistoos"
    return Path(base) / "live-thumbs"


def thumb_path(wid: str) -> Path:
    return thumb_dir() / (hashlib.sha256(wid.encode()).hexdigest()[:20] + ".jpg")


def first_frame(data: bytes, out: Path) -> bool:
    """The first frame of a picture that may be cut short, as a small JPEG."""
    from PIL import Image
    tmp = out.with_name(f"{out.name}.{os.getpid()}.tmp")
    try:
        with Image.open(io.BytesIO(data)) as im:
            im.load()
            small = im.convert("RGB")
        small.thumbnail((640, 640))
        small.save(tmp, "JPEG", quality=85)
        os.replace(tmp, out)
        return True
    except (OSError, ValueError, SyntaxError, EOFError, Image.DecompressionBombError):
        return False
    finally:
        tmp.unlink(missing_ok=True)


def thumb(item: dict) -> str:
    """Workshop previews are animated GIFs of a megabyte: only the beginning is read, the first frame kept."""
    out = thumb_path(item["id"])
    if out.is_file():
        os.utime(out)
        return str(out)
    if not item["preview"]:
        return ""
    data = b""
    try:
        with opened(item["preview"], 15) as r:
            for head in THUMB_HEADS:
                more = r.read(head - len(data))
                data += more
                if data and first_frame(data, out):
                    return str(out)
                if not more:
                    break
    except OSError:
        pass
    return ""


def tidy_thumbs() -> None:
    files = []
    for p in thumb_dir().glob("*.jpg"):
        try:
            files.append((p.stat().st_mtime, p))
        except OSError:
            pass
    for _, p in sorted(files, reverse=True)[THUMBS_KEPT:]:
        p.unlink(missing_ok=True)


def search(source: str, query: str, kind: str, nxt: str) -> None:
    found = {"steam": steam, "motionbgs": motionbgs, "youtube": youtube}[source](" ".join(query.split())[:200], kind, nxt)
    say("items", engine=source != "steam" or steam_engine(), **found)
    thumb_dir().mkdir(parents=True, exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        jobs = {pool.submit(thumb, i): i["id"] for i in found["items"]}
        for job in concurrent.futures.as_completed(jobs):
            if file := job.result():
                say("thumb", id=jobs[job], file=file)
    tidy_thumbs()


# ---- Steam's download ----

def arrived(wid: str) -> tuple[Path, dict] | None:
    """The wallpaper, once Steam counts it as installed (its folder appears before the files are all there)."""
    for p in lib.steam_libraries():
        folder = p / "steamapps/workshop/content" / lib.APP / wid
        if not (folder / "project.json").is_file():
            continue
        try:
            text = (p / f"steamapps/workshop/appworkshop_{lib.APP}.acf").read_text(errors="replace")
        except OSError:
            continue
        done = re.search(r'"WorkshopItemsInstalled"\s*\{((?:[^{}]|\{[^{}]*\})*)\}', text)
        if done and re.search(rf'"{wid}"\s*\{{', done[1]):
            return folder, lib.read_project(folder) or {}
    return None


def wait(ids: list[str], every: float = 2, limit: float = WAIT_S) -> None:
    left = [i for i in dict.fromkeys(ids) if i.isdigit()]
    end = time.monotonic() + limit
    while left:
        for wid in list(left):
            project = arrived(wid)
            if project is not None:
                left.remove(wid)
                say("arrived", id=wid, title=lib.clean(project[1].get("title")) or wid, source=str(project[0]))
        if not left or time.monotonic() > end:
            return
        time.sleep(every)


def main(a: list[str]) -> int:
    # cancelled: the half of a file goes too (fetch_video's finally)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    try:
        if len(a) == 5 and a[0] == "search" and a[1] in ("steam", "motionbgs", "youtube"):
            search(*a[1:])
        elif len(a) == 4 and a[0] == "get" and a[3] in ("hd", "4k"):
            get(*a[1:])
        elif a == ["tool"]:
            get_tool()
        elif len(a) > 1 and a[0] == "wait":
            wait(a[1:])
        else:
            print(__doc__, file=sys.stderr)
            return 2
    except Trouble as e:
        say("error", error=str(e))
        return 1
    except BrokenPipeError:     # the shell no longer listens (another search, the picker closed)
        os.dup2(os.open(os.devnull, os.O_WRONLY), sys.stdout.fileno())
        return 1
    except urllib.error.HTTPError:
        say("error", error="site")
        return 1
    except subprocess.TimeoutExpired:
        say("error", error="offline")
        return 1
    except OSError as e:
        say("error", error="disk" if e.errno in (13, 28, 30, 122) else "offline")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
