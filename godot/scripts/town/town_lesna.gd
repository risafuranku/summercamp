extends Node3D

## Lesna, the village down the road where the bus goes (built by town_trip.gd the first
## time you need it, far off in the same world: ORIGIN). A small piece of a flat
## central Bohemian farming village, after Liblice by Cesky Brod: a road runs east-west
## through it between gabled houses; on its north side the Jednota and the pub U Jezera,
## across the road from them the green (the naves) with its pond, the war memorial, the
## bell pillar and the cross, the bus stop for the camp at its corner; the chapel set
## back, the motel, and at the east end the petrol station. Open fields all round, the
## two masts of the transmitter over the roofs to the west (liblice_masts.gd). Fronts are
## Grok elevations with the house built behind them (lib_*, town_facades.py), lettering
## on the walls from lettering.py; invisible walls keep you to the village.
##
## Local frame: x east, z south (the road along x at z = 0, north side -z).

const TEX := "res://assets/textury/town/"
const TRODDEN := preload("res://scripts/town/trodden.gd")
const SIGN_TEXT := preload("res://scripts/town/sign_text.gd")
const ONE_WORLD_ROOM := preload("res://scripts/one_world_room.gd")
const PEOPLE_SCRIPT = preload("res://scripts/town/town_people.gd")
const PUMP_JOB = preload("res://scripts/town/pump_job.gd")
## Pavements, paths, fences, the street's things and the life in the yards.
const DRESSING = preload("res://scripts/town/town_dressing.gd")
const STEP_MOTION = preload("res://scripts/ambient/step_motion.gd")
const ROAD_POST = preload("res://scripts/town/road_post.gd")
const GEO = preload("res://scripts/geo/geo_data.gd")
var dressing
const TEX_CAMP := "res://assets/textury/camp/"
## Set by town_trip.gd before it is built: where its centre stands in the real Liblice
## (on Bylanska, scripts/geo/) and which way its street runs (local +x along it, north).
static var ORIGIN := Vector3(4200.0, 0.0, 0.0)
static var YAW := 0.0
## In the real land (scripts/geo/geo_world.gd): the ground, the street's asphalt, the
## fields round it, the posts and the village signs are the real map's, not built here.
static var GEO_MODE := false
## The walkable village: x and z extents.
const BOUND := Rect2(-70.0, -46.0, 150.0, 84.0)
const ROAD_HALF := 3.4

var worldgen: Node
var _rng := RandomNumberGenerator.new()
var _chimneys: Array = []
var _smoke: Array = []           # Sprite3D puffs
var _smoke_t := 0.0
var _hour := 12.0
var _mats: Dictionary = {}
## Made a share at a time (`begin`).
signal _go_on
var whole := false
var _rush := false
var _share_ends := 0
var night_index := 1
## You are near enough to see it: the motel's rooms are kept up to the hour (motel_block.gd).
var near := false
## Things town_trip.gd looks for, by name: doors and people get added in stage C.
var spots: Dictionary = {}


## The village is made a share at a time, in the order it always was (`breath`), as the game
## opens: in one frame it stopped the game for a second as you came within 1.2 km on foot or
## stepped on the bus, and again as the motel's rooms were made over for the real hour.
func begin(p_worldgen: Node, hour: float, night_no: int) -> void:
	name = "Liblice"
	worldgen = p_worldgen
	_rng.seed = 42
	_hour = hour
	night_index = night_no
	position = ORIGIN
	rotation.y = YAW
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	_make()


func _make() -> void:
	await breath()
	if not GEO_MODE:
		_ground()
		_road_posts()
	for job: Callable in [_roads, _green,
			_jednota.bind(Vector3(-6.0, 0, -15.0)), _pub.bind(Vector3(16.0, 0, -15.5)),
			_chapel.bind(CHAPEL_VIEW.VILLAGE), _motel.bind(Vector3(-24.0, 0, 15.0)),
			_station.bind(Vector3(48.0, 0, 13.0)), _houses, _side_street, _chapel_yard, _south_end,
			_stop_north, _stop_south, _lamps]:
		await job.call()
		await breath()
	if not GEO_MODE:
		_fields()
		_village_signs()
	_hotspots()
	_build_smoke()
	await breath()
	await _dress()
	await breath()
	await _people_and_cars()
	whole = true


## The end of this frame's share of the work: on with it the next (`build_some`), or at once
## when the village is wanted now (`finish`).
func breath() -> void:
	if _rush or Time.get_ticks_usec() < _share_ends:
		return
	await _go_on


## On with the work for about so many milliseconds; true when the village is whole.
func build_some(ms: float) -> bool:
	if not whole:
		_share_ends = Time.get_ticks_usec() + int(ms * 1000.0)
		_go_on.emit()
	return whole


func finish() -> void:
	_rush = true
	if not whole:
		_go_on.emit()


## Past where anybody can see it the village is hidden and still (it cost every frame 1-2 ms at
## the camp, 150 things drawn and its people walking).
func set_near(on: bool) -> void:
	if on == near:
		return
	near = on
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _dress() -> void:
	dressing = DRESSING.new()
	add_child(dressing)
	await dressing.build(self)


func _people_and_cars() -> void:
	var people = PEOPLE_SCRIPT.new()
	add_child(people)
	people.build()
	spots["people"] = people
	await breath()
	spots["street"] = STREET_LIFE.new()
	add_child(spots["street"])
	await breath()
	# The Benzina is only for filling up now (Lojza's job is at the one by the camp's
	# turn): the village's cars come in by day and fill up themselves.
	var cars = PUMP_JOB.new()
	cars.name = "StationCars"
	cars.self_service = true
	add_child(cars)
	var stops: Array = []
	var ins: Array = []
	var outs: Array = []
	for pw in spots.get("pumps", []):
		var stop: Vector3 = unw(pw as Vector3) + Vector3(0, 0, -1.9)
		stops.append(stop)
		# Off the road and in between the canopy's pillars, out again the other way. In from past
		# the end of the village on the right side of the road and out past the other end, along
		# the road as it runs: they came out of nothing at x 90 in the wrong lane, and went out
		# of it in the middle of the street.
		ins.append(_car_way(240.0, 70.0) + [Vector3(stop.x + 4.0, 0, 4.0), Vector3(stop.x + 1.5, 0, 8.6), stop])
		outs.append([stop + Vector3(-3.0, 0, -0.9), stop + Vector3(-5.0, 0, -5.9)] + _car_way(34.0, -320.0))
	cars.setup(stops, ins, outs)
	spots["station_cars"] = cars


# ── where things are (world space) ───────────────────────────────────────────

func w(local: Vector3) -> Vector3:
	return ORIGIN + Basis(Vector3.UP, YAW) * local


## A world point in the village's frame.
func unw(world: Vector3) -> Vector3:
	return Basis(Vector3.UP, YAW).inverse() * (world - ORIGIN)


## A direction in the village's frame, in the world's.
func wdir(local: Vector3) -> Vector3:
	return Basis(Vector3.UP, YAW) * local


## The bus to the camp ("to_camp") stands on the south side by the shelter, facing east
## (it came from Hlubocany in the west and goes on east to the main road and the camp);
## the one from the camp to Hlubocany ("to_hlub") stops on the north side, by the square,
## facing west. Right-hand traffic: the doors are on the kerb side.
func bus_pose(stop: String) -> Transform3D:
	if GEO_MODE:
		return _geo_pose(stop)
	if stop == "to_camp":
		return Transform3D(Basis.looking_at(Vector3(1, 0, 0), Vector3.UP), w(Vector3(-2.0, 0, 1.6)))
	return Transform3D(Basis.looking_at(Vector3(-1, 0, 0), Vector3.UP), w(Vector3(8.0, 0, -1.6)))


func bus_arrive_path(stop: String) -> PackedVector3Array:
	if GEO_MODE:
		var s := GEO.stop_s("liblice")
		return GEO.line_path(s + 150.0, s - 4.0, 1.6) if stop == "to_camp" else GEO.line_path(s - 150.0, s + 4.0, 1.6)
	var out := PackedVector3Array()
	var end := bus_pose(stop).origin
	var dir := 1.0 if stop == "to_camp" else -1.0
	for k in [-140.0, -90.0, -40.0, -14.0, 0.0]:
		out.append(end + Vector3(dir * k, 0, 0))
	return out


func bus_leave_path(stop: String) -> PackedVector3Array:
	if GEO_MODE:
		var s := GEO.stop_s("liblice")
		return GEO.line_path(s - 4.0, s - 160.0, 1.6) if stop == "to_camp" else GEO.line_path(s + 4.0, s + 170.0, 1.6)
	var out := PackedVector3Array()
	var start := bus_pose(stop).origin
	var dir := 1.0 if stop == "to_camp" else -1.0
	for k in [0.0, 14.0, 40.0, 90.0, 150.0]:
		out.append(start + Vector3(dir * k, 0, 0))
	return out


## Where you are put off the bus from the camp: by the Jednota, looking down the street
## with the green across the road and the masts at the end of it.
func arrive_spot() -> Transform3D:
	if GEO_MODE:
		# Off the bus from the camp on the east side, looking up Bylanska to the green.
		var a := GEO.at(GEO.stop_s("liblice") + 6.0, 4.8)
		return Transform3D(Basis.looking_at(a["dir"] + _right(a["dir"]) * 0.15, Vector3.UP), a["p"] + Vector3(0, 0.15, 0))
	var pos := w(Vector3(9.0, 0.15, -4.6))
	return Transform3D(Basis.looking_at(Vector3(-1, 0, 0.3), Vector3.UP), pos)


## Where you wait for the bus to the camp, in the shelter's mouth across the road.
func wait_spot() -> Transform3D:
	if GEO_MODE:
		# In the shelter's mouth on the west side, looking down the road for the bus.
		var b := GEO.at(GEO.stop_s("liblice") - 3.0, -4.6)
		return Transform3D(Basis.looking_at(b["dir"] * -1.0 + _right(b["dir"]) * 0.4, Vector3.UP), b["p"] + Vector3(0, 0.15, 0))
	var pos := w(Vector3(-2.0, 0.15, 4.6))
	return Transform3D(Basis.looking_at(Vector3(-1, 0, -0.3), Vector3.UP), pos)


## In the real Liblice the stop is south of the centre, on Bylanska (the route's
## "liblice" stop): the bus for the camp on the west side facing south, the one from
## the camp on the east side facing north, each by its pole, doors to the kerb.
func _geo_pose(stop: String) -> Transform3D:
	var s := GEO.stop_s("liblice")
	if stop == "to_camp":
		var a := GEO.at(s - 4.0, -1.6)
		return Transform3D(Basis.looking_at(-(a["dir"] as Vector3), Vector3.UP), a["p"])
	var b := GEO.at(s + 4.0, 1.6)
	return Transform3D(Basis.looking_at(b["dir"], Vector3.UP), b["p"])


## The right-hand side of a way along `dir` (xz).
static func _right(dir: Vector3) -> Vector3:
	return Vector3(-dir.z, 0.0, dir.x)


# ── materials and boxes ─────────────────────────────────────────────────────

func _mat(path: String, tint: Color, uv := Vector2.ONE) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [path, tint, uv]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.albedo_color = tint
	if path != "" and ResourceLoader.exists(path):
		m.albedo_texture = load(path)
		m.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	elif path != "":
		m.albedo_color = tint.darkened(0.1)
	_mats[key] = m
	return m


func _first(paths: Array) -> String:
	for p in paths:
		if ResourceLoader.exists(str(p)):
			return str(p)
	return ""


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	if solid:
		_solid(parent, pos, size)
	return mi


func _solid(parent: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	parent.add_child(body)
	return body


## A textured quad facing `facing` (one of the four directions, in the local frame).
func _face(parent: Node3D, pos: Vector3, size: Vector2, facing: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.position = pos + facing * 0.01
	mi.rotation.y = atan2(facing.x, facing.z)
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _plane(parent: Node3D, pos: Vector3, size: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _sign(parent: Node3D, pos: Vector3, facing: Vector3, text: String, size := 40, col := Color(0.08, 0.08, 0.1), px_m := 0.004, board := Vector2(1.08, 0.22)) -> Node3D:
	var label = SIGN_TEXT.new()
	parent.add_child(label)
	label.setup(text, board, size, px_m, col)
	label.position = pos + facing * 0.03
	label.rotation.y = atan2(facing.x, facing.z)
	return label


# ── the land ────────────────────────────────────────────────────────────────

func _ground() -> void:
	# Unmown village grass (it was the camp's football pitch, stripes and all).
	var grass := _mat(_first([TEX + "village_grass.png", TEX_CAMP + "pitch_grass.png"]), Color(0.78, 0.9, 0.66), Vector2(180.0, 180.0))
	var g := _plane(self, Vector3(0, -0.02, 0), Vector2(480, 480), grass)
	g.add_to_group("season_ground")
	_solid(self, Vector3(BOUND.get_center().x, -0.5, BOUND.get_center().y), Vector3(BOUND.size.x + 4.0, 1.0, BOUND.size.y + 4.0))


func _roads() -> void:
	var asphalt := _mat(_first([TEX + "asphalt.png", TEX_CAMP + "gravel_road.png"]), Color(0.62, 0.62, 0.64), Vector2(70.0, 2.0))
	if not GEO_MODE:
		_plane(self, Vector3(0, 0.01, 0), Vector2(480, ROAD_HALF * 2.0), asphalt)
	# The square in front of the shop and the pub, and the station's forecourt.
	var cobbles := _mat(_first([TEX + "cobbles.png", TEX_CAMP + "gravel_road.png"]), Color(0.86, 0.84, 0.8), Vector2(10.0, 4.0))
	# (Off the street's asphalt on both sides, so level with it: lifted 9 cm over it, everybody on
	# the square stood in it to the ankles. The forecourt runs back past the pumps to the kiosk.)
	_plane(self, Vector3(4.0, 0.012, -8.0), Vector2(46.0, 9.0), cobbles)
	_plane(self, Vector3(48.0, 0.012, 11.5), Vector2(26.0, 16.0), _mat(_first([TEX + "asphalt.png"]), Color(0.7, 0.7, 0.7), Vector2(6.0, 4.0)))
	# Kerbs.
	var kerb_len: float = 480.0 if not GEO_MODE else 160.0
	var kerb := _mat(_first([TEX + "kerb_slabs.png", TEX_CAMP + "concrete.png"]), Color(0.86, 0.86, 0.82), Vector2(kerb_len / 2.0, 1.0))
	for z in [-ROAD_HALF, ROAD_HALF]:
		_box(self, Vector3(0, 0.05, z), Vector3(kerb_len, 0.1, 0.2), kerb)


## Westbound along the road from `x0` to `x1` of the village, its right-hand lane.
func _car_way(x0: float, x1: float) -> Array:
	var out: Array = []
	if GEO_MODE:
		var s := GEO.stop_s("liblice")
		# (The stop is at x -110 and the road's way grows with x. The other way round the cars came
		# from a stretch of road far behind the stop, straight through the houses and the chapel.)
		for p in GEO.line_path(s + 110.0 + x0, s + 110.0 + x1, 1.6, 12.0):
			var q := unw(p)
			out.append(Vector3(q.x, 0, q.z))
		return out
	out.append(Vector3(x0, 0, -1.6))
	out.append(Vector3(x1, 0, -1.6))
	return out


## The road posts (road_post.gd) from where the village ends, both ways, opposite each
## other every 50 m; none between the houses.
func _road_posts() -> void:
	for x in [-66.0, -116.0, -166.0, -216.0, 76.0, 126.0, 176.0, 226.0]:
		for side in [-1.0, 1.0]:
			ROAD_POST.place(self, Vector3(x, 0.0, side * (ROAD_HALF + 0.6)), Vector3(0, 0, -side))


## The village ends where the gardens and the forest start: walls you do not see.
func _walls() -> void:
	var r := BOUND
	var lines := [[Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y)],
		[Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y)],
		[Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)],
		[Vector3(r.position.x, 0, r.end.y), Vector3(r.position.x, 0, r.position.y)]]
	for l in lines:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var body := _solid(self, (a + b) * 0.5 + Vector3(0, 2.0, 0), Vector3(0.4, 4.0, a.distance_to(b) + 0.4))
		body.rotation.y = atan2(b.x - a.x, b.z - a.z)


# ── buildings ───────────────────────────────────────────────────────────────

## The material with its texture repeated about every 2.5 m on a box this size. A
## BoxMesh lays its six faces out 3 x 2 on the texture, so a scale of (3, 2) shows it once
## per face; more is that many times again.
func _tiled(base: Material, size: Vector3) -> Material:
	var m := base as StandardMaterial3D
	if m == null or m.albedo_texture == null:
		return base
	var nx := maxf(1.0, roundf(maxf(size.x, size.z) / 2.5))
	var ny := maxf(1.0, roundf(size.y / 2.5))
	var key := "%s|tiled|%s|%s" % [m.get_instance_id(), nx, ny]
	if _mats.has(key):
		return _mats[key]
	var t := m.duplicate() as StandardMaterial3D
	t.uv1_scale = Vector3(3.0 * nx, 2.0 * ny, 1.0)
	_mats[key] = t
	return t


