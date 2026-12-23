extends Node

## The day (DESIGN.md §5c). By day the camp should sound and feel lived in, and small
## things go wrong that only the warden sorts out. Left alone, each one costs: moods,
## money, a review. The night has its jobs (scripts/night_jobs.gd); the day has these.
##
## Each morning a few events are planned for the day (two on day 1, up to five with a
## full camp), spread between 08:30 and 18:30:
##   litter    rubbish dumped by a facility: hold E to bag it
##   raccoons  raccoons in the bins behind the bistro / shop / pub: E to shoo them
##   delivery  the wholesaler's van at the gate with what you ordered at the businesses'
##             desks (scripts/business/): its driver stacks a box a place on the pallet
##             just inside the barrier (scripts/reception/delivery_driver.gd, the van and
##             the man from `started`; 25. 11. „Krabice u závory“, no note to sign any
##             more) and drives off; a place's hand or you carry each box in
##             (scripts/business/delivery_pallet.gd), only then is it on the shelves
##   lost_kid  a family's boy has wandered off (families only): find him, E
##   noise     tramps or lads keeping the quiet ones awake: talk to the loud party
##   tree      a branch down across a path after the wind: hold E to saw it up
## From day 3 a lodging now and then is one the night director remembers (`haunted`): at
## night, near it, it makes sounds. (There was a job to it, going to look under the bed on a
## guest's word: taken out, the user 5. 11.)
## Each one pages you, shows in the HUD's TODAY list and gets the waypoint. The
## staffroom's hands (scripts/staff/staff_runtime.gd) take the litter, the raccoons, the
## van and the branches off you when their jobs are ticked (staff_jobs / staff_done); one
## on the way is shown on the list with their name, and you may still do it yourself.
##
## Life (P7): loops at the facilities while guests are about (kids at the slide,
## football, the guitar at the fire, the pub through its door) and far-off one-shots
## (an axe, a dog, a moped on the road) so the camp is never silent by day.

const INSTANCE = preload("res://scripts/instance/instance.gd")
signal changed

const INTERIOR_PREP = preload("res://scripts/interior_prep.gd")
const BUSINESS = preload("res://scripts/business/business_runtime.gd")
const LANG = preload("res://scripts/lang.gd")
const FIRST_HOUR := 8.5
const LAST_HOUR := 18.5
const REACH := 3.4
const SFX := "res://assets/sfx/life/"
const KID_SPRITE := "res://assets/textury/npc/host_kid.png"
const DOOM = preload("res://scripts/figures/doom_figure.gd")
const RACCOON_SPRITE := "res://assets/textury/npc/raccoon.png"

## kind -> how long it may wait (minutes), what it costs left alone, what fixing it pays.
const RULES := {
	"litter": {"wait": 180, "hold": 1.4, "fail_mood": -6.0, "ok_mood": 2.0},
	"raccoons": {"wait": 90, "hold": 0.0, "fail_mood": -4.0, "fail_money": 40, "ok_mood": 1.0},
	"delivery": {"wait": 60, "hold": 0.0, "fail_mood": -5.0, "ok_mood": 1.0},
	"lost_kid": {"wait": 180, "hold": 0.0, "fail_mood": -20.0, "ok_mood": 12.0, "tip": 30},
	"noise": {"wait": 120, "hold": 0.0, "fail_mood": -15.0, "ok_mood": 4.0},
	"tree": {"wait": 240, "hold": 3.0, "fail_mood": -4.0, "ok_mood": 2.0},
}

## Facility -> loop, who makes it, when.
const LIFE_LOOPS := {
	"lake_slide": {"file": "kids_slide.mp3", "from": 9.5, "to": 19.5, "db": -6.0},
	"sports_field": {"file": "football.mp3", "from": 10.0, "to": 19.0, "db": -7.0},
	"bonfire": {"file": "guitar_fire.mp3", "from": 17.0, "to": 23.5, "db": -5.0},
	"pub": {"file": "pub_chatter.mp3", "from": 11.0, "to": 23.5, "db": -6.0},
}
const LIFE_ONESHOTS := ["axe.mp3", "dog_far.mp3", "moped.mp3"]
## The delivery's driver: up the road and his walk to the office, game minutes on top of
## its wait (scripts/reception/delivery_driver.gd).
const DRIVER_WAY_MIN := 45

var _events: Array = []
## Lodgings where a guest heard someone in the night: "x:y" -> the day it was said.
var haunted: Dictionary = {}
var _planned_day := -1
var _next_id := 1
var _props: Dictionary = {}   # event id -> Node3D
var _main: Node
var _rng := RandomNumberGenerator.new()
var _target_id := -1
var _work := 0.0
var _loops: Dictionary = {}   # "x:y" -> AudioStreamPlayer3D
var _life_t := 2.0
## How the last few events ended, for the other machine ({id, text, kind}); the ids of
## those already told here.
var _log: Array = []
var _log_seen: Dictionary = {}
var _imported_once := false
## When the first of the orders still to come was seen (game minute; -1 none): the van's
## plate fills from it.
var _van_t0 := -1
var _oneshot_t := 30.0
var _anim_t := 0.0
var _last_abs := 0


## Co-op, the other warden's machine: the host's events, shown (they come with the host's
## camp pulse, import_state) and done from here (what you do goes to the host), never
## planned, started or failed here.
var coop_follow := false
## What you see of it done, on that machine (the host's own line has the takings in it).
const COOP_DONE_LINES := {
	"litter": "Rubbish bagged.", "raccoons": "The raccoons are gone. For now.", "delivery": "The van left its boxes by the barrier.",
	"lost_kid": "Found the boy.", "noise": "The noise is down. For tonight.", "tree": "The path is clear.",
}


## The day's own events planned each morning (off: only those started by hand, a developer
## camp with its day events off: main._tick_day_events).
var planning := true


func setup(main_node: Node) -> void:
	_main = main_node
	_rng.randomize()


func reset() -> void:
	for id in _props.keys():
		_free_props(int(id))
	_events.clear()
	_log.clear()
	_planned_day = -1
	_target_id = -1
	for k in _loops.keys():
		if is_instance_valid(_loops[k]):
			_loops[k].queue_free()
	_loops.clear()


## Every frame. `can_act`: first-person, nothing open.
func tick(delta: float, abs_minute: int, is_day: bool, day_index: int, can_act: bool) -> void:
	_anim_t += delta
	_last_abs = abs_minute
	if _orders_waiting():
		if _van_t0 < 0:
			_van_t0 = abs_minute
	else:
		_van_t0 = -1
	_flag_guests()
	var hour := float(posmod(abs_minute, 1440)) / 60.0
	if planning and not coop_follow and is_day and hour >= 7.0 and _planned_day != day_index:
		_plan(day_index, abs_minute)
	for ev in ([] if coop_follow else _events):
		match str(ev["state"]):
			"pending":
				if abs_minute >= int(ev["at"]):
					_start(ev, abs_minute)
			"open":
				if abs_minute >= int(ev["deadline"]):
					_fail(ev)
				elif str(ev["kind"]) == "noise" and not _guest_exists(int(ev.get("guest_id", -1))):
					_close(ev, "done", "")
	_animate_props()
	_update_target(delta, can_act)
	_life_t -= delta
	if _life_t <= 0.0:
		_life_t = 3.0
		_update_life(hour)
	_oneshot_t -= delta
	if _oneshot_t <= 0.0:
		_oneshot_t = _rng.randf_range(35.0, 110.0)
		if hour >= 7.0 and hour <= 20.0:
			_play_far_oneshot()


## Night falls: what is still open is lost (it was a day's chance).
func on_night() -> void:
	for ev in _events:
		if str(ev["state"]) == "open":
			_fail(ev)
		elif str(ev["state"]) == "pending":
			ev["state"] = "cancelled"
	changed.emit()


func hud_rows() -> Array:
	var rows: Array = []
	for ev in _events:
		if str(ev["state"]) == "open":
			var who := staff_on(int(ev["id"]))
			rows.append({"title": ev["title"], "where": (tr("%s is on it") % who) if who != "" else (tr("Somebody will see to it") if seen_to(ev) else ev["where"])})
	return rows


# ── the staffroom's hands (scripts/staff/staff_runtime.gd) ─────────────────────

## The kinds a hand can see to.
const STAFF_KINDS := ["litter", "raccoons", "delivery", "tree", "lost_kid", "noise"]
const STAFF_RULES := preload("res://core/systems/staff_rules.gd")


