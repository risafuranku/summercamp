extends "res://tools/shot_driver.gd"

const TRIP := "_interior_manager.town_trip()"
const ROOM := TRIP + "._room"
const SELF := "get_tree().root.get_node('FieldCheck')"
var pump
var _pump_wallet := 0
var _settlements := 0
var _key_rect := Rect2()
var _wallet := 0
var _items: Array = []


func _pump() -> void:
	pump = load("res://scripts/town/pump_closeup.gd").new()
	_main._screen.add_child(pump)
	var job = load("res://scripts/town/pump_job.gd").new()
	pump.add_child(job)
	job.set_process(false)
	_pump_wallet = CoreRoot.get_money()
	job.paid.connect(func(amount: int, _line: String):
		_settlements += 1
		_pump_wallet += amount
		if CoreRoot.get_money() != _pump_wallet:
			push_error("FIELD pump settlement did not match wallet"))
	pump.served.connect(job._pay)
	pump.start({"fuel": "natural", "kind": "litres", "amount": 10, "tank": 28, "who": "Karel"})


func _ready() -> void:
	super._ready()
	if "--full-hd" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_WINDOWED
		get_window().borderless = true
		get_window().size = Vector2i(1920, 1080)
	_steps = [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "debug_jump_to(1, 10.0)"], ["eval", TRIP + "._ensure_town()"],
		["eval", TRIP + "._put_player(" + TRIP + "._town.arrive_spot())"], ["wait", 4.5], ["shot", "street"],
		["eval", "_pda.set('force_open', true)"], ["wait", 0.6],
		["eval", "_pda._os.open_app('map')"], ["wait", 0.6], ["shot", "region"],
		["eval", SELF + "._area_test()"], ["wait", 0.6], ["shot", "street_motel"],
		["eval", "_pda._os.app_node('map').press('mode:line')"], ["wait", 0.5], ["shot", "line"],
		["eval", SELF + "._region_test()"], ["wait", 0.45],
		["eval", "_pda.set('force_open', false)"], ["wait", 0.6], ["shot", "street_pin"],
		["eval", TRIP + "._open_room('jednota')"], ["wait", 2.0], ["shot", "shop"],
		["eval", ROOM + "._clicked('bread')"], ["eval", ROOM + "._clicked('candle')"],
		["eval", ROOM + "._clicked('matches')"], ["wait", 1.8], ["shot", "bread"],
		["eval", SELF + "._last_pocket()"], ["wait", 0.5], ["shot", "pocket"],
		["eval", SELF + "._return_one()"], ["wait", 0.6],
		["eval", ROOM + "._counter.bill_hit(" + ROOM + "._counter._bill_pay.get_center())"],
		["wait", 2.7], ["shot", "pay"],
		["eval", SELF + "._coin()"], ["wait", 0.65], ["shot", "coin"],
		["eval", SELF + "._count_cash()"],
		["until", ROOM + "._counter._on.is_empty()", 12], ["wait", 0.6], ["shot", "paid"],
		["eval", SELF + "._check_paid()"],
		["eval", ROOM + ".close()"], ["wait", 0.8],
		["eval", SELF + "._pump()"], ["wait", 1.0], ["shot", "pump"],
		["eval", SELF + "._pump_click(Vector2(106, 115))"], ["wait", 0.7], ["shot", "nozzle"],
		["eval", SELF + "._pump_test()"], ["wait", 0.7], ["shot", "fill"],
		["eval", SELF + "._pump_click(Vector2(250, 208))"], ["wait", 0.45], ["shot", "tip"],
		["eval", SELF + "._pump_variants()"], ["wait", 0.55], ["shot", "money_order"],
		["eval", SELF + "._pump_click(Vector2(250, 208))"], ["wait", 2.3],
		["eval", "debug_jump_to(1, 19.25)"], ["wait", 0.5],
		["eval", TRIP + "._open_room('motel')"], ["wait", 2.0], ["shot", "desk"],
		["eval", SELF + "._hit('desk')"], ["wait", 2.8], ["shot", "keys"],
		["eval", SELF + "._hit('key4')"], ["wait", 1.4], ["shot", "key"],
		["eval", SELF + "._hit('key4')"], ["wait", 1.2], ["shot", "rent"],
		["eval", SELF + "._hit('stay')"], ["wait", 4.8], ["shot", "hall"],
		["until", ROOM + ".place == 'motel_room'", 14], ["wait", 3.2], ["shot", "room"],
		["eval", SELF + "._walk_checks()"], ["eval", SELF + "._room_test()"],
		["wait", 3.0], ["shot", "tv"], ["eval", SELF + "._check_tv()"],
		["eval", SELF + "._hit('bathdoor')"], ["wait", 5.2], ["shot", "bath"],
		["eval", SELF + "._hit('bathswitch')"], ["wait", 2.4], ["shot", "lit"],
		["eval", SELF + "._hit('tap')"], ["wait", 0.6],
		["eval", SELF + "._bath_check()"], ["eval", SELF + "._hit('tap')"], ["wait", 0.6],
		["eval", SELF + "._hit('bathdoor')"], ["wait", 1.9],
		["eval", SELF + "._hit('door')"], ["wait", 5.5], ["shot", "back"],
		["eval", ROOM + ".close()"], ["wait", 1.0],
	]
	if "--town" not in OS.get_cmdline_user_args():
		_steps.resize(6)
		_steps.append_array([
			["player", 14, 8, 0.0], ["wait", 3.2], ["shot", "edge"],
			["eval", "_pda.set('force_open', true)"], ["wait", 0.6],
			["eval", "_pda._os.open_app('tasks')"], ["wait", 0.5], ["shot", "tasks"],
			["eval", SELF + "._tap_job()"], ["wait", 0.6], ["eval", SELF + "._check_frame(false)"], ["shot", "map"],
			["eval", SELF + "._check_pan()"], ["until", SELF + "._pan_done", 12], ["wait", 0.2], ["shot", "panned"],
			["eval", "_pda._os.app_node('map').press('zoom')"], ["wait", 0.65], ["shot", "detail"],
			["eval", "_pda.set('force_open', false)"], ["wait", 0.8], ["shot", "compass"],
			["eval", SELF + "._guide_checks()"], ["wait", 0.8],
			["eval", SELF + "._build()"], ["wait", 4.5],
			["eval", "_pda.set('force_open', true)"], ["wait", 0.7],
			["eval", "_pda._os.open_app('tasks')"], ["wait", 0.6], ["shot", "work"], ["eval", SELF + "._check_keys()"],
			["eval", SELF + "._tap_job()"], ["wait", 0.6], ["eval", SELF + "._check_frame(true)"], ["shot", "busy"],
			["eval", SELF + "._next_pin()"], ["wait", 0.6], ["eval", SELF + "._check_frame(true)"], ["shot", "next_pin"],
			["eval", "_pda._os.app_node('map').press('zoom')"], ["wait", 0.6], ["shot", "close"],
			["eval", "_pda._os.app_node('map').press('frame')"], ["wait", 0.3], ["eval", SELF + "._check_frame(true)"],
			["eval", SELF + "._tap_key('tasks')"], ["wait", 0.5], ["eval", SELF + "._check_return()"], ["shot", "return"],
			["eval", SELF + "._arrivals()"], ["wait", 0.3], ["shot", "journal"],
			["eval", SELF + "._pick_party()"], ["wait", 0.4], ["shot", "party"],
			["eval", SELF + "._return_to_party()"], ["wait", 0.4], ["shot", "journal_back"],
			["eval", SELF + "._room_keys()"],
			["eval", "_pda.set('force_open', false)"], ["wait", 0.6],
		])


