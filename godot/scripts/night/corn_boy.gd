extends RefCounted

## Hide and seek with the family's boy in the corn (scripts/corn_hunt.gd with `boy` > 0;
## scripts/enemies/boy_brain.gd; DESIGN §5 "The boy"). He does not call: every few seconds
## he whispers at your ear how close you are, cold, warmer (nearer than the last time),
## burning (a few steps off); a giggle out of the stalks where he is. Found, you take his
## hand and he says not to look at him, and he follows. Look back at him while you lead him
## (on your screen, near) and his head comes round: the face, the shriek, the hit, and he is
## gone back into the corn to be found again. Medium he lies now and then (warmer when you
## go away), heavy more, and he asks you to turn round. No line of text tells any of it: his
## voice does, at the ear of the warden he plays with (night_warden.gd) and nobody else's.

const FACE_STEPS = preload("res://scripts/night/boy_face.gd")
const DIR := "res://assets/sfx/npc/boy/"
const FACE := "res://assets/textury/npc/boy_face.png"
## His voice is a young woman's pitched up (no child voices to be had).
const PITCH := 1.22
const SAYS := {
	"cold": ["cold_1", "cold_2", "cold_3"], "warm": ["warm_1", "warm_2", "warm_3"], "hot": ["hot_1", "hot_2"],
	"follow": ["follow_1", "follow_2", "follow_3", "follow_4"], "bait": ["bait_1", "bait_2", "bait_3"],
}
## By his tier (1 light .. 3 heavy): how often a hint lies, how often a line while he
## follows is a bait to look, how long a look back he lets go, how hard his face hits.
const LIES := [0.0, 0.0, 0.2, 0.35]
const BAITS := [0.0, 0.0, 0.3, 0.55]
const LOOK := [0.0, 0.4, 0.3, 0.2]
const HIT := [0, 16, 24, 34]
const HEAT := {"cold": -0.7, "warm": 0.22, "hot": 1.0}

var tier := 1
## The last hint he gave and how many times his face came round (for the checks).
var last_hint := ""
var strikes := 0
var whisper_t := 2.5
var _corn: Node
var _lost: Node3D
var _giggle: AudioStreamPlayer3D
var _giggle_t := 7.0
var _last_dist := -1
var _look_t := 0.0
var _grace := 0.0
var _grace_clear := false
var _unseen_t := 0.0
var _line_t := 7.0
## His face: how far into it (-1 none), who has it, whether it has hit.
var _age := -1.0
var _victim: RefCounted
var _hit := false
## What he says later: [[seconds left, id, db]].
var _later: Array = []


func _init(p_tier: int, corn: Node, lost: Node3D) -> void:
	tier = clampi(p_tier, 1, 3)
	_corn = corn
	_lost = lost
	_giggle = AudioStreamPlayer3D.new()
	_giggle.unit_size = 4.0
	_giggle.volume_db = -6.0
	_giggle.max_distance = 60.0
	_giggle.pitch_scale = 1.1
	_lost.add_child(_giggle)


## Every frame: his face, and what he was going to say to `w`.
func tick(delta: float, w: RefCounted) -> void:
	_tick_face(delta)
	for l in _later:
		l[0] = float(l[0]) - delta
		if float(l[0]) <= 0.0 and w != null:
			say(w, str(l[1]), float(l[2]))
	_later = _later.filter(func(l): return float(l[0]) > 0.0)


## Hidden, and `w` is in the corn after him.
func seek(delta: float, w: RefCounted) -> void:
	_giggle_t -= delta
	if _giggle_t <= 0.0:
		_giggle_t = randf_range(9.0, 16.0)
		_giggle.stream = load(DIR + ("giggle_1.mp3" if randf() < 0.5 else "giggle_2.mp3"))
		_giggle.play()
	whisper_t -= delta
	if whisper_t <= 0.0:
		whisper_t = randf_range(3.5, 6.0)
		_whisper(w)
	# The picture goes the way he says (nightmare_fx.set_heat; Richard 8. 11.: "audiovizuály
	# na úrovni pískače/holky"). It lies when he lies.
	var fx = w.fx()
	if last_hint != "" and fx != null:
		fx.set_heat("boy", float(HEAT.get(last_hint, 0.0)))


