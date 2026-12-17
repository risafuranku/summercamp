extends Node3D

## A rush at the tap, without loading the camp. Exercise the service room,
## the station, all ten hanging tickets, the large slip and the till.
## --out=<dir> takes pictures on a hidden desktop.
const ROOM := preload("res://scripts/service_interior.gd")
const TAPROOM := preload("res://scripts/pub/taproom.gd")
const KEY := "6:6"
var _room: ROOM
var _out := ""
var _errors := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			preload("res://scripts/lang.gd").apply(arg.trim_prefix("--lang="))
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.trim_prefix("--out=")
	await get_tree().process_frame
	await get_tree().process_frame
	GuestManager._last_known_day = 3
	GuestManager._last_known_hour = 18
	GuestManager._last_known_minute = 0
	var state = CoreRoot.get_state()
	state.grid.occupy_cell(Vector2i(6, 6), "pub", "pub_6_6", Vector2i(6, 6))
	var bar = TAPROOM.of(get_tree())
	bar.keg(KEY)
	CoreRoot.actions.biz_site(KEY, "pub")
	var now := TAPROOM.now_min()
	for i in 3:
		var since := now - 11 + i
		state.guests.append({"id": 8 + i, "name": "Novák", "archetype": "family",
			"status": "active", "party_size": 4, "mood": 72.0, "needs": {},
			"activity": {"kind": "visit", "target_key": KEY, "start": since, "arrive": since, "end": now + 300}})
	var anchor := Node3D.new()
	anchor.set_meta("grid_origin", Vector2i(6, 6))
	anchor.set_meta("building_type", "pub")
	preload("res://scripts/building_models.gd").new().build("pub", anchor, 4.0, Vector2i(2, 2))
	add_child(anchor)
	_room = ROOM.new()
	_room.kind = "pub"
	add_child(_room)
	_room.door_ready(anchor)
	_room.open_service("pub")
	_room.set_upkeep_target(Vector2i(6, 6), "pub")
	# The pointer left at the edge by the previous click must not
	# rotate the camera away from a newly opened station.
	preload("res://scripts/business/station3d.gd").debug_mouse = Vector2.ZERO
	_room._open_station("tap")
	await get_tree().create_timer(1.25).timeout
	await _round(bar)
	_room.close_service()
	await get_tree().process_frame
	print("RAIL CHECK: ", "PASS" if _errors == 0 else "FAIL", " (", _errors, " errors)")
	get_tree().quit(int(_errors != 0))


func _round(bar: Node) -> void:
	var tap = _room._stations.get("tap")
	if tap == null or tap._rail == null:
		_expect(false, "tap opens")
		return
	var rail = tap._rail
	var orders: Array = tap.tickets()
	print("RAIL size=", orders.size(), " tabs=", rail._cards.size(), " line=", bar.keg(KEY).line)
	if orders.size() < 11 or rail._cards.size() != 10:
		_expect(false, "rush")
		return
	_expect(absf(tap._look.yaw_deg) < 0.1, "stationary pointer on entry")
	await _photo("rush")
	var first: Dictionary = tap.big_ticket()
	for id in rail._cards:
		var at: Vector2 = tap.camera.unproject_position(rail._cards[id].spr.global_position)
		_expect(tap.rail_ticket_at(at) == id, "pick " + id)
	var slot := str(rail._cards.keys()[1])
	var cam: Camera3D = tap.camera
	var spr: Sprite3D = rail._cards[slot].spr
	var uv := cam.unproject_position(spr.global_position) / Vector2(_room._viewport.size)
	tap.debug_mouse_at(uv)
	await get_tree().create_timer(0.13).timeout
	_expect(rail._hot == slot, "hover over the second guest")
	await _photo("hover")
	_mouse(true, uv)
	_mouse(false, uv)
	await get_tree().create_timer(0.4).timeout
	var picked: Dictionary = tap.big_ticket()
	_expect(picked.id != first.id and rail._active == slot and rail._cards[slot].t.picked, "pick second")
	_expect(rail.mark(picked) == rail.mark(rail._cards[slot].t), "same mark on the large slip")
	await _photo("picked")
	var last: Dictionary = orders.back()
	var flip: Sprite3D = rail._cards[rail.NEXT].spr
	uv = cam.unproject_position(flip.global_position) / Vector2(_room._viewport.size)
	_mouse(true, uv)
	_mouse(false, uv)
	await get_tree().create_timer(0.5).timeout
	await _photo("more")
	var last_tab := str(last.id).get_slice("/", 0)
	if not rail._cards.has(last_tab):
		_expect(false, "last guest reachable by page tab")
		return
	var late: Sprite3D = rail._cards[last_tab].spr
	uv = cam.unproject_position(late.global_position) / Vector2(_room._viewport.size)
	_mouse(true, uv)
	_mouse(false, uv)
	await get_tree().create_timer(0.55).timeout
	_expect(rail._cards.has(rail._active) and tap.big_ticket().id == last.id, "keep a late pick visible")
	await _photo("late")
	var lever: Rect2 = tap._screen_rect(tap._handle)
	uv = lever.get_center() / Vector2(_room._viewport.size)
	tap.debug_mouse_at(uv)
	await get_tree().create_timer(0.15).timeout
	print("RAIL lever=", uv, " hover=", tap.hovered(), " box=", lever, " cam=", cam.global_position, " at=", tap._handle.global_position)
	_expect(tap.hovered() == "handle", "on the lever")
	_expect(lever.has_area() and uv.x > 0.15 and uv.x < 0.85, "lever in view")
	_expect(lever.position.y * 240.0 / _room._viewport.size.y > 55.0, "entire lever clear of the sixth guest")
	_mouse(true, uv)
	var elapsed := 0.0
	while tap._beer + tap._foam < 0.94 and elapsed < 6.0:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	_mouse(false, uv)
	await get_tree().create_timer(0.3).timeout
	await _photo("rim")
	_expect(tap.serve_ready(), "full mug")
	var before := int(bar.keg(KEY).line)
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	_room._station_input(e, "tap")
	await get_tree().create_timer(0.6).timeout
	await _photo("served")
	_expect(bar.keg(KEY).line == before - 1, "one pint")
	_expect(bar.strokes(KEY, last.visit, last.member) == 1, "a stroke on the right tab")
	await get_tree().create_timer(1.8).timeout
	uv = cam.unproject_position(flip.global_position) / Vector2(_room._viewport.size)
	_mouse(true, uv)
	_mouse(false, uv)
	await get_tree().create_timer(0.5).timeout
	await _photo("stroke")
	_expect(rail._cards.has(last_tab) and rail._cards[last_tab].t.strokes == 1, "stroke visible after changing pages")
	tap.debug_mouse_free()


func _mouse(down: bool, uv: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = get_viewport().get_visible_rect().size * uv
	_room._station_input(ev, "tap")


func _photo(label: String) -> void:
	if _out != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out.path_join(label + ".png"))


func _expect(pass_test: bool, label: String) -> void:
	if not pass_test:
		print("RAIL miss ", label)
		_errors += 1
