"""The music, the background of every place and the sounds that aren't from anything real, synthesised.
The rest comes from elevenlabs.py. Needs numpy, scipy and ffmpeg."""
import os
import subprocess
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 44100
rng = np.random.default_rng(3)


def t_(d):
    return np.arange(int(SR * d)) / SR


def env(d, a=0.005, r=0.1, curve=4.0):
    t = t_(d)
    return np.minimum(t / max(a, 1e-4), 1) * np.exp(-curve * t / d) * np.minimum((d - t) / max(min(r, d), 1e-4), 1)


def noise(d):
    return rng.normal(size=int(SR * d)) * 0.35


def filt(x, kind, f, order=2):
    return sosfilt(butter(order, np.clip(np.array(f) / (SR / 2), 1e-4, 0.99), kind, output='sos'), x)


def sweep(d, f0, f1, shape='sine', power=1.0):
    t = t_(d)
    f = f0 + (f1 - f0) * (t / d) ** power
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == 'sine':
        return np.sin(ph)
    if shape == 'saw':
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    return np.sign(np.sin(ph)) * 0.6


def mix(*parts):
    """Each part is (start seconds, samples)."""
    n = max(int(s * SR) + len(x) for s, x in parts)
    out = np.zeros(n)
    for s, x in parts:
        i = int(s * SR)
        out[i:i + len(x)] += x
    return out


