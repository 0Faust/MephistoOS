#!/usr/bin/env python3
"""On-demand process, listening-port, and systemd-service lookup for MephistoOS Launcher."""
from __future__ import annotations

import json
import re
import subprocess
import sys


def list_procs(query: str) -> list[dict]:
    q = query.strip().lower()
    res = subprocess.run(
        ["ps", "-eo", "pid=,comm=,%cpu=,rss=,args=", "--sort=-rss"],
        capture_output=True,
        text=True,
        check=False,
    )
    out = []
    for line in res.stdout.splitlines():
        parts = line.strip().split(None, 4)
        if len(parts) < 4:
            continue
        pid, comm, cpu, rss = parts[0], parts[1], parts[2], parts[3]
        args = parts[4] if len(parts) > 4 else comm
        if q and q not in comm.lower() and q not in args.lower() and q != pid:
            continue
        try:
            mem_mb = round(int(rss) / 1024)
        except ValueError:
            mem_mb = 0
        out.append({
            "pid": int(pid),
            "name": comm,
            "cpu": cpu,
            "mem_mb": mem_mb,
            "cmd": args[:100],
        })
        if len(out) >= 10:
            break
    return out


def list_ports(query: str) -> list[dict]:
    q = query.strip().lower().lstrip(":")
    res = subprocess.run(
        ["ss", "-tulpnH"],
        capture_output=True,
        text=True,
        check=False,
    )
    out = []
    seen: set[tuple[str, str]] = set()
    for line in res.stdout.splitlines():
        cols = line.split()
        if len(cols) < 5:
            continue
        proto = cols[0]
        local = cols[4]
        port = local.rsplit(":", 1)[-1]
        proc_col = " ".join(cols[6:]) if len(cols) > 6 else ""
        m_name = re.search(r'"([^"]+)"', proc_col)
        m_pid = re.search(r"pid=(\d+)", proc_col)
        name = m_name.group(1) if m_name else "unknown"
        pid = int(m_pid.group(1)) if m_pid else 0
        if q and q not in port.lower() and q not in name.lower():
            continue
        key = (proto, port)
        if key in seen:
            continue
        seen.add(key)
        out.append({
            "proto": proto,
            "port": port,
            "local": local,
            "name": name,
            "pid": pid,
        })
        if len(out) >= 12:
            break
    return out


def list_services(query: str) -> list[dict]:
    q = query.strip().lower()
    out = []
    for scope, flag in (("user", ["--user"]), ("system", [])):
        res = subprocess.run(
            ["systemctl", *flag, "list-units", "--type=service", "--all", "--no-pager", "--no-legend", "--plain"],
            capture_output=True,
            text=True,
            check=False,
        )
        for line in res.stdout.splitlines():
            parts = line.split(None, 4)
            if len(parts) < 4:
                continue
            unit, _load, active, sub = parts[0], parts[1], parts[2], parts[3]
            desc = parts[4] if len(parts) > 4 else ""
            if q and q not in unit.lower() and q not in desc.lower():
                continue
            out.append({
                "unit": unit,
                "scope": scope,
                "active": active,
                "sub": sub,
                "desc": desc[:80],
            })
            if len(out) >= 12:
                return out
    return out


def main() -> int:
    if len(sys.argv) < 2:
        print("[]")
        return 0
    mode = sys.argv[1]
    query = " ".join(sys.argv[2:])
    if mode == "procs":
        data = list_procs(query)
    elif mode == "ports":
        data = list_ports(query)
    elif mode == "services":
        data = list_services(query)
    else:
        data = []
    print(json.dumps(data, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