var _pan_done := false
var _log_id := ""
var _queue := [
	{"id": 871, "name": "Novákovi", "party_size": 4, "at_gate": true, "patience_left": 25, "rooms": []},
	{"id": 872, "name": "Veselí", "party_size": 2, "at_gate": true, "patience_left": 18, "rooms": []},
]


func _stylus(at: Vector2, down = null) -> void:
	var os = _main._pda._os
	if down == null:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		os._gui_input(motion)
	else:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = down
		os._gui_input(event)


func _check_pan() -> void:
	if "--full-hd" in OS.get_cmdline_user_args() and get_viewport().get_visible_rect().size != Vector2(1920, 1080):
		push_error("FIELD Full HD canvas clamped")
	var os = _main._pda._os
	var map = os.app_node("map")
	var paper = map._paper
	var pin: String = os.guide.target.get("id", "")
	var center: Vector2 = map._view.get_center()
	var start: Vector2 = map._plan.position
	var direction := 1.0 if start.x < map._view.position.x - 24 else -1.0
	_stylus(center, true)
	await get_tree().process_frame
	var moves := 0
	for i in [5, 10, 15, 20]:
		_stylus(center + Vector2(direction * i, 0))
		await get_tree().process_frame
		if absf(map._plan.position.x - start.x - direction * i) < 1:
			moves += 1
	var pan: Vector2 = map._focus
	_stylus(center + Vector2(999, 0))
	await get_tree().process_frame
	_stylus(center + Vector2(994, 0))
	await get_tree().process_frame
	if absf(map._view.position.x - map._plan.position.x - 5) > 0.5:
		push_error("FIELD stuck at the paper edge")
	_stylus(center + Vector2(994, 0), false)
	_stylus(center, true)
	_stylus(center + Vector2(-12, 0), false)
	if not map._dragged:
		push_error("FIELD fast drag dropped a pin")
	map._focus = pan
	os.queue_redraw()
	if moves != 4 or map._paper != paper or os.guide.target.get("id", "") != pin:
		push_error("FIELD map drag skipped frames, baked again or moved the pin")
	print("FIELD pan ", moves, "/4 live, same paper ", map._paper == paper)
	_pan_done = true


