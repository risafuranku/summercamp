extends Node

## Headless check for developer mode (scripts/dev/, docs/devmode.md 1. 12.): a developer camp's
## rules over the form's (nothing by itself, money, unhurt), no booking writes with "bookings"
## off, a party called to the barrier at once (and waiting there for its check-in), sent away
## from the barrier (no review) and from the camp (checked out), a switch, the panel's every
## tab built. This node stands for main (INSTANCE.main_of is the running scene): its rules, its
## clock.
##
##   godot --headless --path godot res://tools/dev_check.tscn

const MAIN := preload("res://scripts/main.gd")
const DEV := preload("res://scripts/dev/dev_mode.gd")
const ACTIONS := preload("res://scripts/dev/dev_actions.gd")

var _camp_rules: Dictionary = {}
var _time_of_day_hours := 10.0
var _weather_state := 0
var _gameplay_started := true
var _menu_mode := false
var _game_over_active := false
var time_system = null
var weather_system = null
## main's Atlas (what Builder 98's locks ask): the "dev_unlock" switch opens it all.
var _goggle = preload("res://scripts/reviews/goggle.gd").new()
var _failures: Array[String] = []
var _day := 1
var _hour := 10
var _minute := 0


func camp_rule(id: String) -> bool:
	return bool(_camp_rules.get(id, true))


