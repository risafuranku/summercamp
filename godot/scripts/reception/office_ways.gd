extends RefCounted

## On foot about the reception building: its places and the corners between them, one map of
## it for your own eyes (reception_extras.gd) and for the other wardens' figures
## (interior_manager.gd). From any place you go to any other, the short way round the counter
## and never through it (Richard 23. 12. 2026: „v recepci nemůžu jít od okna k počítači,
## k oknu s lavičkou“: every walk had a list of points of its own, and there were none between
## the windows).
##
## The points are room space on the floor (x, z). A figure behind the counter keeps out of your
## eyes, at your back: FIGURE has where, when it is not where your own eyes would be.

const WALK_PATH = preload("res://scripts/ui/walk_path.gd")
const BACK_ROOM = preload("res://scripts/reception/back_room.gd")
const STORE_ROOM = preload("res://scripts/reception/store_room.gd")

const EYE := {
	"office": Vector2(0.0, 1.15), "chair": Vector2(-1.0, 1.42),
	"gap": Vector2(1.0, 0.98), "side": Vector2(1.8, 1.34),
	# Round the counter's right end (its left one butts onto the low desk with the PC).
	"end": Vector2(1.95, 0.62), "front": Vector2(1.86, -0.75), "hall": Vector2(0.4, -1.15),
	"bench": Vector2(-1.05, -1.45), "way_out": Vector2(1.72, -1.9),
	"room_door": Vector2(-1.05, 1.26), "room_sill": Vector2(-2.15, 1.28),
	"back": Vector2(BACK_ROOM.STAND.x, BACK_ROOM.STAND.z), "back_window": Vector2(-3.9, -1.4),
	"store_door": Vector2(0.12, 1.85), "store_sill": Vector2(0.0, 2.55),
	"store": Vector2(STORE_ROOM.STAND.x, STORE_ROOM.STAND.z),
	# Where only a figure is: at the check-in desk, on the phone, reading the board, at the PC.
	"desk": Vector2(1.15, 0.74), "phone": Vector2(1.42, 0.8), "board": Vector2(1.98, -0.45), "pc": Vector2(-1.45, 0.84),
}
const FIGURE := {
	"office": Vector2(-0.9, 1.75), "gap": Vector2(0.85, 1.85), "room_door": Vector2(-1.25, 1.3),
	"back": Vector2(-4.3, 1.85), "store_door": Vector2(0.0, 1.95), "store": Vector2(-0.3, 3.95),
}
## The places in the office itself: from one to another of them a figure walks.
const IN_OFFICE := ["office", "pc", "desk", "phone", "side", "board", "bench"]
const LINKS := [
	["office", "gap"], ["office", "chair"], ["office", "room_door"], ["office", "store_door"], ["office", "side"],
	["side", "chair"], ["side", "room_door"], ["side", "store_door"], ["gap", "side"], ["gap", "end"], ["gap", "chair"], ["gap", "room_door"], ["gap", "store_door"],
	["side", "end"], ["end", "front"], ["front", "hall"], ["front", "way_out"], ["hall", "bench"], ["hall", "way_out"],
	["chair", "room_door"], ["chair", "store_door"], ["store_door", "room_door"],
	["room_door", "room_sill"], ["room_sill", "back"], ["back", "back_window"],
	["store_door", "store_sill"], ["store_sill", "store"],
	["desk", "gap"], ["phone", "gap"], ["desk", "end"], ["phone", "end"], ["phone", "side"], ["board", "end"], ["board", "front"],
	["pc", "office"], ["pc", "room_door"], ["pc", "store_door"],
]
## The eyes' height under way (a place has its own), and how the head is held.
const EYE_Y := 1.48
const EYE_DOWN := -0.05
## A walk's seconds: setting off, and what each metre costs (a turn on the way is told in
## metres too, WALK_PATH.cost).
const SET_OFF_SEC := 0.95
const METRE_SEC := 0.29


