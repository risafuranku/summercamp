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


func draw(r: Rect2, eye: Vector3, map) -> void:
	var trip = os.main._interior_manager.town_trip()
	if trip != null:
		os.button(Rect2(18, r.position.y + 1, r.size.x - 69, 13), "380" if street else GEO.TOWN, "street")
	if street and trip != null:
		_plan.draw(os, map, _places, trip, r, eye)
	else:
		_region(r, eye)
	var w := floorf(r.size.x * 0.49)
	os.button(Rect2(1, r.end.y - 15, w, 14), os.tr("Alerts"), "app:inbox")
	os.button(Rect2(w + 2, r.end.y - 15, w, 14), os.tr("Clear pin"), "clear", not os.guide.target.is_empty())


func _region(r: Rect2, eye: Vector3) -> void:
	var guide = os.guide
	var row := minf(18, floorf((r.size.y - 88) / maxf(1, _places.size())))
	var area := Rect2(2, r.position.y + 17, r.size.x - 4, r.size.y - 36 - row * _places.size())
	_frame = area.grow(-5)
	os.frame(area)
	os.text(5, area.position.y + 3, "380")
	var prev := _at(GUIDE.flat(_places[0].pos))
	for pt in GEO.route():
		var p := _at(pt)
		if p != prev:
			os.draw_line(prev, p, os.mid(), 3)
			os.draw_line(prev, p, os.ink(), 1)
			prev = p
	var y := area.end.y + 2
	var me := GUIDE.flat(eye)
	var current: Vector3 = guide.target.get("pos", Vector3.INF)
	for i in _places.size():
		var spot: Dictionary = _places[i]
		var xy := GUIDE.flat(spot.pos)
		var pin := _at(xy)
		var chosen: bool = current == spot.pos
		if i <= 3:
			os.fill(Rect2(pin - Vector2(2, 2), Vector2(5, 5)))
			os.fill(Rect2(pin - Vector2.ONE, Vector2(3, 3)), os.glass())
		var hit := "area:%d" % i
		# Stations have matching keys on the route and in the list. The town's
		# individual doors are too close to pick separately at this scale.
		if i <= 3:
			os.hit(hit, Rect2(pin - Vector2(4, 4), Vector2(9, 9)))
		var b := Rect2(2, y, r.size.x - 4, row - 1)
		var on: bool = chosen or os._hover == hit
		var color: Color = os.glass() if on else os.ink()
		if on:
			os.fill(b)
		else:
			os.hline(2, r.end.x - 2, b.end.y, os.mid())
		var d := "%d m" % roundi(me.distance_to(xy))
		var ty := y + floorf((row - 8) * 0.5)
		os.text(5, ty, os.clip(str(spot.title), r.size.x - 15 - os.text_w(d)), color)
		os.text_r(r.end.x - 5, ty, d, color)
		os.hit(hit, b)
		y += row
	if current.is_finite():
		var p := _at(GUIDE.flat(current))
		os.frame(Rect2(p - Vector2(4, 4), Vector2(9, 9)))
	var here := _at(me)
	for j in range(-2, 3):
		os.fill(Rect2(here.x - 2 + absi(j), here.y + j, 5 - 2 * absi(j), 1), os.ink() if os.blink() else os.mid())


func select(i: int) -> void:
	if i >= 0 and i < _places.size():
		os.guide.pin(_places[i])
		if _places[i].has("door") or _places[i].has("stop"):
			street = true
