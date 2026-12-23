"""What stands out in the camp, as models: the corn stand's booth (scripts/building_models.gd
_corn_stand), the propane bottle. Fronts face Blender -Y (Godot +Z, the guests); sizes are the
stand's own (scripts/corn/stand_layout.gd: a counter 2.6 across and 1.3 deep, its top 1.13 up).
"""
import math

import bmesh

import propkit as K
from props_stand import _turned

PI = math.pi
# The awning: how high it is over the middle of the counter, how steep, where it ends.
AWN_H, AWN_MID, AWN_TAN = 2.33, 0.15, 0.2027
AWN_BACK, AWN_FRONT = 0.78, -1.08
STRIPES = 12


def extend(m):
    m.update({
        "booth_front": K.mat("booth_front", "skins/booth_front.png", (1.1, 1.1, 1.1)),
        "booth_wood": K.mat("booth_wood", "planks_grey.png", (0.84, 0.64, 0.44), texel=0.9),
        "booth_dark": K.mat("booth_dark", "planks_grey.png", (0.52, 0.41, 0.31), texel=0.9),
        "booth_top": K.mat("booth_top", "planks_grey.png", (0.98, 0.72, 0.46), texel=0.8),
        "canvas_red": K.mat("canvas_red", "skins/canvas_red.png", (1.08, 1.0, 1.0)),
        "canvas_cream": K.mat("canvas_cream", "skins/canvas_cream.png"),
        "oilcloth": K.mat("oilcloth", "gingham.png", (1.0, 1.0, 1.0), texel=0.42),
        "gas_side": K.mat("gas_side", "skins/gas_side.png", (1.12, 1.12, 1.12)),
        "gas_foot": K.mat("gas_foot", "skins/gas_side.png", (0.82, 0.8, 0.8), texel=0.3),
        "hose": K.mat("hose", None, (0.52, 0.2, 0.08)),
    })


def _bar(a, b, wide, thick, material):
    """A timber from `a` to `b` (both on one upright plane: the same x, or the same y)."""
    d = [b[i] - a[i] for i in range(3)]
    mid = [(a[i] + b[i]) * 0.5 for i in range(3)]
    length = math.sqrt(sum(c * c for c in d))
    if abs(d[0]) < 1e-6:
        return K.rbox((wide, length, thick), mid, material, rot=(math.atan2(d[2], d[1]), 0, 0), bevel=0.004, cell=0.16)
    return K.rbox((length, wide, thick), mid, material, rot=(0, -math.atan2(d[2], d[0]), 0), bevel=0.004, cell=0.16)


def _awn(y):
    """The canvas's height at `y` (Blender's: the guests at the minus side)."""
    return AWN_H + (y + AWN_MID) * AWN_TAN


def booth_counter(m):
    """The counter's body: its painted front framed in timber, boarded sides, open to the
    cook with a shelf in it."""
    w, d = m["booth_wood"], m["booth_dark"]
    parts = [K.panel((2.5, 0.96), (0, -0.642, 0.55), m["booth_front"], cell=0.16)]
    parts.append(K.rbox((2.62, 0.05, 0.12), (0, -0.652, 0.06), d, bevel=0.006, cell=0.16))
    parts.append(K.rbox((2.62, 0.045, 0.075), (0, -0.652, 1.022), w, bevel=0.006, cell=0.16))
    for s in (-1, 1):
        parts.append(K.rbox((0.075, 0.05, 0.88), (s * 1.272, -0.652, 0.55), w, bevel=0.006, cell=0.16))
        for i in range(8):
            y = -0.56 + i * 0.151
            parts.append(K.rbox((0.022, 0.148, 1.0 - 0.012 * (i % 3)), (s * 1.28, y, 0.555 - 0.006 * (i % 3)), w if (i * 7 + s) % 3 else d, bevel=0.004, cell=0.18))
        parts.append(K.rbox((0.03, 1.24, 0.07), (s * 1.3, 0, 1.0), d, bevel=0.005, cell=0.16))
        parts.append(K.rbox((0.03, 1.24, 0.09), (s * 1.3, 0, 0.1), d, bevel=0.005, cell=0.16))
    parts.append(K.rbox((2.5, 1.2, 0.02), (0, 0, 0.09), d, bevel=0.003, cell=0.25))
    for i in range(4):
        parts.append(K.rbox((2.5, 0.144, 0.02), (0, 0.055 + i * 0.148, 0.5), d, bevel=0.004, cell=0.2))
    parts.append(K.rbox((0.022, 1.18, 0.94), (0.06, 0, 0.56), d, bevel=0.004, cell=0.2))
    parts.append(K.rbox((2.54, 0.03, 0.08), (0, 0.615, 1.015), w, bevel=0.005, cell=0.16))
    return parts


