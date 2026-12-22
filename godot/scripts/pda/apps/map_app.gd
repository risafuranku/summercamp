extends "res://scripts/pda/apps/pda_app.gd"

## Paper survey on the STN glass. Cache the static ink, move only the warden,
## pin and route. North up, as on the line 380 map. Since 22. 12. the paper has nearly the
## whole glass: the camp, the line and the town are three keys beside it, under it one bar
## with the place chosen, the arrows step through what waits.
const PLAN := preload("res://scripts/ui/camp_plan.gd")
const GUIDE := preload("res://scripts/pda/field_guide.gd")
const GEO := preload("res://scripts/geo/geo_data.gd")
const DOTS := ["lamp_post", "bench", "flower_bed", "gnome", "flagpole", "pa_pole", "picnic_table"]
const HOUSE := ["  #    ", " ### # ", "#######", "#..#..#", "#.##.##", "#######"]
const TENT := ["  #  ", " ### ", "#.#.#", "#####"]
const VAN := [" #### ", "#.#..#", "######", " #  # "]
const OFFICE := ["   ##    ", "   #     ", "  ###### ", "#########", "#.#...#.#", "###.#.###", "#.#.#.#.#", "#########"]
const TREE := ["  +  ", " +++ ", "  +  ", " +++ ", "+++++", "  +  "]
const PINE := [" + ", "+++", " + "]
const FIRE := ["  # ", "# ##", "####", " ## "]
const WC := ["#####", "#.#.#", "#.#.#", "#####", "#.#.#"]
const PIN := [" ### ", "#####", "##.##", "#####", " ### ", "  #  "]
const LODGE := ["    #   ## ", "   ###  ## ", "  #######  ", " ######### ", "###########", " #...#...# ", " #.#.##+.# ", " #...##..# ", " ######### "]
const DESK := ["     ####     ", "     #        ", "   #######    ", "  #+++++++#   ", " ############ ", " #..#+..+#..# ", " ####+##+#### ", " #..#+##+#..# ", " ############ "]
const CANVAS := ["    #    ", "   ###   ", "  ###+#  ", " ##.##+# ", "##...##+#", "#########"]
const TRAILER := [" #######   ", "##+.##++#  ", "#...##..#  ", "###########", "  #  #     "]

const DETAIL := 2.5
## A walk too long for that is shown as close as it fits, down to this; under it the whole plan.
const DETAIL_MIN := 1.35
## From here on there is room for the big drawings of the houses.
const DETAIL_BIG := 2.1
## The keys beside the paper, and the bar with the place under it.
const SIDE := 17
const FOOT := 26
const MODES := [["camp", "camp", "Camp plan"], ["line", "bus", "Line 380"], ["town", "town", ""]]
var _area := false
var _roads := preload("res://scripts/pda/route_380.gd").new()
var _data := {}
var _plan := Rect2()
var _scale := 1.0
var _tiles := Vector2.ZERO
var _zoom := false
## How close `_zoom` is.
var _detail := DETAIL
var _focus := Vector2.ZERO
var _paper: ImageTexture
var _hash := 0
var _hits: Array = []
var _marks := {}
var _symbols: Array[Rect2] = []
var _view := Rect2()
var _grab := Vector2.ZERO
var _drag_from := Vector2.ZERO
var _pressed_mark := ""
var _dragged := false


func opened() -> void:
	_zoom = false
	_area = bool(os.guide.target.get("area", false)) or GUIDE.flat(os.main._player.global_position).length() > 120
	_roads.os = os
	_survey(true)
	if _area:
		_roads.open()


func _survey(frame_route := false) -> void:
	_data = PLAN.collect(os.main)
	if _data.is_empty():
		return
	_tiles = Vector2(_data.w, _data.h)
	if frame_route and not _area and not os.guide.target.is_empty():
		_frame_route()
	_paper_if_needed()


