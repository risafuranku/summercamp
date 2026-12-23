"""The corn stand's things as models (Richard 23. 12.: "make the flat things 3D: the pot, the
crate of corn, the butter, the salt"): what stands on its three counters, worked up close.

They wear the pictures they used to be (tools/artgen/prop_skins.py, camp/skins/). Sizes as
the stations have them (scripts/corn/*_station.gd: design px of their surfaces). Fronts face
Blender -Y (Godot +Z, the cook).
"""
import math

import propkit as K

PI = math.pi


def extend(m):
    m.update({
        "pot_side": K.mat("pot_side", "skins/pot_side.png", (1.35, 1.35, 1.35)),
        "pot_in": K.mat("pot_in", "skins/pot_in.png", (1.1, 1.1, 1.12)),
        "tin": K.mat("tin", "steel_kitchen.png", (1.05, 1.05, 1.05), texel=0.35),
        "iron": K.mat("iron", "skins/cash_steel.png", (0.9, 0.9, 0.95), texel=0.25),
        "flame": K.mat("flame", None, (0.3, 0.55, 1.0), glow=1.6),
        "board_top": K.mat("board_top", "skins/board_top.png"),
        "board_edge": K.mat("board_edge", "skins/board_top.png", (0.62, 0.5, 0.42), texel=0.3),
        "butter": K.mat("butter", "skins/butter.png", (1.08, 1.04, 0.9), texel=0.16),
        "brush_hair": K.mat("brush_hair", "skins/brush_hair.png", texel=0.05),
        "handle": K.mat("handle", "knotty_pine.png", (0.86, 0.72, 0.6), texel=0.3),
        "salt_glass": K.mat("salt_glass", "skins/salt_glass.png", (1.05, 1.05, 1.05)),
        "salt_thread": K.mat("salt_thread", "skins/salt_thread.png"),
        "salt_top": K.mat("salt_top", "skins/salt_top.png"),
        "napkin": K.mat("napkin", "skins/napkin.png", texel=0.16),
        "napkin_edge": K.mat("napkin_edge", "skins/napkin_edge.png", texel=0.12),
        "cash": K.mat("cash", "skins/cash_steel.png", (1.5, 1.55, 1.65), texel=0.25),
        "cash_in": K.mat("cash_in", "skins/cash_steel.png", (0.9, 0.9, 0.95), texel=0.25),
        "gold": K.mat("gold", "skins/coin_gold.png", (1.6, 1.45, 1.1), texel=0.03),
        "silver": K.mat("silver", "skins/coin_silver.png", (1.7, 1.7, 1.7), texel=0.03),
        "note": K.mat("note", "skins/note.png"),
        "crate_wood": K.mat("crate_wood", "planks_grey.png", (1.12, 0.94, 0.7), texel=0.55),
        "crate_dark": K.mat("crate_dark", "planks_grey.png", (0.6, 0.5, 0.38), texel=0.55),
        "zinc": K.mat("zinc", "steel_kitchen.png", (1.02, 1.06, 1.1), texel=0.45),
        "zinc_in": K.mat("zinc_in", "steel_kitchen.png", (0.66, 0.69, 0.72), texel=0.45),
        "barrel": K.mat("barrel", "skins/barrel_side.png"),
        "barrel_flat": K.mat("barrel_flat", None, (0.55, 0.06, 0.05)),
        "white_plastic": K.mat("white_plastic", "enamel_white.png", (0.96, 0.97, 1.0), texel=0.4),
        "limo": K.mat("limo", "skins/bottle_side.png"),
        "water": K.mat("water", "skins/water.png", (1.05, 1.1, 1.08), alpha=0.6),
        "clear": K.mat("clear", None, (0.86, 0.92, 0.95), alpha=0.32),
        "clear_edge": K.mat("clear_edge", None, (0.92, 0.95, 0.96), alpha=0.7),
        "tea": K.mat("tea", None, (0.5, 0.11, 0.03)),
        "limo_red": K.mat("limo_red", None, (0.72, 0.05, 0.05)),
        "silk": K.mat("silk", None, (0.6, 0.33, 0.14)),
        "line": K.mat("line", None, (0.1, 0.42, 0.14)),
        "straw_red": K.mat("straw_red", None, (0.78, 0.1, 0.09)),
    })
    for n in ("raw", "boiled", "mushy", "buttered", "husk", "napkin"):
        m["cob_" + n] = K.mat("cob_" + n, "skins/cob_%s.png" % n)


def _turned(profile, material, fit=True, **kw):
    """A turned shape with its picture once round it and once along it."""
    if fit:
        run = sum(math.dist(profile[i], profile[i + 1]) for i in range(len(profile) - 1))
        obj = K.lathe(profile, (0, 0, 0), material, repeats=1, **kw)
        lay = obj.data.uv_layers.active.data
        texel = material.get("texel", 1.0)
        for d in lay:
            d.uv[1] = d.uv[1] * texel / run
        return obj
    return K.lathe(profile, (0, 0, 0), material, **kw)


# ── the counter ───────────────────────────────────────────────────────────────

