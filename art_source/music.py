"""Makes the four radio tracks from nothing but arithmetic, so there is nothing to license.
Usage: python3 art_source/music.py assets/music    (needs numpy and ffmpeg)
Every track is mixed round a circle, so the end runs into the start without a click."""
import os
import subprocess
import sys

import numpy as np

SR = 44100
rng = np.random.default_rng(254)
NOTES = {n: i for i, n in enumerate(["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"])}


def midi(name):
    """"Eb4" -> 63"""
    return NOTES[name[:-1]] + 12 * (int(name[-1]) + 1)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def adsr(n, a, d, s, r):
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / a) * (s + (1 - s) * np.exp(-np.maximum(0, t - a) / d))
    tail = min(n, int(r * SR))
    env[n - tail:] *= np.linspace(1, 0, tail) ** 1.5
    return env


def lowpass(x, cut):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / cut) ** 4), len(x))


def highpass(x, cut):
    return x - lowpass(x, cut)


class Track:
    def __init__(self, bpm, bars, swing=0.0):
        self.beat = 60.0 / bpm
        self.n = int(round(bars * 4 * self.beat * SR))
        self.swing = swing
        self.dry = np.zeros((2, self.n))
        self.wet = np.zeros((2, self.n))
        self.duck = np.ones(self.n)
        self.under = np.zeros((2, self.n))      # everything the kick drum pushes down
        self.memo = {}

    def at(self, beat):
        """Seconds for a beat, with the off sixteenths a little late when the track swings."""
        k = round(beat * 4)
        late = self.swing * self.beat / 4 if abs(beat * 4 - k) < 1e-6 and k % 2 == 1 else 0.0
        return beat * self.beat + late

    def put(self, x, beat, vol=1.0, pan=0.0, room=0.15, ducked=False, loose=0.004):
        i = int((self.at(beat) + (rng.normal(0, loose) if loose else 0.0)) * SR)
        idx = np.arange(i, i + len(x)) % self.n
        left, right = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        bus = self.under if ducked else self.dry
        for ch, g in enumerate((left, right)):
            np.add.at(bus[ch], idx, x * vol * g)
            np.add.at(self.wet[ch], idx, x * vol * g * room)

    def play(self, voice, note, beat, beats, vol=1.0, **how):
        m = midi(note) if isinstance(note, str) else note
        key = (voice.__name__, m, round(beats, 3))
        if key not in self.memo:
            self.memo[key] = voice(hz(m), beats * self.beat)
        self.put(self.memo[key], beat, vol * rng.uniform(0.9, 1.05), **how)

    def chord(self, voice, notes, beat, beats, vol=1.0, strum=0.0, **how):
        for i, n in enumerate(notes.split()):
            self.play(voice, n, beat + i * strum, beats, vol, **how)

    def kick_ducks(self, beat, depth=0.35):
        i = int(self.at(beat) * SR)
        m = int(0.22 * SR)
        self.duck[np.arange(i, i + m) % self.n] *= 1 - depth * np.linspace(1, 0, m) ** 1.5

    def save(self, path, room=1.6, bright=7000):
        # The room is a burst of fading noise, laid round the circle like the rest.
        out = self.dry + self.under * self.duck
        m = min(self.n, int(room * 1.5 * SR))
        for ch in range(2):
            tail = np.zeros(self.n)
            tail[:m] = rng.normal(0, 1, m) * np.exp(-np.arange(m) / SR * 6.9 / room)
            tail = highpass(lowpass(tail, bright), 250)
            tail /= np.sqrt((tail ** 2).sum())
            out[ch] += np.fft.irfft(np.fft.rfft(self.wet[ch]) * np.fft.rfft(tail), self.n)
            out[ch] = highpass(out[ch], 32)
        out /= np.sqrt((out ** 2).mean()) / 0.17
        out = np.tanh(out * 1.05)
        out *= 0.89 / np.abs(out).max()
        raw = (out.T * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "2.5", path], input=raw, check=True)
        print("%s  %.1f s  %d KB" % (path, self.n / SR, os.path.getsize(path) // 1024))


# ---- Instruments. Each takes a pitch and a length in seconds.

def rhodes(f, sec):
    n = int((sec + 0.5) * SR)
    t = np.arange(n) / SR
    bell = np.sin(2 * np.pi * f * 14 * t) * np.exp(-t * 14) * 0.25
    x = np.sin(2 * np.pi * f * t + 1.1 * np.exp(-t * 2.2) * np.sin(2 * np.pi * f * t) + bell)
    x += 0.35 * np.sin(2 * np.pi * f * 2.001 * t) * np.exp(-t * 3)
    return x * adsr(n, 0.004, 1.3, 0.15, 0.4) * (1 + 0.12 * np.sin(2 * np.pi * 4.6 * t))


def organ(f, sec):
    n = int((sec + 0.12) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    turn = 0.0035 * np.sin(2 * np.pi * 6.1 * t)       # the turning speaker
    for h, g in ((0.5, 0.5), (1, 1.0), (1.5, 0.35), (2, 0.6), (3, 0.28), (4, 0.22), (6, 0.08), (8, 0.08)):
        x += g * np.sin(2 * np.pi * f * h * (t + turn / 6.1))
    return 0.42 * x * adsr(n, 0.012, 1, 1, 0.1) * (1 + 0.14 * np.sin(2 * np.pi * 6.1 * t + 1))


def choir(f, sec):
    """Five voices a little out of tune, through the shape of an open "aah"."""
    n = int((sec + 0.35) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k in range(5):
        bend = 0.012 / 5.2 * np.sin(2 * np.pi * (5.0 + 0.2 * k) * t + k * 1.3)
        x += 2 * ((f * (1 + 0.0016 * (k - 2)) * (t + bend * 0.12) + k * 0.21) % 1.0) - 1
    fr = np.fft.rfftfreq(n, 1 / SR)
    shape = sum(g * np.exp(-((fr - c) / w) ** 2) for c, w, g in ((750, 160, 1.0), (1200, 180, 0.6), (2700, 320, 0.22))) + 0.25 * np.exp(-(fr / 420) ** 2)
    return np.fft.irfft(np.fft.rfft(x) * shape, n) * adsr(n, 0.12, 1, 1, 0.3) * 0.75


def bass(f, sec):
    n = int((sec + 0.05) * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * f * t) + 0.5 * np.sin(4 * np.pi * f * t) * np.exp(-t * 5) + 0.22 * np.sin(6 * np.pi * f * t) * np.exp(-t * 9)
    return np.tanh(1.3 * x) * adsr(n, 0.006, 0.7, 0.45, 0.05)


def sub(f, sec):
    n = int((sec + 0.08) * SR)
    t = np.arange(n) / SR
    return np.tanh(1.6 * np.sin(2 * np.pi * f * t)) * adsr(n, 0.01, 1.5, 0.7, 0.08)


def guitar(f, sec):
    """A plucked string: noise going round a loop as long as one wave, losing its edge each time."""
    n = int((sec + 0.25) * SR)
    size = SR / f
    whole = int(size)
    burst = rng.uniform(-1, 1, whole + 1)
    burst = burst - np.roll(burst, max(1, whole // 7))         # picked near the bridge
    blocks = n // whole + 2
    x = np.empty(blocks * whole)
    loop = burst[:whole]
    for b in range(blocks):
        x[b * whole:(b + 1) * whole] = loop
        loop = 0.996 * (0.72 * loop + 0.28 * np.roll(loop, 1))
    # Played back at the right speed, which puts it in tune.
    pos = np.arange(n) * whole / size
    y = np.interp(pos, np.arange(len(x)), x)
    y = highpass(lowpass(y, 5200), 150)
    return 0.8 * y / np.abs(y).max() * adsr(n, 0.001, 0.5, 0.25, 0.2)


def bell(f, sec):
    n = int((sec + 0.9) * SR)
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * f * t + 1.4 * np.exp(-t * 5) * np.sin(2 * np.pi * f * 3.0 * t)) * adsr(n, 0.003, 0.5, 0.0, 0.3)


# ---- Drums

def kick(low=48, long=0.32):
    t = np.arange(int(long * 1.6 * SR)) / SR
    return np.sin(2 * np.pi * (low * t + 90 / 38 * (1 - np.exp(-t * 38)))) * np.exp(-t / long * 2.6) + 0.25 * np.exp(-t * 500) * rng.uniform(-1, 1, len(t))


def snare(tone=190, noise=0.8):
    t = np.arange(int(0.24 * SR)) / SR
    return 0.6 * np.sin(2 * np.pi * tone * t) * np.exp(-t * 28) + noise * highpass(rng.uniform(-1, 1, len(t)), 1300) * np.exp(-t * 19)


def hat(long=0.03):
    t = np.arange(int(long * 5 * SR)) / SR
    return highpass(rng.uniform(-1, 1, len(t)), 7500) * np.exp(-t / long)


def clap():
    t = np.arange(int(0.25 * SR)) / SR
    x = highpass(lowpass(rng.uniform(-1, 1, len(t)), 3500), 700)
    env = sum(np.where(t >= d, np.exp(-(t - d) * (160 if d < 0.03 else 24)), 0) for d in (0, 0.011, 0.022, 0.031))
    return x * env


def rim():
    t = np.arange(int(0.08 * SR)) / SR
    return (np.sin(2 * np.pi * 1700 * t) + 0.6 * np.sin(2 * np.pi * 860 * t)) * np.exp(-t * 90)


# ---- The four tracks

def gospel(path):
    k = Track(92, 16)
    chords = ["C3 G3 E4 C4", "F3 A3 F4 C4", "C3 G3 E4 C4", "G3 B3 F4 D4", "A2 A3 E4 C4", "F3 A3 F4 C4", "C3 G3 E4 C4", "G3 B3 F4 D4",
              "C3 Bb3 E4 C4", "F3 A3 F4 C4", "F#3 A3 Eb4 C4", "G3 G3 E4 C4", "A2 A3 C#4 G4", "D3 A3 F4 C4", "G3 B3 F4 D4", "C3 G3 E4 C4"]
    roots = ["C2", "F2", "C2", "G2", "A2", "F2", "C2", "G2", "C2", "F2", "F#2", "G2", "A2", "D2", "G2", "C2"]
    tune = {0: [(0, "G4", 1.5), (2, "A4", 1), (3, "G4", 1)], 1: [(0, "A4", 1.5), (2, "C5", 2)], 2: [(0, "G4", 1.5), (2, "E4", 1), (3, "G4", 1)], 3: [(0, "D5", 3)],
            4: [(0, "E5", 1.5), (2, "D5", 1), (3, "C5", 1)], 5: [(0, "A4", 1.5), (2, "C5", 2)], 6: [(0, "G4", 1), (1, "A4", 1), (2, "C5", 1), (3, "E5", 1)], 7: [(0, "D5", 3)],
            8: [(0, "E5", 2), (2, "G5", 2)], 9: [(0, "F5", 1.5), (2, "C5", 2)], 10: [(0, "Eb5", 2), (2, "C5", 2)], 11: [(0, "E5", 3)],
            12: [(0, "G5", 1.5), (2, "E5", 2)], 13: [(0, "F5", 1), (1, "E5", 1), (2, "D5", 2)], 14: [(0, "B4", 1), (1, "D5", 1), (2, "F5", 2)], 15: [(0, "E5", 1), (1, "D5", 1), (2, "C5", 2)]}
    for b, notes in enumerate(chords):
        at = b * 4
        upper = " ".join(notes.split()[1:])
        k.chord(organ, notes, at, 1.4, 0.16, pan=-0.25, room=0.25)
        for off in (1.5, 2.5, 3.5):
            k.chord(organ, upper, at + off, 0.4, 0.13, pan=-0.25, room=0.25)
        third = roots[b]
        for off, up, length in ((0, 0, 0.9), (1.5, 0, 0.4), (2, 7, 0.9), (3, 12, 0.45), (3.5, 10 if b % 4 == 3 else 7, 0.45)):
            k.play(bass, midi(third) + up, at + off, length, 0.5, room=0.02)
        for off, note, length in tune[b]:
            k.play(choir, note, at + off, length, 0.26, room=0.45, pan=0.2)
            k.play(choir, midi(note) - (4 if note[:-1] in ("E", "B", "A") else 5), at + off, length, 0.17, room=0.45, pan=-0.4)
        for beat in range(4):
            k.put(kick(50, 0.24), at + beat, 0.5 if beat % 2 == 0 else 0.3, room=0.03)
            if beat % 2:
                k.put(clap(), at + beat, 0.75, pan=0.15, room=0.3)
                k.put(clap(), at + beat, 0.5, pan=-0.35, room=0.3, loose=0.009)
                k.put(snare(200, 0.5), at + beat, 0.2)
            for s in range(4):                                   # tambourine
                k.put(hat(0.035), at + beat + s / 4, (0.2, 0.09, 0.16, 0.1)[s], pan=0.45, room=0.15)
    k.save(path, room=2.0)


def rnb(path):
    k = Track(74, 16, swing=0.22)
    chords = [("F2", "A3 C4 E4 G4"), ("E2", "G3 B3 D4 G4"), ("D2", "F3 A3 C4 E4"), ("C2", "Eb3 G3 Bb3 D4"),
              ("Bb1", "D3 F3 A3 C4"), ("A1", "C#3 G3 Bb3 F4"), ("D2", "F3 A3 C4 E4"), ("C2", "E3 Bb3 D4 A4")]
    tune = {0: [(1, "C5", 0.5), (1.5, "E5", 0.5), (2, "G5", 1.5)], 1: [(0.5, "D5", 0.5), (1, "B4", 2)], 2: [(1, "A4", 0.5), (1.5, "C5", 0.5), (2, "E5", 1)], 3: [(0, "D5", 1), (2.5, "Bb4", 1)],
            4: [(1, "A4", 0.5), (1.5, "C5", 0.5), (2, "F5", 1.5)], 5: [(0.5, "E5", 0.5), (1, "C#5", 2)], 6: [(0, "D5", 2)], 7: [(2, "E5", 0.5), (2.5, "D5", 0.5), (3, "C5", 1)]}
    for b in range(16):
        root, notes = chords[b % 8]
        at = b * 4
        k.chord(rhodes, notes, at, 2.3, 0.19, strum=0.02, pan=-0.2, room=0.3, ducked=True)
        k.chord(rhodes, notes, at + 2.75, 1.1, 0.13, strum=0.015, pan=-0.2, room=0.3, ducked=True)
        for off, up, length in ((0, 0, 1.3), (1.75, 0, 0.5), (2.5, 7, 0.6), (3.5, 12 if b % 2 else 0, 0.45)):
            k.play(sub, midi(root) + up, at + off, length, 0.42, room=0.0, ducked=True)
        if b >= 4:
            for off, note, length in tune[b % 8]:
                k.play(bell, note, at + off, length, 0.17, pan=0.35, room=0.6)
                k.play(bell, note, at + off + 0.75, length, 0.05, pan=-0.6, room=0.6)      # an echo
        if b >= 8:
            for i, n in enumerate(notes.split()[1:]):
                k.play(choir, n, at, 3.7, 0.075, pan=(-0.6, 0.0, 0.6)[i], room=0.5, ducked=True)
        for beat in (0, 1.75, 2.5) if b % 2 == 0 else (0, 0.75, 2.5):
            k.put(kick(45, 0.36), at + beat, 0.62, room=0.02, loose=0.0)
            k.kick_ducks(at + beat)
        for beat in (1, 3):
            k.put(clap(), at + beat, 0.55, room=0.35)
            k.put(rim(), at + beat, 0.16, room=0.3, pan=0.2)
        for s in range(16):
            k.put(hat(0.018), at + s / 4, (0.17, 0.06, 0.13, 0.08)[s % 4], pan=0.3, room=0.05)
        k.put(hat(0.12), at + 3.5, 0.11, pan=0.3)
    k.save(path, room=2.2, bright=5500)


def hiphop(path):
    k = Track(91, 16, swing=0.3)
    chords = [("D2", "F3 A3 C4 E4"), ("Bb1", "D3 F3 A3 C4"), ("G1", "Bb3 D4 F4 A4"), ("A1", "G3 C#4 E4 Bb4")]
    riff = [[(0.5, "D5"), (0.75, "F5"), (1.5, "E5"), (2.25, "C5")], [(0.5, "D5"), (1.5, "A4"), (1.75, "C5"), (2.5, "D5")],
            [(0.5, "D5"), (0.75, "F5"), (1.5, "G5"), (2.25, "F5")], [(0.5, "E5"), (1.25, "C#5"), (2, "Bb4"), (3, "A4")]]
    for b in range(16):
        root, notes = chords[b % 4]
        at = b * 4
        for off, length in ((0, 0.7), (1.75, 0.4), (2.5, 0.9)):
            k.chord(rhodes, notes, at + off, length, 0.18, pan=-0.3, room=0.15, ducked=True)
        for off, up, length in ((0, 0, 0.7), (0.75, 0, 0.3), (1.75, 12, 0.3), (2.5, 0, 0.6), (3.25, 7, 0.3), (3.5, 10, 0.4)):
            k.play(bass, midi(root) + up, at + off, length, 0.62, room=0.0, ducked=True)
        if b % 8 >= 2:
            for off, note in riff[b % 4]:
                k.play(guitar, note, at + off, 0.6, 0.26, pan=0.35, room=0.3)
        for beat in (0, 0.75, 2.5) if b % 2 == 0 else (0, 1.75, 2.25, 2.5):
            k.put(kick(52, 0.26), at + beat, 0.85, room=0.03, loose=0.0)
            k.kick_ducks(at + beat, 0.3)
        for beat in (1, 3):
            k.put(snare(185, 0.9), at + beat, 0.62, room=0.18, loose=0.003)
        if b % 4 == 3:
            k.put(snare(185, 0.9), at + 3.75, 0.3, room=0.18)
        for s in range(8):
            k.put(hat(0.022), at + s / 2, 0.24 if s % 2 == 0 else 0.15, pan=0.2, room=0.04)
        k.put(hat(0.022), at + 1.75, 0.12, pan=0.2)
        k.put(hat(0.11), at + 3.5, 0.13, pan=0.2)
    k.save(path, room=1.0, bright=4500)


def benga(path):
    k = Track(136, 32)
    # Two guitars answer each other over a bass that never stops, the way benga is built.
    chords = ["G", "G", "C", "D", "G", "G", "C", "D"]
    tones = {"G": ["G4", "B4", "D5", "G5"], "C": ["G4", "C5", "E5", "G5"], "D": ["F#4", "A4", "D5", "F#5"]}
    roots = {"G": "G2", "C": "C2", "D": "D2"}
    lead_up = {"G": ["B5", "A5", "G5", "D5", "E5", "G5"], "C": ["C6", "B5", "G5", "E5", "G5", "A5"], "D": ["A5", "G5", "F#5", "D5", "E5", "F#5"]}
    for b in range(32):
        c = chords[b % 8]
        at = b * 4
        low = tones[c]
        order = (0, 2, 1, 3, 2, 1, 2, 3) if b % 2 == 0 else (3, 2, 1, 2, 0, 2, 1, 2)
        for s, i in enumerate(order):
            k.play(guitar, low[i], at + s / 2, 0.45, 0.32 if s % 2 == 0 else 0.25, pan=-0.45, room=0.16)
        if b >= 8 and not 16 <= b < 20:
            line = lead_up[c]
            for s, i in enumerate((0, 1, 2, 3, 4, 5) if b % 2 == 0 else (2, 1, 0, 1, 2, 3)):
                k.play(guitar, line[i], at + (0, 0.5, 1, 2, 2.5, 3)[s], 0.4, 0.3, pan=0.45, room=0.22)
                if b >= 24:
                    k.play(guitar, midi(line[i]) - (3 if line[i][:-1] in ("G", "C", "D") else 4), at + (0, 0.5, 1, 2, 2.5, 3)[s], 0.4, 0.18, pan=0.1, room=0.22)
        root = midi(roots[c])
        for off, up in ((0, 0), (1, 7), (1.5, 12), (2, 0), (2.5, 4), (3, 7), (3.5, 9 if b % 2 else 4)):
            k.play(bass, root + up, at + off, 0.42, 0.6, room=0.02)
        for beat in range(4):
            k.put(kick(56, 0.17), at + beat, 0.55, room=0.02)
            k.put(hat(0.02), at + beat + 0.5, 0.24, pan=0.15)
            k.put(hat(0.012), at + beat, 0.12, pan=0.15)
        k.put(rim(), at + 1, 0.2, pan=-0.1, room=0.2)
        k.put(rim(), at + 2.5, 0.2, pan=-0.1, room=0.2)
        k.put(snare(230, 0.6), at + 3, 0.26, room=0.15)
        if b % 8 == 7:
            for s in range(4):
                k.put(snare(230, 0.6), at + 3 + s / 4, 0.2 + 0.05 * s, room=0.15)
    k.save(path, room=1.2)


out = sys.argv[1]
for make in (gospel, rnb, hiphop, benga):
    folder = os.path.join(out, make.__name__)
    os.makedirs(folder, exist_ok=True)
    make(os.path.join(folder, "stand_in.ogg"))
