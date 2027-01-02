#!/usr/bin/env python3
"""Pick perceptually balanced primary and secondary accents from a wallpaper in OKLCH.

  wallpaper-color.py IMAGE          {"accent": "#rrggbb", "accent2": "#rrggbb", "wall": [four colours]}
                                    (wall: Serpantinum's — the ground, then three bright ones, wall_tones)
  wallpaper-color.py IMAGE --bar    {"bar": 0.0…1.0}: how light the strip under a top bar is
                                    (the Golden Gate menu bar writes black on light, white on dark)
  wallpaper-color.py IMAGE --panes  {"panes": [three colours]}: Mosaic's widgets (pane_tones)
"""
import colorsys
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


def wall_tones(image: Image.Image) -> list[str]:
    """What the picture is made of: [ground, first, second, third].

    The ground is the hue most of the picture leans to, as grey as the picture is; the three are its
    brightest colours, apart from each other. A picture of one colour gets its neighbours for the
    missing ones, a grey one only greys."""
    thumb = image.copy()
    thumb.thumbnail((160, 160))
    quantized = thumb.quantize(colors=24)
    palette = quantized.getpalette() or []
    clusters = [(n, *rgb_to_oklch(*palette[i * 3 : i * 3 + 3])) for n, i in quantized.getcolors() or []]
    total = sum(c[0] for c in clusters) or 1
    tinted = [c for c in clusters if c[2] >= 0.012]
    chroma = sum(c[0] * c[2] for c in clusters) / total
    if not tinted or max(c[2] for c in tinted) < 0.03 or chroma < 0.006:
        return ["#747678", "#b4b8bc", "#9aa0a6", "#c8c8cc"]

    def family(hue: float) -> float:
        return sum(n * min(C, 0.08) * (1 - _hue_dist(H, hue) / 40) for n, _, C, H in tinted if _hue_dist(H, hue) < 40)

    ground_h = max((c[3] for c in tinted), key=family)
    tones: list[tuple[float, float]] = []
    ranked = sorted(
        (c for c in clusters if c[2] >= 0.03),
        key=lambda c: min(c[2], 0.16) * c[0] ** 0.4 * (1.0 if 0.25 <= c[1] <= 0.92 else 0.3),
        reverse=True,
    )
    for count, _, C, H in ranked:
        far = all(_hue_dist(H, h) >= 32 for h, _ in tones)
        if len(tones) < 3 and far and (not tones or (count >= total * 0.008 and C >= 0.04)):
            tones.append((H, C))
    first_h, first_c = tones[0]
    for shift in (32, -32, 64, -64):
        hue = (first_h + shift) % 360
        if len(tones) < 3 and all(_hue_dist(hue, h) >= 28 for h, _ in tones):
            tones.append((hue, first_c * 0.9))
    return [_to_hex(oklch_to_rgb(0.5, min(0.11, max(0.01, chroma * 1.3)), ground_h))] + [
        _to_hex(oklch_to_rgb(0.74, max(0.05, min(0.13, C)), H)) for H, C in tones
    ]


def pane_tones(image: Image.Image) -> list[str]:
    """The colours of Mosaic's widgets: [main, second, third], at half lightness.

    The liveliest colour leads, however small its spot is (a red light in a black wood). What the
    picture hasn't got isn't made up: the second is a cold grey then, the third a neighbour of the
    first. A picture with no colour at all gets a calm blue."""
    small = image.resize((96, 54), Image.Resampling.BOX)
    weight, rich = [0.0] * 36, [0.0] * 36
    for r, g, b in (small.getpixel((x, y)) for y in range(54) for x in range(96)):
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        chroma = s * v
        if chroma < 0.1:
            continue
        k = int(h * 36) % 36
        weight[k] += chroma * chroma
        rich[k] += chroma * chroma * s
    near = [weight[i] + 0.6 * (weight[(i + 1) % 36] + weight[i - 1]) for i in range(36)]

    def best(taken: list[int]) -> int | None:
        free = [i for i in range(36) if all(min(abs(i - t), 36 - abs(i - t)) >= 4 for t in taken)]
        top = max(free, key=lambda i: near[i])
        return top if near[top] > (near[taken[0]] * 0.04 if taken else 0.4) else None

    def tone(k: int) -> str:
        s = min(0.78, max(0.42, rich[k] / weight[k] if weight[k] else 0.45))
        return hsl((k + 0.5) / 36, s)

    def hsl(h: float, s: float) -> str:
        return _to_hex(tuple(round(c * 255) for c in colorsys.hls_to_rgb(h % 1, 0.5, s)))

    first = best([])
    if first is None:
        return [hsl(210 / 360, 0.38), hsl(215 / 360, 0.16), hsl(190 / 360, 0.34)]
    second = best([first])
    third = best([first, second]) if second is not None else None
    return [
        tone(first),
        tone(second) if second is not None else hsl(215 / 360, 0.17),
        tone(third) if third is not None else tone((first - 2) % 36),
    ]


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit("usage: wallpaper-color.py IMAGE [--bar | --panes]")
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
            if "--panes" in sys.argv[2:]:
                print(json.dumps({"panes": pane_tones(image)}))
                sys.exit(0)
            result: dict[str, object] = {**extract_palette(image), "wall": wall_tones(image)}
    except (OSError, IndexError, ValueError) as error:
        sys.exit("cannot read wallpaper: " + str(error))

    print(json.dumps(result))


if __name__ == "__main__":
    main()
