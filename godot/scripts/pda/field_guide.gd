extends RefCounted

## Each warden keeps one pin. Only IDs from today's shared board bind to a live
## job. Picking a point on the paper map is independent of the job list.
const INSTANCE := preload("res://scripts/instance/instance.gd")
const BUSINESS := preload("res://core/systems/business_rules.gd")
const GEO := preload("res://scripts/geo/geo_data.gd")
const PLAN := preload("res://scripts/ui/camp_plan.gd")

var live := {}
var news: Array = []
var target := {}
var route := PackedVector3Array()
var _last_cell := Vector2i(-999, -999)
var _last_goal := Vector2i(-999, -999)
var _again := 0
var _on_street := false
var _office_node: Node3D
var _main: Node


func _desk() -> Vector3:
	if not is_instance_valid(_office_node):
		_office_node = _main.find_child("MainBuilding", true, false) as Node3D
	if _office_node == null:
		return _main.grid_manager.grid_to_world(INSTANCE.guests(_main).get_gate_coord())
	return _office_node.to_global(_office_node.get_meta("interaction_target_local", Vector3.ZERO))


func place(c: Vector2i, fp := Vector2i.ONE) -> Vector3:
	var grid = _main.grid_manager
	var tile = grid.get_tile(c)
	var node: Node = tile.occupant if tile != null else null
	while node != null and not node.has_meta("grid_origin") and not node.has_meta("interaction_target_local"):
		node = node.get_parent()
	if node is Node3D:
		if node.has_meta("interaction_target_local"):
			return node.to_global(node.get_meta("interaction_target_local"))
		fp = node.get_meta("grid_footprint", fp)
	return grid.get_footprint_center(c, fp)


func _detail(row: Dictionary, detail: String) -> String:
	var who := str(row.get("who", ""))
	if who != "":
		var name := tr("Warden") if who == "@" else (tr("On shift") if who == "~" else who.capitalize())
		detail = _join(detail, name)
	return detail


func _join(first: String, second: String) -> String:
	return second if first == "" else first if second == "" else first + " / " + second


func _entry(row: Dictionary) -> Dictionary:
	var id := str(row.id)
	var title := tr(str(row.get("title", row.word)))
	var detail := tr(str(row.get("detail", "")))
	var pos: Vector3 = row.get("pos", Vector3.INF)
	var key := id.substr(1).rstrip("lr")
	var kind := str(row.kind)
	var n := int(row.get("n", 0))
	if id == "vboxes":
		pos = _main.grid_manager.grid_to_world(INSTANCE.guests(_main).get_gate_coord())
		detail = tr("Barrier")
	elif row.cat in ["desk", "people"]:
		pos = _desk()
		detail = tr("Office")
		if row.has("face"):
			title = _join(str(row.face).capitalize(), title)
	elif key.contains(":") and row.cat in ["biz", "stock", "work", "day"]:
		var c := PLAN._parse(key)
		pos = place(c)
		if row.cat == "stock":
			detail = _join(tr("Low stock"), title)
			title = tr(str(row.get("site", "")))
		elif row.cat == "biz":
			detail = tr("Waiting for service")
		elif row.has("fix"):
			detail = tr("Broken down")
		elif kind == "wood":
			detail = tr("Bonfire")
		else:
			detail = tr("Make up" if kind == "bed" else "To clean")
		if row.has("wanted"):
			detail = _join(tr("Booked"), detail)
	if n > 0:
		title += " (%d)" % n
	detail = _detail(row, detail)
	return {"id": id, "title": title, "detail": detail, "pos": pos,
		"left": float(row.get("left", -1.0)), "fix": str(row.get("fix", "")), "stage": kind,
		"icon": "fix" if row.has("fix") and row.cat == "work" else kind,
		"group": "now" if str(row.get("who", "")) == "" else "taken", "when": "", "note": detail}