## A house-like block: walls, a pitched (or flat) roof, solid. Returns its root.
func _block(at: Vector3, size: Vector3, wall: Material, roof: String = "pitched", eternit := false) -> Node3D:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	_box(root, Vector3(0, size.y * 0.5, 0), size, _tiled(wall, size), true)
	# Clay tiles, or the grey asbestos-cement slates half the village re-roofed with.
	var roof_tex := _first([TEX + "roof_eternit.png", TEX + "roof_tiles.png"]) if eternit else _first([TEX + "roof_tiles.png", TEX_CAMP + "corrugated_roof.png"])
	var tiles := _tiled(_mat(roof_tex, Color(0.7, 0.4, 0.3) if not eternit else Color(0.9, 0.9, 0.9)), Vector3(size.x, 3.0, size.z * 0.6))
	if roof == "pitched":
		for side in [-1.0, 1.0]:
			var r := _box(root, Vector3(0, size.y + size.z * 0.18, side * size.z * 0.25), Vector3(size.x + 0.5, 0.14, size.z * 0.6), tiles)
			r.rotation.x = side * 0.62
		# Gable ends: triangles under the slopes (the ridge is size.z * 0.354 over the
		# walls, less the roof's thickness). They were boxes, whose top corners stood out
		# through the roof at both ends of every house (playtest 18. 10.: "clipping").
		var rise := size.z * 0.354 - 0.1
		for end in [-1.0, 1.0]:
			var g := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(size.z, rise, 0.1)
			g.mesh = pm
			g.material_override = wall
			g.position = Vector3(end * (size.x * 0.5 - 0.05), size.y + rise * 0.5, 0)
			g.rotation.y = PI * 0.5
			root.add_child(g)
	else:
		_box(root, Vector3(0, size.y + 0.1, 0), Vector3(size.x + 0.3, 0.2, size.z + 0.3), _mat("", Color(0.32, 0.3, 0.28)))
	return root


## The Jednota: the 1970s co-op shop with a flat roof, its picture the whole front; on
## the band over the windows the sheet-metal letters JEDNOTA and SAMOOBSLUHA (one of its
## letters fell off years ago), rust down the render under them.
## Since 3. 11. (the user: "the other town interiors the same"): its shop windows and the
## glazed door are glass you see through (jednota_view.gd): the building hollow behind its
## front, the sales room built in it, lit while it is open (`_update_jednota`).
const JEDNOTA_VIEW = preload("res://scripts/town/jednota_view.gd")
const KIT = preload("res://scripts/interior_kit.gd")
## The places' painted doors made leaves (shared with the camp's buildings).
const PAINTED_DOOR = preload("res://scripts/painted_door.gd")
var _jednota_lit := -1
var _shells := {}


func _jednota(at: Vector3) -> void:
	# Its sides and back in the light render of its front, as the houses' (they were the
	# camp's raw concrete: dark and blotched, a bunker beside the chapel; L15).
	# (The grey roughcast brought up to the front's own render, 181/176/162 of its picture.)
	var wall := _mat(_first([TEX_CAMP + "roughcast_wall.png", TEX_CAMP + "concrete.png"]), Color(1.5, 1.48, 1.42), Vector2(3.0, 1.0))
	if ResourceLoader.exists(TEX + "lib_jednota_front_glass.png") and not _front_meta("lib_jednota_front").is_empty():
		var shop: Node3D = await _jednota_hollow(at, wall)
		var hh: float = _front_meta("lib_jednota_front")["m"][1]
		_letters(shop, "jednota", Vector3(-2.3, hh - 0.95, 5.0), Vector3(0, 0, 1))
		_letters(shop, "u_marku", Vector3(2.9, hh - 0.86, 5.0), Vector3(0, 0, 1))
		spots["jednota_door"] = w(at + Vector3(0, 0, 5.0 + 1.2))
		spots["jednota"] = shop
		return
	var built := _flat_house("lib_jednota_front", at, 1.0, 10.0, wall)
	var root: Node3D
	var front_z := 5.0
	if built.is_empty():
		var size := Vector3(16.0, 4.0, 10.0)
		root = _block(at, size, wall, "flat")
		_face(root, Vector3(0, 2.0, size.z * 0.5), Vector2(7.1, 4.0), Vector3(0, 0, 1), _mat(_first([TEX + "shop_front.png"]), Color(0.7, 0.72, 0.74)))
		_letters(root, "jednota", Vector3(-2.4, 3.6, front_z), Vector3(0, 0, 1))
	else:
		root = built[0]
		var h: float = _front_meta("lib_jednota_front")["m"][1]
		_letters(root, "jednota", Vector3(-2.3, h - 0.95, front_z), Vector3(0, 0, 1))
		_letters(root, "u_marku", Vector3(2.9, h - 0.86, front_z), Vector3(0, 0, 1))
	spots["jednota_door"] = w(at + Vector3(0, 0, front_z + 1.2))
	spots["jednota"] = root


## The Jednota's building, hollow: its walls and roof, the front wall round its glass
## behind the picture with its holes, the glass, a solid core nobody walks into, and the
## sales room behind the glass (built again as the hour lights or darkens it).
func _jednota_hollow(at: Vector3, wall: Material) -> Node3D:
	var V = JEDNOTA_VIEW
	var ww: float = V.W
	var hh: float = V.H
	var dd: float = V.DEPTH
	var root := Node3D.new()
	root.position = at
	root.name = "Jednota"
	add_child(root)
	_box(root, Vector3(0, hh * 0.5, -dd * 0.5 + 0.1), Vector3(ww, hh, 0.2), _tiled(wall, Vector3(ww, hh, 0.2)))
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(float(sx) * (ww * 0.5 - 0.1), hh * 0.5, 0), Vector3(0.2, hh, dd), _tiled(wall, Vector3(0.2, hh, dd)))
	_box(root, Vector3(0, hh + 0.06, 0), Vector3(ww + 0.2, 0.12, dd + 0.2), _mat("", Color(0.36, 0.36, 0.36)))
	# The front wall behind the picture, cut round the shop windows' glass (the holes' reveals)
	# and the whole door (its two glazed leaves walked through: V.DOOR_LEAVES).
	var holes: Array = []
	for r in V.PANES:
		holes.append([float(r[0]) / V.PX_M - ww * 0.5, float(r[2]) / V.PX_M - ww * 0.5, hh - float(r[3]) / V.PX_M, hh - float(r[1]) / V.PX_M])
	var dl: Rect2 = V.DOOR_LEAVES[0]
	var dr: Rect2 = V.DOOR_LEAVES[1]
	var door_hole := [dl.position.x / V.PX_M - ww * 0.5, dr.end.x / V.PX_M - ww * 0.5, hh - dl.end.y / V.PX_M, hh - dl.position.y / V.PX_M]
	var plaster := _mat(TEX_CAMP + "concrete.png", Color(0.8, 0.78, 0.74))
	for p in KIT.wall_pieces(ww * 0.5, hh, holes + [door_hole]):
		_box(root, Vector3((float(p[0]) + float(p[1])) * 0.5, (float(p[2]) + float(p[3])) * 0.5, dd * 0.5 - 0.08), Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), 0.16), plaster)
	_front_quad(root, "lib_jednota_front_glass", Vector3(0, hh * 0.5, dd * 0.5), 1.0, Vector2(ww, hh), V.DOOR_LEAVES)
	_picture_leaves(root, TEX + "lib_jednota_front_glass.png", V.DOOR_LEAVES, Vector3(0, hh * 0.5, dd * 0.5 + 0.03), Vector2(ww, hh), 1.0, _leaf_glass())
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.24, 0.29, 0.32, 0.16)
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	for hl in holes:
		var g := _face(root, Vector3((float(hl[0]) + float(hl[1])) * 0.5, (float(hl[2]) + float(hl[3])) * 0.5, dd * 0.5 - 0.1), Vector2(float(hl[1]) - float(hl[0]), float(hl[3]) - float(hl[2])), Vector3(0, 0, 1), glass)
		g.set_meta("retro_skip", true)
	# Solid to the front itself: half a metre short of it, you walked your eye through the picture.
	_solid(root, Vector3(0, hh * 0.5, 0.025), Vector3(ww - 0.4, hh, dd - 0.15))
	# Up to its door: the shop's floor stands on the plinth (JEDNOTA_VIEW.FLOOR_Y).
	var step := _mat(TEX_CAMP + "concrete.png", Color(0.82, 0.82, 0.78), Vector2(2.0, 0.4))
	for i in 3:
		_box(root, Vector3(0, 0.11 + 0.22 * float(2 - i), dd * 0.5 + 0.17 + 0.3 * float(i)), Vector3(2.6, 0.22 * float(3 - i) + 0.02, 0.3), step)
	await breath()
	for h: float in [3.0, 12.0, _hour]:
		_update_jednota(h)
		await breath()
	return root


## The sales room behind the glass: lit with its tubes and Mrs Novotna at the counter
## while it is open (town_trip.HOURS: 7-17), dark after.
func _update_jednota(h: float) -> void:
	var shop = spots.get("jednota") if spots.has("jednota") else null
	var root: Node3D = shop as Node3D if shop != null else get_node_or_null("Jednota") as Node3D
	if root == null:
		return
	var lit := 1 if (h >= 7.0 and h < 17.0) else 0
	if lit == _jednota_lit and root.get_node_or_null("SalesRoom") != null:
		return
	_jednota_lit = lit
	var sales: Node3D = _shell(root, "SalesRoom", lit)
	spots["jednota_shell"] = sales
	if sales.get_child_count() > 0:
		return
	sales.position = JEDNOTA_VIEW.origin()
	var built: Dictionary = JEDNOTA_VIEW.build(sales, null, lit == 1)
	if lit == 0:
		_jednota_night_tube(sales, built)


## A shop's room behind its glass for its open hours and for its shut: both made with the village,
## the hour only shows the other one (made again it was 10-30 ms in the middle of the game on the
## stroke of the hour, wherever you were). Named as the shop's views look for it.
func _shell(root: Node3D, called: String, lit: int) -> Node3D:
	var key := "%s%d" % [called, lit]
	var was := root.get_node_or_null(called) as Node3D
	var shown: Node3D = _shells.get(key)
	if was != null and was != shown:
		was.name = called + "Aside"
		was.visible = false
	if shown == null:
		shown = Node3D.new()
		_shells[key] = shown
		root.add_child(shown)
	shown.name = called
	shown.visible = true
	return shown


## The closed shop after dark: the one tube they leave on, the dying one, the shelves cold
## in its light behind the glass and a little of it out on the pavement.
var _jednota_tube: Dictionary = {}
var _jtube_t := 1.0
var _jtube_out := 0.0


func _jednota_night_tube(sales: Node3D, built: Dictionary) -> void:
	var tubes: Array = built.get("tubes", [])
	if tubes.size() < 2:
		return
	var tube := tubes[1] as MeshInstance3D
	var m := tube.material_override as StandardMaterial3D
	m.emission_enabled = true
	m.emission = Color(0.9, 0.96, 1.0)
	var l := OmniLight3D.new()
	l.light_color = Color(0.82, 0.9, 1.0)
	l.light_energy = 1.1
	l.omni_range = 7.0
	l.position = tube.position + Vector3(0, -0.3, 0)
	sales.add_child(l)
	_jednota_tube = {"light": l, "mat": m}
	_show_jednota_tube(_station_night)


func _show_jednota_tube(on: bool) -> void:
	if _jednota_tube.is_empty():
		return
	(_jednota_tube["light"] as OmniLight3D).visible = on
	(_jednota_tube["mat"] as StandardMaterial3D).emission_energy_multiplier = 1.5 if on else 0.0


## Mostly on, now and then a stutter.
func _tick_jednota_tube(delta: float) -> void:
	if _jednota_tube.is_empty():
		return
	_jtube_t -= delta
	if _jtube_t <= 0.0:
		_jtube_t = _rng.randf_range(0.06, 0.3) if _jtube_out > 0.0 else _rng.randf_range(3.0, 14.0)
		_jtube_out = 0.0 if _jtube_out > 0.0 else 1.0
	var on := _jtube_out <= 0.0 or fmod(_smoke_t * 19.0, 1.0) < 0.3
	(_jednota_tube["light"] as OmniLight3D).light_energy = 1.1 if on else 0.14
	(_jednota_tube["mat"] as StandardMaterial3D).emission_energy_multiplier = 1.5 if on else 0.1


## The pub U Jezera: an old inn with its eaves to the street, the name painted on the
## plaster over the windows by a signwriter long ago.
## Since 3. 11. its windows are glass you see through (pub_view.gd): the inn hollow behind
## its front, the taproom built in it, lit while it is open (`_update_pub`).
const PUB_VIEW = preload("res://scripts/town/pub_view.gd")
const PUB_STREET = preload("res://scripts/town/pub_street.gd")
const STREET_LIFE = preload("res://scripts/town/street_life.gd")
var _pub_lit := -1
var _pub_street


func _pub(at: Vector3) -> void:
	var wall := _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(0.78, 0.86, 0.74), Vector2(3.0, 1.0))
	if ResourceLoader.exists(TEX + "lib_pub_front_glass.png") and not _front_meta("lib_pub_front").is_empty():
		var inn: Node3D = await _pub_hollow(at, wall)
		var hh: float = _front_meta("lib_pub_front")["m"][1]
		_letters(inn, "hostinec", Vector3(0, hh * 0.67, 5.0), Vector3(0, 0, 1))
		spots["pub"] = inn
		spots["pub_door"] = w(at + Vector3(0, 0, 5.0 + 1.2))
		return
	var built := _eaves_house("lib_pub_front", at, 1.0, 10.0, wall, 0.12)
	if built.is_empty():
		var size := Vector3(14.0, 4.6, 10.0)
		var root := _block(at, size, wall)
		spots["pub_face"] = _face(root, Vector3(0, 2.3, size.z * 0.5), Vector2(8.2, 4.6), Vector3(0, 0, 1), _mat(_first([TEX + "pub_front.png"]), Color(0.6, 0.66, 0.56)))
		_letters(root, "hostinec", Vector3(0, 3.7, size.z * 0.5), Vector3(0, 0, 1))
		spots["pub"] = root
	else:
		var root: Node3D = built[0]
		var front: Array = built[1]
		var h: float = _front_meta("lib_pub_front")["m"][1]
		_letters(root, "hostinec", Vector3(0, h * 0.67, 5.0), Vector3(0, 0, 1))
		spots["pub_face"] = front[0]
		if front[2] != null:
			spots["pub_lit"] = front[2]
		spots["pub"] = root
	spots["pub_door"] = w(at + Vector3(0, 0, 5.0 + 1.2))


## The pub's building, hollow: _eaves_house's walls, roof and gables, the front wall round
## its windows behind the picture with its holes, the glass, a solid core, the taproom.
func _pub_hollow(at: Vector3, wall: Material) -> Node3D:
	var V = PUB_VIEW
	var ww: float = V.W
	var hh: float = V.H
	var dd: float = V.DEPTH
	var wh := hh * (1.0 - 0.12)
	var side := _side_mat("lib_pub_front", wall)
	var root := Node3D.new()
	root.position = at
	root.name = "Pub"
	add_child(root)
	_box(root, Vector3(0, wh * 0.5, -dd * 0.5 + 0.1), Vector3(ww, wh, 0.2), _tiled(side, Vector3(ww, wh, 0.2)))
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(float(sx) * (ww * 0.5 - 0.1), wh * 0.5, 0), Vector3(0.2, wh, dd), _tiled(side, Vector3(0.2, wh, dd)))
	var rise := dd * 0.38
	var ang := atan2(rise, dd * 0.5)
	var half := dd * 0.5 + 0.4
	var tiles := _roof_mat(false, Vector3(ww, 3.0, half / cos(ang)))
	for s in [-1.0, 1.0]:
		var r := _box(root, Vector3(0, wh + rise - half * tan(ang) * 0.5 + 0.08, float(s) * half * 0.5), Vector3(ww + 0.5, 0.14, half / cos(ang)), tiles)
		r.rotation.x = float(s) * ang
		var eave_y := wh + 0.08 - 0.4 * rise / (dd * 0.5)
		_box(root, Vector3(0, eave_y - 0.1, float(s) * (half - 0.05)), Vector3(ww + 0.5, 0.1, 0.12), _house_mats()["tin"])
	_box(root, Vector3(0, wh + rise + 0.15, 0), Vector3(ww + 0.5, 0.12, 0.26), _house_mats()["ridge"])
	for e in [-1.0, 1.0]:
		var g := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(dd, rise - 0.06, 0.12)
		g.mesh = pm
		g.material_override = side
		g.position = Vector3(float(e) * (ww * 0.5 - 0.08), wh + (rise - 0.06) * 0.5, 0)
		g.rotation.y = PI * 0.5
		root.add_child(g)
	# A ceiling over the taproom so the roof's inside is never seen through the glass.
	_box(root, Vector3(ww - 0.4, 0.1, dd - 0.4), Vector3(0, wh - 0.05, 0), _mat("", Color(0.2, 0.18, 0.16)))
	var holes: Array = []
	for r2 in V.PANES:
		holes.append([float(r2[0]) / V.PX_M - ww * 0.5, float(r2[2]) / V.PX_M - ww * 0.5, hh - float(r2[3]) / V.PX_M, hh - float(r2[1]) / V.PX_M])
	# And round the double door (its leaves walked through: V.DOOR_LEAVES).
	var pl: Rect2 = V.DOOR_LEAVES[0]
	var pr: Rect2 = V.DOOR_LEAVES[1]
	var door_hole := [pl.position.x / V.PX_M - ww * 0.5, pr.end.x / V.PX_M - ww * 0.5, hh - pl.end.y / V.PX_M, hh - pl.position.y / V.PX_M]
	for p in KIT.wall_pieces(ww * 0.5, wh, holes + [door_hole]):
		_box(root, Vector3((float(p[0]) + float(p[1])) * 0.5, (float(p[2]) + float(p[3])) * 0.5, dd * 0.5 - 0.08), Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), 0.16), side)
	_front_quad(root, "lib_pub_front_glass", Vector3(0, hh * 0.5, dd * 0.5), 1.0, Vector2(ww, hh), V.DOOR_LEAVES)
	_picture_leaves(root, TEX + "lib_pub_front_glass.png", V.DOOR_LEAVES, Vector3(0, hh * 0.5, dd * 0.5 + 0.03), Vector2(ww, hh), 1.0, _mat(TEX_CAMP + "door_wood.png", Color(0.42, 0.3, 0.2)))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.24, 0.29, 0.32, 0.16)
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	for hl in holes:
		var gl := _face(root, Vector3((float(hl[0]) + float(hl[1])) * 0.5, (float(hl[2]) + float(hl[3])) * 0.5, dd * 0.5 - 0.1), Vector2(float(hl[1]) - float(hl[0]), float(hl[3]) - float(hl[2])), Vector3(0, 0, 1), glass)
		gl.set_meta("retro_skip", true)
	_solid(root, Vector3(0, wh * 0.5, 0.025), Vector3(ww - 0.4, wh, dd - 0.15))
	await breath()
	for h: float in [3.0, 12.0, _hour]:
		_update_pub(h)
		await breath()
	return root