def hz(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def pluck(note, d=1.2, bright=0.5, damp=0.996):
    f = hz(note)
    period = max(2, int(SR / f - 0.5))
    x = np.zeros(int(SR * d))
    burst = rng.uniform(-1, 1, period)
    burst = lfilter([bright], [1, bright - 1], burst)
    x[:period] = burst
    a = np.zeros(period + 2)
    a[0] = 1
    a[period] = -damp * 0.5
    a[period + 1] = -damp * 0.5
    y = lfilter([1], a, x)
    return y * np.minimum((d - t_(d)) / 0.05, 1) * 0.6


def bell(note, d=1.5, ratio=2.76, amount=2.0):
    t = t_(d)
    f = hz(note)
    return np.sin(2 * np.pi * f * t + amount * np.exp(-5 * t / d) * np.sin(2 * np.pi * f * ratio * t)) * env(d, 0.002, 0.1, 5)


def pad(note, d, a=0.4, r=0.6, bright=900, voices=(-0.08, 0.0, 0.07)):
    t = t_(d)
    y = np.zeros(len(t))
    for v in voices:
        f = hz(note + v)
        ph = rng.uniform(0, 1)
        y += 2 * ((f * t + ph) % 1) - 1
    y = filt(y / len(voices), 'low', bright)
    return y * np.minimum(t / a, 1) * np.minimum((d - t) / r, 1) * 0.5


def choir(note, d):
    y = pad(note, d, 0.5, 0.8, 4000, (-0.12, -0.04, 0.05, 0.13))
    return (filt(y, 'band', (450, 850)) * 1.4 + filt(y, 'band', (1000, 1500)) * 0.6 + filt(y, 'low', 300) * 0.4)


def reed(note, d, a=0.03):
    """Something between a bassoon and an accordion."""
    t = t_(d)
    f = hz(note) * (1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(t / 0.25, 1))
    ph = np.cumsum(f) / SR
    y = np.sign(np.sin(2 * np.pi * ph)) * 0.5 + (2 * (ph % 1) - 1) * 0.5
    y = filt(y, 'low', min(hz(note) * 5, 5000))
    return y * np.minimum(t / a, 1) * np.minimum((d - t) / 0.06, 1) * (0.75 + 0.25 * np.exp(-6 * t)) * 0.4


def organ(note, d):
    t = t_(d)
    f = hz(note)
    y = sum(w * np.sin(2 * np.pi * f * k * t) for k, w in ((0.5, .5), (1, 1), (2, .7), (3, .35), (4, .4), (6, .2), (8, .15)))
    return y * np.minimum(t / 0.01, 1) * np.minimum((d - t) / 0.08, 1) * 0.22


def harpsi(note, d=0.6):
    return pluck(note, d, 0.95, 0.994) * 0.8 + pluck(note + 12, d, 0.95, 0.99) * 0.35


def kick():
    return sweep(0.35, 150, 42, power=0.35) * env(0.35, 0.001, 0.05, 6) + filt(noise(0.35), 'high', 2500) * env(0.35, 0.001, 0.01, 60) * 0.5


def timpani(note, d=1.2):
    return sweep(d, hz(note) * 1.08, hz(note), power=0.2) * env(d, 0.002, 0.2, 5) + filt(noise(d), 'low', 300) * env(d, 0.002, 0.1, 25)


def snare():
    return filt(noise(0.22), 'band', (900, 7000)) * env(0.22, 0.001, 0.03, 7) * 1.6 + sweep(0.22, 230, 150) * env(0.22, 0.001, 0.03, 12) * 0.5


def hat(d=0.06):
    return filt(noise(d), 'high', 7000) * env(d, 0.001, 0.01, 6) * 0.8


def reverb(x, size=1.4, wet=0.25, dark=3500):
    n = int(SR * size)
    out = []
    for seed in (1, 2):
        g = np.random.default_rng(seed).normal(size=n) * np.exp(-6.5 * np.arange(n) / n)
        g[:int(0.012 * SR)] = 0
        g = filt(g, 'low', dark)
        g /= np.sqrt((g ** 2).sum())
        ch = x if x.ndim == 1 else x[:, seed - 1]
        out.append(np.concatenate([ch, np.zeros(n)]) * (1 - wet * 0.3) + np.concatenate([fftconvolve(ch, g), [0]]) * wet)
    return np.stack(out, 1)


# --- effects ----------------------------------------------------------------------

def clack(f=1400, d=0.05):
    return filt(noise(d), 'band', (f * 0.7, f * 1.5)) * env(d, 0.0005, 0.01, 8) * 2.2 + np.sin(2 * np.pi * f * 0.5 * t_(d)) * env(d, 0.0005, 0.01, 14) * 0.4


def effects():
    e = {}
    for i in range(3):
        e[f'step{i}'] = filt(noise(0.09), 'band', (180 + i * 40, 900 + i * 150)) * env(0.09, 0.002, 0.02, 7) * 1.3
    e['click'] = clack(1900, 0.035) * 0.6
    e['hover'] = clack(2600, 0.02) * 0.25
    e['select'] = mix((0, pluck(76, 0.3, 0.8) * 0.6), (0.05, pluck(83, 0.35, 0.8) * 0.6))
    e['miss'] = mix((0, filt(noise(0.18), 'band', (900, 4000)) * np.sin(np.pi * t_(0.18) / 0.18) ** 2 * 0.7), (0.07, sweep(0.22, 520, 210, 'saw') * env(0.22, 0.01, 0.05, 4) * 0.16))
    e['heal'] = mix(*[(i * 0.07, bell(n, 0.8, 2, 1.2) * 0.4) for i, n in enumerate((72, 76, 79, 84))])
    e['loot'] = mix(*[(i * 0.09, harpsi(n, 0.6) * 0.7) for i, n in enumerate((67, 72, 76, 79))])
    e['reveal'] = mix(*[(k * 0.028, filt(noise(0.09), 'band', (240, 1100)) * env(0.09, 0.001, 0.02, 7) * (0.4 + 0.6 * np.sin(np.pi * k / 24))) for k in range(24)], (0, timpani(38, 1.0) * 0.5))
    e['zap'] = sweep(0.28, 1700, 180, 'square', 0.5) * env(0.28, 0.001, 0.05, 4) * 0.4 * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 63 * t_(0.28)))) + filt(noise(0.28), 'high', 4000) * env(0.28, 0.001, 0.05, 6) * 0.5
    e['teleport'] = mix((0, sweep(0.4, 220, 1500, power=2) * env(0.4, 0.05, 0.1, 1.5) * 0.35), (0.1, bell(88, 0.6, 1.5, 3) * 0.35))
    e['hex'] = mix((0, sweep(0.7, 300, 150) * (0.6 + 0.4 * np.sin(2 * np.pi * 11 * t_(0.7))) * env(0.7, 0.05, 0.2, 2) * 0.5), (0, choir(56, 0.8) * 0.8), (0, choir(62, 0.8) * 0.8))
    e['spawn'] = mix((0, sweep(0.5, 60, 190, 'saw', 1.5) * env(0.5, 0.1, 0.1, 1) * 0.3), (0.35, kick() * 0.8), (0.35, choir(50, 0.6)))
    e['turn'] = mix((0, timpani(43, 0.6) * 0.7), (0, reed(55, 0.25) * 0.7), (0.12, reed(62, 0.4) * 0.7))
    e['zargon'] = mix((0, timpani(36, 0.9)), (0, reed(48, 0.35)), (0.15, reed(49, 0.6)), (0, organ(36, 0.8) * 0.5))
    e['cheat'] = mix(*[(i * 0.11, reed(n, 0.14)) for i, n in enumerate((58, 57, 58, 61))], (0.44, reed(60, 0.5)))
    e['objection'] = mix((0, sweep(0.12, 900, 2600, 'saw') * 0.35 * env(0.12, 0.001, 0.02, 1)), (0.1, sweep(0.14, 2400, 500, 'saw') * 0.35 * env(0.14, 0.001, 0.02, 1)), (0.26, kick() * 1.3), (0.26, snare()), (0.26, organ(55, 0.7)), (0.26, organ(59, 0.7)), (0.26, organ(62, 0.7)))
    e['fate'] = mix(*[(i * 0.05, bell(n, 1.0, 1.5, 1.6) * 0.3) for i, n in enumerate((81, 88, 85, 93))])
    e['boon'] = mix(*[(i * 0.08, harpsi(n, 0.9) * 0.6) for i, n in enumerate((60, 64, 67, 72, 76))], (0.4, bell(84, 1.2, 2, 1) * 0.3))
    e['deny'] = mix((0, reed(48, 0.12)), (0.14, reed(45, 0.22)))
    e['combat'] = mix((0, timpani(38, 0.8)), (0.16, timpani(38, 0.8) * 0.7), (0.32, timpani(45, 1.1)), (0.32, organ(50, 0.8) * 0.7), (0.32, organ(57, 0.8) * 0.7))
    e['unlock'] = mix((0, clack(2600, 0.04)), (0.09, clack(1900, 0.05)), (0.2, clack(800, 0.09) * 1.2), (0.24, bell(83, 0.7, 2, 1.2) * 0.35))
    e['relic'] = mix(*[(i * 0.1, bell(n, 1.6, 2, 1.4) * 0.35) for i, n in enumerate((62, 69, 74, 78, 81))], (0, choir(62, 1.6) * 0.8), (0, choir(69, 1.6) * 0.6))
    e['alarm'] = mix(*[(i * 0.16, bell(79 + (i % 2) * 5, 0.35, 1.41, 3) * 0.5) for i in range(6)])
    e['bell'] = mix((0, bell(62, 2.4, 2.41, 2.5) * 0.7), (0, bell(74, 1.6, 1.7, 1.2) * 0.25))
    e['shove'] = mix((0, filt(noise(0.2), 'band', (200, 1200)) * env(0.2, 0.01, 0.05, 4) * 1.4), (0.05, sweep(0.18, 170, 70) * env(0.18, 0.001, 0.04, 5)))
    e['lute'] = mix(*[(i * 0.03, pluck(n, 1.3, 0.7) * 0.6) for i, n in enumerate((50, 57, 62, 66))], *[(0.32 + i * 0.13, pluck(n, 0.8, 0.8) * 0.6) for i, n in enumerate((74, 78, 76, 81))])
    e['win'] = mix(*[(b * 0.17, harpsi(n, 1.0) * 0.6 + np.pad(reed(n - 12, 0.3), (0, SR - int(0.3 * SR))) * 0.5) for b, n in ((0, 62), (1, 66), (2, 69), (3, 74), (5, 69), (6, 74))], (1.2, organ(50, 1.6) * .7), (1.2, organ(62, 1.6) * .7), (1.2, organ(66, 1.6) * .7), (1.2, organ(69, 1.6) * .7), (1.2, timpani(38, 1.5)))
    e['lose'] = mix(*[(i * 0.42, reed(n, 0.42 if i < 3 else 1.6, 0.05) + reed(n - 12, 0.42 if i < 3 else 1.6, 0.05)) for i, n in enumerate((58, 57, 56, 55))], (1.26, timpani(31, 1.6)))
    roomy = {'relic', 'bell', 'lute', 'alarm', 'unlock', 'zargon', 'objection', 'fate', 'win', 'lose', 'combat', 'boon', 'heal', 'reveal', 'spawn', 'hex', 'loot', 'teleport'}
    return {k: reverb(v, 1.1, 0.28) if k in roomy else np.stack([v, v], 1) for k, v in e.items()}