## The open events of `kinds` a hand could go to: [{id, kind, pos}].
func staff_jobs(kinds: Array) -> Array:
	var out: Array = []
	for ev in _events:
		if str(ev["state"]) != "open" or not kinds.has(str(ev["kind"])) or not STAFF_KINDS.has(str(ev["kind"])):
			continue
		# The lost boy and the noise are yours while there is time (Richard 8. 11.: "I only
		# help out when needed", and it goes the other way round too).
		if STAFF_RULES.LATE_KINDS.has(str(ev["kind"])) and _last_abs < (int(ev["at"]) + int(ev["deadline"])) / 2:
			continue
		var p := _event_pos(ev)
		if p != Vector3.INF:
			out.append({"id": int(ev["id"]), "kind": str(ev["kind"]), "pos": p})
	return out


func staff_open(id: int) -> bool:
	var ev := _event_by_id(id)
	return not ev.is_empty() and str(ev["state"]) == "open"


## The name of the hand going to event `id` ("" nobody), from the staff's own record
## (so the other warden's list shows it too).
func staff_on(id: int) -> String:
	var st = INSTANCE.core(self).get_state().biz.get("staff", {}) if CoreRoot != null and INSTANCE.core(self).get_state() != null else {}
	if not (st is Dictionary):
		return ""
	var acts: Dictionary = st.get("act", {})
	for slug in acts:
		var a: Dictionary = acts[slug]
		if int(a.get("ev", -1)) == id and str(a.get("do", "")) in ["walk", "work"]:
			for p in st.get("crew", []):
				if str(p.get("slug", "")) == str(slug):
					return str(p.get("name", ""))
	return ""


## A hand has seen to event `id`: as if you had (what it pays, how the guests take it),
## the line with their name. False when it was not open any more.
func staff_done(id: int, who: String) -> bool:
	var ev := _event_by_id(id)
	if ev.is_empty() or str(ev["state"]) != "open":
		return false
	_resolve(ev, who)
	return true


func open_events() -> Array:
	return _events.filter(func(e): return str(e["state"]) == "open").map(func(e): return e.duplicate())


## A hand has it or will get to it: nothing for you (the mark does not lead you there).
func seen_to(ev: Dictionary) -> bool:
	if staff_on(int(ev["id"])) != "":
		return true
	var kind := str(ev["kind"])
	if STAFF_RULES.LATE_KINDS.has(kind) or not STAFF_KINDS.has(kind):
		return false
	var st = INSTANCE.core(self).get_state().biz.get("staff", {}) if CoreRoot != null and INSTANCE.core(self).get_state() != null else {}
	return st is Dictionary and STAFF_RULES.covered(st, kind, float(posmod(_last_abs, 1440)) / 60.0, INSTANCE.core(self).get_day())


## The van waiting at the gate: its note is in the folder on the reception desk (the user
## 25. 10.: signed there, as the postman's slip is). The open delivery's id, or -1.
func delivery_waiting() -> int:
	for ev in _events:
		if str(ev["state"]) == "open" and str(ev["kind"]) == "delivery":
			return int(ev["id"])
	return -1


## The open delivery (its id, `started`: the game minute the van came), or {}: the van
## and its driver are drawn from it (scripts/reception/delivery_driver.gd).
func delivery_event() -> Dictionary:
	for ev in _events:
		if str(ev["state"]) == "open" and str(ev["kind"]) == "delivery":
			return ev.duplicate()
	return {}


## The day of the van a new order goes on (the user 4. 11.: "when I order several
## deliveries, merge them all into one van, the nearest one to come"): today's while it is
## still on its way, or before this morning's plan (7:00, FIRST_HOUR) when anything is due
## today (one is sent for it then); else tomorrow's.
func next_van_day(day: int) -> int:
	for ev in _events:
		if str(ev["kind"]) == "delivery" and str(ev["state"]) == "pending":
			return day
	var hour := float(posmod(_last_abs, 1440)) / 60.0
	if _planned_day != day and hour < 7.0:
		return day
	return day + 1


func _orders_waiting() -> bool:
	var st = INSTANCE.core(self).get_state() if CoreRoot != null else null
	return st != null and st.biz is Dictionary and not ((st.biz as Dictionary).get("orders", []) as Array).is_empty()


## The wholesaler's van as a plate on the right like the post's (the user 4. 11.: "make a
## notification on the right that the delivery is on its way, the same as the post"), from
## the order till it is signed for: {icon: "van" (on its way, the bar filling as it comes)
## or "note" (its driver at the counter, the bar his patience running down), left: 0..1},
## or {} when nothing is coming.
func van_hud_row(abs_minute: int) -> Dictionary:
	for ev in _events:
		if str(ev["kind"]) != "delivery":
			continue
		match str(ev["state"]):
			"open":
				var at_desk := int(ev.get("started", ev["at"])) + DRIVER_WAY_MIN
				if abs_minute < at_desk:
					return {"icon": "van", "left": 1.0, "ev": int(ev["id"])}
				var span := maxf(1.0, float(int(ev["deadline"]) - at_desk))
				return {"icon": "note", "left": clampf(float(int(ev["deadline"]) - abs_minute) / span, 0.0, 1.0), "ev": int(ev["id"])}
			"pending":
				var from := float(_van_t0) if _van_t0 >= 0 and _van_t0 < int(ev["at"]) else float(int(ev["at"]) - 240)
				# On its own day only: ordered yesterday, the bar starts this morning.
				from = maxf(from, minf(float(int(ev["at"]) / 1440 * 1440) + FIRST_HOUR * 60.0 - 90.0, float(int(ev["at"])) - 30.0))
				if float(abs_minute) < from:
					return _van_day_word(int(ev["at"]) / 1440 + 1, abs_minute)
				return {"icon": "van", "left": clampf((float(abs_minute) - from) / maxf(1.0, float(int(ev["at"])) - from), 0.0, 1.0)}
	if not _orders_waiting():
		return {}
	# Ordered, the van not sent yet (tomorrow's, or this morning's before its plan): the bar
	# against the latest it can come.
	var due := 1 << 30
	for o in INSTANCE.core(self).get_state().biz.get("orders", []):
		due = mini(due, int((o as Dictionary).get("due_day", 0)))
	# Not today: TOMORROW on the plate, no bar (playtest 13. 11.: the bar ran from the order
	# through the night and the van came the next day).
	var day_start := float((due - 1) * 1440) + FIRST_HOUR * 60.0 - 90.0
	if float(abs_minute) < day_start:
		return _van_day_word(due, abs_minute)
	var t0 := maxf(float(_van_t0) if _van_t0 >= 0 else float(abs_minute), day_start)
	var latest := float((due - 1) * 1440) + LAST_HOUR * 60.0
	return {"icon": "van", "left": clampf((float(abs_minute) - t0) / maxf(1.0, latest - t0), 0.0, 0.95)}


## The van's day on the plate before its morning, no bar: TOMORROW, and from midnight TODAY
## (playtest 14. 11.: at midnight the bar started and ran through the night).
func _van_day_word(day: int, abs_minute: int) -> Dictionary:
	if day > abs_minute / 1440 + 1:
		return {"icon": "van", "left": 0.0, "tomorrow": true}
	return {"icon": "van", "left": 0.0, "today": true}


## How many orders the van has brought (due today or before), for the driver's word.
func delivery_orders() -> int:
	var st = INSTANCE.core(self).get_state() if CoreRoot != null else null
	var biz: Dictionary = st.biz if st != null and st.get("biz") is Dictionary else {}
	var n := 0
	for o in biz.get("orders", []):
		if int((o as Dictionary).get("due_day", 0)) <= INSTANCE.core(self).get_day():
			n += 1
	return n


## The boxes are off the van (its driver at the pallet, or a hand helping him): the van's
## boxes go on the pallet by the barrier.
func sign_delivery() -> bool:
	var ev := _event_by_id(delivery_waiting())
	if ev.is_empty():
		return false
	_resolve(ev)
	return true


func _office_pos() -> Vector3:
	var office := _main.find_child("MainBuilding", true, false) as Node3D if _main != null else null
	return office.global_position if office != null else Vector3.INF


## Hint for the thing in front of the player ("" when nothing).
func hint() -> String:
	var ev := _event_by_id(_target_id)
	if ev.is_empty():
		return ""
	match str(ev["kind"]):
		"litter":
			return "[E] Bag the rubbish"
		"raccoons":
			return "[E] Shoo the raccoons"
		"lost_kid":
			return "[E] \"Come on, your mum is looking for you.\""
		"tree":
			return "[E] Saw up the branch"
	return ""


