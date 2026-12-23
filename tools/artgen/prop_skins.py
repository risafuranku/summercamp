"""The skins of the rooms' 3D things, taken off the game's own painted pictures.

A thing that used to be a flat picture (the corn stand's pot, its board, the salt) is a
model now (tools/blender), and it wears what was painted: the picture's side unrolled round
it, its top laid flat, its stuff quilted into a sheet. No new art: every pixel is the
picture's own.

    python tools/artgen/prop_skins.py            all of them
    python tools/artgen/prop_skins.py --sheet out.png   and a contact sheet to look at

Written to godot/assets/textury/camp/skins/.
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "godot", "assets", "textury")
OUT = os.path.join(TEX, "camp", "skins")

_made = {}


def pic(path):
    return Image.open(os.path.join(TEX, path)).convert("RGBA")


def save(name, img):
    os.makedirs(OUT, exist_ok=True)
    img = img.convert("RGB") if img.getextrema()[3][0] == 255 else img
    img.save(os.path.join(OUT, name + ".png"), optimize=True)
    _made[name] = img


def at(img, x, y):
    """The nearest painted pixel (a clear one takes the first painted one towards the middle)."""
    w, h = img.size
    xi, yi = min(w - 1, max(0, int(x))), min(h - 1, max(0, int(y)))
    p = img.getpixel((xi, yi))
    step = 1 if xi < w / 2 else -1
    for _ in range(w):
        if p[3] > 127:
            break
        xi += step
        if not 0 <= xi < w:
            break
        p = img.getpixel((xi, yi))
    return p[:3] + (255,)


def span(img, y):
    """The painted run of a row: (left, right)."""
    xs = [x for x in range(img.width) if img.getpixel((x, y))[3] > 127]
    return (min(xs), max(xs) + 1) if xs else (img.width // 2, img.width // 2 + 1)


def unroll(img, y0, y1, w, h, lean=74.0, sag=0.0, box=None):
    """The side of a round thing painted from the front, rolled out flat and mirrored so it
    closes behind: `w` across the whole way round, `h` for the rows y0..y1. `sag`: how many
    pixels lower its rows are in the middle than at its edges (seen from above). `box`: the
    left and right edge when the rows' own are not the body's (its handles)."""
    out = Image.new("RGBA", (w, h))
    half = w // 2
    for j in range(h):
        y = y0 + (y1 - y0) * (j + 0.5) / h
        for i in range(half):
            a = math.radians(-lean + 2.0 * lean * (i + 0.5) / half)
            yy = y + sag * (math.cos(a) - 1.0)
            l, r = box if box else span(img, min(img.height - 1, max(0, int(yy))))
            c, rad = (l + r) * 0.5, (r - l) * 0.5
            p = at(img, c + math.sin(a) * rad * 0.985, yy)
            out.putpixel((i, j), p)
            out.putpixel((w - 1 - i, j), p)
    return out


def rectify(img, quad, w, h):
    """A flat face painted in perspective laid out square: `quad` its corners (top left, top
    right, bottom right, bottom left)."""
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = quad
    out = Image.new("RGBA", (w, h))
    for j in range(h):
        v = (j + 0.5) / h
        for i in range(w):
            u = (i + 0.5) / w
            x = (x0 * (1 - u) + x1 * u) * (1 - v) + (x3 * (1 - u) + x2 * u) * v
            y = (y0 * (1 - u) + y1 * u) * (1 - v) + (y3 * (1 - u) + y2 * u) * v
            out.putpixel((i, j), at(img, x, y))
    return out


def disc(img, cx, cy, rx, ry, n):
    """A round top painted as an ellipse, laid out as a full square of its middle's disc."""
    out = Image.new("RGBA", (n, n))
    for j in range(n):
        for i in range(n):
            u, v = (i + 0.5) / n * 2 - 1, (j + 0.5) / n * 2 - 1
            d = math.hypot(u, v)
            if d > 0.96:
                u, v = u / d * 0.96, v / d * 0.96
            out.putpixel((i, j), at(img, cx + u * rx, cy + v * ry))
    return out


