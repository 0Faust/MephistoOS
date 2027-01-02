#!/usr/bin/env python3
"""MephistoOS doctor — fast health & performance diagnostics.

usage:
  doctor.py           concise colored health report
  doctor.py --fix     attempt safe auto-fixes (adapter, shell, runtime config)
  doctor.py --full    also run static checks and the QML compile check
  doctor.py --json    machine-readable JSON output
"""
from __future__ import annotations

import json
import os
import shutil
import stat
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
CONFIG_DIR = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (HOME / ".config/mephistoos"))
STATE_DIR = Path(os.environ.get("MEPHISTO_STATE_DIR") or (HOME / ".local/state/mephistoos"))
LIVE_DIR = CONFIG_DIR
REPO_ROOT = Path(__file__).resolve().parents[2]
SETTINGS = CONFIG_DIR / "settings.json"
SHELL_LOG = STATE_DIR / "shell.log"
RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
ADAPTER_SOCKET = Path(os.environ.get("MEPHISTO_ADAPTER_SOCKET")
                      or (RUNTIME_DIR / "mephistoos-adapter" / "control.sock"))
ADAPTER_STATE = ADAPTER_SOCKET.parent / "state.json"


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
        if comm in ("qs", "quickshell") and qs_row is None:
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


def check_umbriel() -> dict:
    rc, out = run(["pgrep", "-u", str(os.getuid()), "-f", "umbriel"])
    running = rc == 0 and bool(out.strip())
    if not running:
        return {"ok": False, "level": "fail", "detail": "Umbriel compositor not running"}
    toml = RUNTIME_DIR / "mephistoos-umbriel.toml"
    if not toml.is_file():
        toml = CONFIG_DIR / "umbriel-desktop.toml"
    umbriel = shutil.which("umbriel")
    if not umbriel:
        for candidate in sorted(HOME.glob("umbriel-*/build/umbriel"), reverse=True):
            if candidate.is_file() and os.access(candidate, os.X_OK):
                umbriel = str(candidate)
                break
    if not toml.is_file():
        return {"ok": True, "level": "warn", "detail": "running · config toml not found"}
    if not umbriel:
        return {"ok": True, "level": "warn", "detail": f"running · umbriel CLI not in PATH (checked {toml})"}
    rc, out = run([umbriel, "config", "validate", "-c", str(toml)], timeout=10.0)
    if rc == 0:
        return {"ok": True, "level": "ok", "detail": f"running · config valid ({toml})"}
    first = out.splitlines()[0] if out else "validation failed"
    return {"ok": False, "level": "fail", "detail": f"config invalid ({toml}): {first[:120]}"}


def check_adapter() -> dict:
    try:
        st = ADAPTER_SOCKET.stat()
    except OSError:
        return {"ok": False, "level": "fail", "detail": f"adapter socket missing: {ADAPTER_SOCKET}"}
    if not stat.S_ISSOCK(st.st_mode):
        return {"ok": False, "level": "fail", "detail": f"not a socket: {ADAPTER_SOCKET}"}
    try:
        mode = stat.S_IMODE(st.st_mode)
    except OSError:
        mode = 0
    pid = None
    if ADAPTER_STATE.is_file():
        try:
            pid = json.loads(ADAPTER_STATE.read_text()).get("adapter_pid")
        except (OSError, ValueError):
            pid = None
    alive = False
    if isinstance(pid, int):
        try:
            os.kill(pid, 0)
            alive = True
        except OSError:
            alive = False
    level = "ok" if alive or pid is None else "warn"
    suffix = f" · PID {pid}" if pid else ""
    if pid and not alive:
        suffix += " (not running)"
    return {
        "ok": True,
        "level": level,
        "socket": str(ADAPTER_SOCKET),
        "mode": oct(mode),
        "pid": pid,
        "detail": f"socket ready ({oct(mode)}){suffix}",
    }


def _shell_log_tail(lines: int = 300) -> str:
    try:
        text = SHELL_LOG.read_text(errors="replace").splitlines()
        return "\n".join(text[-lines:])
    except OSError:
        pass
    rc, out = run(["journalctl", "--user", "-u", "mephistoos.service", "-b", "-n", str(lines), "--no-pager"])
    return out if rc == 0 else ""


