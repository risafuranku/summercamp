"""The order slips' paper and the rail they hang on (scripts/business/order_slip.gd,
ticket_rail.gd), made from the game's own pictures at the frame's pixel:

  ui/slip.png       a slip of the pad as a nine-patch (5 px edges): the ticket paper's grain
                    (bistro/ticket.png), torn off the pad at the top, toothed at the bottom
  ui/rail.png       the steel strip along the top of the view, a tile (camp/steel_kitchen.png)
  ui/rail_clip.png  the clip a slip hangs by

    python tools/artgen/order_slip.py
"""
import os
import random

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "..", "..", "godot", "assets", "textury")


def tone(rgb, k):
    return tuple(max(0, min(255, int(round(c * k)))) for c in rgb)


def slip():
    src = Image.open(os.path.join(TEX, "bistro", "ticket.png")).convert("RGB")
    grain = src.crop((3, 10, 25, 50))
    w, h = 34, 36
    out = Image.new("RGBA", (w, h))
    for y in range(h):
        for x in range(w):
            # The grain mirrored past its edge, a hair stronger than the photograph has it.
            gx, gy = x % (2 * grain.width), y % (2 * grain.height)
            gx = gx if gx < grain.width else 2 * grain.width - 1 - gx
            gy = gy if gy < grain.height else 2 * grain.height - 1 - gy
            r, g, b = grain.getpixel((gx, gy))
            lum = (r + g + b) / 3.0 - 224.0
            c = tuple(int(v + lum * 0.8) for v in (241, 231, 208))
            out.putpixel((x, y), (*tone(c, 1.0), 255))
    px = out.load()
    for y in range(h):
        px[0, y] = (*tone(px[0, y][:3], 0.86), 255)
        px[w - 1, y] = (*tone(px[w - 1, y][:3], 0.78), 255)
    # Torn off the pad: a row of the perforation's teeth, lit.
    for x in range(w):
        if x % 3 == 1:
            px[x, 0] = (0, 0, 0, 0)
        else:
            px[x, 0] = (*tone(px[x, 0][:3], 1.05), 255)
        px[x, 1] = (*tone(px[x, 1][:3], 0.93 if x % 3 == 1 else 1.0), 255)
    # Cut by the pad's saw at the bottom: teeth four across, their edge in shade.
    for x in range(w):
        t = [0, 1, 2, 1][x % 4]
        for k in range(t):
            px[x, h - 1 - k] = (0, 0, 0, 0)
        y = h - 1 - t
        px[x, y] = (*tone(px[x, y][:3], 0.76), 255)
    for y in (0, h - 1):
        px[0, y] = px[w - 1, y] = (0, 0, 0, 0)
    out.save(os.path.join(TEX, "ui", "slip.png"))


def rail():
    src = Image.open(os.path.join(TEX, "camp", "steel_kitchen.png")).convert("RGB")
    w = 64
    out = Image.new("RGB", (w, 5))
    for y, k in enumerate((1.42, 1.12, 0.92, 0.7, 0.42)):
        for x in range(w):
            a, b = src.getpixel((x * 2, 30 + y)), src.getpixel((x * 2 + 1, 30 + y))
            c = tuple((p + q) / 2.0 for p, q in zip(a, b))
            edge = min(x, w - x) / 8.0
            c = tuple(v * min(1.0, 0.94 + 0.06 * edge) for v in c)
            out.putpixel((x, y), tone(c, k))
    out.save(os.path.join(TEX, "ui", "rail.png"))


def clip():
    src = Image.open(os.path.join(TEX, "camp", "steel_brushed.png")).convert("RGB")
    rows = [
        "..hh.hh..",
        ".h.....h.",
        ".h.....h.",
        "aaaaaaaaa",
        "abbbbbbbd",
        ".abbbbbd.",
        ".ccccccd.",
    ]
    ink = {"a": 0.98, "b": 0.72, "c": 0.5, "d": 0.36, "h": 0.62}
    out = Image.new("RGBA", (9, len(rows)), (0, 0, 0, 0))
    random.seed(4)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in ink:
                c = src.getpixel((20 + x * 3, 40 + y * 3))
                out.putpixel((x, y), (*tone(c, ink[ch] * random.uniform(0.96, 1.04)), 255))
    out.save(os.path.join(TEX, "ui", "rail_clip.png"))


if __name__ == "__main__":
    slip()
    rail()
    clip()
    print("order slip: slip.png, rail.png, rail_clip.png")
