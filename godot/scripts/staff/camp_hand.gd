extends Sprite3D

## A hand of the staffroom out in the camp, as every machine draws them
## (staff_runtime._draw, from biz.staff.act): seen from eight sides as everybody else
## (figures/doom_figure.gd), walking on their own feet, the broom going in strokes with its
## dust and its sound, the saw at a branch, the spanner at a lamp; into a lodging or a block
## by its door and out of it again. At rest behind the staffroom's windows they are the
## room's own pictures (staffroom.gd).
## Nothing here decides anything: staff_runtime says where they are and what they are at, and
## every step comes from the game's clock, so two wardens see the same.

const DOOM = preload("res://scripts/figures/doom_figure.gd")
const ROOM = preload("res://scripts/staff/staffroom.gd")
const DOOR_ANIM = preload("res://scripts/attractions/door_anim.gd")
const BITS = preload("res://scripts/rooms/mess_bits.gd")
const WORLD_SOUNDS = preload("res://scripts/ambient/world_sounds.gd")
const PERSON_M := 1.74
## The picture changes this many times a second, as every figure's.
const VIEW_FPS := 12.0
## The broom: four pictures a stroke.
const STROKE_FPS := 5.0
## The picture of the stroke the broom goes over the ground in.
const STROKE_PUSH := 1
const BROOM_M := 0.52
const TURN_RAD := 7.0
## Nearer than this the dust and the sounds are made.
const NEAR_M := 20.0
## A job inside: from the door in and out again, in minutes of the clock.
const THROUGH_MIN := 1.1
const INSIDE_MIN := 11.0
const STEP_MIN := 5.0
## The jobs done with a broom outside; the rest stand at them in their own work pose.
const BROOM := ["litter", "raccoons", "rooms", "blocks"]
const INDOORS := ["rooms", "blocks"]
const WAITS := ["delivery", "lost_kid", "noise"]
const WORK := "res://assets/sfx/rooms/work/"
const CAMP := "res://assets/sfx/camp_work/"
## job -> {files, every (seconds between two), db}. One at a time from each hand.
const SOUNDS := {
	"sweep": {"files": [WORK + "sweep_1.mp3", WORK + "sweep_2.mp3", WORK + "sweep_3.mp3"], "every": 1.6, "db": -13.0},
	"blocks": {"files": [WORK + "mop_1.mp3", WORK + "mop_2.mp3", WORK + "mop_3.mp3"], "every": 1.9, "db": -10.0},
	"tree": {"files": [CAMP + "saw_1.mp3", CAMP + "saw_2.mp3", CAMP + "saw_3.mp3"], "every": 1.4, "db": -8.0},
	"repairs": {"files": [CAMP + "mend_1.mp3", CAMP + "mend_2.mp3"], "every": 2.4, "db": -10.0},
}

var slug := ""
var _doom: DOOM
var _t := 0.0
var _view_acc := 1.0
var _walked := 0.0
var _last := Vector3.INF
var _sound_t := 0.4
var _file := 0
var _stroke := -1
var _strokes := 0
var _bits: BITS
var _voice: AudioStreamPlayer3D
## The door they went in by ({} out of doors): entry_points.
var _in_by: Dictionary = {}
var _through := ""


func setup(p_slug: String) -> void:
	slug = p_slug
	name = "StaffHand_" + slug
	add_to_group("gate_users")
	pixel_size = PERSON_M / 128.0
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = true
	double_sided = true
	_t = float(absi(hash(slug)) % 100) * 0.01
	var set := DOOM.set_of(slug)
	if not set.is_empty():
		_doom = DOOM.new(self, set, PERSON_M * float(set.get("h", 128)) / 128.0)


## On the way: at `at`, going `dir`.
func walk(at: Vector3, dir: Vector3, delta: float) -> void:
	if not _in_by.is_empty():
		# The job inside done: out by the door they went in by.
		_open_door()
		_in_by = {}
	_through = ""
	_go(at, dir, delta)


## At a job out of doors, or at the step of one inside (`since`: the clock's minutes at it).
func work(at: Vector3, what: String, structure: Node3D, since: float, delta: float) -> void:
	if what in INDOORS and structure != null and is_instance_valid(structure):
		if _in_by.is_empty():
			_in_by = DOOR_ANIM.entry_points(structure, 0)
		var inside: Vector3 = _in_by.get("inside", at)
		inside.y = at.y
		var u := fmod(maxf(since, 0.0), THROUGH_MIN * 2.0 + INSIDE_MIN + STEP_MIN)
		if u < THROUGH_MIN:
			_door_once("in")
			_go(at.lerp(inside, u / THROUGH_MIN), inside - at, delta)
			return
		u -= THROUGH_MIN
		if u < INSIDE_MIN:
			_through = ""
			visible = false
			_last = Vector3.INF
			position = inside
			_sound_of("blocks" if what == "blocks" else "sweep", delta, true)
			return
		u -= INSIDE_MIN
		if u < THROUGH_MIN:
			_door_once("out")
			_go(inside.lerp(at, u / THROUGH_MIN), at - inside, delta)
			return
		_through = ""
	_stand(at)
	_t += delta
	if what in BROOM and _doom != null and _doom.has_anim("sweep"):
		_sweep(delta)
		return
	if _doom == null:
		ROOM._place(self, slug, "sweep" if what in BROOM else "stand", at, Vector3.ZERO)
		return
	_doom.set_anim("stand" if what in WAITS else "work")
	_look(delta)
	_sound_of(what, delta, false)


