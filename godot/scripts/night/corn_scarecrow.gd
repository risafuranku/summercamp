extends Node

## The scarecrow while someone is lost in the corn (scripts/corn_hunt.gd). It never moves
## while any warden can see it. Whenever none can, it steps one tile closer along the maze
## to the one it is after, the stalks rushing each time, faster the longer they are in
## there. Within a few tiles its sacking head has come round to them. Keep a torch on it:
## the head comes up, once, and it is somewhere else, far off, when they look away. When it
## reaches them its face is over their shoulder (scarecrow_face.gd).
##
## It is one scarecrow for every warden: the host moves it, the others are shown it in
## place of the one in their own field (the mirror group; cornfield.gd `led_about`).

const FACE = preload("res://scripts/night/scarecrow_face.gd")
const TEX_FRONT := "res://assets/textury/world/scarecrow_front.png"
const TEX_HUNG := "res://assets/textury/world/scarecrow_hung.png"
const RUSH_SFX := "res://assets/sfx/world/corn_rush.mp3"
const HEAD_SFX := "res://assets/sfx/world/scarecrow_head.mp3"
const HIT_SFX := "res://assets/sfx/world/scarecrow_hit.mp3"
const HIT_DAMAGE := 22
const LIT_RANGE := 13.0
## Nearer than this and unseen, its head is turned to them.
const NEAR := 7.5
## In the torch this long and its head comes up; this long and it will be gone.
const RAISE_S := 0.6
const FLEE_S := 1.2

## It has them: the straw hits (their night_warden.gd).
signal caught(who: RefCounted)

var _corn: Node
var _leaves: Node3D
var _body: Sprite3D
## As it stands by day; its head on its chest; its head up and both eyes on you.
var _by_day: Texture2D
var _hung: Texture2D
var _front: Texture2D
var _home := Vector3.ZERO
var _tile := Vector2i(-1, -1)
var _wait := 4.0
var _lit := 0.0
var _flee := false
var _rush: AudioStreamPlayer3D
var _creak: AudioStreamPlayer3D
## The strike: how far into it (-1 none), who has it, from which side, whether it has hit.
var _age := -1.0
var _victim: RefCounted
var _side := 1.0
var _hit := false


func setup(corn: Node, leaves: Node3D, avoid: Array) -> void:
	name = "CornScarecrow"
	_corn = corn
	_leaves = leaves
	_body = corn.scarecrow
	if _body == null:
		return
	_home = _body.global_position
	_by_day = _body.texture
	_hung = load(TEX_HUNG) if ResourceLoader.exists(TEX_HUNG) else _by_day
	_front = load(TEX_FRONT) if ResourceLoader.exists(TEX_FRONT) else _hung
	_body.add_to_group("coop_mirror")
	_body.set_meta("coop_tag", "corn_scarecrow")
	_rush = _player(RUSH_SFX, 0.0)
	_creak = _player(HEAD_SFX, -4.0)
	send_off(avoid)


func _player(path: String, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path) if ResourceLoader.exists(path) else null
	p.unit_size = 4.0
	p.volume_db = db
	p.max_distance = 60.0
	_body.add_child(p)
	return p


## Far from every tile of `avoid`, its head hanging again.
func send_off(avoid: Array) -> void:
	if _body == null:
		return
	_tile = _corn.far_tile(avoid)
	if _tile.x >= 0:
		_body.global_position = _corn.tile_world(_tile)
	_head(false)
	_flee = false
	_lit = 0.0


## How near it is to `at`: 0 far .. 1 beside you (the insects fall silent).
func nearness(at: Vector3) -> float:
	return clampf(1.0 - (_body.global_position.distance_to(at) - 4.0) / 10.0, 0.0, 1.0) if _body != null else 0.0


func striking() -> bool:
	return _age >= 0.0