def check_versions() -> dict:
    qt = qs = None
    if shutil.which("pacman"):
        rc, out = run(["pacman", "-Q", "quickshell", "qt6-base"])
        if rc == 0:
            for line in out.splitlines():
                parts = line.split()
                if len(parts) >= 2:
                    if parts[0] == "quickshell":
                        qs = parts[1]
                    elif parts[0] == "qt6-base":
                        qt = parts[1]
    log = _shell_log_tail(400)
    mismatch = next((line for line in log.splitlines() if "built against Qt" in line or "built against qt" in line), "")
    if mismatch:
        return {
            "ok": True,
            "level": "warn",
            "quickshell": qs,
            "qt": qt,
            "mismatch": mismatch.strip(),
            "detail": f"quickshell {qs or '?'} / qt6-base {qt or '?'} · Qt version mismatch in log: {mismatch.strip()[:90]}",
        }
    detail = f"quickshell {qs or '?'} · qt6-base {qt or '?'}" if (qs or qt) else "package versions unavailable"
    return {"ok": True, "level": "ok", "quickshell": qs, "qt": qt, "detail": detail}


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
    level = "warn" if skin not in ("classic", "relic", "mephisto", "serp", "mosaic") else "ok"
    return {
        "ok": True,
        "level": level,
        "skin": skin,
        "live_wallpaper": live_w,
        "widgets": widgets,
        "detail": f"valid JSON · skin={skin} · widgets={widgets} · liveWall={'on' if live_w else 'off'}",
    }


def check_journal() -> dict:
    out = _shell_log_tail(300)
    if not out:
        return {"ok": True, "level": "ok", "errors": 0, "warnings": 0, "detail": "shell log unavailable"}
    errors = [
        line for line in out.splitlines()
        if ("ERROR" in line or "TypeError" in line or "ReferenceError" in line or "Binding loop" in line)
        and "PolkitAgent" not in line
    ]
    warnings = [line for line in out.splitlines() if "WARN qml:" in line or "Warning:" in line]
    if errors:
        return {
            "ok": False,
            "level": "warn",
            "errors": len(errors),
            "warnings": len(warnings),
            "sample": errors[-1][:140],
            "detail": f"{len(errors)} error(s), {len(warnings)} warning(s) in the shell log",
        }
    return {
        "ok": True,
        "level": "ok",
        "errors": 0,
        "warnings": len(warnings),
        "detail": f"0 QML errors, {len(warnings)} warning(s) in the last 300 log lines",
    }


def check_plugins() -> dict:
    """Edited copies of built-in plugins hide the updates of the built-in ones."""
    rc, out = run([sys.executable, str(REPO_ROOT / "shell/scripts/plugin-copies.py"), "status"])
    try:
        found = json.loads(out) if rc == 0 else None
    except ValueError:
        found = None
    if found is None:
        return {"ok": True, "level": "warn", "detail": "plugin copies not checked"}
    parts = []
    if found["stale"]:
        parts.append("old copies, gone after `mephisto restart`: " + ", ".join(found["stale"]))
    if found["edited"]:
        parts.append("your copies hide the built-in ones: " + ", ".join(found["edited"]))
    return {"ok": not parts, "level": "warn" if parts else "ok", "detail": " · ".join(parts) or "no copies of built-in plugins"}


def check_old_names() -> dict:
    """Files installed under the shell's old name: the ones it can't rename by itself."""
    rc, out = run([sys.executable, str(REPO_ROOT / "shell/scripts/rename-installed.py"), "plan"])
    try:
        found = json.loads(out) if rc == 0 else None
    except ValueError:
        found = None
    if found is None:
        return {"ok": True, "level": "warn", "detail": "files of the old name not checked"}
    parts = []
    if found["moved"] or found["removed"]:
        parts.append(f"{len(found['moved']) + len(found['removed'])} file(s) of the old name, renamed by `mephisto restart`")
    if found["kept"]:
        parts.append("left under the old name: " + "; ".join(found["kept"]))
    return {"ok": not parts, "level": "warn" if parts else "ok", "detail": " · ".join(parts) or "no files of the old name"}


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