def stand_pot(m):
    """The big pot on its gas ring: an iron trivet over a blue flame, two loop handles, a
    rolled rim; the water in it is the station's own (0.168 up, 0.13 round)."""
    parts = [K.rbox((0.31, 0.29, 0.03), (0, 0, 0.018), m["iron"], bevel=0.006, cell=0.08)]
    for x in (-0.12, 0.12):
        for y in (-0.11, 0.11):
            parts.append(K.cyl(0.012, 0.01, (x, y, 0.004), m["black"], 8))
    parts.append(K.cyl(0.016, 0.02, (0.1, -0.15, 0.02), m["black"], 10, rot=(PI * 0.5, 0, 0)))
    parts.append(K.rbox((0.004, 0.006, 0.022), (0.1, -0.161, 0.02), m["white_plastic"], bevel=0.001))
    parts.append(K.lathe([(0.05, 0.033), (0.056, 0.05), (0.05, 0.056)], (0, 0, 0), m["iron"], 14))
    for i in range(14):
        a = math.tau * i / 14
        parts.append(K.cyl(0.007, 0.022, (math.cos(a) * 0.066, math.sin(a) * 0.066, 0.055), m["flame"], 5, radius_top=0.001))
    for i in range(4):
        a = PI * 0.25 + PI * 0.5 * i
        parts.append(K.rbox((0.09, 0.01, 0.028), (math.cos(a) * 0.105, math.sin(a) * 0.105, 0.05), m["black"], rot=(0, 0, a), bevel=0.002))
    z = 0.064
    parts.append(_turned([(0.0, z), (0.126, z), (0.137, z + 0.008), (0.141, z + 0.02)], m["tin"], segments=24))
    parts.append(_turned([(0.141, z + 0.02), (0.1425, z + 0.142)], m["pot_side"], segments=24))
    parts.append(K.lathe([(0.1425, z + 0.142), (0.149, z + 0.145), (0.151, z + 0.151), (0.146, z + 0.156), (0.138, z + 0.152)], (0, 0, 0), m["chrome"], 24))
    parts.append(_turned([(0.138, z + 0.152), (0.135, z + 0.02)], m["pot_in"], segments=24))
    parts.append(K.lathe([(0.135, z + 0.02), (0.0, z + 0.014)], (0, 0, 0), m["pot_in"], 24))
    for s in (-1, 1):
        pts = K.arc((s * 0.143, 0, z + 0.115), 0.034, -90, 90, 8, "xy")
        if s < 0:
            pts = [(s * 0.143 - (p[0] - s * 0.143), p[1], p[2]) for p in pts]
        parts.append(K.wire(pts, 0.0062, m["chrome"], 6))
        for y in (-0.034, 0.034):
            parts.append(K.rbox((0.01, 0.024, 0.03), (s * 0.143, y, z + 0.115), m["tin"], bevel=0.003))
    return parts


def stand_water(m):
    """The water in the pot, boiling: a disc, see-through."""
    import bmesh
    bm = bmesh.new()
    lay = bm.loops.layers.uv.verify()
    r = 0.1365
    vs = [bm.verts.new((math.cos(math.tau * i / 24) * r, math.sin(math.tau * i / 24) * r, 0.0)) for i in range(24)]
    f = bm.faces.new(vs)
    for loop in f.loops:
        loop[lay].uv = (0.5 + loop.vert.co.x / r * 0.48, 0.5 + loop.vert.co.y / r * 0.48)
    return [K._obj("water", bm, (0, 0, 0), m["water"], (0, 0, 0), uv="own")]


def stand_board(m):
    """The chopping board, scored and stained."""
    parts = [K.rbox((0.345, 0.213, 0.024), (0, 0, 0.012), m["board_edge"], bevel=0.005, cell=0.06)]
    parts.append(K.panel((0.337, 0.205), (0, 0, 0.0244), m["board_top"], rot=(-PI * 0.5, 0, 0), cell=0.05))
    return parts


def stand_dish(m):
    """The butter's enamel dish, chipped blue at the rim."""
    e, b = m["enamel"], m["enamel_blue"]
    w, d, h = 0.122, 0.176, 0.046
    parts = [K.rbox((w - 0.012, d - 0.012, 0.008), (0, 0, 0.004), e, bevel=0.003, cell=0.04)]
    for s in (-1, 1):
        parts.append(K.rbox((0.007, d, h), (s * (w * 0.5 - 0.003), 0, h * 0.5), e, rot=(0, s * 0.12, 0), bevel=0.003, cell=0.04))
        parts.append(K.rbox((w, 0.007, h), (0, s * (d * 0.5 - 0.003), h * 0.5), e, rot=(s * -0.12, 0, 0), bevel=0.003, cell=0.04))
        parts.append(K.rbox((0.011, d + 0.014, 0.007), (s * (w * 0.5 + 0.001), 0, h), b, bevel=0.003))
        parts.append(K.rbox((w + 0.014, 0.011, 0.007), (0, s * (d * 0.5 + 0.001), h), b, bevel=0.003))
    return parts


def stand_butter(m):
    """The butter in it: a block with a corner cut off, melting."""
    parts = [K.rbox((0.106, 0.158, 0.014), (0, 0, 0.007), m["butter"], bevel=0.005, cell=0.03)]
    parts.append(K.rbox((0.08, 0.085, 0.03), (-0.006, 0.026, 0.026), m["butter"], rot=(0.03, -0.04, 0.05), bevel=0.007, cell=0.03))
    parts.append(K.rbox((0.05, 0.032, 0.02), (0.014, -0.036, 0.02), m["butter"], rot=(0.1, 0.05, -0.2), bevel=0.006, cell=0.03))
    return parts