## The taproom behind the glass: lit with Kubat and his regulars while the pub is open
## (town_trip.HOURS: 10-23), dark after.
func _update_pub(h: float) -> void:
	var inn = spots.get("pub") if spots.get("pub") is Node3D else get_node_or_null("Pub")
	var root: Node3D = inn as Node3D
	if root == null or root.name != "Pub":
		return
	# (Lit a little past its hours: the lamps go window by window, pub_street.gd.)
	var lit := 1 if (h >= 10.0 and h < PUB_STREET.CLOSE_TO) else 0
	if _pub_street != null and is_instance_valid(_pub_street):
		_pub_street.set_hour(h)
	if lit == _pub_lit and root.get_node_or_null("Taproom") != null:
		return
	_pub_lit = lit
	var tap: Node3D = _shell(root, "Taproom", lit)
	spots["pub_shell"] = tap
	if tap.get_child_count() == 0:
		tap.position = PUB_VIEW.origin()
		PUB_VIEW.build(tap, null, lit == 1)
		# After dark, from the street: its smoke, its guests (pub_street.gd).
		if lit == 1:
			_pub_street = PUB_STREET.new()
			tap.add_child(_pub_street)
			_pub_street.build()
	if _pub_street != null and is_instance_valid(_pub_street):
		_pub_street.set_on(_station_night and lit == 1)


## The chapel of the Virgin Mary, set back from the street in its walled yard: its baroque
## front (lib_chapel.png) on a church built round the room inside (chapel_view.gd, one plan:
## the nave under its vault, the arch, the lower presbytery behind it), its walls as thick as
## a church's and clear of the room's own, a steep tiled roof over the nave and a lower one
## over the presbytery, the oval windows' dirty glass on the sides where they are inside (lit
## by the candles at night; from inside the room has its own), the lamp over the door. The
## room stands in it in the camp's one world (town_room). Till 11. 11. it was a small house,
## bigger inside than out; Richard had it built as big as it is inside.
const CHAPEL_VIEW = preload("res://scripts/town/chapel_view.gd")


func _chapel(at: Vector3) -> void:
	var V = CHAPEL_VIEW
	var wall := _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(0.95, 0.92, 0.84), Vector2(2.0, 1.0))
	var side := _side_mat("lib_chapel", wall)
	var root := Node3D.new()
	root.name = "Chapel"
	root.position = at
	add_child(root)
	var fy: float = V.FLOOR_Y
	# The outer walls stand this far clear of the room's own (no two faces in one plane).
	var gap := 0.11
	var hw: float = V.W * 0.5
	var ow: float = V.W + V.WALL_T * 2.0
	var fz: float = V.FRONT_Z
	var bz: float = V.BACK_Z
	var nave_back: float = -V.D * 0.5 - V.ARCH_T
	var pw: float = V.PRES_W * 0.5 + V.WALL_T
	# The front picture as wide as the nave's walls, its own eave the walls' top.
	var meta := _front_meta("lib_chapel")
	var pic: Vector2 = V.front_size()
	var eave := 5.0
	if not meta.is_empty():
		eave = (1.0 - float(meta["eave"])) * pic.y
	var s: float = pic.x / 6.2
	# The nave: its sides, the front wall behind the picture, its back either side of the
	# presbytery (the arch's wall inside is its gable's foot).
	var nave_len := fz - nave_back + 0.4
	var nave_mid := (fz + nave_back - 0.4) * 0.5
	for sx in [-1.0, 1.0]:
		var sz := Vector3(V.WALL_T - gap, eave, nave_len)
		_box(root, Vector3(float(sx) * (hw + gap + sz.x * 0.5), eave * 0.5, nave_mid), sz, _tiled(side, sz), true)
		var bk := Vector3(ow * 0.5 - pw, eave, 0.8)
		_box(root, Vector3(float(sx) * (pw + bk.x * 0.5), eave * 0.5, nave_back), bk, _tiled(side, bk), true)
	# The front wall, the doorway through it from the nave's floor (V.door_rect).
	var fw := Vector3(ow, eave, V.WALL_T - gap)
	var dr: Rect2 = V.door_rect()
	for p in KIT.wall_pieces(ow * 0.5, eave, [[dr.position.x, dr.end.x, fy, fy + dr.end.y]]):
		var ps := Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), fw.z)
		_box(root, Vector3((float(p[0]) + float(p[1])) * 0.5, (float(p[2]) + float(p[3])) * 0.5, fz - fw.z * 0.5), ps, _tiled(side, ps), true)
	# Its roof: steep, tiled, the gable at the back inside the arch's wall.
	var rise := 3.8
	# (Its gable inside the arch's wall, clear of the nave's room; its front end behind the picture.)
	_church_roof(root, side, ow, eave, rise, nave_back - 0.15, fz - 0.05, nave_back + 0.3)
	# The presbytery behind it: lower, narrower, its own roof.
	var pe: float = fy + V.PRES_Y + V.PRES_WALL + 0.25
	var plen := nave_back - bz
	for sx in [-1.0, 1.0]:
		var ps := Vector3(V.WALL_T - gap, pe, plen)
		_box(root, Vector3(float(sx) * (V.PRES_W * 0.5 + gap + ps.x * 0.5), pe * 0.5, (nave_back + bz) * 0.5), ps, _tiled(side, ps), true)
	var pb := Vector3(pw * 2.0, pe, V.WALL_T - gap)
	_box(root, Vector3(0, pe * 0.5, bz + pb.z * 0.5), pb, _tiled(side, pb), true)
	_church_roof(root, side, pw * 2.0, pe, 1.65, bz - 0.3, nave_back + 0.1, bz + 0.15)
	# A stone band round its foot.
	var band: Material = _house_mats()["sill"]
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(float(sx) * (ow * 0.5 + 0.03), 0.2, nave_mid), Vector3(0.06, 0.4, nave_len), band)
		_box(root, Vector3(float(sx) * (pw + 0.03), 0.2, (nave_back + bz) * 0.5), Vector3(0.06, 0.4, plen), band)
	_box(root, Vector3(0, 0.2, bz - 0.03), Vector3(pw * 2.0, 0.4, 0.06), band)
	# The front: the picture, the step up to the door.
	# (Its portal's two leaves hung where they are painted, walked through: V.DOOR_LEAVES.)
	_front_quad(root, "lib_chapel", Vector3(0, pic.y * 0.5, fz), 1.0, pic, V.DOOR_LEAVES)
	_picture_leaves(root, TEX + "lib_chapel.png", V.DOOR_LEAVES, Vector3(0, pic.y * 0.5, fz + 0.03), pic, 1.0, _mat(TEX_CAMP + "door_wood.png", Color(0.36, 0.27, 0.19)))
	_box(root, Vector3(0, fy * 0.5, fz + 0.35), Vector3(1.9 * s, fy, 0.7), band)
	# The oval windows' dirty glass where the room has them (chapel_view._windows): seen from
	# outside only (from inside the room's own windows are there).
	if ResourceLoader.exists(TEX_CAMP + "chapel_oval.png"):
		var oval := StandardMaterial3D.new()
		oval.albedo_texture = load(TEX_CAMP + "chapel_oval.png")
		oval.albedo_color = Color(0.62, 0.6, 0.58)
		oval.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		oval.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		oval.alpha_scissor_threshold = 0.5
		oval.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		# At night the candles inside show through the dirty glass (chapel_view.gd).
		oval.emission_enabled = true
		oval.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		oval.emission_texture = oval.albedo_texture
		oval.emission = Color(1.0, 0.6, 0.3)
		oval.emission_energy_multiplier = 0.0
		_chapel_oval = oval
		var tex: Texture2D = oval.albedo_texture
		var size := Vector2(1.35 * float(tex.get_width()) / float(tex.get_height()), 1.35)
		for sx in [-1.0, 1.0]:
			for wz in V.NAVE_WINDOWS_Z:
				_face(root, Vector3(float(sx) * (ow * 0.5 + 0.012), fy + V.NAVE_WINDOW_Y, float(wz)), size, Vector3(float(sx), 0, 0), oval)
			_face(root, Vector3(float(sx) * (pw + 0.012), fy + V.PRES_Y + 2.7, nave_back - V.PRES_D * 0.5), size, Vector3(float(sx), 0, 0), oval)
	spots["chapel"] = root
	spots["chapel_door"] = w(V.DOOR_STEP)
	# A lamp in its bracket over the door, on at night, not always steadily.
	if ResourceLoader.exists(TEX_CAMP + "wall_lamp.png"):
		var door := at + Vector3(0, 0, fz + 0.12)
		var lm := _cut_mat(TEX_CAMP + "wall_lamp.png")
		var lt: Texture2D = lm.albedo_texture
		var lw := 0.42 * float(lt.get_width()) / float(lt.get_height())
		_face(self, door + Vector3(0, 2.92 * s, 0.03), Vector2(lw, 0.42), Vector3(0, 0, 1), lm)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.5)
		l.light_energy = 1.2
		l.omni_range = 6.0
		l.position = door + Vector3(0, 2.92 * s - 0.17, 0.5)
		l.visible = false
		add_child(l)
		var g := _glow(door + Vector3(0, 2.92 * s - 0.06, 0.12), 0.5)
		_chapel_bulb = [l, g]


## A church's gable roof over a block `width` across from `eave` up `rise` to its ridge, the
## ridge along z from `z0` to `z1` (the overhangs in them), tiled, with its gable at `gable_z`.
func _church_roof(root: Node3D, side: Material, width: float, eave: float, rise: float, z0: float, z1: float, gable_z: float) -> void:
	var length := z1 - z0
	var mid := (z0 + z1) * 0.5
	var ang := atan2(rise, width * 0.5)
	var half := width * 0.5 + 0.35
	var tiles := _roof_mat(false, Vector3(half / cos(ang), 3.0, length))
	for s in [-1.0, 1.0]:
		var r := _box(root, Vector3(float(s) * half * 0.5, eave + rise - half * tan(ang) * 0.5 + 0.08, mid), Vector3(half / cos(ang), 0.14, length), tiles)
		r.rotation.z = -float(s) * ang
	_box(root, Vector3(0, eave + rise + 0.15, mid), Vector3(0.26, 0.12, length), _house_mats()["ridge"])
	var g := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(width, rise - 0.06, 0.3)
	g.mesh = pm
	g.material_override = side
	g.position = Vector3(0, eave + (rise - 0.06) * 0.5, gable_z)
	root.add_child(g)




## The motel: tube letters MOTEL standing on its roof on their brackets over the
## entrance, LESNA in white metal beside them; the tubes light up after dark. Since 3. 11.
## the whole block from its plan (motel_block.gd: the gallery, the stairs, the rooms
## behind real windows); the old painted box only while its pictures are missing.
const MOTEL_BLOCK = preload("res://scripts/town/motel_block.gd")


func _motel(at: Vector3) -> void:
	if ResourceLoader.exists(TEX + "motel_plaster.png") and ResourceLoader.exists(TEX + "motel_window.png"):
		var block = MOTEL_BLOCK.new()
		block.position = at
		add_child(block)
		await block.build(self)
		spots["motel"] = block
		spots["motel_block"] = block
		# Its street door, walked through (town_trip.door_node).
		if block.entry != null:
			spots["motel_entry"] = block.entry
		if block.neon != null:
			spots["motel_neon"] = block.neon
		spots["motel_door"] = w(block.door_spot(0))
		return
	var wall := _mat(TEX_CAMP + "concrete.png", Color(0.9, 0.84, 0.72), Vector2(4.0, 2.0))
	var size := Vector3(22.0, 6.4, 9.0)
	var root := _block(at, size, wall, "flat")
	# Its front faces the road (north, -z).
	_face(root, Vector3(0, 3.2, -size.z * 0.5), Vector2(22.0, 6.4), Vector3(0, 0, -1), _mat(_first([TEX + "motel_front.png"]), Color(0.7, 0.6, 0.5), Vector2(2.0, 1.0)))
	# Its rooms go round: the same windows on the ends and along the back.
	_face(root, Vector3(0, 3.2, size.z * 0.5), Vector2(22.0, 6.4), Vector3(0, 0, 1), _mat(_first([TEX + "motel_front.png"]), Color(0.66, 0.57, 0.48), Vector2(2.0, 1.0)))
	for sx in [-1.0, 1.0]:
		_face(root, Vector3(sx * size.x * 0.5, 3.2, 0), Vector2(size.z, 6.4), Vector3(sx, 0, 0), _mat(_first([TEX + "motel_front.png"]), Color(0.68, 0.58, 0.49), Vector2(size.z / 11.0, 1.0)))
	var dark := _mat("", Color(0.16, 0.16, 0.17))
	var fz := -size.z * 0.5 + 0.35
	for x in [-8.2, -5.4, -1.9]:
		_box(root, Vector3(x, size.y + 0.75, fz + 0.12), Vector3(0.08, 1.5, 0.08), dark)
	_box(root, Vector3(-5.0, size.y + 0.3, fz + 0.12), Vector3(7.2, 0.08, 0.08), dark)
	var neon := _letters(root, "motel", Vector3(-6.6, size.y + 0.7, fz), Vector3(0, 0, -1))
	_letters(root, "motel_lesna", Vector3(-2.4, size.y + 0.45, fz), Vector3(0, 0, -1))
	if neon != null:
		neon.name = "MotelSign"
		spots["motel_neon"] = neon.material_override
	spots["motel_door"] = w(at + Vector3(-6.0, 0, -size.z * 0.5 - 1.2))
	spots["motel"] = root