## Choose the closest view that still includes the whole walk and both markers.
## Only when choosing a destination. Walking and the periodic survey must never
## pull the paper back from under a dragging stylus.
func _frame_route() -> void:
	var guide = os.guide
	var bounds := Rect2(_local_cell(os.main._player.global_position), Vector2.ZERO)
	for point in guide.route:
		bounds = bounds.expand(_local_cell(point))
	bounds = bounds.expand(_local_cell(guide.target.pos))
	var room := _map_size() - Vector2(16, 20)
	var walk := (bounds.size * _base_scale()).max(Vector2.ONE)
	var fits := minf(room.x / walk.x, room.y / walk.y)
	_zoom = fits >= DETAIL_MIN
	_detail = minf(DETAIL, floorf(fits * 20.0) / 20.0) if _zoom else DETAIL
	_focus = bounds.get_center() / _tiles


func _map_size() -> Vector2:
	return os.work().size - Vector2(SIDE + 7, FOOT + 6)


func mode() -> String:
	return "camp" if not _area else "town" if _roads.street else "line"


## The place on the paper, or the key under the stylus: a mark alone has no name.
func title() -> String:
	var shown := mode()
	if os._hover.begins_with("mode:"):
		shown = os._hover.substr(5)
	for m in MODES:
		if m[0] == shown and str(m[2]) != "":
			return os.tr(str(m[2]))
	return GEO.TOWN


func _base_scale() -> float:
	var room := _map_size()
	return minf(room.x / _tiles.x, room.y / _tiles.y)


func _paper_if_needed() -> void:
	# Refresh the expensive layers only when the actual site changed.
	var stamp := hash([_tiles, _data.lake, _data.trees, _data.buildings, _data.paths, os.lcd, _zoom, _detail, os.lit > 0.5])
	if stamp != _hash or _paper == null:
		_hash = stamp
		_bake()


func _px(cell: Vector2) -> Vector2:
	return (cell * _scale).round()


func _local_cell(world: Vector3) -> Vector2:
	var grid = os.main.grid_manager
	var delta: Vector3 = world - grid.get_map_min_corner()
	return GUIDE.flat(delta) / float(grid.tile_size)


func _world(world: Vector3) -> Vector2:
	return _plan.position + _px(_local_cell(world))


func _stamp(img: Image, center: Vector2, rows: Array, wash: Color, ink: Color, half: Color) -> void:
	var p := Vector2i(center) - Vector2i(int(rows[0].length() / 2), int(rows.size() / 2))
	for y in rows.size():
		for x in rows[y].length():
			var sym: String = rows[y][x]
			var q := p + Vector2i(x, y)
			if sym == " " or not Rect2i(Vector2i.ZERO, img.get_size()).has_point(q):
				continue
			img.set_pixelv(q, ink if sym == "#" else half if sym == "+" else wash)


