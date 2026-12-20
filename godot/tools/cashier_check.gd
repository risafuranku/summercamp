extends Node3D

## Two customers at the Jednota till. Work through the station pointer,
## including taking money off the mat and holding a denomination down.
## --out=<dir> takes pictures on a hidden desktop.
const ROOM := preload("res://scripts/service_interior.gd")
const SHOP := preload("res://scripts/jednota/jednota.gd")
const RULES := preload("res://core/systems/jednota_rules.gd")
const LANG := preload("res://scripts/lang.gd")
const KEY := "6:6"
var _station := "till"
var _room: ROOM
var _out := ""
var _errors := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			LANG.apply(arg.trim_prefix("--lang="))
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.trim_prefix("--out=")
	if "--full-hd" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		# A hidden desktop can clamp the launcher's --resolution to 720p.
		get_window().mode = Window.MODE_WINDOWED
		await get_tree().process_frame
		get_window().borderless = true
		get_window().size = Vector2i(1920, 1080)
		# Standalone shop lacks Main._apply_integer_canvas_scale.
		get_window().content_scale_size = Vector2i(1920, 1080)
		for frame in 8:
			await get_tree().process_frame
		_expect(get_viewport().get_visible_rect().size == Vector2(1920, 1080), "Full HD canvas")
	await get_tree().process_frame
	await get_tree().process_frame
	GuestManager._last_known_day = 3
	GuestManager._last_known_hour = 10
	GuestManager._last_known_minute = 0
	var state = CoreRoot.get_state()
	state.grid.occupy_cell(Vector2i(6, 6), "vecerka", "vecerka_6_6", Vector2i(6, 6))
	var shop = SHOP.of(get_tree())
	shop.set_process(false)
	CoreRoot.actions.biz_site(KEY, "vecerka")
	var now := SHOP.now_min()
	# Put a big basket and an exact payment in that order. The actual
	# guest's choice of note depends on the visit ID.
	for i in 2:
		var items := ["bread", "milk", "salami", "roll", "sweets"] if i == 0 else ["cigs", "veg"]
		var since := now - 11 + i
		var id := 80 + i * 40
		var visit := "%d@%d" % [id, since]
		while (RULES.pay_with(RULES.total_of(items), visit) == 0) != (i == 1):
			id += 1
			visit = "%d@%d" % [id, since]
		var who := "Lenka" if i == 0 else "Pepa"
		state.guests.append({"id": id, "name": who, "archetype": "picker" if i == 0 else "tramp", "status": "active",
			"sprite_path": "res://assets/textury/npc/host_pensioner.png" if i == 0 else "res://assets/textury/npc/host_tramp.png",
			"party_size": 1, "mood": 72.0, "needs": {}, "activity": {"kind": "visit",
			"target_key": KEY, "start": since, "arrive": since, "end": now + 300}})
		GuestManager._last_known_minute = i
		shop.act(KEY, "picked", [visit, items, 0, who])
	var anchor := Node3D.new()
	anchor.set_meta("grid_origin", Vector2i(6, 6))
	anchor.set_meta("building_type", "vecerka")
	preload("res://scripts/building_models.gd").new().build("vecerka", anchor, 4.0, Vector2i(3, 3))
	add_child(anchor)
	anchor.rotation.y = PI / 2.0
	_room = ROOM.new()
	_room.kind = "vecerka"
	add_child(_room)
	_room.door_ready(anchor)
	_room.open_service("vecerka")
	_room.set_upkeep_target(Vector2i(6, 6), "vecerka")
	# The pointer left at the edge by the previous click must not
	# rotate the camera away from a newly opened station.
	preload("res://scripts/business/station3d.gd").debug_mouse = Vector2.ZERO
	_room._open_station(_station)
	await get_tree().create_timer(1.25).timeout
	await _round(shop)
	_room.close_service()
	_room.queue_free()
	anchor.queue_free()
	await get_tree().create_timer(0.7).timeout
	print("DELI CHECK: " if _station == "deli" else "CASHIER CHECK: ", "PASS" if _errors == 0 else "FAIL", " (", _errors, " errors)")
	get_tree().quit(int(_errors != 0))