func _station(at: Vector3) -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	# The canopy on four pillars over two pumps, the kiosk behind.
	var steel := _mat(TEX_CAMP + "galvanized.png", Color(0.94, 0.94, 0.92), Vector2(1.0, 4.0))
	var side_pic := TEX + "pump_side.png"
	var red := _mat(side_pic, Color(1, 1, 1), Vector2(1.0, 1.0)) if ResourceLoader.exists(side_pic) else _mat("", Color(0.82, 0.1, 0.08))
	for p in [Vector3(-6, 0, -3), Vector3(6, 0, -3), Vector3(-6, 0, 3), Vector3(6, 0, 3)]:
		_box(root, p + Vector3(0, 2.4, 0), Vector3(0.3, 4.8, 0.3), steel, true)
		# The red band round each pillar's foot, kicked by bumpers.
		_box(root, p + Vector3(0, 0.45, 0), Vector3(0.34, 0.9, 0.34), red)
	# The canopy: weathered concrete panels underneath, streaked white sheet at the edge.
	_box(root, Vector3(0, 5.0, 0), Vector3(14.0, 0.5, 8.0), _tiled(_mat(TEX_CAMP + "concrete.png", Color(0.95, 0.95, 0.93), Vector2(3.0, 2.0)), Vector3(14.0, 0.5, 8.0)))
	_box(root, Vector3(0, 4.9, -4.02), Vector3(14.0, 0.5, 0.06), _mat(side_pic, Color(1, 1, 1), Vector2(14.0, 0.5)) if ResourceLoader.exists(side_pic) else _mat("", Color(0.82, 0.1, 0.08)))
	# Under it no rain falls.
	var canopy_dry := ONE_WORLD_ROOM.dry(root, "CanopyDry")
	canopy_dry.position = Vector3(0, 2.4, 0)
	canopy_dry.size = Vector3(14.0, 4.8, 8.0)
	# BENZINA in white metal letters along the red fascia.
	_letters(root, "benzina", Vector3(0, 4.9, -4.05), Vector3(0, 0, -1))
	var pump_face := _mat(_first([TEX + "fuel_pump.png"]), Color(0.8, 0.2, 0.15))
	var pumps: Array = []
	for x in [-2.6, 2.6]:
		var island := _box(root, Vector3(x, 0.1, 0), Vector3(1.4, 0.2, 3.0), _mat(TEX_CAMP + "concrete.png", Color(0.78, 0.78, 0.74), Vector2(1.0, 2.0)), true)
		island.name = "Island"
		var body := _box(root, Vector3(x, 1.0, 0), Vector3(0.9, 1.7, 0.6), red, true)
		_face(root, Vector3(x, 1.0, -0.3), Vector2(0.9, 1.7), Vector3(0, 0, -1), pump_face)
		_face(root, Vector3(x, 1.0, 0.3), Vector2(0.9, 1.7), Vector3(0, 0, 1), pump_face)
		pumps.append(w(at + Vector3(x, 0, -1.2)))
		body.name = "Pump"
	spots["pumps"] = pumps
	# Under the canopy three fluorescent tubes in their fittings, lit at night (one of
	# them going), and their hum.
	var tubes: Array = []
	for x in [-4.0, 0.0, 4.0]:
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.86, 0.9, 0.88)
		tm.emission_enabled = true
		tm.emission = Color(0.86, 0.96, 0.92)
		tm.emission_energy_multiplier = 0.0
		_box(root, Vector3(x, 4.72, 0.0), Vector3(2.4, 0.08, 0.22), _mat(TEX_CAMP + "galvanized.png", Color(0.7, 0.7, 0.68)))
		_box(root, Vector3(x, 4.67, 0.0), Vector3(2.2, 0.05, 0.12), tm)
		var tl := OmniLight3D.new()
		tl.light_color = Color(0.82, 0.92, 0.86)
		tl.light_energy = 3.2
		tl.omni_range = 10.0
		tl.omni_attenuation = 1.0
		tl.position = Vector3(x, 4.3, 0.0)
		tl.visible = false
		root.add_child(tl)
		tubes.append({"mat": tm, "light": tl})
	spots["station_tubes"] = tubes
	var buzz := AudioStreamPlayer3D.new()
	var bs = load("res://assets/sfx/motel/neon_buzz.ogg") if ResourceLoader.exists("res://assets/sfx/motel/neon_buzz.ogg") else null
	if bs != null:
		bs = (bs as AudioStream).duplicate()
		if bs is AudioStreamOggVorbis:
			(bs as AudioStreamOggVorbis).loop = true
		buzz.stream = bs
		buzz.volume_db = -14.0
		buzz.unit_size = 3.0
		buzz.max_distance = 22.0
		buzz.position = Vector3(0, 4.4, 0)
		root.add_child(buzz)
		spots["station_buzz"] = buzz
	# By the islands and the kiosk: the oil rack, the air post, the bin with the towels,
	# old tyres.
	for v in [["oil_rack", 0.95, Vector3(-3.6, 0, 5.2)], ["air_post", 1.25, Vector3(6.9, 0, 1.5)], ["bin_towels", 1.1, Vector3(-2.3, 0.2, 1.2)], ["tyres", 0.62, Vector3(4.6, 0, 5.4)]]:
		_station_prop(root, str(v[0]), float(v[1]), v[2])
	var kiosk := Node3D.new()
	kiosk.name = "Kiosk"
	kiosk.position = Vector3(0, 0, 9.0)
	root.add_child(kiosk)
	var kwall := _mat(TEX_CAMP + "concrete.png", Color(0.9, 0.9, 0.88), Vector2(3.0, 1.0))
	if ResourceLoader.exists(TEX + "kiosk_front_glass.png"):
		await _kiosk_hollow(kiosk, kwall)
	else:
		_box(kiosk, Vector3(0, 1.6, 0), Vector3(10.0, 3.2, 6.0), kwall, true)
		_face(kiosk, Vector3(0, 1.6, -3.0), Vector2(5.7, 3.2), Vector3(0, 0, -1), _mat(_first([TEX + "kiosk_front.png"]), Color(0.7, 0.72, 0.74)))
	_box(kiosk, Vector3(0, 3.3, 0), Vector3(10.4, 0.2, 6.4), _mat("", Color(0.3, 0.3, 0.3)))
	spots["kiosk"] = kiosk
	spots["kiosk_door"] = w(at + Vector3(0, 0, 9.0 - 4.2))
	# The toilet in the kiosk's east end (wc_view.gd): its own node where it stands, its door on
	# the kiosk's east side hung in it (the kiosk's node keeps only its own door). Its click in
	# _hotspots.
	var wc := Node3D.new()
	wc.name = "KioskWc"
	wc.transform = kiosk.transform * WC_VIEW.in_kiosk()
	root.add_child(wc)
	if ResourceLoader.exists(TEX_CAMP + "wc_door_out.png"):
		_wc_door(wc)
	spots["wc"] = wc
	spots["wc_door"] = w(at + Vector3(0, 0, 9.0) + Vector3(WC_DOOR.x + 1.2, 0, WC_DOOR.z))
	spots["station"] = root


func _station_prop(root: Node3D, tex: String, height: float, at: Vector3) -> void:
	var path := TEX + tex + ".png"
	if not ResourceLoader.exists(path):
		return
	var t: Texture2D = load(path)
	var sp := Sprite3D.new()
	sp.name = "StationThing"
	sp.texture = t
	sp.pixel_size = height / float(t.get_height())
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = true
	sp.offset = Vector2(0, float(t.get_height()) * 0.5)
	sp.position = at
	root.add_child(sp)


## Since 3. 11. the kiosk's window and door are glass you see through (kiosk_view.gd): its
## box hollow, the front wall cut round the glass behind the picture with its holes, the
## little shop built in it, lit while it is open (`_update_kiosk`).
const KIOSK_VIEW = preload("res://scripts/town/kiosk_view.gd")
## The toilet in the kiosk's east end, its door on the kiosk's east wall (wc_view.KIOSK_DOOR:
## the kiosk's own frame, x east, z to the back).
const WC_VIEW = preload("res://scripts/town/wc_view.gd")
const WC_DOOR: Vector3 = WC_VIEW.KIOSK_DOOR
var _kiosk_lit := -1


## The toilet's steel door in its node (wc_view.in_kiosk): the picture with its leaf cut out, the
## leaf hung where it is painted (on its right edge, the handle on its left), walked through.
func _wc_door(wc: Node3D) -> void:
	var V = WC_VIEW
	var path := TEX_CAMP + "wc_door_out.png"
	var at: Vector3 = V.door_pic_at()
	var m := _cut_mat(path)
	m.albedo_color = Color(0.9, 0.9, 0.9)
	m.albedo_texture = PAINTED_DOOR.cut_texture(m.albedo_texture, [V.DOOR_LEAF])
	_face(wc, at, V.DOOR_PIC, Vector3(0, 0, 1), m)
	# (_face stands its quad a centimetre out: the leaf's plane is from there.)
	var leaves := _picture_leaves(wc, path, [V.DOOR_LEAF], at + Vector3(0, 0, 0.01), V.DOOR_PIC, 1.0, _mat(TEX_CAMP + "galvanized.png", Color(0.5, 0.5, 0.48)), m.albedo_color)
	for l in leaves:
		(l as Node).set_meta("hinge_right", true)


func _kiosk_hollow(kiosk: Node3D, kwall: Material) -> void:
	var V = KIOSK_VIEW
	var b: Vector3 = V.BOX
	_box(kiosk, Vector3(0, b.y * 0.5, b.z * 0.5 - 0.1), Vector3(b.x, b.y, 0.2), _tiled(kwall, Vector3(b.x, b.y, 0.2)))
	_box(kiosk, Vector3(-(b.x * 0.5 - 0.1), b.y * 0.5, 0), Vector3(0.2, b.y, b.z), _tiled(kwall, Vector3(0.2, b.y, b.z)))
	# The east wall round the toilet's door (walked through: wc_view.kiosk_hole, along the wall;
	# _wc_door hangs it when its picture is there).
	var wc_holes: Array = [WC_VIEW.kiosk_hole()] if ResourceLoader.exists(TEX_CAMP + "wc_door_out.png") else []
	for p in KIT.wall_pieces(b.z * 0.5, b.y, wc_holes):
		var ps := Vector3(0.2, float(p[3]) - float(p[2]), float(p[1]) - float(p[0]))
		_box(kiosk, Vector3(b.x * 0.5 - 0.1, (float(p[2]) + float(p[3])) * 0.5, (float(p[0]) + float(p[1])) * 0.5), ps, _tiled(kwall, ps))
	var holes: Array = []
	for r in V.PANES:
		holes.append([V.W * 0.5 - float(r[2]) / V.PX_M, V.W * 0.5 - float(r[0]) / V.PX_M, V.H - float(r[3]) / V.PX_M, V.H - float(r[1]) / V.PX_M])
	# And round the whole door (its glazed leaf walked through: V.DOOR_LEAF).
	var dl: Rect2 = V.DOOR_LEAF
	var door_hole := [V.W * 0.5 - dl.end.x / V.PX_M, V.W * 0.5 - dl.position.x / V.PX_M, V.H - dl.end.y / V.PX_M, V.H - dl.position.y / V.PX_M]
	for p in KIT.wall_pieces(b.x * 0.5, b.y, holes + [door_hole]):
		_box(kiosk, Vector3((float(p[0]) + float(p[1])) * 0.5, (float(p[2]) + float(p[3])) * 0.5, -b.z * 0.5 + 0.08), Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), 0.16), kwall)
	var face_mat := _cut_mat(TEX + "kiosk_front_glass.png")
	face_mat.albedo_texture = PAINTED_DOOR.cut_texture(face_mat.albedo_texture, [V.DOOR_LEAF])
	var face_at := Vector3(0, 1.6, -b.z * 0.5 - 0.02)
	_face(kiosk, face_at, Vector2(V.W, V.H), Vector3(0, 0, -1), face_mat)
	_picture_leaves(kiosk, TEX + "kiosk_front_glass.png", [V.DOOR_LEAF], face_at + Vector3(0, 0, -0.01), Vector2(V.W, V.H), -1.0, _leaf_glass(), face_mat.albedo_color)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.24, 0.29, 0.32, 0.16)
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	for hl in holes:
		var g := _face(kiosk, Vector3((float(hl[0]) + float(hl[1])) * 0.5, (float(hl[2]) + float(hl[3])) * 0.5, -b.z * 0.5 + 0.1), Vector2(float(hl[1]) - float(hl[0]), float(hl[3]) - float(hl[2])), Vector3(0, 0, -1), glass)
		g.set_meta("retro_skip", true)
	_solid(kiosk, Vector3(0, b.y * 0.5, 0.025), Vector3(b.x - 0.4, b.y, b.z - 0.05))
	await breath()
	for h: float in [3.0, 12.0, _hour]:
		_update_kiosk(h, kiosk)
		await breath()