func _arrivals() -> void:
	if not _pan_done:
		push_error("FIELD pan probe missing")
	# Two callers during one poll, a separate repair with a journal alias.
	_main._arrivals_poll = 30.0
	var pda = _main._pda
	pda.reset_notices()
	var os = pda._os
	var inbox = os.app_node("inbox")
	for party in _queue:
		_main._hud_manager.push_pager("%s is at reception." % party.name, 0, "arrivals", "guest:%d" % party.id)
	var repair := {"id": "l14:8", "kind": "lamp", "cat": "work", "word": "Lamp", "fix": "14:8"}
	os.guide.sync(_main, [repair], _queue, {}, {}, "10:00")
	inbox.add(tr("Broken down"), 2, "repair", "10:00", "fix:14:8")
	print("FIELD messages ", inbox.messages.size(), " unread ", os.unread())
	if inbox.messages.size() != 3 or os.unread() != 3:
		push_error("FIELD simultaneous arrivals collapsed or repair counted twice")
	_log_id = inbox.messages.back().id
	os.open_app("inbox")


func _pick_party() -> void:
	var os = _main._pda._os
	var inbox = os.app_node("inbox")
	if inbox.messages[0].read and not os.guide.live["l14:8"].read:
		push_error("FIELD repair read only in one tab")
	for h in os._hits:
		if h[0] == "show:" + _log_id:
			_stylus(h[1].get_center(), true)
			_stylus(h[1].get_center(), false)
			break
	_queue[0].patience_left = 20
	os.guide.sync(_main, [], _queue, {}, {}, "10:05")
	if os.guide.target.get("id", "") != "guest:871" or not str(os.guide.target.get("detail", "")).contains("20 min"):
		push_error("FIELD wrong party or stale countdown")


func _return_to_party() -> void:
	var os = _main._pda._os
	var inbox = os.app_node("inbox")
	# Force a page change on the taller 1080p LCD as well.
	for i in 16:
		inbox.add(tr("Goods"), 0, "", "10:06")
	_tap_key("inbox")


