extends RefCounted

## The staffroom's things anybody moves: the TV, the lockers' doors, the fridge, the coffee
## machine. They stand one way for every warden: a click only writes it in the books
## (actions.staff_room, the host's copy goes round with its pulse) and each machine moves its
## own room to what the books say, with the sound at the thing. What two do at the same
## moment settles the host's way.
##
##   "tv"      the programme on (an index into SHOWS, -1 off)
##   "locker"  the one standing open (-1 none: one at a time, they open over each other)
##   "fridge"  how many times it was opened: once more and it opens, and swings to by itself
##   "cup"     how many cups were poured: once more and the mug goes under the jug and back

const INSTANCE = preload("res://scripts/instance/instance.gd")
const PLAN = preload("res://scripts/staff/staffroom_plan.gd")
## The TV's programmes, round on each click (after the last: off).
const SHOWS := ["tvshow_testcard", "tvshow_forest", "tvshow_weather"]
const SHOW_FALLBACK := {"tvshow_testcard": "tv_testcard", "tvshow_forest": "tv_programme", "tvshow_weather": "tv_programme"}
const BACK := "res://assets/sfx/backroom/"
const STAFF := "res://assets/sfx/staff/"
## What the set gives out while a programme is on: the test card its tone, the others somebody
## talking low.
const TV_LOOP := [[BACK + "tv_tone.mp3", -30.0], ["res://assets/sfx/motel/neighbour_tv.ogg", -22.0], ["res://assets/sfx/motel/neighbour_tv.ogg", -22.0]]
const OPEN_RAD := 1.95
const FRIDGE_SEC := 3.4
## The mug under the jug: over there, the pouring, and back.
const MUG_MOVE := 0.35
const POUR_SEC := 2.2
## How long a click of yours stands against a pulse that left before it got there.
const MINE_MSEC := 2500


## A door on its hinge: pushed, it runs, slows down and comes to rest; it shuts with a knock.
class Swing:
	var node: Node3D
	var way := 1.0
	var a := 0.0
	var v := 0.0

	func _init(hinge: Node3D, opens: float) -> void:
		node = hinge
		way = opens

	## Moves it toward open or shut; true at the moment it falls to.
	func step(delta: float, open: bool) -> bool:
		var target := OPEN_RAD if open else 0.0
		if not open and a <= 0.0:
			return false
		# (In steps of its own: a long frame threw it round.)
		var left := minf(delta, 0.1)
		while left > 0.0:
			var dt := minf(left, 0.016)
			left -= dt
			v += (30.0 * (target - a) - 7.5 * v) * dt
			a += v * dt
			if not open and a <= 0.02:
				a = 0.0
				v = 0.0
				node.rotation.y = 0.0
				return true
		a = minf(a, OPEN_RAD + 0.12)
		node.rotation.y = a * way
		return false

	func snap(open: bool) -> void:
		a = OPEN_RAD if open else 0.0
		v = 0.0
		node.rotation.y = a * way


var host: Node
var refs: Dictionary
var _lockers: Array = []       # Swing
var _fridge: Swing
var _fridge_t := 0.0
var _pour_t := -1.0
var _was := {"tv": -1, "locker": -1, "fridge": 0, "cup": 0}
var _mine: Dictionary = {}     # thing -> [value, until msec]
var _tv_tex: Array = []
var _tv_t := 0.0
var _tv_light: OmniLight3D
var _cold_light: OmniLight3D
var _voices: Dictionary = {}   # thing -> AudioStreamPlayer3D
var _tv_loop: AudioStreamPlayer3D
var _loop_of := -1


