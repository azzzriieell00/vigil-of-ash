#!/usr/bin/env python3
"""Synthesize every sound and music loop used by Vigil of Ash.

All audio is generated from oscillators and filtered noise in this script --
no samples, no third-party recordings. These are deliberate temporary assets:
they are functional and original, but NOT a substitute for recorded Foley,
a composed score or voice acting. See ASSET_CREDITS.md.

Usage: python3 tools/generate_audio.py [output_root]
"""
import os
import sys
import wave

import numpy as np
from scipy import signal

SR = 44100
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(1337)


def write(path, x, sr=SR):
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 0.89
    data = (x * 32767).astype(np.int16)
    with wave.open(full, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())
    print(f"wrote {path} ({len(x) / sr:.2f}s)")


def t_axis(dur, sr=SR):
    return np.arange(int(dur * sr)) / sr


def noise(dur, sr=SR):
    return rng.standard_normal(int(dur * sr))


def bp(x, lo, hi, sr=SR, order=2):
    sos = signal.butter(order, [lo, hi], btype="band", fs=sr, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, hi, sr=SR, order=2):
    return signal.sosfilt(signal.butter(order, hi, btype="low", fs=sr, output="sos"), x)


def hp(x, lo, sr=SR, order=2):
    return signal.sosfilt(signal.butter(order, lo, btype="high", fs=sr, output="sos"), x)


def env_ad(n, attack, decay_tau, sr=SR):
    t = np.arange(n) / sr
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay_tau)


def sweep_filter(x, f_start, f_end, q=1.5, sr=SR, chunk=512):
    """Band-pass whose centre glides between two frequencies (chunked, with state carry)."""
    out = np.zeros_like(x)
    n_chunks = int(np.ceil(len(x) / chunk))
    zi = None
    for i in range(n_chunks):
        k = i / max(n_chunks - 1, 1)
        fc = f_start * (f_end / f_start) ** k
        bw = fc / q
        lo, hi = max(fc - bw / 2, 30), min(fc + bw / 2, sr / 2 - 100)
        sos = signal.butter(2, [lo, hi], btype="band", fs=sr, output="sos")
        if zi is None:
            zi = np.zeros((sos.shape[0], 2))
        seg = x[i * chunk:(i + 1) * chunk]
        y, zi = signal.sosfilt(sos, seg, zi=zi)
        out[i * chunk:i * chunk + len(seg)] = y
    return out


def partials(dur, f0, ratios, amps, taus, sr=SR, detune=0.0):
    t = t_axis(dur, sr)
    y = np.zeros_like(t)
    for r, a, tau in zip(ratios, amps, taus):
        f = f0 * r * (1 + rng.uniform(-detune, detune))
        y += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / tau)
    return y


def loopify(x, xfade_s, sr=SR):
    """Crossfade the tail into the head so the loop is seamless."""
    n = int(xfade_s * sr)
    head, body, tail = x[:n], x[n:-n], x[-n:]
    fade = np.linspace(0, 1, n)
    return np.concatenate([tail * (1 - fade) + head * fade, body])


# ---------------------------------------------------------------- combat
def swing(dur, f0, f1, weight):
    x = noise(dur)
    y = sweep_filter(x, f0, f1, q=1.2)
    e = np.sin(np.pi * np.clip(t_axis(dur) / dur, 0, 1)) ** 2
    return y * e * weight


def metal_hit(f0=620, dur=0.9, bright=1.0):
    ratios = [1.0, 2.76, 5.40, 8.93, 13.3]
    amps = [1.0, 0.7 * bright, 0.45 * bright, 0.25 * bright, 0.12 * bright]
    taus = [0.35, 0.22, 0.12, 0.07, 0.04]
    y = partials(dur, f0, ratios, amps, taus, detune=0.01)
    click = hp(noise(dur), 2500) * env_ad(int(dur * SR), 0.0005, 0.012)
    return y + click * 1.2


