#!/usr/bin/env python3
"""The right half of the fastfetch "panels" style (scripts/fastfetch_style.py): the readings
in three framed boxes — System, Hardware (with the gear and its price, never left out) and
Live — each line padded to the same width so the right border is straight.

fastfetch prints the picture on the left (the emblem at three times the size) and runs this
as its command module for the boxes. The values come from fastfetch's own JSON output
(`fastfetch --format json`, with an empty config so the style's config doesn't recurse);
the few it doesn't give (processor temperature, video card load, ping, the gear) come from
sysfs, ping and scripts/gear.py.

  fastfetch_panels.py --colors-b64 BASE64 [--hell-b64 BASE64] --line N
      prints one line (0..LINES-1); fastfetch gives each line its own command module, so
      every one stays beside the picture. The first call of a run computes all the lines
      and caches them for a moment (the others read the cache, so fastfetch runs fastfetch
      once, not thirty times).
"""
import argparse
import base64
import fcntl
import glob
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
GEAR = HERE / "gear.py"
W = 38      # box width: the picture takes 38, the gaps 3 — the whole fits an 80-column terminal
K = 10      # the key column (icon, a space, the word)
V = W - 5 - K
LINES = 30  # every run prints this many lines: the picture beside it is centred on them
RESET = "\x1b[0m"
CLEAR = re.compile(r"\x1b\[[0-9;]*m")


def rgb(colour, default=(255, 255, 255)):
    h = str(colour or "").lstrip("#")
    if len(h) == 3:
        h = "".join(ch * 2 for ch in h)
    try:
        return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    except ValueError:
        return default


def fg(colour, bold=False):
    return "\x1b[%s38;2;%d;%d;%dm" % ("1;" if bold else "", *rgb(colour))


def sgr(colour, bold=False):
    return ("1;" if bold else "") + "38;2;%d;%d;%d" % rgb(colour)


def read(path):
    try:
        return Path(path).read_text(errors="replace").strip()
    except OSError:
        return ""


def dec(text):
    return base64.b64decode(text).decode() if text else ""


# ---- readings fastfetch's JSON doesn't carry (or carries as null here) ----

def dirs(pattern):
    return sorted(glob.glob(pattern))


def cpu_temp_sysfs():
    """the package temperature from hwmon; None when there is no sensor"""
    best = None
    for hw in dirs("/sys/class/hwmon/hwmon*"):
        name = read(hw + "/name").lower()
        if name not in ("coretemp", "k10temp", "zenpower", "cpu_thermal", "soc_thermal", "acpitz"):
            continue
        for t in dirs(hw + "/temp*_input"):
            try:
                val = int(read(t)) / 1000
            except ValueError:
                continue
            if not 0 < val < 125:
                continue
            label = read(t.replace("_input", "_label")).lower()
            rank = (0 if any(w in label for w in ("package", "tctl", "tdie")) else 1,
                    0 if name in ("coretemp", "k10temp", "zenpower") else 1)
            if best is None or rank < best[0]:
                best = (rank, val)
    return round(best[1]) if best else None


