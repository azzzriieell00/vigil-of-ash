"""Trailer score synthesis for Vigil of Ash (numpy/scipy, 48 kHz stereo).

Original, generated music: drones, a staccato string ostinato, a choir-like pad, trailer braams,
sub booms, taiko hits, risers and whooshes, with a synthetic convolution reverb. Everything is placed
on the edit's cut times so hits land on cuts. Not recorded instruments -- see ASSET_CREDITS.md.
"""
import numpy as np
from scipy import signal

SR = 48000
rng = np.random.default_rng(7)


def n_of(t):
    return int(round(t * SR))


class Bus:
    def __init__(self, seconds):
        self.dry = np.zeros((n_of(seconds) + SR * 4, 2), np.float32)
        self.wet = np.zeros_like(self.dry)

    def add(self, t, sig, gain=1.0, pan=0.0, send=0.25):
        """sig: mono (n,) or stereo (n,2); pan -1..1; send = reverb amount."""
        i = n_of(t)
        if sig.ndim == 1:
            l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
            sig = np.stack([sig * l, sig * r], axis=1) * 1.414
        n = min(len(sig), len(self.dry) - i)
        if n <= 0 or i < 0:
            return
        self.dry[i:i + n] += (sig[:n] * gain).astype(np.float32)
        self.wet[i:i + n] += (sig[:n] * gain * send).astype(np.float32)

    def render(self, seconds):
        ir = reverb_ir(3.2)
        wet = np.stack([signal.fftconvolve(self.wet[:, c], ir[:, c])[:len(self.wet)] for c in (0, 1)], axis=1)
        out = self.dry + wet * 0.55
        return out[:n_of(seconds)]


def reverb_ir(seconds):
    n = n_of(seconds)
    t = np.arange(n) / SR
    ir = rng.standard_normal((n, 2)) * np.exp(-t / (seconds / 6.5))[:, None]
    ir[:n_of(0.02)] = 0.0                                     # pre-delay
    sos = signal.butter(2, [120, 7000], 'bandpass', fs=SR, output='sos')
    ir = signal.sosfilt(sos, ir, axis=0)
    return (ir / np.sqrt((ir ** 2).sum(axis=0))).astype(np.float32)


def lowpass(x, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, 'lowpass', fs=SR, output='sos'), x, axis=0)


def bandpass(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], 'bandpass', fs=SR, output='sos'), x, axis=0)


def sweep_filter(x, f0, f1, kind='lowpass', block=512, q_band=0.6):
    """Time-varying filter (exponential cutoff sweep f0 -> f1), state carried across blocks."""
    out = np.zeros_like(x)
    nb = (len(x) + block - 1) // block
    zi = None
    for b in range(nb):
        f = f0 * (f1 / f0) ** (b / max(nb - 1, 1))
        if kind == 'lowpass':
            sos = signal.butter(2, min(f, SR * 0.45), 'lowpass', fs=SR, output='sos')
        else:
            sos = signal.butter(1, [max(f * (1 - q_band), 20), min(f * (1 + q_band), SR * 0.45)], 'bandpass', fs=SR, output='sos')
        if zi is None:
            zi = np.zeros((sos.shape[0], 2))
        seg = x[b * block:(b + 1) * block]
        out[b * block:(b + 1) * block], zi = signal.sosfilt(sos, seg, zi=zi)
    return out


def saw(freq, n, detune_cents=0.0, vib=0.0, vib_hz=5.0):
    t = np.arange(n) / SR
    f = freq * 2 ** (detune_cents / 1200.0) * (1 + vib * np.sin(2 * np.pi * vib_hz * t + rng.random() * 6))
    ph = np.cumsum(f) / SR + rng.random()
    return 2.0 * (ph % 1.0) - 1.0


def env_exp(n, attack, decay):
    t = np.arange(n) / SR
    return np.minimum(t / max(attack, 1e-4), 1.0) * np.exp(-np.maximum(t - attack, 0) / decay)


def env_ar(n, attack, release):
    t = np.arange(n) / SR
    a = np.minimum(t / max(attack, 1e-4), 1.0)
    r = np.clip((n / SR - t) / max(release, 1e-4), 0.0, 1.0)
    return a * r


