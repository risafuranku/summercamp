extends RefCounted

## The things at the stations as models (Richard 23. 12.: „udělej z placatých předmětů 3D
## předměty… zvedni to stejně jako ten sud s čajem, ten taky není placatej“). A station goes on
## handling a thing as its sprite (station3d.gd: put, held in the hand, hopped, thrown, sent to
## the other wardens by its picture's key); a picture listed here has a model of the Blender kit
## (tools/blender/props_stand.py) for its body: the sprite itself is not drawn, the body hangs
## on it, as big as the picture was asked to be. What just stands there is a model from the
## start (station3d.model).

const KIT := preload("res://scripts/interior_kit.gd")
const ROOT := "res://assets/textury/"
const BODY := "Body"
## A cut thing's levels: how finely it is cut (a cup filling, the butter going on).
const CUTS := 40

## Picture -> the model that stands for it.
##   prop   its model; its foot is the model's origin, its height the model's +Y
##   long   the metres of the model the picture's longer side stands for
##   part   what is shown while the sprite shows a share of its picture (a region: a cup
##          filling), cut to that share; the prop itself when not named
##   flat   the picture is of the thing from above: its top is turned the picture's way
const OF := {
	"corn/cob_raw.png": {"prop": "cob_raw", "long": 0.2},
	"corn/cob_boiled.png": {"prop": "cob_boiled", "long": 0.2},
	"corn/cob_mushy.png": {"prop": "cob_mushy", "long": 0.2},
	"corn/cob_buttered.png": {"prop": "cob_buttered", "long": 0.2},
	"corn/cob_husk.png": {"prop": "cob_husk", "long": 0.215},
	"corn/cob_napkin.png": {"prop": "cob_napkin", "long": 0.21},
	"corn/husk_leaf.png": {"prop": "husk_leaf", "long": 0.247},
	"corn/husk_shell.png": {"prop": "husk_shell", "long": 0.2},
	"corn/silk.png": {"prop": "cob_silk", "long": 0.055},
	"corn/prop_napkins.png": {"prop": "napkin_one", "long": 0.13, "flat": true},
	"corn/cup_empty.png": {"prop": "cup_plastic", "long": 0.1},
	"corn/cup_tea.png": {"prop": "cup_full", "part": "cup_tea", "long": 0.1},
	"corn/bag_empty.png": {"prop": "limo_bag", "long": 0.16},
	"corn/bag_limo.png": {"prop": "limo_tied", "part": "limo_fill", "long": 0.184},
}

## "prop|from|to" -> the mesh cut so; prop -> its surfaces' arrays, read once.
static var _cut: Dictionary = {}
static var _arrays: Dictionary = {}


## The body of a station's sprite (null: it is a picture).
static func of(s) -> Node3D:
	return (s as Node).get_node_or_null(BODY) as Node3D if s is Sprite3D and is_instance_valid(s) else null


## `s` shows the picture `path`, its longer side `metres`: its body put on it, swapped or taken
## off as the picture asks.
static func dress(s: Sprite3D, path: String, metres: float) -> void:
	var d: Dictionary = OF.get(path.trim_prefix(ROOT), {})
	var was := of(s)
	if d.is_empty():
		if was != null:
			s.remove_child(was)
			was.queue_free()
			s.layers = 1
		return
	if was != null and str(was.get_meta("prop")) != str(d["prop"]):
		s.remove_child(was)
		was.queue_free()
		was = null
	if was == null:
		was = Node3D.new()
		was.name = BODY
		was.set_meta("prop", d["prop"])
		s.add_child(was)
		_show(was, str(d["prop"]))
		s.layers = 0
	was.scale = Vector3.ONE * (metres / float(d["long"]))
	was.rotation.x = PI * 0.5 if bool(d.get("flat", false)) else 0.0
	was.set_meta("metres", metres)
	follow(s)


## The body where the sprite has its picture (its `offset`) and cut to the share of it the
## sprite shows (its region): call it when either changed.
static func follow(s: Sprite3D) -> void:
	var body := of(s)
	if body == null:
		return
	var d := _entry(str(body.get_meta("prop")))
	var lift := s.offset.y * s.pixel_size
	if bool(d.get("flat", false)):
		body.position = Vector3(0, lift, 0)
		return
	var metres := float(body.get_meta("metres"))
	if not s.region_enabled or s.texture == null:
		body.position = Vector3(0, lift - metres * 0.5, 0)
		if str(body.get_meta("shown", "")) != str(d["prop"]):
			_show(body, str(d["prop"]))
		return
	var h := float(s.texture.get_height())
	var from := roundi((1.0 - s.region_rect.end.y / h) * CUTS)
	var to := maxi(from + 1, roundi((1.0 - s.region_rect.position.y / h) * CUTS))
	body.position = Vector3(0, lift - metres * float(from + to) * 0.5 / CUTS, 0)
	var part := str(d.get("part", d["prop"]))
	var key := "%s|%d|%d" % [part, from, to]
	if str(body.get_meta("shown", "")) == key:
		return
	if not str(body.get_meta("shown", "")).begins_with(part + "|"):
		_show(body, part)
	var mi := _mesh_of(body)
	var mesh := cut(part, float(from) / CUTS, float(to) / CUTS)
	if mi != null and mesh != null:
		mi.mesh = mesh
	body.set_meta("shown", key)
	body.remove_meta("box")


static func _entry(prop: String) -> Dictionary:
	for p in OF:
		if str(OF[p]["prop"]) == prop:
			return OF[p]
	return {"prop": prop}


