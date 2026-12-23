extends Node3D

## Dry leaves shaken off the stalks where something just went through the corn: they come
## down in steps, ten a second, turning. The other wardens see them too (the mirror group,
## scripts/coop/coop_night.gd).

const TEX := "res://assets/textury/corn/husk_leaf.png"
const FPS := 10.0
const LEAF_M := 0.2
const MOST := 40

var _falling: Array = []   # {node: Sprite3D, v: Vector3, turn: float, life: int}
var _acc := 0.0
var _tex: Texture2D


func _ready() -> void:
	name = "CornLeaves"
	add_to_group("coop_mirror")
	_tex = load(TEX) if ResourceLoader.exists(TEX) else null
	set_process(false)


func shed(at: Vector3, count := 7) -> void:
	if _tex == null:
		return
	for i in count:
		if _falling.size() >= MOST:
			break
		var s := Sprite3D.new()
		s.texture = _tex
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.double_sided = true
		s.shaded = true
		s.pixel_size = LEAF_M / float(_tex.get_height()) * randf_range(0.8, 1.3)
		add_child(s)
		s.global_position = at + Vector3(randf_range(-0.8, 0.8), randf_range(1.3, 2.3), randf_range(-0.8, 0.8))
		s.rotation = Vector3(randf_range(-0.9, 0.9), randf() * TAU, randf() * TAU)
		_falling.append({"node": s, "v": Vector3(randf_range(-0.04, 0.04), randf_range(-0.14, -0.09), randf_range(-0.04, 0.04)),
			"turn": randf_range(-0.6, 0.6), "life": randi_range(11, 18)})
	set_process(not _falling.is_empty())


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / FPS:
		return
	_acc = 0.0
	for l in _falling:
		var s: Sprite3D = l["node"]
		s.position += l["v"]
		s.rotation.z += float(l["turn"])
		s.rotation.x += float(l["turn"]) * 0.5
		l["life"] = int(l["life"]) - 1
		if int(l["life"]) <= 0:
			s.queue_free()
	_falling = _falling.filter(func(l): return int(l["life"]) > 0)
	set_process(not _falling.is_empty())
