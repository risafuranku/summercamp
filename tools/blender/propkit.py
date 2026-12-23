"""Low-poly prop kit for the camp interiors, run inside Blender (headless is fine).

Build-engine look: every face is textured with the camp's 128 px palette textures at a
constant texel density (UVs projected from world space per face, like Build's wall
alignment), nearest filtering, no specular. Each prop is built from simple parts, joined
into one mesh with its origin on the floor at the centre of its footprint, the front
facing Blender -Y (Godot +Z, towards the viewer), and exported as one .glb.

    blender --background --factory-startup --python tools/blender/build_props.py

Units: metres. Z up in Blender (Y up in Godot).
"""
import json
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "godot", "assets", "textury", "camp")
OUT = os.path.join(ROOT, "godot", "assets", "models", "interior")

_materials = {}
_manifest = {}

# The pictures of boards laid side by side: which way the wood runs on them ("v" up and down,
# "h" across) and where each board begins (px of 128). A part made of them is cut from them as
# a joiner would: along the grain, a slat out of one board (a slat with the picture simply
# projected on it had the boards running across it, a leopard's skin on every lath).
BOARDS = {
    "planks_grey.png": ("v", [9, 19, 30, 42, 53, 63, 74, 84, 95, 107, 118]),
    "knotty_pine.png": ("v", [6, 13, 21, 28, 35, 42, 49, 56, 63, 71, 78, 85, 92, 99, 106, 113, 121]),
    "hut_planks.png": ("v", [10, 21, 31, 42, 53, 63, 74, 85, 95, 106, 117, 127]),
    "planks_red.png": ("h", [8, 17, 27, 36, 45, 54, 63, 72, 81, 91, 100, 109, 118, 127]),
}
# How many of a board's pixels go to a metre across it.
BOARD_PX = 110.0


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()