## E pressed. True when it was for a day event (instant ones resolve here).
func try_interact() -> bool:
	var ev := _event_by_id(_target_id)
	if ev.is_empty():
		return false
	if float((RULES[str(ev["kind"])] as Dictionary).get("hold", 0.0)) > 0.0:
		return true
	_resolve(ev)
	return true


## The player talked to a guest (main._talk_to_guest): settles a noise complaint.
## A haunted lodging within `radius` m of `pos` (the night director's "room_sounds").
func haunted_near(pos: Vector3, radius: float) -> Vector3:
	for k in haunted.keys():
		var c := Vector2i(int(str(k).get_slice(":", 0)), int(str(k).get_slice(":", 1)))
		var p := _grid_world(c)
		if p != Vector3.INF and Vector2(p.x - pos.x, p.z - pos.z).length() < radius:
			return p
	return Vector3.INF


func on_talked_to(guest: Dictionary) -> void:
	for ev in _events:
		if str(ev["state"]) == "open" and str(ev["kind"]) == "noise" and int(ev.get("guest_id", -1)) == int(guest.get("id", -2)):
			_resolve(ev)
			_report("%s: \"Fine, fine. We'll keep it down.\"" % str(guest.get("name", "They")), 1)


## A knock on the door of `key`, a lodging: a noise complaint about whoever is in it is
## settled, as a word with them outdoors is. Whether it was.
func on_knocked(key: String) -> bool:
	for ev in _events:
		if str(ev["state"]) != "open" or str(ev["kind"]) != "noise":
			continue
		for g in _active_guests():
			if int(g.get("id", -2)) != int(ev.get("guest_id", -1)):
				continue
			var at := _lodging_of(g)
			if "%d:%d" % [at.x, at.y] == key:
				on_talked_to(g)
				return true
	return false


func export_state() -> Dictionary:
	var evs: Array = []
	for ev in _events:
		if str(ev["state"]) == "open" or str(ev["state"]) == "pending":
			evs.append(ev.duplicate(true))
	return {"events": evs, "planned_day": _planned_day, "next_id": _next_id, "haunted": haunted.duplicate(), "log": _log.duplicate(true)}


## A save loaded, or (co-op, the other machine) the host's events as they now are: what
## is still open keeps its props and sounds (they were all torn down and rebuilt on every
## change, the raccoons' bin loop starting over each time); on the other machine a new
## event pages you and the host's line on how one ended is shown (they never were).
func import_state(data: Dictionary) -> void:
	_planned_day = int(data.get("planned_day", -1))
	_next_id = int(data.get("next_id", 1))
	haunted = (data.get("haunted", {}) as Dictionary).duplicate() if data.get("haunted", {}) is Dictionary else {}
	var was_open := {}
	var worked := {}
	for ev in _events:
		if str(ev["state"]) == "open":
			was_open[int(ev["id"])] = true
			worked[int(ev["id"])] = float(ev.get("work", 0.0))
	var incoming: Array = []
	var ids := {}
	# The rubbish whose sack is in your arms stays bagged here (carry.gd); any other "bagged"
	# (a save, the host's pulse) is rubbish lying where it was.
	var carry := get_tree().get_first_node_in_group("carry") if is_inside_tree() else null
	var held_ev := int(carry.held.get("ev", -1)) if carry != null and str(carry.held.get("kind", "")) == "sack" else -1
	for e in data.get("events", []):
		# (From an old save: a job since taken out of the game.)
		if e is Dictionary and not RULES.has(str((e as Dictionary).get("kind", ""))):
			continue
		if e is Dictionary:
			var ev_in := (e as Dictionary).duplicate(true)
			if int(ev_in["id"]) == held_ev:
				ev_in["bagged"] = true
			else:
				ev_in.erase("bagged")
			# (What was done of it here since the host sent this.)
			if float(worked.get(int(ev_in["id"]), 0.0)) > float(ev_in.get("work", 0.0)):
				ev_in["work"] = worked[int(ev_in["id"])]
			incoming.append(ev_in)
			ids[int(e["id"])] = true
	for id in _props.keys():
		if not ids.has(int(id)) or not was_open.has(int(id)):
			# Finished by another warden: heard where it was.
			var was := _event_by_id(int(id))
			if float(worked.get(int(id), 0.0)) > 0.5 and OUTDOOR_KIND.has(str(was.get("kind", ""))):
				var at_work = OUTDOOR.of(_world())
				if at_work != null:
					at_work.done(str(OUTDOOR_KIND[str(was["kind"])]), _event_pos(was))
			_free_props(int(id))
	if not ids.has(_target_id):
		_target_id = -1
		_work = 0.0
		_clear_work()
	_events = incoming
	var tell := coop_follow and _imported_once
	for ev in _events:
		var id := int(ev["id"])
		if str(ev["state"]) != "open":
			continue
		if not was_open.has(id) or not _props.has(id):
			_spawn_props(ev)
		elif float(ev.get("work", 0.0)) > float(worked.get(id, 0.0)):
			# (The last stroke before a hand let go comes only here: its "aw" is over by then.)
			show_work(id, float(ev["work"]))
		if tell and not was_open.has(id) and not _log_seen.has(id):
			_tell_started(ev)
	for entry in data.get("log", []):
		var lid := int((entry as Dictionary).get("id", -1))
		if _log_seen.has(lid):
			continue
		_log_seen[lid] = true
		if tell:
			_report(str(entry.get("text", "")), int(entry.get("kind", 1)))
	_imported_once = true
	changed.emit()


# ── debug (shot driver) ───────────────────────────────────────────────────────

## Starts one event of `kind` now. Returns it, or {} when the camp has nothing for it.
func debug_start(kind: String) -> Dictionary:
	var ev := _make(kind, _last_abs, _active_guests())
	if ev.is_empty():
		return {}
	_events.append(ev)
	_start(ev, _last_abs)
	return ev


## Puts the player `dist` metres from the newest open event, looking at it.
func debug_goto(dist: float = 2.4) -> void:
	var player = _main.get("_player")
	for i in range(_events.size() - 1, -1, -1):
		var ev: Dictionary = _events[i]
		if str(ev["state"]) != "open":
			continue
		var p := _event_pos(ev)
		if p == Vector3.INF:
			return
		var from := p + Vector3(dist, 0.0, dist * 0.4).normalized() * dist
		player.global_position = _ground(from) + Vector3(0, 0.1, 0)
		var to := p - from
		player.rotation.y = atan2(-to.x, -to.z)
		var head = player.get_node_or_null("Head")
		if head != null:
			head.rotation.x = -0.25
		return


# ── planning ──────────────────────────────────────────────────────────────────

func _plan(day_index: int, abs_minute: int) -> void:
	_planned_day = day_index
	_events = _events.filter(func(e): return str(e["state"]) == "open")
	var guests := _active_guests()
	var count := clampi(1 + int(ceil(float(day_index) / 2.0)) + (1 if guests.size() >= 4 else 0), 2, 5)
	var pool := _available_kinds(guests)
	if pool.is_empty() and not BUSINESS.due_today():
		return
	pool.shuffle()
	var kinds: Array = []
	# The van comes whenever there is something ordered for today (not by chance).
	if BUSINESS.due_today():
		kinds.append("delivery")
	for k in pool:
		if kinds.size() >= count:
			break
		kinds.append(k)
	# A second lot of rubbish when there is room for it.
	if kinds.size() < count and pool.has("litter"):
		kinds.append("litter")
	var day_start := abs_minute - posmod(abs_minute, 1440)
	var start := maxi(abs_minute + 20, day_start + int(FIRST_HOUR * 60.0))
	var end := day_start + int(LAST_HOUR * 60.0)
	if end <= start:
		return
	for i in kinds.size():
		var at := start + int(float(end - start) * (float(i) + _rng.randf_range(0.1, 0.9)) / float(kinds.size()))
		var ev := _make(str(kinds[i]), at, guests)
		if not ev.is_empty():
			_events.append(ev)
	changed.emit()


func _available_kinds(guests: Array) -> Array:
	var out: Array = []
	# Rubbish is what guests leave: an empty camp has none (a branch, the raccoons, the
	# van come anyway).
	if _guests_in_camp() > 0:
		out.append("litter")
	if not _coords_of(["restaurant", "vecerka", "pub", "corn_stand"]).is_empty():
		out.append("raccoons")
	var arch := guests.map(func(g): return str(g.get("archetype", "")))
	if arch.has("family"):
		out.append("lost_kid")
	var loud := arch.has("tramp") or arch.has("drunk")
	var quiet := arch.has("picker") or arch.has("quiet_guy") or arch.has("family")
	if loud and quiet:
		out.append("noise")
	if not _coords_of(["path"]).is_empty() and (_rng.randf() < 0.45 or _windy()):
		out.append("tree")
	var day := int(INSTANCE.core(self).get_state().day) if INSTANCE.core(self).get_state() != null else 1
	var lodged := guests.filter(func(g): return _lodging_of(g).x >= 0)
	if day >= 3 and not lodged.is_empty() and _rng.randf() < 0.5:
		var c := _lodging_of(lodged[_rng.randi_range(0, lodged.size() - 1)])
		haunted["%d:%d" % [c.x, c.y]] = day
	return out


