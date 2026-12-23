extends Node

## Work for the night (DESIGN.md §5b). A dark camp is not only something to survive:
## things go wrong after 20:00 and you are the one who goes out to them.
##
## When the night starts, a few jobs are planned for it (two on the first nights, up
## to four later), spread between 21:00 and 04:30:
##   breaker  the main at the generator trips: every lamp out, powered facilities shut.
##            Fixed at the distribution board (scripts/breaker_panel.gd); the faulty
##            circuit stays off for the rest of the night (half the lamps, if it was a
##            lamp circuit). Not most nights any more, seldom two nights running, and
##            the circuit is usually back in the morning (the damp dried out of it);
##            only now and then is it burnt and wants the electrician (it tripped every
##            night and every time meant ringing Novotny: the user 20. 10.).
##   lamp     a lamp post's bulb goes: that lamp is dark until you hold R at it.
##   sewer    the sewer clogs: toilets and showers close until you crawl the pipes.
##   toilet   the toilet block blocks: go in and unblock it (service_interior).
##   corn     a guest has wandered into the corn maze past the west fence: find them and
##            bring them back (scripts/corn_hunt.gd). Only with wanderers in camp
##            (drunks, families, tramps, mushroom pickers).
##            The family's boy (scripts/enemies/boy_brain.gd) puts himself in a job of
##            his place (add_boy_job: the job gets "boy", his tier): in the corn it is
##            him, not a guest, and the hunt is his game (corn_hunt.gd boy mode).
##   frozen   on a hard frost (the last third of the autumn, core/systems/season.gd) the
##            pipes freeze: the water pump, the showers or the toilets are out until you
##            thaw them (the ordinary repair). On the coldest nights, twice.
## Each job pages you, shows in the HUD's TONIGHT list and gets the waypoint. Jobs left
## at dawn are not forgiven: a tripped main stays off until somebody resets it, you at
## the board or the electrician you ring (and pay).
##
## Lamp, sewer and toilet jobs are ordinary breakdowns (FailureSystem); the director
## only decides when they happen. The breaker is its own state, read by main.

const INSTANCE = preload("res://scripts/instance/instance.gd")
signal changed

const ELECTRICIAN_FEE := 60
## How likely the main is to trip on a night (more the harder the night presses), much
## less the night after one, and how often the faulty circuit is back on by itself at dawn.
## (A third of that from 25. 10.: "the breaker happens too often"; the boy's board game,
## add_boy_job, comes on top on the family's nights.)
const BREAKER_BASE := 0.1
const BREAKER_PER_PRESSURE := 0.035
const BREAKER_MAX := 0.25
const BREAKER_AFTER_ONE := 0.25
const CIRCUIT_DRIES_BY_DAWN := 0.7
const QUIET_NIGHTS := 1
const CIRCUIT_NAMES := ["LAMPS NORTH", "LAMPS SOUTH", "OFFICE", "FOOD", "WASH BLOCK", "PUMP"]
const FIRST_HOUR := 21.0
const LAST_HOUR := 28.5  # 04:30 next morning
const OMENS = preload("res://scripts/omens.gd")
const STAFF_RULES = preload("res://core/systems/staff_rules.gd")

var breaker_tripped := false
## Circuit left off after the breaker was fixed (0 lamps north, 1 lamps south, ...), -1.
var dead_circuit := -1
var _fault := 0
var _jobs: Array = []
var _planned_night := -1
## The game minute of the last tick (add_boy_job plans from it), -1 before the first.
var _last_minute := -1
var _last_breaker_night := -99
var _rng := RandomNumberGenerator.new()
var _main: Node


func setup(main_node: Node) -> void:
	_main = main_node
	_rng.randomize()
	if not INSTANCE.bus(self).building_serviced.is_connected(_on_mended):
		INSTANCE.bus(self).building_serviced.connect(_on_mended)


func reset() -> void:
	breaker_tripped = false
	dead_circuit = -1
	_jobs.clear()
	_planned_night = -1
	_last_breaker_night = -99