func _round(shop) -> void:
	var till = _room._stations.get("till")
	if till == null or till.first().is_empty():
		_expect(false, "till opens")
		return
	var order: Dictionary = till.first()
	print("CASHIER order ", order)
	print("CASHIER camera ", till.camera.fov, " view ", _room._viewport.size, " window ", get_viewport().get_visible_rect().size)
	if DisplayServer.get_name() == "headless":
		# The dummy renderer projects to a square. See the whole worktop.
		till.camera.fov = 98
	var lead := false
	for person in _room._life._people.values():
		if str(person.visit) == order.visit:
			var face = _room._life._fig(person.sprite)
			lead = person.state == "seat" and person.get("queue", -1) == 0 and face != null and face._sector == 0
	_expect(lead, "at the counter already and facing the cashier")
	await _photo("basket")
	for i in order.items.size():
		var uv := _at(till, till.ITEM_SPOTS[i])
		if i == 1:
			# No idle frame between hovering the previous item and
			# hitting the next one.
			_mouse(true, uv)
			_mouse(false, uv)
			await get_tree().process_frame
			await get_tree().process_frame
		else:
			await _click(till, uv, "item:%d" % i)
		_expect(i in till.first().rung, "correct scan %d" % i)
		if i == 2:
			await _photo("scan")
	await get_tree().create_timer(0.55).timeout
	await _photo("pay")
	_expect(till.all_rung(till.first()), "scanned every item")
	_expect(till._display.text == ("220" if LANG.is_czech() else "22"), "display on total")
	await _click(till, _at(till, till.MAT_AT), "paid")
	var bill: Dictionary = till.first()
	print("CASHIER paid ", bill)
	_expect(till.money_taken(bill), "took the note")
	if not till.money_taken(bill):
		return
	_expect(till._display.text == ("280" if LANG.is_czech() else "28"), "display on change")
	await _photo("change")
	var one := _at(till, till.DRAWER[0][1].get_center())
	var miss := _at(till, till.SCALE_AT)
	_mouse(true, one)
	till.debug_mouse_at(miss)
	await get_tree().create_timer(0.6).timeout
	_mouse(false, miss)
	_expect(till.first().mat.is_empty(), "drag off cancels the hold")
	_mouse(true, one)
	_mouse(false, _at(till, till.MAT_AT))
	await get_tree().create_timer(0.1).timeout
	_expect(till.first().mat == [1], "drop on the mat between frames")
	await _click(till, _at(till, till._mat_place(0, 1)), "back:0")
	_expect(till.first().mat.is_empty(), "take back one wrong coin")
	var tens := _at(till, till.DRAWER[3][1].get_center())
	await _click(till, tens, "c:10", 1.15)
	var mat: Array = till.first().mat
	print("CASHIER held ", mat, " display ", till._display.text)
	_expect(mat == [10, 10], "hold to count tens, stop short of passing the due amount")
	_expect(till._display.text == ("80" if LANG.is_czech() else "8"), "display counts down")
	await _photo("tens")
	for i in [2, 1, 0]:
		await _click(till, _at(till, till.DRAWER[i][1].get_center()), "c:%d" % int(till.DRAWER[i][0]))
	await _photo("counted")
	_expect(till.serve_ready() and till._display.text == "0", "exact change")
	if till.serve_ready():
		var e := InputEventKey.new()
		e.pressed = true
		e.keycode = KEY_SPACE
		e.physical_keycode = KEY_SPACE
		_room._station_input(e, "till")
		await get_tree().create_timer(0.5).timeout
		await _photo("paid")
	_expect(shop.tickets(KEY).size() == 1, "one basket paid")
	if shop.tickets(KEY).size() == 1:
		_expect(till.first().due == 0 and till.first().rung.is_empty(), "fresh exact payment")
		await _click(till, _at(till, till.CIGS.get_center()), "cigs")
		_expect(till._items[0].visible, "pack on counter")
		await _click(till, _at(till, till.ITEM_SPOTS[0]), "item:0")
		await _click(till, _at(till, till.ITEM_SPOTS[1]), "item:1")
		await get_tree().create_timer(0.55).timeout
		await _photo("right")
		await _click(till, _at(till, till.MAT_AT), "paid")
		_expect(shop.tickets(KEY).is_empty() and shop.site(KEY).served.size() == 2, "right money taken once")
		_expect(till._display.text == "" and till._fetched.is_empty(), "reset everything")
	till.debug_mouse_free()


func _at(till, at: Vector2) -> Vector2:
	return till.view_point(at) / Vector2(_room._viewport.size)


func _click(till, uv: Vector2, target: String, hold := 0.0) -> void:
	_expect(Rect2(0, 0, 1, 1).has_point(uv), "target on screen " + target)
	till.debug_mouse_at(uv)
	await get_tree().create_timer(0.13).timeout
	print("CASHIER ", target, " ", uv, " got ", till.hovered())
	_expect(till.hovered() == target, "hover " + target)
	_mouse(true, uv)
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	_mouse(false, uv)
	await get_tree().create_timer(0.16).timeout


func _mouse(down: bool, uv: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = get_viewport().get_visible_rect().size * uv
	_room._station_input(ev, _station)


func _photo(label: String) -> void:
	if _out != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out.path_join(label + ".png"))


func _expect(pass_test: bool, label: String) -> void:
	if not pass_test:
		print("CASHIER miss ", label)
		_errors += 1
