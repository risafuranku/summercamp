extends "res://scripts/pda/apps/pda_app.gd"

## Paper survey on the STN glass. Cache the static ink, move only the warden,
## pin and route. North up, as on the line 380 map.
const PLAN := preload("res://scripts/ui/camp_plan.gd")
const GUIDE := preload("res://scripts/pda/field_guide.gd")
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

var _area := false
var _roads := preload("res://scripts/pda/route_380.gd").new()
var _data := {}
var _plan := Rect2()
var _scale := 1.0
var _tiles := Vector2.ZERO
var _zoom := false
var _focus := Vector2.ZERO
var _paper: ImageTexture
var _hash := 0
var _hits: Array = []
var _marks := {}
var _view := Rect2()
var _grab := Vector2.ZERO
var _center := Vector2.ZERO
var _dragged := false


func opened() -> void:
	_zoom = false
	_area = bool(os.guide.target.get("area", false)) or (os.guide.target.is_empty() and GUIDE.flat(os.main._player.global_position).length() > 120)
	_roads.os = os
	_survey()
	if _area:
		_roads.open()


func _survey() -> void:
	_data = PLAN.collect(os.main)
	if _data.is_empty():
		return
	_tiles = Vector2(_data.w, _data.h)
	# Refresh the expensive layers only when the actual site changed.
	var stamp := hash([_tiles, _data.lake, _data.trees, _data.buildings, _data.paths, os.lcd, _zoom, os.lit > 0.5])
	if stamp != _hash or _paper == null:
		_hash = stamp
		_bake()


func _px(cell: Vector2) -> Vector2:
	return (cell * _scale).round()


