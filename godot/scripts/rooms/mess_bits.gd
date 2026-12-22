extends Node3D

## What flies off a mess while it is worked (interior_tasks.gd): its own pixels, in its own
## colours, thrown the way the tool goes, falling to the floor and gone; and the little cloud
## where a thing was. In steps, as everything the hands do. One MultiMesh for the room; it
## sleeps while nothing flies.

const STEP_FPS := 14.0
const MOST := 48
## A bit as big as a pixel of the pictures lying on the floor.
const BIT := 0.016
const GRAVITY := 5.2
const LIES_STEPS := 5
const DUST := ["res://assets/textury/habits/work_dust_a.png", "res://assets/textury/habits/work_dust_b.png"]

var _mm := MultiMesh.new()
var _bits: Array = []        # {p, v, c, floor, lies}
var _acc := 0.0


func _init() -> void:
	name = "MessBits"
	top_level = true


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(BIT, BIT)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	q.material = m
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = q
	_mm.instance_count = MOST
	_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (The bits' box is made once: it would follow every one of them.)
	mi.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 40, 120))
	add_child(mi)
	set_process(false)


## `took` from mess_wear.add; `wall`: off a wall, they drop to `floor_y`.
func fly(took: Dictionary, floor_y: float, wet: bool) -> void:
	var at: PackedVector3Array = took.get("at", PackedVector3Array())
	var cols: PackedColorArray = took.get("colors", PackedColorArray())
	var way: Vector3 = took.get("way", Vector3.ZERO)
	for i in at.size():
		if _bits.size() >= MOST:
			_bits.pop_front()
		var v := way * randf_range(0.3, 1.1) + Vector3(randf_range(-0.3, 0.3), randf_range(0.5, 1.2) * (0.7 if wet else 1.0), randf_range(-0.3, 0.3))
		_bits.append({"p": at[i], "v": v, "c": cols[i], "floor": minf(floor_y, at[i].y), "lies": 0})
	if not _bits.is_empty():
		_show()
		set_process(true)


## A thing gone from `at`: dust where it lay, `width` metres of it.
func puff(at: Vector3, width: float) -> void:
	var clouds: Array[Sprite3D] = []
	for i in 3:
		var s := Sprite3D.new()
		var path := str(DUST[i % DUST.size()])
		if not ResourceLoader.exists(path):
			s.free()
			return
		s.texture = load(path)
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.shaded = true
		s.pixel_size = clampf(width, 0.25, 0.6) * 0.4 / float(maxi(1, s.texture.get_width()))
		s.flip_h = i == 2
		add_child(s)
		s.global_position = at + Vector3((float(i) - 1.0) * width * 0.28, 0.04 + 0.03 * float(i % 2), randf_range(-0.1, 0.1) * width)
		clouds.append(s)
	var tw := create_tween()
	for f in 5:
		tw.tween_interval(0.08)
		tw.tween_callback(func():
			for i in clouds.size():
				var s := clouds[i]
				if not is_instance_valid(s):
					continue
				# One after another they thin out: the build engine has no half-seen dust.
				s.visible = f < 2 + i
				s.global_position += Vector3((float(i) - 1.0) * 0.02, 0.035, 0.0)
				s.scale *= 1.12)
	tw.tween_callback(func():
		for s in clouds:
			if is_instance_valid(s):
				s.queue_free())


func _process(delta: float) -> void:
	_acc += delta
	var dt := 1.0 / STEP_FPS
	while _acc >= dt:
		_acc -= dt
		for b in _bits:
			if int(b["lies"]) > 0:
				b["lies"] += 1
				continue
			b["v"] += Vector3(0.0, -GRAVITY * dt, 0.0)
			b["p"] += (b["v"] as Vector3) * dt
			if (b["p"] as Vector3).y <= float(b["floor"]) and (b["v"] as Vector3).y < 0.0:
				b["p"].y = float(b["floor"]) + BIT * 0.5
				b["lies"] = 1
		_bits = _bits.filter(func(b): return int(b["lies"]) <= LIES_STEPS)
		_show()
	if _bits.is_empty():
		_acc = 0.0
		set_process(false)


func _show() -> void:
	_mm.visible_instance_count = _bits.size()
	for i in _bits.size():
		_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, _bits[i]["p"]))
		_mm.set_instance_color(i, _bits[i]["c"])
