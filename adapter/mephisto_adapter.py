#!/usr/bin/env python3
"""MephistoOS adapter: the only process that speaks to Umbriel's IPC.

The shell (Quickshell) and helper scripts talk to a small Unix control socket
owned by this adapter.  The adapter keeps one subscription to the compositor
(windows, workspaces, outputs, theme), keeps a snapshot in memory, writes it
atomically to state.json, and broadcasts it to every connected control client.

Protocol (newline-delimited JSON on the control socket):

  adapter -> client   {"type":"state", ...snapshot...}
  client -> adapter   {"type":"get-state"}
                      {"type":"ping"}
                      {"type":"theme-set","theme":"classic|relic|mephisto|serp|mosaic"}
                      {"type":"accent-set","color":"#rrggbb"}   the borders' colour in Mosaic and Serpantinum
                      {"type":"theme-toggle"}
                      {"type":"action","action":"workspace-switch","workspace":2}
                      {"type":"action","action":"window-focus","window":"<id>"}
                      {"type":"action","action":"window-close","window":"<id>"}
                      {"type":"action","action":"spawn","command":"foot"}

Only the actions in ALLOWED_ACTIONS are forwarded.  Window IDs are checked
against the last snapshot so a stale panel cannot close an unrelated window.
"""

from __future__ import annotations

import argparse
import asyncio
import contextlib
import json
import os
import re
import signal
import socket
import sys
import time
import tomllib
from pathlib import Path
from typing import Any

EVENTS = ["windows", "workspaces", "outputs", "theme", "keyboard_layout", "submap", "screencast"]
THEMES = ("classic", "relic", "mephisto", "serp", "mosaic")
DEFAULT_ACCENT = "#5B9BD5"   # Mosaic's borders until the shell sends the wallpaper's colour
ACCENT = re.compile(r"#[0-9a-fA-F]{6}")
DEFAULT_THEME = "classic"
STATE_VERSION = 1
BROADCAST_DELAY = 0.01
IPC_TIMEOUT = 2.0
# One event is one line; asyncio's default limit (64 KiB) is ~100 windows with long titles.
IPC_LINE_LIMIT = 16 * 2**20
SCREENTIME_TICK = 60.0   # count the focused app even when nothing happens on the desktop
SCREENTIME_GAP = 300.0   # longer than this between two ticks: the machine was asleep
ALLOWED_ACTIONS = {
    "workspace-switch",
    "window-focus",
    "window-close",
    "window-kill",
    "spawn",
    "spawn-floating",
    "window-minimize",
    "window-restore-minimized",
    "window-move-to-workspace",
    "window-move-to-workspace-next",
    "window-move-to-workspace-previous",
    "window-toggle-fullscreen",
    "window-toggle-maximize",
    "window-toggle-maximize-to-edges",
    "window-toggle-windowed-fullscreen",
    "window-toggle-pinned",
    "window-set-pinned",
    "window-toggle-floating",
    "window-move-to",
    "window-modify-width-right",
    "window-modify-height-down",
    "window-center",
    "window-clear-region",
    "window-move-to-output-next",
    "window-move-to-output-previous",
    "window-move-to-output-left",
    "window-move-to-output-right",
    "window-move-to-output-up",
    "window-move-to-output-down",
    "window-move-left",
    "window-move-right",
    "window-move-up",
    "window-move-down",
    "window-move-or-output-left",
    "window-move-or-output-right",
    "window-move-or-output-up",
    "window-move-or-output-down",
    "window-move-or-workspace-up",
    "window-move-or-workspace-down",
    "window-swap-left",
    "window-swap-right",
    "window-swap-up",
    "window-swap-down",
    "window-swap-next",
    "window-swap-previous",
    "window-cycle-primary-extent",
    "window-cycle-primary-extent-back",
    "window-cycle-secondary-extent",
    "window-cycle-secondary-extent-back",
    "window-toggle-scratchpad",
    "window-move-to-scratchpad",
    "window-restore-from-scratchpad",
    "scratchpad-toggle",
    "workspace-set-layout",
    "workspace-next",
    "workspace-previous",
    "workspace-focus-last",
    "workspace-move-up",
    "workspace-move-down",
    "workspace-return-home",
    "workspace-toggle-show-desktop",
    "workspace-arrange",
    "workspace-swap",
    "layout-toggle-split",
    "layout-master-count-increase",
    "layout-master-count-decrease",
    "layout-scroll-left",
    "layout-scroll-right",
    "layout-scroll-up",
    "layout-scroll-down",
    "column-focus-first",
    "column-focus-last",
    "column-focus-tab",
    "column-focus-tab-next",
    "column-focus-tab-previous",
    "column-center",
    "column-move-left",
    "column-move-right",
    "column-move-to-first",
    "column-move-to-last",
    "column-move-to-workspace-next",
    "column-move-to-workspace-previous",
    "column-move-to-output-left",
    "column-move-to-output-right",
    "column-move-to-output-up",
    "column-move-to-output-down",
    "column-toggle-tabbed",
    "column-toggle-tab-bar",
    "column-show-tab-bar",
    "column-hide-tab-bar",
    "column-move-tab-next",
    "column-move-tab-previous",
    "window-focus-left",
    "window-focus-right",
    "window-focus-up",
    "window-focus-down",
    "window-focus-next",
    "window-focus-previous",
    "window-focus-last",
    "window-focus-switch-floating",
    "window-focus-or-output-left",
    "window-focus-or-output-right",
    "window-focus-or-output-up",
    "window-focus-or-output-down",
    "window-focus-or-workspace-up",
    "window-focus-or-workspace-down",
    "output-focus-left",
    "output-focus-right",
    "output-focus-up",
    "output-focus-down",
    "output-focus-next",
    "output-focus-previous",
    "output-toggle",
    "output-enable",
    "output-disable",
    "output-sdr-white",
    "overview-open",
    "overview-close",
    "overview-toggle",
    "cheatsheet-open",
    "cheatsheet-close",
    "cheatsheet-toggle",
    "dpms-off",
    "dpms-on",
    "cursor-hide",
    "cursor-show",
    "shortcuts-inhibit-toggle",
    "zoom-in",
    "zoom-out",
    "zoom-reset",
    "submap",
    "window-set-region",
    "screencast-clear",
    "screencast-follow-output",
    "screencast-follow-stop",
    "screencast-follow-window",
    "screencast-set-output",
    "screencast-set-window",
    "effect-border-set",
    "effect-border-cycle",
    "effect-border-reset",
    "effect-border-toggle",
    "effect-window-set",
    "effect-window-cycle",
    "effect-window-reset",
    "effect-window-toggle",
    "effect-cursor-set",
    "effect-cursor-cycle",
    "effect-cursor-reset",
    "effect-cursor-toggle",
    "effect-screen-set",
    "effect-screen-cycle",
    "effect-screen-reset",
    "effect-screen-toggle",
    "session-quit",
    "keyboard-layout-next",
    # Umbriel 1.1.0 full parity actions
    "window-focus-warp",
    "layout-scroll-drag",
    "window-consume-from-left",
    "window-consume-from-right",
    "window-consume-left",
    "window-consume-or-expel-left",
    "window-consume-or-expel-right",
    "window-consume-right",
    "window-modify-height-up",
    "window-modify-width-left",
    "window-modify-primary-extent",
    "window-modify-secondary-extent",
    "window-set-primary-extent",
    "window-set-secondary-extent",
    "window-move-by",
    "column-set-display",
    "column-move-to-workspace",
    "scratchpad-focus-next",
    "scratchpad-window-cycle",
    "scratchpad-window-cycle-previous",
    "scratchpad-window-show-next",
    "scratchpad-window-show-previous",
    "window-move-to-workspace-silent",
    "window-move-to-workspace-silent-next",
    "window-move-to-workspace-silent-previous",
    "workspace-move-to-output",
    "workspace-move-to-output-down",
    "workspace-move-to-output-left",
    "workspace-move-to-output-next",
    "workspace-move-to-output-previous",
    "workspace-move-to-output-right",
    "workspace-move-to-output-up",
    "workspace-swap-active-output-down",
    "workspace-swap-active-output-left",
    "workspace-swap-active-output-next",
    "workspace-swap-active-output-previous",
    "workspace-swap-active-output-right",
    "workspace-swap-active-output-up",
    "config-reload",
}

