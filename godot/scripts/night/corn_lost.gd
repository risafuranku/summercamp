extends Sprite3D

## The one who is lost in the corn (scripts/corn_hunt.gd): a guest of the camp with their
## own pictures from every side (figures/doom_figure.gd), or the family's boy. They stand at
## the end of a corridor with their back to the way in, turn when someone comes, walk where
## the one who leads them walked, and run when the scarecrow gets that one. Ten steps a
## second. The other wardens are shown them by coop_night.gd (the mirror group), each from
## where they stand.

const DOOM = preload("res://scripts/figures/doom_figure.gd")
const STEP_FPS := 10.0
const TALL := 1.72
const BOY_TALL := 1.25
## The boy as he hides (his hands over his eyes) and his own face as he follows; the rest of
## him is the family's boy.
const BOY_SET := "host_kid"
const BOY_FRONT := "res://assets/textury/npc/boy_t1.png"
const WOMEN := ["host3", "host_mother", "host_pensioner"]
## A family is one picture of two people: it is the father who went in.
const ONE_OF := {"host_family": "host_father"}
const CALL_SFX := "res://assets/sfx/world/corn_call.mp3"
const STEPS_SFX := "res://assets/sfx/world/corn_follow.mp3"
const BOY_STEPS_SFX := "res://assets/sfx/npc/boy/steps_corn.mp3"
const CRY := "res://assets/sfx/npc/babka/cry_%s.mp3"
## How near behind they keep, the most of a step, a step of the run away.
const GAP_M := 0.9
const STEP_M := 0.55
const BOLT_M := 0.5
## A guest turns to whoever comes this near.
const NOTICE_M := 5.0

var is_boy := false
## Run away through the corn just now.
var bolting := false
var _fig: DOOM
var _hiding: Texture2D
var _front: Texture2D
var _crumbs: Array[Vector3] = []
var _way: Array[Vector3] = []
var _acc := 0.0
var _still := 0
var _steps_t := 0.0
var _call: AudioStreamPlayer3D
var _steps: AudioStreamPlayer3D
var _cry: AudioStreamPlayer3D


func setup(path: String, boy: bool) -> void:
	name = "LostGuest"
	is_boy = boy
	add_to_group("coop_mirror")
	set_meta("coop_tag", "corn_guest")
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = true
	double_sided = true
	if ONE_OF.has(path.get_file().get_basename()):
		path = path.get_base_dir().path_join(str(ONE_OF[path.get_file().get_basename()]) + ".png")
	var own: Texture2D = load(path) if path != "" and ResourceLoader.exists(path) else null
	var set := DOOM.set_of(BOY_SET) if boy else DOOM.set_for(path)
	if not set.is_empty():
		_fig = DOOM.new(self, set, BOY_TALL if boy else TALL * minf(1.0, float(set.get("h", 128)) / 128.0))
	if boy:
		_hiding = own
		_front = load(BOY_FRONT) if ResourceLoader.exists(BOY_FRONT) else null
		hide_again()
	elif _fig == null and own != null:
		_picture(own, TALL)
	_call = _sound("" if boy else CALL_SFX, 7.0, -3.0)
	_steps = _sound(BOY_STEPS_SFX if boy else STEPS_SFX, 4.0, -8.0)
	_cry = _sound("" if boy else CRY % ("f" if path.get_file().get_basename() in WOMEN else "m"), 6.0, -1.0)


func _sound(path: String, unit: float, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path) if path != "" and ResourceLoader.exists(path) else null
	p.unit_size = unit
	p.volume_db = db
	p.max_distance = 60.0
	p.position.y = 1.4
	add_child(p)
	return p


func call_out() -> void:
	if _call.stream != null:
		_call.play()


func shuffle() -> void:
	if _steps.stream != null and not _steps.playing:
		_steps.pitch_scale = randf_range(0.9, 1.1)
		_steps.play()


