#!/usr/bin/env python3
"""The MephistoOS Y2K sound pack, synthesised on the spot (no samples, no licences).

  y2k-sounds.py <dir> [name…]  writes startup notify error click shutdown
                               wallpaper open toggle screenshot volume windowClose,
                               the input and system ones clickRight key (+ key2 key3,
                               typing variety) windowOpen workspace lock unlock usbIn
                               usbOut harp, the window modes' desktopOn desktopOff,
                               the taskbar wheel's windowCycle, the windows thrown
                               between desks' deskCrash (+ deskCrash2 deskCrash3)
                               deskKnock (+ deskKnock2) deskDrop deskFly deskSlide
                               as .ogg
                               (.wav without ffmpeg) and the pip voicePip and the
                               harp's strings harp1…16 as .wav, prints JSON

Chimes are FM bells and detuned triangle pads with a small echo, levelled to
about -6 dBFS peak and at most -20 dBFS RMS so they sit under music and voice.
The voice's pips are quieter still (LOUDNESS): they play once per letter,
a whole sentence of square waves at chime level was deafening.
The pack's version goes into <dir>/.version; the shell regenerates older packs.
"""
import json
import os
import shutil
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100


def t_axis(sec):
    return np.arange(int(sec * RATE)) / RATE


def env(n, attack=0.005, release=0.2, sec=None):
    t = np.arange(n) / RATE
    total = n / RATE
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    r = np.clip((total - t) / max(release, 1e-4), 0, 1)
    return a * r


def bell(freq, sec, index=2.0, ratio=3.5, decay=4.0):
    t = t_axis(sec)
    mod = np.sin(2 * np.pi * freq * ratio * t) * index * np.exp(-t * decay * 1.5)
    return np.sin(2 * np.pi * freq * t + mod) * np.exp(-t * decay)


def tri(freq, sec, detune=0.0):
    t = t_axis(sec)
    out = np.zeros_like(t)
    for d in (-detune, 0.0, detune):
        ph = (freq * (1 + d) * t) % 1.0
        out += 2 * np.abs(2 * ph - 1) - 1
    return out / 3


def square(freq, sec):
    t = t_axis(sec)
    return np.sign(np.sin(2 * np.pi * freq * t))


def place(buf, sound, at):
    i = int(at * RATE)
    end = min(len(buf), i + len(sound))
    buf[i:end] += sound[:end - i]


def echo(x, delay=0.18, fb=0.35, taps=4):
    out = x.copy()
    d = int(delay * RATE)
    for k in range(1, taps + 1):
        shifted = np.zeros_like(x)
        shifted[d * k:] = x[:len(x) - d * k] if d * k < len(x) else 0
        out += shifted * fb ** k
    return out


def note(n):
    """MIDI note -> Hz"""
    return 440.0 * 2 ** ((n - 69) / 12)


def level(x, peak_db=-6.0, rms_db=-20.0):
    """peak at peak_db, then turned down until the RMS is at most rms_db
    (a square wave at -6 dBFS peak is ~12 dB louder than a bell at -6)"""
    m = np.max(np.abs(x)) or 1.0
    x = x / m * 10 ** (peak_db / 20)
    rms = float(np.sqrt(np.mean(x * x))) or 1.0
    cap = 10 ** (rms_db / 20)
    return x * (cap / rms) if rms > cap else x


# RMS ceilings, dBFS: a voice speaks under everything else
LOUDNESS = {"voicePip": -25.0, "key": -27.0, "key2": -27.0, "key3": -27.0, "clickRight": -22.0, "workspace": -24.0,
            "desktopOn": -24.0, "desktopOff": -24.0, "windowCycle": -30.0,
            "deskCrash": -11.0, "deskCrash2": -11.0, "deskCrash3": -11.0,
            "deskKnock": -13.0, "deskKnock2": -13.0, "deskDrop": -24.0, "deskFly": -22.0, "deskSlide": -20.0}
# peaks, dBFS: the harp's strings ring together (a glissando stacks them)
PEAKS = {"harp%d" % (i + 1): -10.0 for i in range(16)}
PEAKS.update({"deskCrash": -1.0, "deskCrash2": -1.0, "deskCrash3": -1.0, "deskKnock": -1.5, "deskKnock2": -1.5})
PACK_VERSION = "19"


