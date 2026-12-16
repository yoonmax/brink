#!/usr/bin/env python3
"""Synthesize every sound in brink. from scratch (no samples).

Writes WAV files to a temp dir, then encodes OGG Vorbis into assets/audio/
(needs numpy and oggenc from vorbis-tools).
Loops are generated in the frequency domain or with circular convolution so
they wrap seamlessly.

    python3 tools/gen_audio.py
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
rng = np.random.default_rng(7)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def shaped_noise(n, lo, hi, tilt=0.0, channels=1):
    """Periodic band-limited noise of length n (loops perfectly)."""
    out = []
    for _ in range(channels):
        spec = rng.normal(size=n // 2 + 1) + 1j * rng.normal(size=n // 2 + 1)
        f = np.fft.rfftfreq(n, 1 / SR)
        f[0] = 1.0
        # Smooth band-pass with soft skirts and a spectral tilt (dB/octave).
        band = 1.0 / (1.0 + (lo / f) ** 4) / (1.0 + (f / hi) ** 4)
        band *= (f / 1000.0) ** (tilt / 6.02)
        spec *= band
        spec[0] = 0
        x = np.fft.irfft(spec, n)
        out.append(x / (np.max(np.abs(x)) + 1e-9))
    return np.stack(out) if channels > 1 else out[0]


def lowpass(x, cutoff):
    """One-pole low-pass (non-periodic; fine for one-shots)."""
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def env_ad(n, attack, decay_tau):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    a = a * a * (3 - 2 * a)
    return a * np.exp(-np.maximum(t - attack, 0) / decay_tau)


def bell(freq, dur, decay=1.6, partials=((1, 1.0), (2.01, 0.34), (2.76, 0.18), (4.07, 0.07), (5.43, 0.03)), attack=0.004):
    t = t_axis(dur)
    x = np.zeros_like(t)
    for ratio, amp in partials:
        tau = decay / (1 + (ratio - 1) * 0.9)
        x += amp * np.sin(2 * np.pi * freq * ratio * t + rng.uniform(0, 6.28)) * np.exp(-t / tau)
    return x * env_ad(len(t), attack, 1e9)


def reverb_ir(dur, decay, channels=2, bright=5000):
    n = int(dur * SR)
    t = np.arange(n) / SR
    irs = []
    for c in range(channels):
        noise = shaped_noise(n, 120, bright, tilt=-1.5)
        irs.append(noise * np.exp(-t / decay))
    ir = np.stack(irs)
    return ir / np.sqrt(np.sum(ir ** 2, axis=1, keepdims=True))


def conv(x, ir, circular=False):
    """Convolve mono/stereo x with stereo ir. Circular keeps loops seamless."""
    if x.ndim == 1:
        x = np.stack([x] * ir.shape[0])
    out = []
    for c in range(ir.shape[0]):
        if circular:
            n = x.shape[1]
            h = np.zeros(n)
            m = min(n, ir.shape[1])
            h[:m] = ir[c, :m]
            out.append(np.fft.irfft(np.fft.rfft(x[c]) * np.fft.rfft(h), n))
        else:
            n = x.shape[1] + ir.shape[1] - 1
            N = 1 << (n - 1).bit_length()
            out.append(np.fft.irfft(np.fft.rfft(x[c], N) * np.fft.rfft(ir[c], N), N)[:n])
    return np.stack(out)


def fade(x, fin=0.003, fout=0.02):
    n = x.shape[-1]
    a = int(fin * SR)
    b = int(fout * SR)
    w = np.ones(n)
    if a:
        w[:a] = np.linspace(0, 1, a)
    if b:
        w[-b:] *= np.linspace(1, 0, b)
    return x * w


def normalize(x, peak_db=-1.0):
    peak = np.max(np.abs(x)) + 1e-9
    return x / peak * (10 ** (peak_db / 20))


def write(name, x, peak_db=-1.0, quality=4):
    x = normalize(x, peak_db)
    if x.ndim == 1:
        x = x[None, :]
    data = (np.clip(x.T, -1, 1) * 32767).astype("<i2")
    tmp = os.path.join(tempfile.gettempdir(), f"brink_{name}.wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(x.shape[0])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    dst = os.path.join(OUT, f"{name}.ogg")
    # oggenc (vorbis-tools) gives proper libvorbis quality for mono and stereo.
    subprocess.run(["oggenc", "-Q", "-q", str(quality), "-o", dst, tmp], check=True)
    os.remove(tmp)
    print(f"  {name:14s} {x.shape[1] / SR:6.2f}s  {os.path.getsize(dst) / 1024:7.1f} KB")


# ---------------------------------------------------------------------------
# Rolling loops (periodic noise => seamless)
# ---------------------------------------------------------------------------

def periodic_mod(n, rates, depth):
    """Amplitude wobble built from integer cycles per loop, so it wraps."""
    t = np.arange(n) / n
    m = np.zeros(n)
    for k, amp in rates:
        m += amp * np.sin(2 * np.pi * k * t + rng.uniform(0, 6.28))
    return 1.0 + depth * m / max(1e-9, sum(a for _, a in rates))


def roll_stone():
    n = SR * 4
    body = shaped_noise(n, 45, 420, tilt=-3)
    grit = shaped_noise(n, 600, 2600, tilt=-2) * 0.10
    # Tiny periodic contact irregularities (stone grain).
    clicks = np.zeros(n)
    for p in rng.integers(0, n, 140):
        clicks[p] = rng.uniform(-1, 1)
    clicks = np.real(np.fft.irfft(np.fft.rfft(clicks) * (1 / (1 + (np.fft.rfftfreq(n, 1 / SR) / 900) ** 2)), n))
    clicks /= np.max(np.abs(clicks)) + 1e-9
    x = body * periodic_mod(n, [(3, 1), (7, 0.6), (13, 0.4)], 0.25) + grit + clicks * 0.06
    return x


def roll_polished():
    n = SR * 4
    hush = shaped_noise(n, 140, 1400, tilt=-2.5)
    # A faint resonant ring, like resin on polished stone.
    f = np.fft.rfftfreq(n, 1 / SR)
    spec = rng.normal(size=f.size) + 1j * rng.normal(size=f.size)
    ring = np.zeros(f.size)
    for c, bw, a in [(310, 18, 1.0), (620, 30, 0.45), (930, 40, 0.2)]:
        ring += a / (1 + ((f - c) / bw) ** 2)
    tone = np.fft.irfft(spec * ring, n)
    tone /= np.max(np.abs(tone)) + 1e-9
    return hush * periodic_mod(n, [(2, 1), (5, 0.5)], 0.18) + tone * 0.22


def roll_rough():
    n = SR * 4
    body = shaped_noise(n, 60, 700, tilt=-2)
    crackle = np.zeros(n)
    for p in rng.integers(0, n, 900):
        crackle[p] = rng.uniform(-1, 1) * rng.uniform(0.3, 1.0)
    f = np.fft.rfftfreq(n, 1 / SR)
    crackle = np.fft.irfft(np.fft.rfft(crackle) / (1 + (1200 / np.maximum(f, 1)) ** 2) / (1 + (f / 5000) ** 2), n)
    crackle /= np.max(np.abs(crackle)) + 1e-9
    return body * periodic_mod(n, [(5, 1), (11, 0.7), (23, 0.5)], 0.35) + crackle * 0.35


def wind():
    n = SR * 8
    x = shaped_noise(n, 180, 1800, tilt=-3, channels=2)
    m = periodic_mod(n, [(1, 1), (2, 0.6), (3, 0.3)], 0.45)
    return x * m


# ---------------------------------------------------------------------------
# One-shots
# ---------------------------------------------------------------------------

def thud():
    dur = 0.5
    t = t_axis(dur)
    f = 62 + 50 * np.exp(-t / 0.025)
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * np.exp(-t / 0.11)
    knock = lowpass(rng.normal(size=t.size), 1400) * np.exp(-t / 0.012) * 2.5
    return fade(body + knock, 0.0005, 0.08)


def chime():
    # Checkpoint: two soft bells a fifth apart, slightly staggered.
    a = bell(880.0, 3.2, decay=1.4)
    b = bell(1318.5, 3.2, decay=1.1)
    off = int(0.07 * SR)
    x = a.copy()
    x[off:] += 0.55 * b[:-off]
    return conv(fade(x * 0.6, 0.002, 0.3), reverb_ir(2.4, 0.7))


def goal():
    # Ascending arpeggio of bells over a soft swell (D major add9).
    dur = 5.5
    n = int(dur * SR)
    x = np.zeros(n)
    notes = [587.33, 739.99, 880.0, 1174.66, 1318.51]
    for i, fr in enumerate(notes):
        s = int((0.0 + i * 0.11) * SR)
        b = bell(fr, dur - i * 0.11, decay=2.2 - i * 0.2) * (0.9 - i * 0.08)
        x[s:s + b.size] += b[: n - s]
    t = t_axis(dur)
    swell = np.zeros(n)
    for fr in [146.83, 220.0, 293.66, 369.99]:
        swell += np.sin(2 * np.pi * fr * t) + 0.3 * np.sin(2 * np.pi * fr * 2.003 * t)
    swell *= env_ad(n, 0.6, 1.4) * 0.07
    return conv(fade(x + swell, 0.002, 0.6), reverb_ir(3.2, 1.0))


def ui_hover():
    dur = 0.09
    t = t_axis(dur)
    x = np.sin(2 * np.pi * 2350 * t) * np.exp(-t / 0.012) * 0.5
    x += lowpass(rng.normal(size=t.size), 6000) * np.exp(-t / 0.004) * 0.25
    return fade(x, 0.0005, 0.02)


def ui_click():
    dur = 0.35
    t = t_axis(dur)
    x = np.sin(2 * np.pi * 1180 * t) * np.exp(-t / 0.05)
    x += 0.45 * np.sin(2 * np.pi * 1770 * t) * np.exp(-t / 0.03)
    x += 0.2 * np.sin(2 * np.pi * 2950 * t) * np.exp(-t / 0.015)
    x += lowpass(rng.normal(size=t.size), 5000) * np.exp(-t / 0.003) * 0.6
    return conv(fade(x, 0.0003, 0.05), reverb_ir(0.8, 0.2))


def tick():
    dur = 0.06
    t = t_axis(dur)
    x = np.sin(2 * np.pi * 3100 * t) * np.exp(-t / 0.006)
    return fade(x, 0.0003, 0.01)


def fall():
    # Airy descending whoosh with a sinking low tone.
    dur = 1.8
    n = int(dur * SR)
    t = t_axis(dur)
    noise = rng.normal(size=n)
    # Time-varying band: sweep a resonant low-pass down.
    y = np.zeros(n)
    lp = 0.0
    bp = 0.0
    for i in range(n):
        fc = 2400 * np.exp(-t[i] / 0.55) + 180
        g = 2 * np.sin(np.pi * fc / SR)
        hp = noise[i] - lp - 0.9 * bp
        bp += g * hp
        lp += g * bp
        y[i] = bp
    y /= np.max(np.abs(y)) + 1e-9
    y *= env_ad(n, 0.05, 0.6)
    f = 330 * np.exp(-t / 0.7) + 70
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(n, 0.02, 0.5) * 0.35
    return conv(fade(y * 0.8 + tone, 0.002, 0.3), reverb_ir(2.0, 0.6))


def materialize():
    # Shimmer rising into a soft bell cluster.
    dur = 2.4
    n = int(dur * SR)
    t = t_axis(dur)
    x = np.zeros(n)
    for k in range(18):
        fr = 900 * 2 ** (rng.uniform(0, 2.2))
        start = rng.uniform(0, 0.5)
        s = int(start * SR)
        b = bell(fr, dur - start, decay=0.5, partials=((1, 1.0), (2.0, 0.2))) * rng.uniform(0.15, 0.35)
        x[s:s + b.size] += b[: n - s]
    x *= np.clip(t / 0.6, 0, 1) ** 1.5
    x += bell(587.33, dur, decay=1.3) * env_ad(n, 0.45, 1.0) * 0.6
    air = shaped_noise(n, 2000, 9000, tilt=-1) * env_ad(n, 0.5, 0.35) * 0.08
    return conv(fade(x + air, 0.01, 0.4), reverb_ir(2.4, 0.8))


def begin():
    dur = 3.6
    n = int(dur * SR)
    t = t_axis(dur)
    swell = np.zeros(n)
    for fr, a in [(73.42, 1.0), (110.0, 0.7), (146.83, 0.5), (220.0, 0.3)]:
        swell += a * np.sin(2 * np.pi * fr * t + 0.3 * np.sin(2 * np.pi * 0.3 * t))
    swell *= env_ad(n, 0.9, 1.3) * 0.22
    b = np.zeros(n)
    s = int(0.55 * SR)
    bb = bell(1174.66, dur - 0.55, decay=1.8) * 0.5
    b[s:s + bb.size] += bb[: n - s]
    return conv(fade(swell + b, 0.01, 0.5), reverb_ir(3.0, 1.0))


# ---------------------------------------------------------------------------
# Music: a slow, airy pad loop with sparse bells. Circular rendering + circular
# reverb so the loop point is inaudible.
# ---------------------------------------------------------------------------

def music():
    bpm_bar = 8.0                 # seconds per chord
    chords = [
        [146.83, 220.00, 277.18, 329.63, 440.00],   # D maj9 (no 3rd low)  D A C# E A
        [123.47, 185.00, 246.94, 293.66, 369.99],   # B m7                 B F# B D F#
        [98.00, 196.00, 246.94, 293.66, 369.99],    # G maj7               G G B D F#
        [110.00, 164.81, 220.00, 293.66, 329.63],   # A sus4               A E A D E
        [146.83, 220.00, 293.66, 369.99, 440.00],   # D                    D A D F# A
        [123.47, 185.00, 246.94, 329.63, 369.99],   # B m11
        [98.00, 146.83, 246.94, 293.66, 440.00],    # G add9
        [110.00, 164.81, 220.00, 277.18, 329.63],   # A
    ]
    L = int(bpm_bar * len(chords) * SR)
    out = np.zeros((2, L))
    t_full = np.arange(L) / SR

    def place(sig, start, pan):
        s = int(start * SR) % L
        idx = (np.arange(sig.size) + s) % L
        l = np.cos(pan * np.pi / 2)
        r = np.sin(pan * np.pi / 2)
        np.add.at(out[0], idx, sig * l)
        np.add.at(out[1], idx, sig * r)

    # Pads: detuned sine stacks with slow crossfades between chords.
    for ci, ch in enumerate(chords):
        start = ci * bpm_bar
        dur = bpm_bar * 1.9
        n = int(dur * SR)
        t = np.arange(n) / SR
        env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.6
        for vi, fr in enumerate(ch):
            for det, pan in [(-0.0035, 0.3), (0.0035, 0.7)]:
                f = fr * (1 + det)
                vib = 1 + 0.0018 * np.sin(2 * np.pi * (0.13 + 0.03 * vi) * t + vi)
                ph = 2 * np.pi * np.cumsum(f * vib) / SR
                sig = (np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)) * env
                amp = 0.10 if vi == 0 else 0.055
                place(sig * amp, start, pan)

    # Sparse bells on a D-major pentatonic, generative but seeded.
    pent = [587.33, 659.25, 739.99, 880.0, 987.77, 1174.66, 1318.51]
    tt = 1.0
    while tt < bpm_bar * len(chords) - 0.5:
        fr = pent[rng.integers(0, len(pent))]
        b = bell(fr, 5.0, decay=2.0, partials=((1, 1.0), (2.0, 0.22), (3.01, 0.06))) * rng.uniform(0.05, 0.09)
        place(b, tt, rng.uniform(0.2, 0.8))
        tt += rng.choice([2.0, 3.0, 4.0, 5.0, 6.0])

    # Soft air bed.
    air = shaped_noise(L, 300, 3500, tilt=-4, channels=2) * 0.012
    out += air * periodic_mod(L, [(3, 1), (5, 0.5)], 0.5)

    # Gentle lowpass via FFT (periodic).
    f = np.fft.rfftfreq(L, 1 / SR)
    lp = 1 / np.sqrt(1 + (f / 4200) ** 4)
    out = np.stack([np.fft.irfft(np.fft.rfft(c) * lp, L) for c in out])

    wet = conv(out, reverb_ir(6.0, 2.2), circular=True)
    mix = out * 0.7 + wet * 0.55
    return mix


def main():
    os.makedirs(OUT, exist_ok=True)
    print("synthesizing ->", OUT)
    write("roll_stone", roll_stone(), -3)
    write("roll_polished", roll_polished(), -3)
    write("roll_rough", roll_rough(), -3)
    write("wind", wind(), -3)
    write("thud", thud(), -1)
    write("chime", chime(), -1)
    write("goal", goal(), -1)
    write("ui_hover", ui_hover(), -3)
    write("ui_click", ui_click(), -2)
    write("tick", tick(), -3)
    write("fall", fall(), -1)
    write("materialize", materialize(), -1)
    write("begin", begin(), -1)
    write("music", music(), -2, quality=3)


if __name__ == "__main__":
    main()