# --- places --------------------------------------------------------------------------

AIR = 16  # Seconds before a background starts over.


def air(rng, low, high, vol, sway=0.35):
    """Moving air: noise that swells and fades, with the end faded into the start."""
    x = filt(rng.standard_normal(int((AIR + 2) * SR)), 'band', (low, high))
    t = np.arange(len(x)) / SR
    x *= 1 + sway * np.sin(2 * np.pi * 2 * t / AIR) + sway * 0.6 * np.sin(2 * np.pi * 5 * t / AIR + 1)
    over = 2 * SR
    ramp = np.linspace(0, 1, over)
    x[:over] = x[:over] * np.sqrt(ramp) + x[AIR * SR:] * np.sqrt(1 - ramp)
    return x[:AIR * SR] * vol / np.sqrt((x ** 2).mean())


def scatter(x, rng, make, count, room=0.35):
    """Drops `count` one-off sounds around the loop, wrapping past the end."""
    for i in range(count):
        s = make(rng)
        s = reverb(np.stack([s, s], 1), 1.6, room)[:, 0] if room else s
        at = int(((i + rng.uniform(0, 0.8)) / count) * len(x))
        idx = (at + np.arange(len(s))) % len(x)
        np.add.at(x, idx, s)
    return x


def drip(rng):
    f = rng.uniform(900, 1900)
    return sweep(0.09, f, f * 1.7, power=0.5) * env(0.09, 0.002, 0.03, 5) * rng.uniform(0.04, 0.12)


