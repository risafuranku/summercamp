extends "res://tools/shot_driver.gd"

## What is in your hands has the mouse first (scripts/pda/pda.gd _input; Richard 23. 12. 2026:
## „uvnitř interiérů nemohu klikat na PDA“): in the camp and in every kind of room TAB brings
## up the bag and the PDA, a click on the glass opens its program, one in the bag picks a thing
## up, one beside them does nothing in the room, whose look and pointer rest till they go away.
## Headless.

const C := "get_tree().root.get_node('HandsCheck')"
const ROOMS := {"cabin_1": Vector2i(17, 4), "tent_1": Vector2i(20, 4), "caravan_1": Vector2i(23, 4), "toilet_block": Vector2i(17, 9)}

var _fails: Array = []


func _ready() -> void:
	super._ready()
	_steps = [["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["money", 90000], ["clear", 16, 3, 10, 9]]
	for type in ROOMS:
		_steps.append(["build", type, ROOMS[type].x, ROOMS[type].y, 0])
	_steps.append_array([["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 0.9], ["eval", C + ".run()"], ["wait", 200.0]])


func _ok(good: bool, what: String) -> void:
	print("HANDS %s %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_fails.append(what)


func run() -> void:
	Engine.time_scale = 3.0
	var im = _main._interior_manager
	await _hands_in("the office", im._building_interior)
	im._building_interior.close_interior()
	await _sec(0.8)
	await _hands_in("the camp", null)
	for type in ROOMS:
		for s in _main.building_manager.get_node("Structures").get_children():
			if s.get_meta("grid_origin", Vector2i(-99, -99)) == ROOMS[type]:
				im.handle_structure_interact(s)
		await _sec(2.0)
		var room = im._open_room_interior()
		_ok(room != null, "into the %s" % type)
		if room == null:
			continue
		await _hands_in("the " + type, room)
		_out_of(room)
		await _sec(1.6)
		_ok(im._open_room_interior() == null, "out of the %s" % type)
	print("HANDS CHECK: %s" % ("PASS" if _fails.is_empty() else "FAIL %s" % str(_fails)))
	get_tree().quit(int(not _fails.is_empty()))


func _out_of(room) -> void:
	for m in ["close_cabin", "close_tent", "close_caravan", "close_service"]:
		if room.has_method(m):
			room.call(m)
			return


func _sec(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _hands_in(where: String, room) -> void:
	var trip = _main._interior_manager.town_trip()
	var bag = trip.inventory
	var os98 = _main._pda._os
	var vp: Viewport = _main._pda.get_viewport()
	_key(vp, KEY_TAB)
	await _sec(0.9)
	_ok(bag.is_open() and _main._pda._k >= 1.0, "%s: TAB brings them up" % where)
	os98.go_home()
	await _sec(0.1)
	await _click(vp, _on_glass(os98, "app:map"))
	_ok(os98.app == "map", "%s: a click on the glass opens the plan (%s)" % [where, os98.app])
	await _click(vp, _on_glass(os98, "home"))
	_ok(os98.app == "", "%s: and home again" % where)
	var s: int = bag._scale()
	var thing: Dictionary = bag.items[0]
	var cell: Vector2 = bag._grid_origin(s) + Vector2(int(thing["x"]) + 0.5, int(thing["y"]) + 0.5) * float(bag.CELL * s)
	await _click(vp, cell)
	_ok(str(bag._held.get("id", "")) == str(thing["id"]), "%s: a click in the bag picks the thing up" % where)
	_key(vp, KEY_ESCAPE)
	await _sec(0.5)
	_ok(not bag.is_open() and bag._held.is_empty(), "%s: Esc puts it away" % where)
	if room == null:
		return
	_ok(room.is_open(), "%s: and leaves the room open" % where)
	# Beside them: the room neither turns, nor points, nor takes the click.
	_key(vp, KEY_TAB)
	await _sec(0.9)
	var size := vp.get_visible_rect().size
	var before: Vector3 = room._interior_camera.rotation
	await _click(vp, size * Vector2(0.03, 0.3))
	await _sec(0.5)
	# (The breath of whoever stands there is all that moves.)
	var turned := rad_to_deg((room._interior_camera.rotation - before).length())
	_ok(turned < 0.6, "%s: the look rests (%.2f)" % [where, turned])
	_ok(preload("res://scripts/interior_look.gd").cursor_of(vp).x < 0.0, "%s: the pointer is theirs" % where)
	_key(vp, KEY_ESCAPE)
	await _sec(0.5)
	_ok(room.is_open() and preload("res://scripts/interior_look.gd").cursor_of(vp).x >= 0.0, "%s: and the room's again" % where)


func _on_glass(os98, id: String) -> Vector2:
	for h in os98._hits:
		if str(h[0]) == id:
			return os98.get_global_transform_with_canvas() * (h[1] as Rect2).get_center()
	return Vector2.INF


func _click(vp: Viewport, at: Vector2) -> void:
	if not at.is_finite():
		return
	for pressed in [null, true, false]:
		var ev: InputEventMouse = InputEventMouseMotion.new() if pressed == null else InputEventMouseButton.new()
		if pressed != null:
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		vp.push_input(ev, true)
		await get_tree().process_frame


func _key(vp: Viewport, code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		vp.push_input(ev, true)
