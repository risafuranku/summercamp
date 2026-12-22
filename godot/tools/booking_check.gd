extends Control

## A booking from its letter to the register, on the office PC alone (no 3D camp): CampMail
## opens on the first unanswered booking, its form says what then happens (the hour, the beds,
## NIGHT RISK's lamps, the money), Accept and Refuse stamp it once and the next one comes up,
## GuestRack has the party on the way at the hour the form said.
##
##   godot --headless --path godot res://tools/booking_check.tscn
##   godot --path godot res://tools/booking_check.tscn -- --shots=<dir> [--lang=cs]   (screenshots)

const LANG = preload("res://scripts/lang.gd")
const SHELL = preload("res://scripts/os98/os_shell.gd")
const NIGHT_ROLL = preload("res://scripts/night/night_roll.gd")
const NAMES = preload("res://scripts/guest_names.gd")
const ENEMY_FOR_ARCHETYPE := {}
const QUIET_NIGHTS := 1
const KINDS := ["quiet_guy", "drunk", "cheap_chick", "tramp", "family", "picker"]


## The status bar's lamps, as hud_manager.gd colours them.
class Lamps:
	extends Node
	const HUD = preload("res://scripts/hud_manager.gd")
	var _hud: Node = HUD.new()

	func risk_color(level: int) -> Color:
		return _hud.risk_color(level)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			_hud.free()


var _failures: Array[String] = []
var _vp: SubViewport
var _shell
var _shots := ""
# Stand-ins for main.gd.
var _night_roll: RefCounted = NIGHT_ROLL.new(self)
var _hud_manager := Lamps.new()
var _day_index := 2
var _gameplay_started := true


func camp_rule(_id: String) -> bool:
	return true


func night_severity() -> int:
	return 1


func _time_of_day_string() -> String:
	return "10:00"


func _ready() -> void:
	LANG.apply("en")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
		elif a == "--lang=cs":
			LANG.apply("cs")
	add_child(_hud_manager)
	var box := SubViewportContainer.new()
	box.size = Vector2(640, 480)
	add_child(box)
	_vp = SubViewport.new()
	_vp.size = Vector2i(640, 480)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(_vp)
	_shell = SHELL.new()
	_shell.size = Vector2(640, 480)
	_vp.add_child(_shell)
	_shell.setup(null, null, null, self)
	_run.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(name: String) -> void:
	if _shots.is_empty():
		return
	await _wait(0.1)
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_shots.path_join("%s.png" % name))


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


func _place(type: String, origin: Vector2i, footprint := Vector2i.ONE) -> void:
	var state = CoreRoot.get_state()
	var id := "%s_%d_%d" % [type, origin.x, origin.y]
	for y in footprint.y:
		for x in footprint.x:
			state.grid.occupy_cell(origin + Vector2i(x, y), type, id, origin)


func _camp() -> void:
	var state = CoreRoot.get_state()
	state.grid.cells.clear()
	state.guests.clear()
	state.failures.clear()
	state.day = 2
	GuestManager.reset_runtime_state()
	GuestManager._rng.seed = 2212
	EmailManager._rng.seed = 2212
	EmailManager.inbox.clear()
	for x in 5:
		_place("tent_1", Vector2i(4 + x, 4))
	_place("cabin_1", Vector2i(4, 8), Vector2i(2, 2))
	_place("cabin_1", Vector2i(8, 8), Vector2i(2, 2))
	_place("toilet_block", Vector2i(12, 8))
	_place("bonfire", Vector2i(12, 12))
	_tick(10, 0)
	for key in GuestManager.get_accommodation_states().keys():
		if str(key) != "4:8":
			for t in GuestManager.get_room_state(str(key)).get("tasks", []):
				GuestManager.complete_room_task(str(key), str(t["id"]))


func _tick(hour: int, minute: int) -> void:
	EventBus.time_tick.emit(hour, minute)