def creak(rng):
    d = rng.uniform(0.5, 1.0)
    f = rng.uniform(60, 110)
    return sweep(d, f, f * 1.5, 'saw', 1.3) * env(d, 0.2, 0.2, 0.5) * 0.03 * (1 + 0.8 * np.sign(np.sin(2 * np.pi * rng.uniform(9, 15) * t_(d))))


def crackle(rng):
    d = rng.uniform(0.004, 0.02)
    return filt(rng.standard_normal(int(0.03 * SR)), 'band', (1200, 7000)) * np.exp(-np.arange(int(0.03 * SR)) / SR / d) * rng.uniform(0.05, 0.3)


def places():
    p = {}
    g = np.random.default_rng(3)
    p['cellar'] = scatter(scatter(air(g, 70, 320, 0.03), g, drip, 5), g, creak, 3)
    p['sewer'] = scatter(air(g, 300, 1500, 0.02, 0.15) + air(g, 60, 220, 0.03), g, drip, 16)
    p['crypt'] = scatter(air(g, 180, 520, 0.032, 0.6), g, lambda r: choir(r.choice([45, 46, 52]), 3.0)[:3 * SR] * 0.05, 3, 0.5)
    p['forge'] = scatter(scatter(air(g, 40, 160, 0.06, 0.2), g, crackle, 90, 0), g, lambda r: bell(r.choice([67, 69]), 0.8, 2.7, 3) * 0.035, 5, 0.6)
    tick = lambda i: (lambda r: filt(clack(1500 if i % 2 else 1150, 0.03), 'high', 600) * 0.05)
    x = air(g, 90, 260, 0.014)
    for i in range(AIR):
        s = tick(i)(g)
        x[i * SR:i * SR + len(s)] += s
    p['library'] = scatter(x, g, lambda r: filt(r.standard_normal(int(0.35 * SR)), 'high', 2500) * np.sin(np.pi * t_(0.35) / 0.35) ** 2 * 0.012, 4, 0.2)
    p['paper'] = scatter(air(g, 120, 400, 0.012), g, lambda r: filt(r.standard_normal(int(0.5 * SR)), 'band', (2500, 6000)) * np.abs(np.sin(np.pi * 7 * t_(0.5))) * 0.014, 7, 0.1)
    p['fire'] = scatter(air(g, 60, 420, 0.03, 0.3), g, crackle, 110, 0)
    p['fans'] = air(g, 150, 900, 0.03, 0.05) + sum(np.sin(2 * np.pi * f * np.arange(AIR * SR) / SR) * v for f, v in ((60, .02), (120, .012), (240, .005)))
    return p


# --- music ---------------------------------------------------------------------------

