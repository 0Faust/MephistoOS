#!/usr/bin/env python3
"""Wallpapers from the internet for the wallpaper picker (services/WallPicker, «Найти»): no API
keys, nothing about the user sent along but the search words.

  wallfetch.py wallhaven <query> <page> <ratio|""> [<category> [<sorting> [<at least>]]]
                                                     Wallhaven's safe-for-work search (it needs no
                                                     key); category: general | anime | people | "";
                                                     sorting: relevance | toplist | date_added |
                                                     random | "" (no query: the month's best)
  wallfetch.py tags <id>                             a Wallhaven picture's tags: {"tags": [...]}
  wallfetch.py github <owner/repo>                   every picture of a GitHub repository (its tree
                                                     once an hour, `gh api` when logged in: no rate
                                                     limit), with the folder each is in
  wallfetch.py get <url> <dir> [<name>]              download into <dir>: "p 0.42" lines as it goes,
                                                     then {"path"}; the file stays as it came
                                                     (WebP needs qt6-imageformats to be shown)

Prints JSON: {"items": [{"id", "thumb", "full", "w", "h", "folder", "name", "page"}], "last": N}
or {"error": "offline" | "busy" (asked too often) | "site" | "disk" | other words}.
"""
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

UA = "MephistoOS-wallpapers/1"
IMG = re.compile(r"\.(png|jpe?g|webp|gif|bmp)$", re.IGNORECASE)


def fetch(url, timeout=20):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


CATEGORIES = {"general": "100", "anime": "010", "people": "001"}
SORTINGS = {"relevance", "toplist", "date_added", "random"}


def wallhaven(query, page, ratio, category="", sorting="", atleast=""):
    q = {"categories": CATEGORIES.get(category, "111"), "purity": "100", "page": str(max(1, int(page or 1)))}
    if query.strip():
        q["q"] = query.strip()
    q["sorting"] = sorting if sorting in SORTINGS else "relevance" if query.strip() else "toplist"
    if q["sorting"] == "toplist":
        q["topRange"] = "1y" if query.strip() else "1M"
    if ratio:
        q["ratios"] = ratio
    q["atleast"] = atleast if re.fullmatch(r"\d{3,5}x\d{3,5}", atleast) else "1920x1080"
    data = json.loads(fetch("https://wallhaven.cc/api/v1/search?" + urllib.parse.urlencode(q)))
    items = [{
        "id": "wh-" + w["id"],
        "thumb": w["thumbs"]["large"],
        "whole": w["thumbs"].get("original", ""),   # the same, not cut to a shape
        "full": w["path"],
        "w": w.get("dimension_x", 0),
        "h": w.get("dimension_y", 0),
        "size": w.get("file_size", 0),
        "folder": "",
        "name": "wallhaven-" + w["id"] + os.path.splitext(w["path"])[1],
        "page": w.get("url", ""),
    } for w in data.get("data", [])]
    return {"items": items, "last": data.get("meta", {}).get("last_page", 1)}


def tags(wid):
    wid = wid.removeprefix("wh-")
    if not re.fullmatch(r"[a-z0-9]{1,12}", wid):
        raise ValueError("id")
    data = json.loads(fetch("https://wallhaven.cc/api/v1/w/" + wid))["data"]
    return {"id": "wh-" + wid, "tags": [str(t["name"]) for t in data.get("tags") or [] if t.get("purity") == "sfw"]}


def github(repo, cache):
    repo = re.sub(r"^(https?://)?github\.com/", "", repo.strip()).strip("/")
    repo = "/".join(repo.split("/")[:2])
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repo):
        return {"error": "owner/repo"}
    os.makedirs(cache, exist_ok=True)
    cf = os.path.join(cache, "gh-" + repo.replace("/", "_") + ".json")
    if os.path.exists(cf) and time.time() - os.path.getmtime(cf) < 3600:
        tree = json.load(open(cf))
    else:
        api = f"repos/{repo}/git/trees/HEAD?recursive=1"
        raw = None
        try:   # logged in: no 60-an-hour limit
            raw = subprocess.run(["gh", "api", api], capture_output=True, timeout=30, check=True).stdout
        except (OSError, subprocess.SubprocessError):
            raw = fetch("https://api.github.com/" + api)
        tree = json.loads(raw)
        with open(cf + ".part", "w") as f:
            json.dump(tree, f)
        os.replace(cf + ".part", cf)
    items = []
    for t in tree.get("tree", []):
        p = t.get("path", "")
        if t.get("type") != "blob" or not IMG.search(p) or "/." in "/" + p:
            continue
        url = f"https://raw.githubusercontent.com/{repo}/HEAD/" + urllib.parse.quote(p)
        items.append({"id": "gh-" + p, "thumb": url, "full": url, "w": 0, "h": 0,
                      "folder": os.path.dirname(p), "name": os.path.basename(p),
                      "page": f"https://github.com/{repo}/blob/HEAD/" + urllib.parse.quote(p)})
    return {"items": items, "last": 1}


def get(url, folder, name=None):
    os.makedirs(folder, exist_ok=True)
    name = re.sub(r"[/\x00]", "_", name or os.path.basename(urllib.parse.urlparse(url).path) or "wallpaper.jpg")
    dest = os.path.join(folder, name)
    part = dest + ".part"
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=30) as r, open(part, "wb") as f:
        total = int(r.headers.get("Content-Length") or 0)
        done, last = 0, 0
        while True:
            chunk = r.read(65536)
            if not chunk:
                break
            f.write(chunk)
            done += len(chunk)
            if total and time.time() - last > 0.15:
                last = time.time()
                print(f"p {done / total:.3f}", flush=True)
    os.replace(part, dest)
    return {"path": dest}


def main(argv):
    cache = os.path.join(os.environ.get("MEPHISTO_CACHE_DIR") or os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "mephistoos"), "wallfetch")
    try:
        if argv[:1] == ["wallhaven"] and len(argv) >= 2:
            out = wallhaven(argv[1], argv[2] if len(argv) > 2 else 1, *(argv[3:7] or [""]))
        elif argv[:1] == ["tags"] and len(argv) == 2:
            out = tags(argv[1])
        elif argv[:1] == ["github"] and len(argv) >= 2:
            out = github(argv[1], cache)
        elif argv[:1] == ["get"] and len(argv) >= 3:
            out = get(argv[1], argv[2], argv[3] if len(argv) > 3 else None)
        else:
            print(__doc__)
            return 2
    except urllib.error.HTTPError as e:
        out = {"error": "busy" if e.code == 429 else "site"}
    except (urllib.error.URLError, TimeoutError):
        out = {"error": "offline"}
    except OSError as e:
        # the disk's own troubles: no room, read-only, no permission
        out = {"error": "disk" if e.errno in (13, 28, 30, 122) else "offline"}
    except (ValueError, KeyError) as e:
        out = {"error": str(e)}
    print(json.dumps(out, ensure_ascii=False))
    return 1 if "error" in out else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
