#!/usr/bin/env python3
"""Rich Indie Hi-Bit + Godot 4.8 Wet Pixels studio relight & cleanup pipeline."""

import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path
from PIL import Image, ImageEnhance

SKILL_SCRIPTS = Path("/home/faust/.gemini/config/skills/pixel/scripts")
STYLE_PATH = Path(__file__).resolve().parent / "style.json"
OUTLINE_RGB = (20, 16, 22)  # #141016


def clean_binary_alpha(img: Image.Image, alpha_thresh: int = 128) -> Image.Image:
    """De-halo semi-transparent edges and enforce strict binary alpha (0 or 255)."""
    rgba = img.convert("RGBA")
    w, h = rgba.size
    src = rgba.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dst = out.load()

    for y in range(h):
        for x in range(w):
            r, g, b, a = src[x, y]
            if a >= alpha_thresh:
                # De-matte semi-transparent edge pixels slightly toward crisp ink
                if a < 245:
                    f = a / 255.0
                    r = int(r * f + OUTLINE_RGB[0] * (1.0 - f))
                    g = int(g * f + OUTLINE_RGB[1] * (1.0 - f))
                    b = int(b * f + OUTLINE_RGB[2] * (1.0 - f))
                dst[x, y] = (r, g, b, 255)
            else:
                dst[x, y] = (0, 0, 0, 0)

    # Remove isolated 1px alpha dust (no 4-connected opaque neighbors)
    px = out.load()
    to_clear = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 255:
                neighbors = 0
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 255:
                        neighbors += 1
                if neighbors == 0:
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)
    return out


def build_plan(src_path: Path, size: tuple[int, int], preset: dict, light_shift_x: float = 0.0) -> dict:
    w, h = size
    diag = max(w, h)
    lights = []
    for idx, l in enumerate(preset["lights"]):
        lx = int(round((l["rel_at"][0] + (light_shift_x if idx == 0 else 0.0)) * w))
        ly = int(round(l["rel_at"][1] * h))
        lights.append({
            "name": l["name"],
            "at": [max(1, min(w - 1, lx)), max(1, min(h - 1, ly))],
            "height": float(l["height"]),
            "color": l["color"],
            "power": float(l["power"]),
            "range": round(diag * float(l["range_mul"]), 1),
            "glow": float(l.get("glow", 0.0)),
        })
    return {
        "size": [w, h],
        "horizon": max(1, h - 1),
        "hour": float(preset["hour"]),
        "bounce": float(preset["bounce"]),
        "wet": 0.0,
        "reflections": False,
        "shadows": False,
        "backdrop": {"color": "#141016", "material": "matte"},
        "ground": {"color": "#141016", "material": "matte"},
        "actors": [{
            "name": "actor",
            "source": str(src_path.resolve()),
            "pivot": [w // 2, h],
            "at": [w // 2, h],
            "material": preset["material"],
        }],
        "lights": lights,
    }


def render_godot_lit(clean_img: Image.Image, preset: dict, tmpdir: Path, tag: str, light_shift_x: float = 0.0) -> Image.Image:
    src_file = tmpdir / f"{tag}_src.png"
    plan_file = tmpdir / f"{tag}_plan.json"
    out_file = tmpdir / f"{tag}_lit.png"
    clean_img.save(src_file)
    plan = build_plan(src_file, clean_img.size, preset, light_shift_x=light_shift_x)
    plan_file.write_text(json.dumps(plan, indent=2))

    env = os.environ.copy()
    env["PYTHONPATH"] = f"{SKILL_SCRIPTS}:{env.get('PYTHONPATH', '')}".rstrip(":")
    cmd = [
        sys.executable, "-B", "-m", "wet_pixels", "stage",
        str(plan_file), "--view", "lit", "-o", str(out_file)
    ]
    res = subprocess.run(cmd, env=env, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"Godot stage failed for {tag}: {res.stderr or res.stdout}")
    return Image.open(out_file).convert("RGBA")


def postprocess_hibit(clean_orig: Image.Image, lit_img: Image.Image, preset: dict) -> Image.Image:
    """Mask Godot lit output to binary alpha, preserve crisp outline & luminous highlights, quantize to Hi-Bit."""
    w, h = clean_orig.size
    orig_px = clean_orig.load()
    lit_px = lit_img.load()
    blend = float(preset.get("blend_with_orig", 0.25))

    # 1. Blend lit + clean_orig (keeps vivid emissive details like glowing power red / lamp bulb / eyes)
    merged = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    m_px = merged.load()
    for y in range(h):
        for x in range(w):
            or_, og, ob, oa = orig_px[x, y]
            if oa == 0:
                continue
            lr, lg, lb, _ = lit_px[x, y]
            # Boost vivid/bright emissive pixels slightly toward original saturation so neon/lamp glow pops
            orig_lum = 0.299 * or_ + 0.587 * og + 0.114 * ob
            orig_sat = max(or_, og, ob) - min(or_, og, ob)
            local_blend = min(0.55, blend + (0.22 if (orig_lum > 185 or orig_sat > 110) else 0.0))
            r = int(round(lr * (1.0 - local_blend) + or_ * local_blend))
            g = int(round(lg * (1.0 - local_blend) + og * local_blend))
            b = int(round(lb * (1.0 - local_blend) + ob * local_blend))
            m_px[x, y] = (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)), 255)

    # 2. Gentle studio contrast & warmth lift on opaque pixels
    rgb_only = merged.convert("RGB")
    rgb_only = ImageEnhance.Contrast(rgb_only).enhance(1.08)
    rgb_only = ImageEnhance.Color(rgb_only).enhance(1.10)

    # 3. Clean MEDIANCUT quantization (no noisy dithering) over opaque pixels only
    max_colors = int(preset.get("max_colors", 32))
    quant = rgb_only.quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    q_px = quant.load()

    # 4. Re-apply strict binary alpha & crisp dark #141016 outer ink for dark boundary pixels
    final = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    f_px = final.load()
    for y in range(h):
        for x in range(w):
            if orig_px[x, y][3] == 0:
                continue
            r, g, b = q_px[x, y]
            # Check if boundary pixel with dark original ink -> snap to crisp #141016 outline
            is_edge = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if nx < 0 or nx >= w or ny < 0 or ny >= h or orig_px[nx, ny][3] == 0:
                    is_edge = True
                    break
            or_, og, ob, _ = orig_px[x, y]
            if is_edge and (0.299 * or_ + 0.587 * og + 0.114 * ob) < 58:
                f_px[x, y] = (*OUTLINE_RGB, 255)
            else:
                f_px[x, y] = (r, g, b, 255)
    return final