## A picture with holes, cut out by its alpha (the kiosk's front).
func _cut_mat(path: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.albedo_color = Color(0.86, 0.87, 0.88)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	return m


## The shop behind the kiosk's glass: lit with Mrs Lojzova at the counter 6-21.
func _update_kiosk(h: float, kiosk: Node3D = null) -> void:
	if kiosk == null:
		var k = spots.get("kiosk")
		kiosk = k as Node3D if k is Node3D else null
	if kiosk == null or not ResourceLoader.exists(TEX + "kiosk_front_glass.png"):
		return
	var lit := 1 if (h >= 6.0 and h < 21.0) else 0
	if lit == _kiosk_lit and kiosk.get_node_or_null("Shop") != null:
		return
	_kiosk_lit = lit
	var shop: Node3D = _shell(kiosk, "Shop", lit)
	spots["kiosk_shell"] = shop
	if shop.get_child_count() == 0:
		shop.position = KIOSK_VIEW.origin()
		shop.basis = KIOSK_VIEW.basis()
		KIOSK_VIEW.build(shop, null, lit == 1)


# ── the stops ───────────────────────────────────────────────────────────────

## The stop for the camp: a shelter on the south side, open to the road (its local +z
## faces north).
func _stop_south() -> void:
	var concrete := _mat(_first([TEX + "stop_concrete.png", TEX_CAMP + "concrete.png"]), Color(0.86, 0.84, 0.8))
	var root := Node3D.new()
	root.position = Vector3(-2.0, 0, 6.4)
	root.rotation.y = PI
	if GEO_MODE:
		# West of the real street at the stop, open to the road (its +z towards it).
		var a := GEO.at(GEO.stop_s("liblice") - 3.0, -6.2)
		root.position = unw(a["p"])
		var to_road: Vector3 = unw(a["p"] + _right(a["dir"])) - root.position
		root.rotation.y = atan2(to_road.x, to_road.z)
	add_child(root)
	# The shelter, open to the road (south).
	_box(root, Vector3(0, 1.2, -0.9), Vector3(4.2, 2.4, 0.18), concrete, true)
	_box(root, Vector3(-2.0, 1.2, 0), Vector3(0.16, 2.4, 1.9), concrete, true)
	_box(root, Vector3(2.0, 1.2, 0), Vector3(0.16, 2.4, 1.9), concrete, true)
	_box(root, Vector3(0, 2.5, 0.1), Vector3(4.7, 0.18, 2.5), concrete)
	var shelter_dry := ONE_WORLD_ROOM.dry(root, "ShelterDry")
	shelter_dry.position = Vector3(0, 1.2, 0.1)
	shelter_dry.size = Vector3(4.7, 2.4, 2.5)
	var planks := _mat(TEX_CAMP + "planks_grey.png", Color(0.7, 0.62, 0.5))
	_box(root, Vector3(0, 0.45, -0.72), Vector3(3.4, 0.06, 0.45), planks)
	for bx in [-1.4, 1.4]:
		_box(root, Vector3(bx, 0.22, -0.72), Vector3(0.14, 0.44, 0.4), concrete)
	# You can sit and wait on it.
	var bench := Node3D.new()
	bench.position = Vector3(0, 0, -0.72)
	root.add_child(bench)
	_seat(bench, Vector3(3.2, 0.9, 0.6))
	_pole(root, Vector3(-2.8, 0, 1.3), "LIBLICE", "town")


## The stop for Hlubocany: only a pole by the square.
func _stop_north() -> void:
	var root := Node3D.new()
	root.position = Vector3(10.0, 0, -5.6)
	if GEO_MODE:
		var b := GEO.at(GEO.stop_s("liblice") + 6.0, 5.4)
		root.position = unw(b["p"])
		var to_road: Vector3 = unw(b["p"] - _right(b["dir"])) - root.position
		root.rotation.y = atan2(to_road.x, to_road.z)
	add_child(root)
	_pole(root, Vector3(0, 0, 0), "LIBLICE", "town_through")
	if GEO_MODE:
		var post = preload("res://scripts/town/fingerpost.gd")
		post.put(self, GEO.stop_s("liblice") + 10.4, 6.05, [["NÁVES", 0], ["MOTEL", 0], ["JEDNOTA", 0]])
		# The 380 home is on the other side of the road.
		post.put(self, GEO.stop_s("liblice") + 62.0, -5.2, [["BUS 380", 0], ["KEMP", 0]], true)


## A stop pole: the bus sign, the name, a timetable case (clickable).
func _pole(root: Node3D, at: Vector3, stop_name: String, stop_id: String) -> void:
	# The yellow ticket machine beside it, facing the road.
	preload("res://scripts/town/ticket_machine.gd").place(root, at + Vector3(0.8, 0, 0.1), 0.0, "town")
	var grey := _mat("", Color(0.42, 0.44, 0.42))
	_box(root, at + Vector3(0, 1.4, 0), Vector3(0.08, 2.8, 0.08), grey)
	_box(root, at + Vector3(0, 0.1, 0), Vector3(0.3, 0.2, 0.3), _mat(TEX_CAMP + "concrete.png", Color(0.8, 0.8, 0.78)))
	var sign_mat := _mat(_first([TEX + "stop_sign.png"]), Color(0.9, 0.9, 0.86))
	var plate := _box(root, at + Vector3(0, 2.5, 0), Vector3(0.74, 0.56, 0.03), grey)
	var first := root.get_child_count()
	for f in [Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		_face(root, at + Vector3(0, 2.5, 0) + f * 0.02, Vector2(0.74, 0.56), f, sign_mat)
		_sign(root, at + Vector3(0, 2.07, 0) + f * 0.025, f, stop_name, 32, Color(0.08, 0.08, 0.1), 0.0045)
	_box(root, at + Vector3(0, 2.07, 0), Vector3(1.1, 0.24, 0.04), _mat("", Color(0.92, 0.9, 0.84)))
	# Its tin in a wind: twisted on the pole a hair and knocked back, in steps.
	STEP_MOTION.attach(plate, "rattle", Vector3.UP, 0.03, {"shift": Vector3(0, 0, 0.004), "from": 0.6, "with": root.get_children().slice(first)})
	var case_mat := _mat(_first([TEX + "timetable_case.png"]), Color(0.6, 0.62, 0.6))
	_box(root, at + Vector3(0, 1.45, 0.06), Vector3(0.46, 0.62, 0.05), _mat("", Color(0.55, 0.56, 0.55)))
	_face(root, at + Vector3(0, 1.45, 0.09), Vector2(0.46, 0.62), Vector3(0, 0, 1), case_mat)
	var body := StaticBody3D.new()
	body.set_meta("building_type", "trip_timetable")
	body.set_meta("stop", "town")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.8, 0.3)
	shape.shape = box
	body.add_child(shape)
	body.position = at + Vector3(0, 1.45, 0.12)
	root.add_child(body)
	if stop_id == "town_through":
		body.set_meta("stop", "town")


const POND_SHADER = preload("res://materials/lake_water.gdshader")
const REEDS := "res://assets/textury/world/reeds.png"
var _pond_mat: ShaderMaterial


## Reeds thick in the pond's corners and thin along its long sides, standing in the water.
func _pond_reeds(pond: Vector3) -> void:
	if not ResourceLoader.exists(REEDS):
		return
	var t: Texture2D = load(REEDS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4111
	for c in [Vector2(-5.2, -3.2), Vector2(5.2, -3.2), Vector2(-5.2, 3.2), Vector2(5.2, 3.2), Vector2(-1.5, 3.4), Vector2(2.4, -3.4)]:
		var n := 5 if absf(c.x) > 5.0 else 2
		for k in n:
			var sp := Sprite3D.new()
			sp.name = "Reeds"
			sp.texture = t
			var h := rng.randf_range(0.9, 1.5)
			sp.pixel_size = h / float(t.get_height())
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sp.shaded = true
			sp.flip_h = rng.randf() < 0.5
			sp.offset = Vector2(0, float(t.get_height()) * 0.5)
			sp.position = pond + Vector3(c.x + rng.randf_range(-0.6, 0.6), 0.02, c.y + rng.randf_range(-0.4, 0.4))
			add_child(sp)


## The pond as lit as the hour: dark at night with a glint of the moon, bright by day.
func _pond_light(h: float) -> void:
	if _pond_mat == null:
		return
	var day := clampf(minf((h - 5.0) / 2.0, (21.0 - h) / 2.0), 0.0, 1.0)
	_pond_mat.set_shader_parameter("light_level", lerpf(0.14, 1.0, day))
	_pond_mat.set_shader_parameter("sky_col", Color(0.58, 0.64, 0.7).lerp(Color(0.12, 0.14, 0.22), 1.0 - day))


func _lamps() -> void:
	var lights: Array = []
	var pic := TEX + "sodium_lamp.png"
	var xs: Array = [-66.0, -40.0, -12.0, 18.0, 44.0]
	if GEO_MODE:
		# Down the south end too, the stop's shelter lit (_south_end).
		var sx := unw(GEO.stop_point("liblice")["p"]).x
		xs = [sx - 40.0, sx - 14.0, sx + 18.0] + xs
	for x in xs:
		var at := Vector3(x, 0, -4.2)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 4.2
		l.omni_range = 15.0
		l.omni_attenuation = 1.05
		l.position = at + Vector3(0, 5.4, 0.6)
		l.visible = false
		add_child(l)
		if ResourceLoader.exists(pic):
			var glow := _lamp_post(at, pic)
			lights.append([l, glow])
			# In a gale the lamp knocks about on its arm: its light on the road trembles, in
			# steps (step_motion.gd).
			STEP_MOTION.attach(l, "rattle", Vector3.UP, 0.0, {"shift": Vector3(0.05, 0.03, 0.05), "from": 0.7, "with": [get_child(get_child_count() - 1)]})
			continue
		var post := _mat(TEX_CAMP + "concrete.png", Color(0.78, 0.78, 0.76))
		_box(self, at + Vector3(0, 2.6, 0), Vector3(0.16, 5.2, 0.16), post, true)
		_box(self, at + Vector3(0, 5.15, 0.6), Vector3(0.1, 0.1, 1.3), post)
		var bulb := StandardMaterial3D.new()
		bulb.albedo_color = Color(0.6, 0.58, 0.5)
		bulb.emission_enabled = true
		_box(self, at + Vector3(0, 5.05, 1.15), Vector3(0.4, 0.14, 0.3), bulb)
		lights.append([l, bulb])
	# The chapel's bulb (built before these) is switched with them.
	if not _chapel_bulb.is_empty():
		lights.append(_chapel_bulb)
	spots["lamps"] = lights


var _chapel_bulb: Array = []
var _chapel_oval: StandardMaterial3D
var _bulb_t := 12.0


## A soft round glow at `at` (an effect, turned to you), lit by set_night: its material.
func _glow(at: Vector3, size: float) -> StandardMaterial3D:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in 12:
		for x in 12:
			var d := Vector2(x - 5.5, y - 5.5).length() / 6.0
			img.set_pixel(x, y, Color(1.0, 0.74, 0.42, clampf(1.0 - d, 0.0, 1.0) * (0.9 if d < 0.45 else 0.45)))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.emission_enabled = true
	m.emission = Color(0, 0, 0)
	m.albedo_color = Color(1, 1, 1, 0)
	var q := MeshInstance3D.new()
	q.name = "Glow"
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	q.material_override = m
	q.position = at
	q.set_meta("retro_skip", true)
	add_child(q)
	return m


## Lamp post `pic` (a sprite turned to you, the post on `at`) and the glow over its head:
## the glow's material comes back, for set_night to light.
const LAMP_H := 6.2
const LAMP_POST_PX := 10
const LAMP_HEAD_PX := Vector2(41, 22)


func _lamp_post(at: Vector3, pic: String) -> StandardMaterial3D:
	var t: Texture2D = load(pic)
	var px := LAMP_H / float(t.get_height())
	var sp := Sprite3D.new()
	sp.name = "LampPost"
	sp.texture = t
	sp.pixel_size = px
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = true
	# The post's foot on `at` (it stands at the picture's left).
	sp.offset = Vector2(float(t.get_width()) * 0.5 - float(LAMP_POST_PX), float(t.get_height()) * 0.5)
	sp.position = at
	add_child(sp)
	_solid(self, at + Vector3(0, 2.6, 0), Vector3(0.2, 5.2, 0.2))
	# The glow: a soft round patch over the glass, turned with the post.
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	for y in 12:
		for x in 12:
			var d := Vector2(x - 5.5, y - 5.5).length() / 6.0
			img.set_pixel(x, y, Color(1.0, 0.7, 0.36, clampf(1.0 - d, 0.0, 1.0) * (0.9 if d < 0.45 else 0.45)))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.emission_enabled = true
	m.emission = Color(0, 0, 0)
	m.albedo_color = Color(1, 1, 1, 0)
	var q := MeshInstance3D.new()
	q.name = "LampGlow"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.75, 0.75)
	# Over the glass, where the picture has it from the post (in its pixels).
	qm.center_offset = Vector3((LAMP_HEAD_PX.x - float(LAMP_POST_PX)) * px, (float(t.get_height()) - LAMP_HEAD_PX.y) * px, 0.02)
	q.mesh = qm
	q.material_override = m
	q.position = at
	q.set_meta("retro_skip", true)
	add_child(q)
	return m


## The naves across the road from the Jednota and the pub, as in Liblice ("Ve Stare
## vsi"): grass with trodden paths, the little pond in its stone rim, the war memorial
## facing the road, the white bell pillar (zvonicka) with the stone cross beside it,
## lime trees and benches. The houses on its far side look over it at the road.
func _green() -> void:
	var stone := _mat(TEX_CAMP + "plaster_stone.png", Color(0.82, 0.8, 0.76), Vector2(3.0, 1.0))
	var pond := Vector3(8.0, 0, 20.0)
	var water := _plane(self, pond + Vector3(0, 0.05, 0), Vector2(12.0, 8.0), _mat(TEX_CAMP + "lake_water.png", Color(0.56, 0.62, 0.6), Vector2(3.0, 2.0)))
	if water is GeometryInstance3D:
		var wm := ShaderMaterial.new()
		wm.shader = POND_SHADER
		wm.set_shader_parameter("water_tex", load(TEX_CAMP + "lake_water.png"))
		wm.set_shader_parameter("tex_scale", 0.16)
		wm.set_shader_parameter("tint", Color(0.38, 0.46, 0.36))
		wm.set_shader_parameter("deep", Color(0.2, 0.24, 0.18))
		# No shore to go deeper from: the same all over.
		wm.set_shader_parameter("shore_z", Vector2(-1000.0, -900.0))
		wm.set_shader_parameter("sky_col", Color(0.58, 0.64, 0.7))
		wm.set_shader_parameter("wind", 0.12)
		(water as GeometryInstance3D).material_override = wm
		(water as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pond_mat = wm
	_pond_reeds(pond)
	for side in [[Vector3(0, 0.2, -4.1), Vector3(12.4, 0.4, 0.3)], [Vector3(0, 0.2, 4.1), Vector3(12.4, 0.4, 0.3)], [Vector3(-6.1, 0.2, 0), Vector3(0.3, 0.4, 8.2)], [Vector3(6.1, 0.2, 0), Vector3(0.3, 0.4, 8.2)]]:
		_box(self, pond + side[0], side[1], stone, true)
	spots["pond"] = w(pond)
	# Trodden paths across the grass: from the stop to the memorial, from the road down
	# to the pond, round to the houses beyond.
	var dirt := _mat(_first([TEX + "dirt_path.png", TEX_CAMP + "gravel_road.png"]), TRODDEN.TINT)
	var nth := 0
	for p in [[Vector3(1.0, 0, 6.0), Vector3(25.0, 0, 11.2)], [Vector3(13.0, 0, 5.4), Vector3(9.0, 0, 15.6)], [Vector3(15.0, 0, 21.0), Vector3(26.0, 0, 28.6)], [Vector3(-5.0, 0, 9.0), Vector3(-3.0, 0, 28.6)]]:
		# (A hair apart in height: where two cross they would fight.)
		var up := Vector3(0, 0.03 + 0.004 * float(nth), 0)
		nth += 1
		TRODDEN.lay(self, (p[0] as Vector3) + up, (p[1] as Vector3) + up, 1.25, dirt, TRODDEN.dice(nth))
	# The memorial to the fallen, facing the road: a stone with a cross and the names.
	var mem := Vector3(26.0, 0, 13.0)
	_box(self, mem + Vector3(0, 0.15, 0), Vector3(2.0, 0.3, 1.4), stone, true)
	_box(self, mem + Vector3(0, 1.3, 0), Vector3(1.0, 2.0, 0.5), _mat(TEX_CAMP + "plaster_stone.png", Color(0.7, 0.7, 0.68)), true)
	_box(self, mem + Vector3(0, 2.6, 0), Vector3(0.12, 0.7, 0.12), stone)
	_box(self, mem + Vector3(0, 2.75, 0), Vector3(0.5, 0.12, 0.12), stone)
	# Cut into the stone: PADLYM and the two wars' years.
	for row in [["pomnik_padlym", 1.95], ["pomnik_1918", 1.55], ["pomnik_1945", 1.3]]:
		_letters(self, str(row[0]), mem + Vector3(0, float(row[1]), -0.25), Vector3(0, 0, -1))
	spots["memorial"] = w(mem)
	# Benches round the pond, looking at it.
	_bench(Vector3(8.0, 0, 14.6), 0.0)
	_bench(Vector3(0.6, 0, 20.0), PI * 0.5)
	_bench(Vector3(15.4, 0, 20.0), -PI * 0.5)
	spots["bench"] = w(Vector3(8.0, 0, 14.6))
	_zvonicka(Vector3(-6.0, 0, 13.5))
	_stone_cross(Vector3(-2.6, 0, 12.0))
	# Lindens round the green (world_generator.gd's linden: bole, dome, leaf cards).
	if worldgen != null and worldgen.has_method("_tree_mesh"):
		var k := 0
		for t in [Vector3(19.5, 0, 8.8), Vector3(33.0, 0, 21.0), Vector3(-8.5, 0, 22.5), Vector3(-9.0, 0, 9.5)]:
			_linden(self, t, 0.95 + 0.06 * float(k % 3), 1.3 * float(k))
			_solid(self, t + Vector3(0, 1.5, 0), Vector3(0.8, 3.0, 0.8))
			k += 1


## A linden (world_generator.gd's): its bole and limbs, the crown, the leaf cards.
func _linden(parent: Node3D, at: Vector3, size: float, yaw: float) -> void:
	for part in [["linden_trunk", worldgen._tree_material("bark", 0)], ["linden_crown", worldgen._tree_material("leaf", 0)], ["linden_cards", worldgen._tree_material("leaf_cards", 1)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = worldgen._tree_mesh(str(part[0]))
		mi.material_override = part[1]
		mi.position = at
		mi.rotation.y = yaw
		mi.scale = Vector3.ONE * size
		parent.add_child(mi)


## A bench: plank seat and back, looking along `yaw` (0 = towards +z).
func _bench(at: Vector3, yaw: float) -> void:
	_park_bench(self, at, yaw)


## A park bench the way the national committee set them out: two cast concrete sides,
## three seat slats and three back slats of planed wood in faded green paint, the back
## leaning a little. You can sit on it (building_type "town_bench": town_trip.gd sits you
## down looking the way it faces, local +z).
func _park_bench(parent: Node3D, at: Vector3, yaw: float) -> Node3D:
	var wood := _mat(TEX_CAMP + "planks_grey.png", Color(0.42, 0.56, 0.4), Vector2(2.0, 0.3))
	var concrete := _mat(TEX_CAMP + "concrete.png", Color(0.72, 0.72, 0.7), Vector2(0.3, 0.3))
	var bolts := _mat("", Color(0.18, 0.16, 0.14))
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	parent.add_child(root)
	for x in [-0.78, 0.78]:
		_box(root, Vector3(x, 0.21, 0.02), Vector3(0.1, 0.42, 0.5), concrete)
		_box(root, Vector3(x, 0.02, 0.02), Vector3(0.14, 0.04, 0.56), concrete)
		var arm := _box(root, Vector3(x, 0.66, -0.2), Vector3(0.09, 0.5, 0.09), concrete)
		arm.rotation.x = -0.25
	for k in 3:
		_box(root, Vector3(0, 0.44, -0.14 + float(k) * 0.15), Vector3(1.86, 0.035, 0.12), wood)
	for k in 3:
		var slat := _box(root, Vector3(0, 0.6 + float(k) * 0.13, -0.24 - float(k) * 0.035), Vector3(1.86, 0.1, 0.03), wood)
		slat.rotation.x = -0.25
	for x in [-0.78, 0.78]:
		_box(root, Vector3(x, 0.465, 0.0), Vector3(0.12, 0.012, 0.3), bolts)
	_solid(root, Vector3(0, 0.25, 0.0), Vector3(1.8, 0.5, 0.5))
	_seat(root, Vector3(1.8, 0.9, 0.7))
	return root


## What you sit down on: town_trip._sit looks at its parent, and sits you looking along its +z.
func _seat(bench: Node3D, size: Vector3) -> void:
	var seat := StaticBody3D.new()
	seat.collision_layer = 1 << 11
	seat.collision_mask = 0
	seat.set_meta("building_type", "town_bench")
	seat.add_to_group("town_bench")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	seat.add_child(shape)
	seat.position = Vector3(0, 0.5, 0.05)
	bench.add_child(seat)


## The side street (Za Kaplickou): off the main road west of the chapel, north between
## the gardens, then bending right towards the east behind the Jednota and the pub,
## older patched asphalt without kerbs; three houses on its outer side, a farmyard gate,
## a lamp at the bend, a bench under the chapel's wall.
func _side_street() -> void:
	var asphalt := _mat(_first([TEX + "asphalt.png", TEX_CAMP + "gravel_road.png"]), Color(0.6, 0.6, 0.6), Vector2(1.0, 6.0))
	var pts: Array = [Vector3(-33.6, 0, -3.4), Vector3(-33.6, 0, -36.0)]
	var centre := Vector3(-33.6 + 14.0, 0, -36.0)
	for k in range(1, 9):
		var a := PI * 0.5 * float(k) / 8.0
		pts.append(centre + Vector3(-14.0 * cos(a), 0, -14.0 * sin(a)))
	pts.append(Vector3(36.0, 0, -50.0))
	for i in pts.size() - 1:
		var a2: Vector3 = pts[i]
		var b2: Vector3 = pts[i + 1]
		var length := a2.distance_to(b2) + 0.5
		var m := (asphalt as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.uv1_scale = Vector3(1.0, length / 5.0, 1.0)
		var pl := _plane(self, (a2 + b2) * 0.5 + Vector3(0, 0.014, 0), Vector2(5.0, length), m)
		pl.rotation.y = atan2(b2.x - a2.x, b2.z - a2.z)
	spots["side_street"] = pts
	var white := _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(1.0, 0.98, 0.94), Vector2(3.0, 1.0))
	var houses: Array = spots.get("houses", [])
	var gi := houses.size()
	for row in [["lib_gable_grey", -12.0, 31], ["lib_gable_red", 0.0, 37], ["lib_gable_white", 12.0, 41]]:
		var house := _gable_house(str(row[0]), float(row[1]), -55.0, 1.0, 12.0, white, {"kind": gi, "number": int(row[2]), "eternit": str(row[0]) == "lib_gable_grey"})
		if not house.is_empty():
			houses.append(house)
			gi += 1
	spots["houses"] = houses
	_farm_wall(23.0, -55.0, 1.0)
	_park_bench(self, Vector3(-30.2, 0, -14.0), PI * 0.5)
	# Where it bends (L17, walk-through of 6. 11.: down the side street from the main one you
	# looked straight out into the field): a farm's barn across the end of the view, its
	# long side to you, past the bend.
	_eaves_house("lib_barn", Vector3(-33.0, 0, -62.5), 1.0, 10.0, _mat(TEX_CAMP + "brick_red.png", Color(0.86, 0.78, 0.7), Vector2(3.0, 1.0)), 0.2)


## The chapel's yard (L18, walk-through of 6. 11.: the chapel stood on bare ground): a low
## whitewashed wall with a tiled cap round it, open where the path from the pavement comes
## in to the door between two pillars, the side street along its west side; two lindens
## in the yard. The chapel is 6 m wide round x = -28, its front at z = -18.5.
func _chapel_yard() -> void:
	var plaster := _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(1.0, 0.97, 0.9), Vector2(3.0, 1.0))
	var x0 := -30.85
	var x1 := -19.5
	var zf := -7.2
	var zb := -27.8
	var gap := 0.95
	# The gate before the chapel's door; the west wall whole (the small chapel's side was a
	# piece of it till 11. 11.).
	var cx: float = CHAPEL_VIEW.VILLAGE.x
	var runs := [[Vector3(x0, 0, zf), Vector3(cx - gap, 0, zf)], [Vector3(cx + gap, 0, zf), Vector3(x1, 0, zf)],
		[Vector3(x1, 0, zf), Vector3(x1, 0, zb)], [Vector3(x1, 0, zb), Vector3(x0, 0, zb)],
		[Vector3(x0, 0, zf), Vector3(x0, 0, zb)]]
	for r in runs:
		_low_wall(r[0], r[1], plaster)
	# The gate's two pillars.
	for sx in [-1.0, 1.0]:
		var p := Vector3(cx + sx * (gap + 0.22), 0, zf)
		_box(self, p + Vector3(0, 0.6, 0), Vector3(0.44, 1.2, 0.44), _tiled(plaster, Vector3(0.44, 1.2, 0.44)), true)
		_box(self, p + Vector3(0, 1.26, 0), Vector3(0.54, 0.12, 0.54), _house_mats()["sill"])
	# The path from the pavement to the door.
	var dirt := _mat(_first([TEX + "dirt_path.png", TEX_CAMP + "gravel_road.png"]), TRODDEN.TINT)
	TRODDEN.lay(self, Vector3(cx, 0.035, -5.3), Vector3(cx, 0.035, CHAPEL_VIEW.VILLAGE.z + CHAPEL_VIEW.FRONT_Z + 0.4), 1.5, dirt, TRODDEN.dice(9), 0.07)
	if worldgen != null and worldgen.has_method("_tree_mesh"):
		# (Along the east wall, clear of the chapel built to its size, 11. 11.)
		for t in [[Vector3(-20.6, 0, -10.6), 0.8], [Vector3(-20.6, 0, -24.4), 0.9]]:
			_linden(self, t[0], float(t[1]), _rng.randf() * TAU)
			_solid(self, (t[0] as Vector3) + Vector3(0, 1.5, 0), Vector3(0.7, 3.0, 0.7))


## A low wall from `a` to `b` (along x or z): 0.75 m of plaster, a cap of tiles.
func _low_wall(a: Vector3, b: Vector3, plaster: Material) -> void:
	var length := a.distance_to(b)
	if length < 0.2:
		return
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var mid := (a + b) * 0.5
	var size := Vector3(length, 0.75, 0.36) if along_x else Vector3(0.36, 0.75, length)
	_box(self, mid + Vector3(0, 0.375, 0), size, _tiled(plaster, size), true)
	var cap := Vector3(size.x + (0.0 if along_x else 0.14), 0.1, size.z + (0.14 if along_x else 0.0))
	_box(self, mid + Vector3(0, 0.8, 0), cap, _roof_mat(false, cap))


## Where Liblice starts (the user 6. 11.: "I feel the houses are not there till I get off the
## bus as I come in"): in the real land the stop is south of the street, and the street
## began thirty metres past it; the bus pulled in with grass at every window and you got
## off facing a field. Bylanska is built up all the way down past the stop: gabled houses
## and a cube house or two from the sign on, both sides, fronts to the road and set back a
## step further than in the street, with their gardens, fences and washing like the rest
## (town_dressing.gd); the ruin and old Vondra's track keep their places between them.
## [front, metres along the road from the stop, side (+1 the side the bus from the camp
## lets you off), depth, number by the door]
const SOUTH_END := [
	["lib_gable_ochre", -42.0, 1.0, 14.0, 141], ["lib_kostka", -30.0, 1.0, 9.0, 150],
	["lib_gable_white", -17.0, 1.0, 13.0, 152], ["lib_gable_red", 12.0, 1.0, 13.0, 160],
	["lib_gable_grey", -30.0, -1.0, 13.0, 148], ["lib_gable_red", -17.0, -1.0, 12.0, 133],
	["lib_gable_white", 11.0, -1.0, 13.0, 154], ["lib_kostka", 24.0, -1.0, 9.0, 158],
]
const SOUTH_SET_BACK := 10.5


func _south_end() -> void:
	if not GEO_MODE:
		return
	var sx := unw(GEO.stop_point("liblice")["p"]).x
	var walls := {
		"ochre": _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(1.0, 0.92, 0.7), Vector2(3.0, 1.0)),
		"white": _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(1.0, 1.0, 1.0), Vector2(3.0, 1.0)),
		"red": _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(0.86, 0.5, 0.42), Vector2(3.0, 1.0)),
		"grey": _mat(_first([TEX_CAMP + "roughcast_wall.png", TEX + "village_plaster.png"]), Color(0.82, 0.82, 0.8), Vector2(3.0, 1.0)),
	}
	var houses: Array = spots.get("houses", [])
	var gi := houses.size()
	for row in SOUTH_END:
		var fid: String = row[0]
		var x: float = sx + float(row[1])
		var side: float = row[2]
		# A house on the +z side looks to -z (at the road), and the other way.
		var f := -side
		var opts := {"kind": gi, "number": int(row[4])}
		var house := {}
		if fid == "lib_kostka":
			house = _hip_house(fid, x, side * SOUTH_SET_BACK, f, float(row[3]), walls["grey"], opts)
		else:
			var colour := fid.trim_prefix("lib_gable_")
			house = _gable_house(fid, x, side * SOUTH_SET_BACK, f, float(row[3]), walls.get(colour, walls["white"]), dict_merge(opts, {"eternit": colour == "grey"}))
		if not house.is_empty():
			houses.append(house)
			gi += 1
	spots["houses"] = houses