## The names from `from` to `to`, both with it.
static func way(from: String, to: String, points: Dictionary = EYE) -> Array:
	var far := {from: 0.0}
	var before := {}
	var open: Array = [from]
	while not open.is_empty():
		open.sort_custom(func(a, b) -> bool: return far[a] < far[b])
		var at: String = open.pop_front()
		if at == to:
			break
		for link in LINKS:
			if at not in link:
				continue
			var next: String = link[1] if link[0] == at else link[0]
			var d: float = far[at] + _at(at, points).distance_to(_at(next, points))
			if d < float(far.get(next, INF)):
				far[next] = d
				before[next] = at
				if next not in open:
					open.append(next)
	var out: Array = [to]
	while out[0] != from:
		if not before.has(out[0]):
			return [from, to]
		out.push_front(before[out[0]])
	return out


static func _at(place: String, points: Dictionary) -> Vector2:
	return points.get(place, EYE[place])


## The walk of your own eyes there for WALK_PATH.play: past each corner the head is already
## turned to where the way goes on. `names`: the corners, as way() gives them.
static func keys(eye: Camera3D, names: Array, end_pos: Vector3, end_rot: Vector3) -> Array:
	var out: Array = [{"pos": eye.position, "rot": eye.rotation}]
	for i in range(1, names.size() - 1):
		var here: Vector2 = EYE[names[i]]
		var came := here - Vector2(out[-1]["pos"].x, out[-1]["pos"].z)
		var goes: Vector2 = (EYE[names[i + 1]] as Vector2) - here
		var ahead := came.normalized() * 0.4 + goes.normalized() * 0.6
		out.append({"pos": Vector3(here.x, EYE_Y, here.y), "rot": Vector3(EYE_DOWN, atan2(-ahead.x, -ahead.y), 0.0)})
	out.append({"pos": end_pos, "rot": end_rot})
	return out


static func seconds(walk: Array) -> float:
	return SET_OFF_SEC + METRE_SEC * WALK_PATH.cost(walk)


## Where another warden's figure stands at `place`, on the floor.
static func figure(place: String) -> Vector3:
	var p := _at(place, FIGURE)
	return Vector3(p.x, 0.0, p.y)


## The floor under a figure from one place to another.
static func figure_way(from: String, to: String) -> Array:
	return way(from, to, FIGURE).map(func(n: String) -> Vector3: return figure(n))


## The same from wherever in the office it is now: straight there, or in at the nearest corner
## it has a clear way to; `spot` at the end.
static func figure_from(at: Vector3, to: String, spot: Vector3) -> Array:
	if _clear(at, spot):
		return [at, spot]
	var best: Array = []
	var best_d := INF
	for n in ["office", "gap", "end", "front", "hall", "side", "room_door", "store_door"]:
		if not _clear(at, figure(n)):
			continue
		var rest := figure_way(n, to)
		rest[-1] = spot
		var d := at.distance_to(rest[0])
		for i in range(1, rest.size()):
			d += (rest[i] as Vector3).distance_to(rest[i - 1])
		if d < best_d:
			best_d = d
			best = rest
	var out: Array = [at]
	for p in best:
		# (No step of nothing: it stands at the way's own corner.)
		if (out[-1] as Vector3).distance_to(p) > 0.05:
			out.append(p)
	return out


## The counter and the low desk with the PC, a body's width round them; and how near your own
## place behind the counter nobody walks (your eyes are there).
const COUNTER := Rect2(-2.5, -0.35, 4.35, 0.95)
const YOUR_ROOM := 0.44


static func _clear(a: Vector3, b: Vector3) -> bool:
	var from := Vector2(a.x, a.z)
	var to := Vector2(b.x, b.z)
	if Geometry2D.get_closest_point_to_segment(EYE["office"], from, to).distance_to(EYE["office"]) < YOUR_ROOM:
		return false
	var c := [COUNTER.position, Vector2(COUNTER.end.x, COUNTER.position.y), COUNTER.end, Vector2(COUNTER.position.x, COUNTER.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(from, to, c[i], c[(i + 1) % 4]) != null:
			return false
	return true
