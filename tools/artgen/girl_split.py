#!/usr/bin/env python3
"""The inside of the Girl's face as it splits open (scripts/night/nightmare_fx.gd split_face).

    python tools/artgen/girl_split.py [--sheet OUT.png]

Everything is cut from her own mouth (npc/girl5_maw.png): six fangs, each off its gum, laid on
their side pointing right, in cells of CELL on one strip -> npc/girl_split_fangs.png; and the
wet gum along its side, a strip that repeats down each edge -> npc/girl_split_gum.png. They
replace the flat triangles the code drew there.
"""
import os
import sys

import numpy as np
from PIL import Image

NPC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "textury", "npc")
CELL = (34, 16)
# each fang: the box it is in, a texel of its ivory
FANGS = [((53, 14, 72, 54), (62, 34)), ((68, 11, 83, 46), (76, 26)), ((83, 5, 99, 43), (91, 22)),
         ((102, 5, 116, 36), (110, 17)), ((117, 8, 131, 38), (124, 19)), ((129, 17, 146, 52), (136, 32))]


def fang(a, box, seed):
    x0, y0, x1, y1 = box
    p = a[y0:y1, x0:x1, :3].astype(int)
    ivory = (p[..., 1] * 100 > p[..., 0] * 52) & (p.max(-1) > 62)
    keep = np.zeros(ivory.shape, bool)
    sy, sx = seed[1] - y0, seed[0] - x0
    if not ivory[sy, sx]:
        ys, xs = np.nonzero(ivory)
        i = np.argmin((ys - sy) ** 2 + (xs - sx) ** 2)
        sy, sx = ys[i], xs[i]
    todo = [(sy, sx)]
    while todo:
        y, x = todo.pop()
        if 0 <= y < keep.shape[0] and 0 <= x < keep.shape[1] and ivory[y, x] and not keep[y, x]:
            keep[y, x] = True
            todo += [(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]
    # A string of drool off the tip is not tooth: from where it is a texel wide, no more.
    wide = keep.sum(1)
    top = int(np.argmax(wide))
    for y in range(top, keep.shape[0]):
        if wide[y] <= 1:
            keep[y + 1:] = False
            break
    # Its dark outline with it.
    edge = keep.copy()
    edge[1:] |= keep[:-1]; edge[:-1] |= keep[1:]; edge[:, 1:] |= keep[:, :-1]; edge[:, :-1] |= keep[:, 1:]
    out = np.zeros(p.shape[:2] + (4,), np.uint8)
    out[..., :3] = np.where(keep[..., None], p, p * 0.45)
    out[..., 3] = edge * 255
    im = Image.fromarray(out).transpose(Image.ROTATE_90)
    return im.crop(im.getbbox())


def main(sheet):
    maw = Image.open(os.path.join(NPC, "girl5_maw.png")).convert("RGBA")
    a = np.array(maw)
    strip = Image.new("RGBA", (CELL[0], CELL[1] * len(FANGS)))
    for i, (box, seed) in enumerate(FANGS):
        f = fang(a, box, seed)
        f = f.crop((max(0, f.width - CELL[0]), 0, f.width, f.height)) if f.width > CELL[0] else f
        print("fang", i, f.size)
        strip.paste(f, (0, i * CELL[1] + (CELL[1] - f.height) // 2))
    # Her lip and gum where they run straight down, mirrored so they repeat without a seam.
    wall = maw.crop((17, 78, 37, 126)).convert("RGB")
    flesh = Image.new("RGB", (wall.width, wall.height * 2))
    flesh.paste(wall, (0, 0))
    flesh.paste(wall.transpose(Image.FLIP_TOP_BOTTOM), (0, wall.height))
    if sheet:
        o = Image.new("RGB", (900, 800), (70, 70, 90))
        b = strip.resize((strip.width * 8, strip.height * 8), 0)
        o.paste(b, (0, 0), b)
        o.paste(flesh.resize((flesh.width * 8, flesh.height * 8), 0), (300, 0))
        m = maw.crop((44, 0, 150, 60))
        o.paste(m.resize((m.width * 3, m.height * 3), 0).convert("RGB"), (560, 0))
        o.save(sheet)
        return
    strip.save(os.path.join(NPC, "girl_split_fangs.png"))
    flesh.save(os.path.join(NPC, "girl_split_gum.png"))


if __name__ == "__main__":
    main(sys.argv[2] if "--sheet" in sys.argv else "")