def flesh_hit():
    d = 0.35
    t = t_axis(d)
    thump = np.sin(2 * np.pi * (90 - 40 * t / d) * t) * env_ad(len(t), 0.002, 0.06)
    squish = bp(noise(d), 300, 1800) * env_ad(len(t), 0.001, 0.05)
    return thump * 1.2 + squish * 0.8


def footstep(i):
    d = 0.22
    n = int(d * SR)
    body = lp(noise(d), 600 + 120 * i) * env_ad(n, 0.002, 0.025)
    grit = bp(noise(d), 2000, 7000) * env_ad(n, 0.001, 0.012) * 0.4
    chink = partials(d, 2400 + 300 * i, [1, 2.3, 3.9], [0.3, 0.2, 0.1], [0.03, 0.02, 0.015])
    return body + grit + chink * 0.35


def roll():
    d = 0.6
    n = int(d * SR)
    rustle = bp(noise(d), 400, 3000) * np.sin(np.pi * np.linspace(0, 1, n)) ** 1.5
    thud = lp(noise(d), 200) * env_ad(n, 0.004, 0.06)
    chain = sum(np.roll(partials(0.08, 3000 + 400 * k, [1, 2.1], [0.2, 0.1], [0.02, 0.01]), 0)
                for k in range(3))
    out = rustle * 0.6 + thud * 1.5
    for k in range(3):
        s = int((0.1 + 0.15 * k) * SR)
        out[s:s + len(chain)] += chain * 0.6
    return out


def land():
    d = 0.4
    n = int(d * SR)
    out = lp(noise(d), 180) * env_ad(n, 0.003, 0.08) * 2
    fs = footstep(2)
    out[:len(fs)] += fs * 0.6
    return out


def parry():
    y = partials(1.6, 1320, [1, 2.02, 2.99, 4.2, 5.43], [1, 0.6, 0.45, 0.3, 0.2], [0.9, 0.6, 0.4, 0.25, 0.15])
    return y + metal_hit(880, 1.6, 1.3) * 0.6


def bell_toll(f0=98.0, dur=7.0):
    # Minor-third church bell spectrum: hum, prime, tierce, quint, nominal + upper partials
    ratios = [0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166]
    amps = [0.8, 1.0, 0.75, 0.4, 0.9, 0.35, 0.3, 0.25, 0.15]
    taus = [4.5, 3.5, 2.6, 1.8, 1.6, 0.9, 0.8, 0.6, 0.35]
    y = partials(dur, f0, ratios, amps, taus, detune=0.003)
    t = t_axis(dur)
    y *= 1 + 0.08 * np.sin(2 * np.pi * 1.3 * t)  # beating shimmer
    strike = metal_hit(f0 * 6, dur, 0.6) * 0.2
    return y + strike


def boss_roar():
    d = 2.6
    t = t_axis(d)
    vib = 1 + 0.03 * np.sin(2 * np.pi * 5.5 * t)
    f = (70 + 25 * np.sin(np.pi * t / d)) * vib
    phase = 2 * np.pi * np.cumsum(f) / SR
    saw = signal.sawtooth(phase) + 0.5 * signal.sawtooth(phase * 1.498)
    growl = bp(saw, 120, 900) + 0.6 * bp(noise(d), 200, 1400)
    formant = bp(growl, 500, 1100) * 0.7 + bp(growl, 150, 400)
    e = np.clip(t / 0.25, 0, 1) * np.clip((d - t) / 0.8, 0, 1)
    return formant * e


def slam():
    d = 2.2
    n = int(d * SR)
    t = t_axis(d)
    boom = np.sin(2 * np.pi * (55 - 25 * np.clip(t / 0.5, 0, 1)) * t) * env_ad(n, 0.003, 0.45)
    crack = hp(noise(d), 1200) * env_ad(n, 0.0005, 0.05)
    debris = bp(noise(d), 600, 4000) * env_ad(n, 0.05, 0.5) * 0.4
    return boom * 2.0 + crack + debris + bell_toll(65, d) * 0.15