def startup():
    # soft pad (Cmaj9 → Fmaj7/C) under a rising bell arpeggio and a sparkle
    sec = 2.6
    buf = np.zeros(int(sec * RATE))
    for n in (48, 55, 64, 67, 71, 74):
        pad = tri(note(n), sec, detune=0.004) * env(int(sec * RATE), attack=0.35, release=1.2)
        buf += pad * 0.16
    for i, n in enumerate((72, 76, 79, 83, 86, 88)):
        place(buf, bell(note(n), 1.4, index=1.6, decay=3.2) * 0.5, 0.12 + i * 0.11)
    for i, n in enumerate((96, 100, 103)):
        place(buf, bell(note(n), 0.5, index=0.8, decay=8) * 0.25, 1.05 + i * 0.07)
    return echo(buf, 0.21, 0.3)


def notify():
    sec = 0.9
    buf = np.zeros(int(sec * RATE))
    place(buf, bell(note(88), 0.7, index=1.2, decay=6), 0.0)
    place(buf, bell(note(83), 0.8, index=1.2, decay=5), 0.13)
    return echo(buf, 0.12, 0.25, 2)


def error():
    sec = 0.45
    t = t_axis(sec)
    f = 220 * np.exp(-t * 3.0)
    ph = np.cumsum(f) / RATE
    x = np.sign(np.sin(2 * np.pi * ph)) * 0.6 + np.sin(2 * np.pi * ph * 0.5) * 0.4
    return x * env(len(t), 0.003, 0.25)


def click():
    sec = 0.035
    t = t_axis(sec)
    return np.sin(2 * np.pi * 2400 * t) * np.exp(-t * 180)


def shutdown():
    sec = 1.8
    buf = np.zeros(int(sec * RATE))
    for i, n in enumerate((88, 84, 79, 76, 72, 67)):
        place(buf, bell(note(n), 1.0, index=1.4, decay=3.8) * 0.55, i * 0.13)
    pad = tri(note(48), sec, detune=0.003) * env(int(sec * RATE), 0.2, 1.3) * 0.2
    return echo(buf + pad, 0.22, 0.28)


def noise(sec, seed=1):
    return np.random.default_rng(seed).uniform(-1, 1, int(sec * RATE))


def lowpass(x, cutoff):
    # one-pole, enough to take the fizz off noise
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def wallpaper():
    # a shimmer: rising bell arpeggio with glitter on top
    sec = 1.2
    buf = np.zeros(int(sec * RATE))
    for i, n in enumerate((79, 84, 88, 91, 96)):
        place(buf, bell(note(n), 0.8, index=1.0, decay=5.5) * 0.5, i * 0.07)
    rng = np.random.default_rng(7)
    for k in range(9):
        place(buf, bell(note(98 + rng.integers(0, 10)), 0.25, index=0.5, decay=14) * 0.18, 0.3 + k * 0.05)
    return echo(buf, 0.11, 0.3, 3)


def open_():
    sec = 0.32
    buf = np.zeros(int(sec * RATE))
    place(buf, bell(note(79), 0.25, index=0.6, decay=12) * 0.6, 0.0)
    place(buf, bell(note(86), 0.28, index=0.6, decay=11) * 0.6, 0.05)
    return buf


def toggle():
    sec = 0.07
    t = t_axis(sec)
    f = 1900 * np.exp(-t * 9)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 60)


def screenshot():
    # a little shutter: two filtered clicks
    sec = 0.3
    buf = np.zeros(int(sec * RATE))
    for at, seed in ((0.0, 3), (0.085, 4)):
        n = noise(0.05, seed) * np.exp(-t_axis(0.05) * 90)
        place(buf, lowpass(n, 3500) * 0.9, at)
    place(buf, bell(note(96), 0.2, index=0.4, decay=16) * 0.25, 0.12)
    return buf


def volume():
    sec = 0.05
    t = t_axis(sec)
    return np.sin(2 * np.pi * 1320 * t) * np.exp(-t * 90)


def window_close():
    sec = 0.4
    buf = np.zeros(int(sec * RATE))
    place(buf, bell(note(84), 0.3, index=0.7, decay=10) * 0.55, 0.0)
    place(buf, bell(note(77), 0.35, index=0.7, decay=9) * 0.55, 0.08)
    return buf