static func _show(body: Node3D, prop: String) -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	KIT.prop(body, prop, Vector3.ZERO, 0.0, 1.0, false)
	body.set_meta("shown", prop)
	body.remove_meta("box")


static func _mesh_of(n: Node) -> MeshInstance3D:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		return c as MeshInstance3D
	return null


## The models of the listed pictures loaded, and those that are cut read, before the first of
## them is asked for in play.
static func prewarm() -> void:
	if not _arrays.is_empty():
		return
	for p in OF:
		for key in ["prop", "part"]:
			if (OF[p] as Dictionary).has(key):
				_surfaces(str(OF[p][key]))


## A prop's mesh as its surfaces' arrays ([] when it has none: headless).
static func _surfaces(prop: String) -> Array:
	if _arrays.has(prop):
		return _arrays[prop]
	var holder := Node3D.new()
	KIT.prop(holder, prop, Vector3.ZERO, 0.0, 1.0, false)
	var mi := _mesh_of(holder)
	var out: Array = []
	if mi != null and mi.mesh != null:
		for i in mi.mesh.get_surface_count():
			out.append({"arrays": mi.mesh.surface_get_arrays(i), "mat": mi.mesh.surface_get_material(i)})
	_arrays[prop] = out
	holder.free()
	return out


## A prop's mesh from the share `a` to the share `b` of its height, closed at the top (what is
## poured has a surface). Made once a level.
static func cut(prop: String, a: float, b: float) -> ArrayMesh:
	var key := "%s|%.3f|%.3f" % [prop, a, b]
	if _cut.has(key):
		return _cut[key]
	var surfaces := _surfaces(prop)
	var lo := INF
	var hi := -INF
	for sf in surfaces:
		var at0 = (sf["arrays"] as Array)[Mesh.ARRAY_VERTEX] if not (sf["arrays"] as Array).is_empty() else null
		if at0 is PackedVector3Array:
			for v in at0:
				lo = minf(lo, v.y)
				hi = maxf(hi, v.y)
	if lo == INF:
		return null
	var y0 := lerpf(lo, hi, a)
	var y1 := lerpf(lo, hi, b)
	var out := ArrayMesh.new()
	for sf in surfaces:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var arr: Array = sf["arrays"]
		var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nor = arr[Mesh.ARRAY_NORMAL]
		var uv = arr[Mesh.ARRAY_TEX_UV]
		var col = arr[Mesh.ARRAY_COLOR]
		var idx = arr[Mesh.ARRAY_INDEX]
		var by_index: bool = idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty()
		var count: int = (idx as PackedInt32Array).size() if by_index else at.size()
		var brim: Array = []
		for t in range(0, count - 2, 3):
			var poly: Array = []
			for k in 3:
				var i: int = (idx as PackedInt32Array)[t + k] if by_index else t + k
				poly.append([at[i], (nor as PackedVector3Array)[i] if nor is PackedVector3Array else Vector3.UP,
					(uv as PackedVector2Array)[i] if uv is PackedVector2Array else Vector2.ZERO,
					(col as PackedColorArray)[i] if col is PackedColorArray and not (col as PackedColorArray).is_empty() else Color.WHITE])
			poly = _clip(_clip(poly, y0, true, []), y1, false, brim)
			for k in range(1, poly.size() - 1):
				for v in [poly[0], poly[k], poly[k + 1]]:
					_vertex(st, v)
		_lid(st, brim, y1)
		st.commit(out)
		var n := out.get_surface_count()
		if n > 0:
			out.surface_set_material(n - 1, sf["mat"])
	_cut[key] = out
	return out


static func _vertex(st: SurfaceTool, v: Array) -> void:
	st.set_normal(v[1])
	st.set_uv(v[2])
	st.set_color(v[3])
	st.add_vertex(v[0])


## A polygon's part over (or under) the height `y`; the points it was cut at go into `edge`.
static func _clip(poly: Array, y: float, over: bool, edge: Array) -> Array:
	var out: Array = []
	for i in poly.size():
		var a: Array = poly[i]
		var b: Array = poly[(i + 1) % poly.size()]
		var ya: float = (a[0] as Vector3).y - y
		var yb: float = (b[0] as Vector3).y - y
		if not over:
			ya = -ya
			yb = -yb
		if ya >= 0.0:
			out.append(a)
		if (ya > 0.0 and yb < 0.0) or (ya < 0.0 and yb > 0.0):
			var k := ya / (ya - yb)
			var mid := [(a[0] as Vector3).lerp(b[0], k), (a[1] as Vector3).lerp(b[1], k), (a[2] as Vector2).lerp(b[2], k), (a[3] as Color).lerp(b[3], k)]
			out.append(mid)
			edge.append(mid)
	return out


## What was cut across closed with a flat lid (the things cut are round).
static func _lid(st: SurfaceTool, brim: Array, y: float) -> void:
	if brim.size() < 3:
		return
	var centre := Vector3.ZERO
	for v in brim:
		centre += v[0]
	centre /= float(brim.size())
	centre.y = y
	brim.sort_custom(func(a: Array, b: Array) -> bool:
		return atan2((a[0] as Vector3).z - centre.z, (a[0] as Vector3).x - centre.x) < atan2((b[0] as Vector3).z - centre.z, (b[0] as Vector3).x - centre.x))
	var mid := [centre, Vector3.UP, brim[0][2], Color.WHITE]
	for i in brim.size():
		var a: Array = (brim[i] as Array).duplicate()
		var b: Array = (brim[(i + 1) % brim.size()] as Array).duplicate()
		a[1] = Vector3.UP
		b[1] = Vector3.UP
		for v in [mid, a, b]:
			_vertex(st, v)