## Called every frame with the clock. `night_index` is the day the night started on.
func tick(abs_minute: int, is_night: bool, night_index: int) -> void:
	_last_minute = abs_minute
	if is_night and _planned_night != night_index:
		_plan(night_index, abs_minute)
	for job in _jobs:
		match str(job["state"]):
			"pending":
				if abs_minute >= int(job["at"]):
					_start(job)
			"open":
				if _is_resolved(job):
					job["state"] = "done"
					# (A thing mended is told as that, maintenance_controller.gd, but for one of the
					# hands' doing; somebody led out of the corn: main says who is back.)
					var news = _news()
					if news != null and (str(job["kind"]) == "breaker" or job.has("boy") or int(job.get("by", news.HOST)) == news.NOBODY):
						news.tell("job", [str(job["title"])], int(job.get("by", news.HOST)))
					changed.emit()


## Dawn: the night's leftovers.
func on_dawn() -> void:
	# A frost night in a tent: they say so.
	var night := _planned_night
	if night >= 1 and Season.temp_low(night) <= 0 and GuestManager != null and INSTANCE.guests(self).has_method("apply_cold_night"):
		var n: int = INSTANCE.guests(self).apply_cold_night(Season.temp_low(night))
		if n > 0:
			_report("A frost in the night. The people in the tents are not happy (%d)." % n, 2)
	# Nobody comes by themselves: the main stays off until you reset it at the board, and
	# a circuit that had to stay off stays off until the electrician has been (you ring
	# him: his number is on the noticeboard, scripts/reception/electrician_visit.gd).
	if breaker_tripped:
		_report("Morning, and the main is still off. The board at the generator, or ring Novotny (the number is on the office noticeboard).", 3)
	elif dead_circuit >= 0 and _rng.randf() < CIRCUIT_DRIES_BY_DAWN:
		_report("Morning: the %s circuit holds again." % CIRCUIT_NAMES[clampi(dead_circuit, 0, CIRCUIT_NAMES.size() - 1)].to_lower(), 1)
		dead_circuit = -1
	elif dead_circuit >= 0:
		_report("The %s circuit is still off. Novotny can put it right: his number is on the noticeboard." % CIRCUIT_NAMES[clampi(dead_circuit, 0, CIRCUIT_NAMES.size() - 1)].to_lower(), 2)
	for job in _jobs:
		if str(job["state"]) == "pending":
			job["state"] = "cancelled"
		elif str(job["kind"]) == "corn" and str(job["state"]) == "open":
			# Nobody went in after them: they come out on their own at first light.
			if _main != null and _main.has_method("end_corn_hunt"):
				_main.end_corn_hunt()
			job["state"] = "cancelled"
		elif job.has("boy"):
			# Dawn ends his game: what is left is a plain job. (By day at the board and in the
			# pipes he went on playing, and hurting you.)
			job.erase("boy")
			job.erase("boy_of")
	_jobs = _jobs.filter(func(j): return str(j["state"]) == "open")
	changed.emit()


## The breaker goes now (the night director's runs: one thing close behind another): a
## breaker job like the night's own, when the camp has a board to trip, it is not off
## already and has not gone tonight or last night (`can_trip_breaker`).
func trip_breaker_now() -> bool:
	if not can_trip_breaker() or _last_minute < 0:
		return false
	var job := _make("breaker", _last_minute)
	_jobs.append(job)
	_start(job)
	_last_breaker_night = _planned_night
	return str(job["state"]) == "open"


## (Asked every frame by the director's context: the camp's board looked for every 2 s.)
var _has_board := false
var _board_seen_ms := -100000


func can_trip_breaker() -> bool:
	if breaker_tripped or _planned_night <= QUIET_NIGHTS:
		return false
	var now := Time.get_ticks_msec()
	if now - _board_seen_ms > 2000:
		_board_seen_ms = now
		_has_board = _available_kinds().has("breaker")
	if not _has_board:
		return false
	if _last_breaker_night >= _planned_night - 1:
		return false
	for j in _jobs:
		if str(j.get("kind", "")) == "breaker":
			return false
	return true


func open_jobs() -> Array:
	var out: Array = []
	for job in _jobs:
		if str(job["state"]) == "open":
			out.append(job.duplicate())
	return out


## Open jobs the month's books have not heard of yet: one left for ten days is one job left.
func take_left_count() -> int:
	var n := 0
	for job in _jobs:
		if str(job["state"]) == "open" and not job.has("in_books"):
			job["in_books"] = true
			n += 1
	return n


