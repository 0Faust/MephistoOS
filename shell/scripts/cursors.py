#!/usr/bin/env python3
"""Pixel cursor themes for MephistoOS, and one cursor everywhere.

  cursors.py list [--accent #rrggbb]   -> JSON: catalog, installed themes, what is applied where
  cursors.py install <id> [--accent #rrggbb --edge #rrggbb --light #rrggbb]
  cursors.py apply <theme> <size> [--no-flatpak]
  cursors.py preview <theme>           -> PNG strip in ~/.cache/mephistoos/cursors/<theme>.png
  cursors.py x11                       -> X11's default cursor (the root window) to the theme niri wears

The shell's five themes have sets of their own ("build": "bundled"): drawn in art/cursors,
baked into assets/cursors, packed here; Serpantinum's and Mosaic's take the accent.
The others are downloaded from pinned archives (SHA-256 checked) or built from the
pixel-cursors assets (mikaeladev, GPL-3.0) recoloured with the MephistoOS palette.
The hell themes ("realm": "hell") are pixel-cursors too: their own palettes, some
shapes redrawn (a devil's tail, a pitchfork, claws, a skull) and two animated
(embers rising, lava flowing). Each circle of hell has its own as well, described in
story/circles.json → "cursor" (palette, shapes, fx: angelOS-Circle-<Circle>), with two
variations for the mood (Cursors.mood): "Tip" — the tip in the circle's accent — and
"Alive" — its rare animation, played in the cursor's own frames so it shows over every
app (an oil drop swelling and falling, a glint, eyes opening…). MephistoOS puts the circle's
on while the demon rules, or the one picked (Settings → Cursor → Hell). Every theme is
built on first use. The pixel-cursors archive is cached.
`apply` sets the theme for niri (Wayland + XWayland via xwayland-satellite),
GTK 3/4 (settings.ini, gsettings, xsettingsd), plain X11 clients and Steam
(~/.icons/default, ~/.icons/<theme>), the systemd/D-Bus activation environment
and Flatpak apps. niri's config is validated before it is written.
"""
import ctypes
import hashlib
import io
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile
import tomllib
import urllib.error
import urllib.request
from pathlib import Path

HOME = Path.home()
SHELL = Path(__file__).resolve().parent.parent
CIRCLES = SHELL / "story/circles.json"
BUNDLED = SHELL / "assets/cursors"           # the five themes' own sets, baked by art/cursors
ICONS = HOME / ".local/share/icons"
LEGACY_ICONS = HOME / ".icons"
CACHE = Path(os.environ.get("MEPHISTO_CACHE_DIR") or (HOME / ".cache/mephistoos")) / "cursors"
NIRI = HOME / ".config/niri"
BACKUPS = Path(os.environ.get("MEPHISTO_STATE_DIR") or (HOME / ".local/state/mephistoos")) / "backups"

PIXEL_SRC = ("https://codeload.github.com/mikaeladev/pixel-cursors/tar.gz/736814216bcd5558ec904287b18deeabd0b91f78",
             "679a2df495b1333208a61f01fff3fe7bfba28fd81a28e61b6508d4a2ac9d5dfb")
