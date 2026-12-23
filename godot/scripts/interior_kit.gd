extends RefCounted

## The interiors' building kit: Build-engine rooms and the Blender props.
##
## Surfaces: every wall, floor and ceiling is a camp texture (assets/textury/camp, 128 px
## on the game palette) mapped in world space at a fixed texel density, nearest filter,
## no specular: like Build's sector walls, a texture flows across a room without seams
## or stretching whatever the size of the box.
##
## Props: low-poly models built by tools/blender/build_props.py, exported without
## images. Their materials are put back here by name from materials.json, so every prop
## shares the same few textures and filtering as the rooms.
##
##   var K = INTERIOR_KIT
##   K.room(root, Vector3(3, 2.6, 3), "parquet", "knotty_pine", "ceiling_board")
##   K.prop(root, "bed_wood", Vector3(-1.0, 0, -0.5), 90.0)

const TEX := "res://assets/textury/camp/"
const MODELS := "res://assets/models/interior/"

static var _surfaces: Dictionary = {}
static var _prop_mats: Dictionary = {}
static var _manifest: Dictionary = {}
static var _scenes: Dictionary = {}


## A world-mapped surface: `tex` = camp texture name (no extension), `metres` = how much
## one texture repeat covers, `tint` multiplies it.
static func surface(tex: String, metres: float = 1.0, tint: Color = Color(1, 1, 1)) -> StandardMaterial3D:
	var key := "%s|%.3f|%s" % [tex, metres, tint.to_html()]
	if _surfaces.has(key):
		return _surfaces[key]
	var m := _base(tint)
	var path := TEX + tex + ".png"
	if not ResourceLoader.exists(path):
		path = "res://assets/textury/pipes/" + tex + ".png"
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 8.0
	m.uv1_scale = Vector3.ONE / maxf(0.05, metres)
	_surfaces[key] = m
	return m