## The bell pillar on the green: a white plastered pillar, an open belfry with the little
## bell, a tin cap and a cross.
func _zvonicka(at: Vector3) -> void:
	var white := _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(1.0, 1.0, 0.98), Vector2(1.0, 2.0))
	var tin := _mat("", Color(0.36, 0.38, 0.36))
	var root := Node3D.new()
	root.position = at
	add_child(root)
	_box(root, Vector3(0, 0.15, 0), Vector3(1.3, 0.3, 1.3), _mat(TEX_CAMP + "plaster_stone.png", Color(0.7, 0.7, 0.68)), true)
	_box(root, Vector3(0, 1.45, 0), Vector3(0.95, 2.3, 0.95), white, true)
	_box(root, Vector3(0, 2.67, 0), Vector3(1.1, 0.14, 1.1), white)
	for c in [Vector3(-0.4, 0, -0.4), Vector3(0.4, 0, -0.4), Vector3(-0.4, 0, 0.4), Vector3(0.4, 0, 0.4)]:
		_box(root, c + Vector3(0, 3.2, 0), Vector3(0.14, 0.95, 0.14), white)
	_box(root, Vector3(0, 3.72, 0), Vector3(1.1, 0.12, 1.1), white)
	var bronze := _mat(TEX_CAMP + "galvanized.png", Color(0.62, 0.46, 0.22))
	var bell := MeshInstance3D.new()
	bell.name = "Bell"
	var bm := CylinderMesh.new()
	bm.radial_segments = 8
	bm.rings = 1
	bm.top_radius = 0.1
	bm.bottom_radius = 0.23
	bm.height = 0.38
	bell.mesh = bm
	bell.material_override = bronze
	bell.position = Vector3(0, 3.22, 0)
	root.add_child(bell)
	_box(root, Vector3(0, 3.46, 0), Vector3(0.1, 0.1, 0.1), bronze)
	_box(root, Vector3(0, 3.56, 0), Vector3(0.7, 0.05, 0.05), _mat(TEX_CAMP + "log_bark.png", Color(0.6, 0.5, 0.4)))
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.radial_segments = 4
	cm.rings = 1
	cm.top_radius = 0.02
	cm.bottom_radius = 0.92
	cm.height = 0.8
	cap.mesh = cm
	cap.material_override = tin
	cap.position = Vector3(0, 4.18, 0)
	cap.rotation.y = PI * 0.25
	root.add_child(cap)
	_box(root, Vector3(0, 4.85, 0), Vector3(0.05, 0.55, 0.05), tin)
	_box(root, Vector3(0, 4.95, 0), Vector3(0.3, 0.05, 0.05), tin)
	spots["zvonicka"] = w(at)


## The stone wayside cross beside it, on its stepped plinth.
func _stone_cross(at: Vector3) -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	_solid(root, Vector3(0, 0.7, 0), Vector3(0.8, 1.4, 0.8))
	_station_prop(root, "cross", 3.4, Vector3.ZERO)


# ── the street fronts (tools/artgen/town_facades.py) ────────────────────────

const SIGN_PX_M := 48.0

## What town_facades.py measured on each front: picture size in metres, the walls at the
## bottom (fractions), where the gable or roof starts (fraction from the top).
var _fronts: Dictionary = {}


func _front_meta(fid: String) -> Dictionary:
	if _fronts.is_empty() and ResourceLoader.exists(TEX + "lib_facades.json"):
		var j = load(TEX + "lib_facades.json")
		if j is JSON and j.data is Dictionary:
			_fronts = j.data
	if not ResourceLoader.exists(TEX + fid + ".png"):
		return {}
	return _fronts.get(fid, {})


## The picture on a quad in front of the wall, cut out by its alpha; its windows lit
## from the _win picture of an evening. Returns [mesh, dark, lit or null].
func _front_quad(parent: Node3D, fid: String, pos: Vector3, facing: float, size: Vector2, cut: Array = []) -> Array:
	var dark := StandardMaterial3D.new()
	# (A painted door made leaves is cut out before the quad is in the tree: the retro look takes
	# a material's picture as it meets it, a later one was never seen.)
	dark.albedo_texture = PAINTED_DOOR.cut_texture(load(TEX + fid + ".png"), cut) if not cut.is_empty() else load(TEX + fid + ".png")
	dark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	dark.alpha_scissor_threshold = 0.5
	dark.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	dark.roughness = 1.0
	var lit: StandardMaterial3D = null
	if ResourceLoader.exists(TEX + fid + "_win.png"):
		lit = dark.duplicate() as StandardMaterial3D
		lit.emission_enabled = true
		lit.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		lit.emission_texture = load(TEX + fid + "_win.png")
		lit.emission = Color(1.0, 0.78, 0.45)
		lit.emission_energy_multiplier = 1.5
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.position = pos + Vector3(0, 0, facing * 0.03)
	mi.rotation.y = 0.0 if facing > 0.0 else PI
	mi.material_override = dark
	parent.add_child(mi)
	return [mi, dark, lit]


## A place's painted door made leaves you walk through (scripts/painted_door.gd; the room behind
## stands in the building, town_room): its picture `path` (the front made with the door cut out
## already: _front_quad's `cut`, or PAINTED_DOOR.cut_texture), the leaves' pixels `leaves` (two
## side by side a double door, door_anim pairs them), the front quad's middle `quad_at` in its
## plane and `size`, `facing` +1 / -1, `tint` the front's colour. Each leaf "Door1", "Door2"...
## is a box of `body` with the door's own pixels on it, both sides (a glass leaf: `body` glass,
## the picture's clear glass in its face).
func _picture_leaves(parent: Node3D, path: String, leaves: Array, quad_at: Vector3, size: Vector2, facing: float, body: Material, tint := Color(1, 1, 1)) -> Array:
	var tex: Texture2D = load(path)
	var face := StandardMaterial3D.new()
	face.albedo_texture = tex
	face.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	face.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	face.alpha_scissor_threshold = 0.5
	face.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	face.roughness = 1.0
	face.cull_mode = BaseMaterial3D.CULL_DISABLED
	face.albedo_color = tint
	var out: Array = []
	for i in leaves.size():
		out.append(PAINTED_DOOR.leaf(parent, "Door%d" % (i + 1), tex, leaves[i], quad_at, size, facing, body, face))
	return out


## A glass leaf's body: thin tinted glass, both sides.
func _leaf_glass() -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.24, 0.29, 0.32, 0.16)
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return glass


## Lettering (tools/artgen/lettering.py) on a wall: a cut-out quad its own size
## (SIGN_PX_M pixels a metre). With a _glow picture it can light up (set the returned
## material's emission energy).
func _letters(parent: Node3D, sname: String, pos: Vector3, facing: Vector3) -> MeshInstance3D:
	var path := TEX + "sign_%s.png" % sname
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	var glow_path := TEX + "sign_%s_glow.png" % sname
	if ResourceLoader.exists(glow_path):
		m.emission_enabled = true
		m.emission = Color(0, 0, 0)
		m.emission_texture = load(glow_path)
		m.emission_energy_multiplier = 0.0
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tex.get_width(), tex.get_height()) / SIGN_PX_M
	mi.mesh = q
	mi.position = pos + facing * 0.05
	mi.rotation.y = atan2(facing.x, facing.z)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## The house's other walls: a tile of plain wall cut from its own front (town_facades.py
## <id>_side.png), so the sides are the colour and the dirt of the gable.
## Fronts whose plain wall is too patchy to tile (the ochre one is brick showing through
## all over: mirrored into a tile it made a kaleidoscope on the back walls; the chapel's
## tiled into false ovals beside its real windows), and the plaster their other walls
## get instead.
const SIDE_FROM := {"lib_gable_ochre": "village_plaster.png", "lib_chapel": "village_plaster.png"}


func _side_mat(fid: String, fallback: Material) -> Material:
	if SIDE_FROM.has(fid) and ResourceLoader.exists(TEX + str(SIDE_FROM[fid])):
		return _mat(TEX + str(SIDE_FROM[fid]), Color(1.0, 0.97, 0.94), Vector2(3.0, 1.0))
	var p := TEX + fid + "_side.png"
	if ResourceLoader.exists(p):
		return _mat(p, Color(1, 1, 1), Vector2(3.0, 1.0))
	return fallback


## The roof tiles (or the grey asbestos-cement slates).
func _roof_mat(eternit: bool, size: Vector3) -> Material:
	var roof_tex := _first([TEX + "roof_eternit.png", TEX + "roof_tiles.png"]) if eternit else _first([TEX + "roof_tiles.png", TEX_CAMP + "corrugated_roof.png"])
	return _tiled(_mat(roof_tex, Color(0.7, 0.4, 0.3) if not eternit else Color(0.9, 0.9, 0.9)), size)


## A house with its gable to the street, the Liblice way: the picture (fid) is the gable
## end; the walls run `depth` back into the yard, the gable's back, the roof and a
## chimney built to fit the picture; windows and the door on the yard side (+x), a
## house number by the right-hand window. Returns the house for town_dressing.
func _gable_house(fid: String, cx: float, front_z: float, facing: float, depth: float, side_wall: Material, opts := {}) -> Dictionary:
	var meta := _front_meta(fid)
	if meta.is_empty():
		return {}
	var W: float = meta["m"][0]
	var H: float = meta["m"][1]
	var eave: float = meta["eave"]
	var ww: float = (float(meta["wall_r"]) - float(meta["wall_l"])) * W
	var wh := (1.0 - eave) * H
	var rise := minf(eave * H, float(opts.get("max_rise", 99.0)))
	var off: float = ((float(meta["wall_l"]) + float(meta["wall_r"])) * 0.5 - 0.5) * W
	side_wall = _side_mat(fid, side_wall)
	var root := Node3D.new()
	root.position = Vector3(cx, 0, front_z - facing * depth * 0.5)
	add_child(root)
	var fz := facing * depth * 0.5
	_box(root, Vector3(off, wh * 0.5, 0), Vector3(ww, wh, depth), _tiled(side_wall, Vector3(ww, wh, depth)), true)
	for end in [-1.0, 1.0]:
		var g := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(ww, rise - 0.06, 0.12)
		g.mesh = pm
		g.material_override = side_wall
		g.position = Vector3(off, wh + (rise - 0.06) * 0.5, end * (depth * 0.5 - 0.08))
		root.add_child(g)
	var ang := atan2(rise, ww * 0.5)
	var half := ww * 0.5 + 0.35
	# A ruin ("ruin" in opts) has no roof left and no chimney: the picture's rafters are it.
	if not bool(opts.get("ruin", false)):
		var tiles := _roof_mat(bool(opts.get("eternit", false)), Vector3(half / cos(ang), 3.0, depth))
		for side in [-1.0, 1.0]:
			var r := _box(root, Vector3(off + side * half * 0.5, wh + rise - half * tan(ang) * 0.5 + 0.08, 0), Vector3(half / cos(ang), 0.14, depth + 0.5), tiles)
			r.rotation.z = -side * ang
		# The chimney through the right slope, towards the back.
		var bare := bool(opts.get("bare", false))
		var chx := off + ww * 0.22
		var roof_y := wh + rise - (ww * 0.22) * tan(ang)
		var chim := Vector3(chx, roof_y + 0.5, -fz * 0.3)
		if not bare:
			_box(root, chim, Vector3(0.55, 1.6, 0.55), _mat(TEX_CAMP + "brick_red.png", Color(0.9, 0.85, 0.8)))
			_box(root, chim + Vector3(0, 0.84, 0), Vector3(0.72, 0.08, 0.72), _house_mats()["sill"])
		if not bare and _rng.randf() < 0.7:
			_chimneys.append(root.position + chim + Vector3(0, 0.9, 0))
		# The ridge tiles, the gutters along both eaves with the downpipe at the back of
		# the yard side, and (on most) the TV aerial on its pole, turned to Liblice.
		_box(root, Vector3(off, wh + rise + 0.15, 0), Vector3(0.26, 0.12, depth + 0.5), _house_mats()["ridge"])
		var eave_y := wh + 0.08 - 0.35 * rise / (ww * 0.5)
		_gutters(root, off, ww, half, eave_y, depth, -fz * 0.94)
		if not bare and _rng.randf() < 0.65:
			_aerial(root, Vector3(off - ww * 0.12, wh + rise + 0.1, -fz * 0.6))
	# The street gable: the picture.
	var front := _front_quad(root, fid, Vector3(0, H * 0.5, fz), facing, Vector2(W, H))
	var lit_windows: Array = spots.get("lit_windows", [])
	if front[2] != null:
		lit_windows.append({"mesh": front[0], "on": _rng.randf_range(17.5, 20.5), "off": _rng.randf_range(21.5, 24.5), "dark": front[1], "lit": front[2]})
	# The yard side: the door near the street, windows further back.
	var yard := Vector3(off + ww * 0.5, 0, 0)
	var kinds: Array = spots.get("window_kinds", [])
	var kind: Array = kinds[int(opts.get("kind", 0)) % kinds.size()] if not kinds.is_empty() else []
	var door_z := fz - facing * 2.2
	var door_mats: Array = spots.get("door_mats", [_mat(TEX_CAMP + "door_wood.png", Color(0.42, 0.3, 0.2))])
	var no_house := bool(opts.get("bare", false))
	if not no_house:
		_face(root, yard + Vector3(0.03, 1.05, door_z), Vector2(1.0, 2.1), Vector3(1, 0, 0), door_mats[int(opts.get("kind", 0)) % door_mats.size()])
	if not bool(opts.get("ruin", false)) and not no_house:
		_porch(root, yard, door_z)
	if not kind.is_empty() and not no_house:
		var k := 1
		while depth * 0.5 - (2.2 + 3.0 * k) > -depth * 0.5 + 1.2:
			var wz := fz - facing * (2.2 + 3.0 * k)
			var win := _face(root, yard + Vector3(0, 1.7, wz), Vector2(1.2, 1.25), Vector3(1, 0, 0), kind[0])
			_box(root, yard + Vector3(0.07, 1.04, wz), Vector3(0.14, 0.05, 1.36), _house_mats()["sill"])
			lit_windows.append({"mesh": win, "on": _rng.randf_range(17.5, 20.5), "off": _rng.randf_range(21.5, 24.5), "dark": kind[0], "lit": kind[1]})
			k += 1
		# Two windows in the back wall over the garden, with their sills.
		if not bool(opts.get("ruin", false)):
			for bx in [-0.24, 0.24]:
				var back := Vector3(off + bx * ww, 1.7, -fz)
				var bwin := _face(root, back, Vector2(1.1, 1.2), Vector3(0, 0, -facing), kind[0])
				lit_windows.append({"mesh": bwin, "on": _rng.randf_range(18.0, 21.0), "off": _rng.randf_range(21.0, 23.5), "dark": kind[0], "lit": kind[1]})
				_box(root, back + Vector3(0, -0.63, -facing * 0.07), Vector3(1.24, 0.05, 0.14), _house_mats()["sill"])
	spots["lit_windows"] = lit_windows
	if opts.has("number"):
		_letters(root, "cp_" + str(opts["number"]), Vector3(off + ww * 0.4 * facing, wh * 0.62, fz + facing * 0.02), Vector3(0, 0, facing))
	_plinth(root, off, ww, depth, fz)
	_front_sills(root, fid, W, H, fz, facing)
	return {"at": root.position, "size": Vector3(ww, wh, depth), "facing": facing, "root": root, "front": fid}


