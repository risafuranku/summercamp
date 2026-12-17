extends RefCounted

## The other wardens on foot in a place you walk about in (room_walk.gd's spots and ways: the
## reception, the corridor, a room): standing where they last went, walking when they walk
## ("walk" over Coop, town_trip keeps each one's spot), so you see them get there. The
## figures are REMOTE_PLAYERs fed with the walk's own positions.

const FIGURE = preload("res://scripts/coop/remote_player.gd")
const WALK = preload("res://scripts/town/room_walk.gd")
const SPEED := 1.25
const EYE := 1.6

var room
var spots: Dictionary = {}
var ways: Array = []
var start := ""
## id -> {"fig", "at" (feet), "path", "yaw", "then"}.
var mates: Dictionary = {}


func _init(p_room, p_spots: Dictionary, p_ways: Array, p_start: String) -> void:
	room = p_room
	spots = p_spots
	ways = p_ways
	start = p_start


func feet(spot: String) -> Vector3:
	var at: Vector3 = (spots.get(spot if spots.has(spot) else start, {}) as Dictionary).get("at", Vector3.ZERO)
	return Vector3(at.x, maxf(at.y - EYE, 0.0), at.z)


## Warden `id`'s figure, standing at `spot`, unless it is here already.
func put(id: int, fig, spot: String) -> void:
	if mates.has(id):
		var old = mates[id]["fig"]
		if old == fig:
			return
		# A quick return before the departing copy reached the door.
		if is_instance_valid(old):
			old.hide()
			old.queue_free()
	if not spots.has(spot):
		spot = start
	var at := feet(spot)
	var yaw := (spots[spot].get("rot", Vector3.ZERO) as Vector3).y
	var free := _make_space(id, at)
	if not free.is_empty():
		at = free.back()
	fig.manual = false
	mates[id] = {"fig": fig, "at": at, "path": [], "yaw": yaw, "then": Callable(), "eye": room._cam.position}
	_send(fig, at, 0.0, yaw)


## Two players often choose exactly the same spot. At a standstill, give
## the eye and the others room. Only step along the existing walkways.
func _clear(id: int, p: Vector3) -> bool:
	var eye: Vector3 = room._cam.position
	if p.distance_squared_to(eye - Vector3.UP * EYE) < 0.9 * 0.9:
		return false
	for peer in mates:
		if peer == id:
			continue
		var m: Dictionary = mates[peer]
		var at: Vector3 = m.at if m.path.is_empty() else m.path.back()
		if p.distance_squared_to(at) < 0.67 * 0.67:
			return false
	return true


func _make_space(id: int, at: Vector3) -> Array:
	if _clear(id, at):
		return []
	var from := _nearest(at)
	# If the shared spot has room beside it, leave the controls in plain view.
	for side in spots[from].get("beside", []):
		if _clear(id, side):
			return [side]
	var queue := [from]
	var paths := {}
	paths[from] = []
	var forward: Vector3 = -room._cam.basis.z
	var best := []
	var cost := INF
	while not queue.is_empty():
		var spot: String = queue.pop_front()
		var a := feet(spot)
		for way in ways:
			if not way.has(spot):
				continue
			var to: String = way[1] if way[0] == spot else way[0]
			if paths.has(to):
				continue
			var b := feet(to)
			var length := a.distance_to(b)
			# Along a long corridor there is space between the doors too.
			for i in range(1, ceili(length) + 1):
				var p := a.move_toward(b, float(i))
				if not _clear(id, p):
					continue
				var facing := (p - at).normalized().dot(forward)
				# Prefer a shoulder at the side of the view to a back in the middle.
				var score := at.distance_to(p) + absf(facing - 0.76) * 2.0
				if score < cost:
					cost = score
					best = paths[spot] + [p]
			paths[to] = paths[spot] + [b]
			if b.distance_to(at) < minf(3.0, cost):
				queue.append(to)
	return best


func _send(fig, at: Vector3, speed: float, yaw: float) -> void:
	var floor3: Node3D = room._root
	var facing: Vector3 = floor3.global_basis * Vector3(-sin(yaw), 0.0, -cos(yaw))
	fig.push_state({"p": floor3.to_global(at) - Vector3.UP * FIGURE.FEET_Y,
		"v": speed, "y": atan2(-facing.x, -facing.z)})


## Warden `id` has set off to `spot`: along the ways.
func walk(id: int, spot: String) -> void:
	var m: Dictionary = mates.get(id, {})
	if m.is_empty() or not spots.has(spot):
		return
	var legs: Array = WALK.route(spots, ways, _nearest(m["at"]), spot)
	var path: Array = []
	for s in legs:
		path.append(feet(str(s)))
	m["path"] = path
	m["eye"] = Vector3.INF


## Warden `id` walks these points and then `then` (they are gone).
func leave(id: int, path: Array, then: Callable) -> void:
	var m: Dictionary = mates.get(id, {})
	if m.is_empty():
		return
	m["path"] = path
	m["then"] = then


func _nearest(at: Vector3) -> String:
	var best := start
	var d := 1e9
	for k in spots:
		var dd := feet(str(k)).distance_to(at)
		if dd < d:
			d = dd
			best = str(k)
	return best


func tick(delta: float) -> void:
	for id in mates.keys():
		var m: Dictionary = mates[id]
		var fig = m["fig"]
		if fig == null or not is_instance_valid(fig):
			mates.erase(id)
			continue
		var at: Vector3 = m["at"]
		var path: Array = m["path"]
		var v := 0.0
		if path.is_empty() and not m.then.is_valid() and not (room.walker != null and room.walker.busy):
			var eye: Vector3 = room._cam.position
			if eye.distance_squared_to(m.eye) > 0.01:
				m.eye = eye
				path = _make_space(int(id), at)
				m.path = path
		if not path.is_empty():
			var to: Vector3 = path[0]
			var way := to - at
			var step := SPEED * delta
			if way.length() <= step:
				at = to
				path.pop_front()
			else:
				at += way.normalized() * step
				m["yaw"] = atan2(-way.x, -way.z)
			v = SPEED
		m["at"] = at
		_send(fig, at, v, float(m["yaw"]))
		var then: Callable = m["then"]
		if path.is_empty() and then.is_valid():
			mates.erase(id)
			then.call()
