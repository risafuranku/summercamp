extends Node

## The title screen's stage (playtest 14. 11.: Richard picked "the reception at dusk", the
## menu in the game itself): the camp's office, the eye behind the counter by the PC, the
## window over the counter with the camp outside in the last of the light. The building
## interior shows its room in its title view (building_interior.set_title_view: the tube
## off, the desk lamp on, the game's title on the CRT); this holds the hour and the weather
## and moves the eye: a little, as somebody standing there breathes, to what the menu points
## at, and down over the counter as one of its things is taken (bend). The menu
## (scripts/ui/main_menu.gd) is drawn over it, its pages the counter's own things; while the
## counter fills the whole window the room is not drawn at all.

const TITLE_COUNTER = preload("res://scripts/ui/title/title_counter.gd")
const WEATHER_SYSTEM = preload("res://core/systems/weather_system.gd")
## The last of the light: the sky still red over the trees, the camp's lamps coming on.
const HOURS := 18.55
## The eye in the office's room space (ReceptionLayout: the front wall's window over the
## counter at z -2.5, the PC's desk on the left) and the point it looks at.
const EYE := Vector3(-0.13, 1.575, 1.82)
const LOOK := Vector3(-1.22, 1.14, -0.6)
const FOV := 50.0
## Bent over the counter: how far down the eye turns (of the way to straight down) and how
## far it leans in (m).
const BEND_DOWN := 0.62
const BEND_IN := 0.2
## The shot as it is (the shot driver tries others).
var eye := EYE
var look := LOOK
var fov := FOV
var hours := HOURS
## The breathing: how far the eye drifts (m) and how long a breath is (s).
const SWAY := Vector3(0.018, 0.01, 0.0)
const SWAY_SEC := 9.0

var main: Node
var _bi
var _open := false
## Hold dusk while the title is visible. The arrival screen releases it in cover().
var _hold := true
var _t := 0.0
var _snap := 0
var counter: TITLE_COUNTER
## Horizontal and vertical glance in the resting camera's plane, and how far to lean.
const RESPONSE := 13.0
const DWELL := 0.115
## How far it turns, less to the right: the name on the CRT stays whole.
const TURN := 0.21
const TURN_RIGHT := 0.08
var _aim := Vector3.ZERO
var _glance := Vector3.ZERO
var _velocity := Vector3.ZERO
var _pending := ""
var _delay := 0.0
var _bend := 0.0


func setup(main_node: Node) -> void:
	main = main_node


func is_open() -> bool:
	return _open


## The office as the title: the light set, the room shown, the eye placed.
func open() -> void:
	if _open:
		return
	var im = main.get("_interior_manager") if main != null else null
	_bi = im.get("_building_interior") if im != null else null
	if _bi == null or not _bi.has_method("set_title_view"):
		return
	_hold = true
	_hold_light()
	# The clock stopped there (a jump back of it burnt the bonfire's whole day away).
	main.set("clock_scale", 0.0)
	_bi.set_title_view(true)
	counter = TITLE_COUNTER.new()
	counter.arrange(_bi.room_root(), _bi.title_crt())
	_open = true
	_bend = 0.0
	_glance = Vector3.ZERO
	_velocity = Vector3.ZERO
	_aim = Vector3.ZERO
	_delay = 0.0
	_t = 0.0
	_place(0.0)


func close() -> void:
	if not _open:
		return
	_open = false
	if is_instance_valid(counter):
		counter.restore()
	counter = null
	main.set("clock_scale", 1.0)
	if _bi != null and is_instance_valid(_bi):
		_bi.set_title_view(false)
	var weather_system = main.get("weather_system")
	if weather_system != null and weather_system.has_method("set_auto_cycle_enabled"):
		weather_system.set_auto_cycle_enabled(true)


## A game is being made or loaded behind the arrival screen: the clock and the weather are the
## game's from now (held at dusk every frame, a new camp started at 19:41: found 15. 11. by
## the three days' run, tools/pruchod_check). The view stays till close().
func cover(covered: bool) -> void:
	var drawing := not covered
	if not _open or _hold == drawing:
		return
	_hold = drawing
	_bi.set_title_drawing(_hold and _bend < 1.0)
	if _hold:
		# A failed call or save returns to the office in the very same menu.
		_hold_light()


## How far the eye is bent over the counter (title_desk.gd): 0 the room, 1 only the counter,
## and the room rests.
func bend(v: float) -> void:
	if not _open or v == _bend:
		return
	var under := _bend >= 1.0
	_bend = v
	if under != (v >= 1.0) and _hold:
		_bi.set_title_drawing(v < 1.0)