def booth_top(m):
    """The counter's boards, worn and oiled (their top 0.07 over the foot)."""
    parts = []
    wide = 1.42 / 9
    cuts = [-0.35, 0.62, -0.8, 0.2, 0.95, -0.5, 0.45, -1.0, 0.1]
    for i in range(9):
        y = -0.71 + wide * (i + 0.5)
        x = cuts[i]
        sag = 0.0012 * ((i * 5) % 3)
        for a, b in ((-1.36, x - 0.001), (x + 0.001, 1.36)):
            parts.append(K.rbox((b - a, wide - 0.0035, 0.044), ((a + b) * 0.5, y, 0.048 - sag), m["booth_top"], bevel=0.0035, cell=0.17))
            for e in (a + 0.03 if a > -1.3 else a + 0.12, b - 0.03 if b < 1.3 else b - 0.12):
                for k in (-0.035, 0.035):
                    parts.append(K.cyl(0.0042, 0.002, (e, y + k, 0.0705 - sag), m["black"], 6))
    for x in (-1.12, 0.0, 1.12):
        parts.append(K.rbox((0.07, 1.3, 0.028), (x, 0, 0.014), m["booth_dark"], bevel=0.003, cell=0.2))
    return parts


def booth_frame(m):
    """The awning's timbers: the front posts, the beams, three rafters, the struts."""
    w, d = m["booth_wood"], m["booth_dark"]
    parts = []
    for s in (-1, 1):
        parts.append(K.rbox((0.07, 0.07, _awn(-0.6) - 0.05), (s * 1.25, -0.6, (_awn(-0.6) - 0.05) * 0.5), w, bevel=0.007, cell=0.16))
        parts.append(_bar((s * 1.25, -0.61, 1.72), (s * 1.25, -0.99, _awn(-0.99) - 0.07), 0.04, 0.045, d))
        parts.append(_bar((s * 1.22, -0.6, 1.84), (s * 0.94, -0.6, _awn(-0.6) - 0.11), 0.04, 0.045, d))
    for x in (-1.25, 0.0, 1.25):
        parts.append(_bar((x, AWN_BACK - 0.02, _awn(AWN_BACK - 0.02) - 0.032), (x, AWN_FRONT + 0.02, _awn(AWN_FRONT + 0.02) - 0.032), 0.045, 0.05, w))
    parts.append(K.rbox((2.58, 0.05, 0.07), (0, -0.6, _awn(-0.6) - 0.092), w, bevel=0.005, cell=0.16))
    parts.append(K.rbox((2.62, 0.035, 0.055), (0, AWN_FRONT + 0.03, _awn(AWN_FRONT) - 0.032), w, bevel=0.005, cell=0.16))
    return parts


def booth_posts(m):
    """The two posts at the cook's back and the beam on them (the eye at the stations does not
    see them: stand_layout.BACK_LAYER)."""
    w = m["booth_wood"]
    parts = [K.rbox((2.58, 0.05, 0.07), (0, 0.6, _awn(0.6) - 0.092), w, bevel=0.005, cell=0.16)]
    for s in (-1, 1):
        parts.append(K.rbox((0.07, 0.07, _awn(0.6) - 0.05), (s * 1.25, 0.6, (_awn(0.6) - 0.05) * 0.5), w, bevel=0.007, cell=0.16))
        parts.append(_bar((s * 1.22, 0.6, 2.02), (s * 0.94, 0.6, _awn(0.6) - 0.11), 0.04, 0.045, m["booth_dark"]))
    return parts


