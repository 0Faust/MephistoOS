#!/usr/bin/env python3
"""MephistoOS game / eco / motion mode helper for Umbriel (replaces niri-game-mode).

Applies transactional [animation] and [appearance.blur] updates to umbriel-desktop.toml
based on:
  - $XDG_RUNTIME_DIR/mephistoos/esports  (esports power profile: animations off, blur off, performance)
  - $XDG_RUNTIME_DIR/mephistoos/eco      (eco mode: animations off, blur off)
  - $MEPHISTO_CONFIG_DIR/settings.json   (appearance.motion == "off": animations off)

Writes "game" or "" to $XDG_RUNTIME_DIR/mephistoos-game-mode/state so Shell.gaming stays in sync.

While a game runs (or esports is on), also applies the game settings and puts them back after:
  - gaming.gpuClocks: the NVIDIA clock helper (scripts/gpu-clocks-setup.sh) locks / resets the clock
  - gaming.scx: scx_loader switches the running scheduler to gaming mode (or starts scx_lavd)
  - gaming.pointerLock: an Umbriel window rule with confine_pointer for the game windows
  - game-stretch.py for a 4:3 CS2 window on XWayland

  mephisto-game-mode.py --focus-watch   keeps Config.system.focusBoost running: the focused window's
                                        processes run a few nice steps higher, back when focus leaves.
"""
from __future__ import annotations

import fcntl
import json
import os
import re
import resource
import select
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
CONFIG_DIR = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (Path.home() / ".config" / "mephistoos"))
SETTINGS = CONFIG_DIR / "settings.json"
FLAG_DIR = RUNTIME / "mephistoos"
ECO_FLAG = FLAG_DIR / "eco"
ESPORTS_FLAG = FLAG_DIR / "esports"
GAME_FLAG = FLAG_DIR / "game"
PREV_PROFILE = FLAG_DIR / "prev_profile"
STATE_DIR = RUNTIME / "mephistoos-game-mode"
STATE_FILE = STATE_DIR / "state"
BOOST_STATE = STATE_DIR / "boost.json"
TARGET_TOML = toml_txn.desktop_toml_path()
SCRIPTS = Path(__file__).resolve().parent
STRETCH = SCRIPTS / "game-stretch.py"
STRETCH_GAMES = ("cs2",)
GPU_CLOCKS = (
    Path("/usr/local/lib/mephistoos/gpu-clocks"),
)
SCX_MODES = ("auto", "gaming", "powersave", "lowlatency", "server")
FOCUS_BOOST = 3