def stand_brush(m):
    """The brush, laid down: hair to the back, the handle to the hand."""
    parts = [K.rbox((0.034, 0.034, 0.013), (0, 0.062, 0.0085), m["brush_hair"], bevel=0.003, cell=0.02)]
    parts.append(K.rbox((0.037, 0.022, 0.0145), (0, 0.036, 0.0085), m["chrome"], bevel=0.003))
    parts.append(K.lathe([(0.0, 0.0), (0.006, 0.002), (0.0085, 0.02), (0.0075, 0.06), (0.0105, 0.088), (0.013, 0.108)],
                         (0, 0.026, 0.0088), m["handle"], 8, rot=(PI * 0.5, 0, 0), scale=(1.15, 0.65)))
    # (Its thin end is at the ferrule: turned, the profile runs towards the hand.)
    return parts


def stand_salt(m):
    """The salt: a glass shaker, half of it full, under a holed steel top."""
    parts = [_turned([(0.0, 0.0), (0.024, 0.0), (0.028, 0.004), (0.0285, 0.05), (0.022, 0.06)], m["salt_glass"], segments=12, sharp=60)]
    parts.append(_turned([(0.0215, 0.058), (0.0235, 0.06), (0.0235, 0.08), (0.021, 0.086)], m["salt_thread"], segments=14, sharp=60))
    parts.append(K.lathe([(0.021, 0.086), (0.014, 0.091), (0.0, 0.093)], (0, 0, 0), m["chrome"], 14))
    parts.append(K.panel((0.031, 0.031), (0, 0, 0.0934), m["salt_top"], rot=(-PI * 0.5, 0, 0)))
    return parts


def stand_napkins(m):
    """The napkins in their wire holder, the top ones askew."""
    parts = []
    lay = [(0.0, 0.0, 0.0), (0.002, -0.001, 0.03), (-0.002, 0.002, -0.05), (0.003, 0.001, 0.02), (-0.001, -0.003, 0.09), (0.004, -0.004, -0.14)]
    for i, (x, y, a) in enumerate(lay):
        top = i == len(lay) - 1
        parts.append(K.rbox((0.125, 0.125, 0.0075), (x, y, 0.008 + i * 0.0078), m["napkin"] if top else m["napkin_edge"], rot=(0, 0, a), bevel=0.0025, cell=0.05))
    parts.append(K.rbox((0.126, 0.063, 0.004), (0.006, -0.034, 0.057), m["napkin"], rot=(0.05, 0.02, -0.14), bevel=0.0015, cell=0.05))
    for x in (-0.045, 0.045):
        parts.append(K.wire([(x, -0.072, 0.04), (x, -0.072, 0.003), (x, 0.072, 0.003), (x, 0.072, 0.075), (x * 0.4, 0.072, 0.09)], 0.0028, m["chrome"], 5))
    parts.append(K.wire([(-0.018, 0.072, 0.09), (0.018, 0.072, 0.09)], 0.0028, m["chrome"], 5))
    return parts


def stand_cash(m):
    """The cash box, its lid up: a tray of coins, a couple of notes."""
    c, n = m["cash"], m["cash_in"]
    w, d, h = 0.2, 0.15, 0.07
    parts = [K.rbox((w - 0.008, d - 0.008, 0.02), (0, 0, 0.02), n, bevel=0.002, cell=0.05)]
    for s in (-1, 1):
        parts.append(K.rbox((0.006, d, h), (s * (w * 0.5 - 0.003), 0, h * 0.5), c, bevel=0.0025, cell=0.05))
        parts.append(K.rbox((w, 0.006, h), (0, s * (d * 0.5 - 0.003), h * 0.5), c, bevel=0.0025, cell=0.05))
    for x in (-0.034, 0.034):
        parts.append(K.rbox((0.004, d - 0.012, 0.02), (x, 0, 0.038), c, bevel=0.0015))
    # Coins in the left and the middle, notes in the right.
    heaps = [(-0.066, -0.035, "gold", 3), (-0.066, 0.005, "gold", 2), (-0.058, 0.04, "silver", 3), (0.0, -0.03, "silver", 4), (0.004, 0.012, "gold", 2), (-0.006, 0.045, "silver", 1)]
    for (x, y, k, tall) in heaps:
        for i in range(tall):
            parts.append(K.cyl(0.0125, 0.0035, (x + (i % 2) * 0.0015, y - (i % 3) * 0.001, 0.0325 + i * 0.0038), m[k], 10))
    parts.append(K.panel((0.052, 0.11), (0.066, 0.0, 0.034), m["note"], rot=(-PI * 0.5, 0, 0.05)))
    parts.append(K.panel((0.052, 0.11), (0.064, 0.004, 0.0375), m["note"], rot=(-PI * 0.5, 0.05, -0.09)))
    # The lid, thrown back.
    lid = [K.rbox((w, 0.006, 0.14), (0, 0, 0.07), c, bevel=0.0025, cell=0.05)]
    for s in (-1, 1):
        lid.append(K.rbox((0.006, 0.03, 0.14), (s * (w * 0.5 - 0.003), -0.015, 0.07), c, bevel=0.0025, cell=0.05))
    lid.append(K.rbox((w, 0.03, 0.006), (0, -0.015, 0.137), c, bevel=0.0025, cell=0.05))
    from mathutils import Matrix
    tip = Matrix.Translation((0, d * 0.5 + 0.004, h - 0.004)) @ Matrix.Rotation(-0.26, 4, "X")
    for p in lid:
        p.matrix_world = tip @ p.matrix_world
    parts += lid
    parts.append(K.rbox((0.03, 0.006, 0.03), (0, -d * 0.5 - 0.002, 0.05), m["chrome"], bevel=0.002))
    parts.append(K.rbox((0.006, 0.003, 0.012), (0, -d * 0.5 - 0.0055, 0.048), m["black"], bevel=0.001))
    return parts