def check_system_env() -> dict:
    rc_u, ver = run(["umbriel", "--version"])
    ver_str = ver.splitlines()[0].strip() if rc_u == 0 and ver else "umbriel ?"
    rc_g, groups = run(["id", "-Gn"])
    in_input = "input" in groups.split() if rc_g == 0 else False
    portal_ok = Path("/usr/share/xdg-desktop-portal/portals/umbriel.portal").exists()
    parts = [ver_str, "portal=ok" if portal_ok else "portal=missing", "input-group=yes" if in_input else "input-group=no (Alt+Tab picks by a timer; no Win tap, gestures)"]
    level = "ok" if (rc_u == 0 and portal_ok) else "warn"
    return {"ok": level == "ok", "level": level, "detail": " · ".join(parts)}


def check_full_static() -> list[tuple[str, dict]]:
    results: list[tuple[str, dict]] = []

    cycles = REPO_ROOT / "shell/tests/qml-singleton-cycles.py"
    if not cycles.is_file():
        results.append(("qml-cycles", {"ok": True, "level": "warn",
                                       "detail": "cycle checker not found (shell/tests/qml-singleton-cycles.py)"}))
    else:
        rc, out = run(["python3", str(cycles), str(REPO_ROOT / "shell")], timeout=15.0)
        if rc == 0:
            results.append(("qml-cycles", {"ok": True, "level": "ok",
                                           "detail": out.splitlines()[-1] if out else "0 singleton cycles"}))
        else:
            results.append(("qml-cycles", {"ok": False, "level": "fail",
                                           "detail": out.splitlines()[0][:140] if out else "cycle check failed"}))

    static = REPO_ROOT / "shell/scripts/static-checks.sh"
    if static.is_file():
        rc, out = run(["bash", str(static), str(REPO_ROOT / "shell")], timeout=60.0)
        if rc == 0:
            results.append(("static", {"ok": True, "level": "ok", "detail": "static checks passed"}))
        else:
            bad = [l.strip() for l in out.splitlines() if "✕" in l or "✗" in l]
            results.append(("static", {"ok": False, "level": "fail",
                                       "detail": (bad[0] if bad else "static checks failed")[:140]}))
    else:
        results.append(("static", {"ok": True, "level": "warn", "detail": "static-checks.sh not found"}))

    qml = REPO_ROOT / "shell/scripts/qml-check.sh"
    if not qml.is_file():
        results.append(("qml-check", {"ok": True, "level": "warn", "detail": "qml-check.sh not found"}))
    else:
        rt = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
        wayland = os.environ.get("WAYLAND_DISPLAY", "wayland-1")
        if not (rt / wayland).exists():
            results.append(("qml-check", {"ok": True, "level": "warn",
                                          "detail": f"skipped: no Wayland socket {rt / wayland}"}))
        else:
            rc, out = run(["bash", str(qml), str(REPO_ROOT / "shell")], timeout=180.0)
            lines = [l for l in out.splitlines() if l.strip()]
            summary = lines[-1] if lines else "no output"
            level = "ok" if rc == 0 else "fail"
            results.append(("qml-check", {"ok": rc == 0, "level": level, "detail": summary[:160]}))
    return results


def check_sddm() -> dict:
    sddm_bin = shutil.which("sddm")
    if not sddm_bin:
        return {"ok": True, "level": "ok", "installed": False, "detail": "sddm not installed"}
    script = REPO_ROOT / "shell/scripts/sddm-theme.py"
    if not script.is_file():
        return {"ok": True, "level": "warn", "detail": "sddm-theme.py missing"}
    rc, out = run(["python3", str(script), "status"], timeout=5.0)
    if rc != 0:
        return {"ok": False, "level": "warn", "detail": "sddm status check failed"}
    try:
        st = json.loads(out)
    except ValueError:
        return {"ok": False, "level": "warn", "detail": "invalid sddm status JSON"}
    if not st.get("installed"):
        return {"ok": True, "level": "warn", "installed": False, "detail": "mephistoos theme not installed"}
    cur = st.get("current") or "?"
    look = st.get("look") or "mephisto"
    walls = "walls=rw" if st.get("walls") else "walls=ro"
    level = "ok" if cur == "mephistoos" else "warn"
    return {
        "ok": level == "ok",
        "level": level,
        "installed": True,
        "current": cur,
        "look": look,
        "detail": f"current={cur} · look={look} · {walls}",
    }


