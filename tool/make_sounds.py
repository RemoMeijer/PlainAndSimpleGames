#!/usr/bin/env python3
"""Generates the app's sound effects into assets/sounds/ (docs/look.md §11).

Paper and card sounds made from filtered noise and a few low sine thuds: short, quiet, mono
16-bit WAV. Deterministic: every clip has its own fixed seed, so running this again gives the
same bytes. Standard library only.

    python3 tool/make_sounds.py
"""

import math
import os
import random
import struct
import wave

RATE = 22050  # plenty for soft noise sounds, and half the size of 44.1 kHz
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sounds')


def silence(seconds):
    return [0.0] * int(seconds * RATE)


def noise(rng, n):
    return [rng.random() * 2 - 1 for _ in range(n)]


def lowpass(xs, hz):
    a = 1 - math.exp(-2 * math.pi * hz / RATE)
    y, out = 0.0, []
    for x in xs:
        y += a * (x - y)
        out.append(y)
    return out


def highpass(xs, hz):
    low = lowpass(xs, hz)
    return [x - l for x, l in zip(xs, low)]


def band(xs, low_hz, high_hz):
    return lowpass(highpass(xs, low_hz), high_hz)


def normalise(xs, peak):
    top = max(abs(x) for x in xs) or 1.0
    return [x * peak / top for x in xs]


def tap(rng, length, decay, low_hz, high_hz, thud_hz=0.0, thud=0.0):
    """A dry tap: a burst of band-passed noise, plus an optional low sine thud under it."""
    n = int(length * RATE)
    burst = normalise(band(noise(rng, n), low_hz, high_hz), 1.0)
    out = []
    for i, x in enumerate(burst):
        t = i / RATE
        attack = min(1.0, t / 0.001)
        v = x * attack * math.exp(-t / decay)
        if thud:
            v += thud * math.sin(2 * math.pi * thud_hz * t) * attack * math.exp(-t / (decay * 2.5))
        out.append(v)
    return out


def mix(into, clip, at, gain=1.0):
    start = int(at * RATE)
    need = start + len(clip) - len(into)
    if need > 0:
        into.extend([0.0] * need)
    for i, x in enumerate(clip):
        into[start + i] += x * gain
    return into


def slide(rng, length, low_hz, high_hz):
    """Paper sliding over paper: band-passed noise that swells and fades."""
    n = int(length * RATE)
    hiss = normalise(band(noise(rng, n), low_hz, high_hz), 1.0)
    return [x * math.sin(math.pi * i / n) ** 2 for i, x in enumerate(hiss)]


def riffle(rng, length, clicks, gain=1.0):
    """Many small paper flicks, faster in the middle, like a riffle shuffle."""
    out = silence(length)
    for k in range(clicks):
        # Bunch the flicks towards the middle, with a little jitter.
        u = (k + rng.random() * 0.6) / clicks
        at = length * 0.9 * (0.5 - math.cos(math.pi * u) / 2)
        loud = (0.45 + 0.55 * rng.random()) * math.sin(math.pi * (0.1 + 0.8 * u))
        mix(out, tap(rng, 0.03, 0.004, 1800, 6500), at, loud * gain)
    return out


def finish(xs, peak):
    """Normalises to [peak], fades the last 5 ms so nothing clicks, and checks the result."""
    xs = normalise(xs, peak)
    fade = int(0.005 * RATE)
    for i in range(fade):
        xs[len(xs) - fade + i] *= 1 - (i + 1) / fade
    assert max(abs(x) for x in xs) <= peak + 1e-9
    assert len(xs) < 1.2 * RATE, 'clips stay short'
    return xs


def place(seed):
    rng = random.Random(seed)
    length = 0.075 + 0.02 * rng.random()
    out = [x * 0.35 for x in slide(rng, length, 900, 4000)]
    mix(out, tap(rng, 0.06, 0.008, 400, 3000, 110 + 30 * rng.random(), 0.6), length * 0.85)
    return finish(out, 0.45)


def flip(seed):
    rng = random.Random(seed)
    out = tap(rng, 0.03, 0.003, 2500, 8000)
    mix(out, tap(rng, 0.03, 0.004, 2000, 7000), 0.025 + 0.01 * rng.random(), 0.7)
    return finish(out, 0.35)


def deal(seed):
    rng = random.Random(seed)
    return finish(riffle(rng, 0.36, 22), 0.4)


def cant(seed):
    rng = random.Random(seed)
    out = tap(rng, 0.06, 0.01, 150, 900, 85, 0.8)
    mix(out, tap(rng, 0.06, 0.01, 150, 900, 80, 0.8), 0.085, 0.8)
    return finish(out, 0.3)


def press(seed):
    rng = random.Random(seed)
    return finish(tap(rng, 0.1, 0.014, 120, 1400, 75, 1.2), 0.42)


def win(seed):
    rng = random.Random(seed)
    out = riffle(rng, 0.6, 34)
    for k, at in enumerate((0.68, 0.82, 0.94)):
        mix(out, tap(rng, 0.06, 0.008, 400, 3000, 120, 0.5), at, 0.5 - 0.1 * k)
    return finish(out, 0.4)


CLIPS = {
    'place_1': (place, 11),
    'place_2': (place, 12),
    'place_3': (place, 13),
    'flip_1': (flip, 21),
    'flip_2': (flip, 22),
    'deal': (deal, 31),
    'cant': (cant, 41),
    'press': (press, 51),
    'win': (win, 61),
}


def write(name, xs):
    path = os.path.join(OUT, name + '.wav')
    with wave.open(path, 'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(struct.pack('<%dh' % len(xs), *(round(x * 32767) for x in xs)))
    return os.path.getsize(path)


def main():
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for name, (make, seed) in CLIPS.items():
        size = write(name, make(seed))
        total += size
        print('%-8s %6d bytes' % (name, size))
    print('total    %6d bytes' % total)


if __name__ == '__main__':
    main()
