extends "res://scripts/closeup/book_closeup.gd"

## The staffroom's books on its table, close up (DESIGN.md §7c): the same book as the
## businesses' (closeup/book_closeup.gd), four pages with tabs:
##   STAFF   who works here, where each one is now (resting, out at a job, home, in a
##           guest's bed); the one picked: their photo and wage, LET GO, their jobs on the
##           right page, a box ticked for each
##   HIRE    the lockers, one under the other, each with whose it is or free (one locker,
##           one hand), one more bought right there; who is asking today (their ID photo,
##           what they ask a day, what their papers say), TAKE ON
##   ROOM    the cards glued in (a catalogue cut-out each): one more locker, one more
##           armchair for the lounge, what the next one costs, BUY
##   DAY     what the hands did today, their wages tonight
## The same is on the office PC in Boss 98 (os98/apps/boss_app.gd).

const RULES := preload("res://core/systems/staff_rules.gd")
const PAGES := ["staff", "hire", "room", "day"]
const PAGE_LABEL := {"staff": "STAFF", "hire": "HIRE", "room": "LOCKERS", "day": "TODAY"}
const ROW_H := 13.0
## The jobs' rows on the right page, down to its foot.
const JOBS_Y := 57.0
## The picked one's photo, under the names.
const PHOTO := Rect2(38, 135, 32, 42)
static var _last_page := "staff"

var _picked := ""
var _gear_pick := "locker"
## The one just taken on: their paper stays on the page while the stamp dries.
var _hired: Dictionary = {}


func close_now() -> void:
	visible = false


func _pages() -> Array:
	return PAGES


func _tab_word(id: String) -> String:
	return str(PAGE_LABEL.get(id, ""))


## Opens where it was left; with nobody on the books, on who is asking.
func _opened() -> void:
	play(SFX_PAGE, -8.0)
	var crew := _crew()
	_page = "hire" if crew.is_empty() else _last_page
	if _who(_picked).is_empty():
		_picked = "" if crew.is_empty() else str(crew[0].get("slug", ""))
	say("", "")


func _st() -> Dictionary:
	return INSTANCE.core(self).actions.staff_state() if CoreRoot != null and INSTANCE.core(self).actions != null else {}


func _crew() -> Array:
	return _st().get("crew", [])


func _who(slug: String) -> Dictionary:
	for p in _crew():
		if str(p.get("slug", "")) == slug:
			return p
	return {}


func _applicants() -> Array:
	var taken: Array = []
	for p in _crew():
		taken.append(str(p.get("slug", "")))
	if CoreRoot != null and INSTANCE.core(self).get_state() != null:
		for k in INSTANCE.core(self).get_state().biz.get("sites", {}):
			for p in INSTANCE.core(self).get_state().biz["sites"][k].get("crew", []):
				taken.append(str(p.get("slug", "")))
	return RULES.applicants(INSTANCE.core(self).get_day(), taken, BUSINESS.camp_seed(), BUSINESS.RULES.asking(INSTANCE.core(self).get_state().biz))


## Where a hand is now, in a word (staff_runtime's act).
static func whereabouts(p: Dictionary, act: Dictionary) -> String:
	match str(act.get("do", "home")):
		"home":
			return "Home"
		"bus":
			return "Bus stop"
		"coffee":
			return "Coffee"
		"rest":
			return "In a guest bed" if str(act.get("spot", "")).begins_with("bed:") else "Resting"
		"walk":
			var nx: Dictionary = act.get("next", {})
			if str(nx.get("do", "")) == "work":
				return RULES.job_label(str(nx.get("what", "")))
			return "Walking"
		"work":
			return RULES.job_label(str(act.get("what", "")))
	return ""


# ── hotspots ─────────────────────────────────────────────────────────────────

func _row_rect(i: int) -> Rect2:
	return Rect2(LEFT.position.x - 1, TOP + i * ROW_H - 9.0, LEFT.size.x + 2, ROW_H - 1.0)


## A job's row on the right page: as many rows as there are jobs, down to the page's foot.
func _job_rect(i: int) -> Rect2:
	var step := minf(11.0, floorf((RIGHT.end.y - JOBS_Y) / float(RULES.JOBS.size())))
	return Rect2(RIGHT.position.x, JOBS_Y + i * step, RIGHT.size.x, step)