## In the staffroom, seen through its windows: the room's own picture of them.
func rest(pose: String, at: Vector3, head: Vector3) -> void:
	_in_by = {}
	_last = Vector3.INF
	if _doom != null and pose != "stand":
		_doom.release()
		pixel_size = PERSON_M / 128.0
		ROOM._place(self, slug, pose, at, head)
		return
	if _doom == null:
		ROOM._place(self, slug, pose, at, head)
		return
	_stand(at)
	_doom.set_anim("stand")
	_look(1.0)


## The top of their head over this node (the badge goes over it): the node is at their feet,
## in the middle of a picture put up by the room.
func head_m() -> float:
	if _doom != null and _doom.held():
		return PERSON_M
	return float(texture.get_height()) * pixel_size * 0.5 if texture != null else PERSON_M


# ── the parts ────────────────────────────────────────────────────────────────

func _go(at: Vector3, dir: Vector3, delta: float) -> void:
	var step := 0.0 if _last == Vector3.INF else Vector2(at.x - _last.x, at.z - _last.z).length()
	_stand(at)
	_last = at
	_t += delta
	if _doom == null:
		# No set of their own: the picture from the front, bobbing.
		ROOM._place(self, slug, "stand", at, Vector3.ZERO)
		position.y += absf(sin(floorf(_t * VIEW_FPS) / VIEW_FPS * TAU * 1.2)) * 0.04
		return
	_doom.set_anim("walk")
	if dir.length_squared() > 0.0001:
		if step > 2.0:
			_doom.face(dir)
		else:
			_doom.turn_toward(dir, TURN_RAD * delta)
	_walked += minf(step, 0.6)
	_look(delta)


func _stand(at: Vector3) -> void:
	visible = true
	if _doom != null and not _doom.held():
		_doom.restore()
	rotation = Vector3.ZERO
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	position = at


## The picture for where you look from, in steps.
func _look(delta: float) -> void:
	_view_acc += delta
	if _view_acc < 1.0 / VIEW_FPS:
		return
	_view_acc = 0.0
	_doom.advance(_walked)
	_walked = 0.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		_doom.show(cam.global_position)


func _sweep(delta: float) -> void:
	_doom.set_anim("sweep")
	var n := int(_t * STROKE_FPS) % 4
	if n != _stroke:
		_stroke = n
		_doom.frame = n
		_view_acc = 1.0
		if n == STROKE_PUSH:
			_strokes += 1
			if _strokes % 2 == 0 and _near():
				_dust()
	_look(delta)
	_sound_of("sweep", delta, false)


## What the broom raises, where its foot is in the picture.
func _dust() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _bits == null:
		_bits = BITS.new()
		add_child(_bits)
	var side := cam.global_basis.x * (-1.0 if flip_h else 1.0)
	side.y = 0.0
	_bits.puff(global_position + side.normalized() * BROOM_M, 0.4)


func _near() -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.global_position.distance_to(global_position) < NEAR_M


func _sound_of(what: String, delta: float, through_wall: bool) -> void:
	if not SOUNDS.has(what):
		return
	_sound_t -= delta
	if _sound_t > 0.0:
		return
	var d: Dictionary = SOUNDS[what]
	_sound_t = float(d["every"])
	if not _near():
		return
	var files: Array = d["files"]
	_file = (_file + 1) % files.size()
	if not ResourceLoader.exists(str(files[_file])):
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.unit_size = 3.0
		_voice.max_distance = NEAR_M + 4.0
		_voice.position = Vector3(0, 0.8, 0)
		add_child(_voice)
	if _voice.playing:
		return
	_voice.bus = WORLD_SOUNDS.wall_bus(WORLD_SOUNDS.BUS) if through_wall else WORLD_SOUNDS.BUS
	_voice.stream = load(str(files[_file]))
	_voice.volume_db = float(d["db"])
	_voice.pitch_scale = randf_range(0.95, 1.05)
	_voice.play()


func _door_once(way: String) -> void:
	if _through == way:
		return
	_through = way
	_open_door()


func _open_door() -> void:
	var leaf = _in_by.get("door")
	if leaf is MeshInstance3D and is_instance_valid(leaf) and (leaf as Node).is_inside_tree():
		DOOR_ANIM.open(leaf, 1.5)