## The 1970s cube house: its picture is the front with the hipped roof's outline; walls
## and a four-sided roof built to fit.
func _hip_house(fid: String, cx: float, front_z: float, facing: float, depth: float, side_wall: Material, opts := {}) -> Dictionary:
	var meta := _front_meta(fid)
	if meta.is_empty():
		return {}
	var W: float = meta["m"][0]
	var H: float = meta["m"][1]
	var eave: float = meta["eave"]
	var ww: float = (float(meta["wall_r"]) - float(meta["wall_l"])) * W
	var wh := (1.0 - eave) * H
	var rise := eave * H
	side_wall = _side_mat(fid, side_wall)
	var root := Node3D.new()
	root.position = Vector3(cx, 0, front_z - facing * depth * 0.5)
	add_child(root)
	_box(root, Vector3(0, wh * 0.5, 0), Vector3(ww, wh, depth), _tiled(side_wall, Vector3(ww, wh, depth)), true)
	var hw := W * 0.5
	var hd := depth * 0.5 + 0.3
	var rl := maxf(0.0, hd - hw)
	var top := wh + rise
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-hw, wh, -hd)
	var b := Vector3(hw, wh, -hd)
	var c := Vector3(hw, wh, hd)
	var d := Vector3(-hw, wh, hd)
	var r1 := Vector3(0, top, -rl)
	var r2 := Vector3(0, top, rl)
	# Clockwise from outside (Godot's front faces).
	for tri in [[r2, c, d], [r1, a, b], [r1, b, c], [r2, r1, c], [r2, d, a], [r1, r2, a]]:
		for p in tri:
			st.set_uv(Vector2(p.x + p.z, p.y * 1.4) / 2.5)
			st.add_vertex(p)
	st.generate_normals()
	var roof := MeshInstance3D.new()
	roof.mesh = st.commit()
	var rm := (_mat(_first([TEX + "roof_eternit.png", TEX + "roof_tiles.png"]), Color(0.9, 0.9, 0.9)) as StandardMaterial3D).duplicate() as StandardMaterial3D
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	roof.material_override = rm
	root.add_child(roof)
	var fz := facing * depth * 0.5
	var front := _front_quad(root, fid, Vector3(0, H * 0.5, fz), facing, Vector2(W, H))
	var lit_windows: Array = spots.get("lit_windows", [])
	if front[2] != null:
		lit_windows.append({"mesh": front[0], "on": _rng.randf_range(17.5, 20.5), "off": _rng.randf_range(21.5, 24.5), "dark": front[1], "lit": front[2]})
	spots["lit_windows"] = lit_windows
	var chim := Vector3(W * 0.2, top - 0.2, 0.0)
	_box(root, chim, Vector3(0.5, 1.4, 0.5), _mat(TEX_CAMP + "brick_red.png", Color(0.9, 0.85, 0.8)))
	_box(root, chim + Vector3(0, 0.74, 0), Vector3(0.66, 0.08, 0.66), _house_mats()["sill"])
	_chimneys.append(root.position + chim + Vector3(0, 0.8, 0))
	# Gutters round all four eaves, the aerial on the top.
	for side in [-1.0, 1.0]:
		_box(root, Vector3(side * (hw - 0.03), wh - 0.07, 0), Vector3(0.12, 0.1, hd * 2.0), _house_mats()["tin"])
		_box(root, Vector3(0, wh - 0.07, side * (hd - 0.03)), Vector3(hw * 2.0, 0.1, 0.12), _house_mats()["tin"])
	_box(root, Vector3(hw - 0.2, (wh - 0.1) * 0.5, -fz * 0.97), Vector3(0.08, wh - 0.1, 0.08), _house_mats()["tin"])
	_aerial(root, Vector3(-W * 0.12, top - 0.1, -rl * 0.5))
	_plinth(root, 0.0, ww, depth, fz)
	_front_sills(root, fid, W, H, fz, facing)
	if opts.has("number"):
		_letters(root, "cp_" + str(opts["number"]), Vector3(-ww * 0.36 * facing, wh * 0.35, fz + facing * 0.02), Vector3(0, 0, facing))
	return {"at": root.position, "size": Vector3(ww, wh, depth), "facing": facing, "root": root, "front": fid}


# ── what a box with a picture on it lacks ─────────────────────────────────────
# Playtest 20. 10.: "the houses better, in the style it is meant to be". The Build
# engine's houses were never flat: things stand out of the walls. Here: a grey roughcast
# plinth round the sides and the back (the street front has its own in the picture), a
# sill under every window, gutters along the eaves with a downpipe, the ridge tiles, a cap
# on each chimney, on most roofs a TV aerial on its pole turned towards the transmitter,
# and at the yard door a concrete step and a little tin canopy.

var _hmats: Dictionary = {}


func _house_mats() -> Dictionary:
	if _hmats.is_empty():
		_hmats = {
			"plinth": _mat(_first([TEX_CAMP + "roughcast_wall.png", TEX_CAMP + "concrete.png"]), Color(0.46, 0.46, 0.44), Vector2(6.0, 0.5)),
			"sill": _mat(TEX_CAMP + "concrete.png", Color(0.72, 0.71, 0.67), Vector2(0.5, 0.2)),
			"tin": _mat("", Color(0.44, 0.46, 0.45)),
			"iron": _mat("", Color(0.2, 0.2, 0.2)),
			"ridge": _mat(_first([TEX + "roof_tiles.png", TEX_CAMP + "corrugated_roof.png"]), Color(0.5, 0.3, 0.24), Vector2(0.3, 4.0)),
			"canopy": _mat(_first([TEX_CAMP + "corrugated_roof.png", TEX + "roof_eternit.png"]), Color(0.7, 0.7, 0.68), Vector2(1.0, 1.0)),
		}
	return _hmats


## The plinth (sokl): a band of grey roughcast 55 cm high, standing 2.5 cm out of the
## two sides and the back of a house whose walls are `ww` wide and `depth` deep round
## x = `cx` (its front at z = `fz`).
func _plinth(root: Node3D, cx: float, ww: float, depth: float, fz: float) -> void:
	var m: Material = _house_mats()["plinth"]
	var h := 0.55
	for side in [-1.0, 1.0]:
		_box(root, Vector3(cx + side * (ww * 0.5 + 0.0125), h * 0.5, 0), Vector3(0.025, h, depth), m)
	_box(root, Vector3(cx, h * 0.5, -fz - signf(fz) * 0.0125), Vector3(ww + 0.05, h, 0.025), m)


## A concrete sill under each window of the front picture (lib_facades.json "windows",
## fractions of the picture); not under a door.
func _front_sills(root: Node3D, fid: String, W: float, H: float, fz: float, facing: float) -> void:
	for win in _front_meta(fid).get("windows", []):
		var x0: float = win[0]
		var x1: float = win[2]
		var bottom := H * (1.0 - float(win[3]))
		if bottom < 0.5:
			continue
		var cx := facing * ((x0 + x1) * 0.5 - 0.5) * W
		_box(root, Vector3(cx, bottom - 0.03, fz + facing * 0.1), Vector3((x1 - x0) * W + 0.16, 0.06, 0.16), _house_mats()["sill"])


## Gutters under both eaves of a saddle roof (`half` out from `off`, its edge at `eave_y`)
## and a downpipe down the yard side's back corner (z = `pipe_z`).
func _gutters(root: Node3D, off: float, ww: float, half: float, eave_y: float, depth: float, pipe_z: float) -> void:
	var tin: Material = _house_mats()["tin"]
	for side in [-1.0, 1.0]:
		_box(root, Vector3(off + side * (half - 0.05), eave_y - 0.1, 0), Vector3(0.12, 0.1, depth + 0.5), tin)
	var px := off + ww * 0.5 + 0.08
	_box(root, Vector3(px, (eave_y - 0.12) * 0.5, pipe_z), Vector3(0.08, eave_y - 0.12, 0.08), tin)
	_box(root, Vector3((px + off + half - 0.05) * 0.5, eave_y - 0.14, pipe_z), Vector3(half - ww * 0.5 - 0.05, 0.07, 0.07), tin)
	_box(root, Vector3(px + 0.08, 0.1, pipe_z), Vector3(0.24, 0.07, 0.08), tin)


## A TV aerial on its pole on the roof (the poles are what you saw of every Czech
## village's roofs): guy wires left out, a boom with its elements, all of them turned
## west to the masts at Liblice.
func _aerial(root: Node3D, at: Vector3) -> void:
	var iron: Material = _house_mats()["iron"]
	var a := Node3D.new()
	a.position = at
	a.rotation.y = -PI * 0.5 + _rng.randf_range(-0.12, 0.12)
	root.add_child(a)
	var h := _rng.randf_range(1.8, 2.8)
	_box(a, Vector3(0, h * 0.5, 0), Vector3(0.07, h, 0.07), iron)
	var booms := 2 if _rng.randf() < 0.4 else 1
	for b in booms:
		var y := h - 0.08 - float(b) * 0.55
		var length := 1.5 - float(b) * 0.4
		_box(a, Vector3(0, y, -length * 0.35), Vector3(0.045, 0.045, length), iron)
		var n := 6 - b * 2
		for k in n:
			var z := -length * 0.35 - length * 0.5 + length * (float(k) + 0.5) / float(n)
			_box(a, Vector3(0, y, z), Vector3(0.62 - 0.05 * float(k), 0.03, 0.03), iron)


## The yard door's concrete step and the little canopy of corrugated tin over it on two
## brackets. `yard`: the yard wall's foot (its x), `door_z` where the door is.
func _porch(root: Node3D, yard: Vector3, door_z: float) -> void:
	_box(root, Vector3(yard.x + 0.3, 0.09, door_z), Vector3(0.6, 0.18, 1.4), _house_mats()["sill"])
	var c := _box(root, Vector3(yard.x + 0.42, 2.38, door_z), Vector3(0.86, 0.05, 1.5), _house_mats()["canopy"])
	c.rotation.z = -0.18
	for dz in [-0.62, 0.62]:
		var br := _box(root, Vector3(yard.x + 0.25, 2.18, door_z + dz), Vector3(0.5, 0.04, 0.04), _house_mats()["iron"])
		br.rotation.z = 0.55


## A building with its long side and eaves to the street (the pub, the barn): the
## picture is the front, its top `roof_frac` the roof seen edge-on; walls, a pitched roof
## along the street and gables at both ends behind it. Returns [root, front array].
func _eaves_house(fid: String, at: Vector3, facing: float, depth: float, side_wall: Material, roof_frac: float, eternit := false) -> Array:
	var meta := _front_meta(fid)
	if meta.is_empty():
		return []
	var W: float = meta["m"][0]
	var H: float = meta["m"][1]
	var wh := H * (1.0 - roof_frac)
	side_wall = _side_mat(fid, side_wall)
	var root := Node3D.new()
	root.position = at
	add_child(root)
	_box(root, Vector3(0, wh * 0.5, 0), Vector3(W, wh, depth), _tiled(side_wall, Vector3(W, wh, depth)), true)
	var rise := depth * 0.38
	var ang := atan2(rise, depth * 0.5)
	var half := depth * 0.5 + 0.4
	var tiles := _roof_mat(eternit, Vector3(W, 3.0, half / cos(ang)))
	for side in [-1.0, 1.0]:
		var r := _box(root, Vector3(0, wh + rise - half * tan(ang) * 0.5 + 0.08, side * half * 0.5), Vector3(W + 0.5, 0.14, half / cos(ang)), tiles)
		r.rotation.x = side * ang
		var eave_y := wh + 0.08 - 0.4 * rise / (depth * 0.5)
		_box(root, Vector3(0, eave_y - 0.1, side * (half - 0.05)), Vector3(W + 0.5, 0.1, 0.12), _house_mats()["tin"])
	_box(root, Vector3(0, wh + rise + 0.15, 0), Vector3(W + 0.5, 0.12, 0.26), _house_mats()["ridge"])
	for end in [-1.0, 1.0]:
		var g := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(depth, rise - 0.06, 0.12)
		g.mesh = pm
		g.material_override = side_wall
		g.position = Vector3(end * (W * 0.5 - 0.08), wh + (rise - 0.06) * 0.5, 0)
		g.rotation.y = PI * 0.5
		root.add_child(g)
	var front := _front_quad(root, fid, Vector3(0, H * 0.5, facing * depth * 0.5), facing, Vector2(W, H))
	return [root, front]


## A flat-roofed front (the Jednota): a box the picture's size, a flat roof.
func _flat_house(fid: String, at: Vector3, facing: float, depth: float, side_wall: Material) -> Array:
	var meta := _front_meta(fid)
	if meta.is_empty():
		return []
	var W: float = meta["m"][0]
	var H: float = meta["m"][1]
	var root := Node3D.new()
	root.position = at
	add_child(root)
	_box(root, Vector3(0, H * 0.5, 0), Vector3(W, H, depth), _tiled(side_wall, Vector3(W, H, depth)), true)
	_box(root, Vector3(0, H + 0.06, 0), Vector3(W + 0.2, 0.12, depth + 0.2), _mat("", Color(0.36, 0.36, 0.36)))
	var front := _front_quad(root, fid, Vector3(0, H * 0.5, facing * depth * 0.5), facing, Vector2(W, H))
	return [root, front]


## The farmyard wall between two houses with its arched gate: the picture on a solid
## wall.
func _farm_wall(cx: float, front_z: float, facing: float) -> void:
	var meta := _front_meta("lib_farm_gate")
	if meta.is_empty():
		return
	var W: float = meta["m"][0]
	var H: float = meta["m"][1]
	var root := Node3D.new()
	root.position = Vector3(cx, 0, front_z - facing * 0.2)
	add_child(root)
	# (Its back and ends in the render at its size: one stretched picture made a flat
	# yellow board seen from behind; L15.)
	_box(root, Vector3(0, H * 0.5 - 0.3, 0), Vector3(W, H - 0.6, 0.4), _tiled(_mat(_first([TEX + "village_plaster.png"]), Color(0.95, 0.88, 0.7)), Vector3(W, H - 0.6, 0.4)), true)
	_front_quad(root, "lib_farm_gate", Vector3(0, H * 0.5, facing * 0.2), facing, Vector2(W, H))


# ── the houses ──────────────────────────────────────────────────────────────