def read_settings() -> dict:
    try:
        data = json.loads(SETTINGS.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def section(cfg: dict, name: str) -> dict:
    value = cfg.get(name)
    return value if isinstance(value, dict) else {}


def write_state(gaming: bool) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = STATE_FILE.with_suffix(".tmp")
    tmp.write_text("game\n" if gaming else "\n", encoding="utf-8")
    os.replace(tmp, STATE_FILE)


def read_boost() -> dict:
    try:
        data = json.loads(BOOST_STATE.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def write_boost(data: dict) -> None:
    if not data:
        BOOST_STATE.unlink(missing_ok=True)
        return
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = BOOST_STATE.with_suffix(".tmp")
    tmp.write_text(json.dumps(data), encoding="utf-8")
    os.replace(tmp, BOOST_STATE)


def run_cmd(*cmd: str, timeout: float = 10.0) -> subprocess.CompletedProcess | None:
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.SubprocessError):
        return None


def umbriel_json(*args: str):
    r = run_cmd("umbriel", *args)
    if not r or r.returncode != 0:
        return None
    try:
        return json.loads(r.stdout)
    except ValueError:
        return None


def windows() -> list:
    data = umbriel_json("windows", "--json")
    return data if isinstance(data, list) else []


def read_game() -> dict:
    """what services/GameWatch wrote: {"front", "battery", "apps"}; no file = no game, an older
    version's empty one = a game in front"""
    try:
        text = GAME_FLAG.read_text(encoding="utf-8")
    except OSError:
        return {"front": False, "battery": False, "apps": []}
    try:
        data = json.loads(text)
    except ValueError:
        data = None
    if not isinstance(data, dict):
        return {"front": True, "battery": False, "apps": []}
    apps = data.get("apps")
    return {"front": data.get("front") is True, "battery": data.get("battery") is True,
            "apps": [a for a in apps if isinstance(a, str) and a] if isinstance(apps, list) else []}


def plan(game: dict, esports: bool, cfg: dict) -> dict:
    """what is on: the boost only while the game is in front (or the esports profile is chosen),
    the pointer's lock while its window is open; on battery no extra power (gaming.batteryGentle)"""
    boost = esports or game["front"]
    power = esports or (boost and not (game["battery"] and cfg.get("batteryGentle", True) is not False))
    return {"boost": boost, "power": power,
            "gpu": power and cfg.get("gpuClocks", True) is not False,
            "scx": boost and cfg.get("scx", True) is not False,
            "pointer": bool(game["apps"]) and cfg.get("pointerLock", True) is not False}


def toml_value(value) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, str):
        return json.dumps(value)
    if isinstance(value, (list, tuple)):
        return "[" + ", ".join(toml_value(v) for v in value) + "]"
    if isinstance(value, dict):
        items = []
        for k, v in value.items():
            key = k if re.fullmatch(r"[A-Za-z0-9_-]+", str(k)) else json.dumps(str(k))
            items.append(f"{key} = {toml_value(v)}")
        return "{" + ", ".join(items) + "}"
    return json.dumps(str(value))


def config_get(key: str):
    data = umbriel_json("config", "get", key, "--json")
    if isinstance(data, dict) and "value" in data:
        return data["value"], bool(data.get("override"))
    return None, False


def config_set(key: str, value) -> bool:
    r = run_cmd("umbriel", "config", "set", key, toml_value(value))
    return bool(r and r.returncode == 0)


def config_unset(key: str) -> bool:
    r = run_cmd("umbriel", "config", "unset", key)
    if not r:
        return False
    return r.returncode == 0 or "no runtime override" in (r.stderr or "").lower()


# ---- GPU clocks -----------------------------------------------------------------------------

def sync_gpu_clocks(want: bool, boost: dict) -> None:
    helper = next((p for p in GPU_CLOCKS if p.is_file() and os.access(p, os.X_OK)), None)
    applied = bool(boost.get("gpu_clocks"))
    if want and helper and not applied:
        r = run_cmd("sudo", "-n", str(helper), "game")
        if r and r.returncode == 0:
            boost["gpu_clocks"] = True
    elif not want and applied:
        if helper:
            run_cmd("sudo", "-n", str(helper), "reset")
        boost.pop("gpu_clocks", None)


# ---- sched-ext scheduler --------------------------------------------------------------------

def scx_prop(name: str):
    r = run_cmd("busctl", "--system", "get-property", "org.scx.Loader", "/org/scx/Loader", "org.scx.Loader", name)
    if not r or r.returncode != 0:
        return None
    out = r.stdout.strip()
    if name == "CurrentScheduler":
        m = re.search(r'"([^"]*)"', out)
        return m.group(1) if m else None
    if name == "SchedulerMode":
        m = re.search(r"\bu\s+(\d+)", out)
        return int(m.group(1)) if m else None
    return None


def scx_name(sched: str) -> str:
    return sched[4:] if sched.startswith("scx_") else sched