## Cold, warmer, burning: by the way through the maze from you to him, against the last.
func _whisper(w: RefCounted) -> void:
	var d: int = _corn.path_between(_corn.maze_tile(w.at()), _corn.world_tile(_lost.global_position)).size()
	var kind := "hot" if d <= 3 else ("warm" if (_last_dist >= 0 and d < _last_dist) or d <= 7 else "cold")
	if kind != "hot" and randf() < LIES[tier]:
		kind = "cold" if kind == "warm" else "warm"
	_last_dist = d
	last_hint = kind
	_say_kind(w, kind, -7.0)


## Found: his cold hand in theirs, "found me", and then not to look at him.
func taken(w: RefCounted) -> void:
	# You face him as you take his hand: it counts from the first time you look away (or a
	# few seconds).
	_grace = 6.0
	_grace_clear = false
	_unseen_t = 0.0
	_look_t = 0.0
	_line_t = randf_range(7.0, 11.0)
	say(w, "found", -6.0)
	w.hear(DIR + "hand.mp3", -4.0)
	_later.append([1.6, "rule_1" if randf() < 0.6 else "rule_2", -5.0])


## Led by `w`. True when they looked back at him: his face has them, and he is gone.
func led(delta: float, w: RefCounted) -> bool:
	# His lines behind you; the worse he is, the more of them ask you to turn round.
	_line_t -= delta
	if _line_t <= 0.0:
		_line_t = randf_range(8.0, 14.0)
		_say_kind(w, "bait" if randf() < BAITS[tier] else "follow", -8.0)
	var head := _lost.global_position + Vector3(0, 0.8, 0)
	var cam: Camera3D = w.eye()
	var looked: bool = cam != null and cam.global_position.distance_to(head) <= 9.0 and w.sees(head)
	if not _grace_clear:
		_grace -= delta
		_unseen_t = 0.0 if looked else _unseen_t + delta
		_grace_clear = _unseen_t >= 0.4 or _grace <= 0.0
		return false
	if not looked:
		_look_t = maxf(0.0, _look_t - delta * 2.0)
		return false
	_look_t += delta
	if _look_t < LOOK[tier]:
		return false
	strike(w)
	return true


## His head comes round: the face in theirs, the shriek, the hit.
func strike(w: RefCounted) -> void:
	_look_t = 0.0
	_last_dist = -1
	last_hint = ""
	whisper_t = 4.0
	strikes += 1
	_later = [[2.2, "looked", -6.0]]
	_victim = w
	_age = 0.0
	_hit = false
	w.hear(DIR + "turn.mp3", 0.0)
	var fx = w.fx()
	if fx != null:
		fx.freeze(0.12)
		fx.tinnitus(2.5)


## His face as it stands (boy_face.gd), on that warden's night screen.
func _tick_face(delta: float) -> void:
	if _age < 0.0:
		return
	var before := _age
	_age += delta
	if _victim == null or not is_instance_valid(_victim.body):
		_age = -1.0
		return
	var fx = _victim.fx()
	if before < FACE_STEPS.TURN and _age >= FACE_STEPS.TURN:
		_victim.hear(DIR + "shriek.mp3", 2.0)
	if not _hit and _age >= FACE_STEPS.HIT_AT:
		_hit = true
		if fx != null:
			fx.red_flash(0.55)
			fx.glitch(0.9, 0.7)
		_victim.hurt(HIT[tier])
	var st: Dictionary = FACE_STEPS.step(_age)
	if not bool(st["on"]):
		_age = -1.0
	if fx == null:
		return
	if _age < 0.0:
		fx.close_up_off()
		fx.set_black(0.0)
		return
	var w := float(st["w"])
	fx.close_up(load(FACE), w, float(st["h"]) / w, float(st["shake"]), float(st["rot"]), st["off"])
	fx.set_black(float(st["dark"]) * 0.9)


## The search is over in the middle of it (dawn): the screen given back.
func stop() -> void:
	if _age < 0.0 or _victim == null or not is_instance_valid(_victim.body):
		return
	_age = -1.0
	var fx = _victim.fx()
	if fx != null:
		fx.close_up_off()
		fx.set_black(0.0)


func _say_kind(w: RefCounted, kind: String, db: float) -> void:
	say(w, str((SAYS[kind] as Array).pick_random()), db)


func say(w: RefCounted, id: String, db: float) -> void:
	w.hear(DIR + id + ".mp3", db, PITCH)
