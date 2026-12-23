#!/usr/bin/env python3
"""Make footsteps deep and round: a dull "dun", nothing that clicks, hisses or crunches.

    python tools/audiogen/steps_deep.py RAW_DIR      the takes of RAW_DIR -> godot/assets/sfx/steps/

RAW_DIR holds the takes as ElevenLabs gave them (gen.py's rows thud_*, prompts_steps.tsv, copied
aside). Each is cut to its hit, its start softened, kept between HZ of its surface, driven a
little (a 40 Hz thump alone is silence out of a laptop) and levelled by ear: the loudest 50 ms,
A-weighted, the same for every take of a surface (Richard 22. 12. 2026: "jenom hluboky dun dun
vetsinou, at to nerusi"). Prints what came out.
"""
import glob
import os
import subprocess
import sys

import imageio_ffmpeg
import numpy as np

FF = imageio_ffmpeg.get_ffmpeg_exe()
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "sfx", "steps")
SR = 44100
# surface: from, to (Hz), seconds, the loudest 50 ms in dB(A)
SHAPE = {
    "grass": (100, 320, 0.26, -36.0),
    "gravel": (115, 440, 0.24, -34.5),
    "wood": (95, 620, 0.30, -33.5),
    "mud": (95, 340, 0.32, -35.0),
    "snow": (95, 290, 0.30, -36.5),
    "puddle": (105, 700, 0.36, -34.0),
    "land": (75, 380, 0.40, -30.0),
}
# A walk across a room, several steps in one take: kept whole, the same boards. The take, where
# it goes under sfx/.
WALKS = {"walk_wood.mp3": ("rooms/steps_wood.mp3", 95, 620, -29.0)}


def read(path):
    r = subprocess.run([FF, "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype=np.float32).astype(float)


def write(path, x):
    subprocess.run([FF, "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libmp3lame", "-b:a", "128k", path], input=x.astype(np.float32).tobytes(), check=True)


def band(x, lo, hi):
    """Butterworth's slopes laid over the spectrum: 24 dB an octave under `lo` and over `hi`."""
    n = len(x) * 2
    f = np.fft.rfftfreq(n, 1.0 / SR)
    g = 1.0 / np.sqrt(1.0 + (lo / np.maximum(f, 1e-6)) ** 8) / np.sqrt(1.0 + (f / hi) ** 8)
    return np.fft.irfft(np.fft.rfft(x, n) * g, n)[:len(x)]


def a_weighted(x):
    f = np.fft.rfftfreq(len(x), 1.0 / SR) ** 2
    g = 12194.0 ** 2 * f ** 2 / ((f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194.0 ** 2))
    return np.fft.irfft(np.fft.rfft(x) * g * 10 ** 0.1, len(x))


def loudest(x):
    n = int(SR * 0.05)
    return 20 * np.log10(max(np.sqrt((x[i:i + n] ** 2).mean()) for i in range(0, max(1, len(x) - n), n // 4)) + 1e-9)


def deep(x, lo, hi, sec):
    x = band(x, lo * 0.7, hi)
    e = np.convolve(np.abs(x), np.ones(220) / 220, "same")
    at = int(np.argmax(e > e.max() * 0.12))
    x = x[max(0, at - int(SR * 0.006)):][:int(SR * sec)]
    x = np.pad(x, (0, int(SR * sec) - len(x)))
    x = np.tanh(2.2 * x / (np.abs(x).max() + 1e-9))      # its overtones: heard on small speakers too
    x = band(x, lo, hi)
    up = int(SR * 0.008)
    x[:up] *= np.sin(np.linspace(0, np.pi / 2, up)) ** 2
    down = int(len(x) * 0.6)
    x[-down:] *= np.cos(np.linspace(0, np.pi / 2, down)) ** 2
    return x


def main(raw):
    for path in sorted(glob.glob(os.path.join(raw, "*.mp3"))):
        name = os.path.basename(path)
        if name in WALKS:
            to, lo, hi, level = WALKS[name]
            x = band(read(path), lo * 0.7, hi)
            x = band(np.tanh(2.2 * x / (np.abs(x).max() + 1e-9)), lo, hi)
            print("%-14s was %.1f dB(A)" % (name, loudest(a_weighted(read(path)))))
            write(os.path.join(OUT, "..", to), x * 10 ** ((level - loudest(a_weighted(x))) / 20))
            continue
        lo, hi, sec, level = SHAPE[name.split("_")[0].split(".")[0]]
        x = deep(read(path), lo, hi, sec)
        x *= 10 ** ((level - loudest(a_weighted(x))) / 20)
        top = np.abs(x).max()
        if top > 0.97:
            print("  %s would clip (%.2f): lower its level" % (name, top))
            x *= 0.97 / top
        write(os.path.join(OUT, name), x)
        s = np.abs(np.fft.rfft(x)) ** 2
        f = np.fft.rfftfreq(len(x), 1.0 / SR)
        print("%-14s middle %4d Hz  over 1 kHz %6.1f dB  %6.1f dB(A)  peak %.2f" % (
            name, (s * f).sum() / s.sum(), 10 * np.log10(s[f > 1000].sum() / s.sum() + 1e-12), loudest(a_weighted(x)), np.abs(x).max()))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