NOTE = {"D1": 36.71, "A1": 55.0, "C2": 65.41, "D2": 73.42, "E2": 82.41, "F2": 87.31, "G2": 98.0, "A2": 110.0,
        "Bb2": 116.54, "C3": 130.81, "D3": 146.83, "F3": 174.61, "A3": 220.0, "D4": 293.66, "F4": 349.23, "A4": 440.0}


# ------------------------------------------------------------------ instruments
def drone(dur, root="D1", gain=1.0):
    n = n_of(dur)
    f = NOTE[root]
    x = sum(saw(f * m, n, d) for m, d in ((1, -6), (1, 7), (2, 3), (3, -4))) * 0.25
    x = lowpass(x, 260) + 0.6 * np.sin(2 * np.pi * f * np.arange(n) / SR)
    return x * env_ar(n, 2.5, 3.0) * gain


def pad(dur, notes, gain=1.0, attack=1.6, release=2.2, choir=True):
    n = n_of(dur)
    x = np.zeros(n)
    for name in notes:
        for d in (-9, -3, 4, 10):
            x += saw(NOTE[name], n, d, vib=0.004, vib_hz=4.8 + rng.random())
    x /= len(notes) * 4
    if choir:   # "ah" formants over a dark body
        x = 0.45 * lowpass(x, 700) + 0.9 * bandpass(x, 650, 950) + 0.55 * bandpass(x, 1050, 1350)
    else:
        x = lowpass(x, 1800)
    return x * env_ar(n, attack, release) * gain


def ostinato(dur, bpm, pattern, gain=1.0, length=0.16):
    """Staccato low strings on eighth notes."""
    n = n_of(dur)
    x = np.zeros(n)
    step = 60.0 / bpm / 2.0
    k = 0
    t = 0.0
    while t < dur - 0.05:
        f = NOTE[pattern[k % len(pattern)]]
        m = n_of(length)
        note = (saw(f, m, -5) + saw(f, m, 6) + 0.5 * saw(f * 2, m, 2)) * env_exp(m, 0.006, length * 0.45)
        i = n_of(t)
        x[i:i + m] += note[:max(0, min(m, n - i))]
        t += step
        k += 1
    return lowpass(x, 1500) * 0.5 * gain


def braam(dur=4.5, root="D2", gain=1.0):
    n = n_of(dur)
    f = NOTE[root]
    x = np.zeros(n)
    for m in (1, 1.5, 2, 3):
        for d in (-12, 0, 13):
            x += saw(f * m, n, d) / (1 + 0.4 * m)
    x = sweep_filter(x * 0.12, 2600, 380)
    x = np.tanh(2.2 * x)
    t = np.arange(n) / SR
    sub = np.sin(2 * np.pi * np.cumsum(f / 2 * (1 + 0.6 * np.exp(-t / 0.12))) / SR) * 0.9
    return (x * env_exp(n, 0.025, 1.7) + sub * env_exp(n, 0.01, 1.4)) * gain


def boom(gain=1.0, dur=3.0):
    n = n_of(dur)
    t = np.arange(n) / SR
    f = 30 + 95 * np.exp(-t / 0.09)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(n, 0.003, 0.9)
    click = lowpass(rng.standard_normal(n), 900) * env_exp(n, 0.001, 0.035) * 0.8
    return np.tanh(1.6 * (body + click)) * gain


def taiko(gain=1.0):
    n = n_of(1.2)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * np.cumsum(48 + 36 * np.exp(-t / 0.04)) / SR) * env_exp(n, 0.002, 0.32)
    skin = bandpass(rng.standard_normal(n), 180, 900) * env_exp(n, 0.001, 0.06) * 0.7
    return (body + skin) * gain


def snare(gain=1.0):
    n = n_of(0.5)
    noise = bandpass(rng.standard_normal(n), 900, 6000) * env_exp(n, 0.001, 0.09)
    tone = np.sin(2 * np.pi * 190 * np.arange(n) / SR) * env_exp(n, 0.001, 0.05)
    return (noise * 0.8 + tone * 0.5) * gain