def sync_scx(want: bool, boost: dict) -> None:
    if not (shutil.which("scxctl") and shutil.which("busctl")):
        boost.pop("scx", None)
        return
    entry = boost.get("scx")
    if want and not entry:
        sched = scx_prop("CurrentScheduler")
        mode = scx_prop("SchedulerMode")
        previous = None
        if sched and sched != "unknown":
            previous = {"sched": scx_name(sched), "mode": mode if mode in range(len(SCX_MODES)) else 0}
            r = run_cmd("scxctl", "switch", "--sched", previous["sched"], "--mode", "gaming")
        else:
            lst = run_cmd("scxctl", "list")
            if not lst or "\"lavd\"" not in lst.stdout:
                return
            r = run_cmd("scxctl", "start", "--sched", "lavd", "--mode", "gaming")
            previous = None
        if r and r.returncode == 0:
            boost["scx"] = {"previous": previous}
    elif not want and entry is not None:
        previous = entry.get("previous") or {}
        if previous.get("sched"):
            mode = SCX_MODES[previous.get("mode", 0)]
            run_cmd("scxctl", "switch", "--sched", previous["sched"], "--mode", mode)
        else:
            run_cmd("scxctl", "stop")
        boost.pop("scx", None)


# ---- pointer lock ---------------------------------------------------------------------------

def pointer_lock_pattern(ids: list[str]) -> str:
    return "^(?:" + "|".join(re.escape(i) for i in ids) + ")$"


def restore_pointer_lock(entry: dict) -> bool:
    if entry.get("had_override"):
        return config_set("window_rule", entry.get("base"))
    return config_unset("window_rule")


def sync_pointer_lock(want: bool, apps: list, boost: dict) -> None:
    ids = sorted(set(apps))
    entry = boost.get("pointer")
    if not want or not ids:
        if entry is not None and restore_pointer_lock(entry):
            boost.pop("pointer", None)
        return
    if entry is None:
        current, override = config_get("window_rule")
        if not isinstance(current, list):
            return
        entry = {"base": current, "had_override": override}
        boost["pointer"] = entry
    pattern = pointer_lock_pattern(ids)
    if entry.get("pattern") == pattern:
        return
    rule = {"match": {"app_id": pattern}, "confine_pointer": True}
    combined = entry["base"] if rule in entry["base"] else entry["base"] + [rule]
    if rule in entry["base"] or config_set("window_rule", combined):
        entry["pattern"] = pattern


# ---- 4:3 games on XWayland ------------------------------------------------------------------

def pid_alive(pid) -> bool:
    return isinstance(pid, int) and pid > 1 and Path(f"/proc/{pid}").exists()


def sync_stretch(want: bool, wins: list, boost: dict) -> None:
    entry = boost.get("stretch") or {}
    pid = entry.get("pid")
    game = entry.get("game")
    alive = pid_alive(pid)
    present = {str(w.get("app_id")) for w in wins}
    wanted = next((g for g in STRETCH_GAMES if g in present), None)
    if alive and (not want or wanted != game):
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass
        alive = False
    if not alive and boost.get("stretch") is not None:
        boost.pop("stretch", None)
    if not want or not wanted or not STRETCH.is_file() or not os.environ.get("DISPLAY"):
        return
    if not alive:
        try:
            proc = subprocess.Popen([sys.executable, "-I", str(STRETCH), wanted],
                                    stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                    stderr=subprocess.DEVNULL, start_new_session=True)
            boost["stretch"] = {"game": wanted, "pid": proc.pid}
        except OSError:
            pass


# ---- focused window nice boost --------------------------------------------------------------

def _comm(pid: int) -> str:
    try:
        return Path(f"/proc/{pid}/comm").read_text().strip()
    except OSError:
        return ""


def _environ(pid: int) -> bytes:
    try:
        return Path(f"/proc/{pid}/environ").read_bytes()
    except OSError:
        return b""


_X = None
_XPID: dict = {}


