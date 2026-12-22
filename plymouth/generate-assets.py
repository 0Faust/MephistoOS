#!/usr/bin/env python3
"""Generate crisp pixel-art PNG assets for the MephistoOS Plymouth boot theme."""
from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent / "mephistoos"


def make_logo() -> None:
    # 32x32 pixel-art MephistoOS diamond/star sigil upscaled 4x -> 128x128 (nearest)
    grid = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = grid.load()
    assert px is not None

    bg_dark = (22, 13, 17, 255)
    rim_gold = (224, 178, 122, 255)
    crimson = (214, 69, 80, 255)
    ember = (255, 214, 96, 255)
    edge = (72, 42, 50, 255)

    cx, cy = 15.5, 15.5
    for y in range(32):
        for x in range(32):
            dx = abs(x - cx)
            dy = abs(y - cy)
            manh = dx + dy
            if manh <= 13.5:
                px[x, y] = bg_dark
            if 12.5 <= manh <= 14.0:
                px[x, y] = edge
            if 11.2 <= manh < 12.5:
                px[x, y] = rim_gold
            # 4-point pixel star inside
            if (dx <= 1.6 and dy <= 8.5) or (dy <= 1.6 and dx <= 8.5) or (dx + dy <= 5.2):
                px[x, y] = crimson
            if (dx <= 0.6 and dy <= 5.5) or (dy <= 0.6 and dx <= 5.5) or (dx + dy <= 2.4):
                px[x, y] = ember

    logo = grid.resize((128, 128), Image.Resampling.NEAREST)
    logo.save(OUT / "logo.png")


def make_bars() -> None:
    bg = Image.new("RGBA", (260, 14), (16, 10, 13, 255))
    d = ImageDraw.Draw(bg)
    d.rectangle([0, 0, 259, 13], outline=(78, 46, 54, 255), width=2)
    d.rectangle([2, 2, 257, 11], outline=(28, 16, 21, 255), width=2)
    bg.save(OUT / "bar_bg.png")

    fill = Image.new("RGBA", (252, 6), (214, 69, 80, 255))
    fd = ImageDraw.Draw(fill)
    # Subtle pixel highlight strip on top + ember tip
    fd.rectangle([0, 0, 251, 1], fill=(238, 112, 118, 255))
    fd.rectangle([246, 0, 251, 5], fill=(255, 214, 96, 255))
    fill.save(OUT / "bar_fill.png")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    make_logo()
    make_bars()
    print(f"Generated Plymouth pixel assets in {OUT}")


if __name__ == "__main__":
    main()