func _lodging_of(g: Dictionary) -> Vector2i:
	for slot_any in (g.get("lodging_slots", []) if g.get("lodging_slots", []) is Array else []):
		if slot_any is Dictionary:
			var c = (slot_any as Dictionary).get("coord", null)
			if c is Vector2i:
				return c
			var key := str((slot_any as Dictionary).get("accommodation_key", ""))
			if key.contains(":"):
				return Vector2i(int(key.get_slice(":", 0)), int(key.get_slice(":", 1)))
	return Vector2i(-1, -1)


func _make(kind: String, at: int, guests: Array) -> Dictionary:
	var ev := {"id": _next_id, "kind": kind, "at": at, "state": "pending", "deadline": at + int(RULES[kind]["wait"]), "coord": [-1, -1]}
	_next_id += 1
	match kind:
		"litter":
			var c := _pick(["bonfire", "pub", "restaurant", "lake_slide", "sports_field", "vecerka", "shower_block", "toilet_block"])
			if c.x < 0:
				c = _pick(["path"])
			if c.x < 0:
				return {}
			var label := _label_at(c)
			ev.merge({"title": "Rubbish dumped", "short": "Rubbish", "where": "By the %s" % label, "coord": [c.x, c.y], "label": label}, true)
		"raccoons":
			var r := _pick(["restaurant", "vecerka", "pub"])
			if r.x < 0:
				return {}
			ev.merge({"title": "Raccoons in the bins", "short": "Raccoons", "where": "Behind the %s" % _label_at(r), "coord": [r.x, r.y]}, true)
		"delivery":
			ev.merge({"title": "The wholesaler's van", "short": "Van", "where": "Boxes by the barrier", "gate": true}, true)
		"lost_kid":
			var fam: Array = guests.filter(func(g): return str(g.get("archetype", "")) == "family")
			if fam.is_empty():
				return {}
			var g: Dictionary = fam[_rng.randi_range(0, fam.size() - 1)]
			var spot := _edge_spot()
			ev.merge({"title": "A boy is missing", "short": "Boy", "where": "%s: he was here a minute ago" % str(g.get("name", "The family")), "coord": [spot.x, spot.y], "guest_id": int(g.get("id", -1)), "family": str(g.get("name", "The family"))}, true)
			# Sometimes he has gone through the wicket gate into the corn maze.
			var corn = _main.find_child("CornField", true, false) if _main != null else null
			if corn != null and _rng.randf() < 0.45:
				var ends: Array = corn.dead_ends()
				if not ends.is_empty():
					var t: Vector3 = corn.tile_world(ends[_rng.randi_range(0, ends.size() - 1)])
					ev["pos"] = [t.x, t.y, t.z]
					ev["where"] = "Small footprints through the wicket gate into the corn"
		"noise":
			var loud: Array = guests.filter(func(g): return ["tramp", "drunk"].has(str(g.get("archetype", ""))))
			if loud.is_empty():
				return {}
			var g2: Dictionary = loud[_rng.randi_range(0, loud.size() - 1)]
			ev.merge({"title": "Noise complaint", "short": "Noise", "where": "Talk to %s" % str(g2.get("name", "them")), "guest_id": int(g2.get("id", -1)), "guest_name": str(g2.get("name", ""))}, true)
		"tree":
			var p := _pick(["path"])
			if p.x < 0:
				return {}
			ev.merge({"title": "A branch across the path", "short": "Branch", "where": "On the path", "coord": [p.x, p.y]}, true)
	return ev


func _start(ev: Dictionary, abs_minute: int) -> void:
	ev["deadline"] = abs_minute + int(RULES[str(ev["kind"])]["wait"])
	if str(ev["kind"]) == "delivery":
		# He drives up and walks to the office first: the wait is at the counter.
		ev["started"] = abs_minute
		ev["deadline"] = int(ev["deadline"]) + DRIVER_WAY_MIN
	if str(ev["kind"]) == "noise" and not _guest_exists(int(ev.get("guest_id", -1))):
		ev["state"] = "cancelled"
		return
	if str(ev["kind"]) == "lost_kid" and not _guest_exists(int(ev.get("guest_id", -1))):
		ev["state"] = "cancelled"
		return
	if str(ev["kind"]) == "litter" and _guests_in_camp() == 0:
		ev["state"] = "cancelled"
		return
	ev["state"] = "open"
	_spawn_props(ev)
	_tell_started(ev)
	changed.emit()


## On your pager, unless a hand will see to it: then a plain line, no beep.
func _tell_started(ev: Dictionary) -> void:
	if seen_to(ev):
		_report(tr(_start_line(ev)), 0)
		return
	var hud = _hud()
	if hud != null and hud.has_method("push_pager"):
		hud.push_pager(tr("Pager: %s") % tr(_start_line(ev)), 2, "day_events", "van" if str(ev.kind) == "delivery" else "d%s" % str(ev.id))


func _start_line(ev: Dictionary) -> String:
	var line := ""
	match str(ev["kind"]):
		"litter":
			line = "Someone has dumped a bin bag by the %s. Guests are complaining." % str(ev.get("label", "path"))
		"raccoons":
			line = "Something is in the bins behind the %s." % _label_at(_coord(ev))
		"delivery":
			line = "The wholesaler's van is here. The driver is stacking the boxes by the barrier."
		"lost_kid":
			line = "%s: \"Have you seen our boy? Red cap. He was right here.\"" % str(ev.get("family", "The family"))
		"noise":
			line = "Complaint: \"%s are making a racket. Some of us came here for the quiet.\"" % str(ev.get("guest_name", "Somebody"))
		"tree":
			line = "A branch has come down across the path."
	return line


## The host: the other warden sorted out event `id` (INSTANCE.coop(self).send_request "day_event").
func coop_resolve(id: int) -> void:
	var ev := _event_by_id(id)
	if not ev.is_empty() and str(ev["state"]) == "open":
		_resolve(ev)


func _resolve(ev: Dictionary, by := "") -> void:
	var news = _news()
	if news != null:
		ev["by"] = news.NOBODY if by != "" or str(ev["kind"]) == "delivery" else news.doer()
	if coop_follow:
		# Done in the host's camp (what it pays and how the guests take it); here, how it went.
		INSTANCE.coop(self).send_request("day_event", [int(ev["id"])])
		_close(ev, "done", str(COOP_DONE_LINES.get(str(ev["kind"]), "")))
		return
	var rules: Dictionary = RULES[str(ev["kind"])]
	var text := ""
	match str(ev["kind"]):
		"litter":
			text = "Rubbish bagged."
		"raccoons":
			text = "The raccoons are gone. For now."
			_sfx_at("shoo.mp3", _event_pos(ev), 0.0)
		"delivery":
			var n: int = INSTANCE.core(self).actions.biz_unload(INSTANCE.core(self).get_day()) if INSTANCE.core(self).actions != null else 0
			text = LANG.f("The van left %d box(es) on the pallet by the barrier.", [n]) if n > 0 else "The van has been."
		"lost_kid":
			text = "Found the boy. %s: \"Thank God. Here, for your trouble.\" +$%d" % [str(ev.get("family", "The family")), int(rules.get("tip", 0))]
			if INSTANCE.core(self).actions != null:
				INSTANCE.core(self).actions.add_money(int(rules.get("tip", 0)))
			_mood_for(float(rules["ok_mood"]), "They found him. Good staff here.", ["family"])
		"noise":
			text = "The noise is down. For tonight."
		"tree":
			text = "The path is clear."
	if str(ev["kind"]) != "lost_kid":
		_mood_for(float(rules.get("ok_mood", 0.0)), "", [])
	if by != "":
		text = "%s: %s" % [by, tr(text)]
	_close(ev, "done", text)