def quilt(img, polys, w, h, block=8, seed=5, tries=60):
    """A sheet of the stuff inside `polys` of a picture: its own blocks laid edge to edge
    where they fit best, wrapping round (it tiles)."""
    rnd = random.Random(seed)
    mask = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(mask)
    for p in polys:
        d.polygon(p, fill=255)
    ok = []
    m = mask.load()
    a = img.load()
    for y in range(img.height - block + 1):
        for x in range(img.width - block + 1):
            if all(m[x + i, y + j] and a[x + i, y + j][3] > 127 for i in range(block) for j in range(block)):
                ok.append((x, y))
    if not ok:
        raise SystemExit("quilt: no block fits")
    out = Image.new("RGBA", (w, h))
    o = out.load()
    done = [[False] * h for _ in range(w)]
    for by in range(0, h, block - 2):
        for bx in range(0, w, block - 2):
            best, cost = None, 1e18
            for _ in range(tries):
                sx, sy = rnd.choice(ok)
                flip = rnd.random() < 0.5
                c = 0
                for j in range(block):
                    for i in range(block):
                        x, y = (bx + i) % w, (by + j) % h
                        if done[x][y]:
                            p = a[sx + (block - 1 - i if flip else i), sy + j]
                            q = o[x, y]
                            c += sum((p[k] - q[k]) ** 2 for k in range(3))
                if c < cost:
                    best, cost = (sx, sy, flip), c
            sx, sy, flip = best
            for j in range(block):
                for i in range(block):
                    x, y = (bx + i) % w, (by + j) % h
                    if done[x][y] and (i == 0 or j == 0 or rnd.random() < 0.5):
                        continue
                    p = a[sx + (block - 1 - i if flip else i), sy + j]
                    o[x, y] = p[:3] + (255,)
                    done[x][y] = True
    return out


def unpink(img):
    """The pink the cut-out's edge left (its magenta ground) taken for the nearest clean
    pixel beside it."""
    out = img.convert("RGBA")
    q = out.load()

    def pink(p):
        return p[0] > p[1] + 26 and p[2] > p[1] - 22 or sum(p[:3]) < 24

    for y in range(out.height):
        for x in range(out.width):
            if not pink(q[x, y]):
                continue
            for d in range(1, max(out.size)):
                near = [(x + d, y), (x - d, y), (x, y + d), (x, y - d)]
                clean = [q[a, b] for a, b in near if 0 <= a < out.width and 0 <= b < out.height and not pink(q[a, b])]
                if clean:
                    q[x, y] = clean[0]
                    break
    return out


def calm(img, k):
    """Its speckle taken `k` of the way (0..1) to the picture's middle colour."""
    out = img.copy()
    q = out.load()
    n = out.width * out.height
    mid = [sum(q[x, y][c] for x in range(out.width) for y in range(out.height)) / n for c in range(3)]
    for y in range(out.height):
        for x in range(out.width):
            p = q[x, y]
            q[x, y] = tuple(int(p[c] + (mid[c] - p[c]) * k) for c in range(3)) + (p[3],)
    return out


# ── the corn stand ────────────────────────────────────────────────────────────