func _bake() -> void:
	_scale = _base_scale() * (_detail if _zoom else 1.0)
	var big := _zoom and _detail >= DETAIL_BIG
	var img := Image.create_empty(roundi(_tiles.x * _scale), roundi(_tiles.y * _scale), false, Image.FORMAT_RGBA8)
	var glass: Color = os.glass()
	var ink: Color = os.ink()
	var half: Color = os.mid()
	var light := glass.lerp(ink, 0.16)
	img.fill(glass)
	var bounds := Rect2i(Vector2i.ZERO, img.get_size())
	var water := {}
	for cell in _data.lake:
		water[cell] = true
		img.fill_rect(_cell_rect(cell), half)
	for cell in _data.lake:
		var b := _cell_rect(cell)
		for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not water.has(cell + dir):
				var strip := b
				if dir.x != 0:
					strip.size.x = 1
					if dir.x > 0:
						strip.position.x = b.end.x - 1
				else:
					strip.size.y = 1
					if dir.y > 0:
						strip.position.y = b.end.y - 1
				img.fill_rect(strip, ink)
		if (cell.x * 7 + cell.y * 3) % 5 == 0:
			img.fill_rect(Rect2i(b.get_center(), Vector2i(2, 1)).intersection(bounds), glass)
	for cell in _data.trees:
		var p := Vector2i(_cell_rect(cell).get_center())
		var seed_value := posmod(cell.x * 73 + cell.y * 37 + cell.x * cell.y * 11, 23)
		if seed_value < 8 or big:
			_stamp(img, p, TREE if big or seed_value == 0 else PINE, glass, ink, half)
		else:
			img.set_pixelv(p, light)
	# Continuous verges, lighter path through the middle.
	for cell in _data.paths:
		img.fill_rect(_cell_rect(cell).grow(1).intersection(bounds), half)
	for cell in _data.paths:
		img.fill_rect(_cell_rect(cell), light)
		if big and _data.paths[cell]:
			img.set_pixelv(_cell_rect(cell).get_center(), ink)
	_hits.clear()
	for b in _data.buildings:
		var kind := str(b.type)
		if kind.begins_with("tree_"):
			continue
		var p := _px(Vector2(b.at) + Vector2(b.fp) * 0.5)
		var pattern := LODGE if big else HOUSE
		if kind in DOTS:
			pattern = ["#"]
		elif kind.begins_with("tent"):
			pattern = CANVAS if big else TENT
		elif kind.begins_with("caravan"):
			pattern = TRAILER if big else VAN
		elif kind == "main_building":
			pattern = DESK if big else OFFICE
		elif kind == "bonfire":
			pattern = FIRE
		elif kind in ["toilet_block", "shower_block"]:
			pattern = WC
		elif kind == "sports_field":
			pattern = ["#######", "#..#..#", "##.#.##", "#..#..#", "#######"]
		if not big and kind != "main_building" and Vector2(b.fp).x * _scale < 4.5 and pattern == HOUSE:
			pattern = [" # ", "###", "#.#", "###"]
		_stamp(img, p, pattern, glass, ink, half)
		_hits.append([p, b, Rect2(p - Vector2(floorf(pattern[0].length() * 0.5), floorf(pattern.size() * 0.5)), Vector2(pattern[0].length(), pattern.size()))])
	_stamp(img, _px(Vector2(_data.gate) + Vector2(0.5, 0.5)), ["#   #", "#####", "#   #"], glass, ink, half)
	_paper = ImageTexture.create_from_image(img)


func _cell_rect(c: Vector2i) -> Rect2i:
	var p := _px(Vector2(c))
	return Rect2i(p, _px(Vector2(c) + Vector2.ONE) - p)


func _clip(p: Vector2, pad := 0.0) -> Vector2:
	return p.clamp(_view.position + Vector2.ONE * pad, _view.end - Vector2.ONE * (pad + 1))


func draw(r: Rect2) -> void:
	if _paper == null or _data.is_empty():
		return
	var guide = os.guide
	var me: Vector3 = os.main._player.global_position
	var active: bool = not guide.target.is_empty()
	var space := Rect2(r.position + Vector2(3, 3), _map_size())
	var foot := Rect2(0, r.end.y - FOOT, r.size.x, FOOT)
	var keys := Rect2(r.end.x - SIDE, space.position.y - 2, SIDE - 2, space.size.y + 4)
	if _area:
		var sheet := space.grow(2)
		var place: Dictionary = _roads.draw(sheet, me, self)
		# The roads run on past the sheet: its margins over them.
		os.fill(Rect2(r.position, Vector2(sheet.position.x - r.position.x, r.size.y)), os.glass())
		os.fill(Rect2(sheet.end.x, r.position.y, r.end.x - sheet.end.x, r.size.y), os.glass())
		os.fill(Rect2(r.position, Vector2(r.size.x, sheet.position.y - r.position.y)), os.glass())
		os.frame(sheet)
		_keys(keys)
		_footer(foot, me, place)
		return
	_keys(keys)
	var actual := _paper.get_size()
	_view = Rect2((space.get_center() - space.size.min(actual) * 0.5).floor(), space.size.min(actual))
	var start := (_focus * actual - _view.size * 0.5).round().clamp(Vector2.ZERO, actual - _view.size)
	_plan = Rect2(_view.position - start, actual)
	os.frame(_view.grow(2))
	os.draw_texture_rect_region(_paper, _view, Rect2(start, _view.size))
	# The OS owns press/release, so a drag never also drops a pin.
	os.hit("paper", _view)
	for i in range(1, 5):
		for x in [_view.position.x - 2, _view.end.x]:
			os.fill(Rect2(x, _view.position.y + floorf(_view.size.y * i / 5), 2, 1))
	var here := _world(me)
	if active and not guide.target.has("area") and GUIDE.flat(me).length() < 120:
		var previous := _world(me)
		for i in range(1, guide.route.size()):
			var p := _world(guide.route[i])
			_dash(previous, p)
			previous = p
		_dash(previous, _world(guide.target.pos))
	_symbols.clear()
	for hit in _hits:
		var icon: Rect2 = hit[2]
		icon.position += _plan.position
		if _view.intersects(icon) and icon.size.x > 1:
			_symbols.append(icon)
	if _zoom:
		_numbers()
	_marks.clear()
	_symbols.append(Rect2(here - Vector2(4, 4), Vector2(9, 9)))
	if active:
		_symbols.append(Rect2(_world(guide.target.pos) - Vector2(3, 7), Vector2(7, 8)))
	for m in guide.live.values():
		if not m.pos.is_finite() or m.id == guide.target.get("id", ""):
			continue
		var point := _world(m.pos)
		if _view.has_point(point):
			_mark(point, m)
	var camera: Camera3D = os.main._hud_manager._active_camera()
	if camera != null and _view.has_point(here):
		here = _clip(here, 4)
		var ang := GUIDE.bearing(-camera.global_basis.z)
		_arrow(here, Vector2(sin(ang), -cos(ang)))
	if active and _view.has_point(_world(guide.target.pos)):
		_flag(_clip(_world(guide.target.pos), 4))
	_footer(foot, me, guide.target)


