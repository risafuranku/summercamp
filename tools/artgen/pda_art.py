#!/usr/bin/env python3
"""The PDA's pictures (Richard 24. 11., docs/player.md "PDA se stylusem") out of Grok's renders:

    python tools/artgen/pda_art.py

hand_pda_c (22. 12., Richard: "zvednuty PDA hrozne velky": the short palmtop, its glass nearly the
    whole face and a true rectangle) -> assets/textury/hands/pda.png: the frame kept, so the
    screen sits where SCREEN says; the stylus is out of its slot (it is the cursor).
hand_pda_b (the tall one of 24. 11.) -> assets/textury/hands/pda_stylus.png and the cursor.
pda_icons -> assets/textury/pda/icons.png: the five apps' icons, 1-bit, ICON px squares in a row
    (map, inbox, tasks, clock and weather, snake).
GLYPHS -> assets/textury/pda/glyphs.png: the little marks of the lists and the bar, 1-bit,
    GLYPH px squares in a row, in the order of scripts/pda/glyphs.gd's ORDER.
"""
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import process  # noqa: E402
import cursor  # noqa: E402

GODOT = os.path.join(HERE, "..", "..", "godot")
OUT = os.path.join(HERE, "out")
## The render's glass (flood-filled from its middle), its case's top edge and the stylus.
RAW_SCREEN = (491, 292, 775, 659)
RAW_TOP = 213
RAW_STUB = (757, 195, 796, 246)
## Rows of plain plastic over the glass taken out: a lower case hides less of the camp.
RAW_CUT = (252, 274)
## The sprite's pixels: the glass across (x3 at 720p, x4 at 1080p: whole LCD pixels at both).
GLASS_W = 84
RAW_STYLUS = (582, 84, 628, 216)
STYLUS_SCALE = 69.33 / 141.0
ICON = 32
GLYPH = 11


def hand():
    src = Image.open(os.path.join(OUT, "hand_pda_c", "raw.png")).convert("RGB")
    px = src.load()
    # The stylus is in the other hand: its slot stands empty.
    for y in range(RAW_STUB[1], RAW_STUB[3]):
        for x in range(RAW_STUB[0], RAW_STUB[2]):
            px[x, y] = (255, 0, 255) if y < RAW_TOP else (24, 24, 27)
    cut = RAW_CUT[1] - RAW_CUT[0]
    pad = 24
    out = Image.new("RGB", (src.width + pad * 2, src.height + pad * 2), (255, 0, 255))
    out.paste(src.crop((0, 0, src.width, RAW_CUT[0])), (pad, pad))
    out.paste(src.crop((0, RAW_CUT[1], src.width, src.height)), (pad, pad + RAW_CUT[0]))
    keyed = process.key_out(out)
    # On the sprite's own grid: the glass starts on a whole pixel.
    k = GLASS_W / float(RAW_SCREEN[2] - RAW_SCREEN[0] + 1)
    gx, gy = RAW_SCREEN[0] + pad, RAW_SCREEN[1] - cut + pad
    sx, sy = int(gx * k), int(gy * k)
    x0, y0 = gx - sx / k, gy - sy / k
    w, h = int((keyed.width - x0) * k), int((src.height + pad - cut - y0) * k)
    small = keyed.resize((w, h), Image.BOX, box=(x0, y0, x0 + w / k, y0 + h / k))
    small = iron(process.snap(small, True), small)
    small.save(os.path.join(GODOT, "assets", "textury", "hands", "pda.png"))
    print("pda.png", small.size, "SCREEN", (sx, sy, GLASS_W, int((RAW_SCREEN[3] - RAW_SCREEN[1] + 1) * k)),
          "DEVICE_TOP", round((RAW_TOP + pad - y0) * k, 1))


def iron(snapped, src):
    """The plastic's greys on the palette's one cold ramp: the nearest colour of all 256 made
    them speckled, brown beside blue. The magenta left in the edges goes with them."""
    pal = Image.open(process.PALETTE).convert("RGB")
    ramp = sorted({c for c in pal.getdata() if max(c) - min(c) <= 22 and c[2] >= c[0]}, key=sum)
    out = snapped.copy()
    o, s = out.load(), src.convert("RGBA").load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = s[x, y]
            if o[x, y][3] == 0:
                continue
            purple = r > g + 10 and b > g + 10
            if purple or max(r, g, b) - min(r, g, b) < 24:
                v = g if purple else (r + g + b) / 3
                o[x, y] = min(ramp, key=lambda c: abs(sum(c) / 3 - v)) + (255,)
    return out