def check_tools() -> dict:
    required = ["grim", "wl-copy", "wl-paste"]
    optional = ["cava", "powerprofilesctl", "playerctl"]
    missing_req = [t for t in required if not shutil.which(t)]
    missing_opt = [t for t in optional if not shutil.which(t)]
    data_home = Path(os.environ.get("XDG_DATA_HOME") or (HOME / ".local/share"))
    font_dirs = [data_home / "fonts/pixel", data_home / "fonts/mephistoos", data_home / "fonts"]
    fonts_ok = any(
        (d / name).is_file()
        for d in font_dirs
        for name in ("PixeloidSans.ttf", "CozetteVector.ttf", "PixeloidSans-Bold.ttf")
    )
    if not fonts_ok:
        rc_fc, out_fc = run(["fc-list", ":family"])
        fonts_ok = rc_fc == 0 and any(f in out_fc for f in ("Pixeloid Sans", "CozetteVector", "Departure Mono"))
    parts = []
    if missing_req:
        parts.append("missing: " + ", ".join(missing_req))
    else:
        parts.append("core CLI ok")
    if missing_opt:
        parts.append("optional: " + ", ".join(missing_opt))
    parts.append("pixel-fonts=ok" if fonts_ok else "pixel-fonts=missing")
    level = "fail" if missing_req else ("warn" if not fonts_ok else "ok")
    return {
        "ok": level == "ok",
        "level": level,
        "missing": missing_req,
        "optional_missing": missing_opt,
        "fonts": fonts_ok,
        "detail": " · ".join(parts),
    }


def run_safe_fixes(checks: dict[str, dict]) -> list[str]:
    actions: list[str] = []
    mephisto_bin = str(REPO_ROOT / "shell/bin/mephisto")
    if checks.get("adapter", {}).get("level") == "fail":
        rc, _ = run([mephisto_bin, "restart-adapter"], timeout=15.0)
        actions.append(f"restart-adapter: {'ok' if rc == 0 else 'failed'}")
    if checks.get("umbriel", {}).get("level") == "warn" and "not found" in checks["umbriel"].get("detail", ""):
        rc, _ = run([mephisto_bin, "reload-umbriel"], timeout=15.0)
        actions.append(f"reload-umbriel: {'ok' if rc == 0 else 'failed'}")
    if checks.get("shell", {}).get("level") == "fail":
        rc, _ = run([mephisto_bin, "restart"], timeout=20.0)
        actions.append(f"restart-shell: {'ok' if rc == 0 else 'failed'}")
    return actions


def main() -> int:
    args = set(sys.argv[1:])
    as_json = "--json" in args
    full = "--full" in args
    do_fix = "--fix" in args

    def collect() -> list[tuple[str, dict]]:
        items = [
            ("shell", check_qs()),
            ("version", check_versions()),
            ("env", check_system_env()),
            ("umbriel", check_umbriel()),
            ("adapter", check_adapter()),
            ("power", check_power()),
            ("services", check_services()),
            ("tools", check_tools()),
            ("sddm", check_sddm()),
            ("settings", check_settings()),
            ("plugins", check_plugins()),
            ("old names", check_old_names()),
            ("log", check_journal()),
            ("repo", check_repo()),
        ]
        if full:
            items.extend(check_full_static())
        return items

    checks = collect()
    fixed: list[str] = []
    if do_fix:
        fixed = run_safe_fixes(dict(checks))
        if fixed:
            checks = collect()

    if as_json:
        payload: dict = {k: v for k, v in checks}
        if do_fix:
            payload["fixes"] = fixed
        print(json.dumps(payload, ensure_ascii=False, indent=2))
    else:
        tty = sys.stdout.isatty()
        marks = {
            "ok": "\033[32m✓\033[0m" if tty else "✓",
            "warn": "\033[33m!\033[0m" if tty else "!",
            "fail": "\033[31m✕\033[0m" if tty else "✕",
        }
        print("MephistoOS doctor")
        for name, res in checks:
            m = marks.get(res.get("level", "ok"), "·")
            print(f"  {m} {name:<10} {res.get('detail', '')}")
        if do_fix:
            print("  fixes: " + (", ".join(fixed) if fixed else "nothing needed"))

    return 1 if any(r.get("level") == "fail" for _, r in checks) else 0


if __name__ == "__main__":
    sys.exit(main())