## `quarry` the warden it is after (in the maze), `wardens` everyone out, `elapsed` how
## long the search has gone on (s).
func tick(delta: float, quarry: RefCounted, wardens: Array, elapsed: float) -> void:
	if _body == null:
		return
	if _age >= 0.0:
		_tick_strike(delta)
		return
	if quarry == null:
		return
	var head := _body.global_position + Vector3(0, 1.9, 0)
	var seen := false
	var lit := false
	for w in wardens:
		if not w.sees(head):
			continue
		seen = true
		lit = lit or (w.torch_on() and _body.global_position.distance_to(w.at()) < LIT_RANGE)
	if lit:
		_lit += delta
		# It does not move in the light. Its head comes up. Once.
		if _lit > RAISE_S:
			_head(true)
		if _lit > FLEE_S:
			_flee = true
	else:
		_lit = 0.0
	if seen:
		return
	var at: Vector2i = _corn.maze_tile(quarry.at())
	if _flee:
		send_off([at])
		_wait = 5.0
		return
	_wait -= delta
	if _wait > 0.0:
		return
	# Faster the longer you are in there: from every 5 s down to every 2.6 s.
	_wait = clampf(5.0 - elapsed * 0.015, 2.6, 5.0)
	var path: Array = _corn.path_between(_tile, at)
	if path.size() <= 2:
		_strike(quarry, at)
		return
	_tile = path[1]
	_body.global_position = _corn.tile_world(_tile)
	_body.flip_h = not _body.flip_h
	_turned(_body.global_position.distance_to(quarry.at()) < NEAR)
	_leaves.shed(_body.global_position)
	if _rush.stream != null:
		_rush.pitch_scale = randf_range(0.92, 1.08)
		_rush.play()


## Its head up, with the sacking and the rope heard, or hanging.
func _head(up: bool) -> void:
	if up and _body.texture != _front and _creak.stream != null:
		_creak.play()
	_turned(up)


func _turned(on: bool) -> void:
	_body.texture = _front if on else _hung


func _strike(quarry: RefCounted, at: Vector2i) -> void:
	_victim = quarry
	_age = 0.0
	_hit = false
	# Over the shoulder on the side it came from.
	var cam: Camera3D = quarry.eye()
	_side = 1.0
	if cam != null and (_body.global_position - cam.global_position).dot(cam.global_basis.x) < 0.0:
		_side = -1.0
	send_off([at])
	quarry.hear(HEAD_SFX, -2.0)


func _tick_strike(delta: float) -> void:
	_age += delta
	if _victim == null or not is_instance_valid(_victim.body):
		_age = -1.0
		return
	var fx = _victim.fx()
	var st: Dictionary = FACE.step(_age, _side)
	if not _hit and _age >= FACE.HIT_AT:
		_hit = true
		_victim.hear(HIT_SFX, 2.0)
		if fx != null:
			fx.hush_release()
			fx.freeze(0.1)
			fx.red_flash(0.5)
		_victim.hurt(HIT_DAMAGE)
		caught.emit(_victim)
	if fx == null:
		_age = _age if bool(st["on"]) else -1.0
		return
	if not bool(st["on"]):
		_age = -1.0
		_wait = 6.0
		fx.close_up_off()
		fx.set_black(0.0)
		return
	# Not a sound from anywhere while it only looks.
	fx.set_hush("scarecrow", 0.0 if _hit else 1.0)
	fx.close_up(load(FACE.FACE_SEWN if bool(st["sewn"]) else FACE.FACE), float(st["scale"]), 1.0, float(st["shake"]), float(st["rot"]), st["off"])
	fx.set_black(float(st["dark"]) * 0.95)


## The search is over: it hangs where it always did.
func _exit_tree() -> void:
	if _age >= 0.0 and _victim != null and is_instance_valid(_victim.body):
		var fx = _victim.fx()
		if fx != null:
			fx.close_up_off()
			fx.set_black(0.0)
	if _body == null or not is_instance_valid(_body):
		return
	for p in [_rush, _creak]:
		if p != null and is_instance_valid(p):
			p.queue_free()
	_body.remove_from_group("coop_mirror")
	_body.texture = _by_day
	_body.flip_h = false
	if _body.is_inside_tree():
		_body.global_position = _home