func _arrival(a: Dictionary) -> Dictionary:
	var here := bool(a.at_gate)
	var head := tr("Reception") if here else tr("On the way")
	var mins := int(a.patience_left if here else a.minutes)
	var rooms: Array[String] = []
	for room in a.rooms:
		rooms.append(tr(str(room.label)))
	var beds := ", ".join(rooms)
	var detail := _detail(a, _join("%s %d min" % [head, mins], beds))
	return {"id": "guest:%d" % int(a.id), "title": "%s (%d)" % [str(a.name), int(a.party_size)],
		"detail": detail, "pos": _desk(), "stage": head, "icon": "guest", "left": -1.0,
		"group": "coming" if not here else "now" if str(a.get("who", "")) == "" else "taken",
		"when": "" if here else "%d min" % mins, "note": detail if here else beds}


func _delivery(id: String, row: Dictionary) -> Dictionary:
	var at_desk := str(row.icon) in ["note", "parcel"]
	var detail := tr("Reception") if at_desk else tr("On the way")
	if row.has("tomorrow"):
		detail = tr("Tomorrow")
	elif row.has("today"):
		detail = tr("Today")
	var who := str(row.get("who", ""))
	return {"id": id, "title": tr("Post" if id == "post" else "Wholesaler"),
		"detail": _detail(row, detail), "pos": _desk(), "stage": detail, "left": float(row.left),
		"icon": str(row.icon), "group": "coming" if not at_desk else "now" if who == "" else "taken",
		"when": detail if row.has("tomorrow") or row.has("today") else "", "note": _detail(row, "")}


## Keep unread state across changes to the countdown or the number of people.
## The courier reaching the desk, or making a cleaned bed, is a new stage. What somebody on
## shift sees to from the start is on the board and says nothing (22. 12.); left to the warden
## later it is news then, once. `news`: what the last sync brought, the most pressing first.
func sync(main: Node, rows: Array, arrivals: Array, post: Dictionary, van: Dictionary, now: String) -> bool:
	_main = main
	var entries: Array = []
	for a in arrivals:
		if a.at_gate:
			entries.append(_arrival(a))
	for row in rows:
		entries.append(_entry(row))
	if not post.is_empty():
		entries.append(_delivery("post", post))
	if not van.is_empty():
		entries.append(_delivery("van", van))
	for a in arrivals:
		if not a.at_gate:
			entries.append(_arrival(a))
	news = []
	var next := {}
	for item in entries:
		var old: Dictionary = live.get(item.id, {})
		var moved: bool = old.get("stage") != item.stage
		var told: bool = old.get("told", false) and not moved
		var tell: bool = not told and item.group != "taken"
		item["told"] = told or tell
		item["read"] = not tell and (moved or old.get("read", false))
		item["at"] = now if moved or tell else old.at
		if tell:
			news.append(item)
		next[item.id] = item
	news.sort_custom(func(a, b): return a.group == "now" and b.group != "now")
	live = next
	if target.has("supply"):
		if resolve(str(target.supply)).is_empty():
			clear()
	elif target.get("id", "") != "":
		var update: Dictionary = live.get(target.id, {})
		if update.is_empty() or not update.pos.is_finite():
			clear()
		else:
			_follow(update, str(target.get("message", "")))
	if not target.is_empty():
		_trace()
	return not news.is_empty()


## A repair can be announced by its site before the board assigns its row.
## Receipts and other permanent destinations do not count as live work.
func live_entry(link: String) -> Dictionary:
	if live.has(link):
		return live[link]
	if link.begins_with("fix:"):
		for item in live.values():
			if item.get("fix", "") == link.substr(4):
				return item
	return {}


