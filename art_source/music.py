"""Makes the radio tracks and the menu music from nothing but arithmetic, so there is nothing to license.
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
        # Small phone speakers have no deep notes, so the middle and the top have to carry the beat.
        fr = np.fft.rfftfreq(self.n, 1 / SR)
        tone = 0.62 + 0.38 / (1 + (110 / np.maximum(fr, 1)) ** 4) + 1.5 / (1 + (2600 / np.maximum(fr, 1)) ** 2)
        for ch in range(2):
            out[ch] = np.fft.irfft(np.fft.rfft(out[ch]) * tone, self.n)
        out /= np.sqrt((out ** 2).mean()) / 0.17
        out = np.tanh(out * 1.05)
        out *= 0.8 / np.abs(out).max()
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


def piano(f, sec):
    """Bright and short in the middle, for chords that push the song along."""
    n = int((sec + 0.25) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for h in range(1, 9):
        x += np.sin(2 * np.pi * f * h * np.sqrt(1 + 0.0004 * h * h) * t + h) * np.exp(-t * (1.6 + 0.9 * h)) / h ** 1.1
    x += 0.2 * np.exp(-t * 180) * rng.uniform(-1, 1, n)
    return 0.8 * x * adsr(n, 0.002, 1.2, 0.35, 0.2)


def brass(f, sec):
    """Saw waves that open up and close again, like three horns together."""
    n = int((sec + 0.1) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for h in range(1, 15):
        if f * h < 9000:
            shut = np.exp(-h * (0.1 + 0.35 * np.exp(-t * 30) + 0.12 * np.minimum(t * 3, 1)))
            x += (np.sin(2 * np.pi * f * h * t) + 0.7 * np.sin(2 * np.pi * f * 1.004 * h * t + h) + 0.7 * np.sin(2 * np.pi * f * 0.996 * h * t)) * shut
    return 0.5 * x * adsr(n, 0.012, 0.3, 0.6, 0.08)


def marimba(f, sec):
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    return (np.sin(2 * np.pi * f * t) * np.exp(-t * 8) + 0.35 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 26) + 0.12 * np.exp(-t * 300) * rng.uniform(-1, 1, n)) * adsr(n, 0.001, 1, 1, 0.1)


def log_drum(f, sec):
    """The deep knocking bass of the dance floors: a drum that drops onto its note."""
    n = int((sec + 0.12) * SR)
    t = np.arange(n) / SR
    turn = 2 * np.pi * (f * t + f * 0.9 / 45 * (1 - np.exp(-t * 45)))
    return np.tanh(2.2 * (np.sin(turn) + 0.35 * np.sin(2 * turn) * np.exp(-t * 12))) * adsr(n, 0.002, 0.35, 0.3, 0.1)


# ---- Drums

def kick(low=48, long=0.32):
    t = np.arange(int(long * 1.6 * SR)) / SR
    return np.sin(2 * np.pi * (low * t + 90 / 38 * (1 - np.exp(-t * 38)))) * np.exp(-t / long * 2.6) + 0.25 * np.exp(-t * 500) * rng.uniform(-1, 1, len(t)) + 0.3 * np.sin(2 * np.pi * 1100 * t) * np.exp(-t * 160)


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


def shaker(long=0.04):
    n = int(long * 3 * SR)
    t = np.arange(n) / SR
    return highpass(lowpass(rng.uniform(-1, 1, n), 9500), 4500) * np.minimum(t / (long * 0.4), 1) * np.exp(-np.maximum(0, t - long * 0.4) / long * 2)


def tambourine():
    t = np.arange(int(0.2 * SR)) / SR
    ring = sum(np.sin(2 * np.pi * c * t + c) for c in (6200, 7400, 8900, 10300)) * 0.18
    return (ring + highpass(rng.uniform(-1, 1, len(t)), 6500)) * np.exp(-t * 26)


def crash():
    t = np.arange(int(1.6 * SR)) / SR
    return highpass(rng.uniform(-1, 1, len(t)), 4000) * np.exp(-t * 3.2)


def fill(k, at, vol=0.4):
    """Snare drums that run up to the next part, on the last beat of a bar."""
    for s in range(4):
        k.put(snare(210, 0.7), at + 3 + s / 4, vol * (0.55 + 0.15 * s), room=0.15)


# ---- The tracks. All have a kick on every beat, and something new every eight bars.

def gospel(path):
    """Sunday morning praise: clapping, a piano that never sits still, a choir that answers, and up a tone for the end."""
    k = Track(126, 32, swing=0.12)
    chords = [("C2", "E4 G4 C5"), ("F2", "F4 A4 C5"), ("C2", "E4 G4 C5"), ("G2", "D4 G4 B4"), ("A2", "E4 A4 C5"), ("F2", "F4 A4 C5"), ("G2", "F4 G4 B4"), ("C2", "E4 G4 C5")]
    call = {0: [(0, "G4", 0.5), (0.5, "G4", 0.5), (1, "A4", 0.5), (1.5, "C5", 1.2)], 1: [(1, "A4", 0.5), (1.5, "C5", 0.5), (2, "D5", 1.5)],
            2: [(0, "E5", 0.5), (0.5, "D5", 0.5), (1, "C5", 0.5), (1.5, "E5", 1.2)], 3: [(1, "D5", 0.5), (1.5, "B4", 0.5), (2, "D5", 1.5)],
            4: [(0, "E5", 0.5), (0.5, "E5", 0.5), (1, "D5", 0.5), (1.5, "C5", 1.2)], 5: [(1, "A4", 0.5), (1.5, "C5", 0.5), (2, "F5", 1.5)],
            6: [(0, "D5", 0.5), (0.5, "D5", 0.5), (1, "E5", 0.5), (1.5, "F5", 1), (2.5, "D5", 1)], 7: [(0, "C5", 1.8)]}
    for b in range(32):
        root, notes = chords[b % 8]
        at = b * 4
        up = 2 if b >= 24 else 0
        high = [midi(n) + up for n in notes.split()]
        for off, length in ((0, 0.6), (0.75, 0.4), (1.5, 0.7), (2.5, 0.4), (3, 0.4), (3.5, 0.4)):
            for n in high:
                k.play(piano, n, at + off, length, 0.2, pan=-0.3, room=0.12)
        for n in high:
            k.play(organ, n - 12, at, 3.8, 0.07, pan=0.35, room=0.25)
        low = midi(root) + up
        for off, step in ((0, 0), (0.5, 12), (1, 0), (1.5, 7), (2, 0), (2.5, 12), (3, 7), (3.5, 9 if b % 2 else 10)):
            k.play(bass, low + step, at + off, 0.42, 0.5, room=0.02)
        if b >= 4:
            for off, note, length in call[b % 8]:
                k.play(choir, midi(note) + up, at + off, length, 0.3, room=0.4, pan=0.1)
                k.play(choir, midi(note) + up - (4 if note[:-1] in ("E", "B", "A") else 5), at + off, length, 0.2, room=0.4, pan=-0.4)
                if b >= 16:
                    k.play(brass, midi(note) + up, at + off, min(length, 0.5), 0.05, room=0.25, pan=0.5)
        for beat in range(4):
            k.put(kick(52, 0.22), at + beat, 0.62, room=0.02, loose=0.0)
            if beat % 2:
                k.put(clap(), at + beat, 0.62, room=0.3)
                k.put(snare(200, 0.7), at + beat, 0.3, room=0.15)
            for s in range(4):
                k.put(tambourine(), at + beat + s / 4, (0.1, 0.05, 0.2, 0.06)[s], pan=0.45, room=0.12)
        if b >= 16:
            k.put(clap(), at + 3.5, 0.35, room=0.3)
        if b % 8 == 7:
            fill(k, at)
        if b % 8 == 0:
            k.put(crash(), at, 0.2, room=0.2)
    k.save(path, room=1.4)


def rnb(path):
    """Warm chords over an afro-pop beat: the clap is where the hips go, not where the kick is."""
    k = Track(106, 28, swing=0.14)
    chords = [("D2", "F3 A3 C4 E4"), ("Bb1", "F3 A3 Bb3 D4"), ("F2", "F3 A3 C4 G4"), ("C2", "E3 G3 C4 D4")]
    hook = {0: [(0, "A4"), (0.75, "C5"), (1.5, "D5"), (2.5, "F5"), (3, "E5")], 1: [(0, "D5"), (0.75, "C5"), (1.5, "A4"), (3, "C5")],
            2: [(0, "A4"), (0.75, "C5"), (1.5, "F5"), (2.5, "G5"), (3, "F5")], 3: [(0, "E5"), (0.75, "D5"), (1.5, "C5"), (2.5, "D5")]}
    for b in range(28):
        root, notes = chords[b % 4]
        at = b * 4
        for off, length in ((0, 0.6), (0.75, 0.5), (1.5, 0.8), (2.5, 0.4), (3.25, 0.5)):
            k.chord(rhodes, notes, at + off, length, 0.15, pan=-0.2, room=0.2, ducked=True)
        for off, step, length in ((0, 0, 0.6), (0.75, 0, 0.4), (1.5, 7, 0.6), (2.5, 12, 0.35), (3, 7, 0.4), (3.5, 0, 0.35)):
            k.play(bass, midi(root) + step + (12 if midi(root) < 36 else 0), at + off, length, 0.5, room=0.0, ducked=True)
            k.play(sub, midi(root) + step, at + off, length, 0.2, room=0.0, ducked=True)
        if b >= 4:
            for off, note in hook[b % 4]:
                k.play(marimba, midi(note) + (12 if 12 <= b < 20 else 0), at + off, 0.5, 0.36, pan=0.3, room=0.3)
                k.play(bell, note, at + off + 0.75, 0.4, 0.05, pan=-0.6, room=0.5)
        if b >= 12:
            for i, n in enumerate(notes.split()[1:]):
                k.play(choir, midi(n) + 12, at, 1.4, 0.09, pan=(-0.6, 0.0, 0.6)[i], room=0.4, ducked=True)
                k.play(choir, midi(n) + 12, at + 2.5, 1.1, 0.09, pan=(-0.6, 0.0, 0.6)[i], room=0.4, ducked=True)
        if b >= 20:
            for off, up in ((0.5, 0), (1, 3), (2, 7), (2.75, 3)):
                k.play(guitar, midi(notes.split()[1]) + 12 + (up if b % 4 == 0 else 0), at + off, 0.3, 0.16, pan=0.6, room=0.2)
        for beat in range(4):
            k.put(kick(48, 0.24), at + beat, 0.72 if beat % 2 == 0 else 0.5, room=0.02, loose=0.0)
            k.kick_ducks(at + beat, 0.3)
        for beat, vol in ((0.75, 0.3), (1.5, 0.6), (2.75, 0.3), (3.5, 0.6)):
            k.put(clap() if vol > 0.5 else rim(), at + beat, vol, room=0.22, pan=0.0 if vol > 0.5 else -0.3)
        for s in range(16):
            k.put(shaker(), at + s / 4, (0.3, 0.13, 0.22, 0.15)[s % 4], pan=0.4, room=0.06)
        k.put(hat(0.08), at + 2.5, 0.12, pan=-0.3)
        if b % 8 == 7 or b == 27:
            fill(k, at, 0.3)
        if b in (4, 12, 20):
            k.put(crash(), at, 0.16, room=0.2)
    k.save(path, room=1.6, bright=6000)


def hiphop(path):
    """Street party: a dembow drum, horn stabs, a heavy bass and a crowd that shouts along."""
    k = Track(102, 28)
    roots = ["E2", "E2", "C2", "D2"]
    stabs = ["E4 G4 B4", "E4 G4 B4", "E4 G4 C5", "F#4 A4 D5"]
    riff = {0: [(0, "E5"), (0.75, "G5"), (1.5, "E5"), (2.5, "D5"), (3, "E5")], 1: [(0, "E5"), (0.75, "G5"), (1.5, "A5"), (2.5, "G5"), (3, "E5")],
            2: [(0, "C5"), (0.75, "E5"), (1.5, "G5"), (2.5, "E5"), (3, "D5")], 3: [(0, "D5"), (0.75, "F#5"), (1.5, "A5"), (2.25, "G5"), (3, "F#5")]}
    for b in range(28):
        i = b % 4
        at = b * 4
        root = midi(roots[i])
        for off, step, length in ((0, 0, 0.65), (0.75, 0, 0.5), (1.5, 0, 0.4), (2, 0, 0.6), (2.75, 7, 0.4), (3.5, 10 if i < 2 else 12, 0.35)):
            k.play(log_drum, root + step, at + off, length, 0.5, room=0.02, ducked=True)
        for off, length in ((0, 0.3), (1.5, 0.3)) if b % 2 == 0 else ((0, 0.3), (1.5, 0.3), (2.75, 0.2), (3.5, 0.25)):
            k.chord(brass, stabs[i], at + off, length, 0.11, pan=-0.25, room=0.2)
        if 4 <= b < 12 or b >= 16:
            for off, note in riff[i]:
                k.play(marimba, note, at + off, 0.4, 0.34, pan=0.35, room=0.25)
                if b >= 20:
                    k.play(brass, midi(note), at + off, 0.3, 0.09, pan=0.2, room=0.2)
        if b >= 8 and b % 2 == 1:
            for off in (2, 3):       # "hey! hey!"
                for n in stabs[i].split():
                    k.play(choir, n, at + off, 0.18, 0.24, room=0.35)
        for beat in range(4):
            k.put(kick(50, 0.24), at + beat, 0.85, room=0.02, loose=0.0)
            k.kick_ducks(at + beat, 0.35)
        for beat in (0.75, 1.5, 2.75, 3.5):
            k.put(snare(200, 0.9), at + beat, 0.5, room=0.14, loose=0.0)
            if beat in (1.5, 3.5):
                k.put(clap(), at + beat, 0.4, room=0.2)
        for s in range(16):
            k.put(hat(0.016), at + s / 4, (0.2, 0.09, 0.24, 0.1)[s % 4], pan=0.25, room=0.04)
        if b % 4 == 3:
            for s in range(6):
                k.put(hat(0.012), at + 3 + s / 8, 0.12 + 0.02 * s, pan=0.25)
        if b % 8 == 7 or b == 27:
            fill(k, at, 0.45)
        if b in (4, 8, 16, 20):
            k.put(crash(), at, 0.18, room=0.2)
    k.save(path, room=0.9, bright=5000)


def benga(path):
    """Two guitars answer each other over a bass that never stops, the way benga is built, and now nobody stays seated."""
    k = Track(148, 40)
    chords = ["G", "G", "C", "D", "G", "G", "C", "D"]
    tones = {"G": ["G4", "B4", "D5", "G5"], "C": ["G4", "C5", "E5", "G5"], "D": ["F#4", "A4", "D5", "F#5"]}
    roots = {"G": "G2", "C": "C2", "D": "D2"}
    lead_up = {"G": ["B5", "A5", "G5", "D5", "E5", "G5"], "C": ["C6", "B5", "G5", "E5", "G5", "A5"], "D": ["A5", "G5", "F#5", "D5", "E5", "F#5"]}
    for b in range(40):
        c = chords[b % 8]
        at = b * 4
        low = tones[c]
        order = (0, 2, 1, 3, 2, 1, 2, 3) if b % 2 == 0 else (3, 2, 1, 2, 0, 2, 1, 2)
        for s, i in enumerate(order):
            k.play(guitar, low[i], at + s / 2, 0.42, 0.34 if s % 2 == 0 else 0.27, pan=-0.45, room=0.14)
        if b >= 4 and not 24 <= b < 28:
            line = lead_up[c]
            fast = b >= 28               # the climax, where the lead guitar runs
            times = [s / 2 for s in range(8)] if fast else [0, 0.5, 1, 2, 2.5, 3]
            turns = (0, 1, 2, 3, 4, 5, 4, 2) if fast else (0, 1, 2, 3, 4, 5)
            if b % 2:
                turns = (2, 1, 0, 1, 2, 3, 2, 1) if fast else (2, 1, 0, 1, 2, 3)
            for off, i in zip(times, turns):
                k.play(guitar, line[i], at + off, 0.36, 0.36, pan=0.45, room=0.2)
                if b >= 12:
                    k.play(guitar, midi(line[i]) - (3 if line[i][:-1] in ("G", "C", "D") else 4), at + off, 0.36, 0.2, pan=0.1, room=0.2)
        if 16 <= b < 24 or b >= 32:
            for off, length in ((0, 0.4), (1.5, 0.4), (3, 0.6)):
                for n in low[1:]:
                    k.play(brass, n, at + off, length, 0.065, pan=0.0, room=0.2)
        root = midi(roots[c])
        for off, up in ((0, 0), (0.5, 0), (1, 7), (1.5, 12), (2, 0), (2.5, 4), (3, 7), (3.5, 9 if b % 2 else 4)):
            k.play(bass, root + up, at + off, 0.38, 0.6, room=0.02)
        for beat in range(4):
            k.put(kick(56, 0.17), at + beat, 0.75, room=0.02, loose=0.0)
            k.put(hat(0.03), at + beat + 0.5, 0.3, pan=0.15)
            k.put(shaker(0.03), at + beat, 0.16, pan=0.4)
            k.put(shaker(0.03), at + beat + 0.25, 0.1, pan=0.4)
            k.put(shaker(0.03), at + beat + 0.75, 0.12, pan=0.4)
        for beat in (1, 3):
            k.put(snare(230, 0.6), at + beat, 0.36, room=0.12)
        for beat in (0, 0.75, 1.5, 2.5, 3):
            k.put(rim(), at + beat, 0.2, pan=-0.2, room=0.15)
        if b % 8 == 7:
            fill(k, at, 0.4)
        if b % 8 == 4 or b == 28:
            k.put(crash(), at, 0.14, room=0.2)
    k.save(path, room=1.1)


def menu(path):
    """What plays behind the menus: bright and bouncing, with a tune that is easy to keep."""
    k = Track(114, 32, swing=0.1)
    chords = [("A1", "C4 E4 G4 B4"), ("F1", "C4 E4 F4 A4"), ("C2", "C4 E4 G4 D5"), ("G1", "B3 D4 G4 A4")]
    hook = {0: [(0, "E5"), (0.5, "G5"), (1, "A5"), (1.75, "G5"), (2.5, "E5"), (3, "D5")], 1: [(0, "C5"), (0.5, "D5"), (1, "E5"), (2.5, "C5"), (3, "D5")],
            2: [(0, "E5"), (0.5, "G5"), (1, "A5"), (1.75, "C6"), (2.5, "A5"), (3, "G5")], 3: [(0, "D5"), (0.5, "E5"), (1, "D5"), (1.75, "B4"), (2.5, "D5")]}
    for b in range(32):
        root, notes = chords[b % 4]
        at = b * 4
        quiet = 16 <= b < 20                 # a breath in the middle
        for off, length in ((0.5, 0.35), (1.5, 0.35), (2.25, 0.3), (3.5, 0.4)):
            k.chord(piano, notes, at + off, length, 0.14, pan=-0.25, room=0.2, ducked=True)
        if not quiet:
            for off, step, length in ((0, 12, 0.5), (0.75, 12, 0.3), (1.5, 0, 0.6), (2.5, 12, 0.3), (2.75, 19, 0.3), (3.5, 12, 0.35)) if b % 2 == 0 else ((0, 12, 0.5), (1.25, 12, 0.3), (1.5, 19, 0.4), (2.5, 0, 0.7), (3.5, 24, 0.3)):
                k.play(log_drum, midi(root) + step, at + off, length, 0.5, room=0.03, ducked=True)
        if b >= 4:
            for off, note in hook[b % 4]:
                k.play(marimba, note, at + off, 0.4, 0.42, pan=0.25, room=0.3)
                if b >= 8 and not quiet:
                    k.play(guitar, midi(note) - 12, at + off, 0.35, 0.16, pan=-0.5, room=0.2)
        if 12 <= b:
            for i, n in enumerate(notes.split()[1:]):
                k.play(choir, midi(n), at, 3.6, 0.06, pan=(-0.6, 0.0, 0.6)[i], room=0.45, ducked=True)
        if b >= 24:
            for off in (0, 1.5, 3):
                k.chord(brass, " ".join(notes.split()[1:]), at + off, 0.25, 0.06, pan=0.4, room=0.2)
        for beat in range(4):
            k.put(kick(50, 0.24), at + beat, 0.7, room=0.02, loose=0.0)
            k.kick_ducks(at + beat, 0.35)
            k.put(hat(0.05), at + beat + 0.5, 0.18, pan=-0.2, room=0.05)
        for beat in (1, 3):
            k.put(clap(), at + beat, 0.5, room=0.25)
        for s in range(16):
            k.put(shaker(), at + s / 4, (0.26, 0.12, 0.3, 0.14)[s % 4], pan=0.4, room=0.06)
        if b % 8 == 7 or b == 19:
            fill(k, at, 0.35)
        if b % 8 == 4:
            k.put(crash(), at, 0.15, room=0.25)
    k.save(path, room=1.5, bright=6500)


if __name__ == "__main__":
    out = sys.argv[1]
    for make in (gospel, rnb, hiphop, benga, menu):
        folder = os.path.join(out, make.__name__)
        os.makedirs(folder, exist_ok=True)
        make(os.path.join(folder, "stand_in.ogg"))