func _room_keys() -> void:
	var os = _main._pda._os
	var inbox = os.app_node("inbox")
	var found: bool = os._hits.any(func(h): return h[0] == "show:" + _log_id)
	if os.app != "inbox" or not found or inbox._page == 0:
		push_error("FIELD lost the original journal message")
	os.guide.sync(_main, [], [_queue[1]], {}, {}, "10:10")
	if not os.guide.target.is_empty() or not os.guide.route.is_empty() or not os.guide.live.has("guest:872"):
		push_error("FIELD stale desk pin after check-in")
	print("FIELD party returned ", found, " page ", inbox._page + 1, ", still waiting ", os.guide.live.keys())
	var map = os.app_node("map")
	os.open_app("map")
	map.press("pick:guest:872")
	var before: int = inbox.unread()
	inbox.add(tr("Reception"), 0, "arrivals", "10:11", "guest:872")
	if inbox.unread() != before + 1:
		push_error("FIELD repeat call hidden by a read row")
	map.press("pick:guest:872")
	os.guide.sync(_main, [], [], {}, {}, "10:12")
	if not inbox.messages.front().read or inbox.unread() != before:
		push_error("FIELD old journal call revived after check-in")
	print("FIELD follow-up ", before, " + 1, after map ", inbox.unread())
	_main._arrivals_poll = 0.0


func _area_test() -> void:
	var os = _main._pda._os
	var trip = _main._interior_manager.town_trip()
	var map = os.app_node("map")
	if not map._area or not map._roads.street or trip.next_home() <= trip.abs_hour() or trip.TIMES.hm(trip.next_home()) != "10:22":
		push_error("FIELD missing town detail or next public bus")
	var labels := {}
	for hit in os._hits:
		if str(hit[0]).begins_with("area:") and not labels.has(hit[0]):
			labels[hit[0]] = hit[1].get_center()
	if labels.size() < 6 or not labels.has("area:4"):
		push_error("FIELD missing stops or services")
		return
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = labels["area:4"]
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		os._gui_input(e)
	if os.guide.target.get("door", "") != "motel" or os.guide.route.size() < 3 or not os.guide._on_street:
		push_error("FIELD motel pin or pavement missing")
	else:
		print("FIELD town ", labels.size(), " places, bus ", trip.next_home(), " walk ", os.guide.route.size())


func _region_test() -> void:
	var os = _main._pda._os
	var map = os.app_node("map")
	var frame: Rect2 = map._roads._frame
	if not map._area or os._hit_at(frame.position + Vector2(1, 1)) == "paper":
		push_error("FIELD missing area map")
	var point: Vector2 = map._roads._at(Vector2(os.main._player.global_position.x, os.main._player.global_position.z))
	if os._hit_at(point) != "area:3":
		push_error("FIELD bus stop cannot be picked")
	map.press("area:4")
	map.tap(map._view.get_center())
	if os.guide.target.get("door", "") != "motel":
		push_error("FIELD empty road replaced the selected door")
	else:
		print("FIELD area pin and bus stop")


func _build() -> void:
	CoreRoot.apply_changes({"money": 200000})
	var fixture = load("res://tools/provoz_check.gd").new()
	fixture._main = _main
	fixture.camp()
	fixture.free()


func _tap_job() -> void:
	var os = _main._pda._os
	for hit in os._hits:
		if str(hit[0]).begins_with("show:"):
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.position = hit[1].get_center()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				os._gui_input(e)
			print("FIELD tap ", hit[0], " -> ", os.app, " ", os.guide.target, " route ", os.guide.route.size())
			return
	push_error("FIELD missing live card")


## Every app one tap from any other, its key on the glass (22. 12.).
func _check_keys() -> void:
	var os = _main._pda._os
	for id in os.KEYS:
		_tap_key(id)
		if os.app != id:
			push_error("FIELD the key of %s does not open it" % id)
	_tap_key("tasks")