def mat(name, tex=None, tint=(1, 1, 1), texel=1.0, alpha=1.0, glow=0.0):
    """A material: `tex` = camp texture file name (or None for flat `tint`), `texel` =
    metres one texture repeat covers on the model, `alpha` < 1 seen through (a plastic cup),
    `glow` shining by itself (a flame, a lit dial)."""
    key = (name, tex, tuple(tint), texel)
    if key in _materials:
        return _materials[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 1.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.0
    path = os.path.join(TEX, tex) if tex else None
    if path and os.path.exists(path):
        img = bpy.data.images.load(path, check_existing=True)
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Closest"
        if tuple(tint) != (1, 1, 1):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            nt.links.new(node.outputs["Color"], mix.inputs["A"])
            mix.inputs["B"].default_value = (*tint, 1.0)
            nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    m["texel"] = texel
    if tex in BOARDS:
        m["boards"] = tex
    _materials[key] = m
    _manifest[m.name] = {"tex": tex or "", "tint": [round(c, 3) for c in tint]}
    if alpha < 1.0:
        _manifest[m.name]["alpha"] = alpha
    if glow > 0.0:
        _manifest[m.name]["glow"] = glow
    return m


def _uv_world(obj, texel):
    """Per-face planar UVs from world coordinates: u, v in texture repeats."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    mw = obj.matrix_world
    for f in bm.faces:
        n = (mw.to_3x3() @ f.normal).normalized()
        ax = max(range(3), key=lambda i: abs(n[i]))
        for loop in f.loops:
            co = mw @ loop.vert.co
            if ax == 2:      # floor / top: x, y
                u, v = co.x, co.y
            elif ax == 1:    # front / back: x, z
                u, v = co.x * (1 if n[1] < 0 else -1), co.z
            else:            # sides: y, z
                u, v = co.y * (-1 if n[0] < 0 else 1), co.z
            loop[uv].uv = (u / texel, v / texel)
    bm.to_mesh(me)
    bm.free()


def _uv_boards(obj, material):
    """A wooden part's own UVs: the grain along its longest side, whole boards across it."""
    way, lines = BOARDS[material["boards"]]
    texel = material.get("texel", 1.0)
    me = obj.data
    xs = [[v.co[i] for v in me.vertices] for i in range(3)]
    lo = [min(x) for x in xs]
    size = [max(x) - min(x) for x in xs]
    long_ax = max(range(3), key=lambda i: size[i])
    pick = int(abs(obj.location.x * 7919.0 + obj.location.y * 5231.0 + obj.location.z * 3571.0 + size[0] * 977.0) * 10.0)
    gap = (lines[-1] - lines[0]) / (len(lines) - 1)
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        ax = max(range(3), key=lambda i: abs(f.normal[i]))
        rest = [i for i in range(3) if i != ax]
        along = long_ax if long_ax in rest else rest[0]
        across = rest[0] if rest[1] == along else rest[1]
        wide = max(size[across], 1e-4)
        n = min(len(lines) - 1, max(1, round(wide * BOARD_PX / gap)))
        k = (pick + ax) % (len(lines) - n)
        a, b = lines[k], lines[k + n]
        if ax == long_ax:
            # The sawn end: a crop out of the board's middle.
            a, b = a + (b - a) * 0.25, b - (b - a) * 0.25
        for loop in f.loops:
            t = (loop.vert.co[across] - lo[across]) / wide
            u = (a + 0.35 + (b - a - 0.7) * t) / 128.0
            v = (loop.vert.co[along] - lo[along]) / texel + (pick % 13) / 13.0
            loop[uv].uv = (u, v) if way == "v" else (v, 1.0 - u)
    bm.to_mesh(me)
    bm.free()


def _finish(obj, material, rot=(0, 0, 0)):
    obj.rotation_euler = rot
    bpy.context.view_layer.update()
    obj.data.materials.append(material)
    if "boards" in material:
        _uv_boards(obj, material)
    else:
        _uv_world(obj, material.get("texel", 1.0))
    return obj


def box(size, loc, material, rot=(0, 0, 0), name="part"):
    """An axis box `size` (x, y, z) centred on `loc`."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    return _finish(obj, material, rot)


def cyl(radius, depth, loc, material, segments=10, rot=(0, 0, 0), radius_top=None, name="part", cap=True):
    """A cylinder standing on Z (`depth` tall) centred on `loc`; `radius_top` tapers it."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segments,
                          radius1=radius, radius2=radius if radius_top is None else radius_top, depth=depth)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    return _finish(obj, material, rot)


def tube(radius, depth, wall, loc, material, segments=12, radius_top=None, bottom=True, name="part"):
    """An open-topped vessel (bucket, bowl, pot): outer wall, inner wall, rim, floor."""
    rt = radius if radius_top is None else radius_top
    parts = [cyl(radius, depth, loc, material, segments, radius_top=rt, cap=False, name=name)]
    inner = cyl(radius - wall, depth - wall, (loc[0], loc[1], loc[2] + wall * 0.5), material, segments,
                radius_top=rt - wall, cap=False, name=name)
    # Flip the inner wall to face inwards.
    bm = bmesh.new()
    bm.from_mesh(inner.data)
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(inner.data)
    bm.free()
    parts.append(inner)
    me = bpy.data.meshes.new(name + "_rim")
    bm = bmesh.new()
    z = depth * 0.5
    outer = [bm.verts.new((math.cos(a) * rt, math.sin(a) * rt, z)) for a in [i * math.tau / segments for i in range(segments)]]
    innerv = [bm.verts.new((math.cos(a) * (rt - wall), math.sin(a) * (rt - wall), z)) for a in [i * math.tau / segments for i in range(segments)]]
    for i in range(segments):
        j = (i + 1) % segments
        bm.faces.new((outer[i], outer[j], innerv[j], innerv[i]))
    bm.to_mesh(me)
    bm.free()
    rim = bpy.data.objects.new(name + "_rim", me)
    bpy.context.collection.objects.link(rim)
    rim.location = loc
    parts.append(_finish(rim, material))
    if bottom:
        parts.append(cyl(radius - wall, 0.004, (loc[0], loc[1], loc[2] - depth * 0.5 + wall + 0.002), material, segments, name=name))
    return parts


# ── finer shapes (23. 12.: rooms and stations whose things are worked up close) ──