func _ready() -> void:
	await get_tree().process_frame
	# The rules a developer camp is made with (main._start_new_camp).
	var form := {"threats": true, "weather": true, "events": true, "wear": true, "plot": 0, "goals": ["guests"], "dev": true}
	_camp_rules = MAIN.CAMP_RULES.merged(form.merged(DEV.RULES, true), true)
	_expect(bool(_camp_rules["dev"]) and not bool(_camp_rules["bookings"]) and not bool(_camp_rules["threats"]) and not bool(_camp_rules["weather"])
		and not bool(_camp_rules["events"]) and bool(_camp_rules["dev_money"]) and bool(_camp_rules["dev_unhurt"]) and int(_camp_rules["plot"]) == 2,
		"a developer camp's rules: %s" % [_camp_rules])
	var story: Dictionary = MAIN.CAMP_RULES
	_expect(not bool(story["dev"]) and bool(story["bookings"]) and not bool(story["dev_unhurt"]), "a story camp has none of it")

	# A camp with beds.
	var st = CoreRoot.get_state()
	st.grid.init_dimensions(28, 28, 4.0)
	st.grid.cells.clear()
	st.guests.clear()
	st.guest_reviews.clear()
	st.day = 1
	GuestManager.reset_runtime_state()
	for i in 6:
		var o := Vector2i(2 + i * 3, 4)
		for c in [o, o + Vector2i(1, 0), o + Vector2i(0, 1), o + Vector2i(1, 1)]:
			st.grid.occupy_cell(c, "cabin_1", "cab%d" % i, o, Vector2i(2, 2))
	_tick(1)

	# No booking writes with the switch off; they do with it on.
	EmailManager.reset_runtime(true)
	for h in 24:
		EmailManager._run_hourly_roll(2, 8 + h % 10, (1 * 1440) + (8 + h % 10) * 60)
	var off := _customer_letters()
	_camp_rules["bookings"] = true
	for h in 48:
		EmailManager._run_hourly_roll(2 + h / 10, 8 + h % 10, ((1 + h / 10) * 1440) + (8 + h % 10) * 60)
	var on := _customer_letters()
	_camp_rules["bookings"] = false
	_expect(off == 0 and on > 0, "bookings: none with the switch off (%d), some with it on (%d)" % [off, on])
	EmailManager.reset_runtime(true)

	# A party called to the barrier at once.
	var id := ACTIONS.call_party(self, "drunk", 5, 3)
	var g := _guest(id)
	_expect(id >= 0 and int(g.get("party_size", 0)) == 5 and int(g.get("stay_nights", 0)) == 3, "a party of five drunks for three nights (%s)" % [g])
	_tick(1)
	g = _guest(id)
	_expect(str(g.get("status", "")) == "waiting", "at the barrier at once (%s)" % g.get("status", ""))
	var reviews: int = st.guest_reviews.size()
	ACTIONS.run(self, "send_away", [id])
	_expect(_guest(id).is_empty() and st.guest_reviews.size() == reviews, "sent away from the barrier, no review")

	# One checked in and sent away out of the camp.
	var id2 := ACTIONS.call_party(self, "quiet_guy", 1, 4)
	_tick(1)
	# (Every room made up, as the warden would: shot_driver's prep_all.)
	for key in GuestManager.get_accommodation_states().keys():
		for t in GuestManager.get_room_state(str(key)).get("tasks", []):
			GuestManager.complete_room_task(str(key), str(t["id"]))
	var r: Dictionary = GuestManager.request_check_in(id2)
	_tick(2)
	_expect(str(_guest(id2).get("status", "")) in ["active", "sleep"], "checked in (%s, %s)" % [r, _guest(id2).get("status", "")])
	ACTIONS.run(self, "send_away", [id2])
	_tick(2)
	_expect(_guest(id2).is_empty(), "sent away out of the camp: checked out")

	# A switch, and one no panel may touch.
	ACTIONS.run(self, "switch", ["wear", true])
	ACTIONS.run(self, "switch", ["money", true])
	_expect(bool(_camp_rules["wear"]) and CoreRoot.failure_system != null and CoreRoot.failure_system.enabled and int(_camp_rules.get("money", 0)) == 0,
		"the wear switch on (and the till's rule left alone)")

	# A record's folder name and its zaznam.md (nothing written: the warden's zaznamy/ is theirs).
	var REC = load("res://scripts/dev/dev_records.gd")
	var STATE = load("res://scripts/dev/dev_state.gd")
	_expect(REC.slug("Jiří Řehoř") == "jiri-rehor" and REC.slug("") == "warden", "a warden's name for a folder (%s)" % REC.slug("Jiří Řehoř"))
	var md: String = STATE.markdown("1. 12. 2026 10:00:00", "Jiří", "Kabina je moc tmavá", {"time": {"day": 3, "clock": "21:40", "night": true, "weather": "rain"}})
	_expect(md.begins_with("# Záznam 1. 12. 2026 10:00:00 (Jiří)") and md.contains("> Kabina je moc tmavá") and md.contains("Den 3, 21:40, noc, rain"), "a record's zaznam.md: %s" % md.substr(0, 160))

	# The panel, every tab.
	var dev = DEV.new()
	dev.main = self
	add_child(dev)
	await get_tree().process_frame
	dev.panel.set_open(true)
	var buttons := {}
	for t in dev.panel.TABS:
		dev.panel._show(str(t[0]))
		await get_tree().process_frame
		buttons[str(t[0])] = _count_buttons(dev.panel._body)
	dev.panel.set_open(false)
	_expect(int(buttons["guests"]) >= 10 and int(buttons["staff"]) == 2 and int(buttons["bag"]) == 15 and int(buttons["events"]) == 8
		and int(buttons["night"]) == 10 and int(buttons["time"]) == 9 and int(buttons["world"]) == 8 and int(buttons["tools"]) == 6
		and int(buttons["switches"]) == 8, "the panel's tabs: %s" % [buttons])
	# More applicants: the books, and the rules' count.
	var asking := int(load("res://core/systems/business_rules.gd").asking(st.biz))
	ACTIONS.run(self, "applicants", [3])
	_expect(int(load("res://core/systems/business_rules.gd").asking(st.biz)) == asking + 3
		and load("res://core/systems/staff_rules.gd").applicants(5, [], 7, asking + 3).size() >= asking, "three more asking for work (%d)" % int(load("res://core/systems/business_rules.gd").asking(st.biz)))
	ACTIONS.run(self, "switch", ["dev_unlock", true])
	_expect(bool(_camp_rules["dev_unlock"]), "everything in Builder 98 switched on")
	# The switch opens Atlas's every tier within half a second (dev_mode._process), bowling too.
	await get_tree().create_timer(0.7).timeout
	var atlas = get("_goggle")
	_expect(atlas != null and int(atlas.tier) < 4 and atlas.unlocked("bowling") and atlas.unlocked("upgrade:3"), "Builder 98 all open at tier %s" % [atlas.tier if atlas != null else -1])
	ACTIONS.run(self, "switch", ["dev_unlock", false])
	await get_tree().create_timer(0.7).timeout
	_expect(atlas != null and not atlas.unlocked("bowling"), "Builder 98 locked again with the switch off")
	dev.free()

	if _failures.is_empty():
		print("DEV CHECK: PASS")
	else:
		print("DEV CHECK: FAIL")
		for f in _failures:
			print("  - " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _tick(minutes: int) -> void:
	for i in minutes:
		_minute += 1
		if _minute >= 60:
			_minute = 0
			_hour += 1
		EventBus.time_tick.emit(_hour, _minute)
	_time_of_day_hours = float(_hour) + float(_minute) / 60.0


func _guest(id: int) -> Dictionary:
	for g in CoreRoot.get_state().guests:
		if g is Dictionary and int(g.get("id", -1)) == id:
			return g
	return {}


func _customer_letters() -> int:
	var n := 0
	for e in EmailManager._scheduled_mails:
		if str(((e as Dictionary).get("mail", {}) as Dictionary).get("type", "")) == "customer":
			n += 1
	return n


func _count_buttons(n: Node) -> int:
	var c := 0
	for ch in n.get_children():
		if ch is Button:
			c += 1
		c += _count_buttons(ch)
	return c


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