static func _base(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	return m


## A box of `size` at `pos` (centre) in `parent`, with material `mat`.
static func slab(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, name: String = "Slab") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## A closed room `size` (width x, height y, depth z) with its floor at y = 0 centred on
## the origin of `parent`. `wall` may be one texture or an Array of four (back, front,
## left, right). Returns {floor, ceiling, back, front, left, right}.
static func room(parent: Node3D, size: Vector3, floor_tex: String, wall, ceiling_tex: String,
		wall_metres: float = 1.2, floor_metres: float = 1.0, y0: float = 0.0) -> Dictionary:
	var w := size.x
	var h := size.y
	var d := size.z
	var walls: Array = wall if wall is Array else [wall, wall, wall, wall]
	var t := 0.1
	var out := {}
	out["floor"] = slab(parent, Vector3(w, t, d), Vector3(0, -t * 0.5, 0), surface(floor_tex, floor_metres), "Floor")
	out["ceiling"] = slab(parent, Vector3(w, t, d), Vector3(0, h + t * 0.5, 0), surface(ceiling_tex, 1.0), "Ceiling")
	out["back"] = slab(parent, Vector3(w, h, t), Vector3(0, h * 0.5, -d * 0.5 - t * 0.5), surface(str(walls[0]), wall_metres), "WallBack")
	out["front"] = slab(parent, Vector3(w, h, t), Vector3(0, h * 0.5, d * 0.5 + t * 0.5), surface(str(walls[1]), wall_metres), "WallFront")
	out["left"] = slab(parent, Vector3(t, h, d), Vector3(-w * 0.5 - t * 0.5, h * 0.5, 0), surface(str(walls[2]), wall_metres), "WallLeft")
	out["right"] = slab(parent, Vector3(t, h, d), Vector3(w * 0.5 + t * 0.5, h * 0.5, 0), surface(str(walls[3]), wall_metres), "WallRight")
	if y0 != 0.0:
		for key in out.keys():
			(out[key] as Node3D).position.y += y0
	return out


## Wood skirting along the four walls of a `size` room with its floor at `y0`.
static func skirting(parent: Node3D, size: Vector3, tex: String = "planks_dark", y0: float = 0.0) -> void:
	var m := surface(tex, 0.6)
	var w := size.x
	var d := size.z
	slab(parent, Vector3(w, 0.1, 0.03), Vector3(0, y0 + 0.05, -d * 0.5 + 0.015), m, "Skirting")
	slab(parent, Vector3(w, 0.1, 0.03), Vector3(0, y0 + 0.05, d * 0.5 - 0.015), m, "Skirting")
	slab(parent, Vector3(0.03, 0.1, d), Vector3(-w * 0.5 + 0.015, y0 + 0.05, 0), m, "Skirting")
	slab(parent, Vector3(0.03, 0.1, d), Vector3(w * 0.5 - 0.015, y0 + 0.05, 0), m, "Skirting")


## A wall painted the Czech institutional way (oil_wall: green dado, red line, whitewash):
## one texture repeat is exactly the wall's height, so the line runs at mid height.
static func oil_wall_metres(height: float) -> float:
	return height


## A picture on a wall: camp texture `tex` (a panel: poster, painting, view) on a quad of
## `size` metres at `pos`, facing +Z turned `yaw_deg` (90 = faces +X, -90 = faces -X).
static func picture(parent: Node3D, tex: String, size: Vector2, pos: Vector3, yaw_deg: float = 0.0, name: String = "Picture") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := _base(Color(1, 1, 1))
	var path := TEX + tex + ".png"
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	parent.add_child(mi)
	return mi


## A Build sprite with see-through edges (camp texture `tex`, keyed): a quad of `size`
## metres, its bottom edge at `pos`, facing +Z turned `yaw_deg`; `billboard` turns it to
## face you about Y (things standing on the floor), else it is flat on its wall.
static func cutout(parent: Node3D, tex: String, size: Vector2, pos: Vector3, yaw_deg: float = 0.0, billboard := false, name: String = "Cutout") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var q := QuadMesh.new()
	q.size = size
	q.center_offset = Vector3(0, size.y * 0.5, 0)
	mi.mesh = q
	var m := _base(Color(1, 1, 1))
	var path := TEX + tex + ".png"
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.billboard_keep_scale = true
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	parent.add_child(mi)
	return mi


## What hangs, floats or is held: nothing it stands on, so no shade under it (contact()).
const NO_SHADE := ["mirror_frame", "wall_lamp", "coat_hooks", "wall_shelf", "key_board", "curtain_heavy", "rowboat", "rowboat_oar", "slop_lid"]


## Instance a Blender prop at `pos` in `parent`, turned `yaw_deg` about Y, with its shade on
## what it stands on (`shade` false: it is held, or its shade is not its own).
static func prop(parent: Node3D, prop_name: String, pos: Vector3, yaw_deg: float = 0.0, scale: float = 1.0, shade := true) -> Node3D:
	var scn: PackedScene = _scenes.get(prop_name)
	if scn == null:
		var path := MODELS + prop_name + ".glb"
		if not ResourceLoader.exists(path):
			push_warning("interior_kit: no prop %s" % prop_name)
			return null
		scn = load(path)
		_scenes[prop_name] = scn
	var n: Node3D = scn.instantiate()
	n.name = prop_name.to_pascal_case()
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	if scale != 1.0:
		n.scale = Vector3.ONE * scale
	_skin(n)
	if shade and not prop_name in NO_SHADE:
		var foot := box_of(n)
		if foot.size.x > 0.02 and foot.size.z > 0.02:
			contact(n, Vector2(foot.size.x, foot.size.z), foot.get_center() * Vector3(1, 0, 1), clampf(foot.size.y * 0.35, 0.012, 0.11))
	parent.add_child(n)
	return n


## The soft shade under a prop shown (it stands) or not (it is lifted, tipped).
static func shade_of(n: Node3D, on: bool) -> void:
	for c in n.get_children():
		if c.has_meta("shade"):
			(c as Node3D).visible = on


## The box round a thing's meshes, in its own space (kept with it: they do not change).
static func box_of(n: Node3D) -> AABB:
	if n.has_meta("box"):
		return n.get_meta("box")
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or mi.has_meta("shade"):
			continue
		var at := Transform3D.IDENTITY
		var up: Node = mi
		while up != null and up != n:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		var b := at * mi.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	n.set_meta("box", out)
	return out


static var _shades: Dictionary = {}
static var _shade_mat: StandardMaterial3D


## The soft shade under a thing standing on something: dark under the whole of its foot
## (`size`), gone `soft` metres past it. Nothing in the rooms casts a shadow of its own, and
## without it everything hung in the air.
static func contact(parent: Node3D, size: Vector2, at: Vector3, soft := 0.05, dark := 0.62) -> MeshInstance3D:
	var key := "%d|%d|%d|%d" % [roundi(size.x * 200.0), roundi(size.y * 200.0), roundi(soft * 500.0), roundi(dark * 50.0)]
	if not _shades.has(key):
		_shades[key] = _shade_mesh(size, soft, dark)
	if _shade_mat == null:
		_shade_mat = _base(Color(1, 1, 1))
		_shade_mat.vertex_color_use_as_albedo = true
		_shade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Shade"
	mi.mesh = _shades[key]
	mi.material_override = _shade_mat
	mi.position = at + Vector3(0, 0.003, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("shade", true)
	# (Over a table top the retro look pulls to the eye.)
	mi.set_meta("retro_pull", 0.011)
	parent.add_child(mi)
	return mi


## A rounded rectangle lying flat, its darkness in its vertices: `dark` inside, none outside.
static func _shade_mesh(size: Vector2, soft: float, dark: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size * 0.5
	var inset := minf(soft * 0.6, minf(half.x, half.y) * 0.7)
	var ring := func(grow: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		var r := maxf(0.0, inset + grow)
		for c in 4:
			var corner := Vector2(half.x - inset, half.y - inset) * Vector2([1, -1, -1, 1][c], [1, 1, -1, -1][c])
			for k in 4:
				var a := PI * 0.5 * (float(c) + float(k) / 3.0)
				out.append(Vector3(corner.x + cos(a) * r, 0.0, corner.y + sin(a) * r))
		return out
	var rings: Array = [ring.call(-inset * 0.5), ring.call(soft * 0.35), ring.call(soft)]
	var alpha := [dark, dark * 0.42, 0.0]
	var tri := func(a: Vector3, ca: float, b: Vector3, cb: float, c: Vector3, cc: float) -> void:
		for v in [[a, ca], [b, cb], [c, cc]]:
			st.set_color(Color(0, 0, 0, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var inner: PackedVector3Array = rings[0]
	var n := inner.size()
	for i in n:
		tri.call(Vector3.ZERO, dark, inner[i], dark, inner[(i + 1) % n], dark)
	for k in 2:
		var p: PackedVector3Array = rings[k]
		var q: PackedVector3Array = rings[k + 1]
		for i in n:
			var j := (i + 1) % n
			tri.call(p[i], alpha[k], q[i], alpha[k + 1], q[j], alpha[k + 1])
			tri.call(p[i], alpha[k], q[j], alpha[k + 1], p[j], alpha[k])
	return st.commit()


## Put the shared camp materials on a prop's surfaces (by the material names Blender gave).
static func _skin(n: Node) -> void:
	if _manifest.is_empty():
		var f := FileAccess.open(MODELS + "materials.json", FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			_manifest = parsed if parsed is Dictionary else {}
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i)
			var mat_name := src.resource_name if src != null else ""
			(mi as MeshInstance3D).set_surface_override_material(i, _prop_material(mat_name))


static func _prop_material(mat_name: String) -> StandardMaterial3D:
	if _prop_mats.has(mat_name):
		return _prop_mats[mat_name]
	var entry: Dictionary = _manifest.get(mat_name, {})
	var tint_a: Array = entry.get("tint", [1, 1, 1])
	var m := _base(Color(float(tint_a[0]), float(tint_a[1]), float(tint_a[2])))
	var tex := str(entry.get("tex", ""))
	if tex != "" and ResourceLoader.exists(TEX + tex):
		m.albedo_texture = load(TEX + tex)
	# (The shade baked into its corners: propkit.bake.)
	m.vertex_color_use_as_albedo = true
	if entry.has("alpha"):
		m.albedo_color.a = float(entry["alpha"])
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if mat_name in ["bulb", "glow"] or entry.has("glow"):
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = float(entry.get("glow", 1.5))
	_prop_mats[mat_name] = m
	return m


const SIGN_FONT: FontFile = preload("res://assets/fonts/jersey10.fnt")


# ── shared by the rooms and their buildings in the camp (one plan) ─────────────

## An enamel plate with its words on a wall at `pos` (its face toward +Z): "enamel", the
## yellow "danger" or a grey "plate".
static func wall_sign(parent: Node3D, text: String, pos: Vector3, font_size: int, style: String = "enamel") -> Node3D:
	var root := Node3D.new()
	root.name = "Sign"
	root.position = pos
	parent.add_child(root)
	# Lettered in the game's own pixels (Label3D's default is a smooth modern face).
	var font: Font = SIGN_FONT
	var px := float(font_size) * 0.005 / 11.0
	var lines := str(TranslationServer.translate(text)).split("\n")
	var wide := 0.0
	for line in lines:
		wide = maxf(wide, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x)
	var size := Vector2(wide * px + 0.14, lines.size() * font.get_height(10) * px + 0.08)
	var plate := Color(0.92, 0.9, 0.82)
	var ink := Color(0.12, 0.12, 0.16)
	var rim := Color(0.16, 0.2, 0.36)
	if style == "danger":
		plate = Color(0.95, 0.8, 0.2)
		ink = Color(0.6, 0.06, 0.04)
		rim = Color(0.1, 0.08, 0.06)
	elif style == "plate":
		plate = Color(0.62, 0.64, 0.66)
		ink = Color(0.06, 0.06, 0.06)
		rim = Color(0.3, 0.3, 0.32)
	slab(root, Vector3(size.x + 0.05, size.y + 0.05, 0.015), Vector3(0, 0, -0.012), _flat(rim), "SignRim")
	slab(root, Vector3(size.x, size.y, 0.02), Vector3(0, 0, -0.004), _flat(plate), "SignPlate")
	var label := Label3D.new()
	label.text = text
	label.font = font
	label.font_size = 10
	label.pixel_size = px
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.outline_size = 0
	label.modulate = ink
	label.position = Vector3(0, 0, 0.008)
	label.shaded = true
	root.add_child(label)
	return root


## The shade belongs to its lamp even after Godot renames the other
## pendants or the retro renderer wraps their materials.
class PubLamp extends OmniLight3D:
	var glass: StandardMaterial3D

	func set_glow(energy: float, level := 1.0) -> void:
		energy *= level
		if not is_equal_approx(light_energy, energy):
			light_energy = energy
		var strength := 0.7 * level if energy > 0.0 else 0.0
		if not is_equal_approx(glass.emission_energy_multiplier, strength):
			glass.emission_energy_multiplier = strength


## A pub's lamp hung over `at` from the ceiling at 2.85: its chain, the shade glowing, its
## light (returned).
static func pub_lamp(parent: Node3D, at: Vector3) -> PubLamp:
	slab(parent, Vector3(0.015, 2.85 - at.y, 0.015), Vector3(at.x, (2.85 + at.y) * 0.5, at.z), surface("galvanized", 0.3, Color(0.3, 0.3, 0.3)), "LampChain")
	var shade := cutout(parent, "pub_lamp", Vector2(0.24, 0.42), at - Vector3(0, 0.42, 0), 0.0, true, "PubLamp")
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := shade.material_override as StandardMaterial3D
	m.emission_enabled = true
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = m.albedo_texture
	m.emission = Color(1.0, 0.8, 0.5)
	m.emission_energy_multiplier = 0.7
	var l := PubLamp.new()
	l.glass = m
	l.name = "PubLampLight"
	l.light_color = Color(1.0, 0.76, 0.45)
	l.light_energy = 0.55
	l.omni_range = 2.8
	l.position = at - Vector3(0, 0.45, 0)
	parent.add_child(l)
	return l


static func _flat(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.9
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


## The pieces of a wall round its openings: [[a0, a1, y0, y1]] across (from its middle,
## -half..half) and up (0..h), round `holes` given the same way.
static func wall_pieces(half: float, h: float, holes: Array) -> Array:
	var cuts: Array = [-half, half]
	for hl in holes:
		cuts.append(clampf(float(hl[0]), -half, half))
		cuts.append(clampf(float(hl[1]), -half, half))
	cuts.sort()
	var out: Array = []
	for i in cuts.size() - 1:
		var a0: float = cuts[i]
		var a1: float = cuts[i + 1]
		if a1 - a0 < 0.002:
			continue
		var mid := (a0 + a1) * 0.5
		var lo := 0.0
		var spans: Array = []
		for hl in holes:
			if mid > float(hl[0]) and mid < float(hl[1]):
				spans.append([float(hl[2]), float(hl[3])])
		spans.sort_custom(func(p, q) -> bool: return float(p[0]) < float(q[0]))
		for sp in spans:
			if float(sp[0]) - lo > 0.002:
				out.append([a0, a1, lo, float(sp[0])])
			lo = maxf(lo, float(sp[1]))
		if h - lo > 0.002:
			out.append([a0, a1, lo, h])
	return out


## A wall `room()` made (a slab along X: the back and the front; along Z: the sides) cut
## round `holes` ([[a0, a1, y0, y1]]: across in the room's own X or Z, up from the wall's
## foot): the slab gives way to its pieces.
static func cut_wall(wall: MeshInstance3D, holes: Array) -> void:
	var s: Vector3 = (wall.mesh as BoxMesh).size
	var along_x := s.x >= s.z
	var half := (s.x if along_x else s.z) * 0.5
	var foot := wall.position - Vector3(0, s.y * 0.5, 0)
	var parent := wall.get_parent()
	for p in wall_pieces(half, s.y, holes):
		var mid := (float(p[0]) + float(p[1])) * 0.5
		var y := (float(p[2]) + float(p[3])) * 0.5
		var size := Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), s.z) if along_x else Vector3(s.x, float(p[3]) - float(p[2]), float(p[1]) - float(p[0]))
		var at := foot + (Vector3(mid, y, 0) if along_x else Vector3(0, y, mid))
		slab(parent, size, at, wall.material_override, String(wall.name))
	parent.remove_child(wall)
	wall.free()


## A wall as cut_wall takes it with an arched opening `a0`..`a1` across: upright from its foot
## to `spring`, then a half-ellipse up to its crown at `top` (a doorway, an arch between two
## rooms); other `holes` as cut_wall's. The two corners over the arch are filled with the wall's
## own material in `segments` slices a side (both faces and the soffit), smooth to the eye.
static func cut_arch(wall: MeshInstance3D, a0: float, a1: float, spring: float, top: float, holes: Array = [], segments := 20) -> void:
	var s: Vector3 = (wall.mesh as BoxMesh).size
	var along_x := s.x >= s.z
	var t := (s.z if along_x else s.x) * 0.5
	var foot := wall.position - Vector3(0, s.y * 0.5, 0)
	var parent := wall.get_parent()
	var mat := wall.material_override
	var n := String(wall.name)
	cut_wall(wall, holes + [[a0, a1, 0.0, top]])
	# Across, up, through: the parent's frame.
	var at := func(u: float, y: float, w: float) -> Vector3:
		return foot + (Vector3(u, y, w) if along_x else Vector3(w, y, u))
	var thru := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var mid := (a0 + a1) * 0.5
	var hw := (a1 - a0) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for i in segments:
			var k0 := PI * 0.5 * float(i) / float(segments)
			var k1 := PI * 0.5 * float(i + 1) / float(segments)
			var p0 := Vector2(mid + side * hw * cos(k0), spring + (top - spring) * sin(k0))
			var p1 := Vector2(mid + side * hw * cos(k1), spring + (top - spring) * sin(k1))
			for w in [-t, t]:
				_quad(st, at.call(p0.x, p0.y, w), at.call(p1.x, p1.y, w), at.call(p1.x, top, w), at.call(p0.x, top, w), thru * signf(w))
			# The soffit: the arch's underside, facing down into the opening.
			var edge: Vector3 = at.call(p1.x, p1.y, 0.0) - at.call(p0.x, p0.y, 0.0)
			var face := edge.cross(thru).normalized()
			if face.y > 0.0:
				face = -face
			_quad(st, at.call(p0.x, p0.y, -t), at.call(p1.x, p1.y, -t), at.call(p1.x, p1.y, t), at.call(p0.x, p0.y, t), face)
	var mi := MeshInstance3D.new()
	mi.name = n + "Arch"
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)


## Two triangles a-b-c-d facing `normal` (wound for it, whatever order the corners come in).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	for tri in [[a, b, c], [a, c, d]]:
		var p: Vector3 = tri[0]
		var q: Vector3 = tri[1]
		var r: Vector3 = tri[2]
		if (q - p).cross(r - p).length_squared() < 1e-12:
			continue
		# (Godot's front faces are wound clockwise seen from the front.)
		if (q - p).cross(r - p).dot(normal) > 0.0:
			var x := q
			q = r
			r = x
		for v in [p, q, r]:
			st.set_normal(normal)
			st.add_vertex(v)


## A room built again in its building (one plan) opened at its windows: [{wall ("front",
## "back", "left", "right"), at (the glass's middle, room space), size}]: its walls cut
## round them, the painted views and net curtains in them gone (the camp is behind the
## glass; inside, the windows' own curtains are drawn: window_portal.gd).
static func open_windows(parent: Node3D, windows: Array) -> void:
	var holes := {"front": [], "back": [], "left": [], "right": []}
	for wd in windows:
		var at: Vector3 = wd["at"]
		var size: Vector2 = wd["size"]
		var w := str(wd["wall"])
		var across := at.x if w == "front" or w == "back" else at.z
		(holes[w] as Array).append([across - size.x * 0.5, across + size.x * 0.5, at.y - size.y * 0.5, at.y + size.y * 0.5])
	var walls := {"WallFront": "front", "WallBack": "back", "WallLeft": "left", "WallRight": "right"}
	for n in parent.get_children():
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		var wn := String(mi.name)
		if walls.has(wn):
			if not (holes[walls[wn]] as Array).is_empty():
				cut_wall(mi, holes[walls[wn]])
			continue
		var pm := mi.material_override as StandardMaterial3D
		var tex := str(pm.albedo_texture.resource_path) if pm != null and pm.albedo_texture != null else ""
		if tex.ends_with("window_view.png") and mi.mesh is QuadMesh:
			# Where the room's windows are, in the order the service interior makes them
			# (its curtains' state by index): the room's curtains hung there (room_lights.gd).
			var views: Array = parent.get_meta("window_views", [])
			views.append({"at": mi.position, "into": mi.transform.basis.z, "size": (mi.mesh as QuadMesh).size})
			parent.set_meta("window_views", views)
		if tex.ends_with("window_view.png") or tex.ends_with("window_curtain.png"):
			parent.remove_child(mi)
			mi.free()


## What only the room inside wants, out of a room built again in its building in the camp:
## the click boxes (the looks, the stations), the rain on the glass.
static func strip_for_outside(root: Node) -> void:
	for n in root.find_children("*", "CollisionObject3D", true, false):
		if is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.free()
	for n in root.find_children("*", "Node", true, false):
		if is_instance_valid(n) and n.has_method("add_window"):
			n.get_parent().remove_child(n)
			n.free()