def fire_whoosh():
    d = 1.2
    return sweep_filter(noise(d), 200, 1600, q=0.8) * np.sin(np.pi * np.linspace(0, 1, int(d * SR))) ** 2


def grunt(pitch):
    d = 0.45
    t = t_axis(d)
    f = pitch * (1 - 0.25 * t / d)
    src = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) + 0.4 * noise(d)
    v = bp(src, 300, 900) + 0.6 * bp(src, 1000, 2400)
    return v * env_ad(len(t), 0.02, 0.15)


def drink():
    d = 1.3
    out = np.zeros(int(d * SR))
    for k in range(3):
        g = np.sin(2 * np.pi * 180 * t_axis(0.12)) * env_ad(int(0.12 * SR), 0.01, 0.04)
        s = int((0.15 + 0.22 * k) * SR)
        out[s:s + len(g)] += g
    shimmer = partials(d, 1760, [1, 1.5, 2, 3], [0.3, 0.25, 0.2, 0.1], [0.8, 0.6, 0.5, 0.3])
    shimmer *= np.clip((t_axis(d) - 0.7) * 5, 0, 1)
    return out + shimmer * 0.5


def chime(f0, dur=0.6):
    return partials(dur, f0, [1, 2, 3, 4.2], [1, 0.5, 0.3, 0.15], [dur * 0.5, dur * 0.3, dur * 0.2, dur * 0.1])


def kindle():
    return np.concatenate([fire_whoosh() * 0.8, np.zeros(int(0.2 * SR))])[:int(1.4 * SR)] + \
        np.pad(chime(523, 1.2) + chime(784, 1.2) * 0.6, (int(0.2 * SR), 0))[:int(1.4 * SR)] * 0.7


def death_sting():
    d = 3.5
    t = t_axis(d)
    drone = sum(np.sin(2 * np.pi * f * t) * a for f, a in [(55, 1), (82.4, 0.6), (65.4, 0.5), (110, 0.3)])
    return drone * env_ad(len(t), 0.05, 1.4) + bell_toll(73.4, d) * 0.4


# ---------------------------------------------------------------- ambience loops
def wind_loop(d=24.0):
    x = noise(d + 3)
    t = t_axis(d + 3)
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * t / 7.3) * np.sin(2 * np.pi * t / 3.1 + 1)
    y = sweep_filter(x, 250, 700, q=1.0) * gust + lp(x, 180) * 0.6
    return loopify(y, 3.0)


def fire_loop(d=8.0):
    n = int((d + 1) * SR)
    base = lp(noise(d + 1), 900) * 0.25 * (1 + 0.3 * np.sin(2 * np.pi * t_axis(d + 1) * 0.7))
    pops = np.zeros(n)
    for _ in range(int(d * 14)):
        s = rng.integers(0, n - 2000)
        ln = rng.integers(200, 1500)
        pops[s:s + ln] += hp(rng.standard_normal(ln), 1500) * env_ad(ln, 0.0003, ln / SR / 5) * rng.uniform(0.3, 1.0)
    return loopify(base + pops, 1.0)


def crypt_loop(d=30.0):
    t = t_axis(d + 4)
    hum = sum(np.sin(2 * np.pi * f * t + p) * a for f, a, p in [(43.65, 0.5, 0), (65.4, 0.3, 1), (87.3, 0.15, 2)])
    air = bp(noise(d + 4), 150, 500) * 0.35 * (0.7 + 0.3 * np.sin(2 * np.pi * t / 9))
    drips = np.zeros_like(t)
    for _ in range(9):
        s = rng.integers(0, len(t) - SR)
        dr = chime(rng.uniform(1400, 2600), 0.5) * 0.25
        drips[s:s + len(dr)] += dr
    return loopify(hum + air + drips, 4.0)


# ---------------------------------------------------------------- music (temporary score)
MSR = 32000


