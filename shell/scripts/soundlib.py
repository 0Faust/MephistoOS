#!/usr/bin/env python3
"""Shared synthesis helpers for MephistoOS's generated sound packs.

classic-sounds.py and pc2k-sounds.py share this small numpy-only toolkit so both
generators are self-contained and runnable on a fresh checkout.
"""
from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

RATE = 48000


def t_axis(sec: float) -> np.ndarray:
    """Sample times for `sec` seconds (length int(sec * RATE))."""
    n = int(sec * RATE)
    return np.arange(n, dtype=float) / RATE


def _n(sec_or_n) -> int:
    return max(0, int(round(float(sec_or_n) * RATE)))


def env(n: int, attack: float, release: float) -> np.ndarray:
    """Linear attack/release envelope, `attack` and `release` in seconds."""
    out = np.ones(max(0, int(n)), dtype=float)
    if out.size == 0:
        return out
    a = min(out.size, _n(attack)) if attack > 0 else 0
    r = min(out.size, _n(release)) if release > 0 else 0
    if a > 0:
        out[:a] *= np.linspace(0.0, 1.0, a, endpoint=False)
    if r > 0:
        out[-r:] *= np.linspace(1.0, 0.0, r)
    return out


def fade(x, ms: float) -> np.ndarray:
    """Fade the beginning and end of `x` over `ms` milliseconds."""
    y = np.array(x, dtype=float, copy=True)
    n = y.size
    f = min(_n(ms / 1000.0), n // 2)
    if f > 0:
        ramp = np.linspace(0.0, 1.0, f, endpoint=False)
        y[:f] *= ramp
        y[-f:] *= ramp[::-1]
    return y


def place(buf: np.ndarray, sound, at: float) -> np.ndarray:
    """Add `sound` into `buf` starting at `at` seconds (clipped to the buffer)."""
    if buf.size == 0:
        return buf
    s = np.asarray(sound, dtype=float)
    start = int(round(float(at) * RATE))
    if start < 0:
        s = s[-start:]
        start = 0
    if start >= buf.size or s.size == 0:
        return buf
    n = min(s.size, buf.size - start)
    buf[start:start + n] += s[:n]
    return buf


def noise(sec: float, seed: int = 0) -> np.ndarray:
    """Seeded uniform white noise in [-1, 1]."""
    rng = np.random.default_rng(int(seed))
    return rng.uniform(-1.0, 1.0, int(sec * RATE))


def _spectrum(x, fn):
    y = np.asarray(x, dtype=float)
    if y.size == 0:
        return y
    spec = np.fft.rfft(y)
    freqs = np.fft.rfftfreq(y.size, 1.0 / RATE)
    return np.fft.irfft(spec * fn(freqs), n=y.size)


def onepole(x, cutoff: float) -> np.ndarray:
    """One-pole low-pass with cutoff in Hz (frequency-domain exact response)."""
    cutoff = max(1.0, float(cutoff))
    return _spectrum(x, lambda f: 1.0 / (1.0 + 1j * f / cutoff))


def lowpass(x, cutoff: float, order: int = 1) -> np.ndarray:
    """Butterworth-magnitude low-pass of the given order."""
    cutoff = max(1.0, float(cutoff))
    order = max(1, int(order))
    return _spectrum(x, lambda f: 1.0 / np.sqrt(1.0 + (f / cutoff) ** (2 * order)))


def band(x, lo: float, hi: float, order: int = 1) -> np.ndarray:
    """Butterworth-magnitude band-pass between lo and hi Hz."""
    lo = max(1.0, float(lo))
    hi = max(lo, float(hi))
    order = max(1, int(order))

    def gain(f):
        hp = np.where(f > 0, 1.0 / np.sqrt(1.0 + (lo / np.maximum(f, 1e-9)) ** (2 * order)), 0.0)
        lp = 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
        return hp * lp

    return _spectrum(x, gain)


def resonator(x, freq: float, q: float = 8.0) -> np.ndarray:
    """Resonant band-pass around `freq` Hz with quality factor `q`."""
    freq = max(1.0, float(freq))
    q = max(0.1, float(q))
    width = freq / q

    def gain(f):
        return 1.0 / np.sqrt(1.0 + ((f - freq) / width) ** 2)

    return _spectrum(x, gain)


def room(x, mix: float = 0.15) -> np.ndarray:
    """Small deterministic room ambience: mix in a short decaying-noise tail."""
    y = np.asarray(x, dtype=float)
    if y.size == 0:
        return y
    rng = np.random.default_rng(7)
    tail_n = min(y.size, int(0.28 * RATE))
    tail = rng.standard_normal(tail_n) * np.exp(-np.arange(tail_n) / (0.055 * RATE))
    tail /= max(1e-9, np.sqrt(np.sum(tail ** 2)))
    n = y.size
    ir = np.zeros(n)
    ir[:tail_n] = tail
    wet = np.fft.irfft(np.fft.rfft(y) * np.fft.rfft(ir), n=n)
    dry_rms = max(1e-9, np.sqrt(np.mean(y ** 2)))
    wet_rms = max(1e-9, np.sqrt(np.mean(wet ** 2)))
    wet *= dry_rms / wet_rms
    mix = max(0.0, min(1.0, float(mix)))
    return (1.0 - mix) * y + mix * wet


def master(x) -> np.ndarray:
    """Final bus: float array with DC removed."""
    y = np.asarray(x, dtype=float)
    if y.size == 0:
        return y
    y = np.nan_to_num(y, nan=0.0, posinf=0.0, neginf=0.0)
    return y - float(np.mean(y))


def level(x, peak_db: float, rms_db: float | None = None) -> np.ndarray:
    """Scale to `peak_db` dBFS, then cap RMS at `rms_db` dBFS when given."""
    y = np.asarray(x, dtype=float).copy()
    peak = float(np.max(np.abs(y))) if y.size else 0.0
    if peak > 0:
        y *= (10.0 ** (peak_db / 20.0)) / peak
    if rms_db is not None and y.size:
        rms = float(np.sqrt(np.mean(y ** 2)))
        cap = 10.0 ** (rms_db / 20.0)
        if rms > cap and rms > 0:
            y *= cap / rms
    return y


def write_wav(path, x) -> None:
    """Write mono 16-bit PCM WAV."""
    y = np.clip(np.asarray(x, dtype=float), -1.0, 1.0)
    pcm = np.round(y * 32767.0).astype("<i2")
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
