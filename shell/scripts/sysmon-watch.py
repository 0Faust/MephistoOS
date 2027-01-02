#!/usr/bin/env python3
"""Unified lightweight monitor for SysmonWidget (replaces 3 separate Python processes).

usage: sysmon-watch.py [--procs] [--interval 5]

Emits newline-delimited JSON events:
  {"t": "intel", "v": {"intel": bool, "count": int, "load": float}}
  {"t": "gpu",   "v": [load_pct, temp_c, vram_used_mib, vram_total_mib]}
  {"t": "procs", "v": [{"name": str, "cpu": float}, ...]}
"""
from __future__ import annotations

import ctypes
import glob
import importlib.util
import json
import os
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent


def die_with_parent() -> None:
    try:
        ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGTERM)
    except (OSError, AttributeError):
        pass


def load_mod(name: str, filename: str):
    path = HERE / filename
    spec = importlib.util.spec_from_file_location(name, path)
    if not spec or not spec.loader:
        return None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def find_nvidia_pm() -> str:
    for d in sorted(glob.glob("/sys/bus/pci/drivers/nvidia/0000:*")):
        pm = os.path.join(d, "power/runtime_status")
        if not os.access(pm, os.R_OK):
            continue
        try:
            ctl = Path(d, "power/control").read_text().strip()
            boot = Path(d, "boot_vga").read_text().strip()
        except OSError:
            ctl, boot = "", ""
        if ctl == "auto" and boot != "1":
            return pm
        return ""
    return ""


def read_gpu_once(has_nvsmi: bool, nv_pm: str, state: dict) -> list[float] | None:
    if has_nvsmi:
        q = "--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total"
        if nv_pm:
            try:
                st = Path(nv_pm).read_text().strip()
            except OSError:
                st = ""
            if st != "active":
                return [0.0, -1.0, 0.0, float(state.get("nv_total", 0))]
        try:
            r = subprocess.run(
                ["nvidia-smi", q, "--format=csv,noheader,nounits", "-i", "0"],
                capture_output=True, text=True, timeout=3.0,
            )
            parts = [float(x.strip()) for x in r.stdout.strip().split(",")]
            if len(parts) >= 4:
                state["nv_total"] = parts[3]
                return parts[:4]
        except Exception:
            return None
        return None

    # AMD sysfs fallback
    best = None
    best_total = -1
    for card in sorted(glob.glob("/sys/class/drm/card[0-9]*/device")):
        busy_p = os.path.join(card, "gpu_busy_percent")
        if not os.access(busy_p, os.R_OK):
            continue
        try:
            load = float(Path(busy_p).read_text().strip())
            used = int(Path(card, "mem_info_vram_used").read_text().strip()) // 1048576
            total = int(Path(card, "mem_info_vram_total").read_text().strip()) // 1048576
            temp = -1.0
            for hw in glob.glob(os.path.join(card, "hwmon/hwmon*/temp1_input")):
                try:
                    temp = int(Path(hw).read_text().strip()) / 1000.0
                    break
                except OSError:
                    pass
            if total > best_total:
                best_total = total
                best = [load, temp, float(used), float(total)]
        except (OSError, ValueError):
            continue
    return best


def read_sys_meta() -> dict:
    freq_ghz = 0.0
    # the fastest core: each has a speed of its own, and the first one often sleeps while others work
    for p in glob.glob("/sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq"):
        try:
            freq_ghz = max(freq_ghz, round(int(Path(p).read_text()) / 1_000_000.0, 1))
        except (OSError, ValueError):
            continue
    disk_pct = -1
    try:
        st = os.statvfs("/")
        if st.f_blocks > 0:
            used = st.f_blocks - st.f_bavail
            disk_pct = int(round(used / st.f_blocks * 100.0))
    except OSError:
        pass
    uptime_s = 0
    try:
        uptime_s = int(float(Path("/proc/uptime").read_text().split()[0]))
    except (OSError, ValueError, IndexError):
        pass
    return {"freq_ghz": freq_ghz, "disk_pct": disk_pct, "uptime_s": uptime_s}


