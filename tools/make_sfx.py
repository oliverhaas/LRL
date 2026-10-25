#!/usr/bin/env python3
"""Synthesize the game's sound effects into assets/sfx/*.wav (mono, 44.1 kHz, 16 bit).

Run: python3 tools/make_sfx.py
Everything is made here from oscillators and noise; there are no recorded samples.
"""
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sfx"
rng = np.random.default_rng(7)


def t_axis(sec):
    return np.arange(int(SR * sec)) / SR


def env(n, attack=0.01, release=0.1):
    e = np.ones(n)
    a = max(1, int(SR * attack))
    r = max(1, int(SR * release))
    e[:a] = np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return e


def osc(freq, kind="sine"):
    """freq: array of instantaneous frequency in Hz."""
    phase = 2 * np.pi * np.cumsum(freq) / SR
    if kind == "sine":
        return np.sin(phase)
    if kind == "saw":
        return 2 * ((phase / (2 * np.pi)) % 1.0) - 1
    if kind == "square":
        return np.sign(np.sin(phase))
    raise ValueError(kind)


def lowpass(x, hz, order=2):
    b, a = signal.butter(order, hz / (SR / 2), "low")
    return signal.lfilter(b, a, x)


def bandpass(x, lo, hi, order=2):
    b, a = signal.butter(order, [lo / (SR / 2), hi / (SR / 2)], "band")
    return signal.lfilter(b, a, x)


def save(name, x, gain=0.9):
    x = np.asarray(x, dtype=float)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * gain
    OUT.mkdir(parents=True, exist_ok=True)
    wavfile.write(OUT / f"{name}.wav", SR, (x * 32767).astype(np.int16))


def horn_car():
    t = t_axis(0.55)
    f = np.ones_like(t)
    x = osc(440 * f, "square") + osc(554 * f, "square")
    x = lowpass(x, 2200, 4)
    return x * env(len(t), 0.01, 0.06)


def horn_truck():
    t = t_axis(1.3)
    wob = 1 + 0.004 * np.sin(2 * np.pi * 5 * t)
    x = osc(185 * wob, "saw") + osc(233 * wob, "saw") + 0.6 * osc(277 * wob, "saw")
    x = lowpass(x, 1400, 4)
    return np.tanh(2.2 * x) * env(len(t), 0.03, 0.15)


def trumpet():
    t = t_axis(1.5)
    n = len(t)
    pitch = np.interp(t, [0, 0.12, 0.5, 1.1, 1.5], [260, 620, 720, 560, 380])
    pitch *= 1 + 0.06 * np.sin(2 * np.pi * 9 * t)
    x = osc(pitch, "saw") + 0.4 * osc(pitch * 2.01, "saw")
    x = bandpass(x, 500, 2600, 2) + 0.3 * bandpass(rng.normal(size=n), 900, 3000)
    return np.tanh(2.5 * x) * env(n, 0.05, 0.35)


def siren():
    t = t_axis(2.2)
    f = 950 + 350 * np.sin(2 * np.pi * 1.0 * t - np.pi / 2)
    x = osc(f) + 0.3 * osc(f * 2)
    return x * env(len(t), 0.05, 0.2)


def poof():
    t = t_axis(0.6)
    n = len(t)
    noise = lowpass(rng.normal(size=n), 1800, 2)
    thump = osc(np.interp(t, [0, 0.3], [140, 50])) * np.exp(-t * 9)
    return (noise * np.exp(-t * 7) + 1.2 * thump) * env(n, 0.005, 0.1)


def crash():
    t = t_axis(1.0)
    n = len(t)
    thump = osc(np.interp(t, [0, 0.2], [120, 45])) * np.exp(-t * 7)
    clang = sum(osc(np.full(n, f)) * np.exp(-t * d) for f, d in [(523, 6), (1187, 8), (1733, 11), (2611, 14)])
    noise = lowpass(rng.normal(size=n), 4000, 2) * np.exp(-t * 14)
    return (2.0 * thump + 0.35 * clang + 0.9 * noise) * env(n, 0.002, 0.2)


def boing():
    t = t_axis(0.9)
    f = 180 + 260 * np.exp(-t * 4) * (1 + 0.5 * np.sin(2 * np.pi * 14 * t))
    x = osc(f) + 0.25 * osc(f * 2)
    return x * np.exp(-t * 3.2) * env(len(t), 0.003, 0.1)


def screech():
    t = t_axis(0.9)
    n = len(t)
    x = bandpass(rng.normal(size=n), 2200, 3600, 3)
    x += 0.4 * osc(2800 + 120 * np.sin(2 * np.pi * 23 * t))
    return x * env(n, 0.02, 0.3)


def win():
    notes = [523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5]
    lens = [0.12, 0.12, 0.12, 0.28, 0.12, 0.5]
    parts = []
    for f, ln in zip(notes, lens):
        t = t_axis(ln)
        x = osc(np.full(len(t), f)) + 0.3 * osc(np.full(len(t), f * 2)) + 0.15 * osc(np.full(len(t), f * 3))
        parts.append(x * np.exp(-t * 5) * env(len(t), 0.005, 0.03))
    return np.concatenate(parts)


def tick(f0):
    t = t_axis(0.25)
    x = osc(np.full(len(t), f0)) + 0.4 * osc(np.full(len(t), f0 * 1.5))
    return x * np.exp(-t * 18) * env(len(t), 0.002, 0.05)


def step():
    t = t_axis(0.12)
    n = len(t)
    x = lowpass(rng.normal(size=n), 900, 2) * np.exp(-t * 45)
    return x * env(n, 0.002, 0.03)