def click_right():
    # lower than the left click, and doubled: "tik-tik"
    sec = 0.07
    buf = np.zeros(int(sec * RATE))
    t = t_axis(0.03)
    tick = np.sin(2 * np.pi * 1700 * t) * np.exp(-t * 200)
    place(buf, tick, 0.0)
    place(buf, tick * 0.6, 0.032)
    return buf


def key(variant=0):
    # a soft typewriter tick: a short band of noise and a little body; three
    # variants so fast typing does not sound like a machine gun
    cut, body, seed = ((4200, 520, 11), (3600, 470, 12), (4800, 580, 13))[variant]
    sec = 0.045
    t = t_axis(sec)
    n = lowpass(noise(sec, seed), cut) * np.exp(-t * 160)
    thump = np.sin(2 * np.pi * body * t) * np.exp(-t * 120) * 0.5
    return n + thump


def window_open():
    # window_close turned around: two bells going up
    sec = 0.4
    buf = np.zeros(int(sec * RATE))
    place(buf, bell(note(77), 0.3, index=0.7, decay=10) * 0.55, 0.0)
    place(buf, bell(note(84), 0.35, index=0.7, decay=9) * 0.55, 0.07)
    return buf


def workspace():
    # a soft swish: noise through a sweeping low-pass
    sec = 0.22
    t = t_axis(sec)
    n = noise(sec, 21)
    out = np.zeros_like(n)
    for i, cut in enumerate(np.linspace(900, 5200, 8)):
        a, b = int(i * len(n) / 8), int((i + 1) * len(n) / 8)
        out[a:b] = lowpass(n, cut)[a:b]
    return out * np.sin(np.pi * t / sec) ** 2


def desktop_mode(up):
    # the windows float up (Desktop) or settle into the Strip's columns: a quick 8-bit arpeggio,
    # up a C major chord or down it, the last note held a little
    notes = [72, 76, 79, 84] if up else [84, 79, 76, 72]
    step, last = 0.055, 0.16
    buf = np.zeros(int((step * 3 + last) * RATE))
    for i, n in enumerate(notes):
        sec = last if i == 3 else step
        tone = pulse(note(n), note(n), sec, duty=0.25 if up else 0.5)
        place(buf, tone * env(len(tone), 0.002, sec * 0.6) * 0.5, i * step)
    return buf


def window_cycle():
    # the wheel brings the next of an app's windows forward (the taskbar): one soft 8-bit blip
    sec = 0.045
    tone = pulse(note(84), note(88), sec, duty=0.25)
    return tone * env(len(tone), 0.002, sec * 0.5) * 0.4


def lock():
    # a little padlock: a click and a falling fifth
    sec = 0.5
    buf = np.zeros(int(sec * RATE))
    place(buf, lowpass(noise(0.02, 31), 3000) * np.exp(-t_axis(0.02) * 200) * 0.8, 0.0)
    place(buf, bell(note(79), 0.35, index=0.9, decay=8) * 0.5, 0.03)
    place(buf, bell(note(72), 0.45, index=0.9, decay=7) * 0.5, 0.14)
    return buf


def unlock():
    # the padlock opens: a rising arpeggio with a sparkle on top
    sec = 0.6
    buf = np.zeros(int(sec * RATE))
    for i, n in enumerate((72, 76, 79, 84)):
        place(buf, bell(note(n), 0.4, index=0.8, decay=8) * 0.45, i * 0.06)
    place(buf, bell(note(96), 0.25, index=0.5, decay=14) * 0.2, 0.26)
    return echo(buf, 0.1, 0.2, 2)


def usb_in():
    # a device plugged in: "da-ding" going up — a soft knock, then a fifth and an octave
    # on bells over a short triangle pad, the way old systems greeted a new device
    sec = 0.75
    buf = np.zeros(int(sec * RATE))
    place(buf, lowpass(noise(0.025, 41), 1800) * np.exp(-t_axis(0.025) * 160) * 0.5, 0.0)
    place(buf, bell(note(67), 0.45, index=1.1, decay=7) * 0.55, 0.01)
    place(buf, bell(note(74), 0.5, index=1.0, decay=6) * 0.5, 0.11)
    place(buf, bell(note(79), 0.55, index=0.9, decay=5.5) * 0.45, 0.2)
    pad = tri(note(55), 0.45, detune=0.003) * env(int(0.45 * RATE), attack=0.04, release=0.3)
    place(buf, pad * 0.18, 0.08)
    return echo(buf, 0.13, 0.22, 2)