func _world(world: Vector3) -> Vector2:
	var grid = os.main.grid_manager
	var delta: Vector3 = world - grid.get_map_min_corner()
	return _plan.position + _px(GUIDE.flat(delta) / float(grid.tile_size))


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
	var r: Rect2 = os.work()
	var w := int(r.size.x) - 6
	_scale = minf(float(w) / _tiles.x, (r.size.y - 78.0) / _tiles.y) * (2.5 if _zoom else 1.0)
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
		if seed_value < 8 or _zoom:
			_stamp(img, p, TREE if _zoom or seed_value == 0 else PINE, glass, ink, half)
		else:
			img.set_pixelv(p, light)
	# Continuous verges, lighter path through the middle.
	for cell in _data.paths:
		img.fill_rect(_cell_rect(cell).grow(1).intersection(bounds), half)
	for cell in _data.paths:
		img.fill_rect(_cell_rect(cell), light)
		if _zoom and _data.paths[cell]:
			img.set_pixelv(_cell_rect(cell).get_center(), ink)
	_hits.clear()
	for b in _data.buildings:
		var kind := str(b.type)
		if kind.begins_with("tree_"):
			continue
		var p := _px(Vector2(b.at) + Vector2(b.fp) * 0.5)
		var pattern := LODGE if _zoom else HOUSE
		if kind in DOTS:
			pattern = ["#"]
		elif kind.begins_with("tent"):
			pattern = CANVAS if _zoom else TENT
		elif kind.begins_with("caravan"):
			pattern = TRAILER if _zoom else VAN
		elif kind == "main_building":
			pattern = DESK if _zoom else OFFICE
		elif kind == "bonfire":
			pattern = FIRE
		elif kind in ["toilet_block", "shower_block"]:
			pattern = WC
		elif kind == "sports_field":
			pattern = ["#######", "#..#..#", "##.#.##", "#..#..#", "#######"]
		if not _zoom and kind != "main_building" and Vector2(b.fp).x * _scale < 4.5 and pattern == HOUSE:
			pattern = [" # ", "###", "#.#", "###"]
		_stamp(img, p, pattern, glass, ink, half)
		_hits.append([p, b])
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
	var space := Rect2(Vector2(3, r.position.y + 16), Vector2(r.size.x - 6, r.size.y - 78))
	var actual := _paper.get_size()
	_view = Rect2((space.get_center() - space.size.min(actual) * 0.5).floor(), space.size.min(actual))
	var start := (_focus * actual - _view.size * 0.5).round().clamp(Vector2.ZERO, actual - _view.size)
	_plan = Rect2(_view.position - start, actual)
	var north: String = os.tr("N NE E SE S SW W NW").get_slice(" ", 0)
	os.text(3, r.position.y + 3, north)
	for i in 4:
		os.fill(Rect2(12 - i, r.position.y + 4 + i, 1 + i * 2, 1))
	os.fill(Rect2(12, r.position.y + 8, 1, 3))
	os.button(Rect2(r.end.x - 49, r.position.y + 1, 47, 13), os.tr("Camp plan") if _area else os.tr("Area map"), "region")
	if _area:
		_roads.draw(r, me, self)
		return
	# Keep both the ruler and its legend clear of the zoom key on a 104 px LCD.
	var ruler := Rect2(17, r.position.y + 1, r.end.x - 86, 13)
	var units := _scale / float(os.main.grid_manager.tile_size)
	for metres in [20, 10, 5, 2, 1]:
		var span := roundf(float(metres) * units)
		var legend := "%dm" % metres
		if span + 1 > ruler.size.x or os.text_w(legend) > ruler.size.x:
			continue
		var left := floorf(ruler.get_center().x - span * 0.5)
		os.fill(Rect2(left, ruler.position.y + 3, span, 1))
		for x in [left, left + span]:
			os.fill(Rect2(x, ruler.position.y + 1, 1, 3))
		os.text_c(Rect2(ruler.position + Vector2(0, 4), Vector2(ruler.size.x, 9)), legend)
		break
	if _view.position.y >= space.position.y + 13:
		var legend_box := Rect2(2, space.position.y, r.size.x - 4, _view.position.y - space.position.y - 2)
		os.text_c(legend_box, os.clip(_data.title, legend_box.size.x - 2))
	os.button(Rect2(r.end.x - 67, r.position.y + 1, 16, 13), "-" if _zoom else "+", "zoom")
	os.frame(_view.grow(2))
	os.draw_texture_rect_region(_paper, _view, Rect2(start, _view.size))
	# The OS owns press/release, so a drag never also drops a pin.
	os.hit("paper", _view)
	for i in range(1, 5):
		for x in [_view.position.x - 2, _view.end.x]:
			os.fill(Rect2(x, _view.position.y + floorf(_view.size.y * i / 5), 2, 1))
	if _zoom:
		_numbers()
	var here := _world(me)
	if active and not guide.target.has("area") and GUIDE.flat(me).length() < 120:
		var previous := _world(me)
		for i in range(1, guide.route.size()):
			var p := _world(guide.route[i])
			_dash(previous, p)
			previous = p
		_dash(previous, _world(guide.target.pos))
	_marks.clear()
	for m in guide.live.values():
		if not m.pos.is_finite() or m.id == guide.target.get("id", ""):
			continue
		var q := _world(m.pos)
		if not _view.grow(-3).has_point(q):
			continue
		if _zoom:
			q = _clip(q + Vector2(7, -6), 3)
		if not _marks.has(q):
			_marks[q] = m
			os.fill(Rect2(q - Vector2(2, 3), Vector2(5, 7)), os.ink() if os.blink() else os.mid())
			os.text(q.x - 1, q.y - 4, "!", os.glass())
	var camera: Camera3D = os.main._hud_manager._active_camera()
	if camera != null and _view.has_point(here):
		here = _clip(here, 4)
		var ang := GUIDE.bearing(-camera.global_basis.z)
		_arrow(here, Vector2(sin(ang), -cos(ang)))
	if active and _view.has_point(_world(guide.target.pos)):
		_flag(_clip(_world(guide.target.pos), 4))
	_footer(Rect2(1, _view.end.y + 5, r.size.x - 2, r.end.y - _view.end.y - 6), me)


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
		if _view.encloses(label):
			os.fill(label, os.glass())
			os.text_c(label, s)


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