def booth_awning(m):
    """The canvas in broad stripes over the three rafters, sagging between them, its upper and
    its under side."""
    parts = []
    wide = 2.66 / STRIPES
    rows = 9

    def z(x, y, under):
        span = (abs(x) - 0.625) / 0.625
        sag = 0.034 * max(0.0, 1.0 - span * span) * math.sin(PI * min(1.0, max(0.0, (y - AWN_FRONT) / (AWN_BACK - AWN_FRONT))))
        return _awn(y) - sag - (0.006 if under else 0.0)

    for i in range(STRIPES):
        bm = bmesh.new()
        lay = bm.loops.layers.uv.verify()
        x0 = -1.33 + wide * i
        for under in (False, True):
            grid = [[None] * (rows + 1) for _ in range(3)]
            for a in range(3):
                for b in range(rows + 1):
                    x = x0 + wide * a / 2.0
                    y = AWN_FRONT + (AWN_BACK - AWN_FRONT) * b / rows
                    grid[a][b] = bm.verts.new((x, y, z(x, y, under)))
            for a in range(2):
                for b in range(rows):
                    q = [grid[a][b], grid[a + 1][b], grid[a + 1][b + 1], grid[a][b + 1]]
                    uv = [(a / 2.0, b / rows * 5.0), ((a + 1) / 2.0, b / rows * 5.0), ((a + 1) / 2.0, (b + 1) / rows * 5.0), (a / 2.0, (b + 1) / rows * 5.0)]
                    if under:
                        q.reverse()
                        uv.reverse()
                    f = bm.faces.new(q)
                    f.smooth = True
                    for loop, c in zip(f.loops, uv):
                        loop[lay].uv = c
        parts.append(K._obj("stripe", bm, (0, 0, 0), m["canvas_red" if i % 2 == 0 else "canvas_cream"], (0, 0, 0), uv="own"))
    return parts


def booth_table(m):
    """The little table at the counter's end the drinks stand on, under a checked oilcloth
    (its top 0.92 up)."""
    w, d = m["booth_wood"], m["booth_dark"]
    parts = []
    for i in range(4):
        parts.append(K.rbox((0.84, 0.122, 0.028), (0, -0.189 + i * 0.126, 0.896), w, bevel=0.004, cell=0.16))
    for sx in (-1, 1):
        for sy in (-1, 1):
            parts.append(K.rbox((0.05, 0.05, 0.884), (sx * 0.37, sy * 0.2, 0.442), w, bevel=0.005, cell=0.16))
        parts.append(K.rbox((0.025, 0.36, 0.07), (sx * 0.37, 0, 0.25), d, bevel=0.004, cell=0.14))
    parts.append(K.rbox((0.72, 0.025, 0.07), (0, 0.2, 0.25), d, bevel=0.004, cell=0.14))
    for i in range(3):
        parts.append(K.rbox((0.78, 0.115, 0.02), (0, -0.12 + i * 0.12, 0.295), d, bevel=0.004, cell=0.16))
    # The cloth: its top, and the hem hanging round it in soft folds.
    hx, hy, top, drop = 0.436, 0.268, 0.92, 0.135
    parts.append(K.rbox((hx * 2, hy * 2, 0.009), (0, 0, top - 0.0045), m["oilcloth"], bevel=0.003, cell=0.07))
    ring = []
    for (ax, ay), (bx, by), n in (((-hx, -hy), (hx, -hy), 14), ((hx, -hy), (hx, hy), 9), ((hx, hy), (-hx, hy), 14), ((-hx, hy), (-hx, -hy), 9)):
        for i in range(n):
            k = i / n
            ring.append((ax + (bx - ax) * k, ay + (by - ay) * k))
    bm = bmesh.new()
    lay = bm.loops.layers.uv.verify()
    size = len(ring)
    for side in (0, 1):
        rows = []
        for r in range(3):
            f = r / 2.0
            row = []
            for i, (x, y) in enumerate(ring):
                fold = (0.004 + 0.011 * (0.5 + 0.5 * math.sin(i * 1.9))) * f - 0.002 * side
                nx = 0.0 if abs(abs(x) - hx) > 1e-6 else math.copysign(1.0, x)
                ny = 0.0 if abs(abs(y) - hy) > 1e-6 else math.copysign(1.0, y)
                row.append(bm.verts.new((x + nx * fold, y + ny * fold, top - 0.004 - drop * f - 0.008 * f * math.sin(i * 0.7))))
            rows.append(row)
        run = 0.0
        for i in range(size):
            j = (i + 1) % size
            step = math.dist(ring[i], ring[j])
            for r in range(2):
                q = [rows[r + 1][i], rows[r + 1][j], rows[r][j], rows[r][i]]
                uv = [(run / 0.42, 1.0 - (r + 1) * 0.16), ((run + step) / 0.42, 1.0 - (r + 1) * 0.16), ((run + step) / 0.42, 1.0 - r * 0.16), (run / 0.42, 1.0 - r * 0.16)]
                if side:
                    q.reverse()
                    uv.reverse()
                f = bm.faces.new(q)
                f.smooth = True
                for loop, c in zip(f.loops, uv):
                    loop[lay].uv = c
            run += step
    parts.append(K._obj("hem", bm, (0, 0, 0), m["oilcloth"], (0, 0, 0), uv="own"))
    return parts