def tone(freq, dur, kind="pad", sr=MSR):
    t = np.arange(int(dur * sr)) / sr
    if kind == "pad":
        y = sum(signal.sawtooth(2 * np.pi * freq * (1 + d) * t) for d in (-0.004, 0, 0.0045)) / 3
        y = lp(y, 900, sr)
        a = np.clip(t / (dur * 0.35), 0, 1) * np.clip((dur - t) / (dur * 0.35), 0, 1)
    elif kind == "choir":
        vib = 1 + 0.006 * np.sin(2 * np.pi * 5 * t)
        ph = 2 * np.pi * np.cumsum(freq * vib) / sr
        src = signal.sawtooth(ph)
        y = bp(src, 500, 900, sr) + 0.7 * bp(src, 1000, 1400, sr) + 0.4 * bp(src, 250, 450, sr)
        a = np.clip(t / (dur * 0.3), 0, 1) * np.clip((dur - t) / (dur * 0.3), 0, 1)
    elif kind == "string":
        y = signal.sawtooth(2 * np.pi * freq * t) * 0.6 + signal.sawtooth(2 * np.pi * freq * 1.003 * t) * 0.4
        y = lp(y, 1800, sr)
        a = np.clip(t / 0.02, 0, 1) * np.exp(-t / (dur * 0.8))
    else:
        raise ValueError(kind)
    return y * a


def timpani(sr=MSR, f=65.4):
    d = 1.4
    t = np.arange(int(d * sr)) / sr
    y = np.sin(2 * np.pi * f * (1 + 0.1 * np.exp(-t * 20)) * t) * np.exp(-t / 0.45)
    y += lp(rng.standard_normal(len(t)), 300, sr) * np.exp(-t / 0.04) * 0.6
    return y


def place(buf, clip, at_s, gain, sr=MSR):
    s = int(at_s * sr)
    e = min(len(buf), s + len(clip))
    buf[s:e] += clip[:e - s] * gain


def hz(note):
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    return 440.0 * 2 ** ((names[note[:-1]] + 12 * (int(note[-1]) + 1) - 69) / 12)


def explore_music():
    d = 48.0
    buf = np.zeros(int((d + 4) * MSR))
    chords = [["D2", "A2", "F3"], ["A#1", "F2", "D3"], ["G1", "D2", "A#2"], ["A1", "E2", "C#3"]]
    for i, ch in enumerate(chords * 1):
        for n in ch:
            place(buf, tone(hz(n), 13.0, "pad"), i * 12.0, 0.35)
    for i, n in enumerate(["F4", "E4", "D4", "A3"]):
        place(buf, tone(hz(n), 9.0, "choir"), i * 12.0 + 3, 0.12)
    out = loopify(buf, 4.0, MSR)
    return out[:int(d * MSR)]


def boss_music(phase):
    bpm = 84 if phase == 1 else 100
    beat = 60.0 / bpm
    bars = 16
    d = bars * 4 * beat
    buf = np.zeros(int((d + 3) * MSR))
    prog = ["D2", "D2", "A#1", "A#1", "G1", "G1", "A1", "A1"] * 2
    ost = [0, 3, 7, 3, 8, 7, 3, 1]  # semitone offsets: menacing ostinato
    for bar, root in enumerate(prog):
        t0 = bar * 4 * beat
        rf = hz(root)
        for k in (1, 1.5, 2.0):
            place(buf, tone(rf * k, 4 * beat + 0.4, "pad"), t0, 0.22)
        place(buf, timpani(f=rf * 2), t0, 0.9)
        place(buf, timpani(f=rf * 2), t0 + 2.5 * beat, 0.55)
        if phase == 2:
            place(buf, timpani(f=rf * 2), t0 + 1.5 * beat, 0.5)
            place(buf, timpani(f=rf * 3), t0 + 3.5 * beat, 0.45)
        steps = 8 if phase == 1 else 16
        for s in range(steps):
            f = rf * 4 * 2 ** (ost[s % 8] / 12)
            place(buf, tone(f, beat * 4 / steps * 0.95, "string"), t0 + s * 4 * beat / steps, 0.16)
        if phase == 2 or bar % 2 == 0:
            place(buf, tone(rf * 8 * 2 ** (ost[bar % 8] / 12), 4 * beat, "choir"), t0, 0.1 if phase == 1 else 0.14)
    for b in range(0, bars, 4):
        place(buf, signal.resample_poly(bell_toll(hz("D2"), 4.0), 320, 441), b * 4 * beat, 0.25)
    return buf[:int(d * MSR)]