## Let go: beside their photo.
func _fire_rect() -> Rect2:
	return Rect2(PHOTO.end.x + 5, PHOTO.end.y - 14, LEFT.end.x - PHOTO.end.x - 5, 14)


## One more locker, under those there are; its price beside it.
func _locker_rect() -> Rect2:
	return Rect2(LEFT.position.x, TOP + RULES.gear_count(_st(), "locker") * ROW_H - 4.0, 58, 14)


## Whose paper lies on the HIRE page ({} nobody's).
func _asking() -> Dictionary:
	if not _hired.is_empty() and _stamp_t >= 0.0:
		return _hired
	var ap := _applicants()
	return {} if ap.is_empty() else ap[_candidate % ap.size()]


func _drying() -> bool:
	return not _hired.is_empty() and _stamp_t >= 0.0


func _card_rect(id: String) -> Rect2:
	return Rect2(LEFT.position.x + 2, 68, 40, 60) if id == "locker" else Rect2(LEFT.position.x + 46, 84, 54, 44)


func _hotspots() -> Array:
	var out := _tab_spots()
	match _page:
		"staff":
			var crew := _crew()
			for i in crew.size():
				out.append({"id": "crew:" + str(crew[i].get("slug", "")), "rect": _row_rect(i)})
			if not _who(_picked).is_empty():
				for i in RULES.JOBS.size():
					out.append({"id": "job:" + str(RULES.JOBS[i][0]), "rect": _job_rect(i)})
				out.append({"id": "fire", "rect": _fire_rect()})
		"hire":
			if RULES.gear_price(_st(), "locker") > 0:
				out.append({"id": "buy:locker", "rect": _locker_rect()})
			var n := 0 if _drying() else _applicants().size()
			if n > 1:
				out.append({"id": "next", "rect": _rbutton(1)})
			if n > 0 and RULES.can_hire(_st()):
				out.append({"id": "hire", "rect": _rbutton(0)})
		"room":
			for id in ["locker", "armchair"]:
				out.append({"id": "card:" + id, "rect": _card_rect(id)})
			if RULES.gear_price(_st(), _gear_pick) > 0:
				out.append({"id": "buy:" + _gear_pick, "rect": _rbutton(0)})
	return out


func _clicked(id: String) -> void:
	var arg := id.get_slice(":", 1)
	match id.get_slice(":", 0):
		"tab":
			_page = arg
			_last_page = _page
			play(SFX_PAGE, -10.0)
			say("", "")
		"crew":
			_picked = arg
			play(SFX_PAGE, -16.0)
			say("", "")
		"job":
			var p := _who(_picked)
			if not p.is_empty():
				INSTANCE.core(self).actions.staff_set_job(_picked, arg, not RULES.does(p, arg))
				play(SFX_PAGE, -14.0)
		"card":
			_gear_pick = arg
			play(SFX_PAGE, -16.0)
			say("", "")
		"buy":
			_buy(arg)
		"next":
			_candidate += 1
			play(SFX_PAGE, -12.0)
			say("", "")
		"hire":
			_hire()
		"fire":
			_fire()


func _buy(gear: String) -> void:
	if INSTANCE.core(self).actions.staff_buy_gear(gear):
		_hired = {}
		_stamp("BOUGHT")
		say("", "")
	else:
		say("", LANG.f("That is $%d. The camp has not got it.", RULES.gear_price(_st(), gear)))


func _hire() -> void:
	var ap := _applicants()
	if ap.is_empty():
		return
	var who: Dictionary = ap[_candidate % ap.size()]
	if not INSTANCE.core(self).actions.staff_hire(who, INSTANCE.core(self).get_day() + 1):
		return
	_stamp("HIRED")
	_hired = who
	_picked = str(who["slug"])
	var lines := ["Tomorrow at seven, then.", "Where's my locker?", "I bring my own broom.", "Cash on Fridays."]
	if str(who.get("strange", "")) == "night":
		lines = ["I know where the boiler room is."]
	elif str(who.get("strange", "")) == "unseen":
		lines = ["You will not notice me."]
	say(tr(str(who["name"])), tr(str(lines[absi(hash(_picked)) % lines.size()])))