func _fail(ev: Dictionary) -> void:
	var rules: Dictionary = RULES[str(ev["kind"])]
	var text := ""
	var thought := ""
	var who: Array = []
	match str(ev["kind"]):
		"litter":
			text = "Nobody bagged the rubbish by the %s." % str(ev.get("label", "path"))
			thought = "Rubbish everywhere by the %s. Nobody picks it up." % str(ev.get("label", "path"))
		"raccoons":
			text = "The raccoons got into the stores: -$%d." % int(rules.get("fail_money", 0))
			thought = "Something got into the food. Lovely."
			if INSTANCE.core(self).actions != null:
				INSTANCE.core(self).actions.add_money(-int(rules.get("fail_money", 0)))
		"delivery":
			# (The van never waits for anybody now: its boxes are on the pallet all the same.)
			_resolve(ev)
			return
		"lost_kid":
			text = "The boy came back by himself at dusk. He will not say where he was."
			thought = "He came back by himself. He keeps humming something."
			who = ["family"]
		"noise":
			text = "Nobody did anything about the noise."
			thought = "Nobody did anything about the racket. Never again."
			who = ["picker", "quiet_guy", "family"]
		"tree":
			text = "The branch is still across the path."
			thought = "A tree across the path all day. Is anyone running this place?"
	_mood_for(float(rules.get("fail_mood", 0.0)), thought, who)
	_close(ev, "failed", text)


func _close(ev: Dictionary, state: String, text: String) -> void:
	ev["state"] = state
	if not text.is_empty() and not coop_follow:
		_log.append({"id": int(ev["id"]), "text": text, "kind": 1 if state == "done" else 3})
		while _log.size() > 8:
			_log.pop_front()
	_log_seen[int(ev["id"])] = true
	if state == "done" and OUTDOOR_KIND.has(str(ev["kind"])) and _props.has(int(ev["id"])):
		var at_work = OUTDOOR.of(_world())
		if at_work != null:
			at_work.done(str(OUTDOOR_KIND[str(ev["kind"])]), _event_pos(ev))
	_free_props(int(ev["id"]))
	if _target_id == int(ev["id"]):
		_target_id = -1
		_work = 0.0
		_clear_work()
	# (Whoever sorted it out knows: work_news.gd. What the boy's family says is said to them.)
	var news = _news()
	if not text.is_empty() and (state != "done" or str(ev["kind"]) == "lost_kid" or news == null or not news.mine(int(ev.get("by", -1)))):
		_report(text, 1 if state == "done" else 3)
	# Sorted: the same sound as a room's job done (interior_tasks), on every machine.
	if state == "done":
		_done_sound()
	changed.emit()


var _done_player: AudioStreamPlayer


func _done_sound() -> void:
	if _done_player == null:
		_done_player = AudioStreamPlayer.new()
		_done_player.stream = load("res://assets/sfx/rooms/task_done.mp3") if ResourceLoader.exists("res://assets/sfx/rooms/task_done.mp3") else null
		_done_player.volume_db = -5.0
		add_child(_done_player)
	if _done_player.stream != null:
		_done_player.play()


# ── the player at it ──────────────────────────────────────────────────────────

func _update_target(delta: float, can_act: bool) -> void:
	# E let go (or nothing to work): the mouse is the eye's again.
	if not (can_act and INSTANCE.input(self).is_action_pressed("interact")):
		var pl2 = _main.get("_player") if _main != null else null
		if pl2 != null and pl2.has_method("lock_look"):
			pl2.lock_look("day_events", false)
	var cam := _camera()
	var best := -1
	if can_act and cam != null:
		var best_score := INF
		var fwd := -cam.global_transform.basis.z
		for ev in _events:
			# Talked out (noise): not an E spot; the
			# rubbish bagged is in your arms (or set down), not where it lay.
			# (The van's note is signed at the reception, not at the van: delivery_waiting.)
			if str(ev["state"]) != "open" or str(ev["kind"]) in ["noise", "delivery"] or bool(ev.get("bagged", false)):
				continue
			var p := _event_pos(ev) + Vector3(0, 0.5, 0)
			var to := p - cam.global_position
			var d := to.length()
			var reach := REACH
			if d > reach or d < 0.01:
				continue
			var dot := (to / d).dot(fwd)
			if dot < 0.6:
				continue
			var score := d * (2.0 - dot)
			if score < best_score:
				best_score = score
				best = int(ev["id"])
	_working = false
	if best != _target_id:
		_target_id = best
		_clear_work()
	var ev := _event_by_id(_target_id)
	if ev.is_empty():
		_work = 0.0
		return
	# What was done of it stays done, by you or by another warden.
	_work = float(ev.get("work", 0.0))
	var hold := float((RULES[str(ev["kind"])] as Dictionary).get("hold", 0.0))
	if hold <= 0.0:
		return
	if can_act and InputMap.has_action("interact") and INSTANCE.input(self).is_action_pressed("interact"):
		# Worked by a gesture (scripts/ui/gesture.gd, the brief of 21. 10.): E held, the saw
		# to and fro, the rubbish picked up and bagged down and up; the eye stays still.
		var pl = _main.get("_player") if _main != null else null
		if pl != null and pl.has_method("lock_look") and not bool(pl.get("look_locked")):
			_gesture.reset()
			_gesture.kind = "sweep" if str(ev["kind"]) == "tree" else "pick"
		if pl != null and pl.has_method("lock_look"):
			pl.lock_look("day_events", true)
		var motion: Vector2 = pl.take_gesture_motion() if pl != null and pl.has_method("take_gesture_motion") else Vector2.ZERO
		var strokes: int = _gesture.feed(motion, delta, 360.0)
		_working = true
		if strokes > 0:
			_work += float(strokes) / float(GESTURE.strokes_for(hold))
			var at_work = OUTDOOR.of(_world())
			if at_work != null:
				at_work.stroke(str(OUTDOOR_KIND.get(str(ev["kind"]), "bag")), OUTDOOR.spot(cam, _event_pos(ev)))
			show_work(int(ev["id"]), _work)
		var hud = _hud()
		if hud != null and hud.has_method("set_work_progress"):
			_hud_up = true
			if str(ev["kind"]) == "tree":
				hud.set_work_progress(tr("SAWING"), _work, "Sawing")
			else:
				hud.set_work_progress(tr("BAGGING RUBBISH"), _work, "Bagging")
			if hud.has_method("set_work_gesture"):
				hud.set_work_gesture(_gesture.offset / 3.6, _gesture.kind if _gesture.idle > 2.4 else "", strokes > 0)
		if _work >= 1.0:
			if not (str(ev["kind"]) == "litter" and _sack_to_carry(ev)):
				_resolve(ev)
	elif _hud_up:
		_clear_work()


const OUTDOOR = preload("res://scripts/camp/outdoor_work.gd")
const OUTDOOR_KIND := {"tree": "saw", "litter": "bag"}
## Your hands are on it now (E held), and the HUD has its bar up for it.
var _working := false
var _hud_up := false


## So much of event `id` is done, by you or by another warden (coop_camp "aw"): its pieces go
## one by one (_spawn_props "piece"), and whoever goes on goes on from there.
func show_work(id: int, share: float, live := true) -> void:
	var ev := _event_by_id(id)
	if ev.is_empty() or str(ev["state"]) != "open":
		return
	ev["work"] = maxf(float(ev.get("work", 0.0)), minf(share, 0.99))
	var root = _props.get(id, null)
	if root == null or not is_instance_valid(root):
		return
	var pieces: Array = []
	for n in (root as Node3D).find_children("*", "Node3D", true, false):
		if n.has_meta("piece"):
			pieces.append(n)
	var gone := mini(int(float(ev["work"]) * float(pieces.size() + 1)), pieces.size())
	for i in gone:
		var piece := pieces[i] as Node3D
		if piece.visible:
			piece.visible = false
			var at_work = OUTDOOR.of(_world()) if live else null
			if at_work != null:
				at_work.piece_gone(str(OUTDOOR_KIND.get(str(ev["kind"]), "bag")), piece.global_position)


## Co-op: what you are at, how far it is and on which event ([] nothing).
func coop_progress() -> Array:
	var ev := _event_by_id(_target_id) if _working else {}
	return [] if ev.is_empty() else [str(OUTDOOR_KIND.get(str(ev["kind"]), "bag")), snappedf(_work, 0.01), int(ev["id"])]


const GESTURE = preload("res://scripts/ui/gesture.gd")
var _gesture = GESTURE.new()


## Bagged: the sack in your arms (scripts/ambient/carry.gd), and the rubbish is done when
## it goes in the dumpsters (sack_binned), not before (the brief of 21. 10.: carry it where
## it belongs). A camp without dumpsters: done as it was, the moment it is bagged.
func _sack_to_carry(ev: Dictionary) -> bool:
	var carry := get_tree().get_first_node_in_group("carry")
	if carry == null or not carry.any_dumpsters() or not carry.take_work("sack", int(ev["id"])):
		return false
	ev["bagged"] = true
	_free_props(int(ev["id"]))
	_working = false
	_clear_work()
	_report("Bagged. Into the dumpsters with it.", 0)
	changed.emit()
	return true