def stand_tray(m):
    """The tray for three more cobs (gear)."""
    parts = [K.rbox((0.35, 0.115, 0.005), (0, 0, 0.004), m["tin"], bevel=0.0015, cell=0.05)]
    for s in (-1, 1):
        parts.append(K.rbox((0.005, 0.125, 0.022), (s * 0.177, 0, 0.012), m["tin"], rot=(0, s * 0.3, 0), bevel=0.0015, cell=0.06))
        parts.append(K.rbox((0.36, 0.005, 0.022), (0, s * 0.061, 0.012), m["tin"], rot=(s * -0.3, 0, 0), bevel=0.0015, cell=0.06))
    return parts


# ── the husking ───────────────────────────────────────────────────────────────

def stand_crate(m):
    """The slatted crate the cobs come in (the cobs in it are the station's, as many as the
    stand has); 0.33 across, 0.5 deep."""
    w, d, h = 0.33, 0.5, 0.17
    a, b = m["crate_wood"], m["crate_dark"]
    parts = []
    for i in range(4):
        parts.append(K.rbox((0.074, d - 0.02, 0.01), (-0.12 + i * 0.08, 0, 0.012), b, bevel=0.002, cell=0.08))
    for sx in (-1, 1):
        for sy in (-1, 1):
            parts.append(K.rbox((0.022, 0.022, h - 0.004), (sx * (w * 0.5 - 0.022), sy * (d * 0.5 - 0.022), h * 0.5), b, bevel=0.003, cell=0.06))
    for k, z in enumerate((0.036, 0.1, 0.15)):
        t = 0.05 if k < 2 else 0.034
        lean = 0.0 if k < 2 else 0.02
        for s in (-1, 1):
            parts.append(K.rbox((0.011, d, t), (s * (w * 0.5 - 0.005), 0, z), a, rot=(lean * s, 0, 0), bevel=0.0025, cell=0.07))
            parts.append(K.rbox((w, 0.011, t), (0, s * (d * 0.5 - 0.005), z), a, rot=(0, lean * s, 0), bevel=0.0025, cell=0.07))
    for sx in (-1, 1):
        for sy in (-1, 1):
            for z in (0.036, 0.1, 0.15):
                parts.append(K.cyl(0.0035, 0.003, (sx * (w * 0.5 - 0.022), sy * (d * 0.5 + 0.001), z), m["black"], 6, rot=(PI * 0.5, 0, 0)))
    return parts


def stand_bowl(m):
    """The enamel bowl for the husked ones."""
    e, b = m["enamel"], m["enamel_blue"]
    parts = [K.lathe([(0.0, 0.004), (0.052, 0.004), (0.055, 0.0), (0.06, 0.002), (0.064, 0.012), (0.095, 0.04), (0.112, 0.074)], (0, 0, 0), e, 20, sharp=50)]
    parts.append(K.lathe([(0.112, 0.074), (0.118, 0.076), (0.118, 0.081), (0.11, 0.08)], (0, 0, 0), b, 20, sharp=80))
    parts.append(K.lathe([(0.11, 0.08), (0.092, 0.045), (0.06, 0.018), (0.0, 0.012)], (0, 0, 0), e, 20, sharp=50))
    return parts


def stand_bucket(m):
    """The low zinc tub for the husks, two ears, leaves already in it."""
    parts = [K.lathe([(0.0, 0.0), (0.128, 0.0), (0.132, 0.006), (0.15, 0.098)], (0, 0, 0), m["zinc"], 22, sharp=50)]
    parts.append(K.lathe([(0.15, 0.098), (0.157, 0.1), (0.157, 0.107), (0.147, 0.106)], (0, 0, 0), m["chrome"], 22, sharp=80))
    parts.append(K.lathe([(0.147, 0.106), (0.13, 0.012), (0.0, 0.01)], (0, 0, 0), m["zinc_in"], 22, sharp=50))
    for s in (-1, 1):
        pts = [(s * (0.15 + 0.026 * math.sin(a)), math.cos(a) * 0.036, 0.084) for a in [PI * k / 8 for k in range(9)]]
        parts.append(K.wire(pts, 0.005, m["chrome"], 5))
    return parts


