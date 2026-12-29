#!/usr/bin/env python3
"""Composes and plays the music of the game. Original work: no recordings and no samples.

  tools/wb py tools/assets/build_music.py            every piece, four at a time
  tools/wb py tools/assets/build_music.py dawn       only some

A plucked string, a wooden flute, low strings, a bell and a frame drum are computed from
their overtones, put into a room, and packed as Ogg Vorbis with oggenc. All pieces share one
short theme, so that the game has a voice of its own."""
import os
import subprocess
import sys
import tempfile
import wave
from concurrent.futures import ProcessPoolExecutor

import numpy as np

SR = 44100
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "music"))
NAMES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def hertz(note):
    """'F#3' to its frequency."""
    name, octave = note[:-1], int(note[-1])
    return 440.0 * 2 ** ((NAMES[name] + 12 * (octave + 1) - 69) / 12)


def band(x, low, high, soft=.35):
    f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-9
    return np.fft.irfft(np.fft.rfft(x) / (1 + (low / f) ** (2 / soft)) / (1 + (f / high) ** (2 / soft)), len(x))


class Piece:
    def __init__(self, seconds, seed, loop=False, room=2.6, wet=.34):
        self.n = int(seconds * SR)
        self.rng = np.random.default_rng(seed)
        self.loop = loop
        self.room, self.wet = room, wet
        self.tail = 0 if loop else int(room * 1.4 * SR)
        self.dry = np.zeros((2, self.n + self.tail))
        self.known = {}

    def put(self, sound, at, gain, pan=0.):
        """pan -1 left, 1 right. What runs over the end of a loop begins it again."""
        start = int(at * SR)
        left, right = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        size = self.dry.shape[1]
        if self.loop:
            at_ = (start + np.arange(len(sound))) % size
            np.add.at(self.dry[0], at_, sound * gain * left)
            np.add.at(self.dry[1], at_, sound * gain * right)
            return
        if start < 0 or start >= size:
            return
        sound = sound[:size - start]
        self.dry[0, start:start + len(sound)] += sound * gain * left
        self.dry[1, start:start + len(sound)] += sound * gain * right

    # ---- instruments
    def string(self, note, soft=.5):
        """A plucked gut string over a wooden box."""
        key = ("s", note, round(soft, 1))
        if key not in self.known:
            f = hertz(note)
            length = float(np.clip(5.2 * (130 / f) ** .45, 1.4, 6.5))
            n = int(length * SR)
            t = np.arange(n) / SR
            x = np.zeros(n)
            for k in range(1, 26):
                fk = f * k * np.sqrt(1 + .00009 * k * k)
                if fk > 9000:
                    break
                size = abs(np.sin(np.pi * k * .23)) / k ** (1.15 + .9 * soft)
                x += size * np.sin(2 * np.pi * fk * t + .3 * k) * np.exp(-t * (1.0 + .32 * k) / length * 3.2)
            knock = band(self.rng.normal(0, 1, n), 120, 900) * np.exp(-t / .018)
            x += knock / max(np.max(np.abs(knock)), 1e-9) * .10 * np.max(np.abs(x))
            x *= np.minimum(t / .0025, 1) * np.minimum((length - t) / .2, 1)
            self.known[key] = x / np.max(np.abs(x))
        return self.known[key]

    def flute(self, notes, breath=.05):
        """One phrase in one breath: [(note, seconds), ...]."""
        total = sum(d for _, d in notes) + .5
        n = int(total * SR)
        t = np.arange(n) / SR
        pitch, loud, at = np.zeros(n), np.zeros(n), 0.
        previous = hertz(notes[0][0])
        for i, (note, d) in enumerate(notes):
            a, b = int(at * SR), int((at + d) * SR) if i < len(notes) - 1 else n
            s = np.arange(b - a) / SR
            f = hertz(note)
            pitch[a:b] = f + (previous - f) * np.exp(-s / .028)
            swell = .72 + .28 * np.sin(np.pi * np.clip(s / d, 0, 1)) - (.22 * np.exp(-s / .05) if i else 0)
            loud[a:b] = swell
            previous = f
            at += d
        loud *= np.minimum(t / .11, 1) * np.clip((total - t - .05) / .45, 0, 1) ** 1.4
        wobble = np.clip((t - .35) / .8, 0, 1) * np.sin(2 * np.pi * 4.7 * t + 1.0)
        pitch *= 1 + .0045 * wobble
        loud *= 1 + .07 * wobble
        turn = 2 * np.pi * np.cumsum(pitch) / SR
        x = np.sin(turn) + .24 * np.sin(2 * turn + .4) + .10 * np.sin(3 * turn) + .03 * np.sin(4 * turn)
        air = band(self.rng.normal(0, 1, n), 700, 4200)
        return (x + breath * air / np.std(air) * 1.3) * loud * .75

    def bow(self, note, seconds, rise=1.6, fall=2.2, bright=.5):
        """A few low strings that swell and go."""
        n = int((seconds + fall) * SR)
        t = np.arange(n) / SR
        f = hertz(note)
        x = np.zeros(n)
        for voice in range(3):
            off = 1 + (voice - 1) * .0016 + .0007 * np.sin(2 * np.pi * (.13 + .05 * voice) * t + voice * 2)
            turn = 2 * np.pi * np.cumsum(f * off) / SR + self.rng.uniform(0, 6)
            for k in range(1, 11):
                if f * k > 4500:
                    break
                x += np.sin(k * turn + k) / k ** (2.1 - .8 * bright)
        shape = np.minimum(t / rise, 1) ** 1.5 * np.clip((seconds + fall - t) / fall, 0, 1) ** 1.5
        return x * shape / 4.2

    def bell(self, note, soft=1.):
        f = hertz(note)
        n = int(5.5 * SR)
        t = np.arange(n) / SR
        x = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / d) for r, a, d in ((1, 1, 1.9), (2.003, .32, 1.1), (2.76, .20 * soft, .6), (5.4, .07 * soft, .25)))
        return x * np.minimum(t / .006, 1)

    def drum(self, f=62., hard=.5):
        n = int(1.6 * SR)
        t = np.arange(n) / SR
        turn = 2 * np.pi * np.cumsum(f * (1 + .55 * np.exp(-t / .028))) / SR
        skin = band(self.rng.normal(0, 1, n), 180, 1500) * np.exp(-t / .03)
        x = np.sin(turn) * np.exp(-t / .34) + .45 * np.sin(1.59 * turn) * np.exp(-t / .13) + hard * .5 * skin / np.max(np.abs(skin))
        return x * np.minimum(t / .002, 1)

    # ---- playing
    def pluck(self, note, at, gain=.3, pan=0., soft=.5):
        """Nobody plays exactly on the beat, nor twice as loud."""
        self.put(self.string(note, soft), max(at + self.rng.normal(0, .009), 0), gain * self.rng.uniform(.84, 1.1), pan + self.rng.uniform(-.08, .08))

    def strum(self, notes, at, gain=.22, spread=.045, soft=.6):
        for i, note in enumerate(notes):
            self.pluck(note, at + i * spread, gain, -.35 + .7 * i / max(len(notes) - 1, 1), soft)

    def finish(self, name, loud=-19.0):
        """Adds the room, levels the piece and packs it."""
        size = self.dry.shape[1]
        n = int(self.room * 1.5 * SR)
        t = np.arange(n) / SR
        wet = np.zeros_like(self.dry)
        rng = np.random.default_rng(99)
        for side in range(2):
            echo = np.zeros(n)
            for low, high, share, length in ((80, 500, 1., 1.), (500, 2200, .9, .8), (2200, 7000, .45, .42)):
                echo += band(rng.normal(0, 1, n), low, high) * share * np.exp(-6.9 * t / (self.room * length))
            echo = np.concatenate([np.zeros(int((.021 + .006 * side) * SR)), echo])
            echo /= np.sqrt(np.sum(echo ** 2))
            source = band(self.dry[side] * .75 + self.dry[1 - side] * .25, 130, 6000)
            if self.loop:
                around = np.zeros(size)
                np.add.at(around, np.arange(len(echo)) % size, echo)
                wet[side] = np.fft.irfft(np.fft.rfft(source) * np.fft.rfft(around), size)
            else:
                full = 1 << int(np.ceil(np.log2(size + len(echo))))
                wet[side] = np.fft.irfft(np.fft.rfft(source, full) * np.fft.rfft(echo, full), full)[:size]
        x = self.dry + wet * self.wet
        x = np.array([band(side, 32, 13000) for side in x])
        if not self.loop:
            fade = np.minimum((size - np.arange(size)) / (1.5 * SR), 1)
            x *= fade
        # The same loudness for all, measured where something is playing.
        block = SR // 2
        power = np.array([np.mean(x[:, i:i + block] ** 2) for i in range(0, size - block, block)])
        level = np.sqrt(np.mean(power[power > np.max(power) * .01]))
        x *= 10 ** (loud / 20) / level
        x = np.tanh(x / .92) * .92
        if not self.loop:
            # What nobody hears any more is not kept.
            x = x[:, :np.nonzero(np.max(np.abs(x), axis=0) > .0009)[0][-1] + 1]
            size = x.shape[1]
        os.makedirs(OUT, exist_ok=True)
        with tempfile.TemporaryDirectory() as folder:
            path = f"{folder}/{name}.wav"
            with wave.open(path, "wb") as file:
                file.setnchannels(2)
                file.setsampwidth(2)
                file.setframerate(SR)
                file.writeframes((np.clip(x.T, -1, 1) * 32767).astype("<i2").tobytes())
            subprocess.run(["oggenc", "-Q", "-q", "3.5", "-s", "1", "-o", f"{OUT}/{name}.ogg", path], check=True)
        return f"{name}: {size / SR:.1f} s, peak {np.max(np.abs(x)):.2f}, {os.path.getsize(f'{OUT}/{name}.ogg') // 1024} KB"