def gas_bottle(m):
    """The propane bottle under the counter: its painted steel, the collar round the brass
    valve, the red regulator and the start of its hose."""
    parts = [_turned([(0.105, 0.0), (0.108, 0.004), (0.108, 0.05), (0.104, 0.054)], m["gas_foot"], segments=18)]
    parts.append(_turned([(0.112, 0.05), (0.138, 0.075), (0.142, 0.11), (0.142, 0.37), (0.136, 0.405), (0.112, 0.44), (0.07, 0.46), (0.0, 0.466)], m["gas_side"], segments=18, sharp=60))
    # The collar: an open ring on three feet.
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        parts.append(K.wire([(math.cos(a) * 0.075, math.sin(a) * 0.075, 0.45), (math.cos(a) * 0.084, math.sin(a) * 0.084, 0.55)], 0.009, m["gas_foot"], 6))
    parts.append(K.wire([(math.cos(math.tau * i / 14) * 0.085, math.sin(math.tau * i / 14) * 0.085, 0.553) for i in range(15)], 0.009, m["gas_foot"], 6))
    parts.append(K.lathe([(0.0, 0.462), (0.02, 0.462), (0.02, 0.475), (0.012, 0.48), (0.012, 0.505), (0.02, 0.51), (0.02, 0.525), (0.0, 0.527)], (0, 0, 0), m["brass"], 10, sharp=50))
    parts.append(K.cyl(0.016, 0.05, (0, -0.03, 0.493), m["straw_red"], 10, rot=(PI * 0.5, 0, 0)))
    parts.append(K.wire([(0, -0.05, 0.493), (0.0, -0.1, 0.5), (0.03, -0.145, 0.47), (0.075, -0.155, 0.36), (0.1, -0.16, 0.2), (0.12, -0.165, 0.02)], 0.0065, m["hose"], 7))
    return parts


PROPS = {
    "booth_counter": booth_counter,
    "booth_top": booth_top,
    "booth_frame": booth_frame,
    "booth_posts": booth_posts,
    "booth_awning": booth_awning,
    "booth_table": booth_table,
    "gas_bottle": gas_bottle,
}
# (Nothing closes these off from below: they hang, or stand on something else.)
LOOSE = {"booth_top", "booth_awning"}