def _leaf(m, length=0.2, wide=0.036, bend=0.05, curl=0.012, material=None):
    """One leaf of the husk, along +Z from its stem, bowed and hollow."""
    import bmesh
    import bpy
    nz, nx = 8, 4
    bm = bmesh.new()
    lay = bm.loops.layers.uv.verify()
    vs = []
    for j in range(nz + 1):
        t = j / nz
        half = wide * 0.5 * (math.sin(PI * min(1.0, 0.18 + t * 0.92)) ** 0.7) * (1.0 - t * 0.35)
        row = []
        for i in range(nx + 1):
            f = i / nx * 2 - 1
            row.append(bm.verts.new((f * half, -math.sin(t * PI * 0.55) * bend + curl * f * f, t * length)))
        vs.append(row)
    for j in range(nz):
        for i in range(nx):
            f = bm.faces.new([vs[j][i], vs[j][i + 1], vs[j + 1][i + 1], vs[j + 1][i]])
            f.smooth = True
            for loop, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                loop[lay].uv = (0.02 + 0.2 * a / nx, 0.05 + 0.9 * b / nz)
    back = bmesh.ops.duplicate(bm, geom=list(bm.faces))
    bmesh.ops.reverse_faces(bm, faces=[g for g in back["geom"] if isinstance(g, bmesh.types.BMFace)])
    return K._obj("leaf", bm, (0, 0, 0), material or m["cob_husk"], (0, 0, 0), uv="own")


def husk_leaf(m):
    """A torn leaf (the peeled one, those lying in the tub)."""
    return [_leaf(m, 0.247, 0.045, 0.035)]


COB = [(0.0, 0.0), (0.017, 0.002), (0.0245, 0.012), (0.0275, 0.035), (0.0285, 0.085), (0.027, 0.13), (0.0225, 0.166), (0.014, 0.189), (0.006, 0.198), (0.0, 0.2)]


def _cob_r(z):
    for (r0, z0), (r1, z1) in zip(COB, COB[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / max(1e-6, z1 - z0)
    return 0.0


def husk_shell(m):
    """A leaf still on its cob: wrapped round a third of it, from the stem to past the tip
    (four of them close it; the station turns them round the cob's axis)."""
    import bmesh
    nz, nx = 9, 6
    bm = bmesh.new()
    lay = bm.loops.layers.uv.verify()
    rows = []
    for j in range(nz + 1):
        t = j / nz
        z = 0.002 + t * 0.216
        half = math.radians(64) * (math.sin(PI * min(1.0, 0.3 + t * 0.72)) ** 0.6) * (1.0 - 0.25 * t)
        r = max(_cob_r(min(z, 0.199)), 0.0065) + 0.0045
        row = []
        for i in range(nx + 1):
            f = i / nx * 2 - 1
            a = f * half
            lift = 0.0022 * abs(f) ** 3
            row.append(bm.verts.new((math.sin(a) * (r + lift), -math.cos(a) * (r + lift), z)))
        rows.append(row)
    for j in range(nz):
        for i in range(nx):
            f = bm.faces.new([rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]])
            f.smooth = True
            for loop, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                loop[lay].uv = (0.03 + 0.44 * a / nx, 0.04 + 0.92 * b / nz)
    back = bmesh.ops.duplicate(bm, geom=list(bm.faces))
    bmesh.ops.reverse_faces(bm, faces=[g for g in back["geom"] if isinstance(g, bmesh.types.BMFace)])
    return [K._obj("shell", bm, (0, 0, 0), m["cob_husk"], (0, 0, 0), uv="own")]


def cob_silk(m):
    """A tuft of the silk at the tip, from its root up."""
    parts = []
    for i in range(6):
        a = math.tau * i / 6 + 0.4
        x, y = math.cos(a), math.sin(a)
        far = 0.007 + 0.004 * (i % 3)
        parts.append(K.wire([(x * 0.0015, y * 0.0015, 0.0), (x * 0.004, y * 0.004, 0.018), (x * far, y * far, 0.036 + 0.005 * (i % 2)), (x * far * 1.7, y * far * 1.7, 0.044 + 0.006 * (i % 3))], 0.0011, m["silk"], 4))
    return parts


def husk_board(m):
    """The husking table's top (gear): a board with a notched rest at each end the cob lies
    in, and the iron pin that holds its stem."""
    parts = [K.rbox((0.42, 0.24, 0.016), (0, 0, 0.008), m["crate_wood"], bevel=0.003, cell=0.07)]
    for x in (-0.105, 0.105):
        for s in (-1, 1):
            parts.append(K.rbox((0.018, 0.05, 0.012), (x, s * 0.034, 0.023), m["crate_dark"], rot=(s * 0.42, 0, 0), bevel=0.002, cell=0.04))
    parts.append(K.rbox((0.012, 0.07, 0.05), (0.168, 0, 0.035), m["iron"], bevel=0.002, cell=0.04))
    parts.append(K.cyl(0.0035, 0.04, (0.146, 0, 0.044), m["chrome"], 6, rot=(0, PI * 0.5, 0)))
    for x in (-0.19, 0.19):
        for y in (-0.1, 0.1):
            parts.append(K.cyl(0.005, 0.003, (x, y, 0.0165), m["black"], 8))
    return parts


def napkin_one(m):
    """One napkin off the stack."""
    return [K.rbox((0.125, 0.125, 0.004), (0, 0, 0.002), m["napkin"], bevel=0.0015, cell=0.05), K.rbox((0.123, 0.062, 0.003), (0.002, -0.03, 0.0052), m["napkin"], rot=(0.02, 0, 0.03), bevel=0.001, cell=0.05)]


# ── the cobs ──────────────────────────────────────────────────────────────────
# Standing on their stem, as their pictures did (business/station_bodies.gd lays them).

def _cob(m, skin, fat=1.0, length=0.2):
    k = length / 0.2
    return [_turned([(r * fat * k, z * k) for (r, z) in COB], m[skin], segments=12, sharp=95)]


def cob_raw(m):
    return _cob(m, "cob_raw")


def cob_boiled(m):
    return _cob(m, "cob_boiled")


def cob_buttered(m):
    return _cob(m, "cob_buttered", 1.04)


def cob_mushy(m):
    return _cob(m, "cob_mushy", 0.97)


def cob_husk(m):
    """A cob in its husk: the leaves closed round it, open a little at the tip, its silk, the
    stub of its stem."""
    p = [(0.0, 0.0), (0.009, 0.0), (0.0095, 0.016), (0.022, 0.026), (0.0305, 0.055), (0.032, 0.1), (0.028, 0.15), (0.018, 0.186), (0.009, 0.2), (0.0, 0.203)]
    parts = [_turned(p, m["cob_husk"], segments=12, sharp=95)]
    from mathutils import Matrix
    for i in range(5):
        a = math.tau * i / 5 + 0.3
        leaf = _leaf(m, 0.165 + 0.012 * (i % 3), 0.04, -0.012 - 0.006 * (i % 2), 0.01)
        leaf.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -0.027, 0.03)) @ Matrix.Rotation(-0.05 - 0.04 * (i % 3), 4, "X")
        parts.append(leaf)
    for i in range(6):
        a = math.tau * i / 6
        parts.append(K.wire([(0, 0, 0.195), (math.cos(a) * 0.006, math.sin(a) * 0.006, 0.212), (math.cos(a) * 0.015, math.sin(a) * 0.015, 0.222)], 0.0016, m["silk"], 4))
    return parts


