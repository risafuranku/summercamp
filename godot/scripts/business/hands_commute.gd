extends Node

## The businesses' hands come in by the morning bus and go home through the gate (the user
## 25. 10.: "the staff at the corn ... in the evening they leave through the gate for the
## bus, they come by the morning bus for the camp's opening"; 26. 10.: their own bus).
## Drawn from the clock on every machine, with no state of its own (who works today is
## the books', the hour is the camp's), so in co-op both wardens see the same hand at the
## same place:
##   in    one bus before opening. Later shifts wait near the staffroom.
##   out   leave the post at the end of the shift, gather at the stop and board
##         together after the last colleague. No timeout at the stop.
##   boxes the van's boxes (docs/businesses.md, 25. 11. „Krabice u závory“): a place's hand
##         on shift fetches its box from the pallet by the barrier and carries it in. The
##         host gives a free box on the pallet to a hand of its place who is in (one box a
##         place at a time: actions.biz_box_carry "s<slug>" from the hour `t0`), every machine
##         draws the walk from that (to the pallet, back with the box in their arms; away from
##         their place meanwhile: business_runtime.arriving), the host puts the goods on the
##         shelves when they are back (biz_box_in).
## The way is the staffroom hands' (staff_runtime.way: the guests' grid, quicker on the
## paths); the figures the businesses' own (their Doom sets, standing, bobbing a step).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const BUSINESS := preload("res://scripts/business/business_runtime.gd")
const RULES := preload("res://core/systems/business_rules.gd")
const DOOM := preload("res://scripts/figures/doom_figure.gd")
const DOOR_ANIM := preload("res://scripts/attractions/door_anim.gd")
const CREW := preload("res://scripts/business/crew_figures.gd")
const STAND := preload("res://scripts/business/corn_stand_life.gd")
const TIMES := preload("res://scripts/town/bus_timetable.gd")
const BUS := preload("res://scripts/town/bus_model.gd")
const PALLET := preload("res://scripts/business/delivery_pallet.gd")
const BOX_SIZE := Vector3(0.46, 0.32, 0.36)
const STAFF := preload("res://core/systems/staff_rules.gd")
const PERSON_M := 1.74
## Their pace, in metres a game minute: the staffroom's hands' (at the guests' stroll the
## walk up from the bus took till eight and the place stood open with nobody in it).
const M_PER_MIN := 2.0
const BOB_HZ := 2.4

var _figs: Dictionary = {}      # "key/slug" -> Sprite3D
var _carried: Dictionary = {}   # "key/slug/box" -> MeshInstance3D (the box in their arms)
var _ways: Dictionary = {}      # "key/slug/in|out/day" -> PackedVector3Array
var _t := 0.0
var _poll := 0.0
var _view := 0.0


func _main() -> Node:
	return INSTANCE.main_of(self) if is_inside_tree() else null


func _hour() -> float:
	var m := _main()
	return float(m.get("_time_of_day_hours")) if m != null and m.get("_time_of_day_hours") != null else 12.0


func _staff_runtime() -> Node:
	return get_tree().get_first_node_in_group("staff_runtime") if is_inside_tree() else null


func _process(delta: float) -> void:
	_t += delta
	_poll -= delta
	if _poll <= 0.0:
		_poll = 1.0
		# The ways change as the camp is built.
		if int(_t) % 30 == 0:
			_ways.clear()
	_draw(delta)


## Where `key`'s place is in the camp: a building's door outside, or the corn stand's place
## of `role` behind its counter (then `stays` true: they stand there till it opens).
func _place_of(key: String, role: String) -> Dictionary:
	var m := _main()
	var bm = m.get("building_manager") if m != null else null
	var root: Node = bm.get_node_or_null("Structures") if bm != null else null
	if root == null:
		return {}
	var parts := key.split(":")
	if parts.size() != 2:
		return {}
	var o := Vector2i(int(parts[0]), int(parts[1]))
	for c in root.get_children():
		if not (c is Node3D) or c.get_meta("grid_origin", Vector2i(-99, -99)) != o:
			continue
		var s := c as Node3D
		if str(s.get_meta("building_type", "")) == "corn_stand":
			var at: Vector3 = STAND.CREW_AT.get(role, Vector3(0, 0, -0.9))
			return {"at": s.global_transform * at, "stays": true, "face": s.global_basis * Vector3(0, 0, 1)}
		var way: Dictionary = DOOR_ANIM.entry_points(s, 0)
		if way.is_empty():
			return {"at": s.global_position, "stays": false}
		return {"at": way["outside"], "stays": false}
	return {}


