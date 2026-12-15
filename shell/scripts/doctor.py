#!/usr/bin/env python3
"""angelos doctor — fast health & performance diagnostics for the MephistoOS fork.

usage:
  angelos doctor           concise colored health report
  angelos doctor --full    also run static QML/cycle checks on the repo
  angelos doctor --json    machine-readable JSON output
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
CONFIG_DIR = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (HOME / ".config/mephistoos"))
LIVE_DIR = CONFIG_DIR
REPO_ROOT = Path(__file__).resolve().parents[2]
UNIT = os.environ.get("MEPHISTO_UNIT", "mephistoos.service")
SETTINGS = CONFIG_DIR / "settings.json"


def run(cmd: list[str], timeout: float = 5.0) -> tuple[int, str]:
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return r.returncode, (r.stdout + r.stderr).strip()
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 127, str(exc)


def check_qs() -> dict:
    rc, out = run(["ps", "-eo", "pid,ppid,pcpu,rss,etime,comm"])
    if rc != 0:
        return {"ok": False, "level": "fail", "detail": "ps unavailable"}
    qs_row = None
    rows = []
    for line in out.splitlines()[1:]:
        parts = line.split(None, 5)
        if len(parts) < 6:
            continue
        pid, ppid, pcpu, rss, etime, comm = int(parts[0]), int(parts[1]), float(parts[2]), int(parts[3]), parts[4], parts[5]
        rows.append((pid, ppid, pcpu, rss, etime, comm))
        if comm in ("qs", "quickshell") and ppid != 1 and qs_row is None:
            qs_row = (pid, ppid, pcpu, rss, etime, comm)
    if not qs_row:
        return {"ok": False, "level": "fail", "detail": "qs process not running"}
    qpid = qs_row[0]
    children = [r for r in rows if r[1] == qpid]
    qs_mb = qs_row[3] / 1024.0
    child_mb = sum(r[3] for r in children) / 1024.0
    py_count = sum(1 for r in children if r[5].startswith("python"))
    level = "warn" if qs_mb > 1100 or py_count > 12 else "ok"
    return {
        "ok": True,
        "level": level,
        "pid": qpid,
        "uptime": qs_row[4],
        "rss_mb": round(qs_mb, 1),
        "children": len(children),
        "python_children": py_count,
        "children_rss_mb": round(child_mb, 1),
        "detail": f"PID {qpid} · up {qs_row[4]} · {qs_mb:.0f} MB RSS · {len(children)} helpers ({py_count} py, {child_mb:.0f} MB)",
    }


def check_power() -> dict:
    rc, prof = run(["powerprofilesctl", "get"])
    prof = prof.strip() if rc == 0 else "unknown"
    mhz = None
    freq_path = Path("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq")
    try:
        mhz = int(freq_path.read_text().strip()) // 1000
    except OSError:
        pass
    level = "warn" if prof == "power-saver" else "ok"
    extra = f" · {mhz} MHz" if mhz is not None else ""
    note = " (throttled!)" if prof == "power-saver" else ""
    return {"ok": level == "ok", "level": level, "profile": prof, "mhz": mhz, "detail": f"{prof}{extra}{note}"}


def check_niri() -> dict:
    if not shutil.which("niri"):
        return {"ok": False, "level": "warn", "detail": "niri not in PATH"}
    rc, out = run(["niri", "validate"])
    if rc == 0:
        return {"ok": True, "level": "ok", "detail": "config valid"}
    first = out.splitlines()[0] if out else "validation failed"
    return {"ok": False, "level": "fail", "detail": first[:120]}


def check_services() -> dict:
    sys_svcs = ["NetworkManager.service", "bluetooth.service"]
    usr_svcs = ["pipewire.service"]
    states = {}
    bad = []
    for s in sys_svcs:
        rc, out = run(["systemctl", "is-active", s])
        st = out.strip() or "inactive"
        states[s] = st
        if rc != 0:
            bad.append(f"{s}={st}")
    for s in usr_svcs:
        rc, out = run(["systemctl", "--user", "is-active", s])
        st = out.strip() or "inactive"
        states[s] = st
        if rc != 0:
            bad.append(f"{s}={st}")
    shell_rc, _ = run(["pgrep", "-u", str(os.getuid()), "-f", "qs -p"])
    states["shell"] = "active" if shell_rc == 0 else "inactive"
    if shell_rc != 0:
        bad.append("shell=inactive")
    if bad:
        return {"ok": False, "level": "warn", "states": states, "detail": "inactive: " + ", ".join(bad)}
    return {"ok": True, "level": "ok", "states": states, "detail": "NM, Bluetooth, PipeWire, shell active"}


def check_settings() -> dict:
    if not SETTINGS.is_file():
        return {"ok": False, "level": "warn", "detail": "settings.json missing"}
    try:
        d = json.loads(SETTINGS.read_text())
    except Exception as exc:
        return {"ok": False, "level": "fail", "detail": f"invalid JSON: {exc}"}
    skin = d.get("settingsUi", {}).get("skin", "classic")
    live_w = d.get("wallpaper", {}).get("live", False)
    widgets = len(d.get("desktop", {}).get("widgets", []))
    return {
        "ok": True,
        "level": "ok",
        "skin": skin,
        "live_wallpaper": live_w,
        "widgets": widgets,
        "detail": f"valid JSON · skin={skin} · widgets={widgets} · liveWall={'on' if live_w else 'off'}",
    }


def check_journal() -> dict:
    rc, out = run(["journalctl", "--user", "-u", UNIT, "--since", "10 minutes ago", "--no-pager"])
    if rc != 0:
        return {"ok": True, "level": "ok", "errors": 0, "detail": "journalctl unavailable"}
    errs = [
        line for line in out.splitlines()
        if ("ERROR" in line or "TypeError" in line or "ReferenceError" in line or "Binding loop" in line)
        and "PolkitAgent" not in line
    ]
    if errs:
        return {"ok": False, "level": "warn", "errors": len(errs), "sample": errs[-1][:140], "detail": f"{len(errs)} QML error(s) in last 10m"}
    return {"ok": True, "level": "ok", "errors": 0, "detail": "0 QML errors in last 10m"}


def check_repo() -> dict:
    if not (REPO_ROOT / ".git").exists():
        return {"ok": True, "level": "ok", "detail": "no local git repo"}
    rc, branch = run(["git", "-C", str(REPO_ROOT), "rev-parse", "--abbrev-ref", "HEAD"])
    _, dirty = run(["git", "-C", str(REPO_ROOT), "status", "--porcelain"])
    n_dirty = len([l for l in dirty.splitlines() if l.strip()])
    level = "warn" if n_dirty > 0 else "ok"
    return {
        "ok": True,
        "level": level,
        "branch": branch.strip() if rc == 0 else "?",
        "dirty": n_dirty,
        "detail": f"branch {branch.strip()} · {n_dirty} uncommitted change(s)" if n_dirty else f"branch {branch.strip()} · clean",
    }


def check_full_static() -> dict:
    script = REPO_ROOT / "shell/tests/qml-singleton-cycles.py"
    if not script.is_file():
        return {"ok": True, "level": "ok", "detail": "cycle checker not found"}
    rc, out = run(["python3", str(script), str(REPO_ROOT / "shell")], timeout=15.0)
    if rc == 0:
        return {"ok": True, "level": "ok", "detail": out.splitlines()[-1] if out else "0 singleton cycles"}
    return {"ok": False, "level": "fail", "detail": out.splitlines()[0][:140] if out else "cycle check failed"}


def main() -> int:
    args = set(sys.argv[1:])
    as_json = "--json" in args
    full = "--full" in args

    checks = [
        ("shell", check_qs()),
        ("power", check_power()),
        ("niri", check_niri()),
        ("services", check_services()),
        ("settings", check_settings()),
        ("journal", check_journal()),
        ("repo", check_repo()),
    ]
    if full:
        checks.append(("qml-cycles", check_full_static()))

    if as_json:
        print(json.dumps({k: v for k, v in checks}, ensure_ascii=False, indent=2))
    else:
        tty = sys.stdout.isatty()
        marks = {
            "ok": "\033[32m✓\033[0m" if tty else "✓",
            "warn": "\033[33m!\033[0m" if tty else "!",
            "fail": "\033[31m✕\033[0m" if tty else "✕",
        }
        print("angelos doctor")
        for name, res in checks:
            m = marks.get(res.get("level", "ok"), "·")
            print(f"  {m} {name:<10} {res.get('detail', '')}")

    return 1 if any(r.get("level") == "fail" for _, r in checks) else 0


if __name__ == "__main__":
    sys.exit(main())