def cob_napkin(m):
    """The wrapped one: the napkin turned round its foot, a corner sticking up."""
    p = [(0.0, 0.0), (0.02, 0.0), (0.0285, 0.012), (0.032, 0.05), (0.034, 0.105), (0.0335, 0.128)]
    parts = [K.lathe(p, (0, 0, 0), m["napkin"], 10, sharp=60)]
    q = [(0.0, 0.02), (0.027, 0.03), (0.0275, 0.13), (0.0225, 0.176), (0.014, 0.199), (0.006, 0.208), (0.0, 0.21)]
    parts.append(_turned(q, m["cob_boiled"], segments=12, sharp=95))
    from mathutils import Matrix
    for i, (a, h, lean) in enumerate(((0.4, 0.062, -0.05), (2.5, 0.05, 0.08), (4.4, 0.056, 0.02))):
        flap = K.rbox((0.04, 0.0025, h), (0, 0, h * 0.5), m["napkin"], bevel=0.001, cell=0.03)
        flap.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -0.0325, 0.096)) @ Matrix.Rotation(lean, 4, "X") @ Matrix.Rotation(0.4 if i % 2 else -0.35, 4, "Y") @ flap.matrix_world
        parts.append(flap)
    return parts


# ── the drinks ────────────────────────────────────────────────────────────────

def tea_barrel(m):
    """The barrel of iced tea on its block: ribbed red plastic, a white screw lid, two
    handles, the white tap (its spout 0.118 over the table, 0.125 out to the cook)."""
    parts = [K.rbox((0.19, 0.19, 0.1), (0, 0, 0.05), m["crate_wood"], bevel=0.004, cell=0.06)]
    z = 0.1
    parts.append(_turned([(0.0, z), (0.088, z), (0.095, z + 0.008), (0.099, z + 0.02)], m["barrel_flat"], fit=False, segments=20, sharp=50))
    parts.append(_turned([(0.099, z + 0.02), (0.1025, z + 0.1), (0.104, z + 0.19)], m["barrel"], segments=20))
    parts.append(K.lathe([(0.104, z + 0.19), (0.111, z + 0.194), (0.111, z + 0.207), (0.103, z + 0.21)], (0, 0, 0), m["barrel_flat"], 20, sharp=60))
    parts.append(K.lathe([(0.103, z + 0.207), (0.103, z + 0.232), (0.097, z + 0.238), (0.0, z + 0.243)], (0, 0, 0), m["white_plastic"], 20, sharp=50))
    parts.append(K.lathe([(0.0, z + 0.243), (0.03, z + 0.243), (0.03, z + 0.252), (0.0, z + 0.254)], (0, 0, 0), m["white_plastic"], 12, sharp=50))
    for s in (-1, 1):
        parts.append(K.rbox((0.02, 0.05, 0.024), (s * 0.113, 0, z + 0.176), m["barrel_flat"], bevel=0.005))
    # The tap.
    parts.append(K.cyl(0.0165, 0.018, (0, -0.104, z + 0.037), m["white_plastic"], 12, rot=(PI * 0.5, 0, 0)))
    parts.append(K.cyl(0.0095, 0.026, (0, -0.122, z + 0.037), m["white_plastic"], 10, rot=(PI * 0.5, 0, 0)))
    parts.append(K.cyl(0.0085, 0.026, (0, -0.128, z + 0.027), m["white_plastic"], 10))
    parts.append(K.rbox((0.011, 0.02, 0.026), (0, -0.126, z + 0.058), m["straw_red"], bevel=0.003))
    return parts