## Only draw outside of the employee's actual shift. An employee fetching a
## box is still working and handled separately below.
func _now_walking(h: float) -> Array:
	var out: Array = []
	var state = INSTANCE.core(self).get_state() if CoreRoot != null else null
	var staff := _staff_runtime()
	if state == null or staff == null or not (state.biz is Dictionary):
		return out
	var road: Vector3 = staff.road_spot()
	if road == Vector3.INF:
		return out
	if h >= float(TIMES.STAFF_ARRIVE[0]) and h < float(TIMES.STAFF_LEAVE[2]):
		var day: int = INSTANCE.core(self).get_day()
		var rows := STAFF.roster(state.biz, day)
		var acts: Dictionary = staff._acts()
		var run := STAFF.home_run(rows, acts, day, h)
		if h < float(TIMES.STAFF_LEAVE[run]):
			var street := get_tree().get_first_node_in_group("road_south")
			var stop := _camp_stop(street, road)
			var door: Vector3 = staff._door()
			var count := rows.size()
			for i in count:
				var row: Dictionary = rows[i]
				var hours: Vector2 = row["hours"]
				if h >= hours.x and h < hours.y:
					continue
				var p: Dictionary = row["p"]
				var key: String = row["key"]
				var slug := str(p.get("slug", ""))
				var act: Dictionary = acts.get(slug, {}) if key == "" else {}
				if act.get("do", "") in ["walk", "work", "rest", "coffee"]:
					continue
				var at := door
				if key != "":
					at = _place_of(key, str(p.get("role", ""))).get("at", Vector3.INF)
				if at == Vector3.INF:
					continue
				if int(act.get("day", -1)) == day and act.get("do") == "bus":
					hours.y = maxf(hours.y, float(act["left"]))
					at = staff._v(act["from"])
				var id := key + "/" + slug
				var cache := "%s/%d/%d/%s" % [id, day, i, at]
				var trip := _trip(staff, cache, hours, h, stop, road, door, at, i, count, run, street)
				if not trip.is_empty():
					trip["id"] = id
					trip["slug"] = slug
					out.append(trip)
	_box_walks(out, staff, road)
	return out


## A pair of people can face one another without standing on the same pixel.
## The queue grows along the kerb on the side of the road nearest the gate.
static func waiting_spot(stop: Vector3, road: Vector3, i: int) -> Vector3:
	var across := (road - stop).normalized()
	if across.is_zero_approx():
		across = Vector3.FORWARD
	var along := across.cross(Vector3.UP)
	var pair := i / 2
	return stop + across * (0.85 + (i % 2) * 0.83) + along * (1.1 + (pair / 2) * 1.03) * (-1.0 if pair % 2 else 1.0)


static func _stand(at: Vector3, face: Vector3) -> Dictionary:
	return {"path": PackedVector3Array([at, face]), "k": 0.0, "standing": true}


static func _walk_at(path: PackedVector3Array, h: float, start: float, end: float) -> Dictionary:
	return {"path": path, "k": clampf((h - start) / maxf(0.0001, end - start), 0.0, 1.0)}


