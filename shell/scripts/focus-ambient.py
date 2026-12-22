#!/usr/bin/env python3
"""Procedural ambient audio generator for MephistoOS Focus Mode 2.0.

Streams lightweight stereo 16-bit PCM into PipeWire (`pw-cat`) or PulseAudio (`paplay`).
Modes: rain | fire | brown
"""
from __future__ import annotations

import array
import math
import random
import shutil
import signal
import subprocess
import sys

RATE = 22050
CHUNK = 2048


def _open_player(volume: float) -> subprocess.Popen[bytes]:
    vol = max(0.05, min(1.0, volume))
    if shutil.which("pw-cat"):
        cmd = [
            "pw-cat",
            "--playback",
            "--raw",
            "--rate",
            str(RATE),
            "--channels",
            "2",
            "--format",
            "s16",
            "--volume",
            f"{vol:.2f}",
            "--media-name",
            "MephistoOS Focus Ambient",
            "-",
        ]
    elif shutil.which("paplay"):
        cmd = [
            "paplay",
            "--raw",
            f"--rate={RATE}",
            "--channels=2",
            "--format=s16le",
            f"--volume={int(vol * 65536)}",
            "--client-name=MephistoOS Focus Ambient",
        ]
    else:
        raise RuntimeError("Neither pw-cat nor paplay found")
    return subprocess.Popen(cmd, stdin=subprocess.PIPE)


def _stream(mode: str, volume: float) -> None:
    proc = _open_player(volume)
    assert proc.stdin is not None

    running = True

    def _stop(_sig: int, _frame: object) -> None:
        nonlocal running
        running = False

    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)

    # Filter state (left / right)
    bl = br = 0.0
    lpl = lpr = 0.0
    crack_l = crack_r = 0.0
    phase = 0.0
    rng = random.Random()
    uniform = rng.uniform

    try:
        while running and proc.poll() is None:
            buf = array.array("h")
            append = buf.append
            for i in range(CHUNK):
                wl = uniform(-1.0, 1.0)
                wr = uniform(-1.0, 1.0)

                if mode == "brown":
                    bl = (bl + 0.035 * wl) * 0.985
                    br = (br + 0.035 * wr) * 0.985
                    sl = bl * 2.2
                    sr = br * 2.2
                elif mode == "fire":
                    # Deep hearth rumble
                    bl = (bl + 0.04 * wl) * 0.975
                    br = (br + 0.04 * wr) * 0.975
                    # Slow flame breath
                    breath = 0.72 + 0.28 * math.sin(phase)
                    phase += 0.00028
                    # Occasional warm crackles
                    if uniform(0.0, 1.0) < 0.00055:
                        amp = uniform(0.35, 0.95)
                        if uniform(0.0, 1.0) < 0.5:
                            crack_l += amp
                        else:
                            crack_r += amp
                    crack_l *= 0.84
                    crack_r *= 0.84
                    sl = bl * 2.6 * breath + crack_l * wl * 0.75
                    sr = br * 2.6 * breath + crack_r * wr * 0.75
                else:
                    # Rain: soft low-passed noise + gentle stereo swells + soft drops
                    swell = 0.78 + 0.22 * math.sin(phase)
                    phase += 0.00015
                    lpl = lpl * 0.76 + wl * 0.24
                    lpr = lpr * 0.76 + wr * 0.24
                    bl = (bl + 0.03 * wl) * 0.98
                    br = (br + 0.03 * wr) * 0.98
                    if uniform(0.0, 1.0) < 0.0009:
                        drop = uniform(0.15, 0.45)
                        if i & 1:
                            crack_l += drop
                        else:
                            crack_r += drop
                    crack_l *= 0.88
                    crack_r *= 0.88
                    sl = (lpl * 0.42 + bl * 1.4) * swell + crack_l * 0.35
                    sr = (lpr * 0.42 + br * 1.4) * swell + crack_r * 0.35

                il = max(-32000, min(32000, int(sl * 14000)))
                ir = max(-32000, min(32000, int(sr * 14000)))
                append(il)
                append(ir)

            proc.stdin.write(buf.tobytes())
            proc.stdin.flush()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
    finally:
        try:
            proc.stdin.close()
        except OSError:
            pass
        proc.terminate()
        try:
            proc.wait(timeout=1.5)
        except subprocess.TimeoutExpired:
            proc.kill()


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else "rain"
    if mode not in ("rain", "fire", "brown"):
        mode = "rain"
    vol = float(sys.argv[2]) if len(sys.argv) > 2 else 0.38
    _stream(mode, vol)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