func hud_rows() -> Array:
	var rows: Array = []
	for job in _jobs:
		if str(job["state"]) == "open":
			rows.append({"title": job["title"], "where": tr("Somebody will see to it") if _seen_to(job) else job["where"]})
	return rows


## What a hand can put right, in the morning with somebody set to repairs on shift.
func _seen_to(job: Dictionary) -> bool:
	if not (str(job.get("kind", "")) in ["lamp", "toilet", "frozen", "breaker"]) or _last_minute < 0:
		return false
	var st = INSTANCE.core(self).get_state().biz.get("staff", {}) if CoreRoot != null and INSTANCE.core(self).get_state() != null else {}
	return st is Dictionary and STAFF_RULES.covered(st, "repairs", float(posmod(_last_minute, 1440)) / 60.0, INSTANCE.core(self).get_day())


func breaker_fault() -> int:
	return _fault


## The board says the main holds again.
func on_breaker_fixed(fault_index: int) -> void:
	_done_by(func(job): return str(job["kind"]) == "breaker")
	breaker_tripped = false
	dead_circuit = fault_index
	changed.emit()


## Whose doing it is that an open job is about to be sorted (work_news.gd tells the others).
func _done_by(which: Callable) -> void:
	var news = _news()
	for job in _jobs:
		if news != null and str(job["state"]) == "open" and which.call(job):
			job["by"] = news.doer()


func _news() -> RefCounted:
	return _main.get("work_news") if _main != null else null


func _on_mended(coord: Vector2i, _type: String, _was_broken: bool, _cost: int) -> void:
	_done_by(func(job): return job.get("coord") is Array and int(job["coord"][0]) == coord.x and int(job["coord"][1]) == coord.y)


## Lamps that are dark for the night's reasons (on top of lamp breakdowns): the dead
## circuit, if it was a lamp circuit, takes the north or south half of the camp.
func extra_dark_lamps(lamp_keys: Array, grid_height: int) -> Array:
	if dead_circuit != 0 and dead_circuit != 1:
		return []
	var out: Array = []
	for k in lamp_keys:
		var y := int(str(k).get_slice(":", 1))
		var north := y >= int(grid_height / 2)
		if (dead_circuit == 0 and north) or (dead_circuit == 1 and not north):
			out.append(k)
	return out


# ── co-op: the host's night for the other warden ───────────────────────────────

## The jobs as they stand (open and sorted ones: the other machine plans none of its
## own, scripts/main.gd coop_camp_pulse "nj").
func coop_jobs() -> Array:
	return _jobs.filter(func(j): return str(j["state"]) in ["open", "done"]).map(func(j): return (j as Dictionary).duplicate(true))


static func _job_id(job: Dictionary) -> String:
	return "%s@%s@%d" % [str(job["kind"]), str(job["coord"]), int(job.get("at", 0))]


## The other machine: the host's jobs here (the TONIGHT list, the waypoint); a job
## that opens pages this warden too (one sorted out: work_news.gd).
func coop_take(jobs: Array) -> void:
	var was := {}
	for j in _jobs:
		was[_job_id(j)] = str(j["state"])
	var any := false
	for j in jobs:
		if not (j is Dictionary):
			continue
		var id := _job_id(j)
		var st := str(j["state"])
		if st == "open" and was.get(id, "") != "open":
			_pager_line(tr("Pager: %s. %s.") % [tr(str(j["title"])), tr(str(j["where"]))], j)
			any = true
		elif st == "done" and was.get(id, "") == "open":
			any = true
	if any or jobs.size() != _jobs.size():
		changed.emit()
	_jobs.clear()
	for j in jobs:
		if j is Dictionary:
			_jobs.append(j)


func export_state() -> Dictionary:
	return {"breaker_tripped": breaker_tripped, "dead_circuit": dead_circuit, "fault": _fault, "jobs": _jobs.duplicate(true), "planned_night": _planned_night,
		"last_breaker": _last_breaker_night}


func import_state(data: Dictionary) -> void:
	reset()
	breaker_tripped = bool(data.get("breaker_tripped", false))
	dead_circuit = int(data.get("dead_circuit", -1))
	_fault = int(data.get("fault", 0))
	_planned_night = int(data.get("planned_night", -1))
	_last_breaker_night = int(data.get("last_breaker", -99))
	for j in data.get("jobs", []):
		if j is Dictionary:
			_jobs.append(j)
	call_deferred("_resume_corn")
	changed.emit()