func _trip(staff: Node, cache: String, hours: Vector2, h: float, stop: Vector3, road: Vector3, door: Vector3, at: Vector3, i: int, n: int, run: int, street: Node = null) -> Dictionary:
	var step := (i + 0.5) / maxf(1.0, n)
	if h >= hours.y:
		var bye := float(TIMES.STAFF_LEAVE[run])
		# Allow the Karosa to open its folding doors and board in order.
		# The last person disappears inside before the doors start closing.
		var arrived_at := float(TIMES.STAFF_ARRIVE[run])
		var aboard := lerpf(arrived_at + 2.6 / 60.0, bye - 1.7 / 60.0, step)
		if h >= aboard:
			return {}
		var slot := _queue_slot(street, stop, road, i)
		var board := maxf(arrived_at + 1.5 / 60.0, aboard - maxf(1.0, slot.distance_to(stop) / M_PER_MIN) / 60.0)
		var latest := arrived_at - (2.0 + (1.0 - step) * 4.0) / 60.0
		if h < latest:
			var outbound := cache + "/out"
			if not _ways.has(outbound):
				var way: PackedVector3Array = staff.way(at, road).duplicate()
				way.append_array(_approach(street, i))
				way.append(slot)
				_ways[outbound] = way
			var home: PackedVector3Array = _ways[outbound]
			var reached := minf(latest, hours.y + _len(home) / M_PER_MIN / 60.0)
			if h < reached:
				return _walk_at(home, h, hours.y, reached)
		if h < board:
			return _stand(slot, stop if h >= float(TIMES.STAFF_ARRIVE[run]) else _queue_slot(street, stop, road, i ^ 1))
		return _walk_at(PackedVector3Array([slot, stop]), h, board, aboard)
	if h >= hours.x:
		return {}
	var start := float(TIMES.STAFF_ARRIVE[0]) + (1.5 + step * 2.0) / 60.0
	if h < start:
		return {}
	var target := at
	var by := hours.x
	if hours.x > STAFF.START_HOUR:
		# Later starts: chat on the staffroom apron, or inside the gate in
		# camps that don't have a staffroom yet. Leave time to reach the post.
		var hub := door if door != Vector3.INF else road
		target = waiting_spot(hub, road, i)
		var last := _way(cache + "/post", staff, target, at)
		by = maxf(start + 1.0 / 60.0, hours.x - maxf(1.0, _len(last) / M_PER_MIN) / 60.0)
		if h >= by:
			return _walk_at(last, h, by, hours.x)
		if h >= STAFF.START_HOUR:
			return _stand(target, waiting_spot(hub, road, i ^ 1))
	var inbound := cache + "/in"
	if not _ways.has(inbound):
		var way := _approach(street, i)
		way.reverse()
		way.insert(0, stop)
		way.append_array(staff.way(road, target))
		_ways[inbound] = way
	var first: PackedVector3Array = _ways[inbound]
	var arrived := minf(minf(by, STAFF.START_HOUR), start + _len(first) / M_PER_MIN / 60.0)
	if h < arrived:
		return _walk_at(first, h, start, arrived)
	return _stand(target, road)


## The game's hour since the camp began (day 1 at 0).
func _abs_h() -> float:
	return float(int(INSTANCE.core(self).get_day()) - 1) * 24.0 + _hour()


func _role_of(key: String, slug: String) -> String:
	var st = INSTANCE.core(self).get_state()
	for p in ((st.biz.get("sites", {}) as Dictionary).get(key, {}) as Dictionary).get("crew", []):
		if str(p.get("slug", "")) == slug:
			return str(p.get("role", ""))
	return ""


