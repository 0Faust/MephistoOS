#!/usr/bin/env python3
"""Report a lone tap of the Meta (Super) key, like the Windows Start key.

Prints "tap" when Meta is pressed and released within --max-ms with no other
key, mouse button or wheel in between; holding Meta or using it as a modifier
(Mod+Space, Mod+drag, …) never triggers. For the shortcut sheet shown while Meta
is held alone (services/KeySheet) it also prints "down" when Meta goes down by
itself, "spoil" when anything else happens while it is down and "up" when it is
released — the shell times the hold. niri has no binds for a bare modifier,
so this reads evdev devices directly (needs the `input` group).

Performance: pointer devices (1000Hz mice/touchpads) are only registered in the
evdev selector while Meta is physically held down, eliminating idle mouse-move
wakeups (0.0% CPU at rest).

Privacy: no key codes are stored, logged or printed; the only state kept is
"Meta is down" and "something else happened while it is down". Devices are
opened read-only and never grabbed.
"""
import argparse
import os
import selectors
import sys
import time

try:
    import evdev
    from evdev import ecodes
except ImportError:
    print("noevdev", flush=True)
    sys.exit(2)

META = {ecodes.KEY_LEFTMETA, ecodes.KEY_RIGHTMETA}


def say(word):
    print(word, flush=True)


def device_role(device):
    """Return 'kbd' if device has Meta/keys, 'ptr' if pointer-only, else None."""
    caps = set(device.capabilities().get(ecodes.EV_KEY, []))
    if META & caps or ecodes.KEY_A in caps:
        return "kbd"
    if ecodes.BTN_LEFT in caps:
        return "ptr"
    return None


class Detector:
    """Lone Meta tap state machine; knows nothing about which keys are pressed."""

    def __init__(self, limit):
        self.limit = limit
        self.down_at = None     # monotonic time Meta went down
        self.spoiled = False    # anything else happened while Meta was down

    def meta_down(self, now, combo):
        """True when Meta went down by itself (a hold may begin)."""
        if self.down_at is None:
            self.down_at = now
            self.spoiled = combo
            return not combo
        self.spoiled = self.spoiled or combo
        return False

    def other(self):
        """True the first time a lone Meta gets spoiled."""
        if self.down_at is not None and not self.spoiled:
            self.spoiled = True
            return True
        if self.down_at is not None:
            self.spoiled = True
        return False

    def meta_up(self, now):
        if self.down_at is None:
            return False
        tap = not self.spoiled and now - self.down_at <= self.limit
        self.down_at = None
        return tap


def main(argv=None, stop_event=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--max-ms", type=int, default=400)
    args = parser.parse_args(argv)
    detector = Detector(max(100, min(2000, args.max_ms)) / 1000)

    selector = selectors.DefaultSelector()
    keyboards = {}
    pointers = {}
    ptr_watching = False
    ignored = set()
    denied = False
    last_scan = 0.0

    def _unreg(device):
        try:
            selector.unregister(device)
        except (KeyError, ValueError):
            pass

    def drop(path):
        device = keyboards.pop(path, None) or pointers.pop(path, None)
        if device is None:
            return
        _unreg(device)
        try:
            device.close()
        except OSError:
            pass

    def set_pointer_watch(on):
        nonlocal ptr_watching
        if on == ptr_watching:
            return
        ptr_watching = on
        for path, dev in list(pointers.items()):
            if on:
                # Drain stale mouse-move events accumulated while Meta was up
                try:
                    while dev.read_one() is not None:
                        pass
                except BlockingIOError:
                    pass
                except OSError:
                    drop(path)
                    continue
                try:
                    selector.register(dev, selectors.EVENT_READ)
                except (KeyError, ValueError):
                    pass
            else:
                _unreg(dev)

    def rescan():
        nonlocal denied
        seen = set()
        blocked = 0
        for path in evdev.list_devices():
            seen.add(path)
            if path in keyboards or path in pointers or path in ignored:
                continue
            try:
                device = evdev.InputDevice(path)
            except PermissionError:
                blocked += 1
                continue
            except OSError:
                continue
            role = device_role(device)
            if role is None:
                device.close()
                ignored.add(path)
                continue
            if role == "kbd":
                keyboards[path] = device
                selector.register(device, selectors.EVENT_READ)
            else:
                pointers[path] = device
                if ptr_watching:
                    selector.register(device, selectors.EVENT_READ)
        ignored.intersection_update(seen)
        for path in list(keyboards) + list(pointers):
            if path not in seen:
                drop(path)
        if not keyboards and not blocked:
            try:
                if any(name.startswith("event") for name in os.listdir("/dev/input")):
                    blocked = 1
            except OSError:
                pass
        if blocked and not keyboards and not denied:
            denied = True
            say("noperm")

    say("ready")
    while not (stop_event is not None and stop_event.is_set()):
        now = time.monotonic()
        scan_every = 30.0 if denied else (15.0 if not keyboards else 10.0)
        if now - last_scan > scan_every:
            rescan()
            last_scan = now
        if not keyboards:
            if stop_event is not None:
                stop_event.wait(10.0 if denied else 3.0)
            else:
                time.sleep(10.0 if denied else 3.0)
            continue
        for key, _ in selector.select(timeout=1.0 if stop_event is not None else 5.0):
            device = key.fileobj
            try:
                events = list(device.read())
            except OSError:
                drop(device.path)
                continue
            for event in events:
                if event.type == ecodes.EV_KEY and event.code in META:
                    if event.value == 1:
                        try:
                            combo = bool(set(device.active_keys()) - META)
                        except OSError:
                            combo = False
                        if detector.meta_down(time.monotonic(), combo):
                            set_pointer_watch(True)
                            say("down")
                    elif event.value == 0:
                        held = detector.down_at is not None
                        if detector.meta_up(time.monotonic()):
                            say("tap")
                        if held:
                            set_pointer_watch(False)
                            say("up")
                elif (
                    (event.type == ecodes.EV_KEY and event.value == 1)
                    or (event.type == ecodes.EV_REL and event.code in (ecodes.REL_WHEEL, ecodes.REL_HWHEEL))
                ) and detector.other():
                    set_pointer_watch(False)
                    say("spoil")
    for path in list(keyboards) + list(pointers):
        drop(path)
    selector.close()


if __name__ == "__main__":
    try:  # go away together with the shell, even on its SIGKILL (stand restarts left copies behind)
        import ctypes
        import signal
        ctypes.CDLL(None).prctl(1, signal.SIGTERM)  # PR_SET_PDEATHSIG
    except (OSError, AttributeError):
        pass
    try:
        main()
    except KeyboardInterrupt:
        pass