## A save made while someone was lost in the corn: they are still in there.
func _resume_corn() -> void:
	for job in _jobs:
		if str(job["kind"]) == "corn" and str(job["state"]) == "open" and not job.has("rescued"):
			if _main == null or not _main.has_method("start_corn_hunt") or not _main.start_corn_hunt(job):
				job["state"] = "cancelled"


# ── planning ──────────────────────────────────────────────────────────────────

func _plan(night_index: int, abs_minute: int) -> void:
	_planned_night = night_index
	# The boy's job (add_boy_job) may come before the plan: it stays.
	_jobs = _jobs.filter(func(j): return str(j["state"]) == "open" or j.has("boy"))
	# The first night is quiet (main.QUIET_NIGHTS): no jobs either.
	if night_index <= QUIET_NIGHTS:
		changed.emit()
		return
	var count := clampi(1 + int(ceil(float(night_index) / 2.0)), 2, 4)
	var pool := _available_kinds()
	if pool.is_empty():
		return
	var kinds: Array = []
	# The frost comes first: on a hard-frost night the pipes freeze, on the coldest twice.
	var frozen := _coords_of(["water_pump", "shower_block", "toilet_block"])
	if not frozen.is_empty() and Season.hard_frost(night_index) and _rng.randf() < 0.85:
		kinds.append("frozen")
		if Season.temp_low(night_index) <= -5 and frozen.size() > 1:
			kinds.append("frozen")
	# The sewer is the family's: down in the pipes it is the boy's game of tag (with the
	# raccoon on a hard night), one of the father's nights (add_boy_job), never a night's
	# chance of its own (the user, 25. 10.: "the sewer happens too often; the whole sewer
	# incident was to be one of the father and the boy's attacks"; DESIGN §5a.2).
	if pool.has("sewer") and _boy_job("sewer").is_empty() and _rng.randf() < sewer_chance(_night_pressure()):
		kinds.append("sewer")
	# The breaker: some nights, more the harder the night presses, seldom two running.
	if pool.has("breaker") and _boy_job("breaker").is_empty() and _rng.randf() < breaker_chance(_night_pressure(), _last_breaker_night == night_index - 1):
		kinds.append("breaker")
		_last_breaker_night = night_index
	# Different kinds of trouble before any repeats; only lamps can go twice (there are
	# several).
	var lamp_count := _coords_of(["lamp_post"]).size()
	while kinds.size() < count:
		var free: Array = pool.filter(func(k: String) -> bool:
			return not k in ["breaker", "frozen", "sewer"] and _boy_job(k).is_empty() \
				and (not kinds.has(k) or (k == "lamp" and kinds.count("lamp") < lamp_count)))
		if free.is_empty():
			break
		kinds.append(free[_rng.randi_range(0, free.size() - 1)])
	kinds.shuffle()
	var night_start := abs_minute - int(posmod(abs_minute, 1440)) + int(FIRST_HOUR * 60.0)
	if posmod(abs_minute, 1440) < 12 * 60:
		night_start -= 1440
	var span := int((LAST_HOUR - FIRST_HOUR) * 60.0)
	for i in kinds.size():
		var slot := span * (float(i) + _rng.randf_range(0.15, 0.85)) / float(kinds.size())
		var at := maxi(abs_minute + 10, night_start + int(slot))
		_jobs.append(_make(kinds[i], at))
	changed.emit()


## The family's boy is out tonight at `kind`'s place (scripts/enemies/boy_brain.gd): a job
## of that kind with him in it ("boy": his tier, "boy_of": the turned guest {id, name}),
## half an hour to an hour on, or the one already planned taken over. False when it
## cannot be (no such place; the job there already under way with a guest).
func add_boy_job(kind: String, tier: int, who: Dictionary, soon := false) -> bool:
	var have := _boy_job(kind, true)
	if not have.is_empty():
		have["boy"] = tier
		have["boy_of"] = who
		if soon:
			have["at"] = mini(int(have["at"]), _last_minute + 2)
		changed.emit()
		return true
	if _last_minute < 0:
		return false
	if kind == "corn" and (_main == null or not _main.has_method("corn_field_ready") or not _main.corn_field_ready()):
		return false
	var job := _make(kind, _last_minute + (_rng.randi_range(1, 2) if soon else _rng.randi_range(25, 70)))
	job["boy"] = tier
	job["boy_of"] = who
	_jobs.append(job)
	changed.emit()
	return true