class Song:
    def __init__(self, bpm, beats):
        self.beat = 60 / bpm
        self.length = beats * self.beat
        self.buf = np.zeros((int((self.length + 6) * SR), 2))

    def add(self, beat, x, vol=1.0, pan=0.0):
        i = int(beat * self.beat * SR)
        x = x[:max(0, len(self.buf) - i)]
        self.buf[i:i + len(x), 0] += x * vol * np.sqrt(0.5 * (1 - pan))
        self.buf[i:i + len(x), 1] += x * vol * np.sqrt(0.5 * (1 + pan))

    def line(self, voice, start, notes, vol, pan=0.0, gate=0.95, **k):
        """notes: list of (midi or None, beats)."""
        b = start
        for n, d in notes:
            if n is not None:
                self.add(b, voice(n, d * self.beat * gate, **k), vol, pan)
            b += d
        return b

    def finish(self, wet=0.25, size=2.0):
        y = reverb(self.buf, size, wet, 3000)
        n = int(self.length * SR)
        out = y[:n].copy()
        tail = y[n:]
        while len(tail):  # fold the tail back on the start so the loop has no seam
            k = min(n, len(tail))
            out[:k] += tail[:k]
            tail = tail[k:]
        return out


def chord(root, kind):
    return [root + i for i in {'m': (0, 3, 7), 'M': (0, 4, 7), 'd': (0, 3, 6), 's': (0, 5, 7)}[kind]]


def title():
    s = Song(72, 64)
    prog = [(38, 'm'), (34, 'M'), (41, 'M'), (36, 'M'), (38, 'm'), (31, 'm'), (34, 'M'), (33, 'M')]
    for loop in range(2):
        for i, (r, k) in enumerate(prog):
            b = loop * 32 + i * 4
            notes = chord(r + 12, k)
            for n in notes:
                s.add(b, choir(n + 12, 4.4 * s.beat), 0.5, (n % 5 - 2) * 0.2)
            s.add(b, pad(r, 4.2 * s.beat, 0.1, 0.8, 400), 0.5)
            arp = [notes[0], notes[2], notes[0] + 12, notes[1] + 12, notes[2] + 12, notes[1] + 12, notes[0] + 12, notes[2]]
            for j, n in enumerate(arp):
                s.add(b + j * 0.5, pluck(n + 12, 1.8, 0.45), 0.55, -0.25 + 0.07 * j)
    tune = [(74, 1.5), (72, .5), (70, 1), (69, 1), (70, 2), (65, 2), (69, 1.5), (67, .5), (65, 1), (67, 1), (64, 4),
            (74, 1.5), (76, .5), (77, 1), (74, 1), (70, 2), (67, 2), (70, 1.5), (69, .5), (67, 1), (65, 1), (64, 2), (69, 2)]
    s.line(reed, 32, tune, 0.42, 0.15)
    for b in range(0, 64, 8):
        s.add(b, timpani(38, 2), 0.35)
    return s.finish(0.4, 2.8)


def explore():
    s = Song(100, 64)
    bass = [40, None, 47, None, 40, None, 46, 47, 40, None, 43, None, 45, 46, 47, None]
    riff = [(None, .5), (64, .5), (None, .5), (67, .5), (None, .5), (65, .5), (64, .5), (None, .5)]
    for bar in range(16):
        shift = [0, 0, 5, 5, 0, 0, -2, 0][bar % 8]
        for j in range(4):
            n = bass[(bar % 4) * 4 + j]
            if n:
                s.add(bar * 4 + j, pluck(n - 12 + shift, 0.45, 0.35, 0.985), 1.0, -0.1)
                s.add(bar * 4 + j, pluck(n + shift, 0.3, 0.5, 0.98), 0.4, 0.1)
        if bar % 2 == 0:
            s.line(lambda n, d: pluck(n, 0.25, 0.7, 0.98), bar * 4 + 2, [(m + shift if m else None, d) for m, d in riff[:4]], 0.5, 0.4)
        if bar % 4 == 3:
            s.add(bar * 4 + 3, clack(900, 0.06), 0.35, 0.5)
            s.add(bar * 4 + 3.5, clack(1200, 0.06), 0.25, 0.5)
    a = [(None, 1), (64, .5), (65, .5), (67, 1), (65, .5), (64, .5), (62, 1), (59, 1), (None, 2), (None, 1), (64, .5), (65, .5), (67, 1), (70, 1), (71, 1.5), (70, .5), (None, 2)]
    b = [(76, 1), (75, .5), (74, .5), (73, 1), (72, 1), (71, 2), (None, 2), (69, .5), (70, .5), (71, 1), (67, 1), (65, 1), (64, 2), (None, 2)]
    s.line(reed, 16, a, 0.4, -0.2, 0.6)
    s.line(reed, 32, b, 0.34, 0.25, 0.6)
    s.line(reed, 48, a, 0.4, -0.2, 0.6)
    s.line(lambda n, d: bell(n + 12, 0.9, 2, 1.2), 48, a, 0.16, 0.4)
    for bar in range(0, 16, 4):
        for n in (52, 59, 64):
            s.add(bar * 4, choir(n, 7 * s.beat), 0.22, 0.2)
    return s.finish(0.3, 2.0)