def read_procs_snap(page_kb: float) -> tuple[float, dict[int, tuple[str, int, float]]]:
    t = time.monotonic()
    out: dict[int, tuple[str, int, float]] = {}
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            with open(f"/proc/{pid}/stat", "rb") as fh:
                raw = fh.read().decode("ascii", "replace")
            rp = raw.rfind(")")
            name = raw[raw.find("(") + 1:rp]
            fields = raw[rp + 2:].split()
            ticks = int(fields[11]) + int(fields[12])
            rss_mb = int(fields[21]) * page_kb / 1024.0
            out[int(pid)] = (name, ticks, rss_mb)
        except (OSError, ValueError, IndexError):
            continue
    return t, out


def main(argv: list[str]) -> int:
    die_with_parent()
    want_procs = "--procs" in argv
    interval = 5.0
    if "--interval" in argv:
        i = argv.index("--interval")
        if i + 1 < len(argv):
            try:
                interval = max(2.0, float(argv[i + 1]))
            except ValueError:
                pass

    intel_mod = load_mod("mephistoos_gpu_intel", "gpu-intel-read.py")
    has_nvsmi = shutil.which("nvidia-smi") is not None
    nv_pm = find_nvidia_pm() if has_nvsmi else ""
    gpu_state: dict = {}

    hz = os.sysconf("SC_CLK_TCK") if hasattr(os, "sysconf") else 100
    page_kb = (os.sysconf("SC_PAGE_SIZE") if hasattr(os, "sysconf") else 4096) / 1024.0
    ncpu = os.cpu_count() or 1
    prev_t, prev_p = read_procs_snap(page_kb) if want_procs else (0.0, {})

    tick = 0
    while True:
        print(json.dumps({"t": "sys", "v": read_sys_meta()}), flush=True)

        if intel_mod is not None:
            try:
                print(json.dumps({"t": "intel", "v": intel_mod.read_sample()}), flush=True)
            except Exception:
                pass

        # Spawn nvidia-smi every 2nd tick (10s) to halve GPU-query subprocess overhead
        if tick % 2 == 0 or not has_nvsmi:
            gpu = read_gpu_once(has_nvsmi, nv_pm, gpu_state)
            if gpu is not None:
                print(json.dumps({"t": "gpu", "v": gpu}), flush=True)
        tick += 1

        time.sleep(interval)

        if want_procs:
            cur_t, cur_p = read_procs_snap(page_kb)
            dt = max(0.1, cur_t - prev_t)
            spent: dict[str, int] = {}
            mem_by_name: dict[str, float] = {}
            lead_pid: dict[str, tuple[float, int]] = {}
            for pid, (name, ticks, rss_mb) in cur_p.items():
                mem_by_name[name] = mem_by_name.get(name, 0.0) + rss_mb
                if name not in lead_pid or rss_mb > lead_pid[name][0]:
                    lead_pid[name] = (rss_mb, pid)
                before = prev_p.get(pid)
                if before is None:
                    continue
                d = ticks - before[1]
                if d > 0:
                    spent[name] = spent.get(name, 0) + d
            ranked_cpu = sorted(
                ((min(100.0, (d / hz) / dt * 100.0 / ncpu), name) for name, d in spent.items()),
                reverse=True,
            )
            top_cpu = [
                {
                    "name": n,
                    "cpu": round(p, 1),
                    "ram_mb": int(round(mem_by_name.get(n, 0.0))),
                    "pid": lead_pid.get(n, (0.0, 0))[1],
                }
                for p, n in ranked_cpu[:5]
                if p >= 0.1
            ]
            ranked_ram = sorted(
                ((mb, name) for name, mb in mem_by_name.items() if mb >= 10.0),
                reverse=True,
            )
            top_ram = [
                {
                    "name": n,
                    "cpu": round(min(100.0, (spent.get(n, 0) / hz) / dt * 100.0 / ncpu), 1),
                    "ram_mb": int(round(mb)),
                    "pid": lead_pid.get(n, (0.0, 0))[1],
                }
                for mb, n in ranked_ram[:5]
            ]
            print(json.dumps({"t": "procs", "v": top_cpu, "by_ram": top_ram}), flush=True)
            prev_t, prev_p = cur_t, cur_p


if __name__ == "__main__":
    try:
        raise SystemExit(main(sys.argv[1:]))
    except (KeyboardInterrupt, BrokenPipeError):
        pass