def usb_out():
    # unplugged: the same three bells falling, duller, with a little click of the plug
    sec = 0.7
    buf = np.zeros(int(sec * RATE))
    place(buf, bell(note(79), 0.4, index=0.8, decay=8) * 0.45, 0.0)
    place(buf, bell(note(74), 0.45, index=0.8, decay=7) * 0.5, 0.1)
    place(buf, bell(note(67), 0.5, index=0.9, decay=6) * 0.55, 0.2)
    place(buf, lowpass(noise(0.02, 43), 2400) * np.exp(-t_axis(0.02) * 200) * 0.35, 0.21)
    return lowpass(echo(buf, 0.13, 0.2, 2), 5200)


def pulse(freq_start, freq_end, sec, duty=0.25):
    t = t_axis(sec)
    f = freq_start * (freq_end / freq_start) ** (t / sec)
    ph = np.cumsum(f) / RATE % 1.0
    return np.where(ph < duty, 1.0, -1.0)


def crunch8(x, levels=16, hold=4):
    """8-bit grit: 4-bit amplitude steps and ~11 kHz sample-and-hold"""
    x = np.repeat(x[::hold], hold)[:len(x)]
    return np.round(x * levels / 2) / (levels / 2)


def pip(freq, duty, sec, drop):
    t = t_axis(sec)
    x = pulse(freq, freq * drop, sec, duty)
    # 8-bit steps, then the fizz taken off: a raw square pip hurts at any volume
    return lowpass(crunch8(x * np.exp(-t * 18) * env(len(t), 0.002, 0.012)), 3800)


def voice_pip():
    # Undertale-style pip, one per letter: a bright, short 1/4-duty square
    return pip(880, 0.25, 0.045, 0.97)


# the harp menu's strings (modules/background/HarpLook): C Lydian up from middle C, a bright
# mode (the raised fourth), the first string — by the pillar, the longest — the lowest
HARP = (60, 62, 64, 66, 67, 69, 71, 72, 74, 76, 78, 79, 81, 83, 84, 86)


def pluck(freq, seed=1):
    """a plucked string (Karplus–Strong): a burst of soft noise in a delay line one period
    long, averaged with itself on every pass — the highs die first and the string rings out.
    Plucked by a finger, not a pick (the burst low-passed), a third of the way along (a
    comb thins those harmonics), the soundboard's warmth under it (its fundamental); the
    low strings ring longer (to -60 dB in ~2.6 s, the top one in ~1 s)"""
    t60 = 2.6 - 1.6 * min(1.0, max(0.0, (freq - 260) / 900))
    sec = min(2.2, t60 * 0.7 + 0.35)
    n = int(sec * RATE)
    p = max(2, int(round(RATE / freq - 0.5)))      # the averaging adds half a sample
    g = 10 ** (-3 * (p + 0.5) / RATE / t60)
    y = np.zeros(n + p + 1)
    burst = lowpass(noise((p + 1) / RATE, seed), 2600)[:p + 1]
    y[:len(burst)] = burst - burst.mean()
    k = p + 1
    while k < len(y):
        # a period at a time: every sample of it reads the period before
        i = np.arange(k, min(len(y), k + p))
        y[i] = g * 0.5 * (y[i - p] + y[i - p - 1])
        k += p
    y = y[:n]
    b = max(1, int(round(p * 0.3)))
    y[b:] = y[b:] - 0.6 * y[:-b]
    t = t_axis(sec)
    body = np.sin(2 * np.pi * freq * t) * np.exp(-t * 6.9 / t60) * 0.35 * np.max(np.abs(y))
    return echo((y + body) * env(n, 0.002, 0.3), 0.11, 0.18, 2)


def harp_string(i):
    return pluck(note(HARP[i]), seed=40 + i)


def harp():
    # the preview in Settings: a glissando up all sixteen, as the menu plays it when it
    # opens (one string every 34 ms), from the strings as levelled; turned down only if
    # they pile up past -3 dBFS
    notes = [level(harp_string(i), PEAKS["harp%d" % (i + 1)], LOUDNESS.get("harp%d" % (i + 1), -20.0)) for i in range(16)]
    buf = np.zeros(int((0.034 * 15 + max(len(x) for x in notes) / RATE) * RATE))
    for i, x in enumerate(notes):
        place(buf, x, i * 0.034)
    m = np.max(np.abs(buf)) or 1.0
    return buf * min(1.0, 10 ** (-3 / 20) / m)