def x11_pid(win: dict) -> int | None:
    global _X
    wid, title, app = win.get("id"), win.get("title") or "", win.get("app_id") or ""
    hit = _XPID.get(wid)
    if hit and hit[0] == title and hit[1] and Path(f"/proc/{hit[1]}").exists():
        return hit[1]
    if _X is None:
        try:
            from Xlib import display
            _X = display.Display(os.environ.get("DISPLAY") or ":1")
            if not _X.has_extension("X-Resource"):
                _X = False
        except Exception:
            _X = False
    if not _X:
        return None
    try:
        from Xlib.ext import res
        named, same_app = [], []
        todo = [_X.screen().root]
        while todo:
            w = todo.pop()
            for c in w.query_tree().children:
                todo.append(c)
                try:
                    cls = c.get_wm_class()
                except Exception:
                    cls = None
                if not cls or app not in cls:
                    continue
                same_app.append(c)
                try:
                    p = c.get_full_property(_X.intern_atom("_NET_WM_NAME"), _X.intern_atom("UTF8_STRING"))
                    name = p.value.decode("utf-8", "replace") if p else (c.get_wm_name() or "")
                except Exception:
                    name = ""
                if name == title:
                    named.append(c)
        pid = None
        for c in (named or same_app):
            r = _X.res_query_client_ids([{"client": c.id, "mask": res.LocalClientPIDMask}])
            pids = [i.value[0] for i in r.ids if i.spec.mask == res.LocalClientPIDMask and i.value]
            if pids:
                pid = pids[0]
                break
    except Exception:
        _X = None
        return None
    _XPID[wid] = (title, pid)
    return pid


def boost_pids(win: dict | None) -> tuple[int, ...]:
    pid = (win or {}).get("pid")
    if not isinstance(pid, int) or pid <= 1:
        return ()
    if _comm(pid).lower().startswith(("xwayland", "xwayland-satellite")):
        real = x11_pid(win)
        return (real,) if real else ()
    return (pid,)


# who started a process, by what the launcher leaves in its environment
ORIGINS = (("heroic", (b"HEROIC_APP_NAME",)), ("lutris", (b"LUTRIS_GAME_UUID",)), ("faugus", (b"UMU_ID", b"FAUGUS_LOG")),
           ("steam", (b"SteamAppId", b"SteamGameId", b"STEAM_COMPAT_APP_ID")))


def origin_of(environ: bytes) -> str:
    env = dict(e.split(b"=", 1) for e in environ.split(b"\0") if b"=" in e)
    return next((name for name, keys in ORIGINS if any(env.get(k, b"") not in (b"", b"0") for k in keys)), "")


def print_origin(win_json: str) -> int:
    """--origin: for services/GameWatch, once for each new window"""
    try:
        win = json.loads(win_json)
    except ValueError:
        return 1
    print(next((o for o in (origin_of(_environ(p)) for p in boost_pids(win)) if o), ""))
    return 0


def process_tree(root: int) -> list[int]:
    children: dict[int, list[int]] = {}
    for d in Path("/proc").iterdir():
        if d.name.isdigit():
            try:
                ppid = int((d / "stat").read_text().rsplit(")", 1)[1].split()[1])
            except (OSError, ValueError, IndexError):
                continue
            children.setdefault(ppid, []).append(int(d.name))
    tree, todo = [], [root]
    while todo:
        pid = todo.pop()
        tree.append(pid)
        todo += children.get(pid, [])
    return tree