def limo_bottle(m):
    """The big bottle of raspberry lemonade."""
    parts = [_turned([(0.0, 0.0), (0.036, 0.0), (0.043, 0.01), (0.0435, 0.075), (0.0395, 0.09), (0.0395, 0.105), (0.0435, 0.12), (0.0435, 0.18), (0.034, 0.215), (0.018, 0.236), (0.0145, 0.248)], m["limo"], segments=14, sharp=60)]
    parts.append(K.lathe([(0.0445, 0.124), (0.0448, 0.126), (0.0448, 0.172), (0.0445, 0.174)], (0, 0, 0), m["label"], 14, sharp=60))
    parts.append(K.lathe([(0.0145, 0.246), (0.0165, 0.246), (0.0165, 0.262), (0.0, 0.264)], (0, 0, 0), m["white_plastic"], 12, sharp=40))
    return parts


def cup_plastic(m):
    """A clear plastic cup, the line it is filled to, its rolled rim (the tea in it is the
    station's: cup_tea)."""
    parts = [K.lathe([(0.0, 0.002), (0.025, 0.002), (0.0265, 0.006), (0.0345, 0.095)], (0, 0, 0), m["clear"], 14, sharp=50)]
    parts.append(K.lathe([(0.0345, 0.095), (0.037, 0.096), (0.037, 0.1), (0.034, 0.1)], (0, 0, 0), m["clear_edge"], 14, sharp=80))
    parts.append(K.lathe([(0.0245, 0.0), (0.0262, 0.0), (0.0262, 0.004)], (0, 0, 0), m["clear_edge"], 14, sharp=50))
    parts.append(K.lathe([(0.0342, 0.0855), (0.03445, 0.0875)], (0, 0, 0), m["line"], 14))
    return parts


def cup_tea(m):
    """What is in it when it is full to the brim (the station cuts it to how full it is)."""
    return [K.lathe([(0.0, 0.0), (0.0238, 0.0), (0.0325, 0.09), (0.0, 0.0905)], (0, 0, 0), m["tea"], 14, sharp=50)]


def cup_full(m):
    """The cup with its tea, to the line (handed over)."""
    return cup_plastic(m) + [K.lathe([(0.0, 0.004), (0.0243, 0.004), (0.0325, 0.0865), (0.0, 0.0868)], (0, 0, 0), m["tea"], 14, sharp=50)]


def cup_stack(m):
    """The clean cups, one in another, bottoms up."""
    parts = []
    for i in range(7):
        z = i * 0.011
        parts.append(K.lathe([(0.037, z), (0.037, z + 0.004), (0.0345, z + 0.005), (0.0338, z + 0.011)], (0, 0, 0), m["white_plastic"], 14, sharp=50))
    z = 0.077
    parts.append(K.lathe([(0.0338, z), (0.0262, z + 0.084), (0.0245, z + 0.086), (0.0, z + 0.084)], (0, 0, 0), m["white_plastic"], 14, sharp=50))
    return parts


def _pour(material):
    return [K.lathe([(0.0, 0.0), (0.0026, 0.0), (0.0021, 0.03), (0.0027, 0.06), (0.0034, 0.1), (0.0, 0.1)], (0, 0, 0), material, 8, sharp=80)]


def pour_tea(m):
    """The tea running out of the tap, 0.1 long (the station stretches it to where it falls)."""
    return _pour(m["tea"])


def pour_limo(m):
    """The lemonade running out of its bottle."""
    return _pour(m["limo_red"])


def drip_grate(m):
    """The round grate under the tap."""
    parts = [K.lathe([(0.0, 0.002), (0.05, 0.002), (0.054, 0.0), (0.058, 0.002), (0.058, 0.01), (0.053, 0.01), (0.051, 0.005), (0.0, 0.005)], (0, 0, 0), m["tin"], 20, sharp=50)]
    for i in range(7):
        y = -0.039 + i * 0.013
        half = math.sqrt(max(0.0, 0.051 ** 2 - y * y))
        parts.append(K.rbox((half * 2, 0.0045, 0.003), (0, y, 0.0085), m["chrome"], bevel=0.001))
    return parts


def bag_tray(m):
    """The tray of bags (its back) and the jar of straws (its front)."""
    parts = [K.rbox((0.2, 0.27, 0.006), (0, 0, 0.005), m["tin"], bevel=0.002, cell=0.06)]
    for s in (-1, 1):
        parts.append(K.rbox((0.006, 0.28, 0.024), (s * 0.102, 0, 0.014), m["tin"], rot=(0, s * 0.25, 0), bevel=0.002, cell=0.07))
        parts.append(K.rbox((0.21, 0.006, 0.024), (0, s * 0.137, 0.014), m["tin"], rot=(s * -0.25, 0, 0), bevel=0.002, cell=0.07))
    for i in range(6):
        parts.append(K.rbox((0.11, 0.15, 0.0025), (0.022 + (i % 3) * 0.004, 0.045 - (i % 2) * 0.005, 0.0105 + i * 0.0036), m["clear_edge"], rot=(0.0, 0.02 * (i % 2), 0.05 * (i % 4) - 0.07), bevel=0.0008, cell=0.05))
    return parts


