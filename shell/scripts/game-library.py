#!/usr/bin/env python3
"""Every game of this computer for the library (services/GameLibrary, Mod+Shift+G).

    game-library.py list     {"games": [...], "frames": {app_id: {"fps", "low"}}}
    game-library.py art      stdin: JSON lines [url, "cover" | "hero"]; out: {"url", "path"} ("" = failed)

A game: id ("steam:10"), source, name, installed, minutes, twoWeeks, last (seconds), cover and hero
(files), coverUrl and heroUrl (only Epic's servers, when there is no file), dir, store (its page),
run (what starts it, or offers to install it), steamId.

Steam's, Heroic's, Faugus's and Lutris's files are only read. They may change their shape: what
can't be read is left out, the other stores still show.
"""
from __future__ import annotations

import datetime
import hashlib
import json
import os
import re
import sqlite3
import statistics
import struct
import sys
import urllib.parse
import urllib.request
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path

HOME = Path(os.environ.get("HOME") or Path.home())
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")
STATE = Path(os.environ.get("MEPHISTO_STATE_DIR") or Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "mephistoos")
ART = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "mephistoos/games"
FRAMES = STATE / "game-frames.json"
HEROIC = next((p for p in (CONFIG / "heroic", HOME / ".var/app/com.heroicgameslauncher.hgl/config/heroic") if p.is_dir()), CONFIG / "heroic")
NOT_GAMES = {"431960", "480", "250820", "1118310"}     # Wallpaper Engine, Spacewar (a test app), SteamVR, RetroArch's tools
STORES = {"epic-games-store", "battlenet", "ea-app", "origin", "ubisoft-connect", "uplay", "gog-galaxy", "rockstar-games-launcher", "steam"}
# sold as games of their own, nothing to play
EXTRA = re.compile(r"\b(soundtrack|art ?book|playtest|public testing|tech beta|wallpapers?)\b|\bcontent$", re.I)
SIZE = {"cover": "h=400&resize=1&w=300", "hero": "h=900&resize=1&w=1600"}