func build(host_node: Node, root: Node3D, room_refs: Dictionary) -> void:
	host = host_node
	refs = room_refs
	for d in refs["locker_doors"]:
		_lockers.append(Swing.new(d, -1.0))
	_fridge = Swing.new(refs["fridge_door"], 1.0)
	for i in SHOWS.size():
		_tv_tex.append(show_picture(i))
	_tv_light = _light(root, PLAN.TV + Vector3(-0.35, 0.3, 0.1), Color(0.72, 0.84, 1.0), 2.4)
	_cold_light = _light(root, PLAN.FRIDGE + Vector3(0, 1.1, 0.5), Color(0.86, 0.93, 1.0), 1.6)
	_voices["tv"] = _voice(root, PLAN.TV + Vector3(0, 0.2, 0))
	_tv_loop = _voice(root, PLAN.TV + Vector3(0, 0.2, 0))
	_voices["fridge"] = _voice(root, PLAN.FRIDGE + Vector3(0, 0.8, 0.3))
	_voices["cup"] = _voice(root, PLAN.COFFEE + Vector3(0, 0.2, 0))
	_voices["locker"] = _voice(root, Vector3(PLAN.LOCKERS_X0, PLAN.FLOOR + 1.0, PLAN.LOCKER_Z - 0.3))


static func show_picture(i: int) -> Texture2D:
	if i < 0 or i >= SHOWS.size():
		return null
	var path := PLAN.CAMP + PLAN.tex(SHOWS[i], str(SHOW_FALLBACK[SHOWS[i]])) + ".png"
	return load(path) if ResourceLoader.exists(path) else null