def stylus():
    keyed = process.key_out(Image.open(os.path.join(OUT, "hand_pda_b", "raw.png")).convert("RGBA"))
    stylus = keyed.crop(RAW_STYLUS)
    sw, sh = stylus.size
    st = process.snap(stylus.resize((max(1, round(sw * STYLUS_SCALE)), max(1, round(sh * STYLUS_SCALE))), Image.BOX), True)
    st.save(os.path.join(GODOT, "assets", "textury", "hands", "pda_stylus.png"))
    print("pda_stylus.png", st.size)
    # The pointer while the PDA is up: the stylus leaning as a right hand holds it, its tip
    # top left (HandCursor.STYLUS's hot spot), outlined like the other pointers.
    k = 40.0 / stylus.size[1]
    small = stylus.resize((max(1, round(stylus.size[0] * k)), 40), Image.BOX)
    tilted = small.rotate(32, resample=Image.NEAREST, expand=True)
    tilted = tilted.crop(tilted.getbbox())
    cur = cursor.outline(process.snap(tilted, True))
    cur.save(os.path.join(GODOT, "assets", "textury", "ui", "cursor_stylus.png"))
    a = cur.split()[3]
    tip = next((x, y) for y in range(cur.size[1]) for x in range(cur.size[0]) if a.getpixel((x, y)) > 0)
    print("cursor_stylus.png", cur.size, "tip", tip, "hot", round(tip[0] / cur.size[0], 3), round(tip[1] / cur.size[1], 3))