func _tap_key(id: String) -> void:
	var os = _main._pda._os
	for hit in os._hits:
		if hit[0] == "app:" + id:
			if not Rect2(Vector2.ZERO, os.lcd).encloses(hit[1]):
				push_error("FIELD key off the glass")
			_stylus(hit[1].get_center(), true)
			_stylus(hit[1].get_center(), false)
			return
	push_error("FIELD no key for " + id)


var _wanted_pin := ""


func _check_frame(many: bool) -> void:
	var os = _main._pda._os
	var map = os.app_node("map")
	if os.guide.target.is_empty() or not map._zoom:
		push_error("FIELD call did not open a close view")
		return
	for p in os.guide.route:
		if not map._view.has_point(map._world(p)):
			push_error("FIELD walk runs off the glass")
	if _wanted_pin != "" and os.guide.target.id != _wanted_pin:
		push_error("FIELD wrong destination after cycling")
	var count := 0
	for hit in os._hits:
		if str(hit[0]).begins_with("pick:"):
			count += 1
			if not Rect2(Vector2.ZERO, os.lcd).encloses(hit[1]):
				push_error("FIELD arrows off the glass")
	if many and count != 2:
		push_error("FIELD cannot step through the calls")
	print("FIELD route ", os.guide.target.title, " legs ", os.guide.route.size(), " arrows ", count)


func _next_pin() -> void:
	var os = _main._pda._os
	for hit in os._hits:
		if str(hit[0]).begins_with("pick:") and hit[1].position.x > 10:
			_wanted_pin = str(hit[0]).substr(5)
			if _wanted_pin == os.guide.target.id:
				push_error("FIELD next call is the same")
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.position = hit[1].get_center()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				os._gui_input(e)
			return
	push_error("FIELD no next arrow")


func _check_return() -> void:
	var os = _main._pda._os
	var hit := false
	for region in os._hits:
		hit = hit or region[0] == "show:" + _wanted_pin
	if os.app != "tasks" or not hit:
		push_error("FIELD lost the tracked job on the board")
	var staff = load("res://scripts/staff/staff_runtime.gd").new()
	staff._astar.region = Rect2i(0, 0, 5, 5)
	staff._astar.update()
	staff._astar.set_point_solid(Vector2i(2, 2))
	for side in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		var origin := Vector2i(2, 2)
		if staff._open_cell(origin, origin + side * 2) != origin + side:
			push_error("FIELD far side of the door")
	staff.free()
	print("FIELD back to ", _wanted_pin, " page ", os.app_node("tasks")._page + 1)