## The hands' fetches of the van's boxes (see the head): given out (the host), walked.
func _box_walks(out: Array, sr: Node, road: Vector3) -> void:
	var st = INSTANCE.core(self).get_state()
	var boxes: Array = (st.biz as Dictionary).get("boxes", [])
	var fetching := {}
	var gate := get_tree().get_first_node_in_group("camp_gate") if get_tree() != null else null
	if boxes.is_empty() or gate == null:
		PALLET.fetching = fetching
		return
	var pal := PALLET.spot(gate) + Vector3(0.9, 0.0, 0.0)
	pal.y = road.y
	var now := _abs_h()
	var host: bool = not INSTANCE.coop(self).is_client()
	var busy := {}
	for bx in boxes:
		if str(bx.get("by", "")).begins_with("s"):
			busy[str(bx["key"])] = true
	var done: Array = []
	for bx in boxes:
		var key := str(bx["key"])
		var by := str(bx.get("by", ""))
		if by.begins_with("s") and bx.has("t0"):
			var slug := by.substr(1)
			var place := _place_of(key, _role_of(key, slug))
			if place.is_empty():
				continue
			var go := _way("%s/%s/box/%d" % [key, slug, int(bx["id"])], sr, place["at"], pal)
			var leg := maxf(0.5, _len(go) / M_PER_MIN) / 60.0
			var t0 := float(bx["t0"])
			var id := "%s/%s/box" % [key, slug]
			if now < t0 + leg:
				fetching[int(bx["id"])] = true
				out.append({"id": id, "slug": slug, "path": go, "k": (now - t0) / leg, "away": true})
			elif now < t0 + 2.0 * leg:
				var back := PackedVector3Array(go)
				back.reverse()
				out.append({"id": id, "slug": slug, "path": back, "k": (now - t0 - leg) / leg, "away": true, "box": true})
			elif host:
				done.append(int(bx["id"]))
		elif by == "" and not bx.has("at") and host and not busy.has(key):
			var crew: Array = BUSINESS.crew_now(key)
			# Never send a hand out if they would miss the bus or overlap
			# the next shift. Prefer a spare hand to the cashier.
			for i in range(crew.size() - 1, -1, -1):
				var hand: Dictionary = crew[i]
				var post := _place_of(key, str(hand.get("role", "")))
				if post.is_empty():
					continue
				var hours := RULES.shift_hours(BUSINESS.site(key), hand, INSTANCE.core(self).get_day())
				var who := str(hand["slug"])
				var go := _way("%s/%s/box/%d" % [key, who, int(bx["id"])], sr, post["at"], pal)
				if _hour() + (maxf(0.5, _len(go) / M_PER_MIN) * 2.0 + 1.0) / 60.0 >= hours.y:
					continue
				busy[key] = true
				INSTANCE.core(self).actions.biz_box_carry(int(bx["id"]), "s" + who, now)
				break
	for id2 in done:
		INSTANCE.core(self).actions.biz_box_in(id2)
	PALLET.fetching = fetching


## The camp is the start of the line, not a town stop in geo_data. Use the
## Karosa's front door and the actual pavement, including on a rotated road.
static func _camp_stop(street: Node, fallback: Vector3) -> Vector3:
	if street == null:
		return fallback
	return street.bus_stop_pose() * Vector3(BUS.WIDTH * 0.5, 0.04, (BUS.DOOR_Z.x + BUS.DOOR_Z.y) * 0.5)


static func _queue_slot(street: Node, stop: Vector3, road: Vector3, i: int) -> Vector3:
	if street == null:
		return waiting_spot(stop, road, i)
	var row := i / 2
	var side := 2.95 + (i % 2) * 1.18
	var stagger := 0.13 if (i % 4) in [0, 3] else -0.13
	return street.at_stop(3.1 - row * 0.87 + stagger, side) + Vector3.UP * (0.08 if row < 8 else 0.04)


## From the camp gate along the verge to the path behind the bus shelter.
static func _approach(street: Node, i: int) -> PackedVector3Array:
	if street == null:
		return PackedVector3Array()
	var lane := 0.32 if i % 2 else -0.32
	var edge: Vector3 = street.stop_east() * (1.8 + lane) + Vector3.UP * 0.04
	return PackedVector3Array([street.point(1) + edge, street.point(2) + edge,
		street.at_stop(-11.4, 3.3 + lane) + Vector3.UP * 0.04, street.at_stop(-4.2, 3.05 + lane) + Vector3.UP * 0.04])


func _way(cache: String, sr: Node, a: Vector3, b: Vector3) -> PackedVector3Array:
	if not _ways.has(cache):
		_ways[cache] = sr.way(a, b)
	return _ways[cache]


static func _len(path: PackedVector3Array) -> float:
	var d := 0.0
	for i in range(1, path.size()):
		d += path[i - 1].distance_to(path[i])
	return d


## The point `k` (0..1) of the way along `path`, and the way it goes there.
static func _along(path: PackedVector3Array, k: float) -> Array:
	var d := _len(path) * clampf(k, 0.0, 1.0)
	for i in range(1, path.size()):
		var seg := path[i - 1].distance_to(path[i])
		if d <= seg or i == path.size() - 1:
			var t := 0.0 if seg < 0.001 else clampf(d / seg, 0.0, 1.0)
			return [path[i - 1].lerp(path[i], t), path[i] - path[i - 1]]
		d -= seg
	return [path[path.size() - 1] if path.size() > 0 else Vector3.ZERO, Vector3.FORWARD]


