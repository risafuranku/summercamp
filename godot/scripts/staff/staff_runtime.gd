extends Node

## The staffroom's hands at work (DESIGN.md §7c, the rules core/systems/staff_rules.gd).
## The machine that runs the camp (INSTANCE.coop(self).sim_here) moves each of them on by the game's
## clock and writes where they are and what they are at into biz.staff.act (every state
## is a walk from a to b between two game minutes, a job at a place till a minute, or a
## spot in the staffroom); every machine draws them from it, so both wardens see the same
## hand at the same bin without messages of their own.
##   home    before their hour in the morning and after eight in the evening
##   walk    in from the gate along the camp's paths, out to a job, back, home again
##   coffee  in the morning, on the sofa with a cup (the lounge)
##   rest    sitting in the lounge, on the sofa or in an armchair; with nowhere to sit,
##           in a guest's bed (a free made-up lodging: when they get up, it wants making
##           again, and the line says so)
##   work    at a bin bag (litter), at the bins (raccoons, shooed off with the broom), at
##           the wholesaler's van (signing), at a branch (sawing it up), in a lodging
##           (cleaning it, making the bed: one task after another, GuestManager)
## Their figures in the camp are camp_hand.gd (seen from eight sides, the broom, the doors
## they go in by); sat on the sofa or in an armchair where the staffroom's windows look in
## (the building's own rooms, building_models._staffroom). The room inside draws its own
## (inside()).
## The other wardens in the staffroom are drawn in its rooms here too when you are
## outside (at the laptop, at the books), and its lamps and curtains are as they are in.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const RULES = preload("res://core/systems/staff_rules.gd")
const MAINT_RULES = preload("res://core/systems/maintenance_rules.gd")
const DOOR_ANIM_S = preload("res://scripts/attractions/door_anim.gd")
const PLAN = preload("res://scripts/staff/staffroom_plan.gd")
const ROOM = preload("res://scripts/staff/staffroom.gd")
const THINGS = preload("res://scripts/staff/staffroom_things.gd")
const ROOM_RULES = preload("res://core/systems/room_rules.gd")
const COOP_FIGURE = preload("res://scripts/coop/remote_player.gd")
const JOB_BADGE = preload("res://scripts/staff/job_badge.gd")
const CAMP_HAND = preload("res://scripts/staff/camp_hand.gd")
const LANG = preload("res://scripts/lang.gd")
const STEP := 0.5

var _poll := 0.0
var _figs: Dictionary = {}       # slug -> Sprite3D (in the camp)
var _wardens: Dictionary = {}    # peer id -> remote_player figure (in the camp's staffroom)
var _astar := AStarGrid2D.new()
var _nav_t := 0.0
var _nav_ok := false
var _paths: Dictionary = {}      # "ax:az|bx:bz" -> PackedVector3Array
var _t := 0.0


func _ready() -> void:
	add_to_group("staff_runtime")


# ── the camp ─────────────────────────────────────────────────────────────────

func _main() -> Node:
	return INSTANCE.main_of(self) if is_inside_tree() else null


func staffroom() -> Node3D:
	if not is_inside_tree():
		return null
	for n in get_tree().get_nodes_in_group("staffroom"):
		if is_instance_valid(n) and (n as Node3D).is_inside_tree():
			return n as Node3D
	return null


## Its key ("x:y", the grid origin), "" none.
func staffroom_key() -> String:
	var s := staffroom()
	if s == null:
		return ""
	var o = s.get_meta("grid_origin", null)
	return "%d:%d" % [(o as Vector2i).x, (o as Vector2i).y] if o is Vector2i else ""


func _now() -> float:
	var m := _main()
	return float(m._now_abs_minutes_float()) if m != null and m.has_method("_now_abs_minutes_float") else 0.0


func _hour() -> float:
	var m := _main()
	return float(m.get("_time_of_day_hours")) if m != null and m.get("_time_of_day_hours") != null else 12.0


func _st() -> Dictionary:
	if CoreRoot == null or INSTANCE.core(self).get_state() == null:
		return {}
	var st = INSTANCE.core(self).get_state().biz.get("staff", {})
	return st if st is Dictionary else {}


func _crew() -> Array:
	return _st().get("crew", [])


func _acts() -> Dictionary:
	var a = _st().get("act", {})
	return a if a is Dictionary else {}


func _grid():
	var m := _main()
	return m.get("grid_manager") if m != null else null


## The staffroom's front door outside (world, on the ground).
func _door() -> Vector3:
	var s := staffroom()
	if s == null:
		return Vector3.INF
	var p := s.global_transform * Vector3(PLAN.DOOR_X, 0.0, PLAN.L_MAX.y + PLAN.WALL + 0.9)
	p.y = _ground_y(p)
	return p


## Where they come in from in the morning and go out to in the evening: the road
## outside the barrier.
func _gate() -> Vector3:
	var gate := get_tree().get_first_node_in_group("camp_gate") if is_inside_tree() else null
	if gate == null:
		return Vector3.INF
	var p: Vector3 = gate.road_spot()
	p.y = _ground_y(p)
	return p


func _ground_y(p: Vector3) -> float:
	var g = _grid()
	if g == null:
		return p.y
	return float(g.grid_to_world(g.world_to_grid(p)).y)


static func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]) if a.size() > 2 else 0.0, float(a[2]) if a.size() > 2 else float(a[1]))


