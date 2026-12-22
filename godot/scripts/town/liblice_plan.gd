extends RefCounted

## A north-up street inset. Points, doors and bearings use world coordinates,
## the same as the player's camera. One LCD pixel covers roughly a metre.
var _box := Rect2()
var _scale := 1.0
var _center := Vector2.ZERO
var _village := Transform3D()
var _os
var _ink: Color
var _paper: Color
var _pale: Color
var _mid: Color


func _world(v: Vector3) -> Vector2:
	return (_box.get_center() + (Vector2(v.x, v.z) - _center) * _scale).round()


func _street(x: float, z: float) -> Vector2:
	return _world(_village * Vector3(x, 0, z))


func _building(x: float, z: float, w: float, h: float, primary := false) -> void:
	var points := PackedVector2Array()
	for sign_pair in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := _street(x + sign_pair.x * w * 0.5, z + sign_pair.y * h * 0.5)
		if not _box.grow(-1).has_point(p):
			return
		points.append(p)
	_os.draw_colored_polygon(points, _ink if primary else _mid)
	var a := points[0].lerp(points[3], 0.5)
	var b := points[1].lerp(points[2], 0.5)
	_os.draw_line(a.lerp(b, 0.18), a.lerp(b, 0.82), _paper if primary else _pale, 1)


func _ground(trip) -> void:
	_os.fill(_box, _paper)
	var village = trip._town
	var spots: Dictionary = village.spots if is_instance_valid(village) else {}
	# Main street, kerbs, the bend behind the chapel and the mill pond.
	var a := _street(-120, 0)
	var b := _street(75, 0)
	var w := maxf(4, roundf(7 * _scale))
	_os.draw_line(a, b, _mid, w + 2)
	_os.draw_line(a, b, _pale, w)
	for k in range(-119, 72, 8):
		_os.draw_line(_street(k, 0), _street(k + 3, 0), _mid, 1)
	var lane: Array = spots.get("side_street", [])
	for i in range(1, lane.size()):
		var p := _street(lane[i - 1].x, lane[i - 1].z)
		var q := _street(lane[i].x, lane[i].z)
		if _box.grow(-3).has_point(p) and _box.grow(-3).has_point(q):
			_os.draw_line(p, q, _pale, maxf(2, 5 * _scale))
	for house in spots.get("houses", []):
		_building(house.at.x, house.at.z, house.size.x, house.size.z)
	_building(-24, 15, 22, 9, true)
	_building(-26.4, -15.4, 8, 12, true)
	_building(-6, -15, 15, 10, true)
	_building(16, -15.5, 11.5, 10, true)
	_building(48, 13, 14, 8)
	_building(48, 22, 10, 6, true)
	var pond := _street(8, 20)
	var width := roundf(4 * _scale)
	var height := roundf(6 * _scale)
	_os.fill(Rect2(pond - Vector2(width, height), Vector2(width, height) * 2), _mid)
	for j in [-2, 1]:
		_os.fill(Rect2(pond.x + j - 1, pond.y + j, 3, 1), _paper)
	for v in [Vector2(-4, 12), Vector2(8, 10), Vector2(17, 15), Vector2(16, 24), Vector2(26, 10), Vector2(-14, -30), Vector2(-20, -33)]:
		var p := _street(v.x, v.y)
		_os.fill(Rect2(p - Vector2.ONE, Vector2(3, 3)), _mid)
		_os.fill(Rect2(p.x, p.y + 2, 1, 1), _ink)
	_os.frame(_box.grow(1))


func _trace(eye: Vector3, guide) -> void:
	var prev := _world(eye)
	var gap := 0.0
	for i in range(1, guide.route.size()):
		var p := _world(guide.route[i])
		var distance := prev.distance_to(p)
		while gap < distance:
			var dot := prev.move_toward(p, gap).round()
			if _box.grow(-2).has_point(dot):
				_os.fill(Rect2(dot - Vector2.ONE, Vector2(3, 3)), _paper)
				_os.fill(Rect2(dot, Vector2(2, 2)), _ink)
			gap += 4
		gap -= distance
		prev = p


## Drawn in `r`; the place to write under it: the one under the stylus, else the chosen, else
## the stop home. The doors have the whole of it, the street runs on past its edges.
func draw(os, map, places: Array, trip, r: Rect2, eye: Vector3) -> Dictionary:
	_os = os
	_ink = os.ink()
	_mid = os.mid()
	_paper = os.glass()
	_pale = _paper.lerp(_ink, 0.2)
	_box = r.grow(-1)
	_village = trip.village_frame()
	# As close as every door, the stop and the warden allow.
	var around := Rect2()
	for item in places:
		if item.has("door") or item.has("stop"):
			var at_door := Vector2(item.pos.x, item.pos.z)
			around = around.expand(at_door) if around.position != Vector2.ZERO else Rect2(at_door, Vector2.ZERO)
	if trip.in_village(eye):
		around = around.expand(Vector2(eye.x, eye.z))
	around = around.grow(9)
	_center = around.get_center()
	_scale = minf(_box.size.x / around.size.x, _box.size.y / around.size.y)
	_ground(trip)
	var guide = os.guide
	var selected: int = -1
	var hover: int = -1
	var stop := -1
	var at: Vector3 = guide.target.get("pos", Vector3.INF)
	var inside: bool = trip.in_village(eye)
	if inside and at.is_finite() and trip.in_village(at):
		_trace(eye, guide)
	for i in places.size():
		var item: Dictionary = places[i]
		if not item.has("door") and not item.has("stop"):
			continue
		var point := _world(item.pos)
		var is_stop := item.has("stop")
		if is_stop:
			stop = i
		var title: String = "380" if is_stop else os.tr("Kiosk") if item.door == "kiosk" else item.title
		var id := "area:%d" % i
		var active: bool = at == item.pos or (item.has("door") and item.door == guide.target.get("door", ""))
		if active:
			selected = i
		if os._hover == id:
			hover = i
		var width: float = floorf(minf(_box.size.x * 0.36, os.text_w(title) + 4))
		var local: Vector3 = _village.affine_inverse() * item.pos
		var right := local.z > 0
		var x: float = _box.end.x - width - 1 if right else _box.position.x + 1
		var y := clampf(point.y - 5, _box.position.y + 1, _box.end.y - 12)
		var tag := Rect2(floorf(x), y, floorf(width), 11)
		var highlighted: bool = active or os._hover == id
		os.hline(minf(point.x, tag.get_center().x), maxf(point.x, tag.get_center().x), point.y, _ink)
		os.fill(tag, _ink if highlighted else _paper)
		os.text_c(tag, os.clip(title, tag.size.x - 2), _paper if highlighted else _ink)
		os.fill(Rect2(point - Vector2(2, 2), Vector2(5, 5)), _paper)
		os.frame(Rect2(point - Vector2(2, 2), Vector2(5, 5)))
		if active:
			os.fill(Rect2(point - Vector2.ONE, Vector2(3, 3)))
			os.frame(Rect2(point - Vector2(4, 4), Vector2(9, 9)))
		os.hit(id, tag.grow(1))
		os.hit(id, Rect2(point - Vector2(5, 5), Vector2(11, 11)))
	var cam: Camera3D = os.main._hud_manager._active_camera()
	var here := _world(eye)
	if inside and cam != null and _box.grow(-4).has_point(here):
		map._arrow(here, Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized())
	var show := hover if hover >= 0 else selected
	if show < 0:
		show = stop
	if show < 0:
		return {}
	var info: Dictionary = places[show].duplicate()
	if info.has("stop"):
		info.title = os.tr("Return stop")
	info["note"] = trip.map_hours(info)
	return info
