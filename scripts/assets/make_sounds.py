"""Synthesizes the prototype sounds in assets/audio. Every sound is made from noise and sine waves
here, so there is nothing to license.

    pip install numpy      (ffmpeg must also be installed)
    python scripts/assets/make_sounds.py
"""
import subprocess
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"
rng = np.random.default_rng(7)  # Fixed, so every run makes the same sounds.


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds, low, high):
    """Noise between two frequencies. It repeats without a seam, which the loops rely on."""
    count = int(RATE * seconds)
    spectrum = np.fft.rfft(rng.standard_normal(count))
    freq = np.fft.rfftfreq(count, 1 / RATE)
    with np.errstate(divide="ignore"):
        shape = 1 / (1 + (low / np.maximum(freq, 1e-9)) ** 4) / (1 + (freq / high) ** 4)
    out = np.fft.irfft(spectrum * shape, count)
    return out / np.abs(out).max()


def hit(seconds, decay, attack=0.002):
    t = time(seconds)
    return np.minimum(t / attack, 1) * np.exp(-t / decay)


def tone(seconds, start, end=None):
    """A sine wave that slides from one pitch to another."""
    freq = np.geomspace(start, end or start, int(RATE * seconds))
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE)


def mix(seconds, *layers):
    out = np.zeros(int(RATE * seconds))
    for offset, layer in layers:
        start = int(offset * RATE)
        layer = layer[: len(out) - start]
        out[start : start + len(layer)] += layer
    return out


def bell(seconds, pitch, decay):
    partials = [(1, 1), (2.76, 0.45), (5.4, 0.2)]
    return sum(tone(seconds, pitch * m) * hit(seconds, decay / m**0.5) * a for m, a in partials)


def siren():
    # The pitch rises and falls once per loop and covers a whole number of waves, so it repeats.
    seconds = 4
    t = time(seconds)
    phase = 560 * t - 180 * seconds / (2 * np.pi) * np.sin(2 * np.pi * t / seconds)
    return sum(np.sin(2 * np.pi * k * phase) / k for k in (1, 2, 3, 5)) * 0.6


def wind():
    seconds = 8
    t = time(seconds)
    gust = 0.6 + 0.25 * np.sin(2 * np.pi * t / 4) + 0.15 * np.sin(2 * np.pi * 3 * t / 8 + 1)
    whistle = noise(seconds, 700, 900) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 8)) * 0.25
    return noise(seconds, 160, 1200) * gust + whistle


def generator():
    t = time(2)
    chug = 0.55 + 0.45 * np.maximum(0, np.sin(2 * np.pi * 7 * t)) ** 2
    hum = sum(np.sin(2 * np.pi * 55 * k * t) / k for k in (1, 2, 3, 4))
    return hum * chug * 0.5 + noise(2, 300, 1800) * chug * 0.18


def fan():
    t = time(2)
    beat = 0.75 + 0.25 * np.sin(2 * np.pi * 14 * t)
    return noise(2, 150, 700) * beat + 0.18 * np.sin(2 * np.pi * 110 * t)


# name: (samples, loudest peak)
SOUNDS = {
    "DigSoil": lambda: mix(
        0.3, (0, noise(0.3, 150, 1100) * hit(0.3, 0.05)), (0, tone(0.3, 130, 60) * hit(0.3, 0.05) * 0.8)
    ),
    "DigStone": lambda: mix(
        0.3,
        (0, noise(0.3, 900, 5000) * hit(0.3, 0.025)),
        (0, tone(0.3, 320, 180) * hit(0.3, 0.04) * 0.7),
        (0.06, noise(0.2, 1500, 6000) * hit(0.2, 0.02) * 0.35),
    ),
    "DigOre": lambda: mix(
        0.6, (0, noise(0.3, 1200, 6000) * hit(0.3, 0.02) * 0.6), (0, bell(0.6, 1250, 0.14) * 0.6)
    ),
    "CellBreak": lambda: mix(
        0.8,
        (0, noise(0.6, 120, 2200) * hit(0.6, 0.11)),
        (0, tone(0.5, 110, 42) * hit(0.5, 0.12)),
        *[(0.1 + 0.07 * i, noise(0.15, 500, 3000) * hit(0.15, 0.025) * 0.4 / (1 + i * 0.4)) for i in range(6)],
    ),
    "CoinPayout": lambda: mix(
        1.0, *[(0.07 * i, bell(0.6, p, 0.16) * 0.6) for i, p in enumerate((1319, 1568, 1976, 2637))]
    ),
    "PlaceStructure": lambda: mix(
        0.5,
        (0, tone(0.4, 170, 75) * hit(0.4, 0.07)),
        (0, noise(0.3, 300, 2500) * hit(0.3, 0.03) * 0.6),
        (0.09, bell(0.4, 740, 0.07) * 0.35),
    ),
    "RemoveStructure": lambda: mix(
        0.5,
        (0, bell(0.3, 620, 0.05) * 0.4),
        (0.05, noise(0.35, 400, 2600) * hit(0.35, 0.07, 0.05) * 0.7),
        (0.05, tone(0.4, 110, 230) * hit(0.4, 0.08, 0.02) * 0.6),
    ),
    "ActionDenied": lambda: mix(
        0.35, (0, tone(0.14, 247) * hit(0.14, 0.06, 0.005)), (0.13, tone(0.2, 185) * hit(0.2, 0.07, 0.005))
    ),
    "Siren": siren,
    "StormWind": wind,
    "GeneratorLoop": generator,
    "FanLoop": fan,
}
LOOPS = {"Siren", "StormWind", "GeneratorLoop", "FanLoop"}

for name, make in SOUNDS.items():
    samples = make()
    if name not in LOOPS:
        fade = min(len(samples), int(RATE * 0.02))
        samples[-fade:] *= np.linspace(1, 0, fade)
    samples = samples / np.abs(samples).max() * 0.8
    pcm = (samples * 32767).astype("<i2").tobytes()
    command = ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1"]
    command += ["-i", "-", "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact"]
    command += ["-flags:a", "+bitexact", str(OUT / f"{name}.ogg")]
    subprocess.run(command, input=pcm, check=True)
    print(f"{name}: {len(samples) / RATE:.2f} s")
