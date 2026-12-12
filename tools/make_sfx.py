"""Synthesize the sound effects (16-bit mono 22.05 kHz WAV), standard library only.

Run from the project root: python3 tools/make_sfx.py
Writes assets/sfx/<name>.wav. Output is reproducible (fixed random seed).
"""
import math
import os
import random
import struct
import wave

RATE = 22050


def noise_burst(dur, decay, lowpass=1.0, seed=0):
    """White noise with an exponential decay; `lowpass` in (0,1] darkens it (1 = raw)."""
    rng = random.Random(seed)
    out, last = [], 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        last += lowpass * (rng.uniform(-1, 1) - last)
        out.append(last * math.exp(-t * decay))
    return out


def tone(freq, dur, decay=0.0, freq_end=None):
    out, phase = [], 0.0
    n = int(dur * RATE)
    for i in range(n):
        t = i / RATE
        f = freq if freq_end is None else freq + (freq_end - freq) * i / n
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase) * math.exp(-t * decay))
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]


def gain(track, g):
    return [s * g for s in track]


def seq(*tracks):
    out = []
    for t in tracks:
        out += t
    return out


def write(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    fade = int(0.004 * RATE)  # avoid clicks at the end
    data = bytearray()
    for i, s in enumerate(samples):
        if i >= len(samples) - fade:
            s *= (len(samples) - i) / fade
        data += struct.pack("<h", int(max(-1, min(1, s / peak)) * 0.8 * 32767))
    os.makedirs("assets/sfx", exist_ok=True)
    with wave.open("assets/sfx/%s.wav" % name, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(bytes(data))


def chime(*freqs, each=0.1):
    return seq(*[tone(f, each, decay=14) for f in freqs])


def main():
    write("rifle", mix(noise_burst(0.12, 40, 0.9, 1), gain(tone(900, 0.05, 60, 300), 0.4)))
    write("rocket", mix(gain(tone(300, 0.6, 3, 1400), 0.5), noise_burst(0.6, 5, 0.5, 2)))
    write("cannon", mix(noise_burst(0.4, 12, 0.35, 3), gain(tone(110, 0.4, 9, 45), 1.2)))
    write("explosion_small", mix(noise_burst(0.5, 8, 0.3, 4), gain(tone(90, 0.4, 8, 40), 0.8)))
    write("explosion_large", mix(noise_burst(1.1, 3.5, 0.2, 5), gain(tone(70, 1.0, 3.5, 30), 1.0)))
    write("place", mix(gain(noise_burst(0.15, 30, 0.4, 6), 0.7), tone(180, 0.15, 25, 90)))
    write("building_ready", chime(523, 659, 784, each=0.13))
    write("unit_ready", chime(660, 880, each=0.1))
    write("unload", mix(noise_burst(0.35, 7, 0.15, 7), gain(tone(400, 0.2, 14), 0.3)))
    write("click", tone(1000, 0.04, 70))
    write("alert", seq(tone(880, 0.12, 4), tone(660, 0.12, 4), tone(880, 0.12, 4), tone(660, 0.12, 4)))


if __name__ == "__main__":
    main()