FOCUSED_WINDOW_ACTIONS = {
    "window-toggle-fullscreen",
    "window-toggle-maximize",
    "window-toggle-maximize-to-edges",
    "window-toggle-windowed-fullscreen",
    "window-toggle-pinned",
    "window-center",
    "window-clear-region",
    "window-move-to-output-next",
    "window-move-to-output-previous",
    "window-move-to-output-left",
    "window-move-to-output-right",
    "window-move-to-output-up",
    "window-move-to-output-down",
    "window-move-to-workspace-next",
    "window-move-to-workspace-previous",
    "window-move-to-workspace-silent-next",
    "window-move-to-workspace-silent-previous",
    "window-move-to-scratchpad",
    "window-restore-from-scratchpad",
    "window-consume-from-left",
    "window-consume-from-right",
    "window-consume-left",
    "window-consume-or-expel-left",
    "window-consume-or-expel-right",
    "window-consume-right",
}


def configured_corners() -> int:
    """The window corner radius of the user's own compositor config (Settings > Windows)."""
    config_dir = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (Path.home() / ".config" / "mephistoos"))
    try:
        config = tomllib.loads((config_dir / "umbriel-desktop.toml").read_text(encoding="utf-8"))
        return max(0, int(config.get("appearance", {}).get("corner_radius", 4)))
    except (OSError, ValueError, TypeError, AttributeError):
        return 0


def log(message: str) -> None:
    print(f"[adapter] {message}", file=sys.stderr, flush=True)


def runtime_dir() -> Path:
    value = os.environ.get("XDG_RUNTIME_DIR")
    if not value:
        raise SystemExit("XDG_RUNTIME_DIR is not set")
    return Path(value)


def default_state_dir() -> Path:
    return Path(os.environ.get("MEPHISTO_ADAPTER_DIR", runtime_dir() / "mephistoos-adapter"))


def find_compositor_socket() -> Path | None:
    explicit = os.environ.get("UMBRIEL_SOCKET")
    if explicit:
        return Path(explicit)
    display = os.environ.get("WAYLAND_DISPLAY")
    if display:
        candidate = runtime_dir() / f"umbriel-{display}.sock"
        if candidate.exists():
            return candidate
    matches = sorted(runtime_dir().glob("umbriel-*.sock"))
    if len(matches) == 1:
        return matches[0]
    return None


def atomic_write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    temporary = path.with_name(f".{path.name}.{os.getpid()}.tmp")
    temporary.write_text(text, encoding="utf-8")
    os.chmod(temporary, 0o600)
    os.replace(temporary, path)