def process_single(src: Path, dst: Path, preset: dict, tmpdir: Path, frames: int = 1, sweep: float = 0.0) -> dict:
    im = Image.open(src).convert("RGBA")
    if frames <= 1:
        clean = clean_binary_alpha(im)
        lit = render_godot_lit(clean, preset, tmpdir, dst.stem, light_shift_x=sweep)
        out = postprocess_hibit(clean, lit, preset)
    else:
        fw = im.width // frames
        fh = im.height
        out = Image.new("RGBA", (fw * frames, fh), (0, 0, 0, 0))
        for i in range(frames):
            cell = im.crop((i * fw, 0, (i + 1) * fw, fh))
            clean = clean_binary_alpha(cell)
            shift = (i - (frames - 1) / 2.0) * sweep
            lit = render_godot_lit(clean, preset, tmpdir, f"{dst.stem}_f{i}", light_shift_x=shift)
            res = postprocess_hibit(clean, lit, preset)
            out.paste(res, (i * fw, 0))

    dst.parent.mkdir(parents=True, exist_ok=True)
    out.save(dst)
    px = list(out.get_flattened_data()) if hasattr(out, "get_flattened_data") else list(out.getdata())
    semi = sum(1 for r, g, b, a in px if 0 < a < 255)
    cols = len(set((r, g, b) for r, g, b, a in px if a > 0))
    return {"file": str(dst), "size": f"{out.width}x{out.height}", "colors": cols, "semi_alpha": semi}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("src", type=Path)
    parser.add_argument("dst", type=Path)
    parser.add_argument("--preset", required=True)
    parser.add_argument("--frames", type=int, default=1)
    parser.add_argument("--sweep", type=float, default=0.0)
    args = parser.parse_args()

    style = json.loads(STYLE_PATH.read_text())
    preset = style["presets"][args.preset]
    with tempfile.TemporaryDirectory(prefix="wp_relight_") as td:
        info = process_single(args.src, args.dst, preset, Path(td), frames=args.frames, sweep=args.sweep)
    print(json.dumps(info))


if __name__ == "__main__":
    main()