def _obj(name, bm, loc, material, rot, uv="world"):
    """`bm` made into a part at `loc`: its UVs from the world ("world"), or its own."""
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    if uv == "world":
        return _finish(obj, material, rot)
    obj.rotation_euler = rot
    bpy.context.view_layer.update()
    obj.data.materials.append(material)
    return obj


def _cells(length, cell):
    return max(1, int(math.ceil(length / cell - 0.001)))


def rbox(size, loc, material, rot=(0, 0, 0), bevel=0.008, cell=0.2, name="part"):
    """A box with its edges taken off (they catch the light) and its faces cut into cells no
    longer than `cell`, so the shading baked into its corners (bake) has somewhere to lie."""
    h = [size[0] * 0.5, size[1] * 0.5, size[2] * 0.5]
    b = min(bevel, min(h) * 0.9)
    n = [_cells(2.0 * (h[i] - b), cell) for i in range(3)]
    bm = bmesh.new()

    def face(pts, want):
        vs = [bm.verts.new(p) for p in pts]
        f = bm.faces.new(vs)
        f.normal_update()
        if f.normal.dot(Vector(want)) < 0.0:
            f.normal_flip()

    for a in range(3):
        u, v = [i for i in range(3) if i != a]
        for s in (-1, 1):
            want = [0, 0, 0]
            want[a] = s
            for i in range(n[u]):
                for j in range(n[v]):
                    pts = []
                    for (di, dj) in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        p = [0, 0, 0]
                        p[a] = s * h[a]
                        p[u] = -(h[u] - b) + 2.0 * (h[u] - b) * (i + di) / n[u]
                        p[v] = -(h[v] - b) + 2.0 * (h[v] - b) * (j + dj) / n[v]
                        pts.append(p)
                    face(pts, want)
    # The twelve edges taken off, then the eight corners.
    for c in range(3):
        a, e = [i for i in range(3) if i != c]
        for sa in (-1, 1):
            for se in (-1, 1):
                want = [0, 0, 0]
                want[a], want[e] = sa, se
                for i in range(n[c]):
                    z0 = -(h[c] - b) + 2.0 * (h[c] - b) * i / n[c]
                    z1 = -(h[c] - b) + 2.0 * (h[c] - b) * (i + 1) / n[c]
                    pts = []
                    for (on_a, z) in ((True, z0), (True, z1), (False, z1), (False, z0)):
                        p = [0, 0, 0]
                        p[a] = sa * (h[a] if on_a else h[a] - b)
                        p[e] = se * (h[e] - b if on_a else h[e])
                        p[c] = z
                        pts.append(p)
                    face(pts, want)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                face([(sx * h[0], sy * (h[1] - b), sz * (h[2] - b)), (sx * (h[0] - b), sy * h[1], sz * (h[2] - b)),
                      (sx * (h[0] - b), sy * (h[1] - b), sz * h[2])], (sx, sy, sz))
    return _obj(name, bm, loc, material, rot)


def lathe(profile, loc, material, segments=16, rot=(0, 0, 0), sharp=40.0, scale=(1, 1), name="part", repeats=None):
    """A thing turned round its upright: `profile` [(radius, height)...] from its foot up its
    outside (and down its inside, for a vessel), smooth but for corners sharper than `sharp`
    degrees; `scale` squeezes it across (x, y); the texture goes round it whole times."""
    texel = material.get("texel", 1.0)
    r_max = max(p[0] for p in profile)
    if repeats is None:
        repeats = max(1, round(math.tau * r_max / texel))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()

    def ring(p):
        if p[0] < 1e-5:
            return [bm.verts.new((0, 0, p[1]))]
        return [bm.verts.new((math.cos(i * math.tau / segments) * p[0] * scale[0],
                              math.sin(i * math.tau / segments) * p[0] * scale[1], p[1])) for i in range(segments)]

    end = None
    run = 0.0
    last_dir = None
    for k in range(len(profile) - 1):
        p, q = profile[k], profile[k + 1]
        d = Vector((q[0] - p[0], q[1] - p[1]))
        length = d.length
        if length < 1e-6:
            continue
        smooth = end is not None and last_dir is not None and math.degrees(d.angle(last_dir)) <= sharp
        a = end if smooth else ring(p)
        b = ring(q)
        for i in range(segments):
            j = (i + 1) % segments
            u0, u1 = i / segments * repeats, (i + 1) / segments * repeats
            v0, v1 = run / texel, (run + length) / texel
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                vs, uvs = [a[0], b[j], b[i]], [((u0 + u1) * 0.5, v0), (u1, v1), (u0, v1)]
            elif len(b) == 1:
                vs, uvs = [a[i], a[j], b[0]], [(u0, v0), (u1, v0), ((u0 + u1) * 0.5, v1)]
            else:
                vs, uvs = [a[i], a[j], b[j], b[i]], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
            f = bm.faces.new(vs)
            f.smooth = True
            for loop, c in zip(f.loops, uvs):
                loop[uv].uv = c
        end = b
        last_dir = d
        run += length
    return _obj(name, bm, loc, material, rot, uv="own")