## The street: gabled houses one after another along the road, as in Liblice, a cube
## house of the seventies here and there, a farmyard wall with its gate; more of them
## round the far side of the green, the old barn with the slogan showing through its
## whitewash and the fire station. Each gable is a Grok elevation (lib_*), the house
## built behind it; a missing picture falls back to the next one that is there.
func _houses() -> void:
	var walls := {
		"ochre": _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(1.0, 0.92, 0.7), Vector2(3.0, 1.0)),
		"white": _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(1.0, 1.0, 1.0), Vector2(3.0, 1.0)),
		"red": _mat(_first([TEX + "village_plaster.png", TEX_CAMP + "plaster_stone.png"]), Color(0.86, 0.5, 0.42), Vector2(3.0, 1.0)),
		"grey": _mat(_first([TEX_CAMP + "roughcast_wall.png", TEX + "village_plaster.png"]), Color(0.82, 0.82, 0.8), Vector2(3.0, 1.0)),
	}
	# Windows on the yard sides: three kinds, each with its lit twin.
	var kinds: Array = []
	for wp in [_first([TEX + "house_window.png", TEX_CAMP + "window_curtain.png"]), _first([TEX + "window_shutter.png", TEX + "house_window.png"]), _first([TEX + "window_flowers.png", TEX + "house_window.png"])]:
		var dark_m := _mat(wp, Color(0.6, 0.66, 0.7) if wp.ends_with("house_window.png") else Color(0.9, 0.9, 0.9))
		var lit_m := (dark_m as StandardMaterial3D).duplicate() as StandardMaterial3D
		lit_m.emission_enabled = true
		lit_m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		lit_m.emission_texture = lit_m.albedo_texture
		lit_m.emission = Color(1.0, 0.78, 0.45)
		# (The picture's frame and shutters glow with it: not so bright that it is a lit square.)
		lit_m.emission_energy_multiplier = 0.85
		kinds.append([dark_m, lit_m])
	spots["window_kinds"] = kinds
	spots["door_mats"] = [_mat(_first([TEX + "house_door.png", TEX_CAMP + "door_wood.png"]), Color(0.42, 0.3, 0.2)), _mat(_first([TEX + "house_door2.png", TEX + "house_door.png"]), Color(0.9, 0.9, 0.9))]
	var gables := ["lib_gable_white", "lib_gable_ochre", "lib_gable_grey", "lib_gable_red"]
	var colour := {"lib_gable_white": "white", "lib_gable_ochre": "ochre", "lib_gable_grey": "grey", "lib_gable_red": "red"}
	# [kind, x, front z, facing, depth, number]
	var street := [
		["lib_gable_white", -63.0, -9.5, 1.0, 14.0, 12], ["lib_gable_ochre", -52.0, -9.5, 1.0, 15.0, 27], ["lib_gable_grey", -41.0, -9.5, 1.0, 13.0, 31],
		["gate", 5.1, -10.0, 1.0, 0.0, 0], ["kostka", 31.0, -9.5, 1.0, 9.0, 116], ["lib_gable_red", 42.0, -9.5, 1.0, 14.0, 44], ["gate", 52.0, -9.5, 1.0, 0.0, 0],
		["lib_gable_ochre", 61.0, -9.5, 1.0, 15.0, 58], ["lib_gable_white", 72.0, -9.5, 1.0, 13.0, 63],
		["lib_gable_grey", -66.0, 9.5, -1.0, 14.0, 71], ["lib_gable_red", -55.0, 9.5, -1.0, 13.0, 89], ["kostka", -44.0, 9.5, -1.0, 9.0, 128],
		["lib_gable_ochre", 64.0, 9.5, -1.0, 14.0, 95], ["lib_gable_grey", 74.0, 9.5, -1.0, 13.0, 103],
		# Over the green.
		["lib_gable_red", -3.0, 30.0, -1.0, 13.0, 0], ["lib_gable_white", 26.0, 30.0, -1.0, 13.0, 0],
	]
	var houses: Array = []
	var gi := 0
	for row in street:
		var kind_id: String = row[0]
		var x: float = row[1]
		var fz: float = row[2]
		var f: float = row[3]
		var depth: float = row[4]
		var opts := {"kind": gi}
		if int(row[5]) > 0:
			opts["number"] = int(row[5])
		var house := {}
		if kind_id == "gate":
			_farm_wall(x, fz, f)
			continue
		if kind_id == "kostka":
			house = _hip_house("lib_kostka", x, fz, f, depth, walls["grey"], opts)
			if house.is_empty():
				kind_id = gables[gi % gables.size()]
		if house.is_empty():
			# The asked-for gable, or the next one there is a picture of.
			for k in gables.size():
				var g: String = gables[(gables.find(kind_id) + k) % gables.size()] if gables.has(kind_id) else gables[(gi + k) % gables.size()]
				house = _gable_house(g, x, fz, f, depth, walls[colour[g]], dict_merge(opts, {"eternit": g == "lib_gable_grey"}))
				if not house.is_empty():
					break
		if house.is_empty():
			# No pictures at all: the old block with a door.
			var size := Vector3(9.0, 4.0, depth)
			var root := _block(Vector3(x, 0, fz - f * depth * 0.5), size, walls["white"], "pitched")
			house = {"at": root.position, "size": size, "facing": f, "root": root}
		houses.append(house)
		gi += 1
		await breath()
	spots["houses"] = houses
	# The barn over the green with the old slogan coming through its whitewash, and the
	# fire station on the corner.
	var barn := _eaves_house("lib_barn", Vector3(11.0, 0, 30.0 + 5.0), -1.0, 10.0, _mat(TEX_CAMP + "brick_red.png", Color(0.9, 0.8, 0.72), Vector2(3.0, 1.0)), 0.2)
	if not barn.is_empty():
		_letters(barn[0], "slogan", Vector3(0, 4.6, -5.0 - 0.02), Vector3(0, 0, -1))
	# The fire station: its hall's gable to the green, the hose tower beside it, the name
	# painted over the doors.
	var fire := _gable_house("lib_firehouse", 37.0, 30.0, -1.0, 12.0, _mat(_first([TEX + "village_plaster.png"]), Color(1.0, 0.94, 0.7), Vector2(3.0, 1.0)), {"max_rise": 3.6})
	if not fire.is_empty():
		spots["firehouse"] = fire["root"]
		var fw: float = _front_meta("lib_firehouse")["m"][0]
		_letters(fire["root"], "hasici", Vector3(0.08 * fw, 4.5, -6.0 - 0.02), Vector3(0, 0, -1))


static func dict_merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	out.merge(b, true)
	return out


# ── the land round it ───────────────────────────────────────────────────────

## The open Polabi round the village instead of a forest: ploughed land and stubble to
## the sky line, poplars along a field track, an orchard behind the gardens, the masts
## of the transmitter beyond (liblice_masts.gd, put in the world by town_trip). Flat:
## no hills, the sky comes down to the fields.
func _fields() -> void:
	var plough := _mat(_first([TEX + "field_plough.png", TEX_CAMP + "pitch_grass.png"]), Color(0.86, 0.8, 0.72), Vector2(40.0, 30.0))
	var stubble := _mat(_first([TEX + "field_stubble.png", TEX_CAMP + "pitch_grass.png"]), Color(0.92, 0.88, 0.76), Vector2(40.0, 30.0))
	for f in [[Vector3(0, -0.01, -200.0), Vector2(480.0, 300.0), plough], [Vector3(0, -0.01, 200.0), Vector2(480.0, 300.0), stubble],
			[Vector3(-250.0, -0.01, 0), Vector2(300.0, 100.0), stubble], [Vector3(250.0, -0.01, 0), Vector2(300.0, 100.0), plough]]:
		_plane(self, f[0], f[1], f[2])
	if worldgen == null or not worldgen.has_method("_tree_mesh"):
		return
	var poplars: Array[Transform3D] = []
	var fruit: Array[Transform3D] = []
	# Poplars along two field tracks and the main road west, a gap now and then.
	for line in [[Vector3(-240.0, 0, -96.0), Vector3(240.0, 0, -96.0), 9.0], [Vector3(118.0, 0, -240.0), Vector3(118.0, 0, 240.0), 8.0], [Vector3(-90.0, 0, 9.0), Vector3(-400.0, 0, 9.0), 14.0], [Vector3(-90.0, 0, -9.0), Vector3(-400.0, 0, -9.0), 14.0]]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var step: float = line[2]
		var n := int(a.distance_to(b) / step)
		for k in n:
			if _rng.randf() < 0.12:
				continue
			var p := a.lerp(b, float(k) / float(n)) + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
			if absf(p.z) < 9.0 and absf(p.x) < 250.0:
				continue
			var sc := _rng.randf_range(0.9, 1.15)
			poplars.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(0.7 * sc, 2.3 * sc, 0.7 * sc)), p))
	# Orchards behind the gardens on both sides.
	for k in 70:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := Vector3(_rng.randf_range(-80.0, 90.0), 0, side * _rng.randf_range(44.0, 70.0))
		if absf(p.x) < 45.0 and side > 0.0 and p.z < 50.0:
			continue
		var sc := _rng.randf_range(0.6, 0.85)
		fruit.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc * 1.2, sc, sc * 1.2)), p))
	for group in [[poplars, "birch_trunk", "birch_crown"], [fruit, "birch_trunk", "birch_crown"]]:
		var xf: Array[Transform3D] = group[0]
		if xf.is_empty():
			continue
		for part in [[str(group[1]), worldgen._tree_material("bark", 0)], [str(group[2]), worldgen._tree_material("leaf", 0)], ["birch_cards", worldgen._tree_material("leaf_cards", 0)]]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = worldgen._tree_mesh(str(part[0]))
			mm.instance_count = xf.size()
			for i in xf.size():
				mm.set_instance_transform(i, xf[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = part[1]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)


## The village sign at both ends (IS 12a): the name on a white plate, black border,
## facing the traffic coming in.
func _village_signs() -> void:
	var grey := _mat("", Color(0.42, 0.44, 0.42))
	for s in [[Vector3(-69.0, 0, 5.6), Vector3(-1, 0, 0)], [Vector3(79.0, 0, -5.6), Vector3(1, 0, 0)]]:
		var at: Vector3 = s[0]
		var f: Vector3 = s[1]
		_box(self, at + Vector3(0, 1.1, 0), Vector3(0.07, 2.2, 0.07), grey)
		_box(self, at + Vector3(0, 1.95, 0) - f * 0.03, Vector3(0.03, 0.52, 1.12), grey)
		_letters(self, "obec", at + Vector3(0, 1.95, 0) - f * 0.03, f)


# ── what you click ──────────────────────────────────────────────────────────

## Doors (building_type "town_door", meta "door") and things to read ("town_read").
func _hotspots() -> void:
	_click(Vector3(-6.0, 1.1, -9.9), Vector3(1.8, 2.2, 0.4), "town_door", "jednota")
	_click(Vector3(16.0, 1.2, -10.4), Vector3(1.8, 2.4, 0.4), "town_door", "pub")
	if not spots.has("motel_block"):
		_click(Vector3(-30.0, 1.1, 10.4), Vector3(1.6, 2.2, 0.4), "town_door", "motel")
	_click(Vector3(46.4, 1.1, 18.9), Vector3(1.6, 2.2, 0.4), "town_door", "kiosk")
	if ResourceLoader.exists(TEX_CAMP + "wc_door_out.png"):
		_click(Vector3(48.0, 0, 22.0) + WC_DOOR + Vector3(0.1, 0, 0), Vector3(0.4, 2.2, 1.2), "town_door", "wc")
	_click(CHAPEL_VIEW.VILLAGE + Vector3(0, 1.75, CHAPEL_VIEW.FRONT_Z + 0.1), Vector3(2.1, 3.5, 0.4), "town_door", "chapel")
	_click(Vector3(26.0, 1.4, 12.6), Vector3(1.2, 2.2, 0.8), "town_read", "memorial")
	var pumps: Array = spots.get("pumps", [])
	for i in pumps.size():
		var body := _click(unw(pumps[i] as Vector3) + Vector3(0, 1.0, 1.2), Vector3(1.0, 1.8, 0.8), "town_pump", "pump")
		body.set_meta("pump", i)


func _click(pos: Vector3, size: Vector3, kind: String, what: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 11
	body.collision_mask = 0
	body.set_meta("building_type", kind)
	body.set_meta("door" if kind != "town_read" else "read", what)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	add_child(body)
	return body


# ── the night ───────────────────────────────────────────────────────────────

## Chimney smoke: a few grey pixel puffs per chimney, rising and leaning with the wind,
## moved in steps.
func _build_smoke() -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			var d := Vector2(x - 3.5, y - 3.5).length()
			if d < 2.2 or (d < 3.8 and (x + y) % 2 == 0):
				img.set_pixel(x, y, Color(0.78, 0.78, 0.76, 0.8))
	var tex := ImageTexture.create_from_image(img)
	for c in _chimneys:
		for k in 5:
			var s := Sprite3D.new()
			s.texture = tex
			s.pixel_size = 0.12
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			# (Lit as the air is: it shone pale grey in the dark.)
			s.shaded = true
			s.position = c
			add_child(s)
			_smoke.append({"sprite": s, "base": c, "phase": float(k) / 5.0})


func _process(delta: float) -> void:
	_smoke_t += delta
	if _station_night:
		_tick_tubes(delta)
		_tick_bulb(delta)
		_tick_jednota_tube(delta)
		if _chapel_oval != null:
			# The candles inside the chapel: slow, uneven.
			var cs := floorf(_smoke_t * 6.0)
			_chapel_oval.emission_energy_multiplier = 0.5 + 0.08 * sin(cs * 0.9) + 0.05 * sin(cs * 2.3)
	var step := floorf(_smoke_t * 12.0) / 12.0
	for p in _smoke:
		var age := fmod(step * 0.22 + float(p["phase"]), 1.0)
		var s: Sprite3D = p["sprite"]
		s.position = (p["base"] as Vector3) + Vector3(age * 1.6, age * 4.5, age * 0.4)
		s.scale = Vector3.ONE * (0.6 + age * 1.8)
		s.modulate = Color(1, 1, 1, (1.0 - age) * 0.7)


var _station_night := false
var _tube_t := 0.0
var _tube_out := 0.0


func _tick_bulb(delta: float) -> void:
	if _chapel_bulb.is_empty():
		return
	_bulb_t -= delta
	var l: OmniLight3D = _chapel_bulb[0]
	var g: StandardMaterial3D = _chapel_bulb[1]
	var out := _bulb_t < 0.0 and _bulb_t > -0.16
	if _bulb_t < -0.16:
		_bulb_t = _rng.randf_range(8.0, 30.0)
	l.light_energy = 0.1 if out else 1.2
	g.albedo_color = Color(1, 1, 1, 0.15 if out else 1.0)


func _tick_tubes(delta: float) -> void:
	var tubes: Array = spots.get("station_tubes", [])
	if tubes.size() < 2:
		return
	var t: Dictionary = tubes[1]
	_tube_t -= delta
	if _tube_t <= 0.0:
		_tube_t = _rng.randf_range(0.05, 0.4) if _tube_out > 0.0 else _rng.randf_range(2.0, 9.0)
		_tube_out = 0.0 if _tube_out > 0.0 else 1.0
	var on := _tube_out <= 0.0 or fmod(_smoke_t * 23.0, 1.0) < 0.35
	(t["light"] as OmniLight3D).light_energy = 3.2 if on else 0.3
	(t["mat"] as StandardMaterial3D).emission_energy_multiplier = 2.2 if on else 0.3


## The hour, for the windows (town_trip.gd, now and then).
func set_hour(h: float) -> void:
	_hour = h
	_pond_light(h)
	_update_jednota(h)
	_update_pub(h)
	_update_kiosk(h)
	if dressing != null:
		dressing.set_hour(h)
	for wdict in spots.get("lit_windows", []):
		var d: Dictionary = wdict
		var on_at: float = d["on"]
		var off_at: float = d["off"]
		var lit := (h >= on_at and h < minf(off_at, 24.0)) or (off_at > 24.0 and h < off_at - 24.0) or (h >= 5.6 and h < 6.6 and on_at < 18.5)
		(d["mesh"] as MeshInstance3D).material_override = d["lit"] if lit else d["dark"]


func set_night(night: bool) -> void:
	ROAD_POST.set_night(night)
	for pair in spots.get("lamps", []):
		(pair[0] as OmniLight3D).visible = night
		var gm := pair[1] as StandardMaterial3D
		gm.emission = Color(1.0, 0.76, 0.42) * (1.6 if night else 0.0)
		if gm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			gm.albedo_color = Color(1, 1, 1, 1.0 if night else 0.0)
	_station_night = night
	_show_jednota_tube(night)
	if _pub_street != null and is_instance_valid(_pub_street):
		_pub_street.set_on(night and _pub_lit == 1)
	if _chapel_oval != null:
		_chapel_oval.emission_energy_multiplier = 0.5 if night else 0.0
	for t in spots.get("station_tubes", []):
		(t["light"] as OmniLight3D).visible = night
		(t["mat"] as StandardMaterial3D).emission_energy_multiplier = 2.2 if night else 0.0
	var buzz = spots.get("station_buzz")
	if buzz != null and is_instance_valid(buzz):
		if night and not (buzz as AudioStreamPlayer3D).playing:
			(buzz as AudioStreamPlayer3D).play()
		elif not night:
			(buzz as AudioStreamPlayer3D).stop()
	var neon = spots.get("motel_neon", null)
	if neon != null:
		(neon as StandardMaterial3D).emission_energy_multiplier = 1.8 if night else 0.0