## The job of `kind` not yet under way (with `pending_only`), or the boy's one open, {} none.
func _boy_job(kind: String, pending_only := false) -> Dictionary:
	for j in _jobs:
		if str(j["kind"]) != kind:
			continue
		if str(j["state"]) == "pending" or (not pending_only and str(j["state"]) == "open" and j.has("boy")):
			return j
	return {}


## The boy's tier at `kind`'s place while his job there is open (0: not him).
func boy_tier_at(kind: String) -> int:
	for j in _jobs:
		if j.has("boy") and str(j["kind"]) == kind and str(j["state"]) == "open":
			return int(j["boy"])
	return 0


## His job sorted (the corn, the board, the sewer mended): he is found.
func boy_job_done() -> bool:
	for j in _jobs:
		if j.has("boy") and str(j["state"]) == "done":
			return true
	return false


## Is the boy out there tonight (his job planned or open, not done)?
func boy_job_open() -> bool:
	for j in _jobs:
		if j.has("boy") and str(j["state"]) in ["pending", "open"]:
			return true
	return false


static func breaker_chance(pressure: float, tripped_last_night: bool) -> float:
	var c := clampf(BREAKER_BASE + BREAKER_PER_PRESSURE * pressure, BREAKER_BASE, BREAKER_MAX)
	return c * (BREAKER_AFTER_ONE if tripped_last_night else 1.0)


## How likely the sewer is out tonight on its own: never (it is the boy's, add_boy_job).
static func sewer_chance(_pressure: float) -> float:
	return 0.0


func _night_pressure() -> float:
	if _main != null and _main.has_method("_omen_context"):
		var ctx = _main.call("_omen_context")
		if ctx is Dictionary:
			return OMENS.pressure(ctx)
	return 1.0


func _available_kinds() -> Array[String]:
	var out: Array[String] = []
	if not _coords_of(["power_generator"]).is_empty():
		out.append("breaker")
	if not _coords_of(["lamp_post"]).is_empty():
		out.append("lamp")
	if not _coords_of(["sewer"]).is_empty() and not _coords_of(["toilet_block", "shower_block"]).is_empty():
		out.append("sewer")
	if not _coords_of(["toilet_block"]).is_empty():
		out.append("toilet")
	if _main != null and _main.has_method("corn_hunt_possible") and _main.corn_hunt_possible():
		out.append("corn")
	return out


func _make(kind: String, at: int) -> Dictionary:
	var job := {"kind": kind, "at": at, "state": "pending", "coord": [-1, -1]}
	match kind:
		"breaker":
			var g := _pick(["power_generator"])
			job.merge({"title": "Power out", "short": "Breaker", "where": "Generator: the distribution board", "coord": [g.x, g.y]}, true)
		"lamp":
			var l := _pick(["lamp_post"])
			job.merge({"title": "A lamp went out", "short": "Lamp", "where": "Hold R at the lamp", "coord": [l.x, l.y]}, true)
		"sewer":
			var s := _pick(["sewer"])
			job.merge({"title": "Sewer leaking", "short": "Sewer", "where": "The sewer hatch: crawl in", "coord": [s.x, s.y]}, true)
		"corn":
			var gate: Vector3 = _main.corn_gate_world() if _main != null and _main.has_method("corn_gate_world") else Vector3.INF
			job.merge({"title": "Someone is in the corn", "short": "Corn", "where": "The wicket gate in the west fence", "pos": [gate.x, gate.y, gate.z]}, true)
		"frozen":
			var taken: Array = []
			for j in _jobs:
				if str(j.get("kind", "")) == "frozen":
					taken.append(Vector2i(int(j["coord"][0]), int(j["coord"][1])))
			var f := Vector2i(-1, -1)
			for c in _coords_of(["water_pump", "shower_block", "toilet_block"]):
				if not taken.has(c):
					f = c
					break
			var what := "The pipes"
			var state = INSTANCE.core(self).get_state()
			if f.x >= 0 and state != null and state.grid.cells.has(f):
				what = {"water_pump": "The water pump", "shower_block": "The showers", "toilet_block": "The toilets"}.get(str(state.grid.cells[f].get("type", "")), "The pipes")
			job.merge({"title": "%s froze" % what, "short": "Frozen", "where": "Thaw the pipes", "coord": [f.x, f.y]}, true)
		"toilet":
			var t := _pick(["toilet_block"])
			job.merge({"title": "A toilet blocked", "short": "Toilets", "where": "Go in and unblock it", "coord": [t.x, t.y]}, true)
	return job


