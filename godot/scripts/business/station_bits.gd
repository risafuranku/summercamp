extends MultiMeshInstance3D

## The small things that fly off the work at a station: drops off a wet cob, a splash in the
## pot, grains of salt, flecks of butter, silk and shreds of leaf, foam, crumbs. Squares a
## pixel or two of the station's own across, lit like everything on the counter, thrown up
## and pulled down, gone on the surface after a while. One for every business
## (business/station3d.gd `burst`, which sends them to the other wardens too).

const MOST := 96
## kind -> n how many, cols, up / out (m/s: how hard), g (m/s2), size (m), life (s), stay (s
## on the surface).
const KINDS := {
	"splash": {"n": 14, "cols": ["c8dde0", "93b4bd", "e9f3f0"], "up": 0.95, "out": 0.34, "g": 4.4, "size": 0.0075, "stay": 0.05},
	"drip": {"n": 1, "cols": ["c8dde0", "93b4bd"], "up": 0.0, "out": 0.02, "g": 3.6, "size": 0.0065, "stay": 0.35},
	"silk": {"n": 6, "cols": ["e6d6a2", "c9a878", "d8b9a0"], "up": 0.5, "out": 0.3, "g": 1.7, "size": 0.0065, "stay": 0.7},
	"leaf": {"n": 7, "cols": ["7d9440", "a3a857", "5c7330"], "up": 0.6, "out": 0.36, "g": 2.4, "size": 0.0085, "stay": 0.5},
	"salt": {"n": 9, "cols": ["f4f1e6", "ffffff", "d9d6cc"], "up": -0.25, "out": 0.12, "g": 3.4, "size": 0.005, "stay": 0.9},
	"butter": {"n": 3, "cols": ["f3cd62", "e0ab3a", "fbe49a"], "up": 0.42, "out": 0.24, "g": 3.6, "size": 0.0065, "stay": 0.6},
	"tea": {"n": 3, "cols": ["b5401f", "d86a34", "8c2a16"], "up": 0.4, "out": 0.16, "g": 4.2, "size": 0.006, "stay": 0.3},
	"limo": {"n": 3, "cols": ["c2202c", "e4525a", "8f1420"], "up": 0.4, "out": 0.16, "g": 4.2, "size": 0.006, "stay": 0.3},
	"beer": {"n": 4, "cols": ["d9972a", "f0c668", "fff4d4"], "up": 0.5, "out": 0.2, "g": 4.2, "size": 0.0065, "stay": 0.3},
	"foam": {"n": 6, "cols": ["fff8e6", "efe3c8"], "up": 0.4, "out": 0.24, "g": 2.6, "size": 0.008, "stay": 0.6},
	"suds": {"n": 6, "cols": ["f2f6f4", "c9d8da", "a9bfc6"], "up": 0.5, "out": 0.28, "g": 2.2, "size": 0.0075, "stay": 0.5},
	"crumb": {"n": 6, "cols": ["c98d3e", "e3b367", "9a6326"], "up": 0.5, "out": 0.3, "g": 3.8, "size": 0.0065, "stay": 0.8},
	"flour": {"n": 8, "cols": ["f3eee0", "ddd5c2"], "up": 0.45, "out": 0.3, "g": 1.4, "size": 0.0065, "stay": 0.7},
	"fat": {"n": 5, "cols": ["f2d27a", "d99b3a"], "up": 0.9, "out": 0.3, "g": 4.6, "size": 0.0055, "stay": 0.25},
	"egg": {"n": 5, "cols": ["e8b93a", "f6d873", "c9922f"], "up": 0.45, "out": 0.2, "g": 4.0, "size": 0.0065, "stay": 0.4},
	"goulash": {"n": 5, "cols": ["6b2016", "8c3420", "4a130e"], "up": 0.5, "out": 0.2, "g": 4.4, "size": 0.0075, "stay": 0.35},
	"soup": {"n": 5, "cols": ["c9922f", "e3b75c", "9a6326"], "up": 0.5, "out": 0.2, "g": 4.4, "size": 0.0065, "stay": 0.35},
	"peel": {"n": 6, "cols": ["8a5a2c", "5e3a1c", "c79a55", "dfc68c"], "up": 0.7, "out": 0.4, "g": 3.6, "size": 0.0085, "stay": 0.6},
	"chip": {"n": 7, "cols": ["ecd38a", "d9b45c", "f6e6b4"], "up": 0.3, "out": 0.3, "g": 4.2, "size": 0.009, "stay": 0.6},
	"paper": {"n": 2, "cols": ["f0e8cc", "d9cda8", "fffaf0"], "up": 0.6, "out": 0.4, "g": 2.0, "size": 0.012, "stay": 0.6},
	"kofola": {"n": 4, "cols": ["3a160c", "5e2a16", "8a4a2a"], "up": 0.45, "out": 0.2, "g": 4.2, "size": 0.0065, "stay": 0.3},
	"rust": {"n": 7, "cols": ["6a2c14", "8f4520", "2c1a12"], "up": 0.35, "out": 0.5, "g": 4.0, "size": 0.011, "stay": 0.4},
	"dust": {"n": 6, "cols": ["8d7a63", "b09c80"], "up": 0.22, "out": 0.34, "g": 0.9, "size": 0.0075, "stay": 0.1},
}