def crypt():
    """Bells and a choir that has been down here a while. Also played in the library."""
    s = Song(84, 64)
    prog = [(40, 'm'), (40, 'm'), (36, 'M'), (35, 'M'), (45, 'm'), (40, 'm'), (41, 'M'), (35, 'M')]
    for bar in range(16):
        r, k = prog[bar % 8]
        c = chord(r + 12, k)
        s.add(bar * 4, pluck(r - 12 if r > 40 else r, 1.6, 0.35, 0.994), 0.9)
        s.add(bar * 4 + 2.5, pluck(r + 7, 0.9, 0.35, 0.99), 0.45, 0.1)
        for n in c:
            s.add(bar * 4, choir(n + 12, 4.3 * s.beat), 0.3, (n % 5 - 2) * 0.2)
        for j, n in enumerate((c[0], c[2], c[1] + 12, c[2])):
            s.add(bar * 4 + j + 0.5, harpsi(n + 12, 0.7), 0.22, -0.35 + 0.2 * j)
        if bar % 4 == 3:
            s.add(bar * 4 + 3, clack(700, 0.06), 0.25, 0.5)
    tune = [(76, 1.5), (75, .5), (76, 1), (71, 1), (72, 2), (None, 2), (74, 1), (72, 1), (71, 1), (66, 1), (67, 1), (66, 1), (63, 2),
            (69, 1.5), (71, .5), (72, 1), (69, 1), (71, 2), (67, 2), (69, 1), (67, 1), (65, 1), (69, 1), (66, 2), (71, 2)]
    s.line(lambda n, d: bell(n + 12, 1.6, 2, 1.3), 0, tune, 0.26, 0.25)
    s.line(reed, 32, tune, 0.32, -0.2, 0.8)
    s.line(lambda n, d: bell(n + 12, 1.6, 2, 1.3), 32, tune, 0.12, 0.35)
    return s.finish(0.42, 2.8)


def forge():
    """Someone is working. It is not anybody here."""
    s = Song(112, 64)
    hammer = mix((0, bell(67, 0.5, 3.53, 3.5) * 0.5), (0, clack(2600, 0.05)), (0, kick() * 0.5))
    prog = [(38, 'm'), (38, 'm'), (41, 'M'), (36, 'M'), (38, 'm'), (34, 'M'), (31, 'm'), (33, 'M')]
    for bar in range(16):
        r, k = prog[bar % 8]
        c = chord(r + 24, k)
        for j, o in enumerate((0, None, 0, 7, None, 0, 12, 7)):
            if o is not None:
                s.add(bar * 4 + j * 0.5, pluck(r + o, 0.4, 0.45, 0.987), 0.95, -0.05)
        s.add(bar * 4 + 1, hammer, 0.32, 0.3)
        s.add(bar * 4 + 3, hammer, 0.22, -0.3)
        if bar % 2:
            s.add(bar * 4 + 3.5, hammer, 0.16, 0.4)
        s.add(bar * 4, kick(), 0.5)
        for n in c:
            s.add(bar * 4 + 1.5, reed(n - 12, 0.16), 0.2, 0.2)
            s.add(bar * 4, pad(n - 12, 4.1 * s.beat, 0.3, 0.6, 700), 0.16, -0.2)
    a = [(None, .5), (69, .5), (69, .5), (70, .5), (69, 1), (65, 1), (62, 2), (None, 2), (None, .5), (65, .5), (65, .5), (67, .5), (69, 1), (72, 1), (67, 2), (None, 2),
         (None, .5), (69, .5), (69, .5), (70, .5), (69, 1), (74, 1), (70, 2), (None, 2), (70, 1), (69, 1), (67, 1), (62, 1), (64, 2), (61, 2)]
    s.line(reed, 0, a, 0.36, 0.1, 0.7)
    s.line(reed, 32, a, 0.34, -0.15, 0.7)
    s.line(reed, 32, [(n - 12 if n else None, d) for n, d in a], 0.24, 0.25, 0.7)
    return s.finish(0.25, 1.7)