func _start(job: Dictionary) -> void:
	var c := Vector2i(int(job["coord"][0]), int(job["coord"][1]))
	match str(job["kind"]):
		"breaker":
			if breaker_tripped:
				job["state"] = "cancelled"
				return
			breaker_tripped = true
			dead_circuit = -1
			_fault = _rng.randi_range(0, 5)
		"corn":
			if _main == null or not _main.has_method("start_corn_hunt") or not _main.start_corn_hunt(job):
				job["state"] = "cancelled"
				return
		"lamp", "sewer", "toilet", "frozen":
			var state = INSTANCE.core(self).get_state()
			var key := "%d:%d" % [c.x, c.y]
			if c.x < 0 or state.failures.has(key) or not state.grid.cells.has(c):
				job["state"] = "cancelled"
				return
			var type := str(state.grid.cells[c].get("type", ""))
			INSTANCE.core(self).failure_system._trigger_failure(key, type, c)
			# Not wear: maintenance_controller._clear_old_wear must leave it broken.
			state.failures[key]["night"] = true
	job["state"] = "open"
	_pager_line(tr("Pager: %s. %s.") % [tr(str(job["title"])), tr(str(job["where"]))], job)
	changed.emit()


func _is_resolved(job: Dictionary) -> bool:
	match str(job["kind"]):
		"breaker":
			return not breaker_tripped
		"corn":
			return job.has("rescued")
		_:
			var c: Array = job["coord"]
			return not INSTANCE.core(self).get_state().failures.has("%d:%d" % [int(c[0]), int(c[1])])


# ── helpers ───────────────────────────────────────────────────────────────────

func _coords_of(types: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var state = INSTANCE.core(self).get_state()
	if state == null or state.grid == null:
		return out
	for coord in state.grid.cells.keys():
		var cell: Dictionary = state.grid.cells[coord]
		if cell.get("root_coord", coord) == coord and types.has(str(cell.get("type", ""))):
			out.append(coord)
		elif types.has("lamp_post") and str(cell.get("type", "")) == "path" and bool(cell.get("lamp", false)):
			out.append(coord)
		elif types.has("bench") and str(cell.get("type", "")) == "path" and cell.has("bench"):
			out.append(coord)
	return out


func _pick(types: Array) -> Vector2i:
	var all := _coords_of(types)
	if all.is_empty():
		return Vector2i(-1, -1)
	return all[_rng.randi_range(0, all.size() - 1)]


func _world_pos(job: Dictionary) -> Vector3:
	var gm = _main.get("grid_manager") if _main != null else null
	if job.has("pos"):
		var p: Array = job["pos"]
		return Vector3(float(p[0]), float(p[1]), float(p[2])) if float(p[0]) != INF else Vector3.INF
	var c: Array = job["coord"]
	if gm == null or int(c[0]) < 0:
		return Vector3.INF
	return gm.grid_to_world(Vector2i(int(c[0]), int(c[1])))


## (The title and the place are looked up as they go in: "Lamp 9:12, hold R" inside "Pager:
## %s. %s." was not found by a lookup of the whole, 4. 11.)
func _report(text: String, kind: int) -> void:
	var hud = _main.get("_hud_manager") if _main != null else null
	if hud != null:
		hud.push_status(tr(text), kind, "night_jobs")


## A job on the belt pager (hud_manager.push_pager).
func _pager_line(text: String, job: Dictionary) -> void:
	var hud = _main.get("_hud_manager") if _main != null else null
	if hud != null and hud.has_method("push_pager"):
		hud.push_pager(text, 2, "night_jobs", "n%s@%d" % [str(job.kind), int(job.get("at", 0))])
