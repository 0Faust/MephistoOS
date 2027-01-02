#!/usr/bin/env python3
"""Measure live MephistoOS (Umbriel + adapter + Quickshell) PSS RAM and idle CPU,
and compare directly against the MephistoOS baseline (mephistoos2).

Usage:
  python3 ~/MephistoOS/probes/mephisto_baseline.py --out ~/mephisto-bench --warmup 30 --duration 120
  python3 ~/MephistoOS/probes/mephisto_baseline.py --out ~/mephisto-bench-quick --warmup 2 --duration 15
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import statistics
import sys
import time


MEPHISTO_PSS_KIB = 1174458
MEPHISTO_CPU_PCT = 6.113


def find_mephisto_procs() -> dict[int, tuple[str, str]]:
    """Return {pid: (role, cmdline)} for live MephistoOS session processes."""
    found: dict[int, tuple[str, str]] = {}
    my_pid = os.getpid()
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        pid = int(entry.name)
        if pid == my_pid:
            continue
        try:
            cmd = (entry / "cmdline").read_bytes().replace(b"\x00", b" ").decode("utf-8", errors="ignore").strip()
        except OSError:
            continue
        if not cmd:
            continue
        if "umbriel" in cmd and "-c " in cmd and "mephistoos" in cmd:
            found[pid] = ("umbriel", cmd)
        elif "adapter/mephisto_adapter.py" in cmd:
            found[pid] = ("adapter", cmd)
        elif ("qs " in cmd or "quickshell" in cmd) and ("MephistoOS/shell" in cmd or "circle-root" in cmd):
            role = "circle" if "circle-root" in cmd else "quickshell"
            found[pid] = (role, cmd)
    return found


def read_pss_kib(pid: int) -> int:
    try:
        for line in Path(f"/proc/{pid}/smaps_rollup").read_text(encoding="utf-8").splitlines():
            if line.startswith("Pss:"):
                return int(line.split()[1])
    except (OSError, ValueError, ProcessLookupError):
        return 0
    return 0


def read_cpu_ticks(pid: int) -> int:
    try:
        parts = Path(f"/proc/{pid}/stat").read_text(encoding="utf-8").rsplit(")", 1)[1].split()
        return int(parts[11]) + int(parts[12])
    except (OSError, ValueError, IndexError, ProcessLookupError):
        return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True, help="Directory for summary.json")
    parser.add_argument("--warmup", type=float, default=10.0, help="Warmup seconds before sampling")
    parser.add_argument("--duration", type=float, default=60.0, help="Sampling duration in seconds")
    parser.add_argument("--interval", type=float, default=1.0, help="Sampling interval in seconds")
    args = parser.parse_args()

    procs = find_mephisto_procs()
    if not procs:
        print("Не найдены процессы живой сессии MephistoOS (umbriel / adapter / qs).", file=sys.stderr)
        return 1

    args.out.mkdir(parents=True, exist_ok=True)
    hz = os.sysconf(os.sysconf_names["SC_CLK_TCK"])

    if args.warmup > 0:
        print(f"Прогрев {args.warmup:.0f} с...", flush=True)
        time.sleep(args.warmup)

    pss_samples: list[int] = []
    role_pss: dict[str, list[int]] = {}
    t_start = time.monotonic()
    cpu_start = {pid: read_cpu_ticks(pid) for pid in procs}

    deadline = t_start + args.duration
    while time.monotonic() < deadline:
        live = find_mephisto_procs()
        total = 0
        per_role: dict[str, int] = {}
        for pid, (role, _cmd) in live.items():
            val = read_pss_kib(pid)
            total += val
            per_role[role] = per_role.get(role, 0) + val
        if total > 0:
            pss_samples.append(total)
            for role, val in per_role.items():
                role_pss.setdefault(role, []).append(val)
        time.sleep(args.interval)

    t_end = time.monotonic()
    elapsed = max(0.01, t_end - t_start)

    cpu_by_role: dict[str, float] = {}
    total_cpu = 0.0
    for pid, (role, _cmd) in procs.items():
        ticks = max(0, read_cpu_ticks(pid) - cpu_start.get(pid, 0))
        pct = (ticks / hz) / elapsed * 100.0
        cpu_by_role[role] = round(cpu_by_role.get(role, 0.0) + pct, 3)
        total_cpu += pct

    median_pss = int(statistics.median(pss_samples)) if pss_samples else 0
    role_medians = {r: int(statistics.median(v)) for r, v in role_pss.items() if v}

    summary = {
        "session": "MephistoOS (Umbriel ae24886b)",
        "samples": len(pss_samples),
        "duration_s": round(elapsed, 2),
        "pss_median_kib": median_pss,
        "pss_median_mib": round(median_pss / 1024.0, 1),
        "pss_by_role_kib": role_medians,
        "cpu_idle_pct": round(total_cpu, 3),
        "cpu_by_role_pct": cpu_by_role,
        "comparison_vs_mephistoos2": {
            "mephistoos2_pss_median_kib": MEPHISTO_PSS_KIB,
            "delta_pss_kib": median_pss - MEPHISTO_PSS_KIB,
            "delta_pss_pct": round((median_pss - MEPHISTO_PSS_KIB) / MEPHISTO_PSS_KIB * 100.0, 1),
            "mephistoos2_cpu_idle_pct": MEPHISTO_CPU_PCT,
            "delta_cpu_pct": round(total_cpu - MEPHISTO_CPU_PCT, 3),
        },
    }
    out_file = args.out / "summary.json"
    out_file.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"\nMephistoOS ({len(pss_samples)} отсчётов за {elapsed:.1f} с):")
    print(f"  PSS медиана : {median_pss} KiB ({median_pss / 1024:.1f} MiB)  [MephistoOS2: {MEPHISTO_PSS_KIB} KiB, разница {summary['comparison_vs_mephistoos2']['delta_pss_pct']:+.1f}%]")
    print(f"  По ролям    : { {k: f'{v/1024:.1f} MiB' for k, v in role_medians.items()} }")
    print(f"  CPU в простое: {total_cpu:.2f}% ядра  [MephistoOS2: {MEPHISTO_CPU_PCT:.2f}%, разница {total_cpu - MEPHISTO_CPU_PCT:+.2f}%]")
    print(f"  Отчёт       : {out_file}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
