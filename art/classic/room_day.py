#!/usr/bin/env python3
"""The Classic room by day: settings_studio_bg.png (drawn in Aseprite, a night) with a day's colours,
the sky of its window and a sun instead of the moon. Makes settings_studio_bg_day.png beside it."""
from pathlib import Path

from PIL import Image

ART = Path(__file__).resolve().parents[2] / "shell/assets/classic"
ROOM = {"2e2438": "d9c6bd", "241c2d": "cdb7b1", "1b1523": "bda5a3", "382c42": "e4d4c8", "3a2f66": "f6e6b4", "3b2f61": "f6e6b4", "524585": "f6e6b4",
        "0e0a14": "3a2530", "1b0e0e": "66402f", "2d1814": "7c4f37", "45271b": "966342", "633c26": "b17b50", "855536": "cc9763", "a8744c": "e6ba84",
        "3b213a": "b46c84", "261428": "8f4f6b", "52304e": "d08a9b", "170c1a": "6d3a55", "6e4466": "e7adb3",
        "191333": "4a4a86", "261e4a": "6262a6", "635291": "8f7fc4", "9a87c7": "b9a8e0", "d4c6f2": "ece2fb",
        "781e30": "b23a4c", "47101f": "86283a", "b0364a": "d4566a", "e06374": "f08a94", "1b4536": "35785c", "2f6e50": "4b9a72", "102924": "275444", "52a372": "6fc08c", "8bd49c": "a8e6b2"}
SKY = {"191333": "79bfe6", "261e4a": "9dd4ee", "3a2f66": "c6e8f0", "524585": "b4dff2", "635291": "79bfe6", "9a87c7": "79bfe6", "d4c6f2": "79bfe6", "fff5cc": "79bfe6",
       "100c22": "4f8f5c", "f2c86b": "79bfe6", "cf9238": "79bfe6", "945a20": "79bfe6", "542d16": "79bfe6", "0e0a14": "4f8f5c"}
WINDOW, GLASS, PICTURE = (10, 14, 86, 88), (17, 16, 78, 82), (104, 24, 123, 43)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def main():
    im = Image.open(ART / "settings_studio_bg.png").convert("RGB")
    out, old = im.copy(), im.load()
    px = out.load()
    for y in range(im.height):
        for x in range(im.width):
            key = "%02x%02x%02x" % old[x, y]
            glass = any(a <= x < c and b <= y < d for a, b, c, d in (GLASS, PICTURE))
            new = SKY.get(key) if glass else None
            if glass and y > 58 and GLASS[0] <= x < GLASS[2]:      # the hills, the trees and the lights in them
                new = {"191333": "86bd84", "cf9238": "4f8f5c", "f2c86b": "4f8f5c"}.get(key, new)
            elif glass and x < GLASS[2] and key in ("100c22", "0e0a14"):     # the top of the sky
                new = "66b2de"
            elif x > 140 and key in ("3a2f66", "3b2f61", "524585"):          # books, not the light from the window
                new = "7d78bd"
            if new or key in ROOM:
                px[x, y] = rgb(new or ROOM[key])
    bars = {rgb(ROOM[k]) for k in ("633c26", "855536", "45271b", "2d1814", "a8744c", "3b213a", "261428", "52304e", "170c1a", "6e4466", "1b0e0e")}

    def disc(cx, cy, r, colour, every=1):
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r and px[x, y] not in bars and (x + y) % every == 0:
                    px[x, y] = rgb(colour)
    disc(34, 32, 11, "d9f0ee", 2)
    disc(34, 32, 7, "ffe9a0")
    disc(33, 31, 5, "fff8d6")
    for x0, y0, w in ((54, 24, 14), (57, 22, 8), (52, 40, 17), (56, 38, 9), (20, 44, 11)):      # clouds
        for x in range(x0, x0 + w):
            for y in (y0, y0 + 1):
                if px[x, y] not in bars:
                    px[x, y] = rgb("f4fafb")
    out.quantize(colors=len(out.getcolors(99999)), dither=0).save(ART / "settings_studio_bg_day.png", optimize=True)


if __name__ == "__main__":
    main()