## How many bursts so far (tools/stand_coop.gd: the other machine's come too).
var thrown := 0
var _bits: Array = []            # {p, v, g, s, c, stay, floor}
var _rng := RandomNumberGenerator.new()
var _turn := Basis.IDENTITY


func _init() -> void:
	name = "StationBits"
	_rng.randomize()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	set_meta("retro_skip", true)
	set_process(false)


## Turned to the eye over the counter, `lean` radians back from upright.
func face(lean: float) -> void:
	_turn = Basis(Vector3.RIGHT, -lean)


## `kind` from `at`, thrown along `dir` (m/s, added), `share` of its usual number; they land
## at height `ground`.
func burst(kind: String, at: Vector3, dir := Vector3.ZERO, share := 1.0, ground := 0.006) -> void:
	var k: Dictionary = KINDS.get(kind, {})
	if k.is_empty():
		return
	thrown += 1
	for i in maxi(1, roundi(float(k["n"]) * share)):
		if _bits.size() >= MOST:
			_bits.pop_front()
		var a := _rng.randf() * TAU
		var out := float(k["out"]) * _rng.randf_range(0.3, 1.0)
		var cols: Array = k["cols"]
		_bits.append({
			"p": at + Vector3(cos(a), 0, sin(a)) * _rng.randf() * 0.012,
			"v": Vector3(cos(a) * out, float(k["up"]) * _rng.randf_range(0.55, 1.1), sin(a) * out) + dir,
			"g": float(k["g"]), "s": float(k["size"]) * (1.0 if _rng.randf() < 0.65 else 1.6),
			"c": Color(str(cols[_rng.randi() % cols.size()])), "stay": float(k["stay"]) * _rng.randf_range(0.6, 1.3), "floor": ground})
	set_process(true)


## Everything gone at once (a station closed).
func clear() -> void:
	_bits.clear()
	multimesh.visible_instance_count = 0
	set_process(false)


## One drawn too small to see, so the first splash does not wait for its shader.
func prewarm() -> void:
	multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
	multimesh.visible_instance_count = maxi(1, multimesh.visible_instance_count)
	set_process(true)


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	var keep: Array = []
	for b in _bits:
		var p: Vector3 = b["p"]
		if p.y <= float(b["floor"]) and (b["v"] as Vector3).y <= 0.0:
			b["stay"] = float(b["stay"]) - delta
			if float(b["stay"]) <= 0.0:
				continue
		else:
			var v: Vector3 = b["v"]
			v.y -= float(b["g"]) * delta
			p += v * delta
			if p.y < float(b["floor"]) and v.y < 0.0:
				p.y = float(b["floor"])
			# A bit that misses the counter falls past it.
			b["v"] = v
			b["p"] = p
			if p.y < -1.2:
				continue
		keep.append(b)
	_bits = keep
	for i in _bits.size():
		var b: Dictionary = _bits[i]
		multimesh.set_instance_transform(i, Transform3D(_turn.scaled(Vector3.ONE * float(b["s"])), b["p"]))
		multimesh.set_instance_color(i, b["c"])
	multimesh.visible_instance_count = _bits.size()
	if _bits.is_empty():
		set_process(false)
