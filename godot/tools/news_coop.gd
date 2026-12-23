extends "res://tools/coop_check.gd"

## News of finished work, for two (scripts/camp/work_news.gd): whoever made up a cabin, checked
## a party in or mended a thing gets no message about it, the other warden does, and both do
## when one of the hands did it. Each step writes "NEWS_TAG [who, step, [their messages since
## the step before]]" for tools/news_coop.py.
##   python godot/tools/news_coop.py [OUT_DIR]

const NEWS_PORT := 24991
const BI := "_interior_manager._building_interior"
const TOILETS := Vector2i(17, 9)
var _read := 0


func _ready() -> void:
	super._ready()
	# (The driver lets whoever waits in by itself: here it is the client's doing.)
	_auto_checkin = false
	var open := [["eval", BI + "._exit_crt_view()"], ["wait", 1.0], ["eval", BI + ".close_interior()"], ["wait", 1.0]]
	var steps := ["host_room", "client_room", "hands_room", "host_mends", "client_mends", "client_checks_in"]
	if _role == "host":
		_steps = [["wait_menu"], ["coop_port"], ["coop_look", 0, 0], ["call", "_on_menu_coop_host", []], ["wait_gameplay"], ["wait", 2.0]]
		_steps.append_array(open)
		_steps.append_array([["money", 90000], ["clear", 16, 3, 9, 9], ["build", "cabin_1", 17, 4, 0], ["build", "cabin_1", 20, 4, 0], ["build", "cabin_1", 23, 4, 0],
			["build", "toilet_block", TOILETS.x, TOILETS.y, 0], ["wait", 1.0], ["coop_signal", "host_up"], ["coop_wait", "partner_seen"], ["coop_wait_file", "client_ready"]])
	else:
		_steps = [["wait_menu"], ["coop_port"], ["coop_look", CLIENT_LOOK[0], CLIENT_LOOK[1]], ["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0]]
		_steps.append_array(open)
		_steps.append_array([["wait", 1.0], ["coop_signal", "client_ready"]])
	_steps.append(["news_read"])
	for s in steps:
		# Each at its step at the same time; what it says is read once it has gone round.
		_steps.append_array([["coop_signal", "%s_%s" % [_role, s]], ["coop_wait_file", "%s_%s" % ["client" if _role == "host" else "host", s]],
			["news_do", s], ["wait", 3.0], ["news_tag", s]])
	_steps.append_array([["coop_signal", _role + "_done"], ["coop_wait_file", ("client" if _role == "host" else "host") + "_done"], ["wait", 0.5], ["eval", "get_tree().quit()"]])


func _run_step(step: Array) -> void:
	match str(step[0]):
		"coop_port":
			Coop.port = NEWS_PORT
		"coop_join":
			_main.call("_on_menu_coop_join", "%s:%d" % [str(step[1]), NEWS_PORT])
		"news_read":
			_read = _main._pda._os.app_node("inbox")._serial
		"news_do":
			_do(str(step[1]))
		"news_tag":
			var inbox = _main._pda._os.app_node("inbox")
			var said: Array = inbox.messages.filter(func(m): return int(str(m["id"]).trim_prefix("log")) > _read).map(func(m): return str(m["text"]))
			_read = inbox._serial
			print("NEWS_TAG %s" % JSON.stringify([_role, str(step[1]), said]))
		_:
			super._run_step(step)


func _do(what: String) -> void:
	var host := _role == "host"
	match what:
		"host_room" when host:
			_make_up("17:4")
		"client_room" when not host:
			_make_up("20:4")
		"hands_room" when host:
			_main.work_news.by_hands = true
			_make_up("23:4")
			_main.work_news.by_hands = false
		"host_mends", "client_mends":
			if host:
				# One of the night's (the rest of what no longer wears is put right by itself).
				var key := "%d:%d" % [TOILETS.x, TOILETS.y]
				CoreRoot.failure_system._trigger_failure(key, "toilet_block", TOILETS)
				CoreRoot.get_state().failures[key]["night"] = true
				if what == "host_mends":
					CoreRoot.actions.service_building(TOILETS, 10)
			elif what == "client_mends":
				get_tree().create_timer(1.0).timeout.connect(func(): Coop.send_request("service", [TOILETS, 10]))
		"client_checks_in":
			if host:
				GuestManager._on_customer_booking_confirmed({"guest_name": "Novak", "archetype": "quiet_guy", "guests": 1, "nights": 1, "from": "Novak <guest@mail>", "arrival_minutes": 0})
				for g in CoreRoot.get_state().guests:
					g["status"] = GuestManager.STATUS_WAITING
				GuestManager._emit_guest_overview_state(true)
			else:
				_check_in_whoever_waits()


## At the desk, as soon as the host's party stands there (desk_room.gd on_check_in).
func _check_in_whoever_waits() -> void:
	for i in 12:
		await get_tree().create_timer(0.2).timeout
		for g in CoreRoot.get_state().guests:
			if str(g.get("status", "")) == GuestManager.STATUS_WAITING:
				Coop.send_request("checkin", [int(g["id"])])
				return


## As the interiors do it (interior_manager._on_room_task_completed).
func _make_up(key: String) -> void:
	for t in GuestManager.get_room_state(key).get("tasks", []):
		GuestManager.complete_room_task(key, str(t["id"]))
		Coop.send_room_task(key, str(t["id"]))