func _draw(delta: float) -> void:
	var m := _main()
	var world: Node3D = m.get("_world_3d") if m != null else null
	if world == null:
		BUSINESS.arriving = {}
		return
	var walking := _now_walking(_hour())
	# Only a physical box run takes a hand away from their post.
	var arriving := {}
	for w in walking:
		if bool(w.get("away", false)):
			# Gone to fetch a box: not at their place meanwhile.
			arriving[str(w["id"]).trim_suffix("/box")] = true
	BUSINESS.arriving = arriving
	var seen := {}
	_view += delta
	var view_now := _view >= 1.0 / 12.0
	if view_now:
		_view = 0.0
	var cam := world.get_viewport().get_camera_3d() if world.is_inside_tree() else null
	for w in walking:
		var id := str(w["id"])
		seen[id] = true
		var spr: Sprite3D = _figs.get(id, null)
		if spr == null or not is_instance_valid(spr):
			spr = _make(str(w["slug"]))
			world.add_child(spr)
			_figs[id] = spr
		var r := _along(w["path"], float(w["k"]))
		var at: Vector3 = r[0]
		var dir: Vector3 = r[1]
		if not bool(w.get("standing", false)):
			# The step bob, twelve times a second.
			var ph := floorf((_t + float(absi(hash(id)) % 100) * 0.01) * 12.0) / 12.0
			at.y += absf(sin(ph * TAU * BOB_HZ * 0.5)) * 0.04
		var stride := spr.position.distance_to(at)
		spr.position = at
		_carry_box(id, at, bool(w.get("box", false)), world, cam)
		if spr.has_meta("doom"):
			var d: DOOM = spr.get_meta("doom")
			var idle := bool(w.get("standing", false))
			d.set_anim("stand" if idle else "walk")
			if idle:
				d.idle_at(_t + float(absi(hash(id)) % 10))
			else:
				d.advance(minf(stride, 0.45))
			d.face(dir)
			if view_now and cam != null:
				d.show(cam.global_position)
	for id in _figs.keys():
		if not seen.has(id):
			if is_instance_valid(_figs[id]):
				(_figs[id] as Node).queue_free()
			_figs.erase(id)
	for id2 in _carried.keys():
		if not seen.has(id2):
			if is_instance_valid(_carried[id2]):
				(_carried[id2] as Node).queue_free()
			_carried.erase(id2)


## The box in a hand's arms on the way back from the pallet: at their chest, a little toward
## your eye (in front of their picture).
func _carry_box(id: String, at: Vector3, on: bool, world: Node3D, cam: Camera3D) -> void:
	var m: MeshInstance3D = _carried.get(id, null)
	if not on:
		if m != null and is_instance_valid(m):
			m.visible = false
		return
	if m == null or not is_instance_valid(m):
		m = MeshInstance3D.new()
		m.name = "CarriedBox"
		var bm := BoxMesh.new()
		bm.size = BOX_SIZE
		m.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(1.4, 1.4, 1.4)
		if ResourceLoader.exists(PALLET.BOX_TEX):
			mat.albedo_texture = load(PALLET.BOX_TEX)
		m.material_override = mat
		world.add_child(m)
		_carried[id] = m
	var toward := Vector3.ZERO
	if cam != null:
		toward = cam.global_position - at
		toward.y = 0.0
		toward = toward.normalized() * 0.28 if toward.length() > 0.01 else Vector3.ZERO
	m.visible = true
	m.global_position = at + Vector3(0, 1.0, 0) + toward


func _exit_tree() -> void:
	BUSINESS.arriving = {}


func _make(slug: String) -> Sprite3D:
	var s := Sprite3D.new()
	s.name = "Commuter_" + slug
	s.add_to_group("gate_users")
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	s.pixel_size = PERSON_M / 128.0
	var set := DOOM.set_of(slug)
	if not set.is_empty():
		DOOM.new(s, set, PERSON_M * float(set.get("h", 128)) / 128.0)
	else:
		var t := CREW.tex(slug)
		s.texture = t
		if t != null:
			s.offset = Vector2(0, float(t.get_height()) * 0.5)
	return s
