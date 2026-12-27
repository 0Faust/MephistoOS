#!/usr/bin/env python3
"""Pick perceptually balanced primary and secondary accents from a wallpaper in OKLCH.

  wallpaper-color.py IMAGE          {"accent": "#rrggbb", "accent2": "#rrggbb"}
  wallpaper-color.py IMAGE --bar    {"bar": 0.0…1.0}: how light the strip under a top bar is
                                    (the Golden Gate menu bar writes black on light, white on dark)
"""
import json
import math
import sys

try:
    from PIL import Image, ImageOps
except ImportError:
    sys.exit("python-pillow is required to read wallpaper colours")

FALLBACK_ACCENT_H = 12.0
FALLBACK_COOL_H = 175.0


def _srgb_to_lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _lin_to_srgb(c: float) -> float:
    c = max(0.0, min(1.0, c))
    return 12.92 * c if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055


def rgb_to_oklch(r: int, g: int, b: int) -> tuple[float, float, float]:
    rl = _srgb_to_lin(r / 255.0)
    gl = _srgb_to_lin(g / 255.0)
    bl = _srgb_to_lin(b / 255.0)
    l_c = 0.4122214708 * rl + 0.5363325363 * gl + 0.0514459929 * bl
    m_c = 0.2119034982 * rl + 0.6806995451 * gl + 0.1073969566 * bl
    s_c = 0.0883024619 * rl + 0.2817188376 * gl + 0.6299787005 * bl
    l_ = math.copysign(abs(l_c) ** (1.0 / 3.0), l_c)
    m_ = math.copysign(abs(m_c) ** (1.0 / 3.0), m_c)
    s_ = math.copysign(abs(s_c) ** (1.0 / 3.0), s_c)
    L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_
    a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_
    b_ = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    C = math.hypot(a, b_)
    H = (math.degrees(math.atan2(b_, a)) + 360.0) % 360.0
    return L, C, H


def oklch_to_rgb(L: float, C: float, H: float) -> tuple[int, int, int]:
    rad = math.radians(H)
    a = C * math.cos(rad)
    b_ = C * math.sin(rad)
    l_ = L + 0.3963377774 * a + 0.2158037573 * b_
    m_ = L - 0.1055613458 * a - 0.0638541728 * b_
    s_ = L - 0.0894841775 * a - 1.2914855480 * b_
    l_c, m_c, s_c = l_ ** 3, m_ ** 3, s_ ** 3
    rl = +4.0767416621 * l_c - 3.3077115913 * m_c + 0.2309699292 * s_c
    gl = -1.2684380046 * l_c + 2.6097574011 * m_c - 0.3413193965 * s_c
    bl = -0.0041960863 * l_c - 0.7034186147 * m_c + 1.7076147010 * s_c
    return (
        round(_lin_to_srgb(rl) * 255),
        round(_lin_to_srgb(gl) * 255),
        round(_lin_to_srgb(bl) * 255),
    )


def _hue_dist(h1: float, h2: float) -> float:
    d = abs(h1 - h2) % 360.0
    return min(d, 360.0 - d)


def _to_hex(rgb: tuple[int, int, int]) -> str:
    return "#{:02x}{:02x}{:02x}".format(*rgb)


def extract_palette(image: Image.Image) -> dict[str, str]:
    thumb = image.copy()
    thumb.thumbnail((160, 160))
    quantized = thumb.quantize(colors=16)
    palette = quantized.getpalette() or []
    clusters: list[tuple[int, float, float, float]] = []
    for count, index in quantized.getcolors() or []:
        r, g, b = palette[index * 3 : index * 3 + 3]
        L, C, H = rgb_to_oklch(r, g, b)
        clusters.append((count, L, C, H))

    if not clusters:
        return {
            "accent": _to_hex(oklch_to_rgb(0.73, 0.095, FALLBACK_ACCENT_H)),
            "accent2": _to_hex(oklch_to_rgb(0.75, 0.085, FALLBACK_COOL_H)),
        }

    # Prefer colourful clusters that are neither near-black nor blown-out white
    colorful = [c for c in clusters if c[2] >= 0.035]
    if not colorful:
        # Monochrome / grey wallpaper: clean, restrained fallback
        return {
            "accent": _to_hex(oklch_to_rgb(0.73, 0.095, FALLBACK_ACCENT_H)),
            "accent2": _to_hex(oklch_to_rgb(0.75, 0.085, FALLBACK_COOL_H)),
        }

    def _primary_score(item: tuple[int, float, float, float]) -> float:
        count, L, C, _ = item
        l_weight = 1.0 if 0.22 <= L <= 0.86 else 0.28
        # Balance area (count^0.55) against capped chroma so tiny neon highlights
        # cannot overpower the wallpaper's actual dominant mood.
        return (min(C, 0.14) ** 0.85) * (count ** 0.55) * l_weight

    primary = max(colorful, key=_primary_score)
    _, p_L, p_C, p_H = primary
    accent_L = max(0.68, min(0.77, p_L if 0.58 <= p_L <= 0.77 else 0.73))
    accent_C = max(0.082, min(0.105, p_C * 0.72))

    # Secondary accent: only pick a distant hue if it genuinely covers >= 4% of the wallpaper;
    # otherwise stay harmonious with an analogous shift (+28° in OKLCH) instead of inventing
    # an unrelated complementary acid colour out of thin air.
    total_px = sum(c[0] for c in clusters) or 1
    min_secondary_px = total_px * 0.04
    distant = [
        c for c in colorful
        if _hue_dist(c[3], p_H) >= 50.0 and c[2] >= 0.045 and c[0] >= min_secondary_px
    ]
    if distant:
        secondary = max(
            distant,
            key=lambda item: (min(item[2], 0.13) ** 0.85) * (item[0] ** 0.55) * (1.0 if 0.22 <= item[1] <= 0.90 else 0.35),
        )
        s_H = secondary[3]
        s_C = max(0.072, min(0.095, secondary[2] * 0.68))
    else:
        s_H = (p_H + 28.0) % 360.0
        s_C = max(0.072, min(0.090, accent_C * 0.88))

    return {
        "accent": _to_hex(oklch_to_rgb(accent_L, accent_C, p_H)),
        "accent2": _to_hex(oklch_to_rgb(0.75, s_C, s_H)),
    }


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit("usage: wallpaper-color.py IMAGE [--bar]")
    try:
        with Image.open(sys.argv[1]) as source:
            source.seek(0)  # first frame of animated images
            image = ImageOps.exif_transpose(source).convert("RGB")
            if "--bar" in sys.argv[2:]:
                w, h = image.size
                strip = image.crop((0, 0, w, max(1, round(h * 0.03)))).resize((64, 4))
                lum = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in strip.getdata()]
                print(json.dumps({"bar": round(sum(lum) / len(lum) / 255, 3)}))
                sys.exit(0)
            result = extract_palette(image)
    except (OSError, IndexError, ValueError) as error:
        sys.exit("cannot read wallpaper: " + str(error))

    print(json.dumps(result))


if __name__ == "__main__":
    main()