func _fire() -> void:
	var who := _who(_picked)
	if who.is_empty():
		return
	INSTANCE.core(self).actions.staff_fire(_picked)
	_stamp("PAID OFF")
	var lines := ["Suit yourself.", "And who sweeps up now? You?", "I'll leave the key on the boiler."]
	say(tr(str(who.get("name", ""))), tr(str(lines[absi(hash(_picked)) % lines.size()])))
	var left := _crew()
	_picked = "" if left.is_empty() else str(left[0].get("slug", ""))


# ── drawing ──────────────────────────────────────────────────────────────────

func _paint(c: Control) -> void:
	_paint_tabs(c)
	_paint_head(c, tr("STAFFROOM"))
	match _page:
		"staff":
			_paint_staff(c)
		"hire":
			_paint_hire(c)
		"room":
			_paint_room(c)
		"day":
			_paint_day(c)
	_paint_stamp(c)


func _paint_staff(c: Control) -> void:
	var crew := _crew()
	var acts: Dictionary = _st().get("act", {})
	var day: int = INSTANCE.core(self).get_day()
	_text(c, LEFT.position + Vector2(0, 21), tr("Working here"), PENCIL)
	if crew.is_empty():
		_text(c, Vector2(LEFT.position.x, TOP + 4), tr("Nobody."), RED, 10, RETRO_UI.FONT_BIG)
		_text(c, Vector2(LEFT.position.x, TOP + 14), tr("You do it all."), RED)
		return
	for i in crew.size():
		var p: Dictionary = crew[i]
		var row := _row_rect(i)
		var slug := str(p.get("slug", ""))
		if slug == _picked:
			c.draw_rect(row, PICKED)
		elif hovered() == "crew:" + slug:
			c.draw_rect(row, HOVERED)
		var where := whereabouts(p, acts.get(slug, {}))
		if int(p.get("owed", 0)) > 0:
			where = "OWED"
		elif int(p.get("since", 0)) > day:
			where = "TOMORROW"
		var y := row.position.y + 9.0
		var name := _fit(hand_name(str(p.get("name", ""))), 54.0)
		_text(c, Vector2(LEFT.position.x, y), name, INK)
		_right(c, LEFT.end.x, y, _fit(tr(where), LEFT.size.x - _width(name) - 6.0), RED if where in ["OWED", "In a guest bed"] else PENCIL)
	var who := _who(_picked)
	if who.is_empty():
		return
	_paint_photo(c, _picked, PHOTO)
	_text(c, Vector2(PHOTO.end.x + 5, PHOTO.position.y + 7), LANG.f("$%d a day", RULES.wage_of(who)), INK)
	_pencil_button(c, _fire_rect(), "LET GO", RED, "fire")
	_text(c, Vector2(RIGHT.position.x, HEAD_Y), hand_name(str(who.get("name", ""))), INK, 10, RETRO_UI.FONT_BIG)
	for i in RULES.JOBS.size():
		var r := _job_rect(i)
		var id := str(RULES.JOBS[i][0])
		var on := RULES.does(who, id)
		if hovered() == "job:" + id:
			c.draw_rect(r, HOVERED)
		_tick_box(c, r.position + Vector2(0, 1), on)
		_text(c, Vector2(r.position.x + 13, r.position.y + 9), tr(str(RULES.JOBS[i][1])), INK if on else PENCIL)


