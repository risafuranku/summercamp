extends Node

## A sandbox camp's sponsors kept (core/systems/sponsor_rules.gd; Richard 1. 12.: the sponsor pays
## for the views „aby se nepodvádělo, že ho dáš pryč do lesa“, and the billboard „ruší náladu
## kolem“). Where the camp is simulated, every SAMPLE_MIN game minutes while a deal is made:
##   boards   the billboards standing (the grid's) given their deals, a deal whose board is gone
##            ended (actions.sponsor_boards)
##   views    every party up and about whose way (its last place to where it is going) passes a
##            board within VIEW_TILES has seen it, once a day, every head (actions.sponsor_seen)
##   mood     a party staying within MOOD_TILES of one loses a little mood (guest_manager.spoil_mood)
##   Monday   each board's week paid into the till (actions.sponsor_week) and its sponsor's letter
##            with the count in CampMail
## The other machines see the books in the pulse ("offers") and the letter as all the mail.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const RULES = preload("res://core/systems/sponsor_rules.gd")
const SAMPLE_MIN := 5
const SPOILT := "That billboard spoils the whole view."

var main: Node
var _t := 0.0
var _last := -1
var _day := -1


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	if main == null or main.get("_gameplay_started") != true or main.get("_menu_mode") == true or not INSTANCE.coop(self).sim_here():
		return
	var core = INSTANCE.core(self)
	if core == null or core.get_state() == null:
		return
	var b: Dictionary = core.actions.sponsor_books()
	if (b["deals"] as Array).is_empty():
		_day = int(core.get_day())
		return
	var day := int(core.get_day())
	var h := float(main.get("_time_of_day_hours"))
	var now := (day - 1) * 1440 + int(h * 60.0)
	if _last >= 0 and now - _last < SAMPLE_MIN and day == _day:
		return
	var step := clampi(now - _last if _last >= 0 else SAMPLE_MIN, 1, 120)
	_last = now
	tick(day, step)


## One look at the camp, `minutes` of game time since the last (the tests call it too).
func tick(day: int, minutes: int) -> void:
	var core = INSTANCE.core(self)
	var st = core.get_state()
	var boards := boards_of(st)
	core.actions.sponsor_boards(boards.keys())
	if RULES.payday(core.actions.sponsor_books(), day):
		_pay(day)
	_day = day
	var gm := INSTANCE.guests(self)
	for g in st.guests:
		if not (g is Dictionary) or str(g.get("status", "")) != "active":
			continue
		var act: Dictionary = g.get("activity", {})
		var tile := _tile(str(g.get("tile", "")))
		var from := _tile(str(act.get("from", g.get("tile", ""))))
		var to := _tile(str(act.get("to", g.get("tile", ""))))
		for key in boards:
			var at: Vector2 = boards[key]
			if from.x > -999 and to.x > -999 and RULES.sees(from, to, at):
				core.actions.sponsor_seen(str(key), int(g.get("id", -1)), day, int(g.get("party_size", 1)))
			if tile.x > -999 and RULES.spoilt(tile, at) and gm != null and gm.has_method("spoil_mood"):
				gm.spoil_mood(int(g.get("id", -1)), RULES.MOOD_PER_HOUR * float(minutes) / 60.0, SPOILT)


## The billboards standing: key -> the middle of their tiles.
static func boards_of(st) -> Dictionary:
	var sums := {}
	for c in st.grid.cells:
		var cell: Dictionary = st.grid.cells[c]
		if str(cell.get("type", "")) != RULES.TYPE:
			continue
		var r: Vector2i = cell.get("root_coord", c)
		var key := "%d:%d" % [r.x, r.y]
		var s: Array = sums.get(key, [Vector2.ZERO, 0])
		sums[key] = [(s[0] as Vector2) + Vector2(c), int(s[1]) + 1]
	var out := {}
	for k in sums:
		out[k] = (sums[k][0] as Vector2) / float(sums[k][1])
	return out


## Monday: the weeks paid, each sponsor's letter with its count.
func _pay(day: int) -> void:
	var paid: Array = INSTANCE.core(self).actions.sponsor_week(day)
	var em := INSTANCE.mail(self)
	var clock := "%02d:%02d" % [8, 5]
	for p in paid:
		var s := RULES.sponsor(str(p[0]))
		if s.is_empty() or em == null or not em.has_method("push_system_mail"):
			continue
		em.push_system_mail({"from": "%s <reklama@%s.cz>" % [str(s[1]), str(s[0])], "subject": "Billboard: %d views this week" % int(p[2]),
			"body": "Dear operator,\n\nthis week %d of your guests saw our billboard. $%d is paid into your camp's account. The details are on www.reklama-hlubocany.cz.\n\nThank you,\n%s, advertising" % [int(p[2]), int(p[3]), str(s[1])],
			"day": day, "time": clock, "type": "system"})


func _tile(s: String) -> Vector2i:
	var parts := s.split(":")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i(-1000, -1000)
	return Vector2i(int(parts[0]), int(parts[1]))