def read_json(path: Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def number(v) -> int:
    try:
        return max(0, int(float(v or 0)))
    except (TypeError, ValueError, OverflowError):
        return 0


def game(source, key, name, **more) -> dict:
    return {"id": "%s:%s" % (source, key), "source": source, "name": " ".join(str(name).split()), "installed": True, "minutes": 0, "twoWeeks": 0,
            "last": 0, "cover": "", "hero": "", "coverUrl": "", "heroUrl": "", "dir": "", "store": "", "run": [], "steamId": "", **more}


# ---------------------------------------------------------------- Steam
def tuner():
    spec = spec_from_file_location("game_tune", Path(__file__).with_name("game-tune.py"))
    m = module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def record(b: bytes, i: int, keys: list[str]):
    """Steam's binary key-values: one object from i; (dict, where it ended)"""
    out = {}
    while True:
        kind = b[i]
        i += 1
        if kind == 8:
            return out, i
        key = keys[struct.unpack_from("<I", b, i)[0]]
        i += 4
        if kind == 0:
            out[key], i = record(b, i, keys)
        elif kind == 1:
            end = b.index(0, i)
            out[key] = b[i:end].decode("utf-8", "replace")
            i = end + 1
        elif kind in (2, 3, 4, 6):
            i += 4
        elif kind in (7, 10):
            i += 8
        else:
            raise ValueError(kind)


def steam_names(root: Path, wanted: set[str]) -> dict[str, tuple[str, str]]:
    """appid -> (name, type) of games that are not installed: Steam keeps them in
    appcache/appinfo/appinfo_XX.vdf — 11 numbers, a table (80 bytes an app), the key names, the
    records (a 20-byte hash first)"""
    out = {}
    for path in sorted((root / "appcache/appinfo").glob("appinfo_*.vdf")):
        try:
            b = path.read_bytes()
            head = struct.unpack_from("<11I", b, 0)
            if head[0] & 0xFFFFFF00 != 0x07564400 or head[5] != head[4] * 80:
                continue
            at = 44 + head[5]
            keys, base = None, at + head[7] + 20
            for n in range(head[4]):
                appid, offset = struct.unpack_from("<2I", b, 44 + 80 * n)
                if str(appid) not in wanted:
                    continue
                keys = keys or [k.decode("utf-8", "replace") for k in b[at:at + head[7]].split(b"\0")]
                try:
                    common = record(b, base + offset, keys)[0]
                    common = common.get("appinfo", common).get("common") or {}
                    out[str(appid)] = str(common.get("name") or ""), str(common.get("type") or "").lower()
                except (ValueError, IndexError, struct.error, AttributeError):
                    continue
        except (OSError, ValueError, struct.error):
            continue
    return out


def steam_art(root: Path, account: Path | None, appid: str) -> dict:
    own = account.parent / "grid" if account else None        # the user's own pictures in Steam
    def first(names, mine):
        for ext in ("png", "jpg", "webp"):
            if own and (own / ("%s%s.%s" % (appid, mine, ext))).is_file():
                return str(own / ("%s%s.%s" % (appid, mine, ext)))
        for name in names:
            d = root / "appcache/librarycache" / appid
            found = [d / name] if (d / name).is_file() else sorted(d.glob("*/" + name)) if d.is_dir() else []
            if found:
                return str(found[-1])
        return ""
    return {"cover": first(("library_capsule.jpg", "library_600x900.jpg"), "p"), "hero": first(("library_hero.jpg", "library_header.jpg", "header.jpg"), "_hero")}


def steam() -> list[dict]:
    gt = tuner()
    root = gt.steam_root()
    if not root or not root.is_dir():
        return []
    account = gt.user_config(root)
    apps = gt.dig(gt.vdf_load(account), "UserLocalConfigStore", "Software", "Valve", "Steam", "apps") if account else {}
    apps = {k: v for k, v in apps.items() if isinstance(v, dict)}
    here = {k: g for k, g in gt.games(root).items() if g["installed"] and k not in NOT_GAMES}
    gone = {k for k, v in apps.items() if number(v.get("Playtime")) and k not in here and k not in NOT_GAMES}
    names = steam_names(root, gone)
    out = []
    for appid in [*here, *sorted(gone, key=number)]:
        name, kind = (here[appid]["name"], "game") if appid in here else names.get(appid, ("", ""))
        if not name or kind != "game":
            continue
        a = apps.get(appid, {})
        out.append(game("steam", appid, name, installed=appid in here, minutes=number(a.get("Playtime")), twoWeeks=number(a.get("Playtime2wks")),
                        last=number(a.get("LastPlayed")), dir=here[appid]["dir"] if appid in here else "", steamId=appid,
                        store="https://store.steampowered.com/app/" + appid, **steam_art(root, account, appid),
                        run=["steam", "steam://%s/%s" % ("rungameid" if appid in here else "install", appid)]))
    return out


# ---------------------------------------------------------------- Heroic
def allowed(url: str) -> bool:
    u = urllib.parse.urlsplit(str(url))
    return u.scheme == "https" and (u.hostname or "").endswith(".epicgames.com")


def sized(url: str, kind: str) -> str:
    return url + ("&" if "?" in url else "?") + SIZE[kind]


def picture(url: str, kind: str) -> tuple[str, str]:
    """(a file, or the link to fetch it by): ours, or what Heroic keeps already"""
    if not url:
        return "", ""
    for link in (sized(url, kind), sized(url, "cover") if kind == "cover" else url, url):
        name = hashlib.sha256(link.encode()).hexdigest()
        for d in (ART, HEROIC / "images-cache"):
            if (d / name).is_file():
                return str(d / name), ""
    return "", sized(url, kind) if allowed(url) else ""


def stamp(text) -> int:
    try:
        return int(datetime.datetime.fromisoformat(str(text).replace("Z", "+00:00")).timestamp())
    except ValueError:
        return 0


def heroic() -> list[dict]:
    times = read_json(HEROIC / "store/timestamp.json")
    times = times if isinstance(times, dict) else {}
    out = []
    for file, source, runner in (("store_cache/legendary_library.json", "epic", "legendary"), ("store_cache/gog_library.json", "gog", "gog"),
                                 ("store_cache/nile_library.json", "amazon", "nile"), ("sideload_apps/library.json", "heroic", "sideload")):
        raw = read_json(HEROIC / file)
        rows = (raw.get("library") or raw.get("games")) if isinstance(raw, dict) else None
        for x in rows if isinstance(rows, list) else []:
            if not isinstance(x, dict) or not x.get("app_name") or not x.get("title"):
                continue
            install = x.get("install") if isinstance(x.get("install"), dict) else {}
            if install.get("is_dlc") or x["app_name"] == "gog-redist" or EXTRA.search(str(x["title"])):
                continue
            t = times.get(x["app_name"]) if isinstance(times.get(x["app_name"]), dict) else {}
            cover, cover_url = picture(x.get("art_square") or "", "cover")
            hero, hero_url = picture(x.get("art_cover") or "", "hero")
            out.append(game(source, x["app_name"], x["title"], installed=bool(x.get("is_installed")) or runner == "sideload", minutes=number(t.get("totalPlayed")),
                            last=stamp(t.get("lastPlayed")), cover=cover, coverUrl=cover_url, hero=hero, heroUrl=hero_url,
                            dir=str(install.get("install_path") or x.get("folder_name") or "") if x.get("is_installed") else "", store=str(x.get("store_url") or ""),
                            run=["heroic", "heroic://launch/%s/%s" % (runner, x["app_name"])]))
    return out


# ---------------------------------------------------------------- Faugus, Lutris
def faugus() -> list[dict]:
    base = DATA / "faugus-launcher"
    rows = read_json(base / "games.json")
    out = []
    for x in rows if isinstance(rows, list) else []:
        if not isinstance(x, dict) or not x.get("gameid") or not x.get("title"):
            continue
        def art(d):
            f = base / d / (str(x["gameid"]) + ".png")
            return str(f) if f.is_file() else ""
        out.append(game("faugus", x["gameid"], x["title"], minutes=number(x.get("playtime")) // 60, cover=art("covers"), hero=art("banners"),
                        dir=str(Path(x["path"]).parent) if x.get("path") else "", run=["faugus-launcher", "--game", str(x["gameid"])]))
    return out


def lutris() -> list[dict]:
    base = DATA / "lutris"
    if not (base / "pga.db").is_file():
        return []
    con = sqlite3.connect("file:%s?mode=ro" % urllib.parse.quote(str(base / "pga.db")), uri=True, timeout=1)
    try:
        rows = con.execute("select id, name, slug, lastplayed, playtime, directory from games where installed = 1").fetchall()
    finally:
        con.close()
    out = []
    for i, name, slug, last, hours, folder in rows:
        if not name or slug in STORES:
            continue
        cover = next((str(p) for p in (base / "coverart" / (slug + ".jpg"), DATA.parent.parent / ".cache/lutris/coverart" / (slug + ".jpg")) if p.is_file()), "")
        out.append(game("lutris", i, name, minutes=number((hours or 0) * 60), last=number(last), cover=cover, dir=str(folder or ""),
                        run=["lutris", "lutris:rungameid/%d" % i]))
    return out


# ---------------------------------------------------------------- the whole
def frames() -> dict:
    raw = read_json(FRAMES)
    out = {}
    for app, runs in raw.items() if isinstance(raw, dict) else ():
        good = [r for r in runs if isinstance(r, list) and len(r) == 3] if isinstance(runs, list) else []
        if good:
            out[app] = {"fps": round(statistics.median(r[1] for r in good)), "low": round(statistics.median(r[2] for r in good))}
    return out


def listing() -> dict:
    games = []
    for store in (steam, heroic, faugus, lutris):
        try:
            games += store()
        except Exception as e:  # noqa: BLE001 - another program's files: the other stores still show
            print("game-library: %s: %s" % (store.__name__, e), file=sys.stderr)
    return {"games": games, "frames": frames()}


class SameHost(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return super().redirect_request(req, fp, code, msg, headers, newurl) if allowed(newurl) else None


def fetch(url: str) -> str:
    """a picture from Epic's servers into our cache"""
    path = ART / hashlib.sha256(url.encode()).hexdigest()
    if path.is_file():
        return str(path)
    if not allowed(url):
        return ""
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.build_opener(SameHost).open(req, timeout=15) as r:
            data = r.read(12 * 1024 * 1024 + 1)
        if len(data) > 12 * 1024 * 1024 or not re.match(rb"\xff\xd8\xff|\x89PNG|RIFF....WEBP", data, re.S):
            return ""
        ART.mkdir(parents=True, exist_ok=True)
        part = path.with_suffix(".part")
        part.write_bytes(data)
        part.replace(path)
        return str(path)
    except (OSError, ValueError):
        return ""


def main() -> int:
    if sys.argv[1:] == ["list"]:
        print(json.dumps(listing(), ensure_ascii=False))
        return 0
    if sys.argv[1:] == ["art"]:
        for line in sys.stdin:
            try:
                url = str(json.loads(line)[0])
            except (ValueError, IndexError, KeyError, TypeError):
                continue
            print(json.dumps({"url": url, "path": fetch(url)}), flush=True)
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