func _footer(r: Rect2, eye: Vector3) -> void:
	var target: Dictionary = os.guide.target
	var y := r.position.y
	if target.is_empty():
		_arrow(Vector2(8, y + 6), Vector2(0.55, -0.84))
		os.text(16, y + 2, os.tr("Your position"))
		os.text(7, y + 14, "!")
		os.text(16, y + 14, os.tr("Needs attention"))
		os.hline(2, r.end.x - 2, y + 25, os.mid())
		os.text(3, y + 28, os.clip(os.tr("Tap to set a pin."), r.size.x - 4))
		os.button(Rect2(1, r.end.y - 14, r.size.x, 14), os.tr("Notifications"), "app:inbox")
		return
	var distance := roundi(GUIDE.flat(eye).distance_to(GUIDE.flat(target.pos)))
	var d := "%d m" % distance
	os.fill(Rect2(1, y, r.size.x, 12))
	os.text(3, y + 2, os.clip(target.title, r.size.x - os.text_w(d) - 9), os.glass())
	os.text_r(r.end.x - 2, y + 2, d, os.glass())
	var lines: Array = os.wrap(str(target.detail), r.size.x - 4)
	if r.size.y > 68 and not _zoom:
		var compass: PackedStringArray = os.tr("N NE E SE S SW W NW").split(" ")
		var dir := posmod(roundi(GUIDE.bearing(os.guide.aim(eye) - eye) / (PI / 4.0)), 8)
		os.hline(2, r.end.x - 2, r.end.y - 32, os.mid())
		os.text(3, r.end.y - 29, os.tr("Heading"))
		os.text_r(r.end.x - 3, r.end.y - 29, compass[dir] if distance > 3 else os.tr("HERE"))
	for i in mini(lines.size(), floori((r.size.y - (48 if r.size.y > 68 and not _zoom else 29)) / 9)):
		os.text(3, y + 14 + i * 9, lines[i])
	var w := floorf(r.size.x * 0.46)
	os.button(Rect2(1, r.end.y - 14, w, 14), os.tr("Alerts"), "app:inbox")
	os.button(Rect2(w + 2, r.end.y - 14, r.size.x - w - 1, 14), os.tr("Clear pin"), "clear")


func tap(p: Vector2) -> void:
	if _area or not _view.has_point(p):
		return
	var guide = os.guide
	var closest := 5.5
	var entry := {}
	for q in _marks:
		var distance := p.distance_to(q)
		if distance < closest:
			entry = _marks[q]
			closest = distance
	if not entry.is_empty():
		entry.read = true
		guide.pin(entry)
		return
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
		if _zoom:
			_focus = (p - _plan.position) / _plan.size
		_survey()


func start_drag(p: Vector2) -> void:
	_grab = p
	_center = (_view.get_center() - _plan.position) / _plan.size
	_dragged = false


func drag(p: Vector2) -> void:
	if _zoom and os._down == "paper" and (_dragged or p.distance_to(_grab) > 3):
		_dragged = true
		_focus = _center + (_grab - p) / _plan.size


func press(id: String) -> void:
	if id == "region":
		_area = not _area
		if _area:
			_roads.open()
	elif id == "street":
		_roads.street = not _roads.street
	elif id.begins_with("area:"):
		_roads.select(int(id.substr(5)))
	elif id == "paper" and not _dragged:
		tap(_grab)
	elif id == "clear":
		os.guide.clear()
	elif id == "zoom":
		var point: Vector3 = os.guide.target.get("pos", os.main._player.global_position)
		_focus = (_world(point) - _plan.position) / _plan.size
		_zoom = not _zoom
		_survey()