## The desk lamp and the PC's picture, put on one after the other as the title comes to
## light (title_entrance.gd).
func lamp(on: bool) -> void:
	if _open:
		_bi.set_title_lamp(on)


func monitor(on: bool, warm := true) -> void:
	if _open and _bi.title_crt() != null:
		_bi.title_crt().power(on, warm)


## One frame of the title (main calls it in menu mode).
func update(delta: float) -> void:
	if not _open or not _hold or _bi == null or not is_instance_valid(_bi):
		return
	_t += delta
	var ts = main.get("time_system")
	if ts != null and absf(float(ts.time_of_day_hours) - hours) > 0.02:
		_hold_light()
	if _snap > 0:
		_snap -= 1
		if _snap == 0:
			# The whole of it again now that the sky has the hour: the office kept the light
			# of the world's making (a pale morning on the walls under a night sky).
			main.call("_sync_runtime_state_from_systems", true)
			# The camp's lamps come on while the sky is still red.
			if main.building_manager != null:
				main.building_manager.set_lamps_active(true, false)
	if _bend >= 1.0:
		return
	_advance(delta)
	counter.update(delta)
	_place(_t)


## Dusk, clear: the clock and the weather held there (snapped, not crossfaded).
func _hold_light() -> void:
	var ts = main.get("time_system")
	var ws = main.get("weather_system")
	if ts != null:
		ts.set_time_hours(hours)
	if ws != null:
		ws.set_auto_cycle_enabled(false)
		ws.set_weather(WEATHER_SYSTEM.WEATHER_CLEAR)
	if main.has_method("_sync_runtime_state_from_systems"):
		main.call("_sync_runtime_state_from_systems", true)
	_snap = 2


## Don't follow every line the pointer crosses on its way down the page.
func focus(id: String, dwell := false) -> void:
	if not _open:
		return
	_pending = id
	_delay = DWELL if dwell else 0.0
	if not dwell:
		_look_at(id)


func _look_at(id: String) -> void:
	_aim = Vector3.ZERO
	counter.light(id)
	var point := counter.spot(id)
	if point == Vector3.ZERO:
		return
	var local := Basis.looking_at(look - eye).inverse() * eye.direction_to(point)
	_aim = Vector3(clampf(local.x * 0.4, -TURN, TURN_RIGHT), local.y * 0.42, 1.0)


func pick(uv: Vector2) -> String:
	if not _open or not _hold:
		return ""
	return counter.pick(_bi.title_camera(), uv)


## Hold the framing over a target, ease back to the full desk over empty space.
func point(id: String) -> void:
	if not _open:
		return
	if id == "":
		focus("")
		return
	_delay = 0.0
	_aim = _glance
	_velocity = Vector3.ZERO
	counter.light(id)


## Exact critically damped step. Keep velocity across changes of direction. If the
## dwell ends partway through this frame only the remaining time goes to the new view.
func _advance(delta: float) -> void:
	if _delay > 0.0:
		var wait := minf(_delay, delta)
		_step(wait)
		_delay -= wait
		delta -= wait
		if _delay <= 0.0:
			_look_at(_pending)
	_step(delta)


func _step(dt: float) -> void:
	var offset := _glance - _aim
	var rate := _velocity + offset * RESPONSE
	var decay := exp(-RESPONSE * dt)
	_glance = _aim + (offset + rate * dt) * decay
	_velocity = (_velocity - rate * (RESPONSE * dt)) * decay


func _place(t: float) -> void:
	var cam: Camera3D = _bi.title_camera()
	if cam == null:
		return
	var s := Vector3(sin(t * TAU / SWAY_SEC) * SWAY.x, sin(t * TAU / (SWAY_SEC * 1.7)) * SWAY.y, 0.0)
	var base := Basis.looking_at(look - eye - s)
	var direction := base * Vector3(_glance.x, _glance.y, -1.0)
	# Down over the counter: the look sinks towards the wood in front of you, the eye after it.
	var down := direction.normalized().slerp(Vector3(direction.x * 0.3, -1.0, direction.z * 0.3).normalized(), BEND_DOWN * _bend)
	cam.position = eye + s + direction * (0.105 * _glance.z) + down * (BEND_IN * _bend)
	cam.basis = Basis.looking_at(down)
	cam.fov = fov - 3.2 * _glance.z