def riser(dur, gain=1.0):
    n = n_of(dur)
    t = np.arange(n) / SR
    noise = sweep_filter(rng.standard_normal(n) * 0.5, 250, 7000, 'band')
    f = 110 * 4 ** (t / dur)
    tone = (2.0 * ((np.cumsum(f) / SR) % 1.0) - 1.0) * 0.18
    tone = lowpass(tone, 3000)
    return (noise + tone) * (t / dur) ** 2.2 * gain


def whoosh(dur=0.7, gain=1.0):
    n = n_of(dur)
    x = sweep_filter(rng.standard_normal(n), 4500, 350, 'band') * np.sin(np.pi * np.arange(n) / n) ** 2
    return x * gain


def reverse_swell(dur, gain=1.0):
    """A reversed cymbal-like swell ending exactly at its end time."""
    n = n_of(dur)
    x = bandpass(rng.standard_normal(n), 2500, 11000) * env_exp(n, 0.002, dur / 3.5)
    return x[::-1] * gain


def ticker(dur, bpm, gain=1.0):
    """Clock-like high ticks (tension under the creature reveals)."""
    n = n_of(dur)
    x = np.zeros(n)
    step = 60.0 / bpm
    for k in range(int(dur / step) + 1):
        m = n_of(0.05)
        tick = bandpass(rng.standard_normal(m), 3000, 9000) * env_exp(m, 0.0005, 0.008)
        i = n_of(k * step)
        x[i:i + m] += tick[:max(0, min(m, n - i))]
    return x * gain


