extends "res://tools/shot_driver.gd"

## On foot about the reception (scripts/reception/office_ways.gd; Richard 23. 12. 2026: „v
## recepci nemůžu jít od okna k počítači, k oknu s lavičkou“): from the counter and from both
## windows to each other, to the PC, to the desk and into the rooms behind, by the mouse on the
## thing itself; no walk goes through the counter, and neither does another warden's figure.
## Runs at PACE times the speed; headless.

const C := "get_tree().root.get_node('ReceptionCheck')"
const WAYS := preload("res://scripts/reception/office_ways.gd")
const PACE := 3.0
## The counter and the low desk with the PC as they are built, the eyes' own room round them.
const COUNTER := Rect2(-0.62, -0.3, 2.36, 0.97)
const PC_DESK := Rect2(-2.45, -0.2, 1.98, 0.98)
## From -> what is clicked there and where that takes you.
const CLICKS := {
	"office": {"side_floor": "side", "bench": "bench", "door": "back", "store_door": "store"},
	"side": {"pc": "pc", "bench": "bench", "curtain": "bench", "bell": "desk", "store_door": "store", "door": "back"},
	"bench": {"pc": "pc", "side_curtain": "side", "bell": "desk"},
}

var _fails: Array = []
var _bi
var _ex
var _walked := false


func _ready() -> void:
	super._ready()
	_steps = [["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 0.8], ["eval", C + ".run()"], ["wait", 200.0]]


func _ok(good: bool, what: String) -> void:
	print("RECEPTION %s %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_fails.append(what)


func run() -> void:
	_bi = _main._interior_manager._building_interior
	_ex = _bi._extras
	Engine.time_scale = PACE
	for from in CLICKS:
		for id in CLICKS[from]:
			await _stand_at(from)
			await _click_there(from, id, CLICKS[from][id])
	await _stand_at("bench")
	_ex.handle_exit()
	await _walk_over("bench", "office")
	await _stand_at("back")
	_ex.go("back_window")
	await _walk_over("back", "back_window")
	_ok(_ex.where == "back" and _ex.at_back_window, "at the back room's window you are still in the back room")
	_figures()
	Engine.time_scale = 1.0
	print("RECEPTION CHECK: %s" % ("PASS" if _fails.is_empty() else "FAIL %s" % str(_fails)))
	get_tree().quit(int(not _fails.is_empty()))


func _stand_at(place: String) -> void:
	var stand: Array = _ex._stand(place)
	_ex._arrived(place, Callable())
	_ex._door_pivot.rotation_degrees.y = 0.0
	_ex._store_pivot.rotation_degrees.y = 0.0
	_bi._interior_camera.position = stand[0]
	_bi._interior_camera.rotation = stand[1]
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Turned to the thing, the mouse put on a bit of it that shows, and clicked.
func _click_there(from: String, id: String, to: String) -> void:
	var body: Node3D = _ex.hot[id]["body"]
	var at: Vector3 = _bi._room_root.to_local(body.global_position)
	var eye: Vector3 = _ex._stand(from)[0]
	var base: Vector3 = _ex._stand(from)[1]
	var d := at - eye
	var look = _ex._look()
	look.yaw_deg = rad_to_deg(wrapf(atan2(-d.x, -d.z) - base.y, -PI, PI))
	look.pitch_deg = clampf(rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()) - base.x), -28.0, 28.0)
	# (A headless game's mouse lies in the corner: it would turn the head.)
	look.hold = true
	await _frames(4)
	var spot := _spot_of(id, body)
	if not spot.is_finite():
		_ok(false, "from %s the %s shows" % [from, id])
		return
	_ok(_ex._hover_at(spot) == id, "from %s the pointer finds the %s (%s)" % [from, id, _ex._hover_at(spot)])
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = spot
		ev.global_position = spot
		_bi.get_viewport().push_input(ev, true)
	look.hold = false
	await _walk_over(from, to)


## Where on the screen the thing itself is under the pointer.
func _spot_of(id: String, body: Node3D) -> Vector2:
	var cam: Camera3D = _bi._interior_camera
	var k: Vector2 = _bi.get_viewport().get_visible_rect().size / Vector2(_bi._viewport.size)
	var shape: BoxShape3D = null
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			shape = (c as CollisionShape3D).shape
	for off in [Vector3.ZERO, Vector3(0, 0.4, 0), Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4),
			Vector3(0.4, 0.4, 0), Vector3(-0.4, 0.4, 0), Vector3(0, 0.4, 0.4), Vector3(0, 0.4, -0.4), Vector3(0, -0.4, 0)]:
		var p: Vector3 = body.to_global(off * shape.size)
		if cam.is_position_behind(p):
			continue
		var at := cam.unproject_position(p) * k
		var size: Vector2 = _bi.get_viewport().get_visible_rect().size
		if at.x < 4.0 or at.y < 4.0 or at.x > size.x - 4.0 or at.y > size.y * 0.9:
			continue
		var n: Node = _bi._raycast_room(at).get("collider", null)
		while n != null and not n.has_meta("extra_hot"):
			n = n.get_parent()
		if n != null and str(n.get_meta("extra_hot")) == id:
			return at
	return Vector2.INF


func _walk_over(from: String, to: String) -> void:
	await _frames(1)
	var went := false
	var through := ""
	var t := 0.0
	while _ex._walking() and t < 8.0:
		went = true
		var p: Vector3 = _bi._interior_camera.position
		for r in [COUNTER, PC_DESK]:
			if (r as Rect2).has_point(Vector2(p.x, p.z)):
				through = "%.2f %.2f" % [p.x, p.z]
		t += get_process_delta_time()
		await get_tree().process_frame
	await get_tree().create_timer(0.9).timeout
	var arrived: bool = _bi._crt_active if to == "pc" else (_bi.is_desk_open() if to == "desk" else _ex.place() == to)
	_ok(arrived and (went or to == "desk"), "from %s to %s (now %s)" % [from, to, _ex.place()])
	_ok(through == "", "from %s to %s round the counter %s" % [from, to, through])
	if to == "pc":
		_bi._exit_crt_view()
		await get_tree().create_timer(0.8).timeout
	elif to == "desk":
		_bi._desk_room.desk.close_desk()
		await get_tree().create_timer(1.5).timeout


## The other warden's figure, from each of the office's places to each.
func _figures() -> void:
	var bad: Array = []
	for a in WAYS.IN_OFFICE:
		for b in WAYS.IN_OFFICE:
			if a == b:
				continue
			var way: Array = WAYS.figure_from(WAYS.figure(a), b, WAYS.figure(b))
			for i in range(1, way.size()):
				for k in 21:
					var p: Vector3 = (way[i - 1] as Vector3).lerp(way[i], k / 20.0)
					var flat := Vector2(p.x, p.z)
					if COUNTER.grow(-0.1).has_point(flat) or PC_DESK.grow(-0.1).has_point(flat):
						bad.append("%s-%s at %.2f %.2f" % [a, b, p.x, p.z])
						break
	_ok(bad.is_empty(), "another warden's figure walks round the counter %s" % str(bad))