def wood_break():
    d = 1.0
    n = int(d * SR)
    crack = hp(noise(d), 800) * env_ad(n, 0.0005, 0.03) * 1.5
    body = bp(noise(d), 150, 900) * env_ad(n, 0.002, 0.12)
    out = crack + body
    for k in range(6):  # splinters and bits landing
        s = int(rng.uniform(0.1, 0.8) * SR)
        ln = int(0.05 * SR)
        out[s:s + ln] += bp(rng.standard_normal(ln), 1500, 5000) * env_ad(ln, 0.0005, 0.01) * rng.uniform(0.3, 0.7)
    return out


def footstep_surface(i, kind):
    d = 0.25
    n = int(d * SR)
    if kind == "earth":
        body = lp(noise(d), 350 + 40 * i) * env_ad(n, 0.004, 0.04)
        grit = bp(noise(d), 1200, 4000) * env_ad(n, 0.003, 0.03) * 0.5
        return body + grit
    # wood: hollow knock with resonance
    knock = partials(d, 180 + 25 * i, [1, 2.4, 3.9], [1, 0.5, 0.25], [0.05, 0.03, 0.02])
    return knock + lp(noise(d), 900) * env_ad(n, 0.002, 0.02) * 0.6


def rain_loop(d=20.0):
    x = noise(d + 2)
    hiss = bp(x, 2000, 9000) * 0.5 + lp(x, 600) * 0.35
    drops = np.zeros(len(x))
    for _ in range(int(d * 90)):
        s = rng.integers(0, len(x) - 400)
        drops[s:s + 300] += hp(rng.standard_normal(300), 2500) * env_ad(300, 0.0002, 0.002) * rng.uniform(0.1, 0.5)
    return loopify(hiss + drops, 2.0)


def thunder():
    d = 6.0
    n = int(d * SR)
    t = t_axis(d)
    crack = hp(noise(d), 1500) * env_ad(n, 0.002, 0.08)
    rumble = lp(noise(d), 90) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.8 * t)) * env_ad(n, 0.3, 1.8) * 3.0
    roll = bp(noise(d), 60, 300) * env_ad(n, 0.1, 1.2)
    return crack * 0.7 + rumble + roll


def wall_clang():
    return metal_hit(900, 0.6, 1.2) * 0.7 + bp(noise(0.6), 300, 2500) * env_ad(int(0.6 * SR), 0.001, 0.05)


def hound_vocal(kind):
    if kind == "growl":
        d = 1.4
        t = t_axis(d)
        f = 75 + 8 * np.sin(2 * np.pi * 3 * t)
        src = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * (0.6 + 0.4 * np.sin(2 * np.pi * 23 * t))
        return (bp(src, 100, 700) + 0.4 * bp(noise(d), 300, 1500)) * env_ad(len(t), 0.15, 0.8)
    if kind == "snarl":
        d = 0.6
        t = t_axis(d)
        f = 220 - 80 * t / d
        src = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) + 0.8 * noise(d)
        return (bp(src, 400, 2200) + bp(src, 2400, 4200) * 0.4) * env_ad(len(t), 0.01, 0.2)
    if kind == "howl":
        d = 2.8
        t = t_axis(d)
        f = 300 + 160 * np.sin(np.pi * t / d) + 6 * np.sin(2 * np.pi * 5 * t)
        src = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR)
        return (bp(src, 400, 1100) + 0.5 * bp(src, 1200, 2600)) * np.clip(t / 0.4, 0, 1) * np.clip((d - t) / 0.8, 0, 1)
    # bite: jaw snap
    d = 0.3
    n = int(d * SR)
    return hp(noise(d), 1000) * env_ad(n, 0.0005, 0.015) * 1.5 + lp(noise(d), 300) * env_ad(n, 0.002, 0.05)


