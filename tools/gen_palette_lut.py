#!/usr/bin/env python3
"""Generate the Build-engine style palette + colour LUT used by the retro renderer.

The palette is the game's own (Richard, 22. 12. 2026: "our own palette"): sixteen ramps of
sixteen shades for one autumn in 1998. Each ramp is drawn by hand as five stops from near
black to its light (RAMPS) and shaded between them in OKLab, its hue turning as it darkens:
warm things fall to plum, green things to cold teal. (Until then the ramps were the mean
colours of the Redneck Rampage textures, and every warm one ended in the same beige: the
sunset came out salmon.)

Outputs (under godot/assets/textury/palette/):
  build_palette.png   16x16 swatch of the 256 colours, a ramp per column in RAMPS' order
                      (tools/artgen/process.py snaps new art to it, tools/gen_splash_palette.py
                      takes ramps from it by name)
  build_palette_lut.png  1024x32 strip LUT: 32 blue slices of 32x32 (red = x, green = y)

The LUT's axes are square-root spaced (cell i holds the colour (i/31)^2), and the shader
(materials/build_post.gdshader) looks it up with sqrt(colour), so the dark end has more
cells. Dark colours are matched by hue relative to their lightness (see _match_space):
a torch pool fading into night fog broke into rings of purple and brown round the
player (playtest 18. 10.).

Run from the repo root:  python tools/gen_palette_lut.py
then `godot --headless --path godot --import`. Requires Pillow + numpy.
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets")
OUT = os.path.join(ROOT, "textury", "palette")
LUT_SIZE = 32
SHADES = 16

# name, then its stops: near black, shade, body, light, top.
RAMPS = [
    ("ink", "050608", "1c2027", "5a5f66", "a4a6a4", "ece8dc"),     # iron, asphalt, cloud
    ("bone", "0a0708", "3a2c2c", "8f7a62", "cdb88f", "fbf0cf"),    # plaster, paper, dry grass
    ("bark", "080506", "2c1c1e", "6c4836", "a47a54", "dcb48a"),    # planks, trunks, the paths
    ("rust", "0a0406", "3a1418", "8c3a22", "c8622e", "f3a05a"),    # brick, rust, dead leaves
    ("amber", "0c0604", "4a2208", "b3640e", "f0a22a", "ffe08a"),   # lamps, windows, the torch
    ("straw", "080604", "3a2c14", "926f2a", "cfa646", "f6e096"),   # stubble, tents, honey wood
    ("rose", "08030a", "38102e", "96224a", "e44e56", "ffb088"),    # the red sunset
    ("moss", "050706", "1c2418", "4c5630", "7f8446", "c2bc74"),    # the meadow
    ("spruce", "030607", "0e2022", "20443a", "3f6e4c", "8aa870"),  # the forest
    ("tarn", "03060a", "0e2430", "245262", "4f8c92", "a8d2c2"),    # the lake
    ("day", "060a14", "22385a", "5684b0", "96bcd4", "dcecea"),     # the sky by day
    ("night", "020308", "0a1026", "1e2c5a", "42589a", "94a6d8"),   # the sky by night
    ("dusk", "06030a", "1e1230", "502a62", "944c86", "dc9cae"),    # the blue hour's violet
    ("blood", "080204", "380610", "96101a", "dc2c1e", "ff7a3c"),
    ("ember", "0a0304", "480e12", "c03216", "f47424", "ffc85c"),   # fire, the low sun
    ("skin", "0a0506", "3c1f20", "94583e", "d0946c", "f4d2ac"),
]
# Which shade each stop is.
STOP_AT = (0.0, 4.0, 8.5, 12.0, 15.0)

_OK_LMS = np.array([[0.4122214708, 0.5363325363, 0.0514459929],
                    [0.2119034982, 0.6806995451, 0.1073969566],
                    [0.0883024619, 0.2817188376, 0.6299787005]])
_OK_LAB = np.array([[0.2104542553, 0.7936177850, -0.0040720468],
                    [1.9779984951, -2.4285922050, 0.4505937099],
                    [0.0259040371, 0.7827717662, -0.8086757660]])


def ramp_index(name):
    """The ramp's column in build_palette.png."""
    return [r[0] for r in RAMPS].index(name)