func resolve(link: String) -> Dictionary:
	var current := live_entry(link)
	if not current.is_empty():
		return current
	if link.begins_with("supply:") and is_instance_valid(_main):
		# A receipt outlives the shortage. Only the original kind of
		# business at the original door can answer it.
		var kind := link.get_slice(":", 1)
		var key := link.substr(kind.length() + 8)
		var sites: Dictionary = INSTANCE.core(_main).get_state().biz.get("sites", {})
		if not BUSINESS.KINDS.has(kind) or str(sites.get(key, {}).get("kind", "")) != kind:
			return {}
		var at := PLAN._parse(key)
		var tile = _main.grid_manager.get_tile(at)
		if tile == null or not is_instance_valid(tile.occupant):
			return {}
		return {"id": "", "supply": link, "pos": place(at), "title": tr(str(BUSINESS.KINDS[kind].name)), "detail": tr("Goods")}
	if link == "desk" and is_instance_valid(_main):
		return {"id": "", "pos": _desk(), "title": tr("Office"), "detail": tr("Reception")}
	return {}


## Remember where Back goes on this selection alone. Never annotate
## the source row or reset the route cache for each clock update.
func _follow(entry: Dictionary, message: String) -> void:
	target = entry
	if message != "":
		target = entry.duplicate()
		target["message"] = message


func pin(entry: Dictionary, message := "") -> void:
	if not entry.is_empty() and entry.pos.is_finite():
		_follow(entry, message)
		_again = 0
		_trace()


func clear() -> void:
	target = {}
	route.clear()


func _trace() -> void:
	var player = _main.get("_player")
	if not is_instance_valid(player):
		return
	var start: Vector3 = player.global_position
	if target.has("door"):
		var trip = _main._interior_manager.town_trip()
		if trip != null and is_instance_valid(trip._town):
			target.pos = trip._town.spots.get(str(target.door) + "_door", target.pos)
	var finish: Vector3 = target.pos
	var from: Vector2i = _main.grid_manager.world_to_grid(start)
	var to: Vector2i = _main.grid_manager.world_to_grid(finish)
	_again -= 1
	if _again > 0 and from == _last_cell and to == _last_goal:
		return
	_again = 5
	_last_cell = from
	_last_goal = to
	route.clear()
	_on_street = false
	if maxf(flat(start).length(), flat(finish).length()) > 120:
		var town = _main._interior_manager.town_trip()
		if town != null and town.in_village(start) and town.in_village(finish):
			route = town.pavement(start, finish)
			_on_street = true
			return
		_road(start, finish)
		return
	route = _footpath(start, finish)


func _footpath(start: Vector3, finish: Vector3) -> PackedVector3Array:
	for staff in _main.get_tree().get_nodes_in_group("staff_runtime"):
		if INSTANCE.core(staff) == INSTANCE.core(_main):
			# Player positions continuously change. Never fill the staff's route cache.
			return staff.way(start, finish, false)
	return PackedVector3Array([start, finish])


func _road(start: Vector3, finish: Vector3) -> void:
	var gate: Vector3 = _main.grid_manager.grid_to_world(INSTANCE.guests(_main).get_gate_coord())
	var leaving := flat(start).length() < 120 and start.z > gate.z
	var entering := flat(finish).length() < 120 and finish.z > gate.z
	if leaving:
		route = _footpath(start, gate)
	else:
		route.append(start)
	if flat(start).distance_to(flat(finish)) > 65:
		var a: Dictionary = GEO.nearest(start)
		var b: Dictionary = GEO.nearest(finish)
		if absf(float(a.s) - float(b.s)) > 35:
			route.append_array(GEO.line_path(a.s, b.s, 0, 14.0))
	if entering:
		route.append_array(_footpath(gate, finish))
	else:
		route.append(finish)


## Point around corners. Walk past a bend before the next one takes over.
func aim(eye: Vector3) -> Vector3:
	var end: Vector3 = target.pos
	if flat(eye).distance_to(flat(end)) > 5.0:
		var radius := 8.0 if not _on_street and flat(eye).length() > 120 else 3.2
		for i in range(1, route.size() - 1):
			if flat(eye).distance_to(flat(route[i])) > radius:
				return route[i]
	return end


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Match geo_data.gd. North is -Z and east is +X.
static func bearing(v: Vector3) -> float:
	return atan2(v.x, -v.z)