static func _light(root: Node3D, at: Vector3, col: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = reach
	l.light_energy = 0.0
	l.position = at
	root.add_child(l)
	return l


static func _voice(root: Node3D, at: Vector3) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.unit_size = 3.0
	p.max_distance = 14.0
	p.position = at
	root.add_child(p)
	return p


# ── what the books say ───────────────────────────────────────────────────────

func _book(thing: String) -> int:
	if _mine.has(thing):
		if Time.get_ticks_msec() < int(_mine[thing][1]):
			return int(_mine[thing][0])
		_mine.erase(thing)
	var core = INSTANCE.core(host)
	if core == null or core.actions == null:
		return int(_was[thing])
	var none := 0 if thing in ["fridge", "cup"] else -1
	return int((core.actions.staff_state()["room"] as Dictionary).get(thing, none))


func _write(thing: String, value: int) -> void:
	_mine[thing] = [value, Time.get_ticks_msec() + MINE_MSEC]
	INSTANCE.core(host).actions.staff_room(thing, value)


## A click on the thing (a locker by its number).
func use(thing: String, i := -1) -> void:
	match thing:
		"tv":
			var on := _book("tv") + 1
			_write("tv", on if on < SHOWS.size() else -1)
		"locker":
			_write("locker", -1 if _book("locker") == i else i)
		"fridge", "cup":
			_write(thing, _book(thing) + 1)


# ── the room to match ────────────────────────────────────────────────────────

## Coming in: everything as it was left, nothing moving, nothing heard.
func snap(names: Array, power: bool) -> void:
	for thing in _was:
		_was[thing] = _book(thing)
	for i in _lockers.size():
		(_lockers[i] as Swing).snap(i == int(_was["locker"]))
	_fridge.snap(false)
	_fridge_t = 0.0
	_pour_t = -1.0
	_place_mug()
	whose(names)
	_draw_tv(power)
	_draw_cold(power)
	_tv_sound(power)


## Going out: the set is not heard through the wall.
func leave() -> void:
	_tv_loop.stop()
	_loop_of = -1


## Whose lockers they are: their things in it, or bare.
func whose(names: Array) -> void:
	for i in (refs["locker_insides"] as Array).size():
		var full := i < names.size()
		(refs["locker_insides"][i][0] as Node3D).visible = full
		(refs["locker_insides"][i][1] as Node3D).visible = not full


func tick(delta: float, power: bool) -> void:
	_tv_t += delta
	for thing in _was:
		var now := _book(thing)
		if now != int(_was[thing]):
			_changed(thing, int(_was[thing]), now, power)
			_was[thing] = now
	for i in _lockers.size():
		if (_lockers[i] as Swing).step(delta, i == int(_was["locker"])):
			_play("locker", STAFF + "locker_shut.mp3", -7.0)
	_fridge_t = maxf(0.0, _fridge_t - delta)
	if _fridge.step(delta, _fridge_t > 0.0):
		_play("fridge", STAFF + "fridge_shut.mp3", -8.0)
	if _pour_t >= 0.0:
		_pour_t += delta
		if _pour_t > MUG_MOVE * 2.0 + POUR_SEC:
			_pour_t = -1.0
		_place_mug()
	_draw_tv(power)
	_draw_cold(power)
	_tv_sound(power)


func _changed(thing: String, was: int, now: int, power: bool) -> void:
	match thing:
		"tv":
			if power:
				_play("tv", BACK + ("tv_off.mp3" if now < 0 else ("tv_on.mp3" if was < 0 else "tv_hiss.mp3")), -8.0)
			_tv_t = 0.0
		"locker":
			if now >= 0:
				(_voices["locker"] as Node3D).position.x = PLAN.LOCKERS_X0 + PLAN.LOCKER_W * (float(now) + 0.5)
				_play("locker", STAFF + "locker_open.mp3", -6.0)
		"fridge":
			if _fridge_t <= 0.0:
				_play("fridge", STAFF + "fridge_open.mp3", -6.0)
			_fridge_t = FRIDGE_SEC
		"cup":
			if _pour_t < 0.0:
				_play("cup", STAFF + "coffee.mp3", -6.0)
				_pour_t = 0.0


## The mug slides under the jug, stands there while it runs, and back.
func _place_mug() -> void:
	var mug := refs.get("counter_mug") as Node3D
	if mug == null:
		return
	var k := 0.0
	if _pour_t >= 0.0:
		k = smoothstep(0.0, MUG_MOVE, _pour_t) * (1.0 - smoothstep(MUG_MOVE + POUR_SEC, MUG_MOVE * 2.0 + POUR_SEC, _pour_t))
	mug.position = PLAN.COFFEE + PLAN.MUG_REST.lerp(PLAN.MUG_POUR, k)


func _draw_tv(power: bool) -> void:
	var on := int(_was["tv"]) if power else -1
	var m := (refs["tv_screen"] as MeshInstance3D).material_override as StandardMaterial3D
	if on < 0 or on >= _tv_tex.size() or _tv_tex[on] == null:
		m.albedo_texture = null
		m.albedo_color = Color(0.05, 0.06, 0.06)
		_tv_light.light_energy = 0.0
		return
	m.albedo_texture = _tv_tex[on]
	# A picture tube: the brightness breathes a little, a frame of roll now and then.
	var k := 0.9 + 0.1 * sin(_tv_t * 7.0)
	if int(_tv_t * 8.0) % 37 == 0:
		k = 1.25
	m.albedo_color = Color(k, k, k)
	_tv_light.light_energy = 0.5 * k


## The fridge's bulb: on while the door is off its frame.
func _draw_cold(power: bool) -> void:
	var on := power and _fridge.a > 0.05
	_cold_light.light_energy = 0.16 if on else 0.0
	var m := (refs["fridge_inside"] as MeshInstance3D).material_override as StandardMaterial3D
	m.emission_energy_multiplier = 0.1 if on else 0.0


# ── the sounds ───────────────────────────────────────────────────────────────

func _tv_sound(power: bool) -> void:
	var want := int(_was["tv"]) if power else -1
	if want == _loop_of:
		return
	# (Two programmes with the same voices: they talk on.)
	var same: bool = want >= 0 and _loop_of >= 0 and str(TV_LOOP[want][0]) == str(TV_LOOP[_loop_of][0])
	_loop_of = want
	if same:
		return
	_tv_loop.stop()
	if want < 0 or not ResourceLoader.exists(str(TV_LOOP[want][0])):
		return
	var s: AudioStream = (load(str(TV_LOOP[want][0])) as AudioStream).duplicate()
	s.set("loop", true)
	_tv_loop.stream = s
	_tv_loop.volume_db = float(TV_LOOP[want][1])
	_tv_loop.play()


func _play(thing: String, path: String, db: float) -> void:
	var p: AudioStreamPlayer3D = _voices[thing]
	if not ResourceLoader.exists(path):
		return
	p.stream = load(path)
	p.volume_db = db
	p.play()