def corn():
    gas = pic("camp/gas_bottle.png")
    save("gas_side", unpink(unroll(gas, 24, 69, 64, 40, lean=72, sag=3, box=(0, 38))))
    # The booth: the painted counter front, and the awning's red and cream canvas.
    front = pic("camp/corn_stand.png")
    save("booth_front", front.crop((0, 67, 224, 126)))
    fringe = pic("camp/awning_fringe.png")
    save("canvas_red", quilt(fringe, [[(1, 1), (13, 1), (13, 17), (1, 17)]], 16, 32, block=6, seed=3))
    save("canvas_cream", quilt(fringe, [[(17, 1), (28, 1), (28, 17), (17, 17)]], 16, 32, block=6, seed=4))
    pot = pic("corn/prop_pot.png")
    save("pot_side", unroll(pot, 61, 84, 128, 32, lean=78, sag=22, box=(11, 86)))
    save("pot_in", unroll(pot, 6, 20, 128, 24, lean=70, sag=-22, box=(14, 83)))
    save("pot_floor", disc(pot, 47, 40, 24, 14, 48))
    board = pic("corn/prop_board.png")
    save("board_top", rectify(board, [(8, 2), (88, 2), (95, 46), (2, 46)], 96, 60))
    save("board_edge", rectify(board, [(3, 49), (94, 49), (93, 53), (4, 53)], 96, 6))
    butter = pic("corn/prop_butter.png")
    save("butter", quilt(butter, [[(20, 31), (26, 35), (61, 60), (54, 61)], [(48, 18), (55, 21), (83, 45), (78, 47), (56, 30)]], 48, 48, block=5))
    save("butter", calm(_made["butter"].convert("RGBA"), 0.55))
    save("brush_hair", rectify(butter, [(28, 28), (38, 23), (42, 27), (32, 33)], 16, 8))
    salt = pic("corn/prop_salt.png")
    save("salt_glass", unroll(salt, 44, 90, 64, 48, lean=74, sag=4))
    save("salt_thread", unroll(salt, 21, 37, 64, 16, lean=74, sag=4))
    save("salt_top", disc(salt, 24, 11, 17, 9.4, 32))
    nap = pic("corn/prop_napkins.png")
    save("napkin", quilt(nap, [[(27, 3), (83, 19), (58, 78), (3, 52)]], 64, 64, block=8))
    save("napkin_edge", rectify(nap, [(4, 56), (56, 80), (62, 92), (8, 72)], 64, 16))
    cash = pic("corn/prop_cash.png")
    save("cash_steel", quilt(cash, [[(28, 8), (76, 24), (76, 46), (28, 32)], [(3, 60), (18, 66), (18, 74), (3, 70)], [(30, 74), (48, 82), (48, 92), (30, 84)]], 64, 64, block=6))
    save("cash_rim", rectify(cash, [(24, 2), (80, 18), (81, 21), (24, 6)], 64, 4))
    save("coin_gold", disc(cash, 28, 50, 4.6, 3.6, 16))
    save("coin_silver", disc(cash, 34, 63, 4.8, 3.6, 16))
    note = pic("closeup/parts/note_20.png")
    save("note", note.rotate(90, expand=True) if note.width > note.height else note)
    for n in ("cob_raw", "cob_boiled", "cob_mushy", "cob_buttered", "cob_husk", "cob_napkin"):
        img = pic("corn/%s.png" % n)
        skin = unroll(img, 0, img.height, 32, img.height, lean=72)
        save(n, unpink(skin) if n in ("cob_husk", "cob_napkin", "cob_mushy") else skin)
    barrel = pic("corn/drink_barrel.png")
    save("barrel_side", unroll(barrel, 9, 38, 64, 40, lean=72, box=(2, 29)))
    # (Its tap is a part of the model: painted over with the red beside it.)
    red = _made["barrel_side"].convert("RGBA")
    for y in range(24, 40):
        for x in list(range(12, 20)) + list(range(44, 52)):
            red.putpixel((x, y), red.getpixel((x - 5 if x < 32 else x + 5, y)))
    save("barrel_side", red)
    save("water", disc(pic("corn/pot_water.png"), 47, 35, 32, 20, 64))
    bottle = pic("corn/drink_bottle.png")
    save("bottle_side", unroll(bottle, 6, 31, 32, 32, lean=72))


SETS = {"corn": corn}


def main():
    args = sys.argv[1:]
    sheet = None
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet = args[i + 1]
        del args[i:i + 2]
    for name, fn in SETS.items():
        if not args or name in args:
            fn()
    print("SKINS %d: %s" % (len(_made), " ".join(_made)))
    if sheet:
        cell, cols = 200, 8
        rows = (len(_made) + cols - 1) // cols
        im = Image.new("RGB", (cell * cols, (cell + 14) * rows), (70, 70, 80))
        d = ImageDraw.Draw(im)
        for i, (n, p) in enumerate(_made.items()):
            k = max(1, int(min((cell - 6) / p.width, (cell - 6) / p.height)))
            q = p.convert("RGB").resize((p.width * k, p.height * k), Image.NEAREST)
            x, y = (i % cols) * cell, (i // cols) * (cell + 14)
            im.paste(q, (x + 2, y + 2))
            d.text((x + 3, y + cell), "%s %dx%d" % (n, *p.size), fill=(255, 255, 255))
        im.save(sheet)


if __name__ == "__main__":
    main()