def drums(s, bars, pattern, vol=1.0):
    k, sn, h = kick(), snare(), hat()
    for bar in range(bars):
        for i, ch in enumerate(pattern[bar % len(pattern)]):
            b = bar * 4 + i * 0.5
            if ch in 'kK':
                s.add(b, k, 0.9 * vol)
            if ch in 's':
                s.add(b, sn, 0.6 * vol, 0.05)
            s.add(b, h, (0.22 if i % 2 else 0.32) * vol, 0.35)


def combat():
    s = Song(144, 96)
    prog = [(43, 'm'), (43, 'm'), (39, 'M'), (41, 'M'), (43, 'm'), (46, 'M'), (48, 'm'), (38, 'M')]
    drums(s, 24, ['k.s.k.s.', 'k.s.kks.', 'k.s.k.s.', 'k.skk.ss'])
    for bar in range(24):
        r, kind = prog[bar % 8]
        c = chord(r, kind)
        for j in range(8):
            s.add(bar * 4 + j * 0.5, pluck(r - 12 + (12 if j in (3, 6) else 0), 0.28, 0.6, 0.985), 0.95, -0.05)
        for j, n in enumerate([c[0], c[1], c[2], c[1], c[0] + 12, c[2], c[1], c[2]]):
            s.add(bar * 4 + j * 0.5, harpsi(n + 24, 0.3), 0.3, 0.35 if j % 2 else -0.35)
        if bar % 2 == 0:
            for n in c:
                s.add(bar * 4, organ(n + 12, 0.35), 0.35, 0.1)
    lead = [(74, 1), (70, .5), (74, .5), (75, 1), (74, 1), (72, .5), (74, .5), (72, .5), (70, .5), (67, 2),
            (70, 1), (67, .5), (70, .5), (72, 1), (70, 1), (69, 1.5), (65, .5), (69, 2),
            (74, 1), (70, .5), (74, .5), (79, 1), (77, 1), (77, .5), (74, .5), (70, .5), (74, .5), (72, 2),
            (75, 1), (74, .5), (72, .5), (74, 1), (72, .5), (70, .5), (69, 1), (66, 1), (69, 1), (74, 1)]
    s.line(reed, 32, lead, 0.42, 0.0, 0.85)
    s.line(reed, 64, lead, 0.36, -0.15, 0.85)
    s.line(reed, 64, [(n - 5 if n in (74, 79) else n - 4 if n else None, d) for n, d in lead], 0.2, 0.3, 0.85)
    return s.finish(0.16, 1.2)


def boss():
    s = Song(156, 96)
    drums(s, 24, ['k.skk.sk', 'kkskk.ss'], 1.05)
    roots = [36, 36, 37, 36, 39, 38, 37, 43]
    for bar in range(24):
        r = roots[bar % 8]
        for j, o in enumerate((0, 0, 12, 0, 0, 13, 12, 7)):
            s.add(bar * 4 + j * 0.5, pluck(r + o, 0.25, 0.8, 0.985), 0.9)
            s.add(bar * 4 + j * 0.5, reed(r + o, 0.14), 0.35)
        for j in ((0, 1.5, 3) if bar % 2 == 0 else (0, 1, 1.5, 2.5)):
            for n in chord(r + 24, 'd' if bar % 4 == 2 else 'm'):
                s.add(bar * 4 + j, organ(n, 0.25), 0.36, (n % 3 - 1) * 0.3)
        if bar % 4 == 0:
            s.add(bar * 4, timpani(36, 1.4), 0.7)
        for n in chord(r + 24, 'm'):
            s.add(bar * 4, choir(n + 12, 4 * s.beat), 0.3, 0.2)
    lead = [(84, 1.5), (83, .5), (84, 1), (87, 1), (85, 1.5), (84, .5), (82, 1), (79, 1), (80, 1), (79, .5), (77, .5), (75, 1), (77, 1), (74, 2), (71, 1), (74, 1)]
    for st in (32, 48, 64, 80):
        s.line(organ, st, lead, 0.5, 0.1, 0.9)
        if st >= 64:
            s.line(organ, st, [(n - 12, d) for n, d in lead], 0.4, -0.2, 0.9)
    return s.finish(0.22, 1.8)