class FocusBoost:
    """The focused window's processes FOCUS_BOOST nice steps up; each thread gets its own nice
    back when the focus moves on (unless someone changed it meanwhile)."""

    def __init__(self) -> None:
        self.pids: tuple[int, ...] = ()
        self.saved: dict[int, tuple[int, int]] = {}
        self.floor = 20 - resource.getrlimit(resource.RLIMIT_NICE)[0]

    def move(self, pids) -> None:
        pids = tuple(pids) if isinstance(pids, (tuple, list)) else ((pids,) if pids else ())
        if pids == self.pids:
            return
        self.restore()
        self.pids = pids
        if not pids:
            return
        for proc in [p for root in pids if root > 1 for p in process_tree(root)]:
            try:
                tids = [int(t.name) for t in Path(f"/proc/{proc}/task").iterdir()]
            except OSError:
                continue
            for tid in tids:
                try:
                    before = os.getpriority(os.PRIO_PROCESS, tid)
                    new = max(before - FOCUS_BOOST, self.floor)
                    if new < before:
                        os.setpriority(os.PRIO_PROCESS, tid, new)
                        self.saved[tid] = (before, new)
                except OSError:
                    pass

    def restore(self) -> None:
        back = {new: before for before, new in sorted(self.saved.values())}
        tids = set(self.saved)
        if self.pids and back:
            for proc in [p for root in self.pids for p in process_tree(root)]:
                try:
                    tids.update(int(t.name) for t in Path(f"/proc/{proc}/task").iterdir())
                except OSError:
                    pass
        for tid in tids:
            try:
                nice = os.getpriority(os.PRIO_PROCESS, tid)
                if tid in self.saved:
                    before, set_to = self.saved[tid]
                    if nice == set_to:
                        os.setpriority(os.PRIO_PROCESS, tid, before)
                elif nice in back:
                    os.setpriority(os.PRIO_PROCESS, tid, back[nice])
            except OSError:
                pass
        self.saved = {}
        self.pids = ()


def die_with_parent() -> bool:
    """True when still running under the shell that started the watcher."""
    parent = os.getppid()
    try:
        import ctypes
        if ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGTERM) != 0:  # PR_SET_PDEATHSIG
            return True
    except (OSError, AttributeError):
        return True
    return os.getppid() == parent


def active_window(wins: list):
    return next((w for w in wins if w.get("active")), None)


def focus_watch() -> None:
    if not die_with_parent():
        return
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    lock = open(STATE_DIR / "focus.lock", "w")  # one watcher per session
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        lock.close()
        return
    focus = FocusBoost()
    import threading
    if threading.current_thread() is threading.main_thread():
        signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
        signal.signal(signal.SIGINT, lambda *_: sys.exit(0))
    try:
        import socket as _socket
        while True:
            sock_path = Path(os.environ.get("MEPHISTO_ADAPTER_SOCKET") or (
                Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "mephistoos-adapter" / "control.sock"
            ))
            proc = None
            sock = None
            reader = None
            if sock_path.exists():
                try:
                    sock = _socket.socket(_socket.AF_UNIX, _socket.SOCK_STREAM)
                    sock.connect(str(sock_path))
                    reader = sock.makefile("r", encoding="utf-8")
                except OSError:
                    if sock is not None:
                        sock.close()
                    sock = None
                    reader = None
            if sock is None:
                try:
                    proc = subprocess.Popen(["umbriel", "subscribe", "windows"], stdout=subprocess.PIPE,
                                            stderr=subprocess.DEVNULL, text=True, bufsize=1)
                except OSError:
                    time.sleep(2)
                    continue
            last: list = []
            last_win_id = None
            last_enabled = None
            last_boost_at = 0.0
            settings_mtime = -1
            enabled = True
            try:
                while (sock is not None) or (proc is not None and proc.poll() is None):
                    watch_fd = sock if sock is not None else proc.stdout
                    ready, _, _ = select.select([watch_fd], [], [], 5.0)
                    changed = False
                    if ready:
                        line = reader.readline() if reader is not None else proc.stdout.readline()
                        if not line:
                            break
                        try:
                            msg = json.loads(line)
                        except ValueError:
                            continue
                        if isinstance(msg, dict):
                            if sock is not None and msg.get("type") == "state" and isinstance(msg.get("windows"), list):
                                last = msg["windows"]
                                changed = True
                            elif sock is None and isinstance(msg.get("data"), list) and msg.get("event") == "windows":
                                last = msg["data"]
                                changed = True
                    try:
                        st_m = SETTINGS.stat().st_mtime_ns
                    except OSError:
                        st_m = 0
                    if st_m != settings_mtime:
                        settings_mtime = st_m
                        enabled = section(read_settings(), "system").get("focusBoost", True) is not False
                    if enabled != last_enabled:
                        last_enabled = enabled
                        changed = True
                    if not enabled:
                        if last_win_id is not None:
                            focus.move(())
                            last_win_id = None
                        continue
                    win = active_window(last)
                    wid = win.get("id") if isinstance(win, dict) else None
                    now = time.monotonic()
                    if changed or wid != last_win_id or (now - last_boost_at) >= 15.0:
                        last_win_id = wid
                        last_boost_at = now
                        focus.move(boost_pids(win) if win else ())
            finally:
                if reader is not None:
                    try:
                        reader.close()
                    except Exception:
                        pass
                if sock is not None:
                    try:
                        sock.close()
                    except Exception:
                        pass
                if proc is not None:
                    try:
                        proc.terminate()
                        proc.wait(timeout=1)
                    except Exception:
                        proc.kill()
            time.sleep(2)
    finally:
        focus.restore()
        lock.close()


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] == "--focus-watch":
        focus_watch()
        return 0
    if len(sys.argv) > 2 and sys.argv[1] == "--origin":
        return print_origin(sys.argv[2])

    STATE_DIR.mkdir(parents=True, exist_ok=True)
    lock_fd = open(STATE_DIR / "apply.lock", "w", encoding="utf-8")
    try:
        fcntl.flock(lock_fd.fileno(), fcntl.LOCK_EX)
        return _apply_locked()
    finally:
        try:
            fcntl.flock(lock_fd.fileno(), fcntl.LOCK_UN)
        except OSError:
            pass
        lock_fd.close()


