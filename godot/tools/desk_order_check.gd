extends "res://tools/shot_driver.gd"

## Seat two real arrivals at the reception. The first is checked in entirely
## through the room's pointer, without setting desk state or moving the OS mouse.
var _errors := 0
var _id := -1
var _key := ""
var _before := 0


func _ready() -> void:
	super._ready()
	_steps = []
	for step in SCENARIOS["checkin"]:
		_steps.append(step)
		if step[0] == "shot" and step[1] == "k4_desk":
			break
	_steps.append_array([
		["desk", "begin"], ["wait", 0.6], ["shot", "d1_card"],
		["desk", "lift"], ["wait", 0.3], ["desk", "write"], ["wait", 0.7],
		["desk", "read"], ["wait", 0.6], ["shot", "d2_booking"],
		["desk", "drag"], ["wait", 0.8], ["desk", "ink"], ["wait", 0.3],
		["desk", "stamp"], ["wait", 0.7], ["shot", "d3_seal"],
		["desk", "pull"], ["wait", 1.0], ["desk", "find"], ["wait", 0.6], ["shot", "d4_drawer"],
		["desk", "pick"], ["wait", 0.25], ["desk", "over"], ["wait", 0.25], ["shot", "d5_key"],
		["desk", "pass"], ["wait", 1.6], ["desk", "card"], ["wait", 0.35],
		["desk", "over"], ["wait", 0.25], ["shot", "d6_card"], ["desk", "pass"], ["wait", 0.4],
		["desk", "slip"], ["wait", 0.3], ["desk", "over"], ["wait", 0.25], ["shot", "d7_slip"],
		["desk", "pass"], ["wait", 2.8], ["shot", "d8_next"], ["desk", "end"],
	])


func _want(ok: bool, what: String) -> void:
	if not ok:
		push_error("DESK ORDER: " + what)
		_errors += 1


func _at(dr, p: Vector3) -> void:
	var cam: Camera3D = dr.host._interior_camera
	var q: Vector3 = dr.room_root.to_global(p)
	dr.debug_pointer = cam.unproject_position(q)
	var on_screen := cam.get_viewport().get_visible_rect().has_point(dr.debug_pointer)
	if DisplayServer.get_name() == "headless":
		# Dummy gives the camera a square 64 px target. Check the real
		# 16:9 vertical-FOV frustum while still picking through that camera.
		var local := cam.to_local(q)
		var half_height := -local.z * tan(deg_to_rad(cam.fov) * 0.5)
		on_screen = absf(local.y) < half_height and absf(local.x) < half_height * 16.0 / 9.0
	_want(not cam.is_position_behind(q) and on_screen, "target outside work surface %s" % dr.debug_pointer)


func _button(dr, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = dr.debug_pointer * get_viewport().get_visible_rect().size / dr.host._interior_camera.get_viewport().get_visible_rect().size
	dr.input(ev)


func _click(dr) -> void:
	_button(dr, true)
	_button(dr, false)


func _run_step(step: Array) -> void:
	if step[0] != "desk":
		if step[0] == "shot" and DisplayServer.get_name() == "headless":
			return
		super._run_step(step)
		return
	var dr = _main._interior_manager._building_interior._desk_room
	var d = dr.desk
	var op := str(step[1])
	if op != "end" and not d._p.has("slide"):
		_want(false, "nobody at the desk at " + op)
		return
	match op:
		"begin":
			_id = d.current_guest_id()
			_before = d.history().size()
			_key = str(d._guest.rooms[0].key)
			_at(dr, dr._counter_at(d._paper_pos("card") + Vector2(57, 34)))
		"lift":
			_want(d._prints.visible and d._prints._paper == "card", "identity card legible")
			_click(dr)
			_want(d._drag == "card" and not d._prints.visible, "lift card")
		"write":
			_at(dr, dr._counter_at(Vector2(84, 197)))
			_click(dr)
			_want(d._p.written_card, "write the card")
		"read":
			_at(dr, dr._counter_at(d._paper_pos("slip") + Vector2(42, 44)))
		"drag":
			_want(d._prints.visible and d._prints._paper == "slip", "slip legible")
			_button(dr, true)
			_at(dr, dr._counter_at(Vector2(171, 183)))
			_button(dr, false)
			_want(d._p.written_slip and not d.carrying(), "drag to book")
		"ink":
			_at(dr, dr._stamps["in"].home + Vector3.UP * 0.05)
			_click(dr)
			_want(d.holding_stamp() == "in", "green stamp")
		"stamp":
			_at(dr, dr._counter_at(d._paper_pos("slip") + Vector2(44, 80)))
			_click(dr)
			_want(d._p.stamp == "in" and d._p.stamp_on == "slip", "stamp on the right paper")
		"pull":
			_at(dr, Vector3(dr.DRAWER_X, 0.84, dr._drawer.position.z + 0.035))
			_click(dr)
			_want(dr._drawer_open, "open drawer")
		"find":
			var uv: Vector2 = (d._key_pos(_key) + Vector2(0, 7) + d.RACK_3D - dr.BOARD_PX.position) / dr.BOARD_PX.size
			_at(dr, Vector3(dr.DRAWER_X + (uv.x - 0.5) * dr.DRAWER_PIC.x, dr.DRAWER_FELT_Y, dr.DRAWER_OPEN_Z - 0.02 + (uv.y - 1.0) * dr.DRAWER_PIC.y))
		"pick":
			_want(d._prints.visible and d._prints._paper == "key:" + _key, "room tag legible")
			_click(dr)
			_want(d._drag == "key:" + _key, "pick the assigned key")
		"over":
			dr.debug_pointer = dr.host._interior_camera.get_viewport().get_visible_rect().size * Vector2(0.52, 0.17)
		"pass":
			_want(d.in_air and d.held_picture() != null, "over the counter with an object")
			_click(dr)
			_want(d.holding_nothing(), "handed over")
		"card", "slip":
			_want(d._all_keys_given(), "keys with guest")
			_at(dr, dr._counter_at(d._paper_pos(op) + Vector2(48, 37)))
			_click(dr)
			_want(d._drag == op, "pick up " + op)
		"end":
			_want(_id >= 0 and d.current_guest_id() >= 0 and d.current_guest_id() != _id, "next person")
			_want(d.history().size() == _before + 1, "one line")
			print("DESK ORDER CHECK: %s (%d errors, group %d to %d)" % ["PASS" if _errors == 0 else "FAIL", _errors, _id, d.current_guest_id()])
	print("DESK input %s %s hand=%s stamp=%s" % [op, d.pointer, d._drag, d.holding_stamp()])