def desk_crash(v=0):
    """a far window slams into the top of the screen and the monitor breaks (angel-niri's
    desk throw): a hard click, a heavy body falling from 120 to 42 Hz driven into saturation (so
    the bass is heard on small speakers too) over a long sub tail, the glass cracking in a
    burst of sharp ticks, then the panel dying — a thin crackle and a mains buzz stuttering in
    the broken screen's 70 ms steps; `v` picks one of three takes"""
    sec = 1.9
    buf = np.zeros(int(sec * RATE))
    rng = np.random.default_rng(40 + v)
    pitch = (1.0, 0.9, 1.1)[v % 3]
    # the click
    z = noise(0.012, 90 + v)
    place(buf, (z - lowpass(z, 2500)) * np.exp(-t_axis(0.012) * 400) * 1.4, 0.0)
    # the body, saturated, and the sub under it
    t = t_axis(1.1)
    f = (42 + 80 * np.exp(-t * 18)) * pitch
    body = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 3.2)
    place(buf, np.tanh(body * 3.0) * 0.9, 0.0)
    ts = t_axis(1.4)
    place(buf, np.sin(2 * np.pi * 38 * pitch * ts) * np.exp(-ts * 2.4) * np.clip(ts / 0.01, 0, 1) * 0.55, 0.0)
    place(buf, lowpass(noise(0.18, 70 + v), 700) * np.exp(-t_axis(0.18) * 22) * 1.5, 0.0)
    # the glass: sharp ticks running out in the first 80 ms, a few late ones
    for k in range(26):
        at = rng.uniform(0.0, 0.08) if k < 20 else rng.uniform(0.1, 0.5)
        n = rng.uniform(0.002, 0.006)
        z = noise(n, 200 + 13 * v + k)
        place(buf, (z - lowpass(z, 5000)) * np.exp(-t_axis(n) * 900) * rng.uniform(0.3, 0.8), at)
    # the panel: crackle and buzz, under it all
    for k in range(40):
        at = 0.06 + rng.exponential(0.25)
        if at > 1.4:
            continue
        f0 = rng.uniform(2500, 7000)
        n = rng.uniform(0.004, 0.014)
        place(buf, pulse(f0, f0 * 0.8, n, 0.5) * np.exp(-t_axis(n) * 220) * rng.uniform(0.05, 0.16), at)
    bt = t_axis(1.3)
    buzz = lowpass(np.sign(np.sin(2 * np.pi * 100 * bt)), 600)
    gate = np.repeat(rng.uniform(0, 1, int(1.3 / 0.07) + 2) > 0.35, int(0.07 * RATE))[:len(bt)]
    place(buf, buzz * gate * np.exp(-bt * 2.4) * 0.16, 0.08)
    return np.tanh(buf * 1.3)


def desk_knock(v=0):
    """a window from the next desk slams into its place: a hit with weight but nothing breaking —
    a click, a body falling from 140 to 50 Hz driven into saturation over a short sub, a plastic
    slap and its small rattle"""
    sec = 0.8
    buf = np.zeros(int(sec * RATE))
    pitch = 1.0 + 0.08 * v
    z = noise(0.01, 120 + v)
    place(buf, (z - lowpass(z, 2500)) * np.exp(-t_axis(0.01) * 450) * 1.1, 0.0)
    t = t_axis(0.6)
    f = (50 + 90 * np.exp(-t * 22)) * pitch
    place(buf, np.tanh(np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 5.5) * 3.0) * 0.9, 0.0)
    ts = t_axis(0.7)
    place(buf, np.sin(2 * np.pi * 45 * pitch * ts) * np.exp(-ts * 4.5) * np.clip(ts / 0.01, 0, 1) * 0.45, 0.0)
    place(buf, lowpass(noise(0.08, 30 + 3 * v), 1600) * np.exp(-t_axis(0.08) * 45) * 1.4, 0.0)
    place(buf, lowpass(noise(0.04, 31 + 3 * v), 2400) * np.exp(-t_axis(0.04) * 80) * 0.35, 0.07 + 0.01 * v)
    return np.tanh(buf * 1.2)