def camp():
    s = Song(116, 96)
    prog = [(41, 'M'), (38, 'm'), (46, 'M'), (36, 'M'), (41, 'M'), (45, 'm'), (46, 'M'), (36, 'M')]
    for bar in range(32):
        r, k = prog[bar % 8]
        c = chord(r + 12, k)
        s.add(bar * 3, pluck(r, 1.0, 0.4, 0.99), 0.9, -0.1)
        for j in (1, 2):
            for n in c:
                s.add(bar * 3 + j, pluck(n, 0.4, 0.5, 0.985), 0.32, 0.25)
    a = [(69, 2), (72, 1), (74, 1), (72, 1), (69, 1), (70, 2), (74, 1), (72, 3), (69, 2), (67, 1), (69, 1), (72, 1), (76, 1), (74, 2), (70, 1), (67, 3)]
    b = [(77, 2), (76, 1), (74, 2), (72, 1), (74, 1), (72, 1), (70, 1), (67, 3), (69, 1), (70, 1), (72, 1), (76, 2), (72, 1), (70, 1), (69, 1), (67, 1), (65, 3)]
    s.line(reed, 0, a, 0.32, -0.15, 0.9)
    s.line(lambda n, d: bell(n + 12, 1.2, 2, 1.0), 24, b, 0.3, 0.2)
    s.line(reed, 48, a, 0.32, -0.15, 0.9)
    s.line(reed, 72, b, 0.32, -0.1, 0.9)
    s.line(lambda n, d: bell(n + 12, 1.2, 2, 1.0), 72, b, 0.16, 0.3)
    return s.finish(0.3, 2.0)


def level(x, peak=0.89, rms=None):
    x = x - x.mean(0)
    if rms:
        x = x * (rms / np.sqrt((x ** 2).mean()))
        x = np.tanh(x * 1.05)
    m = np.abs(x).max()
    return x * (peak / m) if (m > peak or not rms) else x


def write(path, x):
    data = (np.clip(x, -1, 1) * 32767).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


VOLUME = dict(hover=.25, click=.4, select=.5, step0=.3, step1=.3, step2=.3, miss=.55)


def encode(path, quality, rate=32000, mono=True):
    codec = ['-c:a', 'libvorbis'] if VORBIS else ['-c:a', 'vorbis', '-strict', '-2']
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f'{path}.wav', '-ar', str(rate), *(['-ac', '1'] if mono else []), *codec, '-q:a', str(quality), f'{path}.ogg'], check=True)
    os.remove(f'{path}.wav')


def render_song(args):
    name, out = args
    x = level(globals()[name](), 0.89, 0.13)
    write(f'{out}/{name}.wav', x)
    encode(f'{out}/{name}', 2, 44100, False)
    return f'{name}: {len(x) / SR:.1f}s peak {np.abs(x).max():.2f} rms {np.sqrt((x ** 2).mean()):.3f} seam {np.abs(x[0] - x[-1]).max():.3f}'


VORBIS = 'libvorbis' in subprocess.run(['ffmpeg', '-hide_banner', '-encoders'], capture_output=True, text=True).stdout


def main(out):
    os.makedirs(f'{out}/sfx', exist_ok=True)
    os.makedirs(f'{out}/music', exist_ok=True)
    for name, x in effects().items():
        x = level(x) * VOLUME.get(name, 0.75)
        quiet = np.abs(x).max(1) > 0.0006
        write(f'{out}/sfx/{name}.wav', x[:len(quiet) - quiet[::-1].argmax()])
        encode(f'{out}/sfx/{name}', 3)
    os.makedirs(f'{out}/places', exist_ok=True)
    for name, x in places().items():
        write(f'{out}/places/{name}.wav', np.stack([x, x], 1) * 2.2)
        encode(f'{out}/places/{name}', 1, 24000)
    with ProcessPoolExecutor(7) as pool:
        for line in pool.map(render_song, [(n, f'{out}/music') for n in ('title', 'explore', 'combat', 'boss', 'camp', 'crypt', 'forge')]):
            print(line)


if __name__ == '__main__':
    main(sys.argv[1])