CATALOG = [
    # one for every theme of the shell, drawn for it (art/cursors); Cursors.qml changes them with it
    {"id": "skin-classic", "theme": "Mephisto-Classic", "name": "Classic", "skin": "classic",
     "about": "ivory and brown, brass in the waiting ring", "license": "MIT (MephistoOS)", "build": "bundled"},
    {"id": "skin-relic", "theme": "Mephisto-Relic", "name": "Relic", "skin": "relic",
     "about": "gold, ruby in the waiting ring", "license": "MIT (MephistoOS)", "build": "bundled"},
    {"id": "skin-mephisto", "theme": "Mephisto-Inferno", "name": "Mephisto", "skin": "mephisto",
     "about": "ash and embers", "license": "MIT (MephistoOS)", "build": "bundled"},
    {"id": "skin-serp", "theme": "Mephisto-Serpantinum", "name": "Serpantinum", "skin": "serp",
     "about": "soft, in the wallpaper's colour", "license": "MIT (MephistoOS)", "build": "bundled"},
    {"id": "skin-mosaic", "theme": "Mephisto-Mosaic", "name": "Mosaic", "skin": "mosaic",
     "about": "plain and flat, in the wallpaper's colour", "license": "MIT (MephistoOS)", "build": "bundled"},
    {"id": "angelos", "theme": "angelOS-Pixel", "name": "MephistoOS Pixel",
     "about": "pixel-cursors in the MephistoOS colours (accent, edge, light)", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": None},
    {"id": "glitter", "theme": "angelOS-Glitter", "name": "MephistoOS Glitter",
     "about": "MephistoOS Pixel with twinkling Y2K sparkles", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": None, "glitter": True},
    {"id": "mephisto", "theme": "Mephisto-Pixel", "name": "Mephisto Pixel",
     "about": "sculpted forged iron & ember 8-bit set (same shape as Pixel Amethyst)", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "forged_hd": True,
     "palette": {"primary": "#b8a8ae", "secondary": "#5c424a", "border": "#140b0f"}},
    {"id": "pixel-amethyst", "theme": "Pixel-Amethyst", "name": "Pixel Amethyst",
     "about": "lavender 8-bit set", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": {"primary": "#fad6ff", "secondary": "#9c8bdb", "border": "#7864c6"}},
    {"id": "pixel-golden", "theme": "Pixel-Golden", "name": "Pixel Golden",
     "about": "warm retro set", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": {"primary": "#eceabe", "secondary": "#c07b67", "border": "#5e2f44"}},
    {"id": "pink-hearts", "theme": "pink-heart-cursors", "name": "Pink Hearts",
     "about": "pink cursors with little hearts", "license": "not stated by the author (SimonCantCode)",
     "url": "https://codeload.github.com/SimonCantCode/pink-heart-cursors/tar.gz/36f3910044ffe8305bcf16242d70e8e43378e721",
     "sha256": "a3583953b485b0170c05d1cf8af1bc7da8af82cd5fd97c6b61f4201310e8b070"},
    {"id": "modern-xp", "theme": "ModernXP", "name": "Modern XP",
     "about": "pixel-perfect Windows XP set, HiDPI sizes", "license": "GPL-3.0 (na0miluv/modernXP-cursor-theme)",
     "url": "https://github.com/na0miluv/modernXP-cursor-theme/releases/download/final/ModernXP.tar.gz",
     "sha256": "5b439d1b838f19b667d565f9bc7c5e435118a7ef60cb2975f4695ce216b6be03"},
    # macOS's black arrow, redrawn from scratch as SVG (not Apple's files), HiDPI sizes 16…96: the
    # Golden Gate skin's cursor (Cursors.macTheme). No open port of Golden Gate's own (its glove
    # hand) exists; this is the closest open one
    {"id": "macos", "theme": "macOS", "name": "macOS",
     "about": "macOS-like black arrow and hands, HiDPI sizes", "license": "GPL-3.0 (ful1e5/apple_cursor)",
     "url": "https://github.com/ful1e5/apple_cursor/releases/download/v2.0.1/macOS.tar.xz",
     "sha256": "9c6e5e13b068ce51a9e90a9abd6ce232ec7d25d4ceb05aa8ac76efbb99c76762",
     "subdir": "macOS"},  # the archive holds macOS-White too
    # Desktop 10's arrow (Cursors.d10Arrow): Windows 10/11's white arrow and hands, redrawn as SVG
    # (not Microsoft's files)
    {"id": "windows", "theme": "We10XOS", "name": "Windows 10/11",
     "about": "Windows-like white arrow and hands, HiDPI sizes", "license": "GPL-3.0 (yeyushengfan258/We10XOS-cursors)",
     "url": "https://codeload.github.com/yeyushengfan258/We10XOS-cursors/tar.gz/b971891cc016ba780af791ac9872a15406695ad8",
     "sha256": "9a105ab2a2811527692e0892c0747084d31ca882cc9ff8a64d40d53aa067a0ba"},
    {"id": "pixel-linux", "theme": "Pixel-Linux-Cursor", "name": "Pixel Linux",
     "about": "black-and-white pixel set with a skull", "license": "BSD-3-Clause (da0ab/Pixel-Linux-Cursor)",
     "url": "https://codeload.github.com/da0ab/Pixel-Linux-Cursor/tar.gz/fdef33f8c87bff22812048c6060d6f36a12f1aaa",
     "sha256": "6039f887cec4d32de0b5cea9b87a55c009a9e2975fde1e87211ee57b57dbe55a"},
    # the angel cold towards the player for good (Story.angelStep, Cursors.heavenTheme): MephistoOS
    # Pixel in ice, frost along its upper rim — put on instead of MephistoOS's own, never listed
    {"id": "frost", "theme": "angelOS-Frost", "name": "MephistoOS Frost", "about": "MephistoOS Pixel in ice, frost on the rim",
     "license": "GPL-3.0 (mikaeladev/pixel-cursors)", "build": "pixel", "hidden": True, "frostRim": "#d8ecff",
     "palette": {"primary": "#eef6ff", "secondary": "#a9cbe8", "border": "#2c4560"}},
    # ---- hell: while the demon rules (pixel-cursors, GPL-3.0) ----
    {"id": "hell", "theme": "angelOS-Hell", "name": "MephistoOS Hell", "realm": "hell",
     "about": "blood and obsidian; the arrow grew a devil's tail", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": {"primary": "#ff4a3d", "secondary": "#8e1022", "border": "#14040a"},
     "shapes": {"default": "tail"}},
    {"id": "hell-ember", "theme": "angelOS-Hell-Ember", "name": "Hell Ember", "realm": "hell",
     "about": "smouldering: embers float up off the pointer", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": {"primary": "#ffb02e", "secondary": "#d9431b", "border": "#1c0606"}, "fx": "embers"},
    {"id": "hell-pitchfork", "theme": "angelOS-Hell-Pitchfork", "name": "Hell Pitchfork", "realm": "hell",
     "about": "the arrow is a pitchfork, the rest dark crimson", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": {"primary": "#c9283c", "secondary": "#6a0d1c", "border": "#120306"},
     "shapes": {"default": "pitchfork"}},
    {"id": "hell-claw", "theme": "angelOS-Hell-Claw", "name": "Hell Claw", "realm": "hell",
     "about": "the hands are the demon's claws", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": {"primary": "#ff3b6b", "secondary": "#7a1e46", "border": "#1a0a14"},
     "shapes": {"hand-pointing": "claw", "hand-open": "claw-open", "hand-closed": "claw-closed"}},
    {"id": "hell-bone", "theme": "angelOS-Hell-Bone", "name": "Hell Bone", "realm": "hell",
     "about": "bone white; “forbidden” is a skull", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": {"primary": "#efe6d0", "secondary": "#a89a7c", "border": "#1a1010"},
     "shapes": {"forbidden": "skull"}},
    {"id": "hell-brimstone", "theme": "angelOS-Hell-Brimstone", "name": "Hell Brimstone", "realm": "hell",
     "about": "lava flows through every pointer", "license": "GPL-3.0 (mikaeladev/pixel-cursors)",
     "build": "pixel", "palette": {"primary": "#ff8a1a", "secondary": "#b3142b", "border": "#0d0303"}, "fx": "lava"},
]

# Redrawn hell shapes on the 12×12 pixel-cursors grid: # border, o primary,
# + secondary (the theme's palette), w bone, r ember-yellow. (rows, hotspot)
HELL_SHAPES = {
    "tail": ([
        "............",
        "............",
        "..##........",
        "..#o#.......",
        "..#oo#......",
        "..#ooo#.....",
        "..#oooo#....",
        "..#ooo+#....",
        "..#oo+##....",
        "..#####+#...",
        ".......#+#..",
        "........##.."], (2, 2)),
    "pitchfork": ([
        "w..w..w.....",
        "w..w..w.....",
        "#w.#w.#w....",
        ".#w#w#w#....",
        "..#www#.....",
        "...#w+#.....",
        "....#+#.....",
        ".....#+#....",
        "......#+#...",
        ".......#+#..",
        "........#+#.",
        ".........##."], (0, 0)),
    "claw": ([
        "....w.......",
        "....#w......",
        "....#o#.....",
        "....#o##....",
        "..w##ooo#w..",
        "..#o#o+o+#..",
        "..#+ooo++#..",
        "..##++++##..",
        "...######...",
        "............",
        "............",
        "............"], (4, 0)),
    "claw-open": ([
        "............",
        "..w..w..w...",
        "..#w.#w.#w..",
        "..#o##o##o#.",
        "..#o#o#o#o#.",
        "..#ooooooo#.",
        "..#+ooooo+#.",
        "..#++ooo++#.",
        "...#+++++#..",
        "....#####...",
        "............",
        "............"], (6, 6)),
    "claw-closed": ([
        "............",
        "............",
        "............",
        "...#######..",
        "..#ooooooo#.",
        "..#w#w#w#o#.",
        "..#ooooooo#.",
        "..#+ooooo+#.",
        "..#++ooo++#.",
        "...#+++++#..",
        "....#####...",
        "............"], (6, 6)),
    "skull": ([
        "............",
        "...######...",
        "..#oooooo#..",
        ".#oooooooo#.",
        ".#o##oo##o#.",
        ".#o#r+o#ro#.",
        ".#oo++oooo#.",
        "..#ooo#oo#..",
        "...#o#o#o#..",
        "...#o+o+o#..",
        "....#####...",
        "............"], (5, 5)),
}
SHAPE_EXTRA = {"w": "#ece6d8", "r": "#ffd23f"}
NAME_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.+-]{0,63}\Z")
HEX_RE = re.compile(r"#[0-9a-fA-F]{6}\Z")
# names apps ask for that pixel-cursors does not list
EXTRA_ALIASES = {"default": ["progress-fallback"], "wait": ["progress", "left_ptr_watch", "half-busy", "watch",
                 "3ecb610c1bf2410f44200f48c40d3599", "00000000000000020006000e7e9ffc3f", "08e8e1c95fe2fc01f976f1e063a24ccd"]}


class Fail(Exception):
    pass


# ---------- downloads ----------
def fetch(url, sha):
    req = urllib.request.Request(url, headers={"User-Agent": "MephistoOS-cursors/1"})
    with urllib.request.urlopen(req, timeout=60) as r:
        data = r.read(64 * 1024 * 1024 + 1)
    if len(data) > 64 * 1024 * 1024:
        raise Fail("download too large")
    import hashlib
    if hashlib.sha256(data).hexdigest() != sha:
        raise Fail("checksum mismatch for " + url)
    return data


def safe_members(tar):
    for m in tar.getmembers():
        p = Path(m.name)
        if p.is_absolute() or ".." in p.parts or m.isdev():
            raise Fail("unsafe path in archive: " + m.name)
        if m.issym() or m.islnk():
            target = Path(m.linkname)
            if target.is_absolute() or ".." in target.parts:
                raise Fail("unsafe link in archive: " + m.name)
        yield m


def install_archive(entry):
    data = fetch(entry["url"], entry["sha256"])
    with tempfile.TemporaryDirectory(prefix="mephistoos-cursor-") as tmp:
        with tarfile.open(fileobj=io.BytesIO(data)) as tar:
            tar.extractall(tmp, members=list(safe_members(tar)), filter="data")
        # the theme root is the directory holding cursors/
        roots = [p.parent for p in Path(tmp).rglob("cursors") if p.is_dir()]
        # an archive with several themes names the one wanted ("subdir")
        if entry.get("subdir"):
            roots = [p for p in roots if p.name == entry["subdir"]]
        if not roots:
            raise Fail("no cursors/ directory in the archive")
        root = min(roots, key=lambda p: (len(p.parts), str(p)))
        index = root / "index.theme"
        if not index.exists():
            index.write_text(f"[Icon Theme]\nName={entry['name']}\nComment={entry['about']}\n")
        place(root, entry["theme"])


def place(src, theme):
    ICONS.mkdir(parents=True, exist_ok=True)
    dest = ICONS / theme
    tmp = ICONS / f".{theme}.new"
    shutil.rmtree(tmp, ignore_errors=True)
    shutil.copytree(src, tmp, symlinks=True)
    if dest.exists() or dest.is_symlink():
        old = ICONS / f".{theme}.old"
        shutil.rmtree(old, ignore_errors=True)
        dest.rename(old)
        tmp.rename(dest)
        shutil.rmtree(old, ignore_errors=True)
    else:
        tmp.rename(dest)
    legacy_link(theme)


def legacy_link(theme):
    # Steam's runtime and old X11 clients only look in ~/.icons
    LEGACY_ICONS.mkdir(parents=True, exist_ok=True)
    link = LEGACY_ICONS / theme
    if (ICONS / theme).is_dir() and not link.exists() and not link.is_symlink():
        link.symlink_to(ICONS / theme)


# ---------- xcursor ----------
def xcursor_bytes(images):
    """images: [(nominal, w, h, xhot, yhot, delay, rgba bytes)] -> .xcursor file"""
    from PIL import Image, ImageChops
    toc, chunks = [], []
    pos = 16 + 12 * len(images)
    for nominal, w, h, xh, yh, delay, rgba in images:
        r, g, b, a = Image.frombytes("RGBA", (w, h), bytes(rgba)).split()
        px = Image.merge("RGBA", [ImageChops.multiply(c, a) for c in (b, g, r)] + [a])    # premultiplied BGRA (LE ARGB)
        chunk = struct.pack("<9I", 36, 0xFFFD0002, nominal, 1, w, h, xh, yh, delay) + px.tobytes()
        toc.append(struct.pack("<3I", 0xFFFD0002, nominal, pos))
        chunks.append(chunk)
        pos += len(chunk)
    return struct.pack("<4s3I", b"Xcur", 16, 0x10000, len(images)) + b"".join(toc) + b"".join(chunks)


def xcursor_first_image(path, want=32):
    data = path.read_bytes()
    if data[:4] != b"Xcur":
        raise Fail("not an xcursor file")
    _, hsize, _, ntoc = struct.unpack("<4s3I", data[:16])
    entries = [struct.unpack("<3I", data[hsize + 12 * i:hsize + 12 * i + 12]) for i in range(ntoc)]
    images = [e for e in entries if e[0] == 0xFFFD0002]
    if not images:
        raise Fail("no images")
    best = min(images, key=lambda e: abs(e[1] - want))
    pos = best[2]
    _, _, _, _, w, h, xh, yh, _ = struct.unpack("<9I", data[pos:pos + 36])
    raw = data[pos + 36:pos + 36 + w * h * 4]
    rgba = bytearray()
    for i in range(0, len(raw), 4):
        b, g, r, a = raw[i:i + 4]
        if a:
            r, g, b = min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a)
        rgba += bytes((r, g, b, a))
    return w, h, bytes(rgba)


# ---------- pixel-cursors build ----------
def hex_rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def glitterize(img, accent, light, frames=6):
    """Y2K glitter: the cursor on a larger canvas (hotspot unchanged) with
    sparkles twinkling around it, one after another."""
    from PIL import Image
    x0, y0, x1, y1 = img.getbbox() or (0, 0, img.width, img.height)
    canvas = (max(img.width, x1 + 5), max(img.height, y1 + 5))
    my, mx = (y0 + y1) // 2, (x0 + x1) // 2
    spots = [(x1 + 1, y0 + 1), (x1 + 3, my), (mx + 2, y1 + 2), (x0 + 1, y1 + 3), (x1 + 2, y1 + 2)]
    out = []
    for f in range(frames):
        c = Image.new("RGBA", canvas, (0, 0, 0, 0))
        c.paste(img, (0, 0), img)
        px = c.load()
        for i, (x, y) in enumerate(spots):
            size = (0, 1, 2, 1, 0, 0)[(f + i * 2) % frames]
            col = (accent if i % 2 else light) + (255,)
            if size >= 1 and 0 <= x < canvas[0] and 0 <= y < canvas[1] and px[x, y][3] == 0:
                px[x, y] = (255, 255, 255, 255) if size == 2 else col
            if size == 2:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < canvas[0] and 0 <= yy < canvas[1] and px[xx, yy][3] == 0:
                        px[xx, yy] = col
        out.append(c)
    return out


def hell_shape(name, palette, flop):
    """A redrawn 12×12 shape in the theme's palette; hotspot follows a flop."""
    from PIL import Image
    rows, (hx, hy) = HELL_SHAPES[name]
    colours = {"#": palette["border"], "o": palette["primary"], "+": palette["secondary"], **SHAPE_EXTRA}
    img = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in colours:
                img.putpixel((x, y), hex_rgb(colours[ch]) + (255,))
    if flop:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
        hx = 11 - hx
    return img, hx, hy


def embers(img, frames=6):
    """Hell Ember: sparks float up along the pointer's right side and fade,
    yellow → orange → blood (the canvas grows right/down only: same hotspot)."""
    from PIL import Image
    x0, y0, x1, y1 = img.getbbox() or (0, 0, img.width, img.height)
    canvas = (max(img.width, x1 + 4), max(img.height, y1 + 2))
    ramp = [(255, 236, 140), (255, 210, 63), (255, 138, 26), (217, 67, 27), (142, 16, 34), None]
    # (x, start row, phase): each spark climbs one pixel a frame
    sparks = [(x1 + 1, y1, 0), (x1 + 3, y1 - 1, 2), ((x0 + x1) // 2 + 2, y1 + 1, 4)]
    out = []
    for f in range(frames):
        c = Image.new("RGBA", canvas, (0, 0, 0, 0))
        c.paste(img, (0, 0), img)
        px = c.load()
        for x, y, phase in sparks:
            age = (f + phase) % frames
            col, yy = ramp[age], y - age
            if col and 0 <= x < canvas[0] and 0 <= yy < canvas[1] and px[x, yy][3] == 0:
                px[x, yy] = col + (255,)
        out.append(c)
    return out


def lava(img, palette, frames=6):
    """Hell Brimstone: the fill flows like lava, a bright band sliding down-right."""
    primary, secondary = hex_rgb(palette["primary"]), hex_rgb(palette["secondary"])
    hot = [(255, 236, 140), (255, 210, 63), (255, 138, 26), (232, 64, 28), (179, 20, 43), (232, 64, 28)]
    cool = [(232, 64, 28), (179, 20, 43), (110, 10, 24), (70, 6, 14), (110, 10, 24), (179, 20, 43)]
    out = []
    for f in range(frames):
        c = img.copy()
        px = c.load()
        for y in range(c.height):
            for x in range(c.width):
                r, g, b, a = px[x, y]
                if not a:
                    continue
                k = (x + y * 2 - f) % frames
                if (r, g, b) == primary:
                    px[x, y] = hot[k] + (a,)
                elif (r, g, b) == secondary:
                    px[x, y] = cool[k] + (a,)
        out.append(c)
    return out


def pixel_source():
    """The pixel-cursors archive, kept in the cache (checked against its SHA-256)."""
    import hashlib
    url, sha = PIXEL_SRC
    cached = CACHE / f"pixel-cursors-{sha[:16]}.tar.gz"
    if cached.is_file():
        data = cached.read_bytes()
        if hashlib.sha256(data).hexdigest() == sha:
            return data
    data = fetch(url, sha)
    CACHE.mkdir(parents=True, exist_ok=True)
    tmp = cached.with_suffix(".part")
    tmp.write_bytes(data)
    os.replace(tmp, cached)
    return data


def shade_forged_iron_hd(im12, default_pal, nominal, is_wait=False):
    """Preserve the exact 12x12 pixel-cursors silhouette while sculpting 8-tone hammered forged steel at 24/32/36/48px."""
    from PIL import Image
    p_rgb = hex_rgb(default_pal["primary"])
    s_rgb = hex_rgb(default_pal["secondary"])
    b_rgb = hex_rgb(default_pal["border"])

    OUTLINE   = (18, 9, 13, 255)
    IRON_DEEP = (40, 26, 32, 255)
    IRON_SH   = (68, 47, 55, 255)
    IRON_MID2 = (99, 73, 82, 255)
    IRON_MID1 = (130, 108, 117, 255)
    IRON_BASE = (164, 146, 153, 255)
    IRON_LT   = (196, 182, 188, 255)
    IRON_RIM  = (228, 218, 224, 255)
    WARM_RIM  = (132, 62, 42, 255)
    WARM_HI   = (196, 98, 52, 255)

    if nominal % 12 == 0:
        s = nominal // 12
        bw, bh = im12.width * s, im12.height * s
    else:
        bw = max(1, round(im12.width * nominal / 12))
        bh = max(1, round(im12.height * nominal / 12))

    up = im12.resize((bw, bh), Image.NEAREST).convert("RGBA")
    upx = up.load()
    role = [[0] * bw for _ in range(bh)]
    for y in range(bh):
        for x in range(bw):
            r, g, b, a = upx[x, y]
            if a == 0:
                role[y][x] = 0
            elif (r, g, b) == b_rgb:
                role[y][x] = 1
            elif (r, g, b) == s_rgb:
                role[y][x] = 2
            else:
                role[y][x] = 3

    def get_role(x, y):
        return role[y][x] if (0 <= x < bw and 0 <= y < bh) else 0

    thin_border = [[False] * bw for _ in range(bh)]
    for y in range(bh):
        for x in range(bw):
            if role[y][x] == 1 and any(get_role(x + dx, y + dy) == 0 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))):
                thin_border[y][x] = True

    interior = [[(role[y][x] > 0 and not thin_border[y][x]) for x in range(bw)] for y in range(bh)]

    def is_int(x, y):
        return 0 <= x < bw and 0 <= y < bh and interior[y][x]

    out = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    opx = out.load()
    for y in range(bh):
        for x in range(bw):
            r0 = role[y][x]
            if r0 == 0:
                continue
            if thin_border[y][x]:
                opx[x, y] = OUTLINE
                continue
            tl_edge  = (not is_int(x - 1, y)) or (not is_int(x, y - 1))
            tl_edge2 = (not is_int(x - 2, y)) or (not is_int(x, y - 2))
            br_edge  = (not is_int(x + 1, y)) or (not is_int(x, y + 1))
            br_edge2 = (not is_int(x + 2, y)) or (not is_int(x, y + 2))
            bot_only = (not is_int(x, y + 1)) and is_int(x, y - 1)
            bot_mid  = bot_only and is_int(x - 1, y) and is_int(x + 1, y)
            facet = ((x * 2 + y * 3) // (3 if nominal <= 32 else 4)) % 3

            if r0 == 1:
                if tl_edge:
                    opx[x, y] = IRON_MID2
                elif bot_mid:
                    opx[x, y] = WARM_RIM
                else:
                    opx[x, y] = IRON_DEEP if facet != 0 else IRON_SH
            elif r0 == 2:
                if is_wait:
                    opx[x, y] = WARM_HI if (tl_edge or facet == 0) else WARM_RIM
                elif br_edge:
                    opx[x, y] = WARM_RIM if bot_mid else IRON_DEEP
                elif tl_edge:
                    opx[x, y] = IRON_MID1
                else:
                    opx[x, y] = IRON_SH if facet == 2 else IRON_MID2
            else:
                if tl_edge:
                    opx[x, y] = IRON_RIM
                elif tl_edge2 and nominal >= 32:
                    opx[x, y] = IRON_LT if facet != 2 else IRON_BASE
                elif br_edge:
                    opx[x, y] = IRON_MID2
                elif br_edge2 and nominal >= 36:
                    opx[x, y] = IRON_MID1
                else:
                    diag_t = (x + y) / max(1.0, bw + bh)
                    if diag_t < 0.42:
                        opx[x, y] = IRON_LT if facet == 0 else IRON_BASE
                    elif diag_t < 0.65:
                        opx[x, y] = IRON_BASE if facet != 2 else IRON_MID1
                    else:
                        opx[x, y] = IRON_MID1 if facet != 2 else IRON_MID2
    return out


def build_pixel(entry, accent=None, edge=None, light=None):
    from PIL import Image
    data = pixel_source()
    with tempfile.TemporaryDirectory(prefix="angelos-pixel-") as tmp:
        with tarfile.open(fileobj=io.BytesIO(data)) as tar:
            tar.extractall(tmp, members=list(safe_members(tar)), filter="data")
        src = next(Path(tmp).iterdir())
        cfg = tomllib.loads((src / "config.toml").read_text())
        default = cfg["themes"]["default"]
        palette = entry["palette"] or {"primary": light or "#fff4fb", "secondary": accent or "#ff77c8",
                                       "border": edge or "#2b1d33"}
        recolor = {hex_rgb(default[k]): hex_rgb(palette[k]) for k in ("primary", "secondary", "border")}
        out = Path(tmp) / "theme"
        (out / "cursors").mkdir(parents=True)
        scales = (2, 3, 4)
        for name, spec in cfg["cursors"].items():
            asset = spec.get("asset", name)
            opts = asset if isinstance(asset, dict) else {"name": asset}
            hx, hy = int(spec.get("hot_x", 0)), int(spec.get("hot_y", 0))
            shape = (entry.get("shapes") or {}).get(opts["name"])
            if shape:
                img, hx, hy = hell_shape(shape, palette, opts.get("flop"))
            else:
                img = Image.open(src / "assets" / (opts["name"] + ".png")).convert("RGBA")
                if not entry.get("forged_hd"):
                    px = img.load()
                    for y in range(img.height):
                        for x in range(img.width):
                            r, g, b, a = px[x, y]
                            if a and (r, g, b) in recolor:
                                px[x, y] = recolor[(r, g, b)] + (a,)
                if opts.get("flop"):
                    img = img.transpose(Image.FLIP_LEFT_RIGHT)
            frames = [img]
            delay = 0
            delays = None
            if "frames" in opts:
                tile = img.width
                cut = [img.crop((0, i * tile, tile, (i + 1) * tile)) for i in range(img.height // tile)]
                frames = [cut[i] for i in opts["frames"]]
                delay = int(opts.get("delay", 200))
            if opts.get("rotate"):
                frames = [f.rotate(-int(opts["rotate"]), expand=True) for f in frames]
            if entry.get("glitter") and len(frames) == 1:
                frames = glitterize(frames[0], hex_rgb(palette["secondary"]), hex_rgb(palette["primary"]))
                delay = 110
            elif entry.get("fx") == "embers" and len(frames) == 1:
                frames = embers(frames[0])
                delay = 130
            elif entry.get("fx") == "lava":
                frames = [g for f in frames for g in lava(f, palette)] if len(frames) == 1 else frames
                delay = delay or 150
            elif entry.get("circle") and entry.get("fx") and len(frames) == 1 and (entry.get("variant") == "alive" or not entry.get("still", True)):
                # a circle's own: its animation in the frames, rarely (Alive), or always for the
                # one whose sign it is (Gluttony's dripping oil), a long still pause between
                rest = 900 if entry.get("variant") == "alive" else 2600
                pairs = fx_frames(entry["fx"], frames[0], hex_rgb(entry.get("fxColour", "#ffffff")), rest, hex_rgb(palette["primary"]))
                frames, delays = [f for f, _ in pairs], [d for _, d in pairs]
            if entry.get("frostRim"):
                frames = [frost_rim(f, hex_rgb(entry["frostRim"])) for f in frames]
            # the mood: closer, the tip takes her accent (Tip); closest, that and the animation (Alive)
            if entry.get("variant") in ("tip", "alive"):
                frames = [tip_accent(f, hx, hy, hex_rgb(entry["accent"])) for f in frames]
            images = []
            for nominal in (24, 32, 36, 48):
                for i, f in enumerate(frames):
                    if nominal % 12 == 0:
                        s = nominal // 12
                        bw, bh = f.width * s, f.height * s
                        xh, yh = hx * s + s // 2, hy * s + s // 2
                    else:
                        # 32px nominal size between 24 and 36
                        bw = max(1, round(f.width * nominal / 12))
                        bh = max(1, round(f.height * nominal / 12))
                        xh = min(bw - 1, max(0, round((hx + 0.5) * nominal / 12)))
                        yh = min(bh - 1, max(0, round((hy + 0.5) * nominal / 12)))
                    if entry.get("forged_hd"):
                        big = shade_forged_iron_hd(f, default, nominal, is_wait=(name in ("wait", "progress", "half-busy", "watch")))
                    else:
                        big = f.resize((bw, bh), Image.NEAREST)
                    images.append((nominal, big.width, big.height, xh, yh, delays[i] if delays else delay, big.tobytes()))
            (out / "cursors" / name).write_bytes(xcursor_bytes(images))
            for alias in list(spec.get("aliases", [])) + EXTRA_ALIASES.get(name, []):
                link = out / "cursors" / alias
                if NAME_RE.fullmatch(alias) and not link.exists():
                    link.symlink_to(name)
        (out / "index.theme").write_text(f"[Icon Theme]\nName={entry['name']}\nComment={entry['about']}\n")
        place(out, entry["theme"])


# ---------- the themes' own (assets/cursors, baked by art/cursors) ----------
SKIN_ALIASES = {
    "default": "left_ptr arrow top_left_arrow right_ptr center_ptr left-arrow right-arrow up-arrow up_arrow sb_up_arrow x-cursor X_cursor wayland-cursor",
    "pointer": "hand hand1 hand2 pointing_hand e29285e634086352946a0e7090d73106 9d800788f1b08800ae810202380a0822",
    "text": "xterm ibeam",
    "vertical-text": "",
    "wait": "watch",
    "progress": "left_ptr_watch half-busy progress-fallback 00000000000000020006000e7e9ffc3f 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599",
    "grab": "openhand",
    "grabbing": "closedhand dnd-none dnd-move 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f fcf21c00b30f7e3f83fe0dfd12e71cff",
    "crosshair": "cell plus cross cross_reverse diamond_cross tcross dotbox target pencil color-picker",
    "move": "all-scroll all-resize fleur size_all size-all",
    "ew-resize": "col-resize e-resize w-resize left_side right_side h_double_arrow sb_h_double_arrow split_h size_hor size-hor "
                 "028006030e0e7ebffc7f7070c0600140 14fef782d02440884392942c11205230",
    "ns-resize": "row-resize n-resize s-resize top_side bottom_side v_double_arrow sb_v_double_arrow double_arrow split_v size_ver size-ver "
                 "00008160000006810000408080010102 2870a09082c103050810ffdffffe0204",
    "nwse-resize": "nw-resize se-resize top_left_corner bottom_right_corner ul_angle lr_angle bd_double_arrow size_fdiag size-fdiag c7088f0f3e6c8088236ef8e1e3e70000",
    "nesw-resize": "ne-resize sw-resize top_right_corner bottom_left_corner ur_angle ll_angle fd_double_arrow size_bdiag size-bdiag fcf1c3c7cd4491d801f1e1c78f100000",
    "not-allowed": "no-drop dnd-no-drop crossed_circle forbidden circle pirate 03b6e0fcb3499374a867c041f52298f0",
    "help": "question_arrow whats_this left_ptr_help dnd-ask d9ce0ab605698f320427677b458ad60b 5c6cd98b3f3ebcb1f9c7f1c204630408",
    "copy": "dnd-copy alias link dnd-link 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8 "
            "3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f a2a266d0498c3104214a47bd64ab0fc8",
    "context-menu": "",
    "zoom-in": "zoom_in",
    "zoom-out": "zoom_out",
}


def bundled_index():
    return json.loads((BUNDLED / "cursors.json").read_text())


def bundled_mark(skin):
    """Changes with the pictures and with what this file makes of them: an old copy is built again."""
    h = hashlib.sha256(json.dumps([bundled_index()[skin], SKIN_ALIASES]).encode())
    for f in sorted((BUNDLED / skin).glob("*.png")):
        h.update(f.read_bytes())
    return h.hexdigest()[:16]


def installed_mark(theme):
    """(mark, accent) of an installed set of ours"""
    try:
        text = (ICONS / theme / "index.theme").read_text()
    except OSError:
        return "", ""
    got = dict(re.findall(r"(?m)^X-MephistoOS-(Build|Accent)=(.*)$", text))
    return got.get("Build", ""), got.get("Accent", "")


def visible_accent(accent):
    """A wallpaper's colour may be nearly black: light enough here to be found on a dark window."""
    rgb = hex_rgb(accent)[:3]
    lum = (.299 * rgb[0] + .587 * rgb[1] + .114 * rgb[2]) / 255
    k = max(0.0, (.45 - lum) / max(1e-6, 1 - lum))
    return tuple(round(c + (255 - c) * k) for c in rgb)


def tinted(base, tint, accent):
    """The colour back into the places left for it: dark to the accent to white, by how light they are."""
    from PIL import Image, ImageChops
    light, share, _ = tint.split()
    r, g, b, a = base.split()
    out = []
    for c, full in zip((r, g, b), accent):
        ramp = [round(full * v / 158) if v < 158 else round(full + (255 - full) * (v - 158) / 97) for v in range(256)]
        out.append(ImageChops.add(c, ImageChops.multiply(light.point(ramp), share)))
    return Image.merge("RGBA", out + [a])


def bundled_sheet(art, size, accent):
    """A baked sheet, the wallpaper's colour put in where the set takes one."""
    from PIL import Image
    im = Image.open(BUNDLED / art / f"{size}.png").convert("RGBA")
    if bundled_index()[art]["tint"]:
        im = tinted(im, Image.open(BUNDLED / art / f"{size}-tint.png").convert("RGB"), visible_accent(accent))
    return im


def bundled_strip(art, mark, accent):
    """The settings' preview of a set of ours, straight from the sheet: seen before it is ever built."""
    from PIL import Image
    spec = bundled_index()[art]
    name = f"own-{art}-"
    out = CACHE / f"{name}{mark[:8]}{accent[1:] if spec['tint'] else ''}.png"
    if out.exists():
        return str(out)
    im = bundled_sheet(art, 36, accent)
    w = im.width // spec["columns"]
    shapes = ("default", "pointer", "text", "wait", "move", "grabbing", "not-allowed")
    strip = Image.new("RGBA", (w * len(shapes), w))
    for i, shape in enumerate(shapes):
        at = spec["cursors"][shape]["at"]
        x, y = at % spec["columns"] * w, at // spec["columns"] * w
        strip.paste(im.crop((x, y, x + w, y + w)), (i * w, 0))
    CACHE.mkdir(parents=True, exist_ok=True)
    for old in CACHE.glob(name + "[0-9a-f]*.png"):
        old.unlink()
    strip.save(out)
    return str(out)


def build_bundled(entry, accent=None, edge=None, light=None):
    skin = entry.get("art", entry["skin"])
    spec = bundled_index()[skin]
    accent = (accent or "#8fb8ff").lower()
    cols, sheets = spec["columns"], {}
    for size in spec["sizes"]:
        sheets[size] = bundled_sheet(skin, size, accent)
    with tempfile.TemporaryDirectory(prefix="mephisto-cursor-") as tmp:
        out = Path(tmp) / "theme"
        (out / "cursors").mkdir(parents=True)
        for name, cur in spec["cursors"].items():
            images = []
            for nominal, im in sorted(sheets.items()):
                w = im.width // cols
                hot = [min(w - 1, int(h * nominal / 24)) for h in cur["hot"]]
                for i in range(cur["at"], cur["at"] + cur["frames"]):
                    x, y = i % cols * w, i // cols * w
                    f = im.crop((x, y, x + w, y + w))
                    images.append((nominal, f.width, f.height, *hot, cur["ms"], f.tobytes()))
            (out / "cursors" / name).write_bytes(xcursor_bytes(images))
            for alias in SKIN_ALIASES[name].split():
                (out / "cursors" / alias).symlink_to(name)
        (out / "index.theme").write_text(f"[Icon Theme]\nName=MephistoOS {entry['name']}\nComment={entry['about']}\n"
                                         f"X-MephistoOS-Build={bundled_mark(skin)}\n" + (f"X-MephistoOS-Accent={accent}\n" if spec["tint"] else ""))
        place(out, entry["theme"])


# ---------- the circles' own (story/circles.json → cursor) ----------
def circle_entries():
    """A theme for every circle that describes one, and its two mood variations (hidden
    from the lists: Cursors picks them): the base, "-Tip" (its accent on the tip) and
    "-Alive" (its rare animation)."""
    try:
        circles = json.loads(CIRCLES.read_text())
    except (OSError, ValueError):
        return []
    out = []
    for cid, c in circles.items():
        spec = c.get("cursor") if isinstance(c, dict) else None
        if cid in ("_comment", "base") or not isinstance(spec, dict) or not spec.get("palette"):
            continue
        name = (c.get("name") or {}).get("en") or cid.capitalize()
        theme = "angelOS-Circle-" + cid.capitalize()
        about = (spec.get("about") or {}).get("en", "")
        base = {"id": "circle-" + cid, "theme": theme, "name": "Circle %s: %s" % (c.get("n", ""), name), "realm": "hell",
                "circle": cid, "about": about, "license": "GPL-3.0 (mikaeladev/pixel-cursors)", "build": "pixel",
                "palette": spec["palette"], "shapes": spec.get("shapes") or {}, "accent": tip_colour(spec, c, circles),
                "fx": spec.get("fx") or "", "fxColour": spec.get("fxColour") or spec.get("accent") or "#ffffff", "still": spec.get("still", True)}
        out.append(base)
        out.append(dict(base, id=base["id"] + "-tip", theme=theme + "-Tip", variant="tip", hidden=True))
        out.append(dict(base, id=base["id"] + "-alive", theme=theme + "-Alive", variant="alive", hidden=True))
    return out


def tip_colour(spec, circle, circles):
    """the mood's tip: the circle's accent — or, where it is too like the fill to be seen
    (Limbo's ash), its blood"""
    pal = dict((circles.get("base") or {}).get("palette") or {}, **(circle.get("palette") or {}))
    accent = spec.get("accent") or pal.get("accent", "#ffffff")
    fill = spec["palette"]["primary"]
    if sum(abs(a - b) for a, b in zip(hex_rgb(accent), hex_rgb(fill))) < 120:
        return pal.get("blood", "#6b2420")
    return accent


# the dark twin of every set of ours: Cursors.tone picks between them
CATALOG[:0] = [dict(e, id=e["id"] + "-dark", theme=e["theme"] + "-Dark", tone="dark", art=e["skin"] + "-dark")
               for e in CATALOG if e.get("skin")]


def catalog():
    return CATALOG + circle_entries()


def tip_accent(img, hx, hy, accent):
    """the mood "Tip": the pixels near the hotspot that aren't the outline, in the accent"""
    out = img.copy()
    px = out.load()
    border = None
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a and abs(x - hx) + abs(y - hy) <= 3:
                # the darkest colour near the tip is the outline: it stays
                lum = r * 3 + g * 6 + b
                if border is None or lum < border[0]:
                    border = (lum, (r, g, b))
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a and abs(x - hx) + abs(y - hy) <= 3 and (r, g, b) != border[1]:
                px[x, y] = accent + (a,)
    return out


def frost_rim(img, colour):
    """frost along the upper and left rim: outline pixels with nothing above or left of them"""
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            if px[x, y][3] and (y == 0 or not px[x, y - 1][3] or x == 0 or not px[x - 1, y][3]) and (x + y) % 2 == 0:
                px[x, y] = colour + (px[x, y][3],)
    return out


def body_pixels(img, fill):
    """the pixels of the fill colour (the palette's primary), top to bottom"""
    px = img.load()
    return [(x, y) for y in range(img.height) for x in range(img.width) if px[x, y][3] and px[x, y][:3] == fill]


def fx_frames(kind, img, colour, rest, fill_colour):
    """A circle's rare animation in the cursor's own frames: [(image, delay ms)], the first
    one held for `rest` (the still pointer). The canvas only grows right and down, so the
    hotspot stays where it is."""
    from PIL import Image
    x0, y0, x1, y1 = img.getbbox() or (0, 0, img.width, img.height)
    fill = body_pixels(img, fill_colour)

    def canvas(extra_w=0, extra_h=0):
        c = Image.new("RGBA", (img.width + extra_w, img.height + extra_h), (0, 0, 0, 0))
        c.paste(img, (0, 0), img)
        return c

    if kind == "drip":
        # an oil drop swells under the body, falls, and is gone
        bottom = [p for p in fill if p[1] >= y1 - 3] or fill
        sx, sy = max(bottom, key=lambda p: (p[1], -abs(p[0] - (x0 + x1) // 2))) if bottom else (x0, y1 - 1)
        while sy + 1 < img.height and img.getpixel((sx, sy + 1))[3]:
            sy += 1
        frames = [(canvas(0, 7), rest)]
        shine = tuple(min(255, int(v * 1.6) + 40) for v in colour)
        for k, ms in ((1, 220), (2, 220)):
            c = canvas(0, 7)
            for d in range(k):
                c.putpixel((sx, sy + 1 + d), colour + (255,))
            if k == 2:
                c.putpixel((sx, sy + 1), shine + (255,))
            frames.append((c, ms))
        for fall in range(1, 6):
            c = canvas(0, 7)
            y = sy + 2 + fall
            if y + 1 < c.height:
                c.putpixel((sx, y), shine + (255,))
                c.putpixel((sx, y + 1), colour + (255,))
            frames.append((c, 70))
        return frames
    if kind == "glint":
        # a light runs down the body along its diagonal
        line = sorted(fill, key=lambda p: (p[0] + p[1], p[1]))
        frames = [(canvas(), rest)]
        steps = sorted({p[0] + p[1] for p in line})
        for s in steps[::max(1, len(steps) // 6)]:
            c = canvas()
            for x, y in line:
                if x + y in (s, s + 1):
                    c.putpixel((x, y), colour + (255,))
            frames.append((c, 60))
        return frames
    if kind == "blink":
        # eyes open in the body, look, and close
        mid = (y0 + y1) // 2
        row = sorted(p for p in fill if p[1] == mid) or sorted(fill)
        eyes = [row[0], row[min(len(row) - 1, 2)]] if row else []
        frames = [(canvas(), rest)]
        for ms, on in ((90, "half"), (900, "open"), (90, "half")):
            c = canvas()
            for x, y in eyes:
                c.putpixel((x, y), colour + (255 if on == "open" else 140,))
            frames.append((c, ms))
        return frames
    if kind == "boil":
        # a bubble rises through the body and bursts
        col = sorted({p[0] for p in fill})
        cx = col[len(col) // 2] if col else x0
        path = sorted((p for p in fill if p[0] == cx), key=lambda p: -p[1])
        frames = [(canvas(), rest)]
        for x, y in path[::max(1, len(path) // 5)]:
            c = canvas()
            c.putpixel((x, y), colour + (255,))
            frames.append((c, 110))
        return frames
    if kind == "fog":
        # it thins into the fog for a moment: the fill goes half see-through, in a checker
        frames = [(canvas(), rest)]
        for k in (1, 2, 1):
            c = canvas()
            for x, y in fill:
                if (x + y) % 2 == 0 or k == 2:
                    r, g, b, a = c.getpixel((x, y))
                    c.putpixel((x, y), (r, g, b, 96 if k == 2 else 150))
            frames.append((c, 260))
        return frames
    if kind == "wisp":
        # a wisp of wind tugs at the pointer's tail, three sways
        tx, ty = x1, y1 - 1
        offs = [(0, 0), (1, -1), (2, -1), (1, 0), (2, 1), (1, 1)]
        frames = [(canvas(3, 2), rest)]
        for k in range(6):
            c = canvas(3, 2)
            for d in range(3):
                ox, oy = offs[(k + d) % len(offs)]
                x, y = tx + 1 + d, ty + oy
                if 0 <= x < c.width and 0 <= y < c.height and not c.getpixel((x, y))[3]:
                    c.putpixel((x, y), colour + (220 - d * 60,))
            frames.append((c, 120))
        return frames
    if kind == "embers":
        return [(canvas(4, 2), rest)] + [(f, 130) for f in embers(img)]
    return [(img, 0)]


# ---------- previews ----------
def preview(theme):
    from PIL import Image
    root = theme_dir(theme)
    if not root:
        raise Fail("theme not installed: " + theme)
    names = [("left_ptr", "default"), ("hand2", "pointer"), ("xterm", "text"), ("watch", "wait"), ("grabbing", "closedhand"), ("not-allowed", "crossed_circle")]
    tiles = []
    for pair in names:
        f = next((root / "cursors" / n for n in pair if (root / "cursors" / n).exists()), None)
        if not f:
            continue
        try:
            w, h, rgba = xcursor_first_image(f.resolve())
        except (Fail, OSError, struct.error):
            continue
        tiles.append(Image.frombytes("RGBA", (w, h), rgba))
    if not tiles:
        raise Fail("no previewable cursors")
    cell = 40
    strip = Image.new("RGBA", (cell * len(tiles), cell), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        t.thumbnail((cell, cell), Image.NEAREST)
        strip.alpha_composite(t, (i * cell + (cell - t.width) // 2, (cell - t.height) // 2))
    CACHE.mkdir(parents=True, exist_ok=True)
    out = CACHE / f"{theme}.png"
    strip.save(out)
    return str(out)


# ---------- where themes live ----------
def theme_dirs():
    found = {}
    for base in (Path("/usr/share/icons"), LEGACY_ICONS, ICONS):
        if base.is_dir():
            for d in base.iterdir():
                if d.name != "default" and (d / "cursors").is_dir():
                    found[d.name] = d
    return found


def theme_dir(theme):
    return theme_dirs().get(theme)


# ---------- apply everywhere ----------
def set_ini(path, pairs):
    text = path.read_text() if path.exists() else ""
    if "[Settings]" not in text:
        text = "[Settings]\n" + text
    for key, value in pairs.items():
        line = f"{key}={value}"
        if re.search(rf"(?m)^{re.escape(key)}\s*=", text):
            text = re.sub(rf"(?m)^{re.escape(key)}\s*=.*$", line, text)
        else:
            text = text.replace("[Settings]\n", f"[Settings]\n{line}\n", 1)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def niri_cursor(theme, size):
    """Update Umbriel's [input.cursor] in umbriel-desktop.toml transactionally."""
    repo = SHELL.parent
    sys.path.insert(0, str(repo / "adapter"))
    import toml_txn
    target = toml_txn.desktop_toml_path()
    if not target.exists():
        return
    old = target.read_text(encoding="utf-8")
    new = toml_txn.upsert_section_keys(old, "input.cursor", {"theme": str(theme), "size": int(size)})
    if new == old:
        return
    res = toml_txn.apply_config(target, new)
    if not res.get("ok"):
        raise Fail("umbriel config validate: " + str(res.get("error", ""))[-300:])


def run(argv):
    try:
        return subprocess.run(argv, capture_output=True, text=True, timeout=20).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def x11_root(theme, size):
    """X11's own default cursor (the root window's; Steam's top strip, Wine): Xwayland keeps the
    one it started with, so after a switch an X11 window that sets none of its own showed the old
    theme. libXcursor gives the theme's arrow, every window without a cursor inherits it at once
    (after frostpix's pc-kit, which did it with xsetroot)"""
    display = os.environ.get("DISPLAY")
    if not display:
        try:
            env = subprocess.run(["systemctl", "--user", "show-environment"], capture_output=True, text=True, timeout=5).stdout
            display = next((l[8:] for l in env.splitlines() if l.startswith("DISPLAY=")), "")
        except (OSError, subprocess.TimeoutExpired):
            display = ""
    if not display:
        return False
    try:
        x11 = ctypes.CDLL("libX11.so.6")
        xc = ctypes.CDLL("libXcursor.so.1")
    except OSError:
        return False
    vp, ul = ctypes.c_void_p, ctypes.c_ulong
    x11.XOpenDisplay.argtypes, x11.XOpenDisplay.restype = [ctypes.c_char_p], vp
    x11.XDefaultRootWindow.argtypes, x11.XDefaultRootWindow.restype = [vp], ul
    x11.XDefineCursor.argtypes = [vp, ul, ul]
    x11.XFreeCursor.argtypes = [vp, ul]
    x11.XFlush.argtypes = x11.XCloseDisplay.argtypes = [vp]
    xc.XcursorSetTheme.argtypes = [vp, ctypes.c_char_p]
    xc.XcursorSetDefaultSize.argtypes = [vp, ctypes.c_int]
    xc.XcursorLibraryLoadCursor.argtypes, xc.XcursorLibraryLoadCursor.restype = [vp, ctypes.c_char_p], ul
    d = x11.XOpenDisplay(display.encode())
    if not d:
        return False
    try:
        xc.XcursorSetTheme(d, theme.encode())
        xc.XcursorSetDefaultSize(d, int(size))
        cur = xc.XcursorLibraryLoadCursor(d, b"left_ptr")
        if not cur:
            return False
        x11.XDefineCursor(d, x11.XDefaultRootWindow(d), cur)
        x11.XFreeCursor(d, cur)
        x11.XFlush(d)
        return True
    finally:
        x11.XCloseDisplay(d)


def apply(theme, size, flatpak=True):
    if not NAME_RE.fullmatch(theme):
        raise Fail("bad theme name")
    if not theme_dir(theme):
        raise Fail("theme not installed: " + theme)
    size = max(16, min(96, int(size)))
    done = []
    legacy_link(theme)
    niri_cursor(theme, size)
    done.append("niri")
    for d in (LEGACY_ICONS / "default", ICONS / "default"):
        d.mkdir(parents=True, exist_ok=True)
        (d / "index.theme").write_text(f"[Icon Theme]\nName=Default\nComment=Default cursor (MephistoOS)\nInherits={theme}\n")
    done.append("x11")
    if x11_root(theme, size):
        done.append("x11-root")
    for g in ("gtk-3.0", "gtk-4.0"):
        set_ini(HOME / f".config/{g}/settings.ini", {"gtk-cursor-theme-name": theme, "gtk-cursor-theme-size": size})
    done.append("gtk")
    if shutil.which("gsettings"):
        run(["gsettings", "set", "org.gnome.desktop.interface", "cursor-theme", theme])
        run(["gsettings", "set", "org.gnome.desktop.interface", "cursor-size", str(size)])
        done.append("gsettings")
    xs = HOME / ".config/xsettingsd/xsettingsd.conf"
    if xs.exists():
        text = xs.read_text()
        for key, value in (("Gtk/CursorThemeName", f'"{theme}"'), ("Gtk/CursorThemeSize", str(size))):
            if re.search(rf"(?m)^{re.escape(key)}\s", text):
                text = re.sub(rf"(?m)^{re.escape(key)}\s.*$", f"{key} {value}", text)
            else:
                text = text.rstrip("\n") + f"\n{key} {value}\n"
        xs.write_text(text)
        run(["pkill", "-HUP", "-x", "xsettingsd"])
        done.append("xsettingsd")
    env = dict(os.environ, XCURSOR_THEME=theme, XCURSOR_SIZE=str(size))
    if shutil.which("systemctl"):
        run(["systemctl", "--user", "set-environment", f"XCURSOR_THEME={theme}", f"XCURSOR_SIZE={size}"])
        done.append("systemd")
    if shutil.which("dbus-update-activation-environment"):
        subprocess.run(["dbus-update-activation-environment", "XCURSOR_THEME", "XCURSOR_SIZE"], env=env,
                       capture_output=True, timeout=20)
        done.append("dbus")
    # the shell's own service reads the login's environment back from session.env (bin/mephisto,
    # scripts/session-env.py): without this a restart would bring the old cursor back to Qt
    senv = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "angelos/session.env"
    if senv.is_file():
        text = senv.read_text()
        for key, value in (("XCURSOR_THEME", theme), ("XCURSOR_SIZE", str(size))):
            line = f'{key}="{value}"'
            text = re.sub(rf"(?m)^{key}=.*$", line, text) if re.search(rf"(?m)^{key}=", text) else text.rstrip("\n") + "\n" + line + "\n"
        senv.write_text(text)
        done.append("session.env")
    if flatpak and shutil.which("flatpak"):
        # read-only access to ~/.local/share/icons only (where MephistoOS puts the themes)
        ok = run(["flatpak", "override", "--user", "--filesystem=xdg-data/icons:ro", "--nofilesystem=~/.icons",
                  f"--env=XCURSOR_THEME={theme}", f"--env=XCURSOR_SIZE={size}",
                  f"--env=XCURSOR_PATH={ICONS}:/run/host/user-share/icons:/run/host/share/icons:/usr/share/icons"])
        if ok:
            done.append("flatpak")
    return done


def status():
    out = {}
    sys.path.insert(0, str(SHELL.parent / "adapter"))
    import toml_txn
    target = toml_txn.desktop_toml_path()
    if target.is_file():
        try:
            cur = (tomllib.loads(target.read_text(encoding="utf-8")).get("input") or {}).get("cursor") or {}
            if cur.get("theme"):
                out["niri"] = [str(cur["theme"]), int(cur["size"]) if cur.get("size") is not None else None]
        except Exception:
            pass
    for g in ("gtk-3.0", "gtk-4.0"):
        p = HOME / f".config/{g}/settings.ini"
        if p.exists():
            m = re.search(r"(?m)^gtk-cursor-theme-name\s*=\s*(.*)$", p.read_text())
            out[g] = m.group(1).strip() if m else None
    idx = LEGACY_ICONS / "default/index.theme"
    if idx.exists():
        m = re.search(r"(?m)^Inherits\s*=\s*(.*)$", idx.read_text())
        out["x11"] = m.group(1).strip() if m else None
    if shutil.which("gsettings"):
        r = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", "cursor-theme"], capture_output=True, text=True)
        out["gsettings"] = r.stdout.strip().strip("'") or None
    return out


def listing(accent="#8fb8ff"):
    dirs = theme_dirs()
    own = bundled_index()
    items = []
    for e in catalog():
        item = {k: e[k] for k in ("id", "theme", "name", "about", "license")}
        item["realm"] = e.get("realm", "heaven")
        item["circle"] = e.get("circle", "")
        item["hidden"] = bool(e.get("hidden"))
        item["installed"] = e["theme"] in dirs
        item["skin"] = e.get("skin", "")
        if item["skin"]:
            art = e.get("art", e["skin"])
            item["tone"] = e.get("tone", "light")
            item["tint"] = own[art]["tint"]
            mark, item["accent"] = installed_mark(e["theme"])
            now = bundled_mark(art)
            item["stale"] = item["installed"] and mark != now
            try:
                item["preview"] = bundled_strip(art, now, accent)
            except (ImportError, OSError):
                item["preview"] = ""
            items.append(item)
            continue
        prev = CACHE / f"{e['theme']}.png"
        item["preview"] = str(prev) if prev.exists() else ""
        items.append(item)
    known = {e["theme"] for e in catalog()}
    other = sorted(n for n in dirs if n not in known)
    return {"catalog": items, "other": other, "status": status()}


def main():
    args = sys.argv[1:]
    try:
        cmd = args[0] if args else "list"
        if cmd == "list":
            accent = args[2] if len(args) > 2 and args[1] == "--accent" and HEX_RE.fullmatch(args[2]) else "#8fb8ff"
            print(json.dumps(listing(accent)))
        elif cmd == "install":
            entry = next((e for e in catalog() if e["id"] == args[1]), None)
            if not entry:
                raise Fail("unknown theme id")
            opts = {k: args[args.index("--" + k) + 1] for k in ("accent", "edge", "light") if "--" + k in args}
            if any(not HEX_RE.fullmatch(v) for v in opts.values()):
                raise Fail("colours must be #rrggbb")
            if entry.get("build") == "pixel":
                build_pixel(entry, **opts)
            elif entry.get("build") == "bundled":
                build_bundled(entry, **opts)
            else:
                install_archive(entry)
            try:
                if not entry.get("skin"):
                    preview(entry["theme"])
            except Exception:
                pass
            print(json.dumps({"ok": True, "theme": entry["theme"]}))
        elif cmd == "apply":
            done = apply(args[1], args[2], "--no-flatpak" not in args)
            print(json.dumps({"ok": True, "done": done}))
        elif cmd == "x11":
            # at the shell's start: the X11 server of this login has the theme niri wears
            now = status().get("niri") or []
            ok = bool(now and NAME_RE.fullmatch(now[0] or "") and x11_root(now[0], now[1] or 24))
            print(json.dumps({"ok": ok}))
        elif cmd == "preview":
            if not NAME_RE.fullmatch(args[1]):
                raise Fail("bad theme name")
            print(json.dumps({"ok": True, "preview": preview(args[1])}))
        else:
            raise Fail("unknown command")
    except (Fail, OSError, ValueError, IndexError, KeyError, tarfile.TarError, urllib.error.URLError) as error:
        print(json.dumps({"error": str(error)}))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