def _apply_locked() -> int:
    cfg = read_settings()
    appearance = section(cfg, "appearance")
    gaming_cfg = section(cfg, "gaming")
    motion_off = appearance.get("motion") == "off"
    want_blur = appearance.get("blur", True) is not False
    is_eco = ECO_FLAG.exists()
    is_esports = ESPORTS_FLAG.exists()
    game = read_game()
    want = plan(game, is_esports, gaming_cfg)
    is_gaming = want["boost"]

    anim_enabled = not (is_gaming or is_eco or motion_off)
    blur_enabled = False if (is_gaming or is_eco) else want_blur

    write_state(is_gaming)

    if want["power"]:
        if not PREV_PROFILE.exists():
            try:
                cur = subprocess.check_output(["powerprofilesctl", "get"], text=True, stderr=subprocess.DEVNULL).strip()
                if cur and cur != "performance":
                    FLAG_DIR.mkdir(parents=True, exist_ok=True)
                    PREV_PROFILE.write_text(cur + "\n", encoding="utf-8")
            except (OSError, subprocess.SubprocessError):
                pass
        subprocess.run(["powerprofilesctl", "set", "performance"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif PREV_PROFILE.exists() and not is_eco:
        try:
            prev = PREV_PROFILE.read_text(encoding="utf-8").strip()
            PREV_PROFILE.unlink(missing_ok=True)
            if prev in ("balanced", "power-saver", "performance"):
                subprocess.run(["powerprofilesctl", "set", prev], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError:
            pass

    boost = read_boost()
    wins = windows() if (is_gaming or game["apps"] or boost) else []
    sync_gpu_clocks(want["gpu"], boost)
    sync_scx(want["scx"], boost)
    sync_pointer_lock(want["pointer"], game["apps"], boost)
    sync_stretch(is_esports or bool(game["apps"]), wins, boost)
    write_boost(boost)

    if not TARGET_TOML.exists():
        return 0

    original = TARGET_TOML.read_text(encoding="utf-8")
    updated = toml_txn.upsert_section_keys(original, "animation", {"enabled": anim_enabled})
    updated = toml_txn.upsert_section_keys(updated, "appearance.blur", {"enabled": blur_enabled})

    if updated == original:
        return 0

    res = toml_txn.apply_config(TARGET_TOML, updated)
    if not res.get("ok"):
        print(f"mephisto-game-mode: {res.get('error', 'failed')}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
