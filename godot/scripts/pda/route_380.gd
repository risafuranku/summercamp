extends RefCounted

## The line 380 strip map, in the same world coordinates as the walking
## compass. The road and stop locations come from the playable land.
const GEO = preload("res://scripts/geo/geo_data.gd")
const INSTANCE = preload("res://scripts/instance/instance.gd")
const GUIDE = preload("res://scripts/pda/field_guide.gd")

var os
var _places: Array = []
var _frame := Rect2()
var street := false
var _plan = preload("res://scripts/town/liblice_plan.gd").new()


func open() -> void:
	var trip = os.main._interior_manager.town_trip()
	var gate: Vector3 = os.main.grid_manager.grid_to_world(INSTANCE.guests(os.main).get_gate_coord())
	_places = [{"title": os.tr("Camp gate"), "pos": gate}]
	street = false
	if trip != null:
		_places.append_array(trip.landmarks())
		var target: Dictionary = os.guide.target
		street = trip.in_village(os.main._player.global_position) and (target.is_empty() or trip.in_village(target.pos))
	for p in _places:
		p["id"] = ""
		p["area"] = true
		p["detail"] = "380"


func _at(p: Vector2) -> Vector2:
	var uv := ((p - Vector2(-110, -1130)) / Vector2(1810, 1190)).clamp(Vector2.ZERO, Vector2.ONE)
	return (_frame.position + uv * _frame.size).round()


## Drawn in `r`; the place to write under it: the one under the stylus, else the chosen.
func draw(r: Rect2, eye: Vector3, map) -> Dictionary:
	var trip = os.main._interior_manager.town_trip()
	if street and trip != null:
		return _plan.draw(os, map, _places, trip, r, eye)
	return _region(r, eye)


## The road with its stops: the town's own doors are on its street plan.
const STOPS := 4
const NAMES_W := 34


func _region(r: Rect2, eye: Vector3) -> Dictionary:
	# The road keeps to the left: the names stand at the right of their stops.
	_frame = Rect2(r.position + Vector2(8, 13), r.size - Vector2(8 + NAMES_W, 26))
	os.frame(r)
	var prev := _at(GUIDE.flat(_places[0].pos))
	var road := PackedVector2Array([prev])
	for pt in GEO.route():
		var p := _at(pt)
		if p != prev:
			road.append((p + prev) * 0.5)
			road.append(p)
			os.draw_line(prev, p, os.mid(), 3)
			os.draw_line(prev, p, os.ink(), 1)
			prev = p
	var current: Vector3 = os.guide.target.get("pos", Vector3.INF)
	var shown := {}
	var tags: Array[Rect2] = []
	var pins: Array = []
	var at_pins: Array = _places.slice(0, STOPS).map(func(p): return _at(GUIDE.flat(p.pos)))
	for i in mini(STOPS, _places.size()):
		var spot: Dictionary = _places[i]
		var pin := _at(GUIDE.flat(spot.pos))
		var hit := "area:%d" % i
		var hover: bool = os._hover == hit
		var on: bool = hover or current == spot.pos
		if hover or (on and shown.is_empty()):
			shown = spot
		# (What is at the stop stands in the bar under the map.)
		var name: String = os.clip(str(spot.title).get_slice(" / ", 0), r.size.x * 0.62)
		var tag := _free_tag(pin, Vector2(os.text_w(name) + 5, 11), r.grow(-2), road, tags, at_pins)
		tags.append(tag)
		os.fill(tag, os.ink() if on else os.glass())
		os.text_c(tag, name, os.glass() if on else os.ink())
		os.hit(hit, tag)
		pins.append([hit, pin, on])
	# Over the names: a stop is picked on the road as well as by its name.
	for p in pins:
		os.fill(Rect2(p[1] - Vector2(3, 3), Vector2(7, 7)))
		os.fill(Rect2(p[1] - Vector2.ONE * (1 if p[2] else 2), Vector2.ONE * (3 if p[2] else 5)), os.glass())
		os.hit(p[0], Rect2(p[1] - Vector2(5, 5), Vector2(11, 11)))
	if current.is_finite():
		var at := _at(GUIDE.flat(current))
		os.frame(Rect2(at - Vector2(5, 5), Vector2(11, 11)))
	var here := _at(GUIDE.flat(eye))
	for j in range(-3, 4):
		os.fill(Rect2(here.x - 3 + absi(j), here.y + j, 7 - 2 * absi(j), 1), os.ink() if os.blink() else os.mid())
	if shown.is_empty() and current.is_finite():
		return os.guide.target
	return shown


## At the right of its pin, over it where the road goes on to the right, else at the left.
func _free_tag(pin: Vector2, size: Vector2, inside: Rect2, road: PackedVector2Array, tags: Array[Rect2], pins: Array) -> Rect2:
	var best := Rect2(pin, size)
	var least := INF
	var tries := [Vector2(6, -5), Vector2(-5, -17), Vector2(-6 - size.x, -5), Vector2(6, 3), Vector2(6, -13), Vector2(-5, 7)]
	for i in tries.size():
		var tried := Rect2((pin + tries[i]).clamp(inside.position, inside.end - size), size)
		var cost := i * 0.5
		for t in tags:
			cost += 100.0 * float(t.intersects(tried))
		for p in pins:
			cost += 100.0 * float(tried.intersects(Rect2(p - Vector2(4, 4), Vector2(9, 9))))
		for n in road.size():
			cost += float(tried.has_point(road[n]))
		if cost < least:
			least = cost
			best = tried
	return best


func select(i: int) -> void:
	if i >= 0 and i < _places.size():
		os.guide.pin(_places[i])
		if _places[i].has("door") or _places[i].has("stop"):
			street = true