## Standing looking along `dir` (into the stalks they came to the end at).
func stand(dir: Vector3) -> void:
	if _fig != null:
		_fig.set_anim("stand")
		_fig.face(dir)


## The boy with his hands over his eyes.
func hide_again() -> void:
	_crumbs.clear()
	if _hiding != null:
		_picture(_hiding, BOY_TALL)


## Taken by the arm.
func taken() -> void:
	_crumbs.clear()
	_still = 0
	if _fig != null and not _fig.held():
		_fig.restore()


## Not led by anyone: they turn to one who comes near. (The boy does not.)
func wait_for(at: Vector3, delta: float) -> void:
	if is_boy or _fig == null or bolting:
		return
	_acc += delta
	if _acc < 1.0 / STEP_FPS:
		return
	_acc = 0.0
	var to := at - global_position
	if Vector2(to.x, to.z).length() < NOTICE_M:
		_fig.turn_toward(to, 0.5)


## Led: where the one ahead (at `ahead`) walked, a few steps behind them.
func follow(ahead: Vector3, delta: float) -> void:
	if _crumbs.is_empty() or _crumbs.back().distance_to(ahead) > 0.35:
		_crumbs.append(ahead)
		if _crumbs.size() > 40:
			_crumbs.pop_front()
	_steps_t -= delta
	_acc += delta
	if _acc < 1.0 / STEP_FPS:
		return
	_acc = 0.0
	var to := _crumbs[maxi(0, _crumbs.size() - 5)] - global_position
	to.y = 0.0
	if to.length() <= GAP_M:
		_still += 1
		if _still > 2 and _fig != null:
			_fig.set_anim("stand")
			_fig.turn_toward(ahead - global_position, 0.6)
		return
	_still = 0
	_step(to.normalized() * minf(to.length() - GAP_M, STEP_M))
	if _steps_t <= 0.0:
		_steps_t = randf_range(2.4, 3.4)
		shuffle()


func _step(by: Vector3) -> void:
	global_position += by
	if _fig == null:
		flip_h = not flip_h
		return
	_fig.set_anim("run" if by.length() > 0.34 else "walk")
	_fig.turn_toward(by, 1.1)
	_fig.advance(by.length())


## Off through the corn by `way` (points), screaming.
func bolt(way: Array[Vector3]) -> void:
	_way = way
	bolting = not way.is_empty()
	_crumbs.clear()
	if _cry.stream != null:
		_cry.pitch_scale = randf_range(0.96, 1.05)
		_cry.play()


## One frame of the run; true each time they break through the stalks.
func run(delta: float) -> bool:
	_acc += delta
	if _acc < 1.0 / STEP_FPS:
		return false
	_acc = 0.0
	var left := BOLT_M
	while left > 0.01 and not _way.is_empty():
		var to := _way[0] - global_position
		to.y = 0.0
		if to.length() <= left:
			left -= to.length()
			_way.pop_front()
			if to.length() > 0.01:
				_step(to)
		else:
			_step(to.normalized() * left)
			left = 0.0
	if _way.is_empty():
		bolting = false
		if _fig != null:
			_fig.set_anim("stand")
		return false
	_steps_t -= 1.0 / STEP_FPS
	if _steps_t <= 0.0:
		_steps_t = randf_range(0.5, 0.8)
		return true
	return false


## Drawn as they stand to `eye`. The boy's own face when it is him you see, not his back.
func show_to(eye: Vector3, led: bool) -> void:
	if _fig == null or (is_boy and not led):
		return
	if _front != null:
		if absi(DOOM.sector_for(global_position, _fig.yaw, eye)) <= 1:
			_picture(_front, BOY_TALL)
			return
		if not _fig.held():
			_fig.restore()
	_fig.show(eye)


func _picture(tex: Texture2D, tall: float) -> void:
	if _fig != null:
		_fig.release()
	if texture == tex:
		return
	region_enabled = false
	flip_h = false
	texture = tex
	pixel_size = tall / float(tex.get_height())
	offset = Vector2(0.0, tex.get_height() * 0.5)