## The camp, the line, the town; the zoom at the foot of them.
func _keys(r: Rect2) -> void:
	var y := r.position.y
	for m in MODES:
		if m[0] == "town" and os.main._interior_manager.town_trip() == null:
			continue
		os.key_button(Rect2(r.position.x, y, r.size.x, 15), str(m[1]), "mode:" + str(m[0]), mode() == m[0])
		y += 17
	if not _area:
		os.button(Rect2(r.position.x, r.end.y - 15, r.size.x, 15), "-" if _zoom else "+", "zoom")


## Match the number on the key and the booking. Keep the numbers on the
## lower side of lodging icons, clear of the exclamation mark above.
func _numbers() -> void:
	for hit in _hits:
		var center: Vector2 = _plan.position + hit[0]
		if not _view.has_point(center):
			continue
		var b: Dictionary = hit[1]
		var key := "%d:%d" % [b.at.x, b.at.y]
		var room: Dictionary = _data.rooms.get(key, {})
		var s := ""
		if not room.is_empty():
			s = str(room.get("label", "")).rsplit(" ", true, 1)[-1]
			if not s.is_valid_int():
				continue
		elif b.type == "main_building":
			s = os.tr("Reception")
		else:
			continue
		var width: float = os.text_w(s) + 2
		var label := Rect2(center.x - floorf(width * 0.5), center.y + 5, width, 9)
		if _view.encloses(label) and _free(label):
			_symbols.append(label)
			os.fill(label, os.glass())
			os.text_c(label, s)


func _free(box: Rect2) -> bool:
	for other in _symbols:
		if other.intersects(box):
			return false
	return true


## Keep lodging, labels and the warden visible. Calls at the same counter
## share one mark, the arrows below the map reach the others.
func _mark(point: Vector2, item: Dictionary) -> void:
	for placed in _marks.values():
		if _world(placed.pos) == point:
			return
	var dx := 7 if _zoom else 5
	for offset in [Vector2(dx, -6), Vector2(-dx, -6), Vector2(0, -9), Vector2(dx, 6), Vector2(-dx, 6)]:
		var q: Vector2 = point + offset
		var box := Rect2(q - Vector2(2, 3), Vector2(5, 7))
		if _view.encloses(box) and _free(box):
			_marks[q] = item
			_symbols.append(box.grow(1))
			os.fill(box, os.ink() if os.blink() else os.mid())
			os.text(q.x - 1, q.y - 4, "!", os.glass())
			return