func _paint_hire(c: Control) -> void:
	var crew := _crew()
	var lockers := RULES.gear_count(_st(), "locker")
	_text(c, LEFT.position + Vector2(0, 21), tr("Lockers"), PENCIL)
	for i in lockers:
		var y := _row_rect(i).position.y + 9.0
		_text(c, Vector2(LEFT.position.x, y), "%d" % (i + 1), PENCIL)
		if i < crew.size():
			_text(c, Vector2(LEFT.position.x + 12, y), hand_name(str(crew[i].get("name", ""))), INK)
		else:
			_text(c, Vector2(LEFT.position.x + 12, y), tr("free"), GREEN)
	var price := RULES.gear_price(_st(), "locker")
	if price > 0:
		var r := _locker_rect()
		_pencil_button(c, r, "+ LOCKER", PENCIL if RULES.can_hire(_st()) else GREEN, "buy:locker")
		_right(c, LEFT.end.x, r.position.y + 10.0, LANG.f("$%d", price), INK)
	var ap := _applicants()
	_text(c, Vector2(RIGHT.position.x, HEAD_Y - 2), tr("Asking today"), PENCIL)
	var p := _asking()
	if p.is_empty():
		_text(c, RIGHT.position + Vector2(0, 30), tr("Nobody."), PENCIL)
		return
	var pr := Rect2(RIGHT.position.x, 54, 32, 42)
	_paint_photo(c, str(p["slug"]), pr)
	_text(c, Vector2(pr.end.x + 4, 62), hand_name(str(p["name"])), INK)
	_text(c, Vector2(pr.end.x + 4, 72), LANG.f("$%d a day", int(p["wage"])), INK)
	if not _drying():
		_text(c, Vector2(pr.end.x + 4, 82), LANG.f("%d of %d", [_candidate % ap.size() + 1, ap.size()]), PENCIL)
	var y2 := 106.0
	for line in p.get("refs", []):
		y2 = _wrap_at(c, Vector2(RIGHT.position.x, y2), tr(str(line)), RIGHT.size.x, INK, 8.0)
	if _drying():
		return
	if ap.size() > 1:
		_pencil_button(c, _rbutton(1), "NEXT", PENCIL, "next")
	if RULES.can_hire(_st()):
		_pencil_button(c, _rbutton(0), "TAKE ON", GREEN, "hire")


func _paint_room(c: Control) -> void:
	_text(c, LEFT.position + Vector2(0, 21), tr("For the staffroom"), PENCIL)
	var st := _st()
	for id in ["locker", "armchair"]:
		var r := _card_rect(id)
		var t := _part("card_" + id)
		if id == _gear_pick:
			c.draw_rect(r.grow(2.0), PICKED)
		elif hovered() == "card:" + id:
			c.draw_rect(r.grow(2.0), HOVERED)
		if t != null:
			c.draw_texture(t, r.position)
		var n := "%d / %d" % [RULES.gear_count(st, id), int(RULES.GEAR[id]["max"])]
		_text(c, Vector2(floorf(r.get_center().x - _width(n) * 0.5), r.end.y + 12), n, INK)
	var g: Dictionary = RULES.GEAR[_gear_pick]
	_text(c, Vector2(RIGHT.position.x, HEAD_Y), tr(str(g["label"])), INK, 10, RETRO_UI.FONT_BIG)
	_wrap_at(c, RIGHT.position + Vector2(0, 24), tr(str(g["what"])), RIGHT.size.x, PENCIL)
	var price := RULES.gear_price(st, _gear_pick)
	if price <= 0:
		_text(c, RIGHT.position + Vector2(0, 110), tr("No room for more."), GREEN)
	else:
		_text(c, RIGHT.position + Vector2(5, 112), LANG.f("$%d", price), INK, 10, RETRO_UI.FONT_BIG)
		_pencil_button(c, _rbutton(0), "BUY", GREEN, "buy:" + _gear_pick)


func _paint_day(c: Control) -> void:
	var st := _st()
	_text(c, LEFT.position + Vector2(0, 21), tr("Done today"), PENCIL)
	var day: int = INSTANCE.core(self).get_day()
	var y := TOP
	var lines: Array = []
	for e in st.get("log", []):
		if int(e.get("day", 0)) == day:
			lines.append(e)
	lines = lines.slice(maxi(0, lines.size() - 9))
	if lines.is_empty():
		_text(c, Vector2(LEFT.position.x, y), tr("Nothing yet."), PENCIL)
	for e in lines:
		var m := int(e.get("t", 0)) % 1440
		var t := "%d:%02d " % [m / 60, m % 60]
		y = _wrap_at(c, Vector2(LEFT.position.x, y), t + tr(str(e.get("text", ""))), LEFT.size.x, INK, 8.0)
		if y > 176.0:
			break
	var wages := 0
	for p in _crew():
		wages += RULES.wage_of(p)
	_text(c, Vector2(RIGHT.position.x, HEAD_Y - 2), tr("Wages tonight"), PENCIL)
	_text(c, RIGHT.position + Vector2(0, 23), LANG.f("$%d", wages), INK, 10, RETRO_UI.FONT_BIG)
	_text(c, RIGHT.position + Vector2(0, 42), LANG.f("Jobs today %d", int(st.get("done_n", 0))), INK)
	_text(c, RIGHT.position + Vector2(0, 53), LANG.f("Yesterday %d", int(st.get("done_y", 0))), PENCIL)