if __name__ == "__main__":
    write("sfx/wood_break.wav", wood_break())
    write("sfx/wall_clang.wav", wall_clang())
    write("sfx/thunder.wav", thunder())
    for i in range(3):
        write(f"sfx/footstep_earth_{i}.wav", footstep_surface(i, "earth"))
        write(f"sfx/footstep_wood_{i}.wav", footstep_surface(i, "wood"))
    for k in ["growl", "snarl", "howl", "bite"]:
        write(f"sfx/hound_{k}.wav", hound_vocal(k))
    write("ambience/rain_loop.wav", rain_loop())


if __name__ == "__main__":  # original set (unchanged seeds/order below keep outputs stable)
    rng = np.random.default_rng(1337)

    for i, (a, b) in enumerate([(500, 2400), (700, 3000), (420, 2000)]):
        write(f"sfx/swing_light_{i}.wav", swing(0.32, a, b, 1.0))
    write("sfx/swing_heavy.wav", swing(0.6, 220, 1400, 1.0))
    write("sfx/swing_boss.wav", swing(1.0, 120, 900, 1.0) + lp(noise(1.0), 120) * 0.4 * np.sin(np.pi * np.linspace(0, 1, SR)))
    for i, f in enumerate([620, 700, 560]):
        write(f"sfx/hit_metal_{i}.wav", metal_hit(f))
    write("sfx/hit_flesh.wav", flesh_hit())
    write("sfx/block.wav", metal_hit(330, 0.8, 0.7) + lp(noise(0.8), 250) * env_ad(int(0.8 * SR), 0.002, 0.05) * 2)
    write("sfx/parry.wav", parry())
    for i in range(4):
        write(f"sfx/footstep_stone_{i}.wav", footstep(i))
    write("sfx/roll.wav", roll())
    write("sfx/land.wav", land())
    write("sfx/bell_toll.wav", bell_toll())
    write("sfx/boss_roar.wav", boss_roar())
    write("sfx/boss_slam.wav", slam())
    write("sfx/fire_whoosh.wav", fire_whoosh())
    write("sfx/enemy_grunt_0.wav", grunt(140))
    write("sfx/enemy_grunt_1.wav", grunt(110))
    write("sfx/enemy_death.wav", np.concatenate([grunt(95), lp(noise(0.6), 200) * env_ad(int(0.6 * SR), 0.01, 0.2)]))
    write("sfx/flask_drink.wav", drink())
    write("sfx/ui_move.wav", chime(1046, 0.18) * 0.5)
    write("sfx/ui_confirm.wav", chime(784, 0.5) + chime(1175, 0.5) * 0.6)
    write("sfx/ui_back.wav", chime(523, 0.3))
    write("sfx/lantern_kindle.wav", kindle())
    write("sfx/item_pickup.wav", chime(988, 0.9) + chime(1480, 0.9) * 0.5)
    write("sfx/death_sting.wav", death_sting())
    write("sfx/gate_open.wav", lp(noise(2.5), 400) * (0.5 + 0.5 * np.sin(2 * np.pi * 9 * t_axis(2.5))) + metal_hit(180, 2.5, 0.5) * 0.4)
    write("sfx/fog_enter.wav", sweep_filter(noise(1.5), 2000, 200, q=0.7) * np.sin(np.pi * np.linspace(0, 1, int(1.5 * SR))))
    write("sfx/level_up.wav", chime(523, 1.5) + chime(659, 1.5) * 0.8 + chime(784, 1.5) * 0.6)
    write("ambience/wind_loop.wav", wind_loop())
    write("ambience/fire_loop.wav", fire_loop())
    write("ambience/crypt_loop.wav", crypt_loop())
    write("music/explore_theme.wav", explore_music(), MSR)
    write("music/boss_phase1.wav", boss_music(1), MSR)
    write("music/boss_phase2.wav", boss_music(2), MSR)