func _dash(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	for i in range(0, ceili(length), 3):
		var p := a.move_toward(b, i).round()
		if _view.grow(-1).has_point(p):
			os.fill(Rect2(p - Vector2.ONE, Vector2(3, 3)), os.glass())
			os.fill(Rect2(p, Vector2(2, 2)))


func _arrow(p: Vector2, fwd: Vector2) -> void:
	var side := fwd.orthogonal()
	for w in [5, 3]:
		var color: Color = os.glass() if w == 5 else os.ink()
		var points := PackedVector2Array([(p + fwd * (w + 1)).round(), (p - fwd * w + side * w).round(), p, (p - fwd * w - side * w).round()])
		os.draw_colored_polygon(points, color)


func _flag(p: Vector2) -> void:
	var y0 := maxi(int(_view.position.y), int(p.y) - 7)
	os.fill(Rect2(p.x - 3, y0, 7, 7), os.glass())
	for y in PIN.size():
		for x in 5:
			if PIN[y][x] == "#":
				os.fill(Rect2(p.x - 2 + x, y0 + y, 1, 1))
	os.fill(Rect2(p.x - 2, p.y, 5, 1))


## The place chosen (or, on the line and in the town, the one under the stylus): how far, a
## line about it, which way. The arrows go through what waits in the camp.
func _footer(r: Rect2, eye: Vector3, place: Dictionary) -> void:
	os.fill(r, os.glass())
	var target: Dictionary = os.guide.target
	var y := r.position.y + 1
	var bar := Rect2(2, y, r.size.x - 4, 13)
	var choices: Array[String] = []
	for live in os.guide.live.values():
		if live.pos.is_finite():
			choices.append(live.id)
	var current := choices.find(target.get("id", ""))
	if not choices.is_empty() and not (current >= 0 and choices.size() == 1):
		# Include the actual IDs in the hit areas. If somebody finishes the job
		# between press and release the stylus must not select its new neighbour.
		var n := choices.size()
		os.button(Rect2(2, y, 14, 13), "<", "pick:" + choices[posmod(current - 1, n) if current >= 0 else n - 1])
		os.button(Rect2(r.end.x - 16, y, 14, 13), ">", "pick:" + choices[(current + 1) % n])
		bar = Rect2(17, y, r.size.x - 34, 13)
	if place.is_empty():
		# What the arrows go through, and whose land it is.
		if not choices.is_empty():
			os.text_c(bar, "%s  %d" % [os.tr("To do"), choices.size()], os.ink())
		os.text_c(Rect2(2, y + 14, r.size.x - 4, 10), os.clip(str(_data.title), r.size.x - 6), os.dim())
		return
	var chosen: bool = not target.is_empty() and place.pos == target.pos
	var ink: Color = os.glass() if chosen else os.ink()
	var distance := roundi(GUIDE.flat(eye).distance_to(GUIDE.flat(place.pos)))
	var d := "%d m" % distance
	if chosen:
		os.fill(bar)
		if not _area:
			os.hit("frame", bar)
	os.text(bar.position.x + 3, y + 3, os.clip(str(place.title), bar.size.x - os.text_w(d) - 10), ink)
	os.text_r(bar.end.x - 3, y + 3, d, ink)
	var right := r.end.x - 3
	y += 15
	if chosen:
		os.button(Rect2(r.end.x - 13, y - 1, 11, 11), "x", "clear")
		var compass: PackedStringArray = os.tr("N NE E SE S SW W NW").split(" ")
		var dir := posmod(roundi(GUIDE.bearing(os.guide.aim(eye) - eye) / (PI / 4.0)), 8)
		var heading: String = compass[dir] if distance > 3 else os.tr("HERE")
		os.text_r(r.end.x - 17, y + 1, heading)
		right = r.end.x - 21 - os.text_w(heading)
	os.text(3, y + 1, os.clip(str(place.get("note", place.get("detail", ""))), right - 3), os.dim())


func _select(entry: Dictionary) -> void:
	if entry.is_empty() or not entry.pos.is_finite():
		return
	os.app_node("inbox").mark_read(entry)
	os.guide.pin(entry)
	_frame_route()
	_paper_if_needed()


func _mark_at(p: Vector2) -> String:
	var closest := 5.5
	var key := ""
	for q in _marks:
		var distance := p.distance_to(q)
		if distance < closest:
			key = str(_marks[q].id)
			closest = distance
	return key


func tap(p: Vector2) -> void:
	if _area or not _view.has_point(p):
		return
	var guide = os.guide
	var marker := _mark_at(p)
	if marker != "":
		_select(guide.resolve(marker))
		return
	var closest := 5.5
	var grid = os.main.grid_manager
	var c := Vector2i(((p - _plan.position) / _scale).floor()).clamp(Vector2i.ZERO, Vector2i(_tiles) - Vector2i.ONE)
	var building := {}
	for hit in _hits:
		var b: Dictionary = hit[1]
		var distance := p.distance_to(_plan.position + hit[0])
		if Rect2i(b.at, b.fp).has_point(c):
			building = b
			break
		if distance < minf(closest, _scale * 0.7):
			closest = distance
			building = b
	var title: String = os.tr("Map pin")
	var detail := ""
	var pos: Vector3 = grid.grid_to_world(c)
	if not building.is_empty():
		c = building.at
		var key := "%d:%d" % [c.x, c.y]
		pos = guide.place(c, building.fp)
		var room: Dictionary = _data.rooms.get(key, {})
		title = os.tr(str(room.get("label", PLAN.place_name(building.type))))
		if _data.broken.has(key):
			detail = os.tr("Broken down")
		elif not room.is_empty():
			detail = os.tr("Guests in") if room.occupied else os.tr({"dirty": "To clean", "unprepared": "Not made up"}.get(room.status, "Ready to let"))
	elif c.distance_to(_data.gate) <= 1:
		pos = grid.grid_to_world(_data.gate)
		title = os.tr("Gate")
	guide.pin({"id": "", "pos": pos, "title": title, "detail": detail})


func wheel(direction: int, p: Vector2) -> void:
	if _area:
		_roads.street = direction < 0
		return
	if _view.has_point(p) and _zoom == (direction > 0):
		_zoom = not _zoom
		_detail = DETAIL
		if _zoom:
			_focus = (p - _plan.position) / _plan.size
		_paper_if_needed()


func start_drag(p: Vector2) -> void:
	_grab = p
	_drag_from = p
	_pressed_mark = _mark_at(p)
	_focus = (_view.get_center() - _plan.position) / _plan.size
	_dragged = false


func drag(p: Vector2) -> void:
	if os._down != "paper" or (not _dragged and p.distance_to(_grab) <= 3):
		return
	_dragged = true
	if not _zoom:
		return
	# Keep subpixel movement but discard overshoot. Reversing at an edge
	# must move the map immediately, even after dragging outside the LCD.
	var half := _view.size * 0.5
	var center := _focus * _plan.size + _drag_from - p
	_drag_from = p
	var next := center.clamp(half, _plan.size - half) / _plan.size
	if next != _focus:
		_focus = next
		os.queue_redraw()


func press(id: String) -> void:
	if id.begins_with("mode:"):
		_area = id != "mode:camp"
		if _area:
			_roads.open()
			_roads.street = id == "mode:town"
	elif id.begins_with("area:"):
		_roads.select(int(id.substr(5)))
	elif id == "paper" and not _dragged:
		# A disappearing call must not turn a tap into a manual pin
		# or select another job which took its place.
		if _pressed_mark == _mark_at(_grab):
			tap(_grab)
	elif id.begins_with("pick:"):
		_area = false
		_select(os.guide.resolve(id.substr(5)))
	elif id == "frame" and not os.guide.target.is_empty():
		_frame_route()
		_paper_if_needed()
	elif id == "clear":
		os.guide.clear()
	elif id == "zoom":
		var point: Vector3 = os.guide.target.get("pos", os.main._player.global_position)
		_focus = _local_cell(point) / _tiles
		_zoom = not _zoom
		_detail = DETAIL
		_paper_if_needed()
