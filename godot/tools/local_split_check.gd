extends "res://tools/shot_driver.gd"

## The split screen (TODO.md SPLITSCREEN): a co-op host and a local co-op client in one
## program. A new camp, then the second warden started (scripts/instance/local_client.gd):
## its instance's own Coop joins the host over 127.0.0.1, its main gets the host's camp and
## starts, the window is split; joined by pad 1's Menu, each pad walks only its own warden,
## pad 1's Menu held leaves. Prints "LOCAL ok|FAIL ..." and "LOCAL: PASS".
## Add --pub to check the pub's switch from both sides of the network.
##   godot --path godot --audio-driver Dummy --resolution 1280x720 res://tools/local_split_check.tscn -- --out=DIR

const C := "get_tree().root.get_node('LocalCheck')"

var _fails := 0
var _client: Node


func _ready() -> void:
	super._ready()
	name = "LocalCheck"
	if OS.get_cmdline_user_args().has("--pub"):
		preload("res://scripts/profiles.gd").detach()
		_steps = _lamp_steps()
		return
	_steps = [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 6.0],
		["eval", "_interior_manager.close_everything(true)"], ["wait", 1.5],
		# Pad 0 is the host's; pad 1's Menu out in the camp: the second warden.
		["pad_button", 0, JOY_BUTTON_X], ["wait", 0.5],
		["pad_button", 1, JOY_BUTTON_START], ["wait", 1.0], ["eval", C + ".find_client()"], ["wait", 30.0],
		["eval", C + ".check_client()"], ["shot", "ls0_split"],
		# Each pad its own warden.
		["eval", C + ".mark()"], ["pad_axis", 1, JOY_AXIS_LEFT_Y, -1.0], ["wait", 1.2], ["pad_axis", 1, JOY_AXIS_LEFT_Y, 0.0], ["wait", 0.4],
		["eval", C + ".check_moved('client', true)"], ["eval", C + ".check_moved('host', false)"], ["shot", "ls1_client_walked"],
		["eval", C + ".mark()"], ["pad_axis", 0, JOY_AXIS_LEFT_Y, -1.0], ["wait", 1.2], ["pad_axis", 0, JOY_AXIS_LEFT_Y, 0.0], ["wait", 0.4],
		["eval", C + ".check_moved('host', true)"], ["eval", C + ".check_moved('client', false)"],
		# Pad 1's Menu held: the second warden leaves.
		["pad_button", 1, JOY_BUTTON_START, 2.2], ["wait", 3.0],
		["eval", C + ".check_left()"], ["shot", "ls2_left"],
		["eval", C + ".verdict()"], ["eval", "get_tree().quit()"],
	]


## Both wardens inside the same pub. Exercise the real network, not
## the other's methods. One works the switch, the other sees the lamp.
func _lamp_steps() -> Array:
	return [
		["wait_menu"], ["call", "_on_menu_new_camp", ["", 98, false, true, {"threats": false, "events": false, "weather": false}]],
		["wait_gameplay"], ["wait", 6.0], ["eval", "_interior_manager.close_everything(true)"], ["wait", 1.5],
		["money", 400000], ["clear", 9, 9, 5, 5], ["build", "pub", 10, 10, 0], ["wait", 2.0],
		["eval", "debug_jump_to(1, 13.00)"], ["wait", 1.0], ["pad_button", 0, JOY_BUTTON_X], ["wait", 0.5],
		["pad_button", 1, JOY_BUTTON_START], ["wait", 1.0], ["eval", C + ".find_client()"], ["wait", 32.0],
		["eval", C + ".check_client()"], ["eval", C + ".open_pub()"], ["wait", 6.0],
		["eval", C + ".lamps(true)"], ["shot", "local_pub_on"],
		["eval", C + ".switch_pub(false)"], ["wait", 3.0], ["eval", C + ".lamps(false)"], ["shot", "local_pub_off"],
		["eval", C + ".switch_pub(true)"], ["wait", 3.0], ["eval", C + ".lamps(true)"], ["shot", "local_pub_back"],
		["eval", C + ".verdict()"], ["eval", "get_tree().quit()"],
	]


# Simulate a lodging left in the window scan when co-op replaces the camp.
func _check_lodging(m: Node) -> void:
	var wl := m.find_child("WindowLights", true, false)
	if wl == null:
		check("found lodging lights", false)
		return
	var saved: Dictionary = wl.get("_lodgings")
	var old := Node3D.new()
	var rec := {"root": old, "kind": "tent", "windows": []}
	wl.set("_lodgings", {"-1:-1": rec})
	wl.call("_update")
	var skipped := not rec.has("night")
	wl.add_child(old)
	wl.call("_update")
	wl.set("_lodgings", saved)
	old.free()
	check("detached lodging skipped and attached lodging updated", skipped and rec.has("night"))


func open_pub() -> void:
	if not is_instance_valid(_client) or not is_instance_valid(_client.get("main")) or _fails > 0:
		check("both instances ready", false)
		verdict()
		get_tree().quit(1)
		return
	for m in [_main, _client.main]:
		_check_lodging(m)
		var pub = m.debug_structure_of_type("pub")
		check("pub built", pub != null)
		if pub == null:
			verdict()
			get_tree().quit(1)
			return
		m._interior_manager.close_everything(true)
		m._interior_manager._on_service_interact(pub)


