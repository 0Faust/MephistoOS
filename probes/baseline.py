#!/usr/bin/env python3
"""Read-only MephistoOS sampler. The frame probe opens one synthetic Wayland window."""
import argparse
import json
import math
import os
from pathlib import Path
import re
import statistics
import subprocess as sp
import time

PROC = Path("/proc")
HZ = os.sysconf("SC_CLK_TCK")


def processes():
    rows = {}
    for path in PROC.glob("[0-9]*"):
        try:
            if path.stat().st_uid != os.getuid():
                continue
            stat = (path / "stat").read_text().rsplit(") ", 1)[1].split()
            args = (path / "cmdline").read_bytes().replace(b"\0", b" ")
            name = (path / "comm").read_text().strip()
            rows[int(path.name)] = (name, int(stat[1]), int(stat[11]) + int(stat[12]),
                                    int(stat[19]), args)
        except (OSError, ValueError, IndexError):
            continue
    return rows


def snapshot(niri):
    rows = processes()
    selected = {pid for pid, (name, _, _, _, args) in rows.items()
                if pid == niri or (name in ("qs", "quickshell") and b"mephistoos" in args)}
    if niri not in rows or len(selected) < 2:
        raise RuntimeError("Процессы niri и Quickshell MephistoOS недоступны")
    # Only shell children: normal desktop applications can be children of niri.
    parents = selected - {niri}
    while parents:
        children = {p for p, row in rows.items() if row[1] in parents} - selected
        selected |= children
        parents = children
    result = {}
    for pid in selected:
        name, _, ticks, start, _ = rows[pid]
        try:
            mem = (PROC / str(pid) / "smaps_rollup").read_text()
        except (FileNotFoundError, ProcessLookupError):
            continue
        pss = int(re.search(r"^Pss:\s+(\d+)", mem, re.M)[1])
        result[(pid, start)] = (ticks, pss, name)
    return result


def quantiles(values):
    ordered = sorted(values)
    return {f"p{p}": ordered[math.ceil(p * len(values) / 100) - 1] for p in (50, 95, 99)}


def frames(dest, seconds, fps):
    # Wayland presentation timestamps come from the compositor's clock, not mpv's FPS estimate.
    trace = dest / "presentation.log"
    with trace.open("w") as f:
        r = sp.run(["mpv", "--no-config", "--no-audio", "--vo=gpu", "--gpu-context=wayland",
                    "--wayland-present=yes", "--video-sync=display-resample", f"--length={seconds}",
                    f"av://lavfi:testsrc2=size=480x270:rate={fps}"], stdout=sp.DEVNULL,
                   stderr=f, env=dict(os.environ, WAYLAND_DEBUG="client"), timeout=seconds + 20)
    pairs = []
    for match in re.finditer(r"wp_presentation_feedback[@#]\d+\.presented\(([^)]*)\)", trace.read_text(errors="replace")):
        hi, lo, ns, refresh = [int(v.strip(), 0) for v in match[1].split(",")[:4]]
        pairs.append((((hi << 32) + lo) * 10**9 + ns, refresh))
    if r.returncode or len(pairs) < 3:
        raise RuntimeError("Нет серии wp_presentation feedback, см. presentation.log")
    intervals = [(b-a, period) for (a, _), (b, period) in zip(pairs, pairs[1:]) if b > a]
    return {"interval_ms": quantiles([d/1e6 for d, _ in intervals]), "n": len(intervals),
            "missed_refresh_slots_estimate": sum(max(0, round(d/p)-1) for d,p in intervals if p)
            if all(p for _,p in intervals) else None}


