"""The scarecrow's head turned to you, out of its own picture (out/spr_scarecrow/raw.png):
the eye it has is taken off the sack and put back twice, where they are from the front.
Nothing is drawn: every pixel is one of its own, moved.

    python tools/artgen/scarecrow_parts.py [--sheet out.png]

-> textury/world/scarecrow_front.png   the whole of it, its head up and level, both eyes on you
   textury/world/scarecrow_hung.png    the same with its head dropped on its chest
   textury/npc/scarecrow_face.png      the head alone, near (corn_hunt.gd, when it has you)
   textury/npc/scarecrow_face_sewn.png the same with a mouth sewn across it of the same thread
"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RAW = os.path.join(ROOT, "tools", "artgen", "out", "spr_scarecrow", "raw.png")
TEX = os.path.join(ROOT, "godot", "assets", "textury")
SMALL = os.path.join(TEX, "world", "scarecrow.png")

# On the raw picture: the sack (centre, radius), the eye's box.
SACK = (326, 288)
EYE = (246, 246, 286, 288)
EYE_LEFT = (218, 256, 240, 290)
# From the front: how far from the sack's middle the eyes are, and how high.
APART = 47
UP = 12
FACE = (150, 74, 510, 434)
FACE_PX = 200
# On the small one.
S_EYE = (23, 22, 30, 30)
S_EYE_LEFT = (19, 23, 22, 30)
S_FRONT = (28, 40)
S_FRONT_Y = 27
# Its head on the small one: the hat's rows, the sack under it (centre, radius), and where
# the head turns on the pole.
S_HAT = 25
S_SACK = (34.5, 31.5, 14.8)
S_NECK = (35, 42)


def keyed(im):
    a = np.asarray(im.convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    solid = ~((r > 150) & (b > 110) & (g < 70) & (np.minimum(r, b) - g > 90))
    return np.dstack([a, np.where(solid, 255, 0)]).astype(np.uint8)


def thread(a, box):
    """The black thread in the box: where it is a good deal darker than the sack round it."""
    x0, y0, x1, y1 = box
    p = a[y0:y1, x0:x1, :3].astype(int).sum(axis=2)
    return p < 215


def patch(a, box, frm):
    """The sack again where the thread was, from another place on it."""
    x0, y0, x1, y1 = box
    m = thread(a, box)
    # (Its shadowed rim too: a pixel or two round the thread.)
    for _ in range(4):
        m = m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
    src = a[frm[1]:frm[1] + (y1 - y0), frm[0]:frm[0] + (x1 - x0)].astype(float)
    # (As light as the sack is round the thread.)
    around = a[y0:y1, x0:x1, :3][~m & (a[y0:y1, x0:x1, 3] > 0)].astype(float).mean(axis=0)
    src[..., :3] *= min(1.12, around.sum() / src[..., :3].reshape(-1, 3).mean(axis=0).sum())
    a[y0:y1, x0:x1][m] = np.clip(src, 0, 255).astype(np.uint8)[m]


def lay(a, piece, mask, cx, cy, scale=1.0, flip=False):
    h, w = mask.shape
    W, H = max(1, round(w * scale)), max(1, round(h * scale))
    pi = np.asarray(Image.fromarray(piece).resize((W, H), Image.NEAREST))
    mi = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).resize((W, H), Image.NEAREST)) > 127
    if flip:
        pi, mi = pi[:, ::-1], mi[:, ::-1]
    x0, y0 = int(cx - W / 2), int(cy - H / 2)
    a[y0:y0 + H, x0:x0 + W][mi] = pi[mi]


def head_at(a, turn, down):
    """The small one with its head turned by `turn` degrees on the pole and `down` lower."""
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    cx, cy, r = S_SACK
    m = (yy < S_HAT) | ((xx > 45) & (yy < 31)) | (((xx - cx) ** 2 + (yy - cy) ** 2 < r * r) & (yy < S_NECK[1] - 1))
    out = a.copy()
    # (The foot of the sack stays in the straw: no gap at the neck.)
    out[m & (yy < S_NECK[1] - 7), 3] = 0
    k = np.radians(turn)
    # (Each pixel of the picture looks up where on the head it comes from.)
    dx, dy = xx - S_NECK[0], yy - S_NECK[1] - down
    sx = np.round(np.cos(k) * dx + np.sin(k) * dy + S_NECK[0]).astype(int)
    sy = np.round(-np.sin(k) * dx + np.cos(k) * dy + S_NECK[1]).astype(int)
    ok = (sx >= 0) & (sx < w) & (sy >= 0) & (sy < h)
    sx, sy = np.where(ok, sx, 0), np.where(ok, sy, 0)
    on = ok & m[sy, sx] & (a[sy, sx, 3] > 0)
    out[on] = a[sy, sx][on]
    return out


def main():
    a = keyed(Image.open(RAW))
    x0, y0, x1, y1 = EYE
    eye, em = a[y0:y1, x0:x1].copy(), thread(a, EYE)
    front = a.copy()
    patch(front, EYE, (250, 300))
    patch(front, EYE_LEFT, (238, 300))
    for sx in (-1, 1):
        lay(front, eye, em, SACK[0] + sx * APART, SACK[1] - UP, 1.1, sx > 0)
    sewn = front.copy()
    for i in range(-3, 4):
        lay(sewn, eye, em, SACK[0] + i * 21, SACK[1] + 48 - abs(i) ** 2 * 2, 0.5, i % 2 == 0)

    # The small one, the same on the game's own picture: the old thread off (the sack from
    # under it), its four darkest pixels a cross at either side.
    small = Image.open(SMALL).convert("RGBA")
    out = np.asarray(small).copy()
    ink = out[S_EYE[1]:S_EYE[3], S_EYE[0]:S_EYE[2]].reshape(-1, 4)
    ink = ink[ink[:, 3] > 0]
    ink = ink[np.argsort(ink[:, :3].astype(int).sum(axis=1))][0]
    sack = np.asarray(small)
    for bx in (S_EYE, S_EYE_LEFT):
        for y in range(bx[1], bx[3]):
            for x in range(bx[0], bx[2]):
                if out[y, x, 3] and sack[y, x, :3].astype(int).sum() < 300:
                    out[y, x, :3] = sack[y + 9, x + (4 if bx is S_EYE_LEFT else 0), :3]
    for cx in S_FRONT:
        for dx, dy in ((0, 0), (-1, -1), (1, -1), (-1, 1), (1, 1), (-2, -2), (2, 2), (2, -2), (-2, 2)):
            for t in (0, 1):
                out[S_FRONT_Y + dy, cx + dx + t, :3] = ink[:3]
    save(Image.fromarray(head_at(out, -9, -1)), "world/scarecrow_front.png")
    save(Image.fromarray(head_at(sack, -36, 6)), "world/scarecrow_hung.png")
    for name, full in (("scarecrow_face", front), ("scarecrow_face_sewn", sewn)):
        im = Image.fromarray(full).crop(FACE).resize((FACE_PX, FACE_PX), Image.LANCZOS)
        p = np.asarray(im).copy()
        p[..., 3] = np.where(p[..., 3] > 127, 255, 0)
        # The magenta at the edge, off.
        q = p.astype(int)
        for _ in range(3):
            edge = np.zeros(p.shape[:2], bool)
            for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
                edge |= np.roll(p[..., 3], d, ax) == 0
            p[edge & (q[..., 2] > q[..., 1] + 8), 3] = 0
        save(Image.fromarray(p), "npc/%s.png" % name)


def save(im, name):
    if "--sheet" in sys.argv:
        SHEET.append(im)
        return
    im.save(os.path.join(TEX, name))
    print(name, im.size)


SHEET = []
if __name__ == "__main__":
    main()
    if SHEET:
        o = Image.new("RGBA", (1500, 620), (60, 70, 60, 255))
        x = 0
        for i, im in enumerate(SHEET):
            s = 3
            j = im.resize((im.width * s, im.height * s), Image.NEAREST)
            o.alpha_composite(j.crop((0, 0, j.width, min(j.height, 620))), (x, 0))
            x += j.width + 10
        o.save(sys.argv[sys.argv.index("--sheet") + 1])