func _letter(kind: String, tempting := false) -> Dictionary:
	var mail: Dictionary = EmailManager._build_customer_mail(kind, 2, 9, tempting)
	mail["_delivered"] = true
	EmailManager.inbox.append(mail)
	return mail


func _open(app, mail: Dictionary) -> void:
	var at: int = app._rows.find(mail)
	_expect(at >= 0, "a letter is not in the list")
	if at >= 0:
		app._list.get_root().get_child(at).select(0)
		app._on_selected()


func _run() -> void:
	_camp()
	_names()
	_shell.open_panel()
	var t := 0.0
	while not _shell.is_desktop_ready() and t < 14.0:
		await _wait(0.25)
		t += 0.25
	_shell.close_message_boxes()
	var letters := {}
	for kind in KINDS:
		letters[kind] = _letter(kind)
	letters["gold"] = _letter("tramp", true)
	EmailManager.inbox.append(EmailManager._new_mail_dict({"from": "Vera <vera@post.cz>", "sender": "Vera <vera@post.cz>", "subject": "The attic", "body": "In the drawer.", "day": 2, "time": "09:30", "_delivered": true}))
	_shell.open_app("mail")
	await _wait(0.5)
	var mail = _shell.app_of("mail")
	mail.refresh()
	mail._to_next_booking()
	await _wait(0.2)
	_expect(mail._is_booking(mail._current), "the mail did not open on a booking")
	_expect(mail._list.get_root().get_child_count() == EmailManager.inbox.size(), "a letter is missing from the list")
	var wide := 0
	for c in mail._list.columns:
		wide += mail._list.get_column_width(c)
	_expect(wide <= int(mail._list.size.x), "the list is wider than its frame (%d > %d)" % [wide, int(mail._list.size.x)])
	for kind in letters:
		_open(mail, letters[kind])
		await _wait(0.05)
		_form_true(mail, letters[kind])
		await _shot("mail_" + kind)

	# In: stamped, in the register at the hour the form said, the next one up.
	var family: Dictionary = letters["family"]
	_open(mail, family)
	var form: Dictionary = mail._booking(family)
	mail._on_accept()
	_expect(mail._form.busy() and mail._form._stamp == "in", "no stamp on an accepted booking")
	_expect(mail._current == family, "the letter went before its stamp was dry")
	mail._on_accept()
	mail._on_refuse()
	_expect(EmailManager.inbox.has(family), "a second click refused what was just accepted")
	await _wait(0.4)
	await _shot("mail_stamp_in")
	var guest := {}
	for g in CoreRoot.get_state().guests:
		if str(g["name"]) == str(form["name"]):
			guest = g
	_expect(not guest.is_empty(), "the accepted party is not in the register")
	if not guest.is_empty():
		var at := int(guest["arrival_abs"])
		_expect("%d:%02d" % [posmod(at, 1440) / 60, posmod(at, 60)] == str(form["arrives"]), "the form said %s, they come at %d:%02d" % [form["arrives"], posmod(at, 1440) / 60, posmod(at, 60)])
	_expect(_night_roll.lamps_with("", 0)[0] == int((form["lamps"] as Array)[1]), "the lamps after are not what the form promised")
	await _wait(1.2)
	_expect(mail._current != family and mail._is_booking(mail._current) and not bool(mail._current.get("_actioned", false)), "the next booking did not come up")
	_open(mail, family)
	await _wait(0.1)
	var after: Dictionary = mail._booking(family)
	_expect(str(after["answered"]) == "in" and (after["same"] as Array)[0] == (after["same"] as Array)[1], "an answered booking still adds to the risk")
	await _shot("mail_answered")

	# Out: stamped, gone from the list, the next one up.
	var drunk: Dictionary = letters["drunk"]
	_open(mail, drunk)
	mail._on_refuse()
	_expect(not EmailManager.inbox.has(drunk) and mail._form._stamp == "out", "a refused booking stays")
	await _wait(0.4)
	await _shot("mail_stamp_out")
	await _wait(1.0)
	_expect(mail._current != drunk and mail._is_booking(mail._current), "the next booking did not come up after a refusal")

	_open(mail, letters["quiet_guy"])
	mail._on_accept()
	await _wait(1.4)
	_shell._on_program_installed("guestrack")
	_shell.open_app("guestrack")
	await _wait(0.6)
	_shell.close_message_boxes()
	var rack = _shell.app_of("guestrack")
	if rack == null:
		_expect(false, "GuestRack did not open")
	else:
		_expect(str(rack._counter_values[1]) == "0", "guests on the road are counted in the camp (%s)" % rack._counter_values[1])
		rack._tabs.current_tab = 1
		await _wait(0.2)
		_expect(rack._arrivals.get_root().get_child_count() == 2, "both accepted parties are on the way")
		await _shot("rack_arrivals")
		await _walk_in()
		rack.refresh()
		await _shot("rack_gate")
		for g in CoreRoot.get_state().guests:
			GuestManager.request_check_in(int(g["id"]))
		rack._tabs.current_tab = 0
		rack.refresh()
		await _wait(0.2)
		_expect(int(str(rack._counter_values[1])) > 0, "nobody is in the camp after the check-in")
		_expect(not rack._card_guest.is_empty(), "no guest is on the card")
		await _shot("rack_guests")
		rack._tabs.current_tab = 2
		await _wait(0.2)
		await _shot("rack_rooms")
	for f in _failures:
		print("  FAIL ", f)
	print("BOOKING CHECK: %s (%d failures)" % ["PASS" if _failures.is_empty() else "FAILED", _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)


## The clock on till both parties stand at the barrier, their rooms made up.
func _walk_in() -> void:
	for key in GuestManager.get_accommodation_states().keys():
		for t in GuestManager.get_room_state(str(key)).get("tasks", []):
			GuestManager.complete_room_task(str(key), str(t["id"]))
	for m in range(1, 60 * 5):
		_tick(10 + m / 60, m % 60)
		var waiting := 0
		for g in CoreRoot.get_state().guests:
			waiting += int(str(g["status"]) == "waiting")
		if waiting == 2:
			break
	await get_tree().process_frame


## What is on the form agrees with the letter.
func _form_true(app, mail: Dictionary) -> void:
	var b: Dictionary = app._booking(mail)
	var who := str(mail["guest_name"])
	_expect(app._form.visible and not app._card.visible, "%s: no form" % who)
	_expect(int(b["party"]) == int(mail["guests"]) and int(b["nights"]) == int(mail["nights"]), "%s: other beds or nights on the form" % who)
	_expect(str(b["arrives"]) == str(mail["arrival_time"]) and str(mail["body"]).contains(str(b["arrives"])), "%s: the letter says %s, the form %s" % [who, mail["arrival_time"], b["arrives"]])
	_expect((b["lamps"] as Array).size() == 2 and int(b["lamps"][1]) >= int(b["lamps"][0]), "%s: a party makes the night quieter (%s)" % [who, str(b["lamps"])])
	_expect(app._list.get_selected() != null and not app._list.get_item_area_rect(app._list.get_selected()).position.y < 0, "%s: the open letter is not in view" % who)


func _names() -> void:
	for kind in KINDS:
		for i in 20:
			var n: String = NAMES.roll(kind, EmailManager._rng)
			var words := n.split(" ")
			if kind != "tramp":
				_expect(words[1].ends_with("ová") == NAMES.WOMEN.has(words[0]), "%s has the other one's surname" % n)
				var card: Dictionary = GuestManager.desk_card_for(i, n)
				_expect(str(card["surname"]) == NAMES.plain(words[1]).to_upper(), "%s has another name on the card (%s)" % [n, card["surname"]])
	_expect(NAMES.plain("Šárka Křížková") == "Sarka Krizkova", "names lose more than their marks")
