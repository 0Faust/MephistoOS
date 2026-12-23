#!/usr/bin/env python3
"""Thin a fast (4–8 kHz) mouse down in games, only while one is running.

While a game runs ($XDG_RUNTIME_DIR/mephistoos-game-mode/state says "game"), grab the real mouse
and replay it through a uinput copy, motion summed into at most RATE reports a second. Buttons
and the wheel go through at once, and motion waits at most 1/RATE s. Game over → ungrab, the
mouse is raw again.

A mouse MephistoOS's device driver can set (scripts/devices.py: LAMZU's 8K dongle) is not
thinned at all: its own polling rate goes down to RATE for the game and back after it. Nothing
then sits between the mouse and the game — no grab, no uinput copy, no wait for the next slot.

    mouse-coalesce.py [--rate 2000] [--device /dev/input/by-id/...-event-mouse]

Without --rate it is MephistoOS's setting (settings.json gaming.mouseRate, Settings → Mouse →
The mouse in games), read each time a game starts: 0 = leave the mouse alone.
Without --device: the first USB mouse (/dev/input/by-id/*-event-mouse), narrowed by
gaming.mouseDevice (a part of its by-id name). The mouse and /dev/uinput need the input group
and write access to /dev/uinput. The user service: scripts/mouse-coalesce.service, installed
and switched by scripts/features.py set mouse on|off.
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import select
import signal
import struct
import sys
import time
from pathlib import Path

import evdev
from evdev import ecodes as e

HOME = Path.home()
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
STATE_FILE = RUNTIME / "mephistoos-game-mode/state"
DEVICE_GLOB = "/dev/input/by-id/*-event-mouse"
SETTINGS = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (HOME / ".config/mephistoos")) / "settings.json"
SCRIPT_DIR = Path(__file__).resolve().parent
# the rate the mouse had before the game: put back after it, even across a crash or a restart
HW_SAVED = STATE_FILE.parent / "mouse-rate.json"
EVENT = struct.Struct("llHHi")  # struct input_event on 64-bit


def gaming() -> dict:
    try:
        g = json.loads(SETTINGS.read_text(encoding="utf-8")).get("gaming", {})
        return g if isinstance(g, dict) else {}
    except (OSError, ValueError):
        return {}


def setting_rate() -> int:
    """MephistoOS's gaming.mouseRate (0 = off)"""
    try:
        return int(gaming().get("mouseRate") or 0)
    except (ValueError, TypeError):
        return 0


def in_game(state: Path) -> bool:
    """mephisto-game-mode.py writes "game" here while a game (or the esports profile) runs."""
    try:
        return state.read_text(encoding="utf-8").strip() == "game"
    except OSError:
        return False


def find_device(path: str | None) -> str | None:
    if path:
        return path if os.path.exists(path) else None
    hits = sorted(glob.glob(DEVICE_GLOB))
    # the one picked in MephistoOS (gaming.mouseDevice: a part of its by-id name) — a keyboard
    # with a mouse interface of its own (Hall-effect ones) is an "event-mouse" too
    want = str(gaming().get("mouseDevice") or "").replace(" ", "_")
    if want:
        hits = [h for h in hits if want in os.path.basename(h)] or hits
    return hits[0] if hits else None


def hw_set(hz: int, down: bool = False) -> int | None:
    """Set the mouse's own polling rate through MephistoOS's driver (down: only when it is
    faster); the rate it had before. None: no mouse the driver can set to hz — thinned here
    instead. Raises when one is there but did not take it (asleep)."""
    if str(SCRIPT_DIR) not in sys.path:
        sys.path.insert(0, str(SCRIPT_DIR))
    try:
        import devices
    except Exception:
        return None
    try:
        connected, _, _ = devices.scan()
    except Exception:
        return None
    dev = next((d for d in connected if d.get("kind") == "mouse" and d.get("access") == "ok" and not d.get("fake")), None)
    if dev is None:
        return None
    try:
        s = devices.open_session(dev, devices.registry.load_all()[0], writes=True)
    except devices.DeviceError as err:
        if err.code in ("range", "readonly", "unknown"):
            return None
        raise
    try:
        before = int(s.load()["pollingRate"])
        if before > hz or (before < hz and not down):
            s.set_setting("pollingRate", hz)
        return before
    except devices.DeviceError as err:
        # a rate this mouse doesn't have, or a mouse without one: not the driver's to do
        if err.code in ("range", "readonly", "unknown"):
            return None
        raise
    except (KeyError, TypeError, ValueError):
        return None
    finally:
        s.close()


def hw_restore() -> bool:
    """Put back the rate saved at the game's start; True when there is nothing left to put back."""
    try:
        rate = int(json.loads(HW_SAVED.read_text(encoding="utf-8"))["rate"])
    except (OSError, ValueError, KeyError, TypeError):
        HW_SAVED.unlink(missing_ok=True)
        return True
    try:
        hw_set(rate)
    except Exception as err:
        print(f"mouse-coalesce: the mouse's {rate} Hz not put back yet: {err}", file=sys.stderr, flush=True)
        return False
    HW_SAVED.unlink(missing_ok=True)
    print(f"mouse-coalesce: the mouse is at {rate} Hz again", file=sys.stderr, flush=True)
    return True