def nvidia_state():
    """(load %, temp C, used GiB, total GiB) from nvidia-smi; None if it can't answer"""
    if not shutil.which("nvidia-smi"):
        return None
    try:
        out = subprocess.run(["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total",
                              "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=2).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    for line in out.splitlines():
        parts = [p.strip() for p in line.split(",")]
        if len(parts) >= 4:
            try:
                load, temp, used, total = (float(p) for p in parts[:4])
                return round(load), round(temp), used / 1024, total / 1024
            except ValueError:
                continue
    return None


def amdgpu_state():
    """(load %, temp C, used GiB, total GiB) from amdgpu sysfs; None when there is none"""
    for dev in dirs("/sys/class/drm/card*/device"):
        busy = read(dev + "/gpu_busy_percent")
        used = read(dev + "/mem_info_vram_used")
        total = read(dev + "/mem_info_vram_total")
        if not busy and not total:
            continue
        temp = None
        for t in dirs(dev + "/hwmon/hwmon*/temp1_input"):
            try:
                v = int(read(t)) / 1000
                if 0 < v < 125:
                    temp = round(v)
            except ValueError:
                pass
        try:
            load = round(float(busy)) if busy else None
        except ValueError:
            load = None
        out = []
        for x in (load, temp):
            out.append(x)
        try:
            out += [int(used) / 2**30, int(total) / 2**30]
        except ValueError:
            out += [None, None]
        return tuple(out)
    return None


def ping_ms():
    if not shutil.which("ping"):
        return None
    try:
        out = subprocess.run(["ping", "-c", "1", "-W", "1", "-q", "1.1.1.1"], capture_output=True, text=True,
                             timeout=1.6).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    m = re.search(r"time[=<]\s*([0-9.]+)\s*ms", out)
    return float(m.group(1)) if m else None


# ---- fastfetch's own values ----

def fastfetch_json():
    ff = shutil.which("fastfetch")
    if not ff:
        return []
    fd, empty = tempfile.mkstemp(suffix=".json")
    try:
        os.write(fd, b"{}")
        os.close(fd)
        out = subprocess.run([ff, "--config", empty, "--format", "json", "--structure",
                              "title:os:kernel:wm:shell:terminal:packages:uptime:cpu:gpu:memory:display:disk:cpuusage:netio:localip"],
                             capture_output=True, text=True, timeout=8).stdout
        return json.loads(out or "[]")
    except (OSError, subprocess.SubprocessError, ValueError):
        return []
    finally:
        try:
            os.unlink(empty)
        except OSError:
            pass


def grab(data, typ):
    key = typ.lower()
    for item in data:
        if str(item.get("type", "")).lower() == key:
            res = item.get("result")
            if isinstance(res, list):
                return res
            return res if res is not None else None
    return None


def first_dict(res):
    if isinstance(res, dict):
        return res
    if isinstance(res, list):
        for x in res:
            if isinstance(x, dict):
                return x
    return None


def all_dicts(res):
    if isinstance(res, dict):
        return [res]
    if isinstance(res, list):
        return [x for x in res if isinstance(x, dict)]
    return []


def clean_cpu(raw):
    s = re.sub(r"\s*\((?:R|TM|tm|r)\)", "", raw or "")
    s = re.sub(r"^(\d+)(?:st|nd|rd|th)\s+Gen\s+", "", s, flags=re.IGNORECASE)
    s = re.sub(r"\s+(?:CPU\s+)?@.*$", "", s)
    s = re.sub(r"\s+with\s+Radeon.*$", "", s, flags=re.IGNORECASE)
    s = re.sub(r"\s+\d+-Core\s+Processor.*$|\s+Processor$|\s+CPU$", "", s, flags=re.IGNORECASE)
    return re.sub(r"\s+", " ", s).strip()


def clean_gpu(gpu):
    if not isinstance(gpu, dict):
        return None
    name = str(gpu.get("name") or "").strip()
    vendor = str(gpu.get("vendor") or "").strip()
    if not name:
        return None
    if vendor and vendor.lower().split()[0] not in name.lower():
        name = vendor.split()[0] + " " + name
    name = re.sub(r"\s+(?:Laptop GPU|Laptop|GPU)$", "", name)
    return name


def uptime_text(seconds):
    try:
        s = int(seconds)
    except (TypeError, ValueError):
        return "-"
    d, rest = divmod(s, 86400)
    h, rest = divmod(rest, 3600)
    m = rest // 60
    if d:
        return "%dd %dh %dm" % (d, h, m)
    if h:
        return "%dh %dm" % (h, m)
    return "%dm" % m


def gib(n):
    return n / 2**30


def rate(n):
    try:
        n = float(n)
    except (TypeError, ValueError):
        return "-"
    if n < 1024:
        return "%.0f B/s" % n
    if n < 1024 ** 2:
        return "%.1fK/s" % (n / 1024)
    return "%.1fM/s" % (n / 1024 ** 2)


def gear_line(lang, gold):
    word = "pcs" if lang == "en" else "шт."
    fmt = "{total} · {count} " + word
    try:
        out = subprocess.run([sys.executable, str(GEAR), "--total", "--zero", "--fmt", fmt, "--lang", lang],
                             capture_output=True, text=True, timeout=3).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        out = ""
    return out or "$0 · 0 " + word


# ---- the boxes ----

def fit(text, width):
    text = CLEAR.sub("", str(text))
    if len(text) > width:
        text = text[:width - 1] + "…"
    return text.ljust(width)


def pad_centre(text, width):
    if len(text) >= width:
        return fit(text, width)
    left = (width - len(text)) // 2
    return " " * left + text + " " * (width - len(text) - left)


def draw(colors, hell):
    accent, heading = colors.get("accent", "#ff6fb0"), colors.get("accent2", "#c9b6ff")
    gold, dim = colors.get("accent3", "#ffe066"), colors.get("dim", "#9c8fa8")
    text = colors.get("text") or "#ffffff"
    lang = colors.get("lang") or (hell or {}).get("lang") or "ru"
    if hell:
        pal = hell.get("palette") or {}
        accent = hell.get("keys") or accent
        heading = hell.get("title") or heading
        text = hell.get("title") or text
        dim = hell.get("dim") or dim
        gold = pal.get("y") or gold

    def tr(ru, en):
        return en if lang == "en" else ru

    data = fastfetch_json()
    title = first_dict(grab(data, "title")) or {}
    osr = first_dict(grab(data, "os")) or {}
    kernel = first_dict(grab(data, "kernel")) or {}
    wm = first_dict(grab(data, "wm")) or {}
    shell = first_dict(grab(data, "shell")) or {}
    term = first_dict(grab(data, "terminal")) or {}
    pkgs = first_dict(grab(data, "packages")) or {}
    up = first_dict(grab(data, "uptime")) or {}
    cpu = first_dict(grab(data, "cpu")) or {}
    gpus = all_dicts(grab(data, "gpu"))
    gpu = next((g for g in gpus if str(g.get("type", "")).lower() == "discrete"), gpus[0] if gpus else {})
    mem = first_dict(grab(data, "memory")) or {}
    disks = all_dicts(grab(data, "disk"))
    disk = next((d for d in disks if d.get("mountpoint") == "/"), disks[0] if disks else {})
    displays = all_dicts(grab(data, "display"))
    disp = next((d for d in displays if d.get("primary")), displays[0] if displays else {})
    usage = grab(data, "cpuusage")
    netio = all_dicts(grab(data, "netio"))

    user = str(title.get("userName") or os.environ.get("USER") or "")
    host = str(title.get("hostName") or os.uname().nodename.split(".")[0])

    # System
    os_name = str(osr.get("prettyName") or osr.get("name") or "-")
    kernel_name = str(kernel.get("release") or "-")
    wm_name = str(wm.get("prettyName") or wm.get("processName") or "-")
    shell_name = str(shell.get("prettyName") or shell.get("exeName") or "-")
    term_name = str(term.get("prettyName") or term.get("processName") or "-")
    pkgs_n = pkgs.get("all")
    pkgs_name = str(pkgs_n) if pkgs_n is not None else "-"
    uptime = uptime_text(up.get("uptime"))

    # Hardware
    cpu_name = clean_cpu(str(cpu.get("cpu") or "")) or "-"
    gpu_name = clean_gpu(gpu) or "-"
    mem_text = "-"
    if mem.get("total") and mem.get("used") is not None:
        try:
            total, used = gib(mem["total"]), gib(mem["used"])
            pct = round(used * 100 / total) if total else 0
            mem_text = "%.1f / %.1f GiB (%d%%)" % (used, total, pct)
        except (TypeError, ValueError, ZeroDivisionError):
            pass
    nv = nvidia_state()
    amd = amdgpu_state()
    gpu_busy = gpu_temp = vram_used = vram_total = None
    if nv:
        gpu_busy, gpu_temp, vram_used, vram_total = nv
    elif amd:
        gpu_busy, gpu_temp, vram_used, vram_total = amd
    ded = ((gpu.get("memory") or {}).get("dedicated") or {}) if isinstance(gpu, dict) else {}
    if vram_total is None and ded.get("total"):
        try:
            vram_total, vram_used = gib(ded["total"]), gib(ded.get("used") or 0)
        except (TypeError, ValueError):
            vram_total = None
    vram_text = "%.1f / %.1f GiB" % (vram_used, vram_total) if vram_total else "-"
    disp_text = "-"
    out_spec = (disp.get("output") or {}) if disp else {}
    if out_spec.get("width") and out_spec.get("height"):
        hz = out_spec.get("refreshRate")
        disp_text = "%sx%s" % (out_spec["width"], out_spec["height"])
        if hz:
            disp_text += " @ %d Hz" % round(float(hz))
    disk_text = "-"
    b = (disk.get("bytes") or {}) if disk else {}
    if b.get("total") and b.get("free") is not None:
        try:
            total = gib(b["total"])
            used = total - gib(b["free"])
            disk_text = "%.1f / %.1f GiB" % (used, total)
        except (TypeError, ValueError):
            pass
    gear_text = gear_line(lang, gold)

    # Live
    load_text = "-"
    if isinstance(usage, list) and usage:
        vals = [float(x) for x in usage if isinstance(x, (int, float))]
        if vals:
            load_text = "%d%%" % round(sum(vals) / len(vals))
    elif isinstance(usage, (int, float)):
        load_text = "%d%%" % round(float(usage))
    cpu_t = cpu.get("temperature")
    if cpu_t is None:
        cpu_t = cpu_temp_sysfs()
    cpu_live = load_text + (" · %d °C" % round(float(cpu_t)) if cpu_t is not None else "")
    gpu_live = ("%d%%" % gpu_busy if gpu_busy is not None else "-") + \
               (" · %d °C" % gpu_temp if gpu_temp is not None else "")
    net_text = "-"
    if netio:
        routed = [d for d in netio if d.get("defaultRoute")]
        pick = routed or netio
        rx = sum((d.get("rxBytes") or 0) for d in pick)
        tx = sum((d.get("txBytes") or 0) for d in pick)
        net_text = "↓ %s · ↑ %s" % (rate(rx), rate(tx))
    ms = ping_ms()
    ping_text = "%.2f ms" % ms if ms is not None else "-"

    # ---- drawing ----
    def line_top(title_word):
        t = title_word
        dashes = max(0, W - 5 - len(t))
        return fg(accent) + "╭─ " + RESET + fg(heading, True) + t + RESET + fg(accent) + " " + "─" * dashes + "╮" + RESET

    def line_bottom():
        return fg(accent) + "╰" + "─" * (W - 2) + "╯" + RESET

    def line_row(icon, key, value, value_colour=None):
        cell = icon + " " + key
        cell = cell[:K].ljust(K)
        val = fit(value, V)
        vc = value_colour or text
        return fg(accent) + "│" + RESET + " " + fg(accent) + cell + RESET + " " + fg(vc, value_colour is not None) + val + RESET + " " + fg(accent) + "│" + RESET

    def box(title_word, rows):
        return [line_top(title_word)] + rows + [line_bottom()]

    # header
    if hell:
        what = ("%s %s" % (hell.get("circleWord", "Circle"), hell.get("roman", ""))).strip()
        if hell.get("name"):
            what += " · " + str(hell.get("name"))
        head = ("⛧ " + what) if what else "⛧ MephistoOS"
        mark, rest = "⛧", head[1:]
    else:
        mark, rest = "✦", " %s on %s" % (user, host)
    shown = mark + rest
    left = max(0, (W - 4 - len(shown)) // 2)
    right = max(0, W - 4 - len(shown) - left)
    header = [
        fg(accent) + "╭" + "─" * (W - 2) + "╮" + RESET,
        fg(accent) + "│" + RESET + " " + " " * left + fg(accent, True) + mark + RESET + fg(heading, True) + rest + RESET + " " * right + " " + fg(accent) + "│" + RESET,
        line_bottom(),
    ]

    system = box(tr("Система", "System"), [
        line_row("⌂", "os", os_name),
        line_row("⚙", "kernel", kernel_name),
        line_row("▣", "wm", wm_name),
        line_row("❯", "shell", shell_name),
        line_row("▭", "term", term_name),
        line_row("◆", "pkgs", pkgs_name),
        line_row("◷", "uptime", uptime),
    ])
    hardware = box(tr("Железо", "Hardware"), [
        line_row("✧", "cpu", cpu_name),
        line_row("▤", "gpu", gpu_name),
        line_row("▦", "ram", mem_text),
        line_row("▥", "vram", vram_text),
        line_row("◍", "display", disp_text),
        line_row("◉", "disk", disk_text),
        line_row("✦", tr("сетап", "gear"), gear_text, gold),
    ])
    live = box(tr("Сейчас", "Live"), [
        line_row("▲", "cpu load", cpu_live),
        line_row("✧", "gpu load", gpu_live),
        line_row("⇅", "net", net_text),
        line_row("◎", "ping", ping_text),
    ])

    # a no-break space, not a plain one: fastfetch drops whitespace-only module output
    blank = "\u00a0"
    out = header + [blank] + system + [blank] + hardware + [blank] + live
    # every variant is exactly LINES tall: a blank line if a future edit changes that
    out = out[:LINES] + [blank] * max(0, LINES - len(out))
    return out


CACHE_TTL = 2.0     # seconds a computed screen is reused by the next lines of the same run


def cache_path(colors, hell):
    key = hashlib.sha1(json.dumps([colors, hell], sort_keys=True, ensure_ascii=False).encode()).hexdigest()[:12]
    return Path(tempfile.gettempdir()) / ("mephistoos-panels-%d-%s.json" % (os.getuid(), key))


def screen_lines(colors, hell):
    path = cache_path(colors, hell)
    lock_path = path.with_suffix(".lock")
    try:
        data = json.loads(path.read_text())
        if isinstance(data.get("lines"), list) and len(data["lines"]) == LINES and time.time() - float(data.get("t", 0)) < CACHE_TTL:
            return data["lines"]
    except (OSError, ValueError, TypeError):
        pass
    # Serialize parallel fastfetch command workers so only 1 process collects readings instead of 30
    lock_fh = None
    try:
        lock_fh = open(lock_path, "w")
        fcntl.flock(lock_fh.fileno(), fcntl.LOCK_EX)
        try:
            data = json.loads(path.read_text())
            if isinstance(data.get("lines"), list) and len(data["lines"]) == LINES and time.time() - float(data.get("t", 0)) < CACHE_TTL:
                return data["lines"]
        except (OSError, ValueError, TypeError):
            pass
        lines = draw(colors, hell)
        try:
            tmp = path.with_name(path.name + ".%d.tmp" % os.getpid())
            tmp.write_text(json.dumps({"t": time.time(), "lines": lines}, ensure_ascii=False))
            os.replace(tmp, path)
        except OSError:
            pass
        return lines
    finally:
        if lock_fh is not None:
            try:
                fcntl.flock(lock_fh.fileno(), fcntl.LOCK_UN)
                lock_fh.close()
            except OSError:
                pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--colors-b64", default="")
    ap.add_argument("--hell-b64", default="")
    ap.add_argument("--colors", default="")
    ap.add_argument("--hell", default="")
    ap.add_argument("--line", type=int, default=-1)
    a = ap.parse_args()
    try:
        colors = json.loads(dec(a.colors_b64) if a.colors_b64 else (a.colors or "{}"))
        hell = json.loads(dec(a.hell_b64) if a.hell_b64 else (a.hell or "{}")) or None
    except ValueError:
        colors, hell = {}, None
    try:
        lines = screen_lines(colors, hell)
    except Exception:
        lines = ["\u00a0"] * LINES
    if a.line >= 0:
        sys.stdout.write((lines[a.line] if a.line < LINES else "\u00a0") + "\n")
    else:
        sys.stdout.write("\n".join(lines) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