def straw_jar(m):
    """The straws in their tin."""
    parts = [K.lathe([(0.0, 0.002), (0.03, 0.002), (0.0305, 0.0), (0.032, 0.002), (0.032, 0.085), (0.0335, 0.086), (0.03, 0.087), (0.029, 0.01), (0.0, 0.009)], (0, 0, 0), m["tin"], 14, sharp=50)]
    for i in range(9):
        a = math.tau * i / 9 + 0.2
        lean = 0.1 + 0.07 * (i % 3)
        r = 0.012 + 0.004 * (i % 2)
        x, y = math.cos(a) * r, math.sin(a) * r
        tip = (x + math.cos(a) * lean * 0.16, y + math.sin(a) * lean * 0.16, 0.17 + 0.012 * (i % 3))
        parts.append(K.wire([(x, y, 0.012), tip], 0.0034, m["straw_red"] if i % 2 else m["white_plastic"], 6))
    return parts


def limo_bag(m):
    """A clear bag standing open, its mouth crinkled."""
    parts = [K.lathe([(0.0, 0.002), (0.034, 0.002), (0.044, 0.014), (0.046, 0.05), (0.042, 0.1), (0.04, 0.135), (0.045, 0.158)], (0, 0, 0), m["clear"], 12, scale=(1.0, 0.62), sharp=70)]
    parts.append(K.lathe([(0.045, 0.156), (0.0465, 0.16), (0.0445, 0.16)], (0, 0, 0), m["clear_edge"], 12, scale=(1.0, 0.62), sharp=95))
    return parts


def limo_fill(m):
    """The lemonade in it, full."""
    return [K.lathe([(0.0, 0.0), (0.032, 0.0), (0.042, 0.012), (0.044, 0.05), (0.04, 0.1), (0.0385, 0.128), (0.0, 0.13)], (0, 0, 0), m["limo_red"], 12, scale=(1.0, 0.62), sharp=60)]


def limo_tied(m):
    """The bag tied round its straw."""
    parts = [K.lathe([(0.0, 0.002), (0.034, 0.002), (0.044, 0.014), (0.046, 0.05), (0.04, 0.092), (0.02, 0.116), (0.007, 0.124)], (0, 0, 0), m["limo_red"], 12, scale=(1.0, 0.68), sharp=70)]
    parts.append(K.lathe([(0.007, 0.122), (0.0085, 0.125), (0.007, 0.129)], (0, 0, 0), m["straw_red"], 8, sharp=95))
    parts.append(K.lathe([(0.006, 0.128), (0.014, 0.142), (0.024, 0.15)], (0, 0, 0), m["clear_edge"], 8, scale=(1.0, 0.7), sharp=95))
    parts.append(K.wire([(0.0, 0.0, 0.06), (0.004, 0, 0.15), (0.02, 0, 0.185)], 0.0036, m["white_plastic"], 6))
    return parts


PROPS = {
    "stand_pot": stand_pot,
    "stand_water": stand_water,
    "stand_board": stand_board,
    "stand_dish": stand_dish,
    "stand_butter": stand_butter,
    "stand_brush": stand_brush,
    "stand_salt": stand_salt,
    "stand_napkins": stand_napkins,
    "stand_cash": stand_cash,
    "stand_tray": stand_tray,
    "stand_crate": stand_crate,
    "stand_bowl": stand_bowl,
    "stand_bucket": stand_bucket,
    "husk_leaf": husk_leaf,
    "husk_shell": husk_shell,
    "husk_board": husk_board,
    "cob_silk": cob_silk,
    "napkin_one": napkin_one,
    "cob_raw": cob_raw,
    "cob_boiled": cob_boiled,
    "cob_buttered": cob_buttered,
    "cob_mushy": cob_mushy,
    "cob_husk": cob_husk,
    "cob_napkin": cob_napkin,
    "tea_barrel": tea_barrel,
    "limo_bottle": limo_bottle,
    "cup_plastic": cup_plastic,
    "cup_tea": cup_tea,
    "cup_full": cup_full,
    "cup_stack": cup_stack,
    "pour_tea": pour_tea,
    "pour_limo": pour_limo,
    "drip_grate": drip_grate,
    "bag_tray": bag_tray,
    "straw_jar": straw_jar,
    "limo_bag": limo_bag,
    "limo_fill": limo_fill,
    "limo_tied": limo_tied,
}
## Things carried and turned about: no floor in their shade.
LOOSE = {"stand_water", "pour_tea", "pour_limo", "husk_leaf", "husk_shell", "cob_silk", "napkin_one", "cob_raw", "cob_boiled", "cob_buttered", "cob_mushy", "cob_husk", "cob_napkin", "cup_tea", "limo_fill"}