def hw_game(rate: int, state: Path) -> bool:
    """The game, with the mouse's own rate at `rate`; False: no such mouse, thin it here."""
    while in_game(state):
        try:
            before = hw_set(rate, down=True)
        except Exception as err:
            # asleep (it sleeps after seconds unmoved): it is not flooding anyone then — try again
            print(f"mouse-coalesce: the mouse did not take {rate} Hz yet: {err}", file=sys.stderr, flush=True)
            time.sleep(2)
            continue
        if before is None:
            return False
        if before > rate and not HW_SAVED.exists():
            HW_SAVED.parent.mkdir(parents=True, exist_ok=True)
            HW_SAVED.write_text(json.dumps({"rate": before}), encoding="utf-8")
        print(f"mouse-coalesce: the mouse itself {before} → {min(before, rate)} Hz", file=sys.stderr, flush=True)
        while in_game(state):
            time.sleep(0.5)
        break
    while not hw_restore():
        if in_game(state):
            break
        time.sleep(1)
    return True


def coalesce(dev: evdev.InputDevice, ui: evdev.UInput, period: float, state: Path) -> None:
    """Replay dev into ui until the game state is gone (or the mouse is unplugged)."""
    fd = dev.fd
    dx = dy = 0
    frame: list[tuple[int, int, int]] = []
    next_emit = 0.0
    state_check = 0.0
    buf = b""

    def flush(now: float, extra: list[tuple[int, int, int]]) -> None:
        nonlocal dx, dy, next_emit
        if not (dx or dy or extra):
            return
        if dx:
            ui.write(e.EV_REL, e.REL_X, dx)
        if dy:
            ui.write(e.EV_REL, e.REL_Y, dy)
        for etype, code, value in extra:
            ui.write(etype, code, value)
        ui.syn()
        dx = dy = 0
        next_emit = now + period

    while True:
        now = time.monotonic()
        if now >= state_check:
            if not in_game(state):
                if dx or dy:
                    flush(now, [])
                return
            state_check = now + 0.5
        pending = dx or dy
        timeout = max(0.0, next_emit - now) if pending else max(0.0, state_check - now)
        ready, _, _ = select.select([fd], [], [], timeout)
        now = time.monotonic()
        if not ready:
            if pending:
                flush(now, [])
            continue
        data = os.read(fd, EVENT.size * 256)  # OSError (ENODEV) when unplugged → caller
        if not data:
            raise OSError("device closed")
        buf += data
        n = len(buf) - len(buf) % EVENT.size
        chunk, buf = buf[:n], buf[n:]
        for off in range(0, n, EVENT.size):
            _, _, etype, code, value = EVENT.unpack_from(chunk, off)
            if etype == e.EV_SYN:
                if code == e.SYN_DROPPED:
                    frame.clear()
                    continue
                if code != e.SYN_REPORT:
                    continue
                other = [ev for ev in frame if ev[0] != e.EV_REL or ev[1] not in (e.REL_X, e.REL_Y)]
                for etype2, code2, value2 in frame:
                    if etype2 == e.EV_REL and code2 == e.REL_X:
                        dx += value2
                    elif etype2 == e.EV_REL and code2 == e.REL_Y:
                        dy += value2
                frame.clear()
                if other or now >= next_emit:
                    flush(now, other)
            elif etype != e.EV_MSC:
                frame.append((etype, code, value))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--rate", type=int, default=None, help="max motion reports a second in games, 0 = off (default: MephistoOS's setting)")
    ap.add_argument("--device", help=f"evdev node (default: first of {DEVICE_GLOB})")
    ap.add_argument("--state", type=Path, default=STATE_FILE, help="coalesce while this file says game")
    args = ap.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        run(args)
    finally:
        if HW_SAVED.exists():
            hw_restore()


def run(args) -> None:
    while True:
        if not in_game(args.state):
            if HW_SAVED.exists():
                hw_restore()
            time.sleep(0.5)
            continue
        rate = setting_rate() if args.rate is None else args.rate
        if rate <= 0:
            time.sleep(2)
            continue
        if not args.device and hw_game(rate, args.state):
            continue
        period = 1.0 / rate
        path = find_device(args.device)
        if not path:
            time.sleep(2)
            continue
        dev = ui = None
        try:
            dev = evdev.InputDevice(path)
            ui = evdev.UInput.from_device(dev, name=f"{dev.name} ({rate} Hz)")
            dev.grab()
            print(f"mouse-coalesce: {dev.name} → {rate} Hz", file=sys.stderr, flush=True)
            coalesce(dev, ui, period, args.state)
            print("mouse-coalesce: raw again", file=sys.stderr, flush=True)
        except OSError as err:
            print(f"mouse-coalesce: {path}: {err}", file=sys.stderr, flush=True)
            time.sleep(2)
        finally:
            if dev is not None:
                try:
                    dev.ungrab()
                except OSError:
                    pass
                dev.close()
            if ui is not None:
                ui.close()


if __name__ == "__main__":
    main()