def _to_oklab(rgb):
    c = np.asarray(rgb, dtype=np.float64) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return np.cbrt(c @ _OK_LMS.T) @ _OK_LAB.T


def _from_oklab(lab):
    c = np.clip(((lab @ np.linalg.inv(_OK_LAB).T) ** 3) @ np.linalg.inv(_OK_LMS).T, 0.0, 1.0)
    return 255.0 * np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1.0 / 2.4) - 0.055)


def build_palette():
    """The 256 colours, ramp after ramp, dark to light."""
    pal = []
    for _name, *stops in RAMPS:
        labs = np.array([_to_oklab([int(h[i:i + 2], 16) for i in (0, 2, 4)]) for h in stops])
        for shade in range(SHADES):
            pal.append(_from_oklab(np.array([np.interp(shade, STOP_AT, labs[:, k]) for k in range(3)])))
    pal = np.clip(np.round(pal), 0, 255).astype(np.int32)
    pal[0] = (0, 0, 0)  # true black for fog / shade
    return pal


def _srgb_to_lab(rgb):
    c = rgb / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T
    xyz /= np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16.0 / 116.0)
    L = 116.0 * f[:, 1] - 16.0
    a = 500.0 * (f[:, 0] - f[:, 1])
    b = 200.0 * (f[:, 1] - f[:, 2])
    return np.stack([L, a, b], axis=1)


def _to_strip(cube):
    """[r][g][b] cube of colours -> 1024x32 strip (x = blue slice * 32 + red, y = green)."""
    strip = np.zeros((LUT_SIZE, LUT_SIZE * LUT_SIZE, cube.shape[-1]), dtype=np.uint8)
    for bi in range(LUT_SIZE):
        strip[:, bi * LUT_SIZE:(bi + 1) * LUT_SIZE, :] = cube[:, :, bi, :].transpose(1, 0, 2)
    return strip


# A colour's hue is matched relative to its lightness (a, b scaled by 50 / L, L floored
# at 20) and weighs a quarter of the lightness: each ramp is one hue shaded down, so a
# torch pool fading into the dark stays on its ramp instead of crossing to whichever
# ramp's dark end is nearest in plain Lab (rings of red, olive and violet round the
# player, playtest 18. 10.). Under L 4 there is no hue left to keep.
DARK_HUE_FLOOR = 20.0
HUE_WEIGHT = 0.25


def _match_space(lab):
    L = lab[:, 0:1]
    scale = 50.0 / np.maximum(L, DARK_HUE_FLOOR) * np.clip(L / 4.0, 0.0, 1.0)
    return np.concatenate([L, lab[:, 1:3] * scale * np.sqrt(HUE_WEIGHT)], axis=1)


def build_lut(pal):
    lvl = 255.0 * np.linspace(0.0, 1.0, LUT_SIZE) ** 2
    r, g, b = np.meshgrid(lvl, lvl, lvl, indexing="ij")
    cols = np.stack([r, g, b], axis=-1).reshape(-1, 3)
    cols_m = _match_space(_srgb_to_lab(cols))
    pal_m = _match_space(_srgb_to_lab(pal.astype(np.float64)))
    best = np.zeros(len(cols), dtype=np.int32)
    best_d = np.full(len(cols), np.inf)
    for i, c in enumerate(pal_m):
        d = ((cols_m - c) ** 2).sum(axis=1)
        m = d < best_d
        best[m] = i
        best_d[m] = d[m]
    return _to_strip(pal[best].reshape(LUT_SIZE, LUT_SIZE, LUT_SIZE, 3).astype(np.uint8))


def main():
    os.makedirs(OUT, exist_ok=True)
    pal = build_palette()
    swatch = pal.astype(np.uint8).reshape(16, 16, 3).transpose(1, 0, 2)
    Image.fromarray(swatch, "RGB").save(os.path.join(OUT, "build_palette.png"))
    Image.fromarray(build_lut(pal), "RGB").save(os.path.join(OUT, "build_palette_lut.png"))
    print("palette + LUT written to", OUT)


if __name__ == "__main__":
    main()