def wire(points, radius, material, segments=6, closed=False, name="part", flat=1.0):
    """A round bar bent along `points` (a handle, a cable, a tap's spout); `flat` < 1 presses
    it into a strap."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    texel = material.get("texel", 1.0)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    rings = []
    up = None
    run = 0.0
    runs = []
    for i in range(n):
        if closed:
            t = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        else:
            t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        if up is None:
            up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        side = t.cross(up).normalized()
        up = side.cross(t).normalized()
        rings.append([bm.verts.new(pts[i] + side * math.cos(a) * radius + up * math.sin(a) * radius * flat)
                      for a in [k * math.tau / segments for k in range(segments)]])
        runs.append(run)
        if i + 1 < n:
            run += (pts[i + 1] - pts[i]).length
    for i in range(n if closed else n - 1):
        a, b = rings[i], rings[(i + 1) % n]
        v0 = runs[i] / texel
        v1 = (runs[i + 1] if i + 1 < n else run + (pts[0] - pts[-1]).length) / texel
        for k in range(segments):
            j = (k + 1) % segments
            f = bm.faces.new([a[k], a[j], b[j], b[k]])
            f.smooth = True
            for loop, c in zip(f.loops, [(k / segments, v0), ((k + 1) / segments, v0), ((k + 1) / segments, v1), (k / segments, v1)]):
                loop[uv].uv = c
    if not closed:
        for r, back in ((rings[0], False), (rings[-1], True)):
            cap = [bm.verts.new(v.co) for v in (r if back else reversed(r))]
            f = bm.faces.new(cap)
            for loop in f.loops:
                loop[uv].uv = (0.5, 0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, (0, 0, 0), material, (0, 0, 0), uv="own")


def arc(centre, radius, a0, a1, n, plane="xz", squash=1.0):
    """Points of an arc (degrees) for `wire`, in the plane named."""
    out = []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        u, v = math.cos(a) * radius, math.sin(a) * radius * squash
        d = {"xz": (u, 0, v), "yz": (0, u, v), "xy": (u, v, 0)}[plane]
        out.append((centre[0] + d[0], centre[1] + d[1], centre[2] + d[2]))
    return out


def panel(size, loc, material, rot=(0, 0, 0), cell=0.12, uv=(0, 0, 1, 1), bow=0.0, name="part"):
    """A picture once across a sheet `size` (across, up), its face to -Y before `rot`: a
    monitor's front, a dial, a label. `uv` a part of the picture (u0, v0, u1, v1; v up);
    `bow` bulges it out in the middle (a picture tube)."""
    nx, nz = _cells(size[0], cell), _cells(size[1], cell)
    if bow:
        nx, nz = max(nx, 5), max(nz, 5)
    bm = bmesh.new()
    lay = bm.loops.layers.uv.verify()

    def at(i, j):
        fx, fz = i / nx, j / nz
        y = -bow * (1.0 - (2 * fx - 1) ** 2) * (1.0 - (2 * fz - 1) ** 2)
        return ((fx - 0.5) * size[0], y, (fz - 0.5) * size[1])

    vs = [[bm.verts.new(at(i, j)) for j in range(nz + 1)] for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz):
            f = bm.faces.new([vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]])
            f.smooth = bow != 0.0
            for loop, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                loop[lay].uv = (uv[0] + (uv[2] - uv[0]) * a / nx, uv[1] + (uv[3] - uv[1]) * b / nz)
    return _obj(name, bm, loc, material, rot, uv="own")


def move(parts, by=(0, 0, 0), turn=0.0):
    """`parts` turned `turn` degrees about the upright and moved `by` (one piece of a set)."""
    m = Matrix.Translation(Vector(by)) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    for p in parts:
        p.matrix_world = m @ p.matrix_world
    bpy.context.view_layer.update()
    return parts


def _dirs(n):
    """`n` directions over the half-sphere round +Z, more of them near its top."""
    out = []
    for i in range(n):
        r = math.sqrt((i + 0.5) / n)
        a = i * 2.399963
        out.append(Vector((r * math.cos(a), r * math.sin(a), math.sqrt(max(0.0, 1.0 - r * r)))))
    return out


def bake(obj, floor=True, strength=0.8, reach=None, rays=48):
    """The shade in a thing's own corners and at its foot, into its vertex colours (the
    rooms' lamps throw no shadows, so everything in them floated): how much of the half-sphere
    over each corner of each face the thing itself (and the floor) closes off, near things
    more. Read by the retro shader (interior_kit: vertex_color_use_as_albedo)."""
    from mathutils.bvhtree import BVHTree
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    tree = BVHTree.FromBMesh(bm)
    dim = max(obj.dimensions)
    if reach is None:
        reach = min(0.45, max(0.04, dim * 0.35))
    z0 = min(v.co.z for v in bm.verts)
    lay = bm.loops.layers.float_color.get("Col") or bm.loops.layers.float_color.new("Col")
    dirs = _dirs(rays)
    seen = {}
    for f in bm.faces:
        n = f.normal
        q = n.to_track_quat("Z", "Y")
        mid = f.calc_center_median()
        ways = [q @ d for d in dirs]
        for loop in f.loops:
            co = loop.vert.co
            key = (round(co.x, 4), round(co.y, 4), round(co.z, 4), round(n.x, 2), round(n.y, 2), round(n.z, 2))
            if key not in seen:
                step = mid - co
                off = min(0.006, step.length * 0.25)
                o = co + (step.normalized() * off if step.length > 1e-6 else step) + n * 0.0012
                shut = 0.0
                for w in ways:
                    d = reach
                    hit = tree.ray_cast(o, w, reach)
                    if hit[0] is not None:
                        d = hit[3]
                    if floor and w.z < -1e-4:
                        d = min(d, max(0.0, (o.z - z0) / -w.z))
                    if d < reach:
                        shut += 1.0 - d / reach
                seen[key] = max(0.22, 1.0 - strength * 1.25 * shut / len(ways))
            a = seen[key]
            loop[lay] = (a, a, a, 1.0)
    bm.to_mesh(me)
    bm.free()
    # (The exporter keeps the one marked for rendering, and none is by itself.)
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    return obj


def join(name, parts):
    """Join `parts` into one object called `name`, origin at the floor centre."""
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    # Origin: centre of the footprint at the lowest point.
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    pivot = Vector(((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, min(zs)))
    obj.data.transform(Matrix.Translation(-pivot))
    obj.location = (0, 0, 0)
    return obj


def export(obj, file_name):
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    path = os.path.join(OUT, file_name)
    # No images in the .glb: Godot puts the shared camp textures back by material name
    # (materials.json, scripts/interior_kit.gd), so there is one copy of every texture.
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_image_format="NONE",
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_active_vertex_color_when_no_material=True)
    return path


def write_manifest():
    """materials.json next to the .glb files: material name -> {tex, tint}. Merged with
    what is there: a run for a few props must not drop materials only others create."""
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "materials.json")
    merged = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            merged = json.load(f)
    merged.update(_manifest)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(dict(sorted(merged.items())), f, indent=1)