func switch_pub(host: bool) -> void:
	var m = _main if host else _client.main
	m._interior_manager._service_interior._toggle_manual_service_lights()


func lamps(on: bool) -> void:
	for m in [_main, _client.main]:
		var room = m._interior_manager._service_interior
		if not is_instance_valid(room) or not room.is_open() or room._current_profile != "pub":
			check("inside the pub", false)
			verdict()
			get_tree().quit(1)
			return
		var ok: bool = room._manual_lights_on == on and room._pub_lamps.size() == 3
		ok = ok and (room._main_light.light_energy > 0.0) == on
		for lamp in room._pub_lamps:
			ok = ok and (lamp.light_energy > 0.0) == on and (lamp.glass.emission_energy_multiplier > 0.0) == on
		var outside = m.debug_structure_of_type("pub").find_child("RoomLights", true, false)
		check("%s in %s, switch and three pendants %s" % ["host" if m == _main else "client", room._anchor_key(), on], ok)
		if outside != null:
			var lit: bool = outside.lamps.size() == 3
			for lamp in outside.lamps:
				lit = lit and (lamp.light_energy > 0.0) == on and (lamp.glass.emission_energy_multiplier > 0.0) == on
			check("three pendants through the glass %s" % on, lit)
		else:
			check("outside lights", false)


func check(what: String, ok: bool) -> void:
	print("LOCAL %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _run_step(step: Array) -> void:
	match str(step[0]):
		"pad_axis":
			var m := InputEventJoypadMotion.new()
			m.device = int(step[1])
			m.axis = int(step[2])
			m.axis_value = float(step[3])
			Input.parse_input_event(m)
		"pad_button":
			var b := InputEventJoypadButton.new()
			b.device = int(step[1])
			b.button_index = int(step[2])
			b.pressed = true
			Input.parse_input_event(b)
			get_tree().create_timer(float(step[3]) if step.size() > 3 else 0.15).timeout.connect(func() -> void:
				var up := b.duplicate() as InputEventJoypadButton
				up.pressed = false
				Input.parse_input_event(up))
		_:
			super._run_step(step)


func find_client() -> void:
	_client = get_tree().root.get_node_or_null("LocalClient")
	check("pad 1's Menu makes the second warden's instance", _client != null)


var _mark: Dictionary = {}


func _body(who: String) -> Node3D:
	if who == "host":
		return _main.get("_player")
	var cm = _client.get("main") if _client != null and is_instance_valid(_client) else null
	return cm.get("_player") if cm != null else null


func mark() -> void:
	for w in ["host", "client"]:
		var b := _body(w)
		_mark[w] = b.global_position if b != null else Vector3.INF


func check_moved(who: String, should: bool) -> void:
	var b := _body(who)
	if b == null or _mark.get(who, Vector3.INF) == Vector3.INF:
		check("%s has a body" % who, false)
		return
	var d: float = ((b.global_position - (_mark[who] as Vector3)) * Vector3(1, 0, 1)).length()
	check("the %s %s (%.2f m)" % [who, "walks" if should else "stays", d], (d > 1.0) if should else (d < 0.2))


func check_left() -> void:
	check("pad 1's Menu held: the second warden gone", get_tree().root.get_node_or_null("LocalClient") == null)
	var one := _main.get_node_or_null("Seat1") as Control
	check("the window whole again (%.0f)" % (one.size.x if one != null else -1.0), one != null and absf(one.size.x - float(get_viewport().get_visible_rect().size.x)) < 4.0)
	check("one instance again", load("res://scripts/instance/instance.gd").count == 1)


func check_client() -> void:
	if _client == null:
		return
	var host_coop = get_node("/root/Coop")
	var client_coop = _client.get_node_or_null("Coop")
	var cm = _client.get("main")
	check("the host hosts (role %s)" % host_coop.role, host_coop.is_host())
	check("the client's own Coop is a client (role %s)" % (client_coop.role if client_coop != null else "-"), client_coop != null and client_coop.is_client())
	check("the host sees the client warden (%s)" % [host_coop.wardens.keys()], host_coop.wardens.size() == 1)
	check("the client's game started (%s)" % (cm.get("_gameplay_started") if cm != null else "-"), cm != null and bool(cm.get("_gameplay_started")))
	var hcr = get_node("/root/CoreRoot")
	var ccr = _client.get_node_or_null("CoreRoot")
	check("its own camp state, the host's money (%s / %s)" % [hcr.get_money(), ccr.get_money() if ccr != null else "-"], ccr != null and ccr != hcr and int(ccr.get_money()) == int(hcr.get_money()))
	var hp = _main.get("_player")
	var cp = cm.get("_player") if cm != null else null
	check("two wardens' bodies, each its own (%s, %s)" % [hp, cp], hp != null and cp != null and hp != cp)


func verdict() -> void:
	print("LOCAL: %s" % ("PASS" if _fails == 0 else "%d FAILURE(S)" % _fails))