def whoosh():
    t = t_axis(1.1)
    n = len(t)
    noise = rng.normal(size=n)
    centre = np.interp(t, [0, 0.5, 1.1], [300, 1500, 500])
    out = np.zeros(n)
    block = 1024
    for i in range(0, n, block):
        c = centre[i]
        out[i:i + block] = bandpass(noise[i:i + block + 512], c * 0.7, c * 1.3)[:len(out[i:i + block])]
    return lowpass(out, 3000) * np.sin(np.pi * t / t[-1]) ** 2


def engine_loop():
    # one second, all partials whole-numbered so the loop has no click
    t = t_axis(1.0)
    n = len(t)
    x = sum(a * osc(np.full(n, f), "saw") for f, a in [(46, 1.0), (92, 0.5), (138, 0.25)])
    x = lowpass(x, 600, 2)
    wobble = 1 + 0.15 * np.sin(2 * np.pi * 7 * t)
    noise = lowpass(rng.normal(size=n), 400) * 0.3
    return (x * wobble + noise)


def reverse_beep():
    # one second, two beeps; whole-numbered partials so the loop has no click
    t = t_axis(1.0)
    n = len(t)
    tone = osc(np.full(n, 1250), "square") * 0.6 + osc(np.full(n, 2500), "sine") * 0.4
    gate = ((t % 0.5) < 0.24).astype(float)
    gate = lowpass(gate, 200, 1)
    return lowpass(tone, 4000) * gate


def city_loop():
    sec = 8.0
    t = t_axis(sec)
    n = len(t)
    brown = np.cumsum(rng.normal(size=n))
    brown = signal.detrend(brown)
    x = lowpass(brown, 300, 2) * 0.02 + lowpass(rng.normal(size=n), 2500) * 0.15
    # crossfade the tail into the head so it loops
    fade = int(SR * 1.0)
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
    return x[:-fade]


def bell():
    """A bicycle bell: two quick rings, each a few hammer strikes on a ringing metal dome."""
    t = t_axis(1.3)
    x = np.zeros_like(t)
    partials = [(1.0, 1.0, 5.0), (1.47, 0.6, 7.0), (2.09, 0.4, 10.0), (2.56, 0.25, 13.0)]
    for start in [0.0, 0.035, 0.07, 0.3, 0.335, 0.37]:
        k = t >= start
        u = t[k] - start
        hit = np.zeros_like(u)
        for ratio, amp, decay in partials:
            hit += amp * np.sin(2 * np.pi * 2350 * ratio * u) * np.exp(-u * decay)
        x[k] += hit
    return x * env(len(t), 0.001, 0.2)


def quack():
    """Two duck quacks: a nasal buzz that drops in pitch."""
    parts = []
    for f0, ln in [(330, 0.17), (300, 0.2)]:
        t = t_axis(ln)
        f = f0 * (1.0 - 0.35 * t / ln)
        x = osc(f, "saw") + 0.5 * osc(f * 2.0, "square")
        x = bandpass(x, 700, 1900, 2) + 0.3 * bandpass(x, 2400, 3200, 2)
        parts.append(x * env(len(t), 0.01, 0.06))
        parts.append(np.zeros(int(SR * 0.08)))
    return np.concatenate(parts)


def pop():
    """A soap bubble bursting: a tiny click and a quick falling blip."""
    t = t_axis(0.09)
    blip = osc(1900 * np.exp(-t * 30.0)) * np.exp(-t * 60.0)
    click = rng.standard_normal(len(t)) * np.exp(-t * 400.0)
    click = signal.lfilter(*signal.butter(2, 2500 / (SR / 2), "high"), click)
    return blip + 0.6 * click


def whistle():
    """The steam whistle of a steamroller: a breathy chord that swells and fades."""
    t = t_axis(1.4)
    wobble = 1.0 + 0.004 * np.sin(2 * np.pi * 5.0 * t)
    x = sum(a * osc(f * wobble) for f, a in [(520, 1.0), (655, 0.8), (780, 0.6), (1040, 0.25)])
    breath = bandpass(rng.standard_normal(len(t)), 500, 1600, 2) * 0.35
    return (x + breath) * env(len(t), 0.12, 0.35)


def slurp():
    """The giant snail: a wet, wobbly slurp that slides up."""
    t = t_axis(1.0)
    f = 180 + 520 * (t / t[-1]) ** 1.6 + 40 * np.sin(2 * np.pi * 9.0 * t)
    x = osc(f, "saw")
    x = bandpass(x, 300, 1500, 2) + 0.4 * bandpass(rng.standard_normal(len(t)), 900, 2600, 2)
    return x * env(len(t), 0.03, 0.25)


def main():
    save("horn_car", horn_car())
    save("horn_truck", horn_truck())
    save("trumpet", trumpet())
    save("siren", siren())
    save("poof", poof())
    save("crash", crash())
    save("boing", boing())
    save("screech", screech(), 0.6)
    save("win", win())
    save("tick_1", tick(880), 0.6)
    save("tick_2", tick(1046.5), 0.6)
    save("tick_3", tick(1318.5), 0.6)
    save("step", step(), 0.5)
    save("whoosh", whoosh(), 0.7)
    save("engine_loop", engine_loop(), 0.8)
    save("city_loop", city_loop(), 0.5)
    save("reverse_beep", reverse_beep(), 0.5)
    save("bell", bell(), 0.6)
    save("quack", quack(), 0.7)
    save("pop", pop(), 0.5)
    save("whistle", whistle(), 0.7)
    save("slurp", slurp(), 0.7)
    print("wrote", len(list(OUT.glob("*.wav"))), "sounds to", OUT)


if __name__ == "__main__":
    main()