# The theme: a rise of a fifth, a step back, and a slow way home. Degrees of a major scale with
# their length in beats.
THEME = [(1, 1), (5, 2), (6, .5), (5, .5), (3, 2), (2, 1), (3, .5), (5, .5), (1, 3)]
ANSWER = [(6, 1), (8, 2), (7, .5), (6, .5), (5, 2), (3, 1), (2, .5), (3, .5), (1, 3)]
STEPS = [0, 2, 4, 5, 7, 9, 11]
SHARP = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def degree(key, step, scale=STEPS):
    """The note `step` of a scale that begins on `key`, such as D4."""
    root = NAMES[key[:-1]] + 12 * int(key[-1])
    at = root + scale[(step - 1) % 7] + 12 * ((step - 1) // 7)
    return SHARP[at % 12] + str(at // 12)


def sung(key, tune, beat, scale=STEPS):
    return [(degree(key, step, scale), length * beat) for step, length in tune]


def title():
    """The theme in full, with everybody. For the main menu and the first morning."""
    p, beat = Piece(82, 1), 60 / 69
    chords = [("D2", "A2", "F#3", "A3", "D4"), ("B2", "F#3", "B3", "D4", "F#4"), ("G2", "D3", "B3", "D4", "G4"), ("A2", "E3", "C#4", "E4", "A4")]
    for bar in range(20):
        chord, at = chords[bar % 4], .3 + bar * 4 * beat
        for i, k in enumerate([0, 2, 3, 4, 3, 2, 1, 3] if bar % 2 else [0, 1, 2, 3, 4, 3, 2, 3]):
            p.pluck(chord[k], at + i * beat / 2, .26 if k else .34, -.3 + .15 * k)
        if bar >= 4:
            p.put(p.bow(chord[0], 4 * beat), at, .13, -.25)
            p.put(p.bow(chord[2], 4 * beat), at, .075, .3)
    for start, tune, key, gain in ((4, THEME, "D4", .20), (7, ANSWER, "D4", .19), (12, THEME, "D5", .15), (15, ANSWER, "D4", .20)):
        p.put(p.flute(sung(key, tune, beat)), .3 + start * 4 * beat, gain, .12)
    p.strum(["D2", "A2", "D3", "F#3", "A3", "D4"], .3 + 80 * beat, .30, .07)
    return p.finish("title")


def dawn():
    """Short. The first bars of the theme over an open fifth, when the sun comes up."""
    p, beat = Piece(24, 2, room=3.2, wet=.45), 60 / 60
    p.put(p.bow("D3", 9, 3.0, 4.0), .2, .13, -.3)
    p.put(p.bow("A3", 9, 3.5, 4.0), .6, .09, .3)
    for i, note in enumerate(["D4", "A4", "D5", "F#5", "A5"]):
        p.pluck(note, 2.0 + i * .5, .17, -.4 + .2 * i, .3)
    p.put(p.flute(sung("D4", THEME[:5], beat)), 5.5, .20, .1)
    for note, at in (("D3", 12.5), ("A3", 12.6), ("E4", 12.75), ("F#4", 12.9), ("A4", 13.05)):
        p.pluck(note, at, .24, .1)
    p.put(p.bow("G2", 7, 2.0, 5.0), 12.4, .12)
    for note, at in (("B4", 15.5), ("A4", 16.5), ("F#4", 17.5), ("D4", 19.0)):
        p.pluck(note, at, .2, .2, .4)
    return p.finish("dawn", -20.0)


def forest():
    """Day between trees: a light, walking pattern that leaves room for the birds."""
    p, beat = Piece(88, 3), 60 / 84
    chords = [("G2", "D3", "G3", "B3", "D4", "G4"), ("C3", "G3", "C4", "E4", "G4", "C5"), ("G2", "D3", "G3", "B3", "D4", "A4"), ("D3", "A3", "D4", "F#4", "A4", "D5"),
              ("E2", "B2", "G3", "B3", "E4", "G4"), ("C3", "G3", "C4", "E4", "G4", "B4"), ("A2", "E3", "A3", "C4", "E4", "A4"), ("D3", "A3", "C4", "F#4", "A4", "D5")]
    order = [0, 2, 4, 1, 3, 5, 2, 4, 0, 3, 5, 3]
    for bar in range(18):
        chord, at = chords[bar % 8], .3 + bar * 6 * beat
        for i, k in enumerate(order):
            if bar in (8, 9) and i % 2 or (bar >= 16 and i % 3):
                continue
            p.pluck(chord[k], at + i * beat / 2, .24 if i % 6 else .32, -.35 + .14 * k)
        if bar % 8 >= 4 or bar > 9:
            p.put(p.bow(chord[1], 6 * beat), at, .07, .35)
    tunes = [(4, [("B4", 2), ("D5", 1), ("G4", 3)]), (5, [("E5", 2), ("D5", 1), ("C5", 1.5), ("B4", 1.5)]), (6, [("C5", 1), ("B4", 1), ("A4", 4)]), (10, [("B4", 1), ("D5", 2), ("E5", .5), ("D5", .5), ("B4", 2)]),
             (11, [("A4", 1), ("B4", .5), ("D5", .5), ("F#4", 4)]), (12, [("G4", 1), ("B4", 1), ("E5", 2), ("D5", 2)]), (13, [("C5", 1), ("E5", 1), ("G5", 2), ("E5", 2)]), (14, [("E5", 1), ("D5", 1), ("C5", 1), ("A4", 3)]), (15, [("B4", 1), ("A4", 1), ("G4", 4)])]
    for bar, tune in tunes:
        p.put(p.flute([(note, d * beat) for note, d in tune]), .3 + bar * 6 * beat, .15, .2)
    p.strum(["G2", "D3", "G3", "B3", "G4"], .3 + 108 * beat, .28, .08)
    return p.finish("forest")


def shore():
    """Day by the water: waves of broken chords that come and go."""
    p, beat = Piece(86, 4, room=3.0, wet=.40), 60 / 58
    chords = [("F2", "C3", "A3", "C4", "E4", "G4"), ("G2", "D3", "A3", "B3", "D4", "G4"), ("E2", "B2", "G3", "B3", "D4", "G4"), ("A2", "E3", "G3", "C4", "E4", "A4")]
    bars = 19
    for bar in range(bars):
        chord, at = chords[bar % 4], .4 + bar * 4 * beat
        wave_ = [0, 1, 2, 3, 4, 5, 4, 3, 2, 3, 4, 5] if bar % 2 == 0 else [0, 1, 2, 3, 4, 5, 4, 3, 2]
        for i, k in enumerate(wave_):
            swell = .16 + .12 * np.sin(np.pi * (i + 1) / (len(wave_) + 1))
            p.pluck(chord[k], at + i * beat / 3, swell, -.5 + .2 * k, .7)
        p.put(p.bow(chord[0], 4 * beat, 2.0, 3.0, .3), at, .10, 0)
        if bar % 4 == 3:
            p.put(p.bell(chord[4][:-1] + "5", .6), at + 2 * beat, .035, .5)
    for bar, tune in ((4, [("E5", 3), ("D5", 1)]), (5, [("B4", 4)]), (6, [("G4", 1), ("B4", 1), ("D5", 2)]), (7, [("C5", 4)]), (10, [("G5", 2), ("E5", 1), ("D5", 1)]), (11, [("E5", 3), ("C5", 1)]), (12, [("A4", 1), ("C5", 1), ("E5", 2)]), (13, [("D5", 1), ("B4", 3)]), (14, [("G4", 2), ("A4", 1), ("B4", 1)]), (15, [("C5", 1), ("A4", 3)])):
        p.put(p.flute([(note, d * beat) for note, d in tune], .07), .4 + bar * 4 * beat, .13, -.2)
    p.strum(["F2", "C3", "A3", "E4", "G4"], .4 + bars * 4 * beat, .24, .12, .7)
    return p.finish("shore")


def heights():
    """Day above the trees: wide, slow and a little lonely."""
    p, beat = Piece(84, 5, room=4.2, wet=.55), 60 / 50
    minor = [0, 2, 3, 5, 7, 9, 10]
    for i, (low, mid, high) in enumerate([("D2", "A2", "F3"), ("C2", "G2", "E3"), ("G2", "D3", "B3"), ("D2", "A2", "A3")] * 4):
        at = .3 + i * 4 * beat
        if at > 74:
            break
        p.put(p.bow(low, 4 * beat, 2.4, 3.4, .35), at, .15, -.3)
        p.put(p.bow(mid, 4 * beat, 2.8, 3.4, .4), at + .3, .10, .1)
        if i >= 2:
            p.put(p.bow(high, 4 * beat, 3.2, 3.4, .45), at + .5, .07, .4)
        for k, note in enumerate([mid, high, high[:-1] + str(int(high[-1]) + 1)]):
            p.pluck(note, at + k * beat * (1.0 if i % 2 else .5), .17, -.3 + .3 * k, .4)
    for start, tune in ((8, [(5, 2), (8, 3), (7, 1), (5, 2)]), (20, [(8, 2), (9, 1), (10, 3), (9, 1), (7, 3)]), (36, [(5, 1), (8, 3), (7, .5), (6, .5), (5, 3)]), (48, [(4, 2), (3, 1), (2, 1), (1, 4)])):
        p.put(p.flute(sung("D4", tune, beat, minor), .08), .3 + start * beat, .16, .15)
    return p.finish("heights")


def evening():
    """The theme an octave lower and at half the pace, by the fire."""
    p, beat = Piece(86, 6, wet=.30), 60 / 60
    chords = [("D2", "A2", "D3", "F#3"), ("G2", "D3", "G3", "B3"), ("B2", "F#3", "B3", "D4"), ("A2", "E3", "A3", "C#4"), ("G2", "D3", "B3", "D4"), ("D2", "A2", "D3", "F#3"), ("E2", "B2", "G3", "B3"), ("A2", "E3", "G3", "C#4")]
    for bar in range(19):
        chord, at = chords[bar % 8], .3 + bar * 4 * beat
        p.pluck(chord[0], at, .36, -.15, .8)
        for i, k in ((1, 1), (2, 2), (2.5, 3), (3, 2)):
            p.pluck(chord[k], at + i * beat, .22, -.2 + .15 * k, .8)
        if bar >= 8:
            p.put(p.bow(chord[1], 4 * beat, 1.8, 2.6, .3), at, .075, .3)
    p.put(p.flute(sung("D4", THEME, beat * 1.0), .07), .3 + 16 * beat, .16, .1)
    p.put(p.flute(sung("D4", ANSWER, beat * 1.0), .07), .3 + 32 * beat, .16, .1)
    for i, (step, length) in enumerate(THEME):
        p.pluck(degree("D4", step), .3 + (52 + sum(d for _, d in THEME[:i])) * beat, .26, .2, .5)
    p.strum(["D2", "A2", "D3", "F#3", "A3"], .3 + 76 * beat, .30, .11, .8)
    return p.finish("evening", -20.0)


def night():
    """Few notes and long pauses. Stars, and not much else."""
    p, beat = Piece(92, 7, room=4.6, wet=.6), 60 / 46
    rng = np.random.default_rng(70)
    for i, (low, mid) in enumerate([("E2", "B2"), ("C2", "G2"), ("A2", "E3"), ("B2", "F#3")] * 3):
        at = .3 + i * 5 * beat
        if at > 80:
            break
        p.put(p.bow(low, 5 * beat, 3.0, 4.2, .2), at, .15, -.2)
        p.put(p.bow(mid, 5 * beat, 3.4, 4.2, .25), at + .4, .085, .3)
    falling = [["B4", "G4", "E4"], ["E5", "D5", "B4", "G4"], ["C5", "A4", "E4"], ["F#4", "B4", "D5"], ["G5", "E5", "B4"], ["A4", "G4", "E4", "B3"]]
    at = 6.0
    for i in range(11):
        for k, note in enumerate(falling[i % len(falling)]):
            p.pluck(note, at + k * beat * .75, .17 - .02 * k, rng.uniform(-.6, .6), .4)
        if i % 3 == 1:
            p.put(p.bell(falling[i % len(falling)][0][:-1] + "5", .5), at + 2.6 * beat, .03, rng.uniform(-.7, .7))
        at += rng.uniform(4.6, 6.4) * beat
        if at > 78:
            break
    return p.finish("night", -21.0)


def cave():
    """Stone all around: a deep hum, single notes and their echo."""
    p = Piece(76, 8, room=6.5, wet=1.0)
    for at, note, length, gain in ((.3, "C2", 16, .17), (4, "G2", 13, .08), (18, "C2", 17, .17), (21, "Db3", 9, .045), (34, "Ab2", 12, .10), (36, "C2", 15, .15), (50, "C2", 15, .17), (53, "G2", 11, .08)):
        p.put(p.bow(note, length, 5.0, 5.0, .15), at, gain, 0)
    for at, note, pan in ((9, "C4", -.5), (9.9, "Eb4", -.4), (12.5, "G3", .4), (23, "Db4", .5), (23.9, "C4", .4), (26.4, "G3", -.3), (31, "Eb4", .1), (40, "Ab3", -.6), (40.9, "C4", -.4), (41.8, "Eb4", -.2), (45, "Db4", .5), (56, "G4", .3), (57.2, "Eb4", .2), (58.4, "C4", 0), (62, "G3", -.2)):
        p.pluck(note, at, .24, pan, .8)
    for at, note, pan in ((16, "C5", .7), (37.5, "G5", -.7), (48, "Eb5", .6), (60.5, "C5", -.6)):
        p.put(p.bell(note, .8), at, .028, pan)
    return p.finish("cave", -21.0)


def danger_low():
    """Drums and a drone, twelve bars that go round. Something is close."""
    beat = 60 / 88
    p = Piece(48 * beat, 9, loop=True, room=1.8, wet=.22)
    for bar in range(12):
        at = bar * 4 * beat
        for i, hard, gain in ((0, .6, .55), (1.5, .3, .30), (2, .4, .40), (3.5, .3, .26)):
            if bar % 4 == 3 and i == 3.5:
                p.put(p.drum(108, .7), at + 3 * beat, .26, .3)
            p.put(p.drum(72, hard), at + i * beat, gain, -.1)
        p.put(p.bow(["D2", "D2", "Eb2", "D2"][bar % 4], 4 * beat, .5, 1.2, .6), at, .13, -.2)
        p.put(p.bow(["D3", "A3", "Bb3", "G#3"][bar % 4], 4 * beat, 1.0, 1.2, .8), at, .11, .3)
    return p.finish("danger_low", -19.0)


def danger_high():
    """Goes with danger_low, bar by bar: restless strings, when it comes for the player."""
    beat = 60 / 88
    p = Piece(48 * beat, 10, loop=True, room=1.6, wet=.25)
    figures = [["D3", "F3", "A3", "F3", "G#3", "F3", "A3", "F3"], ["D3", "F3", "A3", "D4", "C4", "A3", "G#3", "F3"], ["Eb3", "G3", "Bb3", "G3", "A3", "G3", "Bb3", "G3"], ["D3", "F3", "G#3", "A3", "D4", "A3", "G#3", "F3"]]
    for bar in range(12):
        at = bar * 4 * beat
        for i, note in enumerate(figures[bar % 4]):
            p.pluck(note, at + i * beat / 2, .34 if i % 4 == 0 else .25, -.3 if i % 2 else .3, .1)
        for i in range(8):
            p.put(p.drum(140, .9), at + i * beat / 2, .10 if i % 2 else .17, .4)
        if bar % 4 >= 2:
            p.put(p.bow(["G#3", "A3"][bar % 2], 4 * beat, .9, .8, .9), at, .10, .2)
    return p.finish("danger_high", -19.0)


PIECES = {f.__name__: f for f in (title, dawn, forest, shore, heights, evening, night, cave, danger_low, danger_high)}


def play(name):
    return PIECES[name]()


if __name__ == "__main__":
    wanted = sys.argv[1:] or list(PIECES)
    with ProcessPoolExecutor(max_workers=2) as pool:
        for line in pool.map(play, wanted):
            print(line, flush=True)