func _guide_checks() -> void:
	var os = _main._pda._os
	var guide = os.guide
	var hud = _main._hud_manager
	var compass = hud._hint_root.get_node("Compass")
	if hud._hint_root.has_node("ObjectiveMarker") or compass._caption != str(guide.target.title).to_upper():
		push_error("FIELD duplicate marker or missing compass label")
	if guide.target.is_empty() or os.app != "map" or guide.route.size() < 2:
		push_error("FIELD no pin after live card")
	var fixture = load("res://scripts/pda/field_guide.gd").new()
	var ev := {"id": "d44", "kind": "noise", "cat": "day", "word": "Noise", "pos": Vector3.ZERO, "left": 0.7}
	var fresh: bool = fixture.sync(_main, [ev], [], {}, {}, "10:00")
	fixture.pin(fixture.live.d44)
	ev.left = 0.2
	ev.pos = Vector3(3, 0, 0)
	if not fresh or fixture.sync(_main, [ev], [], {}, {}, "10:10") or fixture.target.pos != ev.pos:
		push_error("FIELD duplicate buzz / stale position")
	fixture.sync(_main, [], [], {}, {}, "10:20")
	if not fixture.target.is_empty() or not fixture.route.is_empty():
		push_error("FIELD resolved pin")
	# What somebody on shift has in hand is on the board and silent; left to the warden it is
	# news, once.
	ev.who = "Milan"
	var hush: bool = not fixture.sync(_main, [ev], [], {}, {}, "10:30") and fixture.live.d44.read and fixture.live.d44.group == "taken"
	ev.who = ""
	var told: bool = fixture.sync(_main, [ev], [], {}, {}, "10:40") and not fixture.live.d44.read
	ev.who = "Milan"
	fixture.sync(_main, [ev], [], {}, {}, "10:50")
	ev.who = ""
	if not hush or not told or fixture.sync(_main, [ev], [], {}, {}, "11:00"):
		push_error("FIELD the staff's job buzzed, or the warden's did not once")
	os.app_node("map").press("clear")
	os.app_node("map").tap(os.app_node("map")._view.get_center())
	if guide.target.is_empty():
		push_error("FIELD map pin")
	_main._pda.reset_notices()
	if not guide.target.is_empty() or not guide.live.is_empty() or os.app_node("inbox").unread() != 0:
		push_error("FIELD notifications survived reset")
	# With the PDA clear, only Vera's current step can point us somewhere.
	var saved: Array = [hud._objective, hud._waypoint_pos, hud._waypoint_label]
	hud.set_objective({"title": "Vera", "text": "Old cabin"})
	hud.set_waypoint(hud._active_camera().global_position + Vector3(12, 4, 5), "Old cabin")
	compass._process(0.0)
	if compass._distance != 13 or compass._caption != tr("Old cabin").to_upper():
		push_error("FIELD checklist did not return after clearing the map")
	hud.clear_waypoint()
	compass._process(0.0)
	if compass._distance != -1:
		push_error("FIELD stray call on the compass")
	hud.set_objective(saved[0])
	hud.set_waypoint(saved[1], saved[2])
	print("FIELD checked live, moving, resolved, manual pins, checklist and reset")


func _room():
	return _main._interior_manager.town_trip()._room


func _hit(id: String) -> void:
	var room = _room()
	for link in room._controls._links:
		if link[1] == id:
			if id == "key4":
				if _key_rect.has_area() and link[0] != _key_rect:
					push_error("FIELD confirmation moved under the cursor")
				_key_rect = link[0]
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = link[0].get_center()
			room._input(click)
			print("FIELD click ", room.place, " ", id)
			return
	push_error("FIELD missing shortcut " + id + " in " + room.place)


func _room_test() -> void:
	var room = _room()
	if room.place != "motel_room" or int(room._view.n) != 4:
		push_error("FIELD wrong room")
		return
	for k in room._hot:
		if str(k).begins_with("walk:"):
			push_error("FIELD floor spot")
	var tv = room._hot.tv.body
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = room._cam.unproject_position(tv.global_position) * get_viewport().get_visible_rect().size / Vector2(room._vp.size)
	if room._hover_at(click.position) != "tv":
		push_error("FIELD hover missed TV")
	if room._controls._hint("tv") != tr("Turn TV on"):
		push_error("FIELD wrong TV action")
	room._hover = "door"
	room._input(click)


func _bath_check() -> void:
	var room = _room()
	if room.place != "motel_room" or not room._view.bath_on or not room._view.tap_on or room.walker.here != "bath":
		push_error("FIELD bathroom controls pulled us out of the room")
	else:
		print("FIELD back at basin with light and tap on")


func _check_tv() -> void:
	var room = _room()
	if room.place != "motel_room" or not room._view.tv_on:
		push_error("FIELD click missed TV")
	else:
		if room._controls._hint("tv") != tr("Next channel"):
			push_error("FIELD TV action after switch")
		print("FIELD TV targeted directly")


func _money_click(pay, point: Vector2) -> void:
	pay._hover = "count"
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = pay._view.position + point * pay._k
		pay._input(click)