class Adapter:
    def __init__(self, state_dir: Path, control_socket: Path) -> None:
        self.state_dir = state_dir
        self.control_socket = control_socket
        self.state_file = state_dir / "state.json"
        self.theme_file = state_dir / "theme.json"
        self.screentime_file = Path(os.environ.get("MEPHISTO_STATE_DIR") or (Path.home() / ".local" / "state" / "mephistoos")) / "screentime.json"
        self._st_days: dict[str, dict[str, int]] = self._load_screentime()
        self._st_app: str = ""
        self._st_last_ts: float = time.monotonic()
        self._st_last_save: float = float("-inf")
        self._st_carry: float = 0.0
        self.accent = DEFAULT_ACCENT
        self.theme = self._load_theme()
        self.windows: list[Any] = []
        self.workspaces: list[Any] = []
        self.outputs: list[Any] = []
        self.compositor_theme: dict[str, Any] | None = None
        self.keyboard_layouts: dict[str, Any] | None = None
        self.submap: str = ""
        self.screencast: dict[str, Any] | None = None
        self.connected = False
        self.started_at = time.time()
        self.updated_at = self.started_at
        self.clients: set[asyncio.StreamWriter] = set()
        self.stop_event = asyncio.Event()
        self._flush_task: asyncio.Task[None] | None = None
        self._dirty = False
        self._ipc_task: asyncio.Task[None] | None = None
        self._layout_task: asyncio.Task[None] | None = None
        self._server: asyncio.AbstractServer | None = None
        self._last_socket_error: str | None = None

    # ------------------------------------------------------------ screentime
    def _load_screentime(self) -> dict[str, dict[str, int]]:
        try:
            raw = json.loads(self.screentime_file.read_text(encoding="utf-8"))
            days = raw.get("days") if isinstance(raw, dict) else None
            if isinstance(days, dict):
                return {
                    str(day): {str(app): int(sec) for app, sec in apps.items() if isinstance(sec, (int, float)) and sec > 0}
                    for day, apps in days.items()
                    if isinstance(apps, dict)
                }
        except (FileNotFoundError, OSError, ValueError):
            pass
        return {}

    def _tick_screentime(self, focused: Any, force_save: bool = False, now: float | None = None) -> None:
        if now is None:
            now = time.monotonic()
        dt = now - self._st_last_ts
        self._st_last_ts = now
        today = time.strftime("%Y-%m-%d")
        if self._st_app and 0.0 < dt <= SCREENTIME_GAP:
            # the file keeps whole seconds: carry the fraction over to the next tick
            self._st_carry += dt
            whole = int(self._st_carry)
            if whole:
                self._st_carry -= whole
                day_map = self._st_days.setdefault(today, {})
                day_map[self._st_app] = day_map.get(self._st_app, 0) + whole
        next_app = ""
        if isinstance(focused, dict):
            next_app = str(focused.get("app_id") or focused.get("class") or "").strip().lower()
        if next_app != self._st_app:
            self._st_carry = 0.0
        self._st_app = next_app
        if force_save or (now - self._st_last_save >= 30.0):
            self._st_last_save = now
            # Keep last 14 days to bound file size.
            keys = sorted(self._st_days.keys())[-14:]
            trimmed = {k: self._st_days[k] for k in keys}
            self._st_days = trimmed
            try:
                atomic_write(
                    self.screentime_file,
                    json.dumps({"days": trimmed, "updated_at": int(time.time())}, ensure_ascii=False) + "\n",
                )
            except OSError:
                pass

    # ---------------------------------------------------------------- theme
    def _load_theme(self) -> str:
        try:
            raw = json.loads(self.theme_file.read_text(encoding="utf-8"))
            theme = raw.get("theme") if isinstance(raw, dict) else None
            accent = raw.get("accent") if isinstance(raw, dict) else None
            if isinstance(accent, str) and ACCENT.fullmatch(accent):
                self.accent = accent.upper()
            if theme in THEMES:
                return theme
        except (FileNotFoundError, OSError, ValueError):
            pass
        return DEFAULT_THEME

    def _save_theme(self) -> None:
        atomic_write(self.theme_file, json.dumps({"theme": self.theme, "accent": self.accent}, ensure_ascii=False) + "\n")

    def set_theme(self, theme: str) -> None:
        if theme not in THEMES:
            raise ValueError(f"unknown theme: {theme}")
        if theme == self.theme:
            return
        self.theme = theme
        self._save_theme()
        log(f"theme -> {theme}")
        task = asyncio.create_task(self._apply_borders())
        task.add_done_callback(lambda _: None)
        self._mark_dirty()

    def set_accent(self, color: str) -> None:
        """The wallpaper's accent, for the window borders of Mosaic and Serpantinum."""
        if not ACCENT.fullmatch(color):
            raise ValueError(f"not a #rrggbb colour: {color}")
        color = color.upper()
        if color == self.accent:
            return
        self.accent = color
        self._save_theme()
        if self.theme in ("mosaic", "serp"):
            task = asyncio.create_task(self._apply_borders())
            task.add_done_callback(lambda _: None)

    def toggle_theme(self) -> None:
        try:
            nxt = THEMES[(THEMES.index(self.theme) + 1) % len(THEMES)]
        except ValueError:
            nxt = DEFAULT_THEME
        self.set_theme(nxt)

    async def _apply_borders(self) -> None:
        """Give Umbriel the MephistoOS focus-ring colours of the current theme."""

        def ink(part: float, alpha: str = "FF") -> str:
            """Serpantinum's dark glass: the wallpaper's accent, `part` of its light."""
            rgb = [int(self.accent[i : i + 2], 16) for i in (1, 3, 5)]
            grey = sum(rgb) / 3
            return "#" + "".join(f"{round((c * 0.6 + grey * 0.4) * part):02X}" for c in rgb) + alpha

        colors = {
            # mephistoos.kdl: focus-ring #b3779f, inactive #1a1720; relic takes the gold.
            "classic": ("#B3779FFF", "#1A1720FF", "#1A1720FF"),
            "relic": ("#E5B34BFF", "#2B060DFF", "#2B060DFF"),
            "mephisto": ("#F4742AFF", "#2D2A34FF", "#151319FF"),
            "serp": (f"{self.accent}FF", ink(0.26), ink(0.08)),
            "mosaic": (f"{self.accent}FF", "#3A3F44FF", "#1B1E21FF"),
        }
        focused, unfocused, outer = colors.get(self.theme, colors["classic"])
        tab_colors = {
            "classic": ("#B3779FFF", "#17141FFF", "#262230FF", "#C4B9CEFF"),
            "relic": ("#E5B34BFF", "#1C090EFF", "#2B060DFF", "#E5C9A8FF"),
            "mephisto": ("#F4742AFF", "#0C0606FF", "#181113FF", "#F2E8DEFF"),
            "serp": (f"{self.accent}FF", ink(0.08), ink(0.14), "#F2F0F0FF"),
            "mosaic": (f"{self.accent}FF", "#101418FF", "#1B1E21FF", "#E6EAEEFF"),
        }
        tab_active, tab_active_text, tab_bg, tab_text = tab_colors.get(self.theme, tab_colors["classic"])
        # the overview (Win+Tab): the title plate and its words, the desk's number, the close key
        plate, words, badge, close, tint = {
            "relic": ("#221116FF", "#F4E6CFFF", "#E5B34BFF", "#A61D2BFF", "#12080B70"),
            "mephisto": ("#181113FF", "#F2E8DEFF", "#E09648FF", "#D93B2BFF", "#110C0D70"),
            "serp": (ink(0.14), "#F2F0F0FF", f"{self.accent}FF", "#FF7D8EFF", ink(0.05, "60")),
            "mosaic": ("#1B1E21FF", "#E6EAEEFF", f"{self.accent}FF", "#E5484DFF", "#10141860"),
        }.get(self.theme, ("#E6DABFFF", "#17141FFF", "#7B4FC9FF", "#D8475FFF", "#10101430"))
        for key, value in (
            ("colors.background", plate),
            ("colors.text_primary", words),
            ("colors.overview.badge", badge),
            ("colors.overview.background_tint", tint),
            ("colors.error", close),
            ("colors.border.focused", focused),
            ("colors.border.unfocused", unfocused),
            ("colors.border.outer", outer),
            ("colors.tab_bar.active", tab_active),
            ("colors.tab_bar.active_text", tab_active_text),
            ("colors.tab_bar.background", tab_bg),
            ("colors.tab_bar.text", tab_text),
        ):
            try:
                await self._request({"cmd": "config-set", "args": [key, f'"{value}"']})
            except (TimeoutError, RuntimeError, OSError, ValueError) as error:
                log(f"border colour not set ({key}): {error}")
                continue
        # Serpantinum's windows are rounded like its islands; elsewhere the user's own corners stand
        try:
            await self._request({"cmd": "config-set", "args": ["appearance.corner_radius", "16" if self.theme == "serp" else str(configured_corners())]})
        except (TimeoutError, RuntimeError, OSError, ValueError) as error:
            log(f"corner radius not set: {error}")
        # Mosaic's panels are glass: their own requests for a blur are heard while it is on. Elsewhere
        # the config file decides (the session's says no: nothing there needs it)
        key = "appearance.blur.client_requests"
        try:
            await self._request({"cmd": "config-set", "args": [key, "true"]} if self.theme == "mosaic" else {"cmd": "config-unset", "args": [key]})
        except (TimeoutError, RuntimeError, OSError, ValueError) as error:
            log(f"blur requests not set: {error}")

    # ---------------------------------------------------------------- state
    def snapshot(self) -> dict[str, Any]:
        focused = next((w for w in self.windows if isinstance(w, dict) and w.get("active")), None)
        active = next((w for w in self.workspaces if isinstance(w, dict) and w.get("active")), None)
        return {
            "type": "state",
            "version": STATE_VERSION,
            "adapter_pid": os.getpid(),
            "adapter_started_at": self.started_at,
            "updated_at": self.updated_at,
            "connected": self.connected,
            "theme": self.theme,
            "compositor_theme": self.compositor_theme,
            "keyboard_layouts": self.keyboard_layouts,
            "submap": self.submap,
            "screencast": self.screencast,
            "focused_window": focused,
            "active_workspace": active,
            "windows": self.windows,
            "workspaces": self.workspaces,
            "outputs": self.outputs,
        }

    def _mark_dirty(self) -> None:
        self.updated_at = time.time()
        self._dirty = True
        if self._flush_task is None or self._flush_task.done():
            self._flush_task = asyncio.create_task(self._flush_later())

    async def _flush_later(self) -> None:
        # A change that arrives while a slow client is being served needs another round.
        while self._dirty:
            await asyncio.sleep(BROADCAST_DELAY)
            self._dirty = False
            await self._publish()

    async def _publish(self) -> None:
        snapshot = self.snapshot()
        self._tick_screentime(snapshot.get("focused_window"))
        line = json.dumps(snapshot, ensure_ascii=False, separators=(",", ":")) + "\n"
        payload = line.encode("utf-8")
        # Broadcast to live QML clients first so UI updates incur zero file-I/O latency.
        for writer in list(self.clients):
            try:
                writer.write(payload)
                await asyncio.wait_for(writer.drain(), 0.5)
            except (TimeoutError, ConnectionError, BrokenPipeError, OSError):
                self.clients.discard(writer)
                with contextlib.suppress(Exception):
                    writer.close()
        try:
            atomic_write(self.state_file, line)
        except OSError as error:
            log(f"cannot write state.json: {error}")

    def _set_connected(self, connected: bool, detail: str | None = None) -> None:
        if connected != self.connected or detail != self._last_socket_error:
            self.connected = connected
            self._last_socket_error = detail
            log(detail or f"compositor {'connected' if connected else 'disconnected'}")
            self._mark_dirty()

    # -------------------------------------------------------------- Umbriel
    async def _ipc_loop(self) -> None:
        delay = 0.25
        while not self.stop_event.is_set():
            writer: asyncio.StreamWriter | None = None
            failure = "compositor disconnected"
            try:
                path = find_compositor_socket()
                if path is None:
                    raise FileNotFoundError("Umbriel socket not found")
                reader, writer = await asyncio.wait_for(asyncio.open_unix_connection(path, limit=IPC_LINE_LIMIT), IPC_TIMEOUT)
                request = json.dumps({"cmd": "subscribe", "events": EVENTS}) + "\n"
                writer.write(request.encode("utf-8"))
                await writer.drain()
                self._set_connected(True, "compositor connected")
                task = asyncio.create_task(self._apply_borders())
                task.add_done_callback(lambda _: None)
                delay = 0.25
                while not self.stop_event.is_set():
                    line = await reader.readline()
                    if not line:
                        break
                    self._handle_ipc_line(line)
            except (TimeoutError, FileNotFoundError, ConnectionError, OSError) as error:
                failure = f"compositor unavailable: {error}"
            except ValueError as error:  # readline(): one line over IPC_LINE_LIMIT
                failure = f"compositor sent an unreadable line: {error}"
            except asyncio.CancelledError:
                break
            finally:
                if writer is not None:
                    writer.close()
                    with contextlib.suppress(Exception):
                        await writer.wait_closed()
            self._set_connected(False, failure)
            with contextlib.suppress(asyncio.TimeoutError):
                await asyncio.wait_for(self.stop_event.wait(), delay)
            delay = min(delay * 2, 2.0)

    def _handle_ipc_line(self, raw: bytes) -> None:
        try:
            message = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, ValueError):
            return
        if not isinstance(message, dict):
            return
        event = message.get("event")
        data = message.get("data")
        if event == "windows" and isinstance(data, list):
            self.windows = data
        elif event == "workspaces" and isinstance(data, list):
            self.workspaces = data
        elif event == "outputs" and isinstance(data, list):
            self.outputs = data
        elif event == "theme" and isinstance(data, dict):
            self.compositor_theme = data
        elif event == "keyboard_layout" and isinstance(data, dict):
            self.keyboard_layouts = data
        elif event == "submap":
            if isinstance(data, str):
                self.submap = "" if data in ("", "default", "reset") else data
            elif isinstance(data, dict):
                name = str(data.get("name") or data.get("submap") or "")
                self.submap = "" if name in ("", "default", "reset") else name
            else:
                self.submap = ""
        elif event == "screencast":
            self.screencast = data if isinstance(data, dict) else None
        else:
            return
        self._mark_dirty()

    async def _request(self, request: dict[str, Any], timeout: float = IPC_TIMEOUT) -> Any:
        path = find_compositor_socket()
        if path is None:
            raise RuntimeError("Umbriel socket not found")
        reader, writer = await asyncio.wait_for(asyncio.open_unix_connection(path, limit=IPC_LINE_LIMIT), timeout)
        try:
            writer.write((json.dumps(request, ensure_ascii=False) + "\n").encode("utf-8"))
            await writer.drain()
            line = await asyncio.wait_for(reader.readline(), timeout)
            if not line:
                raise RuntimeError("compositor closed the request connection")
            reply = json.loads(line.decode("utf-8"))
            if not isinstance(reply, dict):
                raise TypeError("malformed compositor reply")
            if "err" in reply:
                raise RuntimeError(str(reply["err"]))
            if "ok" not in reply:
                raise RuntimeError("malformed compositor reply")
            return reply["ok"]
        finally:
            writer.close()
            with contextlib.suppress(Exception):
                await writer.wait_closed()

    def _known_window(self, window_id: str) -> bool:
        return any(isinstance(w, dict) and str(w.get("id")) == window_id for w in self.windows)

    async def _run_action(self, message: dict[str, Any]) -> Any:
        action = message.get("action")
        if action not in ALLOWED_ACTIONS:
            raise ValueError(f"action not allowed: {action}")
        request: dict[str, Any] = {"cmd": "action", "action": action}

        if action in ("workspace-switch", "window-move-to-workspace", "window-move-to-workspace-silent", "column-move-to-workspace"):
            workspace = message.get("workspace")
            if isinstance(workspace, bool) or not isinstance(workspace, (int, str)):
                raise ValueError(f"{action} needs workspace")
            # Umbriel distinguishes a numeric position from a named
            # workspace by the JSON type: "2" is a name, 2 is position 2.
            if isinstance(workspace, str) and workspace.isdecimal():
                workspace = int(workspace)
            if isinstance(workspace, int) and not 1 <= workspace <= 64:
                raise ValueError("workspace position must be 1 to 64")
            request["workspace"] = workspace
            if action in ("window-move-to-workspace", "window-move-to-workspace-silent") and message.get("window") is not None:
                # Umbriel moves the focused window. Select and verify the dragged card first.
                target = str(message["window"])
                if not self._known_window(target):
                    raise ValueError(f"unknown window: {target}")
                await self._request({"cmd": "action", "action": "window-focus", "window": target})
                focused = await self._request({"cmd": "focused-window"})
                if not isinstance(focused, dict) or focused.get("id") != target:
                    raise ValueError("window lost focus before workspace move")
        elif action in ("window-focus", "window-focus-warp", "window-close", "window-kill", "window-minimize", "window-toggle-floating"):
            window_id = message.get("window")
            if window_id is None and action in ("window-close", "window-toggle-floating"):
                focused = self.snapshot().get("focused_window")
                window_id = focused.get("id") if isinstance(focused, dict) else None
            if window_id is None or not str(window_id):
                raise ValueError(f"{action} needs window")
            window_id = str(window_id)
            if not self._known_window(window_id):
                raise ValueError(f"unknown window: {window_id}")
            request["window"] = window_id
        elif action == "window-move-to":
            window_id = str(message.get("window") or "")
            if window_id and not self._known_window(window_id):
                raise ValueError(f"unknown window: {window_id}")
            try:
                x = int(message.get("x", 0))
                y = int(message.get("y", 0))
            except (TypeError, ValueError):
                raise ValueError("window-move-to needs integer x and y")
            request["anchor"] = str(message.get("anchor") or "top_left")
            request["x"] = x
            request["y"] = y
            if window_id:
                request["window"] = window_id
        elif action == "window-set-pinned":
            window_id = str(message.get("window") or "")
            if not window_id or not self._known_window(window_id):
                raise ValueError(f"unknown window: {window_id}")
            desired = bool(message.get("pinned"))
            current = next(
                (bool(w.get("pinned")) for w in self.windows if isinstance(w, dict) and str(w.get("id")) == window_id),
                False,
            )
            if current == desired:
                return True
            await self._request({"cmd": "action", "action": "window-focus", "window": window_id})
            reply = await self._request({"cmd": "action", "action": "window-toggle-pinned"})
            log(f"action window-set-pinned window={window_id} pinned={desired}: ok")
            return reply
        elif action in ("window-modify-width-right", "window-modify-height-down"):
            window_id = str(message.get("window") or "")
            if window_id and not self._known_window(window_id):
                raise ValueError(f"unknown window: {window_id}")
            if window_id:
                await self._request({"cmd": "action", "action": "window-focus", "window": window_id})
            raw_delta = message.get("delta")
            try:
                pixel_delta = float(raw_delta)
            except (TypeError, ValueError):
                raise ValueError(f"{action} needs delta")
            if not pixel_delta:
                return True
            # Umbriel's modify actions resize by a fraction of the output area.
            target = next(
                (w for w in self.windows if isinstance(w, dict) and str(w.get("id")) == window_id),
                None,
            )
            output_name = str(target.get("output") or "") if target else ""
            output = next(
                (o for o in self.outputs if isinstance(o, dict) and str(o.get("name")) == output_name),
                None,
            ) or next((o for o in self.outputs if isinstance(o, dict) and o.get("focused")), None)
            size = 1920.0 if action == "window-modify-width-right" else 1080.0
            if isinstance(output, dict):
                usable = output.get("usable_area") if isinstance(output.get("usable_area"), dict) else {}
                logical = output.get("logical_size") if isinstance(output.get("logical_size"), dict) else {}
                key = "width" if action == "window-modify-width-right" else "height"
                dim = usable.get(key) or logical.get(key)
                if isinstance(dim, (int, float)) and dim > 0:
                    size = float(dim)
            delta = max(-0.9, min(0.9, pixel_delta / size))
            if abs(delta) < 0.0001:
                return True
            request["delta"] = round(delta, 6)
        elif action in FOCUSED_WINDOW_ACTIONS:
            if message.get("window") is not None:
                target = str(message["window"])
                if not self._known_window(target):
                    raise ValueError(f"unknown window: {target}")
                await self._request({"cmd": "action", "action": "window-focus", "window": target})
        elif action == "column-focus-tab":
            index = message.get("index")
            try:
                tab = int(index)
            except (TypeError, ValueError):
                raise ValueError("column-focus-tab needs index")
            if tab < 0:
                raise ValueError("column-focus-tab index must not be negative")
            request["index"] = tab
        elif action == "workspace-set-layout":
            layout = str(message.get("layout", "")).strip()
            if layout not in ("scrolling", "dwindle", "master", "stacking", "toggle"):
                raise ValueError(f"unknown layout: {layout}")
            request["layout"] = layout
        elif action in (
            "scratchpad-toggle",
            "window-toggle-scratchpad",
            "scratchpad-focus-next",
            "scratchpad-window-cycle",
            "scratchpad-window-cycle-previous",
            "scratchpad-window-show-next",
            "scratchpad-window-show-previous",
        ):
            pad = message.get("scratchpad")
            if isinstance(pad, str) and pad.strip():
                request["scratchpad"] = pad.strip()
        elif action == "column-set-display":
            display = str(message.get("display", "")).strip()
            if display not in ("normal", "tabbed"):
                raise ValueError(f"unknown column display: {display}")
            request["display"] = display
        elif action in ("window-modify-width-left", "window-modify-height-up", "window-modify-primary-extent", "window-modify-secondary-extent"):
            try:
                delta = float(message.get("delta"))
            except (TypeError, ValueError):
                raise ValueError(f"{action} needs numeric delta")
            request["delta"] = round(max(-0.9, min(0.9, delta)), 6)
        elif action in ("window-set-primary-extent", "window-set-secondary-extent"):
            try:
                frac = float(message.get("fraction"))
            except (TypeError, ValueError):
                raise ValueError(f"{action} needs numeric fraction")
            if not 0.05 <= frac <= 1.0:
                raise ValueError(f"{action} fraction must be 0.05 to 1.0")
            if message.get("window") is not None:  # Umbriel resizes the focused window
                target = str(message["window"])
                if not self._known_window(target):
                    raise ValueError(f"unknown window: {target}")
                await self._request({"cmd": "action", "action": "window-focus", "window": target})
            request["fraction"] = round(frac, 4)
        elif action == "window-move-by":
            try:
                dx = int(message.get("dx", 0))
                dy = int(message.get("dy", 0))
            except (TypeError, ValueError):
                raise ValueError("window-move-by needs integer dx and dy")
            request["dx"] = dx
            request["dy"] = dy
            wid = str(message.get("window") or "")
            if wid:
                if not self._known_window(wid):
                    raise ValueError(f"unknown window: {wid}")
                request["window"] = wid
        elif action == "workspace-move-to-output":
            dest = str(message.get("destination") or message.get("output") or "").strip()
            if not dest:
                raise ValueError("workspace-move-to-output needs destination")
            request["destination"] = dest
            ws = message.get("workspace")
            if ws is not None and str(ws).strip():
                if isinstance(ws, int) or (isinstance(ws, str) and ws.isdecimal()):
                    request["workspace"] = int(ws)
                else:
                    request["workspace"] = str(ws).strip()
        elif action == "submap":
            name = str(message.get("name") or message.get("submap") or "reset").strip() or "reset"
            request["submap"] = name
        elif action == "window-set-region":
            region = str(message.get("region", "")).strip()
            if region not in ("left", "right", "top", "bottom", "top_left", "top_right", "bottom_left", "bottom_right"):
                raise ValueError(f"unknown region: {region}")
            request["region"] = region
        elif action == "screencast-set-window":
            window_id = message.get("window")
            if window_id not in (None, ""):
                wid = str(window_id)
                if not self._known_window(wid):
                    raise ValueError(f"unknown window: {wid}")
                request["window"] = wid
        elif action == "screencast-set-output":
            output = message.get("output")
            if isinstance(output, str) and output.strip():
                request["output"] = output.strip()
        elif action in ("screencast-clear", "screencast-follow-output", "screencast-follow-stop", "screencast-follow-window", "layout-toggle-split"):
            pass
        elif action in ("spawn", "spawn-floating"):
            command = message.get("command")
            if not isinstance(command, str) or not command.strip():
                raise ValueError(f"{action} needs command")
            request["command"] = command.strip()
        elif action in ("output-toggle", "output-enable", "output-disable", "dpms-off", "dpms-on"):
            output = message.get("output")
            if output is not None:
                if not isinstance(output, str) or not output.strip():
                    raise ValueError(f"{action} needs a valid output name")
                request["output"] = output.strip()
        elif action == "output-sdr-white":
            nits = message.get("nits")
            try:
                value = int(nits)
            except (TypeError, ValueError):
                raise ValueError("output-sdr-white needs nits")
            if value <= 0:
                raise ValueError("output-sdr-white nits must be positive")
            request["nits"] = value
            output = message.get("output")
            if output is not None:
                if not isinstance(output, str) or not output.strip():
                    raise ValueError("output-sdr-white needs a valid output name")
                request["output"] = output.strip()
        elif action.startswith("effect-"):
            name = message.get("name") or message.get("effect")
            pool = message.get("pool")
            window_id = message.get("window")
            output = message.get("output")
            if window_id not in (None, ""):
                window_id = str(window_id)
                if not self._known_window(window_id):
                    raise ValueError(f"unknown window: {window_id}")
            else:
                window_id = ""
            if output is not None and (not isinstance(output, str) or not output.strip()):
                raise ValueError(f"{action} needs a valid output name")
            output = output.strip() if isinstance(output, str) else ""
            if action.endswith("-set"):
                if not isinstance(name, str) or not name.strip():
                    raise ValueError(f"{action} needs name")
                request["effect"] = name.strip()
            elif action.endswith("-cycle") and isinstance(pool, str) and pool.strip():
                request["pool"] = pool.strip()
            if action.startswith(("effect-border-", "effect-window-")) and window_id:
                request["window"] = window_id
            if action.startswith("effect-screen-") and output:
                request["output"] = output
        elif action == "window-restore-minimized":
            pass
        elif action == "session-quit" and bool(message.get("skip_confirmation")):
            request["skip_confirmation"] = True

        reply = await self._request(request)
        detail = f" window={request['window']}" if "window" in request else ""
        log(f"action {action}{detail}: ok")
        return reply

    async def _layout_loop(self) -> None:
        """Poll Umbriel's keyboard layouts so the bar can show RU/EN."""
        while not self.stop_event.is_set():
            try:
                reply = await self._request({"cmd": "keyboard-layouts"})
                if isinstance(reply, dict) and reply != self.keyboard_layouts:
                    self.keyboard_layouts = reply
                    self._mark_dirty()
            except (TimeoutError, RuntimeError, OSError, ValueError):
                pass
            with contextlib.suppress(asyncio.TimeoutError):
                await asyncio.wait_for(self.stop_event.wait(), 15.0)

    async def _screentime_loop(self) -> None:
        while not self.stop_event.is_set():
            with contextlib.suppress(asyncio.TimeoutError):
                await asyncio.wait_for(self.stop_event.wait(), SCREENTIME_TICK)
            self._tick_screentime(self.snapshot()["focused_window"], force_save=self.stop_event.is_set())

    # --------------------------------------------------------------- control
    async def _send(self, writer: asyncio.StreamWriter, message: dict[str, Any]) -> None:
        writer.write((json.dumps(message, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8"))
        await writer.drain()

    async def _handle_client(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        self.clients.add(writer)
        try:
            await self._send(writer, self.snapshot())
            while True:
                try:
                    line = await reader.readline()
                except (ValueError, asyncio.LimitOverrunError):
                    await self._send(writer, {"type": "error", "error": "request too long"})
                    break
                if not line:
                    break
                if len(line) > 65536:
                    await self._send(writer, {"type": "error", "error": "request too long"})
                    break
                try:
                    message = json.loads(line.decode("utf-8"))
                    if not isinstance(message, dict):
                        raise TypeError("object expected")
                    await self._handle_control(message, writer)
                except (ValueError, KeyError, TypeError) as error:
                    await self._send(writer, {"type": "error", "error": str(error)})
                except (TimeoutError, RuntimeError, OSError) as error:
                    await self._send(writer, {"type": "error", "error": str(error)})
        except (ConnectionError, BrokenPipeError):
            pass
        finally:
            self.clients.discard(writer)
            with contextlib.suppress(Exception):
                writer.close()
                await writer.wait_closed()

    async def _handle_control(self, message: dict[str, Any], writer: asyncio.StreamWriter) -> None:
        kind = message.get("type")
        if kind == "get-state":
            await self._send(writer, self.snapshot())
        elif kind == "ping":
            await self._send(writer, {"type": "pong", "time": time.time()})
        elif kind == "theme-set":
            self.set_theme(str(message.get("theme")))
            await self._send(writer, {"type": "ack", "request": "theme-set", "theme": self.theme})
        elif kind == "accent-set":
            self.set_accent(str(message.get("color")))
            await self._send(writer, {"type": "ack", "request": "accent-set", "color": self.accent})
        elif kind == "theme-toggle":
            self.toggle_theme()
            await self._send(writer, {"type": "ack", "request": "theme-toggle", "theme": self.theme})
        elif kind == "action":
            action = str(message.get("action"))
            try:
                await self._run_action(message)
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": action, "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": action})
        elif kind == "config-set":
            key = str(message.get("key", "")).strip()
            value = str(message.get("value", "")).strip()
            if not key or not value:
                await self._send(writer, {"type": "error", "request": "config-set", "error": "key and value required"})
                return
            try:
                await self._request({"cmd": "config-set", "args": [key, value]})
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": "config-set", "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": "config-set", "key": key})
        elif kind == "config-unset":
            key = str(message.get("key", "")).strip()
            if not key:
                await self._send(writer, {"type": "error", "request": "config-unset", "error": "key required"})
                return
            try:
                await self._request({"cmd": "config-unset", "args": [key]})
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": "config-unset", "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": "config-unset", "key": key})
        elif kind == "output-create":
            name = str(message.get("name", "")).strip()
            mode = str(message.get("mode", "")).strip()
            if not name:
                await self._send(writer, {"type": "error", "request": "output-create", "error": "name required"})
                return
            args = [name, mode] if mode else [name]
            try:
                await self._request({"cmd": "output-create", "args": args})
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": "output-create", "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": "output-create", "name": name})
        elif kind == "config-get":
            key = str(message.get("key", "")).strip()
            if not key:
                await self._send(writer, {"type": "error", "request": "config-get", "error": "key required"})
                return
            try:
                data = await self._request({"cmd": "config-get", "args": [key]})
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": "config-get", "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": "config-get", "key": key, "data": data})
        elif kind in ("color-status", "tearing-status", "effects-status", "global-shortcuts", "input-capture-permissions"):
            cmd_map = {
                "color-status": "color",
                "tearing-status": "tearing",
                "effects-status": "effects",
                "global-shortcuts": "global-shortcuts",
                "input-capture-permissions": "input-capture-permissions",
            }
            try:
                data = await self._request({"cmd": cmd_map[kind]})
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": kind, "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": kind, "data": data})
        elif kind == "global-shortcuts-configure":
            try:
                await self._request({"cmd": "global-shortcuts-configure"})
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": kind, "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": kind})
        elif kind in ("global-shortcuts-revoke", "input-capture-revoke"):
            target = str(message.get("target") or message.get("application") or message.get("id") or "").strip()
            if not target:
                await self._send(writer, {"type": "error", "request": kind, "error": "target required"})
                return
            try:
                await self._request({"cmd": kind, "args": [target]})
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": kind, "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": kind, "target": target})
        elif kind == "output-destroy":
            name = str(message.get("name", "")).strip()
            if not name:
                await self._send(writer, {"type": "error", "request": "output-destroy", "error": "name required"})
                return
            try:
                await self._request({"cmd": "output-destroy", "args": [name]})
            except (TimeoutError, ValueError, RuntimeError, OSError) as error:
                await self._send(writer, {"type": "error", "request": "output-destroy", "error": str(error)})
                return
            await self._send(writer, {"type": "ack", "request": "output-destroy", "name": name})
        else:
            await self._send(writer, {"type": "error", "error": f"unknown message type: {kind}"})

    # ------------------------------------------------------------------ run
    async def run(self) -> None:
        self.state_dir.mkdir(parents=True, exist_ok=True, mode=0o700)
        os.chmod(self.state_dir, 0o700)
        if self.control_socket.exists():
            probe = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            try:
                probe.connect(str(self.control_socket))
            except OSError:
                self.control_socket.unlink()
            else:
                probe.close()
                raise SystemExit(f"adapter already running on {self.control_socket}")
            finally:
                probe.close()
        self._server = await asyncio.start_unix_server(
            self._handle_client, path=str(self.control_socket), limit=2**20
        )
        os.chmod(self.control_socket, 0o600)
        log(f"control socket {self.control_socket}")
        log(f"state file {self.state_file}")
        # Publish an initial state immediately so a client that connects before
        # Umbriel is up still sees the theme and a disconnected flag.
        await self._publish()
        self._ipc_task = asyncio.create_task(self._ipc_loop())
        self._layout_task = asyncio.create_task(self._layout_loop())
        screentime_task = asyncio.create_task(self._screentime_loop())
        await self.stop_event.wait()
        log("stopping")
        await screentime_task  # its last tick saves the file
        if self._ipc_task is not None:
            self._ipc_task.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await self._ipc_task
        if self._layout_task is not None:
            self._layout_task.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await self._layout_task
        for writer in list(self.clients):
            with contextlib.suppress(Exception):
                writer.close()
        if self._server is not None:
            self._server.close()
            await self._server.wait_closed()
        with contextlib.suppress(FileNotFoundError):
            self.control_socket.unlink()


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--state-dir",
        type=Path,
        default=default_state_dir(),
        help="directory for state.json, theme.json and control.sock",
    )
    parser.add_argument("--socket", type=Path, help="control socket path (default: STATE_DIR/control.sock)")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    control_socket = args.socket or (args.state_dir / "control.sock")

    async def runner() -> None:
        adapter = Adapter(args.state_dir.resolve(), control_socket.resolve())
        loop = asyncio.get_running_loop()
        for signum in (signal.SIGINT, signal.SIGTERM):
            with contextlib.suppress(NotImplementedError):
                loop.add_signal_handler(signum, adapter.stop_event.set)
        await adapter.run()

    try:
        asyncio.run(runner())
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