static func _a(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


# ── the way between two places (the guests' grid: paths are quicker) ─────────

func _rebuild_nav() -> void:
	var g = _grid()
	if g == null:
		return
	var size: Vector2i = g.get_grid_size()
	_astar.region = Rect2i(Vector2i.ZERO, size)
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	var cells: Dictionary = INSTANCE.core(self).get_state().grid.cells if CoreRoot != null and INSTANCE.core(self).get_state() != null else {}
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			var tile = g.get_tile(c)
			var path := str((cells.get(c, {}) as Dictionary).get("type", "")) == "path"
			var solid: bool = tile == null or int(tile.tile_type) == 1 or ((tile.occupied or tile.occupant != null) and not path)
			_astar.set_point_solid(c, solid)
			# update() need not clear an unchanged region. A lifted path is grass again.
			_astar.set_point_weight_scale(c, 0.6 if path else 1.0)
	_nav_ok = true
	_paths.clear()


## The nearest open cell to `c`.
func _open_cell(c: Vector2i, toward := Vector2i(-1, -1)) -> Vector2i:
	if _astar.is_in_boundsv(c) and not _astar.is_point_solid(c):
		return c
	for r in range(1, 5):
		var best := c
		var cost := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if not _astar.is_in_boundsv(n) or _astar.is_point_solid(n):
					continue
				if toward.x < 0:
					return n
				# At a tree or a doorway, approach from the warden's side.
				# The first free square in scan order is often behind the building.
				var d := n.distance_to(c) + n.distance_to(toward)
				if d < cost:
					cost = d
					best = n
		if best != c:
			return best
	return c


func _path(a: Vector3, b: Vector3, cache := true) -> PackedVector3Array:
	var key := "%.1f:%.1f|%.1f:%.1f" % [a.x, a.z, b.x, b.z]
	if cache and _paths.has(key):
		return _paths[key]
	var out := PackedVector3Array([a])
	var g = _grid()
	if g != null and _nav_ok:
		var ca: Vector2i = g.world_to_grid(a)
		var cb: Vector2i = g.world_to_grid(b)
		# Off the grid (the road outside the barrier): in by the gate lane first.
		var gate := get_tree().get_first_node_in_group("camp_gate")
		var lane: Array = gate.way_in() if gate != null else []
		var pre: Array = []
		var post: Array = []
		if not _astar.is_in_boundsv(ca) and not lane.is_empty():
			for p in lane:
				pre.append(p)
			ca = g.world_to_grid(lane[-1])
		if not _astar.is_in_boundsv(cb) and not lane.is_empty():
			var back: Array = lane.duplicate()
			back.reverse()
			post = back
			cb = g.world_to_grid(lane[-1])
		for p in pre:
			out.append(Vector3(p.x, _ground_y(p), p.z))
		if _astar.is_in_boundsv(ca) and _astar.is_in_boundsv(cb):
			# A pin can be inside an occupied footprint. Follow the reachable
			# approach, including its last cell, before pointing at the door.
			var first := _open_cell(ca) if cache else _open_cell(ca, cb)
			var last := _open_cell(cb) if cache else _open_cell(cb, ca)
			var ids := _astar.get_id_path(first, last, not cache)
			for i in range(1, ids.size() - 1 if cache else ids.size()):
				out.append(g.grid_to_world(ids[i]))
		for p in post:
			out.append(Vector3(p.x, _ground_y(p), p.z))
	out.append(b)
	if cache:
		_paths[key] = out
	return out


## The way between two places in the camp, for others who walk it as the hands do (the
## businesses' hands to and from the bus: scripts/business/hands_commute.gd).
func way(a: Vector3, b: Vector3, cache := true) -> PackedVector3Array:
	if not _nav_ok:
		_rebuild_nav()
	return _path(a, b, cache)


## The road outside the barrier, where the hands come in from (world, on the ground).
func road_spot() -> Vector3:
	return _gate()


static func _length(path: PackedVector3Array) -> float:
	var d := 0.0
	for i in range(1, path.size()):
		d += path[i - 1].distance_to(path[i])
	return d


static func _along(path: PackedVector3Array, d: float) -> Array:
	for i in range(1, path.size()):
		var seg := path[i - 1].distance_to(path[i])
		if d <= seg or i == path.size() - 1:
			var t := 0.0 if seg < 0.001 else clampf(d / seg, 0.0, 1.0)
			return [path[i - 1].lerp(path[i], t), path[i] - path[i - 1]]
		d -= seg
	return [path[path.size() - 1], Vector3.FORWARD]


# ── the clock (the machine that runs the camp) ───────────────────────────────

func _process(delta: float) -> void:
	_t += delta
	_nav_t -= delta
	if _nav_t <= 0.0:
		_nav_t = 4.0
		_rebuild_nav()
	_poll -= delta
	if _poll <= 0.0:
		_poll = STEP
		if INSTANCE.coop(self).sim_here() and staffroom() != null:
			_run()
		elif staffroom() == null and not _acts().is_empty() and INSTANCE.coop(self).sim_here():
			# The staffroom was pulled down: everybody home.
			for slug in _acts().keys():
				INSTANCE.core(self).actions.staff_act(str(slug), {})
		_update_camp_side()
	_draw(delta)


func _run() -> void:
	var now := _now()
	var hour := _hour()
	var crew: Array = _crew()
	var acts := _acts()
	for slug in acts.keys():
		var known := false
		for p in crew:
			known = known or str(p.get("slug", "")) == str(slug)
		if not known:
			INSTANCE.core(self).actions.staff_act(str(slug), {})
	for i in crew.size():
		var p: Dictionary = crew[i]
		var slug := str(p.get("slug", ""))
		var act: Dictionary = acts.get(slug, {})
		var on := RULES.on_duty(p, hour, i, INSTANCE.core(self).get_day())
		var doing := str(act.get("do", "home"))
		match doing:
			"home", "bus":
				# Already at the staffroom when the shift starts.
				if on:
					if not _find_work(slug, p, {}, now):
						_arrive(slug, p, {"next": {"do": "coffee"}}, now)
				elif doing == "bus" and int(act.get("day", -1)) != INSTANCE.core(self).get_day():
					INSTANCE.core(self).actions.staff_act(slug, {})

			"walk":
				var next: Dictionary = act.get("next", {})
				# A job done meanwhile by somebody else: back from where they are.
				if not on:
					_leave(slug, act)
				elif int(act.get("ev", -1)) >= 0 and str(next.get("do", "")) == "work" and not _events_open(int(act["ev"])):
					_back(slug, _pos_of(act, now))
				elif now >= float(act.get("t1", now)):
					_arrive(slug, p, act, now)
			"coffee":
				if not on:
					_leave(slug, act)
				elif now >= float(act.get("t1", 0.0)) and not _find_work(slug, p, act, now):
					_lie_down(slug, p, act, now)
			"rest":
				if not on:
					_leave(slug, act)
				elif now >= float(act.get("t1", 0.0)) and not _find_work(slug, p, act, now):
					act["t1"] = now + 6.0
			"work":
				_work(slug, p, act, now, on or _overtime(act, hour))


## Past eight, somebody still waiting at the desk (RULES.OVERTIME_H): the one there and the
## one at the lodging they wait for carry on.
func _overtime(act: Dictionary, hour: float) -> bool:
	if hour < RULES.HOME_HOUR or hour >= RULES.HOME_HOUR + RULES.OVERTIME_H or GuestManager == null:
		return false
	match str(act.get("what", "")):
		"desk":
			return not INSTANCE.guests(self).get_desk_queue().is_empty()
		"rooms":
			return int(_lodgings_wanted().get(str(act.get("room", "")), 1)) == 0
	return false


## A job done: on to the next thing there and then, if there is one and they have not been
## at it too long; else back for a sit-down.
func _job_done(slug: String, p: Dictionary, act: Dictionary, now: float, on: bool) -> void:
	# (On overtime for somebody at the desk: that done, home.)
	if not on or _hour() >= RULES.HOME_HOUR:
		_leave(slug, act)
		return
	var streak := int(act.get("streak", 0)) + 1
	if streak < RULES.JOBS_IN_A_ROW and _find_work(slug, p, act, now, streak):
		return
	_back(slug, _v(act.get("at", [0, 0, 0])))


## A walk from `a` to `b` starting now, then `next` (a state, its t0 the arrival).
func _walk(slug: String, a: Vector3, b: Vector3, next: Dictionary, extra := {}) -> void:
	if a == Vector3.INF or b == Vector3.INF:
		return
	var now := _now()
	var d := _length(_path(a, b))
	var act := {"do": "walk", "a": _a(a), "b": _a(b), "t0": now, "t1": now + d / RULES.WALK_M_PER_MIN, "next": next}
	for k in extra:
		act[k] = extra[k]
	INSTANCE.core(self).actions.staff_act(slug, act)


func _arrive(slug: String, p: Dictionary, act: Dictionary, now: float) -> void:
	var next: Dictionary = (act.get("next", {}) as Dictionary).duplicate(true)
	match str(next.get("do", "")):
		"home":
			INSTANCE.core(self).actions.staff_act(slug, {"do": "home"})
		"coffee":
			var seat := _free_seat(slug)
			if seat == "":
				_lie_down(slug, p, act, now)
				return
			INSTANCE.core(self).actions.staff_act(slug, {"do": "coffee", "spot": seat, "t0": now, "t1": now + RULES.COFFEE_MIN})
		"rest":
			_lie_down(slug, p, act, now)
		"bed":
			INSTANCE.core(self).actions.staff_act(slug, {"do": "rest", "spot": "bed:" + str(next.get("room", "")), "room": str(next.get("room", "")), "t0": now, "t1": now + RULES.REST_MIN, "at": act.get("b")})
		"work":
			next["t0"] = now
			next["at"] = act.get("b")
			var minutes := RULES.work_minutes(str(next.get("what", "")), int(p.get("speed", 1)))
			if str(next.get("what", "")) == "rooms":
				var left := _room_left(str(next.get("room", "")))
				minutes *= maxf(1.0, float(left))
				next["each"] = RULES.work_minutes("rooms", int(p.get("speed", 1)))
			if str(next.get("what", "")) == "wood":
				var fire = _campfire(str(next.get("room", "")))
				var short: int = int(fire.WOODPILE_LOGS) - int(fire.logs_left) if fire != null else 0
				minutes *= maxf(1.0, float(short))
				next["each"] = RULES.work_minutes("wood", int(p.get("speed", 1)))
			if str(next.get("what", "")) == "desk":
				# Behind the counter till home time, a guest every DESK_EACH_MIN or so.
				minutes = 9999.0
				next["each"] = RULES.DESK_EACH_MIN * float(RULES.SPEED_K[clampi(int(p.get("speed", 1)), 0, 2)])
				next["last"] = now
			next["t1"] = now + minutes
			INSTANCE.core(self).actions.staff_act(slug, next)


## Back in the staffroom (or off to a guest's bed): a seat in the lounge if there is one
## free (the sofa, the armchairs), else the nearest made-up lodging nobody is in.
func _lie_down(slug: String, p: Dictionary, act: Dictionary, now: float) -> void:
	var spot := _free_seat(slug)
	if spot != "":
		INSTANCE.core(self).actions.staff_act(slug, {"do": "rest", "spot": spot, "t0": now, "t1": now + RULES.REST_MIN})
		return
	var bed := _guest_bed(slug)
	if bed.is_empty():
		# Nowhere at all: standing about in the lounge.
		INSTANCE.core(self).actions.staff_act(slug, {"do": "rest", "spot": "stand", "t0": now, "t1": now + RULES.REST_MIN})
		return
	var from := _door()
	_walk(slug, from, bed["pos"], {"do": "bed", "room": bed["key"]})
	_say(tr("%s has nowhere to sit in the staffroom. They lie down in %s.") % [str(p.get("name", "")), _room_label(str(bed["key"]))], 2)


## A free seat in the lounge ("sofa:i", "chair:i"), "" none.
func _free_seat(slug: String) -> String:
	var taken := {}
	var acts := _acts()
	for s in acts:
		if str(s) != slug and str(acts[s].get("do", "")) in ["rest", "coffee"]:
			taken[str(acts[s].get("spot", ""))] = true
	for i in PLAN.SOFA_SEATS.size():
		if not taken.has("sofa:%d" % i):
			return "sofa:%d" % i
	for i in mini(RULES.gear_count(_st(), "armchair"), PLAN.ARMCHAIRS.size()):
		if not taken.has("chair:%d" % i):
			return "chair:%d" % i
	return ""


## A made-up lodging with nobody in it and nobody's hand on it: {key, pos}.
func _guest_bed(slug: String) -> Dictionary:
	var state = INSTANCE.core(self).get_state()
	var taken := {}
	var acts := _acts()
	for s in acts:
		if str(s) != slug:
			taken[str(acts[s].get("room", ""))] = true
	var door := _door()
	var best := {}
	var best_d := INF
	for key in state.accommodation_states:
		var acc: Dictionary = state.accommodation_states[key]
		if taken.has(str(key)) or int(acc.get("occupied", 0)) > 0 or (acc.get("guest_ids", []) as Array).size() > 0:
			continue
		if ROOM_RULES.normalize_status(str(acc.get("status", ""))) != ROOM_RULES.STATUS_READY:
			continue
		var pos := _lodging_door(str(key))
		if pos == Vector3.INF:
			continue
		var d := pos.distance_to(door)
		if d < best_d:
			best_d = d
			best = {"key": str(key), "pos": pos}
	return best


## Out to the nearest thing they are set to do (true when they went).
func _find_work(slug: String, p: Dictionary, act: Dictionary, now: float, streak := 0) -> bool:
	var jobs: Dictionary = p.get("jobs", RULES.default_jobs())
	var from := _here(act)
	var best := {}
	var best_d := INF
	var taken_ev := {}
	var taken_room := {}
	var acts := _acts()
	for s in acts:
		if str(s) != slug:
			taken_ev[int(acts[s].get("ev", -1))] = true
			taken_room[str(acts[s].get("room", ""))] = true
	var de = _day_events()
	if de != null:
		var kinds: Array = []
		for k in ["litter", "raccoons", "delivery", "tree"]:
			if bool(jobs.get(k, true)):
				kinds.append(k)
		if RULES.does(p, "guests"):
			kinds.append_array(RULES.LATE_KINDS)
		for j in de.staff_jobs(kinds):
			if taken_ev.has(int(j["id"])):
				continue
			var d := from.distance_to(j["pos"])
			if d < best_d:
				best_d = d
				best = {"what": str(j["kind"]), "ev": int(j["id"]), "pos": j["pos"]}
	# The reception: the one ticked for it goes and stays there (nobody else at the desk).
	if RULES.does(p, "desk") and _desk() != Vector3.INF:
		var at_desk := false
		for s in acts:
			if str(s) != slug and str(acts[s].get("room", "")) == "desk":
				at_desk = true
		if not at_desk:
			best = {"what": "desk", "room": "desk", "pos": _desk()}
			best_d = -1.0
	# The toilets and the showers worn into wanting a clean (not a broken one: a crew's).
	if RULES.does(p, "blocks") and best_d >= 0.0:
		for b in _blocks_dirty():
			if taken_room.has(str(b["room"])):
				continue
			var d2 := from.distance_to(b["pos"]) + 15.0
			if d2 < best_d:
				best_d = d2
				best = b
	# What is out of order (Richard 8. 11.), a little further off than a bin bag too.
	if RULES.does(p, "repairs") and best_d >= 0.0:
		for b2 in _mending():
			if taken_room.has(str(b2["room"])):
				continue
			var d3 := from.distance_to(b2["pos"]) + 20.0
			if d3 < best_d:
				best_d = d3
				best = b2
	# A bonfire's woodpile run down (playtest 14. 11.): split at its block till it is full.
	if RULES.does(p, "wood") and best_d >= 0.0:
		for w in _woodpiles():
			if taken_room.has(str(w["room"])):
				continue
			var d4 := from.distance_to(w["pos"]) + 30.0
			if d4 < best_d:
				best_d = d4
				best = w
	if bool(jobs.get("rooms", true)) and best_d >= 0.0:
		var state = INSTANCE.core(self).get_state()
		var wanted := _lodgings_wanted()
		for key in state.accommodation_states:
			var acc: Dictionary = state.accommodation_states[key]
			if taken_room.has(str(key)) or not _room_free(str(key)):
				continue
			if ROOM_RULES.normalize_status(str(acc.get("status", ""))) == ROOM_RULES.STATUS_READY or _room_left(str(key)) <= 0:
				continue
			var pos := _lodging_door(str(key))
			if pos == Vector3.INF:
				continue
			# A lodging counts a little further off than a bin bag (the guests mind those);
			# one a party stands at the desk for, or is on the road to, before anything.
			var d := from.distance_to(pos) + 25.0
			if wanted.has(str(key)):
				d = from.distance_to(pos) * 0.1 - 300.0 + float(wanted[str(key)]) * 0.5
			if d < best_d:
				best_d = d
				best = {"what": "rooms", "room": str(key), "pos": pos}
	if best.is_empty():
		return false
	_unmake_bed(slug, act)
	var next := {"do": "work", "what": best["what"], "streak": streak}
	var extra := {}
	if best.has("ev"):
		next["ev"] = best["ev"]
		extra["ev"] = best["ev"]
	if best.has("room"):
		next["room"] = best["room"]
		extra["room"] = best["room"]
	_walk(slug, from, best["pos"], next, extra)
	return true


func _work(slug: String, p: Dictionary, act: Dictionary, now: float, on: bool) -> void:
	var what := str(act.get("what", ""))
	var name := tr(str(p.get("name", "")))
	if what == "desk":
		if not on:
			_leave(slug, act)
			return
		if not RULES.does(p, "desk"):
			_back(slug, _v(act.get("at", [0, 0, 0])))
			return
		if now - float(act.get("last", now)) >= float(act.get("each", RULES.DESK_EACH_MIN)):
			act["last"] = now
			_desk_check_in(name)
		if RULES.does(p, "letters") and now - float(act.get("letter", now - RULES.LETTER_EACH_MIN)) >= RULES.LETTER_EACH_MIN:
			act["letter"] = now
			_desk_letter(name, now)
		if now - float(act.get("bills", now - RULES.BILLS_EACH_MIN)) >= RULES.BILLS_EACH_MIN:
			act["bills"] = now
			_desk_bills(name)
		return
	if what == "repairs":
		if now >= float(act.get("t1", now)) or not on:
			var fc := _fix_coord(str(act.get("room", "")))
			if now >= float(act.get("t1", now)) and str(act.get("room", "")) == "fix:breaker":
				var nj = _night_jobs()
				if nj != null and bool(nj.breaker_tripped):
					_by_hands(func(): nj.on_breaker_fixed(nj.breaker_fault()))
					_log(tr("%s: the main switched back on.") % name)
			elif now >= float(act.get("t1", now)) and fc.x >= 0 and _wants_mending(fc):
				if _service(fc, _mend_cost(fc)):
					_log(tr("%s: %s mended.") % [name, tr(_mend_label(fc)).to_lower()])
			_job_done(slug, p, act, now, on)
		return
	if what == "blocks":
		if now >= float(act.get("t1", now)) or not on:
			var c: Vector2i = _block_coord(str(act.get("room", "")))
			if now >= float(act.get("t1", now)) and c.x >= 0 and _block_wants(c):
				_service(c, 0)
				_log(tr("%s: the %s cleaned.") % [name, tr(_block_label(c)).to_lower()])
			_job_done(slug, p, act, now, on)
		return
	if what == "wood":
		# A piece every `each` minutes onto the pile, the axe heard from the block.
		var fire = _campfire(str(act.get("room", "")))
		var each_w := maxf(1.0, float(act.get("each", 4.0)))
		var due_w := int((now - float(act.get("t0", now))) / each_w)
		var done_w := int(act.get("done", 0))
		while done_w < due_w and fire != null and bool(fire.split_one(true)):
			done_w += 1
		act["done"] = done_w
		if fire == null or int(fire.logs_left) >= int(fire.WOODPILE_LOGS) or not on:
			if done_w > 0:
				_log(tr("%s split the firewood.") % name)
			_job_done(slug, p, act, now, on)
		return
	if what == "rooms":
		var key := str(act.get("room", ""))
		var acc_ok := _room_free(key)
		var each := maxf(1.0, float(act.get("each", 9.0)))
		var due := int((now - float(act.get("t0", now))) / each)
		var done := int(act.get("done", 0))
		while done < due and acc_ok and _room_left(key) > 0:
			var left: Array = INSTANCE.guests(self).get_room_state(key).get("remaining", [])
			if left.is_empty():
				break
			_by_hands(func(): INSTANCE.guests(self).complete_room_task(key, str(left[0].get("id", ""))))
			done += 1
		act["done"] = done
		if not acc_ok or _room_left(key) <= 0 or not on:
			if _room_left(key) <= 0:
				_log(tr("%s made up %s.") % [name, _room_label(key)])
			_job_done(slug, p, act, now, on)
		return
	var ev := int(act.get("ev", -1))
	if ev >= 0 and not _events_open(ev):
		_back(slug, _v(act.get("at", [0, 0, 0])))
		return
	if now >= float(act.get("t1", now)) or not on:
		var de = _day_events()
		if de != null and ev >= 0 and on and de.staff_done(ev, name):
			_log("%s: %s" % [name, tr(RULES.job_label(what)).to_lower()])
		_job_done(slug, p, act, now, on)


## The bonfires' woodpiles run down by WOOD_LOW or more: [{what, room "wood:x:y", pos}],
## pos by the chopping block.
func _woodpiles() -> Array:
	var out: Array = []
	for f in get_tree().get_nodes_in_group("campfire"):
		if not f.has_method("site_key") or int(f.WOODPILE_LOGS) - int(f.logs_left) < RULES.WOOD_LOW:
			continue
		var key := str(f.site_key())
		if key == "":
			continue
		out.append({"what": "wood", "room": "wood:" + key, "pos": f.axe_position() + Vector3(0.0, 0.0, 0.7)})
	return out


## The bonfire whose woodpile `room` ("wood:x:y") is, or null.
func _campfire(room: String):
	var key := room.trim_prefix("wood:")
	for f in get_tree().get_nodes_in_group("campfire"):
		if f.has_method("site_key") and str(f.site_key()) == key:
			return f
	return null


## The reception's door, a step out of it (INF without the reception).
func _desk() -> Vector3:
	var main := _main()
	var b := main.find_child("MainBuilding", true, false) as Node3D if main != null else null
	if b == null:
		return Vector3.INF
	var way: Dictionary = load("res://scripts/attractions/door_anim.gd").entry_points(b, 0)
	var p: Vector3 = way.get("outside", Vector3.INF)
	if p != Vector3.INF:
		p.y = _ground_y(p)
	return p


## The guest waiting longest at the reception with their lodging made up: checked in.
func _desk_check_in(name: String) -> void:
	if GuestManager == null:
		return
	var state = INSTANCE.core(self).get_state()
	var now_abs: int = INSTANCE.guests(self)._absolute_minutes(maxi(1, INSTANCE.guests(self)._last_known_day), INSTANCE.guests(self)._last_known_hour, INSTANCE.guests(self)._last_known_minute)
	var best := {}
	for g in state.guests:
		if not (g is Dictionary) or str((g as Dictionary).get("status", "")) != GuestManager.STATUS_WAITING:
			continue
		var since := int((g as Dictionary).get("gate_since_abs", now_abs))
		if now_abs - since < int(RULES.DESK_WAIT_MIN):
			continue
		# (Waiting for a lodging still to be made up: the next one is seen to meanwhile. The
		# one at the head of the line held up everybody behind them for good.)
		if not INSTANCE.guests(self).rooms_ready(g):
			continue
		if best.is_empty() or since < int(best.get("gate_since_abs", 0)):
			best = g
	if best.is_empty():
		return
	var res := {}
	_by_hands(func(): res.merge(INSTANCE.guests(self).request_check_in(int(best.get("id", -1)))))
	if bool(res.get("ok", false)):
		var rooms: Array = []
		for r in res.get("rooms", []):
			rooms.append(_room_said(str((r as Dictionary).get("label", ""))))
		# In the book on the desk like anybody you took in yourself.
		var im = _main().get("_interior_manager") if _main() != null else null
		var bi = im.get("_building_interior") if im != null else null
		var dr = bi.get("_desk_room") if bi != null else null
		if dr != null and dr.get("desk") != null:
			dr.desk.add_by_hand(best, res.get("rooms", []))
		_log(tr("Reception (%s): %s -> %s.") % [name, str(best.get("name", "")), ", ".join(rooms)])


## The booking letters (Richard 8. 11.): one answered each time round, oldest first; one
## nothing in the camp could take in its hours at the desk is declined. The letters stay
## in the mail, answered.
func _desk_letter(name: String, now: float) -> void:
	if EmailManager == null:
		return
	for m_any in INSTANCE.mail(self).inbox:
		if not (m_any is Dictionary):
			continue
		var m: Dictionary = m_any
		if not INSTANCE.mail(self)._is_customer_mail(m) or bool(m.get("_actioned", false)):
			continue
		if not m.has("_at_desk"):
			m["_at_desk"] = now
		if INSTANCE.mail(self).can_accept_customer_booking(m):
			if INSTANCE.mail(self).confirm_customer_booking(m):
				INSTANCE.mail(self).mark_read(m)
				m["_by_hand"] = name
				_log(tr("Reception (%s): %s booked.") % [name, str(m.get("guest_name", ""))])
			return
		if now - float(m["_at_desk"]) >= RULES.LETTER_NO_BED_MIN:
			_log(tr("Reception (%s): no room for %s.") % [name, str(m.get("guest_name", ""))])
			INSTANCE.mail(self).reject_customer_booking(m)
			return


## The electricity: whatever can be paid, the overdue first.
func _desk_bills(name: String) -> void:
	var m := _main()
	if m == null or not m.has_method("get_electricity_ui_snapshot"):
		return
	var snap: Dictionary = m.get_electricity_ui_snapshot()
	var bills: Array = snap.get("bills", []) if snap.get("bills", []) is Array else []
	var paid := 0
	for b in bills:
		if not (b is Dictionary) or str((b as Dictionary).get("status", "unpaid")).to_lower() == "paid":
			continue
		var res: Dictionary = m.request_pay_electricity_bill(str((b as Dictionary).get("id", "")))
		if bool(res.get("ok", false)):
			paid += int(res.get("amount", 0))
	if paid > 0:
		_log(tr("Reception (%s): electricity paid, $%d.") % [name, paid])
		_say(LANG.f("%s paid the electricity: -$%d.", [name, paid]), 0)


## Done by a hand: no sound of it at your ear and no line (the log has it).
func _service(c: Vector2i, cost: int) -> bool:
	INSTANCE.core(self).actions.quiet_service = true
	var ok := [false]
	_by_hands(func(): ok[0] = INSTANCE.core(self).actions.service_building(c, cost))
	INSTANCE.core(self).actions.quiet_service = false
	return ok[0]


## A hand's work, not a warden's: every warden hears of it (scripts/camp/work_news.gd).
func _by_hands(work: Callable) -> void:
	var main := _main()
	var news = main.get("work_news") if main != null else null
	if news != null:
		news.by_hands = true
	work.call()
	if news != null:
		news.by_hands = false


## A lodging somebody is coming for: key -> minutes till they are here (0: at the desk).
func _lodgings_wanted() -> Dictionary:
	var out := {}
	if GuestManager == null:
		return out
	for row_any in INSTANCE.guests(self).get_arrivals():
		var row: Dictionary = row_any
		var mins := 0 if bool(row.get("at_gate", false)) else int(row.get("minutes", 0))
		if mins > RULES.WANTED_WITHIN_MIN:
			continue
		for r in row.get("rooms", []):
			if not bool((r as Dictionary).get("ready", true)):
				out[str((r as Dictionary).get("key", ""))] = mins
	return out


func _night_jobs():
	var m := _main()
	return m.get("_night_jobs") if m != null else null


## What is out of order that a hand can mend, and the lamps burning low: [{what, room, pos}].
## The main at the generator too, in the morning (the fault in a circuit stays).
func _mending() -> Array:
	var out: Array = []
	var state = INSTANCE.core(self).get_state()
	var seen := {}
	var nj = _night_jobs()
	if nj != null and bool(nj.breaker_tripped):
		for job in nj.open_jobs():
			if str((job as Dictionary).get("kind", "")) == "breaker":
				var at: Vector3 = nj._world_pos(job)
				if at != Vector3.INF:
					at += Vector3(0.9, 0.0, 0.6)
					at.y = _ground_y(at)
					out.append({"what": "repairs", "room": "fix:breaker", "pos": at})
	for key in state.failures.keys():
		var f: Dictionary = state.failures[key]
		var c := f.get("coord", Vector2i(-1, -1)) as Vector2i
		if bool(f.get("derelict", false)) or c.x < 0 or not RULES.MENDS.has(str(f.get("type", ""))):
			continue
		var pos := _mend_spot(c)
		if pos == Vector3.INF:
			continue
		seen[str(key)] = true
		out.append({"what": "repairs", "room": "fix:%d:%d" % [c.x, c.y], "pos": pos})
	for coord in state.grid.lamp_coords():
		var c2 := coord as Vector2i
		var key2 := "%d:%d" % [c2.x, c2.y]
		if seen.has(key2) or MAINT_RULES.lamp_condition(state.grid.cells[c2]) >= MAINT_RULES.WORN_CONDITION:
			continue
		var pos2 := _mend_spot(c2)
		if pos2 != Vector3.INF:
			out.append({"what": "repairs", "room": "fix:%d:%d" % [c2.x, c2.y], "pos": pos2})
	return out


func _mend_spot(c: Vector2i) -> Vector3:
	var g = _grid()
	if g == null:
		return Vector3.INF
	var s = DOOR_ANIM_S.structure_at(c)
	var p: Vector3 = (DOOR_ANIM_S.entry_points(s, 0) as Dictionary).get("outside", Vector3.INF) if s != null else Vector3.INF
	if p == Vector3.INF:
		# Beside a lamp post, not in it.
		p = g.grid_to_world(c) + Vector3(0.7, 0.0, 0.5)
	p.y = _ground_y(p)
	return p


func _fix_coord(room: String) -> Vector2i:
	var p := room.split(":")
	return Vector2i(int(p[1]), int(p[2])) if p.size() == 3 and p[0] == "fix" else Vector2i(-1, -1)


func _wants_mending(c: Vector2i) -> bool:
	var state = INSTANCE.core(self).get_state()
	if state.failures.has("%d:%d" % [c.x, c.y]):
		return true
	var cell: Dictionary = state.grid.cells.get(c, {})
	return not cell.is_empty() and state.grid.lamp_coords().has(c) and MAINT_RULES.lamp_condition(cell) < MAINT_RULES.WORN_CONDITION


## What it costs, as when you do it: the broken a repair's, a worn lamp its service.
func _mend_cost(c: Vector2i) -> int:
	var state = INSTANCE.core(self).get_state()
	var cell: Dictionary = state.grid.cells.get(c, {})
	var t := str(cell.get("type", ""))
	if t == "path":
		t = "lamp_post"
	var def = INSTANCE.core(self).registry.get_def(StringName(t)) if INSTANCE.core(self).registry != null else null
	if state.failures.has("%d:%d" % [c.x, c.y]):
		return MAINT_RULES.repair_cost(def)
	return MAINT_RULES.service_cost(def, MAINT_RULES.lamp_condition(cell))


func _mend_label(c: Vector2i) -> String:
	match str(INSTANCE.core(self).get_state().grid.cells.get(c, {}).get("type", "")):
		"toilet_block":
			return "Toilets"
		"shower_block":
			return "Showers"
		"water_pump":
			return "Water pump"
	return "Lamp"


## The building a hand's job is in (a lodging "x:y", a block "block:x:y"), or null.
func _structure_of(act: Dictionary) -> Node3D:
	var room := str(act.get("room", ""))
	var c := _block_coord(room)
	if c.x < 0 and str(act.get("what", "")) == "rooms" and room.count(":") == 1:
		c = Vector2i(int(room.get_slice(":", 0)), int(room.get_slice(":", 1)))
	return DOOR_ANIM_S.structure_at(c) if c.x >= 0 else null


## The toilet and shower blocks wanting a clean, not broken: [{what, room, pos}].
func _blocks_dirty() -> Array:
	var out: Array = []
	var state = INSTANCE.core(self).get_state()
	var dirty_at: float = MAINT_RULES.DIRTY_AT
	for coord in state.grid.cells.keys():
		var cell: Dictionary = state.grid.cells[coord]
		var t := str(cell.get("type", ""))
		if (t != "toilet_block" and t != "shower_block") or cell.get("root_coord", coord) != coord:
			continue
		var c := coord as Vector2i
		if not _block_wants(c):
			continue
		var s = DOOR_ANIM_S.structure_at(c)
		var pos: Vector3 = (DOOR_ANIM_S.entry_points(s, 0) as Dictionary).get("outside", Vector3.INF) if s != null else Vector3.INF
		if pos == Vector3.INF:
			continue
		pos.y = _ground_y(pos)
		out.append({"what": "blocks", "room": "block:%d:%d" % [c.x, c.y], "pos": pos})
	return out


func _block_wants(c: Vector2i) -> bool:
	var state = INSTANCE.core(self).get_state()
	var cell: Dictionary = state.grid.cells.get(c, {})
	return not cell.is_empty() and float(cell.get("maintenance", 1.0)) < MAINT_RULES.DIRTY_AT and not state.failures.has("%d:%d" % [c.x, c.y])


func _block_coord(room: String) -> Vector2i:
	var p := room.split(":")
	return Vector2i(int(p[1]), int(p[2])) if p.size() == 3 and p[0] == "block" else Vector2i(-1, -1)


func _block_label(c: Vector2i) -> String:
	return "Toilets" if str(INSTANCE.core(self).get_state().grid.cells.get(c, {}).get("type", "")) == "toilet_block" else "Showers"


func _back(slug: String, from: Vector3) -> void:
	_walk(slug, from, _door(), {"do": "rest"})


func _leave(slug: String, act: Dictionary) -> void:
	_unmake_bed(slug, act)
	# Keep the point and time of departure across saves, late finishes and co-op.
	INSTANCE.core(self).actions.staff_act(slug, {"do": "bus", "day": INSTANCE.core(self).get_day(), "from": _a(_here(act)), "left": _hour()})


## Where a hand is now (world).
func _here(act: Dictionary) -> Vector3:
	if str(act.get("do", "")) == "rest" and str(act.get("spot", "")).begins_with("bed:"):
		return _v(act.get("at", [0, 0, 0]))
	if str(act.get("do", "")) in ["work"]:
		return _v(act.get("at", [0, 0, 0]))
	if str(act.get("do", "")) == "walk":
		return _pos_of(act, _now())
	return _door()


## Up from a guest's bed: it wants making again.
func _unmake_bed(slug: String, act: Dictionary) -> void:
	var spot := str(act.get("spot", ""))
	if str(act.get("do", "")) != "rest" or not spot.begins_with("bed:"):
		return
	var key := spot.substr(4)
	var state = INSTANCE.core(self).get_state()
	if state == null or not state.accommodation_states.has(key):
		return
	var acc: Dictionary = state.accommodation_states[key]
	var done: Array = (acc.get("prep_done", []) as Array).duplicate()
	done.erase("bed")
	acc["prep_done"] = done
	acc["status"] = ROOM_RULES.STATUS_DIRTY
	state.accommodation_states[key] = acc
	var name := ""
	for p in _crew():
		if str(p.get("slug", "")) == slug:
			name = str(p.get("name", ""))
	_say(tr("%s got up from the bed in %s. It is unmade.") % [name, _room_label(key)], 2)
	if INSTANCE.bus(self).has_signal("accommodation_state_changed"):
		INSTANCE.bus(self).accommodation_state_changed.emit(key, ROOM_RULES.STATUS_DIRTY, 0)


func _events_open(id: int) -> bool:
	var de = _day_events()
	return de != null and de.staff_open(id)


func _room_left(key: String) -> int:
	if key == "" or GuestManager == null:
		return 0
	var rs: Dictionary = INSTANCE.guests(self).get_room_state(key)
	return (rs.get("remaining", []) as Array).size()


func _room_free(key: String) -> bool:
	var state = INSTANCE.core(self).get_state()
	if state == null or not state.accommodation_states.has(key):
		return false
	# (Nobody checked in. A lodging booked by a party still on the road has their name on it
	# and is the first that wants making up: Richard 8. 11., the hands walked past it.)
	return int((state.accommodation_states[key] as Dictionary).get("occupied", 0)) <= 0


func _room_label(key: String) -> String:
	var label := str(INSTANCE.guests(self).room_label(key)) if GuestManager != null and INSTANCE.guests(self).has_method("room_label") else key
	return _room_said(label)


## "Tent 3" as the player's language writes it.
func _room_said(label: String) -> String:
	var parts := label.rsplit(" ", true, 1)
	return "%s %s" % [tr(parts[0]), parts[1]] if parts.size() == 2 else label


## The door of a lodging (where E aims at its building), world.
func _lodging_door(key: String) -> Vector3:
	var g = _grid()
	if g == null:
		return Vector3.INF
	var c := Vector2i(int(key.get_slice(":", 0)), int(key.get_slice(":", 1)))
	var tile = g.get_tile(c)
	if tile == null or tile.occupant == null:
		return Vector3.INF
	var n: Node = tile.occupant
	while n != null and not n.has_meta("building_type"):
		n = n.get_parent()
	if not (n is Node3D):
		return Vector3.INF
	var local: Vector3 = n.get_meta("interaction_target_local", Vector3(0, 0, 1.5))
	var p: Vector3 = (n as Node3D).global_transform * (local + Vector3(0, 0, 0.9))
	p.y = _ground_y(p)
	return p


func _day_events():
	var m := _main()
	return m.get("_day_events") if m != null else null


func _log(text: String) -> void:
	INSTANCE.core(self).actions.staff_log(text, int(_now()))


## What a hand did away from you: on the belt pager (hud_manager.push_pager).
func _say(text: String, kind := 1) -> void:
	var m := _main()
	var hud = m.get("_hud_manager") if m != null else null
	if hud != null:
		hud.push_pager(text, kind)


# ── what is drawn (every machine) ────────────────────────────────────────────

## The position of a walking hand at `now` and the way they face.
func _pos_of(act: Dictionary, now: float) -> Vector3:
	return _walk_at(act, now)[0]


func _walk_at(act: Dictionary, now: float) -> Array:
	var a := _v(act.get("a", [0, 0, 0]))
	var b := _v(act.get("b", [0, 0, 0]))
	var path := _path(a, b)
	var d := (now - float(act.get("t0", now))) * RULES.WALK_M_PER_MIN
	return _along(path, clampf(d, 0.0, _length(path)))


## The hands in the staffroom for its room inside (and for its windows here): [{slug,
## name, pose, at (building space), head, spot}].
func inside() -> Array:
	var out: Array = []
	var acts := _acts()
	for p in _crew():
		var slug := str(p.get("slug", ""))
		var act: Dictionary = acts.get(slug, {})
		var spot := str(act.get("spot", ""))
		if not (str(act.get("do", "")) in ["rest", "coffee"]):
			continue
		var f := {"slug": slug, "name": str(p.get("name", "")), "spot": spot, "head": Vector3.ZERO}
		if spot.begins_with("chair:"):
			var i := int(spot.substr(6))
			if i >= PLAN.ARMCHAIRS.size():
				continue
			f["pose"] = "sit"
			f["at"] = PLAN.ARMCHAIRS[i][0] + Vector3(0, 0.05, 0)
		elif spot.begins_with("sofa:"):
			var j := int(spot.substr(5))
			f["pose"] = "sit"
			f["at"] = PLAN.SOFA_SEATS[clampi(j, 0, PLAN.SOFA_SEATS.size() - 1)]
		elif spot == "stand":
			f["pose"] = "stand"
			f["at"] = Vector3(-2.3, PLAN.FLOOR, -1.4)
		else:
			continue
		# The one nobody quite sees: only now and then.
		if str(p.get("strange", "")) == "unseen" and int(_now() / 30.0) % 3 != 0:
			continue
		out.append(f)
	return out


func _draw(delta: float) -> void:
	var m := _main()
	var world: Node3D = m.get("_world_3d") if m != null else null
	if world == null:
		return
	var now := _now()
	var acts := _acts()
	var seen := {}
	var room := staffroom()
	var state = INSTANCE.core(self).get_state() if CoreRoot != null else null
	var failures: Dictionary = state.failures if state != null else {}
	for p in _crew():
		var slug := str(p.get("slug", ""))
		var act: Dictionary = acts.get(slug, {})
		var doing := str(act.get("do", "home"))
		var out := doing in ["walk", "work"]
		var what := str(act.get("what", ""))
		var inside_f := {}
		if doing == "work" and what == "desk":
			# Inside, behind the reception's counter.
			continue
		if not out:
			if room == null or not (doing in ["rest", "coffee"]):
				continue
			for f in inside():
				if str(f["slug"]) == slug:
					inside_f = f
			if inside_f.is_empty():
				continue
		if str(p.get("strange", "")) == "unseen" and doing != "rest":
			continue
		seen[slug] = true
		_out_in_camp[slug] = {"walking": doing == "walk", "out": out}
		var spr: CAMP_HAND = _figs.get(slug)
		if spr == null or not is_instance_valid(spr):
			spr = CAMP_HAND.new()
			spr.setup(slug)
			world.add_child(spr)
			_figs[slug] = spr
		match doing:
			"walk":
				var r: Array = _walk_at(act, now)
				spr.walk(r[0], r[1], delta)
			"work":
				spr.work(_v(act.get("at", [0, 0, 0])), what, _structure_of(act), now - float(act.get("t0", now)), delta)
			_:
				spr.rest(str(inside_f["pose"]), room.global_transform * (inside_f["at"] as Vector3), room.global_transform * (inside_f["head"] as Vector3))
		# What they are out to see to, over their head (scripts/staff/job_badge.gd).
		JOB_BADGE.set_over(spr, JOB_BADGE.kind_of(act, failures) if out and spr.visible else "", spr.head_m())
	for slug in _figs.keys():
		if not seen.has(slug):
			(_figs[slug] as Node).queue_free()
			_figs.erase(slug)
			_out_in_camp.erase(slug)


## The hands out in the camp now (walking or at work, not resting in the staffroom), for
## Builder 98's map as its people (playtest 25. 10.: "in the Builder I do not see the
## maids"): [{slug, position, moving, texture (their picture now), flip}].
var _out_in_camp: Dictionary = {}


func map_hands() -> Array:
	var out: Array = []
	for slug in _figs.keys():
		var spr: Sprite3D = _figs[slug]
		var st: Dictionary = _out_in_camp.get(slug, {})
		if spr == null or not is_instance_valid(spr) or not spr.is_inside_tree() or not bool(st.get("out", false)):
			continue
		var tex: Texture2D = spr.texture
		if tex != null and spr.region_enabled:
			var a := AtlasTexture.new()
			a.atlas = tex
			a.region = spr.region_rect
			tex = a
		out.append({"slug": str(slug), "position": spr.global_position, "moving": bool(st.get("walking", false)), "texture": tex, "flip": spr.flip_h})
	return out


## The staffroom as it is inside, seen from the camp: the lamps (somebody in, dusk or
## dark, the power on), the curtains as they were left, the laptop's glow, the TV; the
## other wardens in it at the laptop or the books.
func _update_camp_side() -> void:
	var room := staffroom()
	if room == null:
		return
	var refs: Dictionary = room.get_meta("staffroom", {})
	if refs.is_empty():
		return
	var hour := _hour()
	var dark := hour >= 19.0 or hour < 7.0
	var dusk := hour >= 17.5 or hour < 7.5
	var m := _main()
	var power := true
	var si = null
	var im = m.get("_interior_manager") if m != null else null
	if im != null:
		si = im.get("_service_interior")
		var ps = im.get("_grid_power_available")
		power = ps == null or bool(ps)
	var someone := not inside().is_empty() or not _wardens_in().is_empty()
	var key := staffroom_key()
	var me_in: bool = si != null and si.is_open() and str(si.get("_current_profile")) == "staff" and im.get("_active_service_node") == room
	if me_in:
		someone = true
	var lights: Dictionary = refs.get("lights", {})
	if lights.has("lounge"):
		(lights["lounge"] as OmniLight3D).light_energy = 1.4 if power and dusk and someone else 0.0
	if lights.has("boiler"):
		(lights["boiler"] as OmniLight3D).light_energy = 0.7 if power and dark and someone else 0.0
	if lights.has("door"):
		(lights["door"] as OmniLight3D).light_energy = 0.9 if power and dark else 0.0
	for mi in refs.get("lamp_meshes", []):
		var mesh := mi as MeshInstance3D
		if mesh == null:
			continue
		var on := power and dusk and someone
		var mat := mesh.material_override as StandardMaterial3D
		if mat != null and not mesh.has_meta("own_mat"):
			mat = mat.duplicate()
			mesh.material_override = mat
			mesh.set_meta("own_mat", true)
		if mat != null:
			mat.emission_enabled = on
			mat.emission = Color(1.0, 0.95, 0.8) * (1.6 if on else 0.0)
	# The curtains as somebody left them inside (interior_manager keeps them by building).
	var cur: Array = (im.get("_curtains_by_room") as Dictionary).get(key, []) if im != null and im.get("_curtains_by_room") is Dictionary else []
	var ci := 0
	for id in PLAN.WINDOW_ORDER:
		var parts: Array = (refs.get("curtains", {}) as Dictionary).get(id, [])
		if parts.size() == 3:
			var open: bool = ci >= cur.size() or bool(cur[ci])
			(parts[0] as Node3D).visible = not open
			(parts[1] as Node3D).visible = open
			(parts[2] as Node3D).visible = open
		ci += 1
	# The laptop: the office PC's picture, dim (somebody at it: theirs is live in the room).
	var scr := refs.get("laptop_screen") as MeshInstance3D
	if scr != null:
		var bi = im.get("_building_interior") if im != null else null
		var vp = bi.get("_crt_viewport") if bi != null else null
		var mat := scr.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_texture = (vp as SubViewport).get_texture() if vp is SubViewport and power else null
			mat.albedo_color = Color(0.6, 0.65, 0.68) if power else Color(0.05, 0.06, 0.07)
	# The TV's picture through the window, as somebody left it on.
	var tube := refs.get("tv_screen") as MeshInstance3D
	if tube != null:
		var show := THINGS.show_picture(int((_st().get("room", {}) as Dictionary).get("tv", -1))) if power else null
		var tm := tube.material_override as StandardMaterial3D
		if tm.albedo_texture != show:
			tm.albedo_texture = show
			tm.albedo_color = Color(0.95, 0.95, 0.95) if show != null else Color(0.05, 0.06, 0.06)
	# Armchairs and lockers as bought.
	var na := RULES.gear_count(_st(), "armchair")
	var chairs: Array = refs.get("armchairs", [])
	for i in chairs.size():
		(chairs[i] as Node3D).visible = i < na
	var nl := RULES.gear_count(_st(), "locker")
	var lks: Array = refs.get("lockers", [])
	for i in lks.size():
		(lks[i] as Node3D).visible = i < nl
	_draw_wardens(room, me_in)


## The other wardens whose room is this staffroom: peer id -> their room state.
func _wardens_in() -> Dictionary:
	var out := {}
	if not INSTANCE.coop(self).is_active():
		return out
	var key := staffroom_key()
	for id in INSTANCE.coop(self).others():
		var r: Dictionary = INSTANCE.coop(self).state_of(id).get("room", {})
		if str(r.get("t", "")) == "service" and str(r.get("k", "")) == key and str(r.get("s", "")).begins_with("staff/"):
			out[id] = r
	return out


func _draw_wardens(room: Node3D, me_in: bool) -> void:
	var inside_now := _wardens_in()
	for id in _wardens.keys():
		if me_in or not inside_now.has(id):
			if is_instance_valid(_wardens[id]):
				(_wardens[id] as Node).queue_free()
			_wardens.erase(id)
	if me_in:
		return
	for id in inside_now:
		var r: Dictionary = inside_now[id]
		var fig = _wardens.get(id)
		if fig == null or not is_instance_valid(fig):
			var look: Dictionary = INSTANCE.coop(self).look_of(id)
			fig = COOP_FIGURE.new()
			fig.setup(int(look.get("m", 1)), int(look.get("c", 0)), true)
			room.add_child(fig)
			_wardens[id] = fig
		var at := Vector3(PLAN.EYE_LOUNGE.x, PLAN.FLOOR, PLAN.EYE_LOUNGE.z - 0.6)
		var pose := "stand"
		if str(r.get("s", "")) == "staff/boiler":
			at = Vector3(PLAN.EYE_BOILER.x + 0.6, PLAN.FLOOR, PLAN.EYE_BOILER.z)
		match str(r.get("w", "")):
			"laptop":
				at = PLAN.LAPTOP_CHAIR
				pose = "desk"
			"ledger":
				at = Vector3(PLAN.LEDGER.x - 0.1, PLAN.FLOOR, PLAN.LEDGER.z + 0.5)
				pose = "write"
		fig.set_walking(false)
		fig.show_at(room.global_transform * at, pose)