## The sack went in the dumpsters (carry.gd): that rubbish is done.
func sack_binned(id: int) -> void:
	var ev := _event_by_id(id)
	if not ev.is_empty() and str(ev["state"]) == "open":
		_resolve(ev)


## Co-op: what your hands are on now ("saw" a branch, "bag" the rubbish, "" nothing).
func coop_work() -> String:
	if not _working or _work <= 0.0:
		return ""
	var ev := _event_by_id(_target_id)
	return "" if ev.is_empty() else ("saw" if str(ev["kind"]) == "tree" else "bag")


func _clear_work() -> void:
	_hud_up = false
	var hud = _hud()
	if hud != null and hud.has_method("clear_work_progress"):
		hud.clear_work_progress()


# ── props in the world ────────────────────────────────────────────────────────

func _spawn_props(ev: Dictionary) -> void:
	var world := _world()
	if world == null:
		return
	var pos := _event_pos(ev)
	if pos == Vector3.INF:
		return
	var root := Node3D.new()
	root.name = "DayEvent_%s" % str(ev["kind"])
	world.add_child(root)
	root.global_position = pos
	var rng := RandomNumberGenerator.new()
	rng.seed = int(ev["id"]) * 7919
	match str(ev["kind"]):
		"litter":
			# The bin bag is a sprite like the rest of the rubbish round it.
			_sprite(root, "res://assets/textury/mess/litter_binbag.png", 0.75, Vector3.ZERO)
			for k in ["cans", "papers", "bottles"]:
				var m: Dictionary = INTERIOR_PREP.build_mess(root, Vector3(rng.randf_range(-0.7, 0.7), 0.02, rng.randf_range(-0.7, 0.7)), k, rng)
				(m["body"] as Node).queue_free()
				(m["root"] as Node).set_meta("piece", true)
		"raccoons":
			_cylinder(root, Vector3(0, 0.45, 0), 0.3, 0.9, Color(0.42, 0.44, 0.42))
			var lid := _cylinder(root, Vector3(0.4, 0.04, 0.2), 0.32, 0.04, Color(0.38, 0.4, 0.38))
			lid.rotation.z = 0.2
			for i in 2:
				var s := _sprite(root, RACCOON_SPRITE, 0.55, Vector3(-0.5 + i * 0.9, 0.0, 0.55 - i * 0.3))
				s.set_meta("hop", float(i) * 1.3)
			_loop_at(root, "raccoons_bin.mp3", -4.0, 18.0)
		"delivery":
			# The van and its driver are the office's (scripts/reception/delivery_driver.gd:
			# up the road, out, to the counter, back): nothing stands at the gate here.
			if _driver_drawn():
				root.queue_free()
				return
			# The wholesaler's Avia (Grok faces); the old white box when the art is missing.
			var white := Color(0.86, 0.86, 0.82)
			if ResourceLoader.exists(TOWN + "van_side.png"):
				_avia(root)
				_loop_at(root, "van_horn.mp3", -6.0, 40.0, true)
				_props[int(ev["id"])] = root
				return
			_box(root, Vector3(0, 1.25, -0.5), Vector3(2.0, 1.9, 3.2), white)
			_box(root, Vector3(0, 1.0, 1.65), Vector3(2.0, 1.4, 1.1), white)
			_box(root, Vector3(0, 1.45, 2.21), Vector3(1.7, 0.5, 0.02), Color(0.2, 0.26, 0.3))
			_box(root, Vector3(0, 0.6, -0.5), Vector3(2.04, 0.16, 3.24), Color(0.2, 0.42, 0.2))
			for x in [-0.95, 0.95]:
				for z in [-1.4, 1.5]:
					var w := _cylinder(root, Vector3(x, 0.38, z), 0.38, 0.25, Color(0.08, 0.08, 0.08))
					w.rotation.z = PI * 0.5
			for side in [-1.0, 1.0]:
				var l := Label3D.new()
				l.text = "JEDNOTA"
				l.font_size = 48
				l.pixel_size = 0.005
				l.modulate = Color(0.12, 0.4, 0.14)
				l.outline_size = 0
				l.position = Vector3(side * 1.015, 1.45, -0.5)
				l.rotation.y = side * PI * 0.5
				root.add_child(l)
			_loop_at(root, "van_horn.mp3", -6.0, 40.0, true)
		"lost_kid":
			var kid := _sprite(root, KID_SPRITE, 1.2, Vector3.ZERO)
			kid.set_meta("sway", 1.0)
			# Seen from eight sides when the boy has a set (scripts/figures/doom_figure.gd),
			# turned away into the trees, looking for his way.
			var kset := DOOM.set_for(KID_SPRITE)
			if not kset.is_empty():
				var kfig := DOOM.new(kid, kset, 1.2)
				kfig.yaw = float(int(ev.get("id", 0)) * 131 % 360) * PI / 180.0
		"tree":
			# A birch from the camp's own woods (its bark and leaf textures), lying across
			# the path: trunk, a crown of leaf clumps, a few snapped twigs.
			var wg = _main.get("world_generator") if _main != null else null
			var fallen := Node3D.new()
			root.add_child(fallen)
			fallen.rotation.y = rng.randf() * TAU
			var bark := _tree_mat(wg, "birch_bark", 0, Color(0.85, 0.83, 0.78))
			var leaf := _tree_mat(wg, "leaf", 1, Color(0.4, 0.58, 0.28))
			var trunk := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.09
			cyl.bottom_radius = 0.17
			cyl.height = 4.4
			cyl.radial_segments = 7
			trunk.mesh = cyl
			trunk.material_override = bark
			trunk.rotation.z = PI * 0.5
			trunk.position = Vector3(0, 0.16, 0)
			fallen.add_child(trunk)
			for i in 5:
				var blob := MeshInstance3D.new()
				var sm := SphereMesh.new()
				var r := rng.randf_range(0.45, 0.8)
				sm.radius = r
				sm.height = r * 1.5
				sm.radial_segments = 7
				sm.rings = 4
				blob.mesh = sm
				blob.material_override = leaf
				blob.position = Vector3(-1.6 - rng.randf_range(0.0, 1.4), r * 0.55, rng.randf_range(-0.7, 0.7))
				blob.set_meta("piece", true)
				fallen.add_child(blob)
			for i in 3:
				var twig := _cylinder(root, Vector3(rng.randf_range(-1.2, 1.2), 0.05, rng.randf_range(-0.8, 0.8)), 0.03, 0.8, Color(0.36, 0.26, 0.16))
				twig.rotation = Vector3(0, rng.randf() * TAU, PI * 0.5)
	_props[int(ev["id"])] = root
	# (Begun before: a save, a warden who joined.)
	if float(ev.get("work", 0.0)) > 0.0:
		show_work(int(ev["id"]), float(ev["work"]), false)


## The office's delivery_driver.gd is there to draw the van and its man.
func _driver_drawn() -> bool:
	var bi = _main.get("_interior_manager") if _main != null else null
	var office = bi.get("_building_interior") if bi != null else null
	return office != null and office.get("_van_driver") != null


func _free_props(id: int) -> void:
	var n = _props.get(id, null)
	if n != null and is_instance_valid(n):
		n.queue_free()
	_props.erase(id)


func _animate_props() -> void:
	for id in _props.keys():
		var root: Node3D = _props[id]
		if not is_instance_valid(root):
			continue
		for c in root.get_children():
			if c is Sprite3D and c.has_meta("hop"):
				var ph := float(c.get_meta("hop"))
				(c as Sprite3D).position.y = absf(sin(_anim_t * 5.0 + ph)) * 0.12
				(c as Sprite3D).flip_h = sin(_anim_t * 0.7 + ph) > 0.0
			elif c is Sprite3D and c.has_meta("doom"):
				var cam := (c as Sprite3D).get_viewport().get_camera_3d()
				if cam != null:
					(c.get_meta("doom") as DOOM).show(cam.global_position)
			elif c is Sprite3D and c.has_meta("sway"):
				(c as Sprite3D).rotation.z = sin(_anim_t * 1.3) * 0.03