def startup(dest, runtime, deadline):
    # Start before a natural login, e.g. in a TTY. Ignore compositors already running.
    seen = {(p, r[3]) for p,r in processes().items() if "niri" in r[0]}
    while time.monotonic() < deadline:
        for sock in runtime.glob("niri.*.sock"):
            match = re.search(r"\.(\d+)\.sock$", sock.name)
            if not match:
                continue
            pid = int(match[1])
            row = processes().get(pid)
            if not row or (pid, row[3]) in seen:
                continue
            try:
                reply = sp.run(["niri","msg","-j","layers"], env=dict(os.environ,NIRI_SOCKET=str(sock)),
                               capture_output=True,timeout=1)
                if reply.returncode == 0 and b'"mephistoos-bar"' in reply.stdout:
                    return {"pid":pid, "niri_to_mapped_bar_ms":
                            round(1000*(time.clock_gettime(time.CLOCK_BOOTTIME)-row[3]/HZ)), "poll_ms":50}
            except sp.TimeoutExpired:
                pass
        time.sleep(.05)
    raise RuntimeError("За время наблюдения новый сеанс с панелью не появился")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--startup",action="store_true")
    parser.add_argument("--seconds",type=int,default=300)
    parser.add_argument("--warmup",type=int,default=60)
    parser.add_argument("--fps",type=int,default=60)
    args = parser.parse_args()
    if args.seconds < 1 or args.warmup < 0 or args.fps < 1:
        parser.error("Недопустимая длительность или частота")
    os.umask(0o077)
    args.output.mkdir(parents=True,exist_ok=False)
    if args.startup:
        report = startup(args.output,Path(os.environ["XDG_RUNTIME_DIR"]),time.monotonic()+args.seconds)
    else:
        sp.run(["niri","msg","-j","version"],check=True)
        sock = Path(os.environ["NIRI_SOCKET"])
        pid = int(sock.name.rsplit(".",2)[1])
        report = {"outputs":json.loads(sp.check_output(["niri","msg","-j","outputs"])),
                  "version":sp.check_output(["niri","msg","version"],text=True).strip(),
                  "warmup_s":args.warmup,"idle_s":args.seconds,"stimulus_fps":args.fps}
        time.sleep(args.warmup)
        prev = snapshot(pid)
        start = time.monotonic()
        since = time.time()
        last = start
        rows = []
        with (args.output/"idle.jsonl").open("w") as f:
            while last-start < args.seconds:
                time.sleep(min(1,max(.01,args.seconds-(last-start))))
                try:
                    current = snapshot(pid)
                except RuntimeError as e:
                    report["session_lost"] = {"elapsed_s":time.monotonic()-start,"error":str(e)}
                    break
                now = time.monotonic()
                delta = sum(v[0]-prev[k][0] for k,v in current.items() if k in prev)
                row = {"t":now-start,"cpu_pct_one_core":100*delta/HZ/(now-last),
                       "pss_kib":sum(v[1] for v in current.values()),
                       "processes":[[k[0],v[2]] for k,v in current.items()]}
                print(json.dumps(row),file=f,flush=True)
                rows.append(row)
                prev,last = current,now
        if rows:
            report.update(idle_pss_median_kib=statistics.median(r["pss_kib"] for r in rows),
                          idle_cpu_mean_pct=statistics.mean(r["cpu_pct_one_core"] for r in rows))
        report["idle_samples"] = len(rows)
        (args.output/"summary.json").write_text(json.dumps(report,indent=2))
        try:
            report["frames"] = frames(args.output,20,args.fps)
        except (OSError,RuntimeError,sp.TimeoutExpired) as e:
            report["frames_error"] = str(e)
        crashes = sp.run(["journalctl","--no-pager","--since",f"@{int(since)}","-o","json",
                          "MESSAGE_ID=fc2e22bc6ee647b6b90729ab34a250b1",
                          f"COREDUMP_UID={os.getuid()}"],capture_output=True,text=True)
        report["visible_session_coredumps"] = [event.get("COREDUMP_COMM") for line in crashes.stdout.splitlines()
            if line.startswith("{") and (event:=json.loads(line)).get("COREDUMP_COMM") in
            ("niri","angel-niri","qs","quickshell")] if crashes.returncode == 0 else None
    (args.output/"summary.json").write_text(json.dumps(report,indent=2)+"\n")
    print(args.output/"summary.json")


if __name__ == "__main__":
    main()