func _coin() -> void:
	var pay = _room()._counter._pay
	for p in pay._pieces:
		var point: Vector2 = p.at + p.size * 0.5
		if p.v == 1 and pay._hotspot_at(point) == "p%d" % pay._pieces.find(p):
			_money_click(pay, point)
			return
	push_error("FIELD missing small coin")


func _count_cash() -> void:
	var pay = _room()._counter._pay
	if pay._sum() != 1:
		push_error("FIELD fast click did not move exactly one coin")
	_money_click(pay, pay.COUNT.get_center())
	if pay._sum() != 2:
		push_error("FIELD wrong balance after counting")


func _check_paid() -> void:
	var shop = _room()._counter
	var bag = _room().get_parent().inventory
	if not shop._on.is_empty() or shop._bill_spent != 2 or CoreRoot.get_money() != _wallet - 2 or not bag.has("bread") or not bag.has("matches"):
		push_error("FIELD incorrect payment")
	else:
		print("FIELD paid exactly two")


func _pump_button(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = pump._view.position + point * pump._k
	pump._input(event)


func _pump_click(point: Vector2) -> void:
	_pump_button(point, true)
	_pump_button(point, false)


func _pump_test() -> void:
	if pump._litres != 0 or pump._held != "natural" or pump._trigger:
		push_error("FIELD picking a nozzle")
	_pump_click(Vector2(175, 115))
	if pump._held != "diesel":
		push_error("FIELD switching grade before fill")
	_pump_click(Vector2(175, 115))
	if pump._held != "" or pump.order.is_empty():
		push_error("FIELD returning unused nozzle")
	_pump_click(Vector2(106, 115))
	_pump_button(Vector2(250, 208), true)
	if not pump._trigger:
		push_error("FIELD missing trigger")
	pump._pump_t = 1.0
	for i in 300:
		pump._dispense(1.0 / 30.0)
		if absf(pump._litres - pump._target()) < 0.03:
			break
	_pump_button(Vector2(250, 208), false)
	if pump._trigger or pump.order.is_empty():
		push_error("FIELD releasing trigger")
	pump.served.connect(func(result: Dictionary):
		if result.tip < 3 or result.fee != 2:
			push_error("FIELD pump settlement")
		else:
			print("FIELD precise fill ", result), CONNECT_ONE_SHOT)


func _pump_variants() -> void:
	var results: Array = []
	pump.served.connect(func(result: Dictionary): results.append(result))
	for kind in ["full", "wrong", "over", "money"]:
		var goal: String = kind if kind in ["full", "money"] else "litres"
		pump.start({"fuel": "special", "kind": goal, "amount": 5, "tank": 18, "who": "Karel"})
		_pump_click(Vector2(175 if kind == "wrong" else 140, 115))
		var fill: Vector2 = pump.FILL.get_center()
		_pump_button(fill, true)
		pump._pump_t = 1.0
		if not pump._trigger:
			push_error("FIELD trigger " + kind)
		for i in 600:
			pump._dispense(1.0 / 30)
			if pump._full or (kind == "wrong" and pump._litres > 0.3):
				break
			if kind == "over" and pump._litres - pump._target() > 0.25:
				break
			if kind == "money" and absf(pump._money() - 5.0) < 0.01:
				break
		if kind == "full" and (not pump._full or pump._litres != 18.0):
			push_error("FIELD tank cutoff")
		if kind != "full" and pump._hotspot_at(fill) != "car":
			push_error("FIELD trigger changed before release " + kind)
		_pump_button(fill, false)
		var litres: float = pump._litres
		pump._tick(0.1)
		if pump._litres != litres or pump._trigger or pump._hotspot_at(fill) != "hang":
			push_error("FIELD did not stop on release " + kind)
		if kind == "money":
			if absf(pump._money() - 5.0) > 0.01:
				push_error("FIELD currency conversion")
			pump.served.connect(func(result: Dictionary):
				if result.fee != 2 or result.tip < 3 or result.fine != 0 or _settlements != 5:
					push_error("FIELD money settlement")
				else:
					print("FIELD money settlement ", result, " wallet verified x", _settlements), CONNECT_ONE_SHOT)
			break
		var before := results.size()
		_pump_click(fill)
		pump._clicked("hang")
		if results.size() != before + 1:
			push_error("FIELD duplicate or missing settlement " + kind)
			return
		var bill: Dictionary = results.back()
		if (kind == "wrong" and (bill.fine != 10 or bill.fee != 0)) or (kind == "over" and (bill.fee != 1 or bill.tip != 0)) or (kind == "full" and (bill.fee != 2 or bill.tip < 3)):
			push_error("FIELD wrong pump payout " + kind)
		print("FIELD pump ", kind, " ", bill)


func _last_pocket() -> void:
	var bag = _room().get_parent().inventory
	_items = bag.items
	bag.items = []
	for i in range(bag.COLS * bag.ROWS - 1):
		bag.items.append({"id": "candle", "x": i % bag.COLS, "y": floori(float(i) / bag.COLS), "r": false, "n": 1})


func _return_one() -> void:
	var shop = _room()._counter
	var one: bool = shop._fit_total == 1 and shop._fit_slots.size() == 1 and shop._fit_slots.has(shop._on[0].slot)
	_room().get_parent().inventory.items = _items
	shop._quote()
	if not one or shop._fit_total != 3:
		push_error("FIELD receipt ignored free bag space")
	_wallet = CoreRoot.get_money()
	if shop._bill_rows.size() != 3:
		push_error("FIELD receipt rows")
		return
	shop.bill_hit(shop._bill_rows[1][0].get_center())
	if shop._on.size() != 2 or shop._on[1].id != "matches":
		push_error("FIELD wrong return")


## Sample the real room's routes at a fixed timestep, even on a busy machine.
class WalkProbe extends Node:
	var _look = preload("res://scripts/interior_look.gd").new()
	var _cam := Node3D.new()
	var walker
	var _base_rot := Vector3.ZERO
	var place := "motel_room"


func _walk_checks() -> void:
	var real = _room().walker
	var probe := WalkProbe.new()
	add_child(probe)
	probe.add_child(probe._cam)
	var walk = preload("res://scripts/town/room_walk.gd").new(probe, real.spots, real.ways, "room", "")
	for fps in [30, 60, 120]:
		var routes := 0
		var worst := 0.0
		var who := ""
		var worst_pitch := 0.0
		var seconds := 0.0
		var travel := 0.0
		for a in ["entry", "room", "door", "bath", "bedfoot", "window", "tv"]:
			for b in ["room", "door", "bedfoot", "window", "tv"]:
				if a == b or not walk.spots.has(a) or not walk.spots.has(b):
					continue
				walk.put(a)
				walk.go(b)
				var tw: Tween = walk._tw
				tw.pause()
				routes += 1
				var frames := 0
				while walk.busy and frames < fps * 12:
					var was := probe._base_rot
					tw.custom_step(1.0 / fps)
					var angle := absf(rad_to_deg(angle_difference(was.y, probe._base_rot.y)))
					travel += angle
					if angle * fps > worst:
						worst = angle * fps
						who = a + "-" + b
					worst_pitch = maxf(worst_pitch, absf(rad_to_deg(was.x - probe._base_rot.x)) * fps)
					frames += 1
				seconds += float(frames) / fps
				if walk.busy or probe._cam.position.distance_to(walk.at_pos(b)) > 0.01 or absf(angle_difference(probe._base_rot.y, walk.at_rot(b).y)) > 0.001:
					push_error("FIELD walk ended off target " + a + "/" + b)
		if routes != 30 or worst > 290.0 or worst_pitch > 290.0:
			push_error("FIELD sudden camera turn or missing bedroom routes")
		print("FIELD CAMERA fps=%d paths=%d yaw=%.1f pitch=%.1f max=%s turns=%.1f seconds=%.2f" % [fps, routes, worst, worst_pitch, who, travel, seconds])
	probe.free()