## The camp's tree textures (world_generator) on a plain material: the wind shader
## sways by height, which is wrong for a tree lying on its side.
func _tree_mat(wg, kind: String, variant: int, fallback: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = fallback
	if wg != null and wg.has_method("_tree_material"):
		var wind = wg.call("_tree_material", kind, variant)
		if wind is ShaderMaterial:
			var tex = (wind as ShaderMaterial).get_shader_parameter("albedo_tex")
			if tex is Texture2D:
				mat.albedo_texture = tex
				var c = (wind as ShaderMaterial).get_shader_parameter("albedo_color")
				mat.albedo_color = (c as Color).clamp() if c is Color else Color.WHITE
	return mat


const TOWN := "res://assets/textury/town/"


## The wholesaler's Avia at the gate (Grok faces on its boxes: the side, the cab's front,
## the box's back doors), its back doors open and the order unloaded beside it: a keg,
## the bread trays, a sack of potatoes, a crate of corn, whatever the order had.
func _avia(root: Node3D) -> void:
	var white := Color(0.86, 0.86, 0.82)
	var length := 4.6
	var height := 2.3
	var width := 2.0
	_box(root, Vector3(0, height * 0.5 + 0.35, 0), Vector3(width, height, length), white)
	for side in [-1.0, 1.0]:
		_face_q(root, TOWN + "van_side.png", Vector2(length, height + 0.35), Vector3(side * (width * 0.5 + 0.01), (height + 0.35) * 0.5 + 0.2, 0), side * PI * 0.5 if side > 0 else -PI * 0.5, side < 0)
	_face_q(root, TOWN + "van_front.png", Vector2(width, height * 0.8), Vector3(0, height * 0.42 + 0.2, length * 0.5 + 0.01), 0.0, false)
	_face_q(root, TOWN + "van_back.png", Vector2(width, height), Vector3(0, height * 0.5 + 0.35, -length * 0.5 - 0.01), PI, false)
	for x in [-0.95, 0.95]:
		for z in [-1.5, 1.6]:
			var w := _cylinder(root, Vector3(x, 0.38, z), 0.38, 0.25, Color(0.08, 0.08, 0.08))
			w.rotation.z = PI * 0.5
			# The wheel's face (Grok): tyre, white rim, nuts, mud.
			if ResourceLoader.exists(TOWN + "van_wheel.png"):
				_face_q(root, TOWN + "van_wheel.png", Vector2(0.8, 0.8), Vector3(x + signf(x) * 0.135, 0.38, z), PI * 0.5 if x > 0 else -PI * 0.5, false)
	# What it brought, by the back doors.
	var goods := [["keg.png", 0.7, Vector3(-0.6, 0, -length * 0.5 - 0.9)], ["crates_bread.png", 0.75, Vector3(0.5, 0, -length * 0.5 - 1.0)],
		["sack_potatoes.png", 0.7, Vector3(1.1, 0, -length * 0.5 - 0.5)], ["corn_crate.png", 0.55, Vector3(-1.2, 0, -length * 0.5 - 0.4)]]
	for g in goods:
		_sprite(root, TOWN + str(g[0]), float(g[1]), g[2])


func _face_q(parent: Node3D, path: String, size: Vector2, pos: Vector3, yaw: float, mirror: bool) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if mirror:
		m.uv1_scale = Vector3(-1, 1, 1)
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = INTERIOR_PREP.flat(color)
	parent.add_child(m)
	return m


func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 10
	m.mesh = c
	m.position = pos
	m.material_override = INTERIOR_PREP.flat(color)
	parent.add_child(m)
	return m


func _sprite(parent: Node3D, path: String, height_m: float, pos: Vector3) -> Sprite3D:
	var s := Sprite3D.new()
	if ResourceLoader.exists(path):
		s.texture = load(path)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	if s.texture != null:
		s.pixel_size = height_m / float(s.texture.get_height())
	s.centered = true
	s.offset = Vector2(0, s.texture.get_height() * 0.5 if s.texture != null else 0.0)
	s.position = pos
	parent.add_child(s)
	return s


# ── life ──────────────────────────────────────────────────────────────────────

func _update_life(hour: float) -> void:
	var world := _world()
	if world == null:
		return
	var guests := _active_guests()
	var arch := guests.map(func(g): return str(g.get("archetype", "")))
	var raining := false
	if _main != null and _main.has_method("_is_raining_weather_active"):
		raining = bool(_main.call("_is_raining_weather_active"))
	var wanted := {}
	for type in LIFE_LOOPS.keys():
		var rule: Dictionary = LIFE_LOOPS[type]
		if hour < float(rule["from"]) or hour > float(rule["to"]) or guests.is_empty():
			continue
		if raining and type != "pub":
			continue
		if type == "bonfire" and not (arch.has("tramp") or hour >= 19.0):
			continue
		if type == "sports_field" and not (arch.has("drunk") or arch.has("family") or arch.has("tramp")):
			continue
		for c in _coords_of([type]):
			wanted["%d:%d" % [c.x, c.y]] = [c, rule]
	# Kids by the tents while a family is in.
	if arch.has("family") and hour >= 8.0 and hour <= 20.0 and not raining:
		var tents := _coords_of(["tent_1", "tent_2", "tent_3", "cabin_1", "cabin_2", "cabin_3"])
		if not tents.is_empty():
			wanted["kids"] = [tents[0], {"file": "kids_play.mp3", "db": -9.0}]
	for k in _loops.keys():
		if not wanted.has(k):
			if is_instance_valid(_loops[k]):
				_loops[k].queue_free()
			_loops.erase(k)
	for k in wanted.keys():
		if _loops.has(k) and is_instance_valid(_loops[k]):
			continue
		var c: Vector2i = wanted[k][0]
		var rule2: Dictionary = wanted[k][1]
		var p := _ground(_grid_world(c)) + Vector3(0, 1.2, 0)
		var player := _sfx_at(str(rule2["file"]), p, float(rule2["db"]), 34.0, true)
		if player != null:
			_loops[k] = player


func _play_far_oneshot() -> void:
	var cam := _camera()
	if cam == null:
		return
	var a := _rng.randf() * TAU
	var p := cam.global_position + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(30.0, 45.0)
	_sfx_at(LIFE_ONESHOTS[_rng.randi_range(0, LIFE_ONESHOTS.size() - 1)], p, -8.0, 80.0)


func _sfx_at(file: String, pos: Vector3, db: float, max_dist := 30.0, loop := false) -> AudioStreamPlayer3D:
	var world := _world()
	if world == null or file.is_empty() or pos == Vector3.INF or not ResourceLoader.exists(SFX + file):
		return null
	var p := AudioStreamPlayer3D.new()
	var stream = load(SFX + file)
	if loop and stream is AudioStreamMP3:
		stream = (stream as AudioStreamMP3).duplicate()
		(stream as AudioStreamMP3).loop = true
	p.stream = stream
	p.volume_db = db
	p.max_distance = max_dist
	p.unit_size = 6.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	world.add_child(p)
	p.global_position = pos
	p.play()
	if not loop:
		p.finished.connect(p.queue_free)
	return p


func _loop_at(root: Node3D, file: String, db: float, max_dist: float, repeat_only := false) -> void:
	var p := _sfx_at(file, root.global_position + Vector3(0, 0.8, 0), db, max_dist, not repeat_only)
	if p == null:
		return
	p.reparent(root)
	if repeat_only:
		# A horn now and then, not a drone.
		var t := Timer.new()
		t.wait_time = 25.0
		t.autostart = true
		root.add_child(t)
		t.timeout.connect(func(): if is_instance_valid(p): p.play())


# ── helpers ───────────────────────────────────────────────────────────────────

func _event_by_id(id: int) -> Dictionary:
	if id < 0:
		return {}
	for ev in _events:
		if int(ev["id"]) == id and str(ev["state"]) == "open":
			return ev
	return {}


func _coord(ev: Dictionary) -> Vector2i:
	var c: Array = ev.get("coord", [-1, -1])
	return Vector2i(int(c[0]), int(c[1]))


func _event_pos(ev: Dictionary) -> Vector3:
	if ev.has("pos"):
		var pp: Array = ev["pos"]
		return Vector3(float(pp[0]), float(pp[1]), float(pp[2]))
	if bool(ev.get("gate", false)):
		var gate := get_tree().get_first_node_in_group("camp_gate") if is_inside_tree() else null
		if gate == null:
			return Vector3.INF
		return _ground(Vector3(float(gate.get("gap_center_x")) + 4.2, 0.0, float(gate.get("fence_z")) + 5.0))
	if str(ev["kind"]) == "noise":
		# The loud one where they are; indoors, at their lodging (no mark at all while they
		# were out of sight: playtest 21. 10.).
		var gp := _guest_pos(int(ev.get("guest_id", -1)))
		if gp != Vector3.INF:
			return gp
		var gid := int(ev.get("guest_id", -1))
		var found: Array = _active_guests().filter(func(g): return int(g.get("id", -2)) == gid)
		var lc := _lodging_of(found[0]) if not found.is_empty() else Vector2i(-1, -1)
		return _ground(_grid_world(lc)) if lc.x >= 0 else Vector3.INF
	var c := _coord(ev)
	if c.x < 0:
		return Vector3.INF
	var p := _grid_world(c)
	# Beside the building, not in it, not on it.
	if str(ev["kind"]) in ["litter", "raccoons"]:
		var spot := _spot_beside(c, int(ev.get("id", 0)))
		if spot != Vector3.INF:
			return spot
		var off := Vector3(1.6, 0, 1.1) if (c.x + c.y) % 2 == 0 else Vector3(-1.5, 0, -1.2)
		p += off
	return _ground(p)


## A free spot beside a building (playtest 2026-10-17: a bin bag on a roof, the pub's
## raccoons somewhere inside it, since a fixed offset from the building's cell lands inside
## a 2x2 footprint and the ground ray took the roof): a cell next to the footprint with
## nothing standing on it (a path is fine), at the footprint's edge, on the ground. The
## side is the event's own, so it stays put across saves.
func _spot_beside(c: Vector2i, salt: int) -> Vector3:
	var gm = _main.get("grid_manager") if _main != null else null
	if gm == null or not gm.is_in_bounds(c):
		return Vector3.INF
	var t0 = gm.get_tile(c)
	var occ = t0.occupant if t0 != null and t0.occupied else null
	var foot: Array[Vector2i] = [c]
	if occ != null:
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var cc := c + Vector2i(dx, dy)
				if cc == c or not gm.is_in_bounds(cc):
					continue
				var tt = gm.get_tile(cc)
				if tt != null and tt.occupied and tt.occupant == occ:
					foot.append(cc)
	var options: Array[Vector2i] = []
	var owner_of: Dictionary = {}
	for f in foot:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = f + d
			if foot.has(n) or options.has(n) or not gm.is_in_bounds(n):
				continue
			var tn = gm.get_tile(n)
			if tn == null or tn.tile_type == gm.TILE_LAKE or tn.tile_type == gm.TILE_RESERVED:
				continue
			if tn.occupied and not _is_path_node(tn.occupant):
				continue
			options.append(n)
			owner_of[n] = f
	if options.is_empty():
		return Vector3.INF
	var pick: Vector2i = options[absi(salt * 7 + 3) % options.size()]
	var ts := float(gm.get("tile_size")) if gm.get("tile_size") != null else 4.0
	var near: Vector3 = gm.grid_to_world(owner_of[pick])
	var at: Vector3 = gm.grid_to_world(pick)
	# Close to the wall, in the free cell.
	var p := at + (near - at).normalized() * ts * 0.22
	return _ground_terrain(p)


func _is_path_node(n) -> bool:
	var cur = n
	while cur != null and cur is Node:
		if (cur as Node).has_meta("building_type"):
			return str((cur as Node).get_meta("building_type")) == "path"
		cur = (cur as Node).get_parent()
	return false


## The ground under p, never a roof: a hit well above the terrain is a building.
func _ground_terrain(p: Vector3) -> Vector3:
	var g := _ground(p)
	if g == Vector3.INF or g.y > p.y + 0.6:
		return Vector3(p.x, p.y, p.z)
	return g


func _grid_world(c: Vector2i) -> Vector3:
	var gm = _main.get("grid_manager") if _main != null else null
	if gm == null:
		return Vector3.INF
	return gm.grid_to_world(c)


func _ground(p: Vector3) -> Vector3:
	if p == Vector3.INF:
		return p
	var world := _world()
	if world == null or world.get_world_3d() == null:
		return p
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p + Vector3(0, -30, 0))
	q.collide_with_areas = false
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() and float(hit["position"].y) < p.y + 3.0 else p