# ------------------------------------------------------------------ the cue
def compose(cut, total, bell_sample=None):
    """cut: scene name -> start time (s). Returns float32 (n, 2)."""
    b = Bus(total)
    T = cut
    # Act 1 -- the silent city: drone, bell, choir
    # Act 1 sits ~6 dB under everything after the first hit, so the trailer has somewhere to go.
    b.add(0.0, drone(T["card_dead"] + 0.6, "D1", 0.17), send=0.2)
    if bell_sample is not None:
        b.add(0.25, bell_sample * 0.5, send=0.5)
        b.add(T["towers"] + 0.5, bell_sample * 0.25, pan=-0.4, send=0.7)
    b.add(T["lantern"] + 0.2, pad(T["card_dead"] - T["lantern"], ["D3", "F3", "A3"], 0.13), send=0.5)
    b.add(T["nave"], ostinato(T["card_dead"] - T["nave"], 92, ["D2", "D2", "D2", "F2", "D2", "D2", "C2", "D2"], 0.2), send=0.2)
    b.add(T["card_dead"] - 2.2, reverse_swell(2.2, 0.35), send=0.3)
    # Act 2 -- the dead wake
    b.add(T["card_dead"] + 0.2, boom(1.0), send=0.4)
    b.add(T["card_dead"] + 0.2, braam(4.0, "D2", 0.55), send=0.35)
    b.add(T["hound_wake"], drone(T["card_flame"] - T["hound_wake"], "D1", 0.45), send=0.2)
    b.add(T["hound_wake"], ticker(T["keeper"] - T["hound_wake"], 120, 0.25), send=0.1)
    b.add(T["hound_wake"], ostinato(T["card_flame"] - T["hound_wake"], 120, ["D2", "D2", "F2", "D2", "E2", "D2", "C2", "A1"], 0.65), send=0.2)
    b.add(T["hound_wake"] + 2.0, braam(3.5, "D2", 0.5), send=0.35)          # the howl
    b.add(T["thrall_reveal"], taiko(0.9), send=0.3)
    b.add(T["thrall_reveal"] + 2.3, braam(3.0, "C2", 0.5), send=0.35)       # sword raised
    b.add(T["keeper"], pad(T["card_flame"] - T["keeper"] + 1.0, ["D3", "F3", "A3", "D4"], 0.45, attack=1.0), send=0.5)
    for k in range(int((T["card_flame"] - T["keeper"]) / 0.5)):
        b.add(T["keeper"] + k * 0.5, taiko(0.35 + 0.04 * k), send=0.25)
    b.add(T["card_flame"] - 1.6, riser(1.6, 0.5), send=0.2)
    b.add(T["card_flame"], boom(1.1), send=0.45)
    b.add(T["card_flame"], braam(4.5, "D2", 0.75), send=0.4)
    # Act 3 -- combat montage at 120 bpm, a hit on every cut
    m0, m1 = T["slash"], T["card_warden"]
    beat = 0.5
    k = 0
    while m0 + k * beat < m1 - 0.25:
        t = m0 + k * beat
        b.add(t, taiko(0.85 if k % 2 == 0 else 0.6), send=0.2)
        if k % 4 in (1, 3):
            b.add(t, snare(0.5), send=0.25)
        if k % 8 == 7:
            b.add(t + 0.25, taiko(0.5), send=0.2)
        k += 1
    b.add(m0, ostinato(m1 - m0, 120, ["D2", "D2", "F2", "D2", "G2", "D2", "F2", "E2"], 0.7), send=0.15)
    b.add(m0, pad(m1 - m0, ["D3", "A3", "D4"], 0.3, attack=0.6, choir=True), send=0.4)
    for name in ("slash", "parry", "dodge", "storm", "slowmo"):
        b.add(T[name], boom(0.55, 1.6), send=0.3)
        b.add(T[name] - 0.55, whoosh(0.6, 0.35), send=0.1)
    b.add(T["parry"], braam(3.0, "D2", 0.45), send=0.35)
    b.add(T["storm"], braam(3.0, "F2", 0.5), send=0.35)
    b.add(T["slowmo"] + 0.2, riser(2.0, 0.45), send=0.2)
    b.add(T["slowmo"] + 2.25, boom(1.0), send=0.5)
    b.add(T["slowmo"] + 2.25, braam(3.6, "D2", 0.7), send=0.4)
    # Act 4 -- the Warden: hush, choir, then the storm of the fight
    w = T["card_warden"]
    b.add(w, drone(T["phase2"] - w + 1.0, "D1", 0.55), send=0.3)
    b.add(w + 0.2, pad(T["phase2"] - w, ["D3", "F3", "A3"], 0.5, attack=0.8), send=0.6)
    if bell_sample is not None:
        b.add(w + 0.15, bell_sample * 0.55, send=0.7)
    b.add(T["calvaine"] + 2.2, braam(4.0, "D2", 0.8), send=0.4)            # her roar
    b.add(T["calvaine"] + 2.2, boom(0.9), send=0.45)
    p0, p1 = T["phase2"], T["black"]
    k = 0
    while p0 + k * 0.4615 < p1 - 0.2:                                        # 130 bpm
        t = p0 + k * 0.4615
        b.add(t, taiko(0.9 if k % 2 == 0 else 0.65), send=0.2)
        if k % 2 == 1:
            b.add(t, snare(0.55), send=0.25)
        k += 1
    b.add(p0, ostinato(p1 - p0, 130, ["D2", "F2", "D2", "G2", "D2", "A2", "D2", "Bb2"], 0.8), send=0.15)
    b.add(p0 + 0.3, braam(3.5, "F2", 0.6), send=0.4)
    b.add(p0, pad(p1 - p0, ["D3", "F3", "Bb2", "D4"], 0.5, attack=0.5), send=0.5)
    b.add(T["boss_attack"] - 0.2, riser(p1 - T["boss_attack"] + 0.2, 0.55), send=0.2)
    b.add(p1, boom(1.25, 4.0), send=0.8)                                     # cut to black
    # Title
    ti = T["title"]
    b.add(ti + 0.3, boom(1.2, 4.0), send=0.7)
    b.add(ti + 0.3, braam(5.5, "D2", 0.9), send=0.5)
    b.add(ti + 0.3, pad(total - ti - 0.3, ["D3", "F3", "A3", "D4"], 0.45, attack=1.5, release=3.0), send=0.6)
    if bell_sample is not None:
        b.add(ti + 2.6, bell_sample * 0.7, send=0.8)
    b.add(ti, drone(total - ti, "D1", 0.5), send=0.3)
    return b.render(total)
