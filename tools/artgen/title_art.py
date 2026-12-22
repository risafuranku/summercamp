#!/usr/bin/env python3
"""The title screen's own cuts of the counter's art (scripts/ui/title/). The check-in's
close-up draws the same renders at a 480 x 270 desk and the title used to blow those small
pictures up twice, so half of a page had pixels twice the size of the other half. Here every
thing is cut again from its render (tools/artgen/out/<id>/raw.png) at the size the title
draws it, one pixel to a pixel:

    python tools/artgen/title_art.py

-> godot/assets/textury/title/
   counter.png        640 x 360, the counter's top; runs on sideways (title_desk.gd slides
                      along it), so its two ends are the same wood
   book.png           296 x 222, the guest book, its printed table taken out and ruled again
                      a line to an entry (ROW0, PITCH: title_book.gd's)
   feed.png           the tractor-feed paper in parts: left margin, middle, right margin, a
   feed_green.png     torn top and a body that repeats; the middle again in the green band
                      (title_desk.gd paper() puts a sheet of any size together, a band a row)
   board.png          356 x 200, the key board; fob.png, stamp.png at twice the check-in's
   phone.png          the office telephone without the crumbs of its old desk, and
   phone_handset.png  the handset off it (the set under it dark), both on the same canvas
   tape.png           a strip of label tape in grey, the page colours it
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

import process
from desk_art import raw

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "..", "..", "godot", "assets", "textury")
OUT = os.path.join(TEX, "title")
BOX = Image.Resampling.BOX
# title_book.gd's: the first entry's baseline, a line every PITCH, how many.
ROW0, PITCH, RULES = 48, 16, 10
# Where the two pages' tables lie in the book (its own px): x0, x1.
PAGES = [(18, 141), (158, 280)]


def save(img, name, keep_alpha=False):
    process.snap(img, keep_alpha).save(os.path.join(OUT, name))
    print(name, img.size)


def arr(img):
    return np.asarray(img.convert("RGB")).astype(np.float32)


def img_of(a):
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def counter():
    a = arr(raw("desk_top").resize((640, 360), BOX))
    # Its ends run into each other: the last 40 columns turn into the wood before the first.
    n = 40
    k = np.linspace(0.0, 1.0, n)[None, :, None]
    left, right = a[:, :n].copy(), a[:, -n:].copy()
    a[:, -n:] = right * (1 - k * 0.5) + left[:, ::-1] * (k * 0.5)
    a[:, :n] = left * (1 - k[:, ::-1] * 0.5) + right[:, ::-1] * (k[:, ::-1] * 0.5)
    save(img_of(a), "counter.png")


def book():
    src = raw("doc_register").convert("RGB")
    # The table's thin dark lines closed over by the paper round them, the paper's own
    # grain and stains kept.
    shut = src.filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.MinFilter(11))
    a, s = arr(src), arr(shut)
    line = (s.mean(axis=2) - a.mean(axis=2)) > 22
    inside = np.zeros(line.shape, bool)
    sx, sy = src.width / 296.0, src.height / 222.0
    for x0, x1 in PAGES:
        inside[int(12 * sy):int(203 * sy), int(x0 * sx):int(x1 * sx)] = True
    mask = Image.fromarray(((line & inside) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))
    soft = shut.filter(ImageFilter.GaussianBlur(3))
    clean = Image.composite(soft, src, mask).resize((296, 222), BOX)
    c = arr(clean)
    rng = np.random.default_rng(98)
    for x0, x1 in PAGES:
        w = x1 - x0
        for i in range(-1, RULES):
            y = ROW0 + 3 + PITCH * i
            if y > 206:
                break
            # Printed in a pale blue grey, worn here and there.
            wear = 0.78 + 0.12 * rng.random((w, 1))
            c[y, x0:x1] = c[y, x0:x1] * wear * np.array([0.93, 0.98, 1.06])
        y = 26
        c[y, x0:x1] = c[y, x0:x1] * np.array([0.86, 0.6, 0.55])
        c[y + 2, x0:x1] = c[y + 2, x0:x1] * np.array([0.92, 0.72, 0.67])
    save(img_of(c), "book.png")


def feed():
    src = raw("doc_booking").convert("RGB")
    # Ten pixels a sprocket hole.
    size = (148, 197)
    a = arr(src.resize(size, BOX))
    lum = a.mean(axis=2)
    # The green bands' light taken out: a row against its own middle.
    base = np.median(lum[:, 14:-14], axis=1, keepdims=True)
    grain = np.clip(lum / np.maximum(base, 1.0), 0.0, 1.12)
    # (The holes stay holes, the paper's specks are calmed: letters are read over them.)
    grain = np.where(grain < 0.6, grain, 1.0 + (grain - 1.0) * 0.42)
    paper, green = np.array([229, 222, 198.0]), np.array([203, 214, 178.0])
    top, body, m, mid = 7, 120, 11, 96
    y0 = 16
    # Where the first whole hole starts: the body begins between two holes.
    holes = grain[:, 3:8].mean(axis=1)
    y0 = min(range(12, 24), key=lambda y: -float(holes[y] + holes[y + 10] + holes[y + 20]))
    rows = np.concatenate([np.arange(0, top), np.arange(y0, y0 + body)])
    cols = np.concatenate([np.arange(0, m), np.arange(20, 20 + mid), np.arange(size[0] - m, size[0])])
    g = grain[np.ix_(rows, cols)]
    rgb = g[..., None] * paper
    hole = g < 0.52
    alpha = np.where(hole, 0, 255).astype(np.uint8)
    # The torn edge: what is not paper above the tear.
    sheet = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), alpha])
    save(Image.fromarray(sheet, "RGBA"), "feed.png", True)
    # (The palette has no green this pale: it would go back to the paper's own cream.)
    img_of(g[top:, m:m + mid, None] * green).save(os.path.join(OUT, "feed_green.png"))
    print("feed_green.png")


def cut(art_id, size, name):
    img = process.key_out(raw(art_id))
    img = img.crop(img.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
    k = min(size[0] / img.width, size[1] / img.height)
    small = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), BOX)
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.paste(small, ((size[0] - small.width) // 2, (size[1] - small.height) // 2))
    save(canvas, name, True)


# The set's outline and its handset's, in the cut-out's own px.
SET = [(38, 34), (40, 28), (46, 24), (62, 23), (96, 20), (180, 13), (226, 9), (230, 12),
       (236, 32), (246, 80), (255, 130), (261, 160), (261, 167), (256, 174), (240, 177),
       (180, 185), (120, 193), (96, 196), (76, 196), (64, 193), (57, 184), (50, 165),
       (45, 140), (42, 100), (39, 60)]
HANDSET = [(45, 36), (47, 28), (53, 24), (82, 23), (90, 26), (94, 36), (95, 60), (94, 66),
           (99, 100), (104, 134), (111, 142), (114, 160), (112, 172), (105, 180), (95, 184),
           (80, 184), (70, 180), (63, 170), (59, 150), (58, 142), (61, 136), (57, 110),
           (53, 70), (47, 60)]


def phone():
    src = Image.open(os.path.join(TEX, "desk", "phone.png")).convert("RGBA")
    a = np.asarray(src).copy()

    def mask(points):
        m = Image.new("L", (src.width * 4, src.height * 4), 0)
        ImageDraw.Draw(m).polygon([(x * 4 + 2, y * 4 + 2) for x, y in points], fill=255)
        return np.asarray(m.resize(src.size, BOX)) > 127

    body, hand = mask(SET), mask(HANDSET)
    # The cord is what is left of the old cut outside the set, down and to the left of it.
    yy, xx = np.mgrid[0:src.height, 0:src.width]
    cord = (a[..., 3] > 0) & ~body & (yy > 118) & (xx < 96) & ((xx < 42) | (yy > 192))
    lab, n = ndimage.label(cord, np.ones((3, 3)))
    size = ndimage.sum(cord, lab, range(1, n + 1))
    cord = np.isin(lab, [i + 1 for i in range(n) if size[i] >= 14])
    hand = ndimage.binary_dilation(hand, iterations=1) & body
    a[..., 3] = np.where(body | cord, 255, 0)
    whole = a.copy()
    whole[..., 3] = np.where(hand, 255, 0)
    Image.fromarray(whole, "RGBA").save(os.path.join(OUT, "phone_handset.png"))
    # Under the handset: the cradle in its shadow.
    dark = np.asarray(Image.fromarray(a[..., :3]).filter(ImageFilter.GaussianBlur(5))).astype(np.float32) * 0.34
    a[..., :3] = np.where(hand[..., None], dark, a[..., :3]).astype(np.uint8)
    Image.fromarray(a, "RGBA").save(os.path.join(OUT, "phone.png"))
    print("phone.png, phone_handset.png", src.size)


def tape():
    # The vinyl's own grain is the paper render's, flattened: a strip 64 x 15 in greys.
    g = arr(raw("doc_booking").convert("L").convert("RGB").resize((148, 197), BOX))[40:55, 30:94].mean(axis=2)
    g = g - np.median(g, axis=1, keepdims=True)
    a = np.full((15, 64), 150.0) + g * 0.9
    a[0] += 62
    a[1] += 22
    a[-2] -= 26
    a[-1] -= 60
    a[:, 0] += 26
    a[:, -1] -= 34
    Image.fromarray(np.clip(np.dstack([a] * 3), 0, 255).astype(np.uint8)).save(os.path.join(OUT, "tape.png"))
    print("tape.png")


def main():
    os.makedirs(OUT, exist_ok=True)
    counter()
    book()
    feed()
    save(raw("key_board").convert("RGB").resize((356, 200), BOX), "board.png")
    cut("key_fob", (40, 40), "fob.png")
    cut("desk_stamp", (84, 76), "stamp.png")
    phone()
    tape()


if __name__ == "__main__":
    main()