## A spot near the camp's edge, among the trees: where a boy would wander off to.
func _edge_spot() -> Vector2i:
	var gm = _main.get("grid_manager") if _main != null else null
	var w := int(gm.get("grid_width")) if gm != null else 20
	var h := int(gm.get("grid_height")) if gm != null else 20
	var side := _rng.randi_range(0, 3)
	match side:
		0:
			return Vector2i(1, _rng.randi_range(2, h - 3))
		1:
			return Vector2i(w - 2, _rng.randi_range(2, h - 3))
		2:
			return Vector2i(_rng.randi_range(2, w - 3), h - 2)
		_:
			return Vector2i(_rng.randi_range(2, w - 3), 2)


func _label_at(c: Vector2i) -> String:
	var state = INSTANCE.core(self).get_state()
	if state == null or not state.grid.cells.has(c):
		return "path"
	var type := str(state.grid.cells[c].get("type", ""))
	var def = INSTANCE.core(self).registry.get_def(StringName(type))
	return (str(def.display_name).split(" (")[0] if def != null else type.capitalize()).to_lower()


func _coords_of(types: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var state = INSTANCE.core(self).get_state()
	if state == null or state.grid == null:
		return out
	for coord in state.grid.cells.keys():
		var cell: Dictionary = state.grid.cells[coord]
		if cell.get("root_coord", coord) == coord and types.has(str(cell.get("type", ""))):
			out.append(coord)
	return out


func _pick(types: Array) -> Vector2i:
	var all := _coords_of(types)
	if all.is_empty():
		return Vector2i(-1, -1)
	return all[_rng.randi_range(0, all.size() - 1)]


func _active_guests() -> Array:
	var out: Array = []
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return out
	for g in state.guests:
		if g is Dictionary and str((g as Dictionary).get("status", "")) == "active":
			out.append(g)
	return out


## Everyone checked in, up or still asleep (guests asleep are "sleep", not "active").
func _guests_in_camp() -> int:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return 0
	var n := 0
	for g in state.guests:
		if g is Dictionary and str((g as Dictionary).get("status", "")) in ["active", "sleep"]:
			n += 1
	return n


func _guest_exists(id: int) -> bool:
	return _active_guests().any(func(g): return int(g.get("id", -2)) == id)


## The loud party of an open noise complaint gets the complaint's picture over their heads
## (guest_agents.flagged), on both machines (the events are the host's, followed here).
const FLAG_NOISE := "res://assets/textury/ui/trouble_noise.png"
var _flag_tex: Texture2D


func _flag_guests() -> void:
	var agents = _main.get("_guest_agents") if _main != null else null
	if agents == null or not ("flagged" in agents):
		return
	var out := {}
	for ev in _events:
		if str(ev["state"]) == "open" and str(ev["kind"]) == "noise":
			if _flag_tex == null and ResourceLoader.exists(FLAG_NOISE):
				_flag_tex = load(FLAG_NOISE)
			if _flag_tex != null:
				out[int(ev.get("guest_id", -1))] = _flag_tex
	if out != agents.flagged:
		agents.flagged = out


func _guest_pos(id: int) -> Vector3:
	var agents = _main.get("_guest_agents") if _main != null else null
	if agents != null and agents.has_method("guest_world_position"):
		return agents.guest_world_position(id)
	return Vector3.INF


## Moves the mood of the guests (all, or those of `archetypes`) and gives them a line.
func _mood_for(delta: float, thought: String, archetypes: Array) -> void:
	if delta == 0.0 or GuestManager == null or not INSTANCE.guests(self).has_method("apply_camp_event"):
		return
	INSTANCE.guests(self).apply_camp_event(delta, thought, archetypes)


func _windy() -> bool:
	if _main == null:
		return false
	var w = _main.get("_weather_state")
	return w != null and int(w) in [1, 5]


func _camera() -> Camera3D:
	if _main != null and _main.has_method("_get_player_camera"):
		return _main.call("_get_player_camera")
	return null


func _world() -> Node3D:
	return _main.get("_world_3d") if _main != null else null


func _hud():
	return _main.get("_hud_manager") if _main != null else null


func _news() -> RefCounted:
	return _main.get("work_news") if _main != null else null


func _report(text: String, kind: int) -> void:
	var hud = _hud()
	if hud != null:
		# Looked up whole (the feed's lines are not: "Pager: %s" and the line in it were
		# shown in English in a Czech game, the van's page on 1. 11.). A line with values of
		# its own inside "Pager: %s" is looked up before it goes in (a lookup does not go two
		# deep: a branch's line with its place in it stayed English, 4. 11.).
		hud.push_status(tr(text), kind, "day_events")
