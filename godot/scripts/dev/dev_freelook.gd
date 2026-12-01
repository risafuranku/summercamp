extends Node

## Developer mode's freelook (docs/devmode.md „Letíš skrz zdi, přenos“): F4 lets a camera fly
## free of the warden, through walls, floors and roofs (the rooms are in the one world:
## docs/rooms.md), the game running on. The mouse turns it, W A S D fly it where it looks, E up,
## Q down, Shift quicker. T puts the warden where the camera is (on the floor under it, in a room
## or out) and ends it; F4 or Esc ends it with the camera back at the warden, who stood still. It
## is main's `debug_camera` meanwhile (the camera the tools park), in the world the warden's eye
## is in. Your own view only: in co-op the others see your warden standing where they stood.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const SPEED := 6.0
const FAST := 4.0
const LOOK := 0.0022

var main: Node
var _cam: Camera3D
var _yaw := 0.0
var _pitch := 0.0
var _prev_mouse := Input.MOUSE_MODE_CAPTURED


func is_open() -> bool:
	return _cam != null and is_instance_valid(_cam)


func set_open(on: bool, warden_here := false) -> void:
	if on == is_open():
		return
	var input = INSTANCE.input(self)
	if on:
		var eye: Camera3D = main.call("_get_player_camera") if main.has_method("_get_player_camera") else null
		var world := main.get("_world_3d") as Node3D
		if eye == null or world == null:
			return
		_cam = Camera3D.new()
		_cam.name = "DevFreelook"
		_cam.fov = eye.fov
		_cam.near = 0.05
		_cam.far = eye.far
		world.add_child(_cam)
		_cam.global_transform = eye.global_transform
		var e := _cam.global_basis.get_euler()
		_yaw = e.y
		_pitch = e.x
		main.set("debug_camera", _cam)
		_prev_mouse = input.get_mouse_mode()
		input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		if warden_here:
			_put_warden()
		main.set("debug_camera", null)
		_cam.queue_free()
		_cam = null
		input.set_mouse_mode(_prev_mouse)


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	var motion := event as InputEventMouseMotion
	if motion != null and INSTANCE.input(self).get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var sens := GameSettings.get_mouse_sensitivity() if GameSettings != null else 1.0
		_yaw -= motion.relative.x * LOOK * sens
		_pitch = clampf(_pitch - motion.relative.y * LOOK * sens, -1.5, 1.5)
		_cam.global_basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_T:
		set_open(false, true)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open():
		return
	var input = INSTANCE.input(self)
	var dir := Vector3.ZERO
	if input.is_key_pressed(KEY_W):
		dir -= _cam.global_basis.z
	if input.is_key_pressed(KEY_S):
		dir += _cam.global_basis.z
	if input.is_key_pressed(KEY_A):
		dir -= _cam.global_basis.x
	if input.is_key_pressed(KEY_D):
		dir += _cam.global_basis.x
	if input.is_key_pressed(KEY_E):
		dir += Vector3.UP
	if input.is_key_pressed(KEY_Q):
		dir -= Vector3.UP
	if dir == Vector3.ZERO:
		return
	var speed := SPEED * (FAST if input.is_key_pressed(KEY_SHIFT) else 1.0)
	_cam.global_position += dir.normalized() * speed * delta


## The camera to `at` (tools), looking at `target` (or where it looked).
func fly_to(at: Vector3, target := Vector3.INF) -> void:
	if not is_open():
		return
	_cam.global_position = at
	if target.is_finite() and target.distance_to(at) > 0.01:
		_cam.look_at(target, Vector3.UP)
		var e := _cam.global_basis.get_euler()
		_yaw = e.y
		_pitch = e.x


## The warden on the floor under the camera (the first thing below that stops a step: a room's
## floor, the ground), facing where it looked. Where their body does not fit (inside a building
## that is solid to them: the reception, a stand), the nearest spot round it where it does.
func _put_warden() -> void:
	var player := main.get("_player") as CharacterBody3D
	if player == null or _cam == null:
		return
	var space := _cam.get_world_3d().direct_space_state
	# (Its body is made in code, unnamed: player_controller._collider.)
	var shape := player.get("_collider") as CollisionShape3D
	var spot := _floor_under(space, _cam.global_position, player)
	if shape != null and not _fits(space, spot, player, shape):
		var found := false
		for ring in range(1, 13):
			for i in 12:
				var a := TAU * float(i) / 12.0
				var p := _floor_under(space, _cam.global_position + Vector3(cos(a), 0.0, sin(a)) * float(ring) * 0.75, player)
				if _fits(space, p, player, shape):
					spot = p
					found = true
					break
			if found:
				break
	player.global_position = spot
	player.velocity = Vector3.ZERO
	player.rotation.y = _yaw


## The floor under `at` (from its height down), a little above it.
func _floor_under(space: PhysicsDirectSpaceState3D, at: Vector3, player: CollisionObject3D) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at + Vector3.DOWN * 60.0)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	return (hit["position"] as Vector3) + Vector3(0, 0.05, 0) if not hit.is_empty() else at


## The warden's body standing at `spot` touches nothing.
func _fits(space: PhysicsDirectSpaceState3D, spot: Vector3, player: CollisionObject3D, shape: CollisionShape3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape.shape
	q.transform = Transform3D(shape.transform.basis, spot + shape.position + Vector3(0, 0.02, 0))
	q.exclude = [player.get_rid()]
	q.collision_mask = player.collision_mask
	return space.intersect_shape(q, 1).is_empty()
