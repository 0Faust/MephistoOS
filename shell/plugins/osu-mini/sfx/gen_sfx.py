#!/usr/bin/env python3
"""Synthesise original MIT-licensed rhythm SFX for the osu-mini plugin.

Generates hit.wav, perfect.wav, miss.wav, and break.wav (44.1 kHz, 16-bit mono PCM)
using pure standard-library math so the plugin carries no third-party or unattributed
audio files.
"""
from __future__ import annotations

import math
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent


def write_wav(path: Path, samples: list[float]) -> None:
    frames = bytearray()
    for s in samples:
        clamped = max(-1.0, min(1.0, s))
        frames.extend(struct.pack("<h", int(clamped * 32767)))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(RATE)
        wf.writeframes(frames)


def synth_hit() -> list[float]:
    # Crisp percussive woodblock-like click (~70 ms)
    n = int(RATE * 0.070)
    out = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 58.0)
        freq = 1280.0 * math.exp(-t * 28.0) + 420.0
        tone = math.sin(2.0 * math.pi * freq * t) + 0.35 * math.sin(2.0 * math.pi * freq * 2.02 * t)
        click = math.sin(2.0 * math.pi * 3200.0 * t) * math.exp(-t * 220.0)
        out.append(0.55 * env * tone + 0.25 * click)
    return out


def synth_perfect() -> list[float]:
    # Bright harmonic sparkle chime (~120 ms)
    n = int(RATE * 0.120)
    out = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 30.0)
        s = (
            0.55 * math.sin(2.0 * math.pi * 1046.5 * t)
            + 0.35 * math.sin(2.0 * math.pi * 1568.0 * t)
            + 0.25 * math.sin(2.0 * math.pi * 2093.0 * t)
        )
        attack = min(1.0, i / (RATE * 0.003))
        out.append(0.55 * attack * env * s)
    return out


def synth_miss() -> list[float]:
    # Soft muted low thud (~140 ms)
    n = int(RATE * 0.140)
    out = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 22.0)
        freq = 210.0 * math.exp(-t * 6.0) + 75.0
        s = math.sin(2.0 * math.pi * freq * t) + 0.25 * math.sin(2.0 * math.pi * freq * 1.49 * t)
        out.append(0.55 * env * s)
    return out


def synth_break() -> list[float]:
    # Descending combo-break sweep (~220 ms)
    n = int(RATE * 0.220)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 11.0)
        freq = 440.0 * math.exp(-t * 6.5) + 90.0
        phase += 2.0 * math.pi * freq / RATE
        s = 0.65 * math.sin(phase) + 0.25 * math.sin(phase * 1.5)
        out.append(0.55 * env * s)
    return out


def main() -> None:
    write_wav(OUT / "hit.wav", synth_hit())
    write_wav(OUT / "perfect.wav", synth_perfect())
    write_wav(OUT / "miss.wav", synth_miss())
    write_wav(OUT / "break.wav", synth_break())


if __name__ == "__main__":
    main()