def icons():
    src = process.key_out(Image.open(os.path.join(OUT, "pda_icons", "raw.png")).convert("RGBA"))
    w, h = src.size
    a = src.split()[3]
    cols = [any(a.getpixel((x, y)) > 0 for y in range(h)) for x in range(w)]
    spans = []
    x = 0
    while x < w:
        if cols[x]:
            x0 = x
            gap = 0
            while x < w and gap < 24:
                gap = 0 if cols[x] else gap + 1
                x += 1
            spans.append((x0, x - gap))
        else:
            x += 1
    sheet = Image.new("RGBA", (ICON * len(spans), ICON), (0, 0, 0, 0))
    for i, (x0, x1) in enumerate(spans):
        part = src.crop((x0, 0, x1, h))
        bbox = part.getbbox()
        part = part.crop(bbox)
        k = (ICON - 2) / max(part.size)
        part = part.resize((max(1, round(part.size[0] * k)), max(1, round(part.size[1] * k))), Image.BOX)
        # 1-bit: what is dark enough is ink (white: the glass's own ink is laid over it).
        ink = Image.new("RGBA", part.size, (0, 0, 0, 0))
        pp = part.load()
        ip = ink.load()
        for yy in range(part.size[1]):
            for xx in range(part.size[0]):
                r, g, b, al = pp[xx, yy]
                if al > 90 and (r + g + b) / 3 < 120:
                    ip[xx, yy] = (255, 255, 255, 255)
        sheet.paste(ink, (i * ICON + (ICON - part.size[0]) // 2, (ICON - part.size[1]) // 2))
    os.makedirs(os.path.join(GODOT, "assets", "textury", "pda"), exist_ok=True)
    sheet.save(os.path.join(GODOT, "assets", "textury", "pda", "icons.png"))
    print("icons.png", len(spans), "icons")


def logo():
    """Okna's window for the task bar's start, 1-bit, 12 x 9: the office's logo (a window with
    four panes and its trail) as the LCD's dot matrix can hold it."""
    rows = [
        "..XXXXXXXXXX",
        "..X...XX...X",
        "X.X...XX...X",
        "..XXXXXXXXXX",
        "XXX...XX...X",
        "..X...XX...X",
        "X.X...XX...X",
        "..XXXXXXXXXX",
        "............",
    ]
    out = Image.new("RGBA", (12, 9), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "X":
                out.putpixel((x, y), (255, 255, 255, 255))
    out.save(os.path.join(GODOT, "assets", "textury", "pda", "logo.png"))
    print("logo.png", out.size)


## The lists' marks (22. 12.), as the glass's dot matrix holds them: X is ink.
GLYPHS = [
    ("map", """
...XXXXX...
..XXXXXXX..
..XX...XX..
..XX...XX..
..XX...XX..
..XXXXXXX..
...XXXXX...
....XXX....
....XXX....
.....X.....
"""),
    ("tasks", """
XX..XXXXXXX
XX..XXXXXXX
...........
...........
XX..XXXXXXX
XX..XXXXXXX
...........
...........
XX..XXXXX..
XX..XXXXX..
"""),
    ("inbox", """
XXXXXXXXXXX
XX.......XX
X.XX...XX.X
X...XXX...X
X....X....X
X.........X
X.........X
XXXXXXXXXXX
"""),
    ("clock", """
...XXXXX...
..X.....X..
.X...X...X.
X....X....X
X....X....X
X....XXX..X
X.........X
X.........X
.X.......X.
..X.....X..
...XXXXX...
"""),
    ("snake", """
...XXXX..X.
..XX.XXXX..
..XXXXXX.X.
..XX.......
..XXX......
...XXXXX...
.....XXXX..
.......XX..
X.....XXX..
.XXXXXXX...
...XXX.....
"""),
    ("guest", """
..XXX......
..XXX......
..XXX......
...X.......
.XXXXX.....
X.XXX.X.XX.
X.XXX.XXXXX
X.XXX..X..X
..X.X..X..X
..X.X..XXXX
.XX.XX.....
"""),
    ("bill", """
......XX...
.....XX....
....XX.....
...XX......
..XXXXXXX..
.....XXX...
.....XX....
....XX.....
...XX......
..XX.......
..X........
"""),
    ("clean", """
.........XX
........XX.
.......XX..
......XX...
.....XX....
...XXXX....
..XXXXXX...
.XXXXXX....
X.XX.XX....
X.X.XX.....
XX.X.......
"""),
    ("bed", """
X..........
X..........
X.XX.......
X.XX.XXXXX.
XXXXXXXXXXX
XXXXXXXXXXX
X.........X
X.........X
"""),
    ("toilet", """
.XXXX......
.X..X......
.X..X......
.X..X......
.XXXXXXXXX.
.X.......X.
..X.....X..
...XXXXX...
....XXX....
...XXXXX...
"""),
    ("shower", """
...XXXX....
..X....X...
..X..XXXXX.
..X.XXXXXXX
..X........
..X..X.X.X.
..X........
..X..X.X.X.
..X........
..X..X.X.X.
.XXX.......
"""),
    ("lamp", """
...XXXXX...
..X.....X..
.X..X.X..X.
.X..X.X..X.
.X...X...X.
..X..X..X..
...X.X.X...
...XXXXX...
...XXXXX...
....XXX....
"""),
    ("wood", """
....XXX....
...X...X...
...X.X.X...
...X...X...
..XXXXXXX..
.X...X...X.
.X.X.X.X.X.
.X...X...X.
..XXX.XXX..
"""),
    ("crate", """
XXXXXXXXXXX
X.X.....X.X
X..X...X..X
X...X.X...X
X....X....X
X...X.X...X
X..X...X..X
X.X.....X.X
XXXXXXXXXXX
"""),
    ("pub", """
.XXXXXX....
XXXXXXXX...
XXXXXXXX...
.X.X.X.XXX.
.X.X.X.X.X.
.X.X.X.X.X.
.X.X.X.XXX.
.X.X.X.X...
.XXXXXXX...
"""),
    ("rest", """
X.X.X...XX.
X.X.X..XXX.
X.X.X..XXX.
X.X.X..XXX.
.XXX...XXX.
..X....XX..
..X.....X..
..X.....X..
..X.....X..
..X.....X..
"""),
    ("vecerka", """
....XXX....
...X...X...
..X.....X..
XXXXXXXXXXX
X..X.X.X..X
X..X.X.X..X
.X.X.X.X.X.
.X.......X.
.XXXXXXXXX.
"""),
    ("stand", """
.....X.....
....XXX....
...X.X.X...
...XX.XX...
...X.X.X...
.X.XX.XX.X.
.XX.X.X.XX.
..XX.X.XX..
...XX.XX...
....XXX....
.....X.....
"""),
    ("wages", """
...XXXXX...
..X.....X..
..XXXXXXX..
..X.....X..
..XXXXXXX..
..X.....X..
..XXXXXXX..
..X.....X..
...XXXXX...
"""),
    ("someone", """
....XXX....
....XXX....
....XXX....
.....X.....
...XXXXX...
..X.XXX.X..
..X.XXX.X..
....XXX....
....X.X....
....X.X....
...XX.XX...
"""),
    ("van", """
XXXXXXX....
XXXXXXX.XX.
XXXXXXX.X.X
XXXXXXX.X.X
XXXXXXXXXXX
XXXXXXXXXXX
.XX.....XX.
.XX.....XX.
"""),
    ("sewer", """
..XXXXXXX..
.X..X.X..X.
X.X.X.X.X.X
X.X.X.X.X.X
X.X.X.X.X.X
X.X.X.X.X.X
.X..X.X..X.
..XXXXXXX..
"""),
    ("frozen", """
.....X.....
..X..X..X..
...X.X.X...
....XXX....
.XXXXXXXXX.
....XXX....
...X.X.X...
..X..X..X..
.....X.....
"""),
    ("litter", """
....X.X....
.....X.....
....XXX....
...XXXXX...
..XXXXXXX..
.XXXXXXXXX.
.XXXXXXXXX.
.XXXXXXXXX.
.XXXXXXXXX.
..XXXXXXX..
"""),
    ("raccoons", """
...X...X...
...X...X...
.X.......X.
.X..XXX..X.
...XXXXX...
..XXXXXXX..
..XXXXXXX..
...XX.XX...
"""),
    ("lost_kid", """
.XX....XXX.
.XX...X...X
..X.......X
XXXX....XX.
X.XX....X..
..XX.......
..XX....X..
.X.X.......
.X.X.......
"""),
    ("noise", """
....X......
...XX...X..
.XXXX.X..X.
.XXXX..X.X.
.XXXX..X.X.
.XXXX..X.X.
.XXXX.X..X.
...XX...X..
....X......
"""),
    ("tree", """
.........X.
..X.....XX.
..XX...XX..
...XX.XX.X.
X...XXX.XX.
XX.XXXXXXX.
.XXXXX.....
..XXX......
.XXX.......
XXX........
"""),
    ("fix", """
.......XX..
......XX...
......XX..X
......XXXXX
.....XXXXX.
....XXX....
...XXX.....
..XXX......
.XXX.......
XXX........
XX.........
"""),
    ("flag", """
.X.........
.XXXXXXXX..
.XXXXXXX...
.XXXXXX....
.XXXXXXX...
.XXXXXXXX..
.X.........
.X.........
.X.........
.X.........
"""),
    ("sun", """
.....X.....
.X...X...X.
..X.....X..
....XXX....
...XXXXX...
XX.XXXXX.XX
...XXXXX...
....XXX....
..X.....X..
.X...X...X.
.....X.....
"""),
    ("wind", """
.....XX....
....X..X...
.......X...
XXXXXXX....
...........
XXXXXXXXXX.
..........X
XXXXX..X..X
.....X..XX.
..X..X.....
...XX......
"""),
    ("fog", """
.XXXXXXX...
...........
...XXXXXXXX
...........
XXXXXXXXX..
...........
..XXXXXXXX.
"""),
    ("drizzle", """
...XXX.....
..X...XX...
.X......X..
X........X.
XXXXXXXXXX.
...........
..X.....X..
...........
.....X.....
"""),
    ("rain", """
...XXX.....
..X...XX...
.X......X..
X........X.
XXXXXXXXXX.
...........
..X..X..X..
.X..X..X...
...........
..X..X..X..
.X..X..X...
"""),
    ("storm", """
...XXX.....
..X...XX...
.X......X..
X........X.
XXXXXXXXXX.
.....XX....
....XX.....
...XXXXX...
.....XX....
....XX.....
....X......
"""),
    ("anomaly", """
...XXXXX...
..XXXXXXX..
.XXX...XXX.
XXX.....XXX
XX.......XX
XX.......XX
XX.......XX
XXX.....XXX
.XXX...XXX.
..XXXXXXX..
...XXXXX...
"""),
    ("camp", """
.....X.....
....XXX....
....XXX....
...XX.XX...
...XX.XX...
..XX...XX..
..XX...XX..
.XX.....XX.
XXXXXXXXXXX
"""),
    ("bus", """
.XXXXXXXXX.
X.........X
X.XX.XX.XXX
X.XX.XX.X.X
X.........X
XXXXXXXXXXX
XXXXXXXXXXX
.XX.....XX.
.XX.....XX.
"""),
    ("town", """
..X........
..X........
.XXX.......
.XXX...X...
.X.X..XXX..
.XXX.XXXXX.
.XXXXXXXXXX
.XXX.X.X.X.
.X.X.XXXXX.
.X.X.XX.XX.
"""),
]


def glyphs():
    out = Image.new("RGBA", (GLYPH * len(GLYPHS), GLYPH), (0, 0, 0, 0))
    for i, (name, art) in enumerate(GLYPHS):
        rows = art.strip("\n").split("\n")
        assert len(rows) <= GLYPH and all(len(r) == GLYPH for r in rows), (name, [len(r) for r in rows])
        top = (GLYPH - len(rows)) // 2
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == "X":
                    # White: the glass's ink is laid over it.
                    out.putpixel((i * GLYPH + x, top + y), (255, 255, 255, 255))
    out.save(os.path.join(GODOT, "assets", "textury", "pda", "glyphs.png"))
    print("glyphs.png", out.size, [g[0] for g in GLYPHS])


if __name__ == "__main__":
    hand()
    stylus()
    icons()
    logo()
    glyphs()