def desk_fly():
    """a window flying up from below: a whoosh rising and swelling into its hit"""
    sec = 0.34
    n = int(sec * RATE)
    t = t_axis(sec)
    x = noise(sec, 57)
    cut = 300 + 3200 * (t / sec) ** 2
    y = np.empty(n)
    acc = 0.0
    for i in range(n):
        a = np.exp(-2 * np.pi * cut[i] / RATE)
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y * (t / sec) ** 1.6 * np.clip((sec - t) / 0.015, 0, 1)


def desk_slide():
    """a window sliding on over the screen after its hit, braking: a dry scrape catching and
    letting go (stick-slip) in a band of noise, fading as it stops"""
    sec = 0.75
    n = int(sec * RATE)
    t = t_axis(sec)
    rng = np.random.default_rng(61)
    hi = lowpass(noise(sec, 61), 2600)
    band = hi - lowpass(hi, 700)
    grit = np.repeat(rng.uniform(0.25, 1.0, int(sec / 0.012) + 2), int(0.012 * RATE))[:n]
    speed = np.clip(1 - t / sec, 0, 1) ** 1.4
    rumble = lowpass(noise(sec, 62), 240) * 0.6
    y = (band * grit * (0.4 + 0.6 * speed) + rumble) * speed
    return y * np.clip(t / 0.01, 0, 1)


def desk_drop():
    """a window drops off the bottom to its desk: a short falling whoosh"""
    sec = 0.5
    n = int(sec * RATE)
    t = t_axis(sec)
    x = noise(sec, 55)
    cut = 2600 * np.exp(-t * 5) + 250
    y = np.empty(n)
    acc = 0.0
    for i in range(n):
        a = np.exp(-2 * np.pi * cut[i] / RATE)
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y * np.sin(np.pi * np.minimum(1, t / sec)) ** 1.5


SOUNDS = {"startup": startup, "notify": notify, "error": error, "click": click, "shutdown": shutdown,
          "wallpaper": wallpaper, "open": open_, "toggle": toggle, "screenshot": screenshot, "volume": volume,
          "windowClose": window_close, "voicePip": voice_pip,
          "clickRight": click_right, "key": key, "key2": lambda: key(1), "key3": lambda: key(2),
          "windowOpen": window_open, "workspace": workspace, "lock": lock, "unlock": unlock,
          "usbIn": usb_in, "usbOut": usb_out, "harp": harp,
          "desktopOn": lambda: desktop_mode(True), "desktopOff": lambda: desktop_mode(False),
          "windowCycle": window_cycle,
          "deskCrash": desk_crash, "deskCrash2": lambda: desk_crash(1), "deskCrash3": lambda: desk_crash(2),
          "deskKnock": desk_knock, "deskKnock2": lambda: desk_knock(1), "deskDrop": desk_drop,
          "deskFly": desk_fly, "deskSlide": desk_slide}
SOUNDS.update({"harp%d" % (i + 1): (lambda i=i: harp_string(i)) for i in range(16)})
# played by QtMultimedia's SoundEffect, which only takes .wav
WAV_ONLY = {"voicePip"} | {"harp%d" % (i + 1) for i in range(16)}
# levelled already (the harp's glissando: its strings as they are)
AS_IS = {"harp"}


def write_wav(path, x):
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    stereo = np.repeat(pcm[:, None], 2, axis=1)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(stereo.tobytes())


def main():
    default_out = Path(os.environ.get("MEPHISTO_DATA_DIR") or (Path.home() / ".local/share/mephistoos")) / "sounds/y2k"
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else default_out
    out.mkdir(parents=True, exist_ok=True)
    ffmpeg = shutil.which("ffmpeg")
    made = {}
    only = set(sys.argv[2:])
    for name, fn in SOUNDS.items():
        if only and name not in only:
            continue
        x = fn() if name in AS_IS else level(fn(), PEAKS.get(name, -6.0), LOUDNESS.get(name, -20.0))
        wav = out / (name + ".wav")
        write_wav(wav, x)
        if ffmpeg and name not in WAV_ONLY:
            ogg = out / (name + ".ogg")
            r = subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5", str(ogg)])
            if r.returncode == 0:
                wav.unlink()
                made[name] = str(ogg)
                continue
        made[name] = str(wav)
    if not only:
        # what older versions of the pack had and this one has not
        for old in out.iterdir():
            if old.suffix in (".ogg", ".wav") and old.stem not in SOUNDS:
                old.unlink()
        (out / ".version").write_text(PACK_VERSION + "\n")
    print(json.dumps({"ok": True, "sounds": made}))


if __name__ == "__main__":
    main()
