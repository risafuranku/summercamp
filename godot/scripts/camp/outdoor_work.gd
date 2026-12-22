extends Node3D

## Work out in the camp as it is seen and heard where it is done: a fallen branch sawn, rubbish
## bagged (day_events.gd), a lamp's bulb changed, the old cabin mended (maintenance_controller).
## Every stroke has its own short sound, one at a time, and bits of what is worked on fly off
## (rooms/mess_bits.gd); the job done has a sound of its own. The other wardens' work is heard
## and seen the same, from their state ("aw": [kind, how far, the event's id], coop_camp.gd).
## One for the camp, by the world it stands in: `of(world)`.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const BITS = preload("res://scripts/rooms/mess_bits.gd")
const SFX := "res://assets/sfx/camp_work/"
const TAKE := "res://assets/sfx/rooms/work/"
const KINDS := {
	"saw": {"strokes": [SFX + "saw_1.mp3", SFX + "saw_2.mp3", SFX + "saw_3.mp3"], "done": SFX + "branch.mp3", "bits": 6,
		"colors": [Color(0.86, 0.74, 0.5), Color(0.72, 0.58, 0.36), Color(0.94, 0.86, 0.66)], "piece": [Color(0.3, 0.46, 0.2), Color(0.42, 0.56, 0.26), Color(0.22, 0.34, 0.16)]},
	"bag": {"strokes": [TAKE + "take_can_1.mp3", TAKE + "take_paper_1.mp3", TAKE + "take_glass_1.mp3", TAKE + "take_paper_2.mp3", TAKE + "take_can_2.mp3"], "done": SFX + "tie.mp3", "bits": 2,
		"colors": [Color(0.4, 0.44, 0.24), Color(0.34, 0.28, 0.18)], "piece": []},
	"lamp": {"strokes": [SFX + "bulb_1.mp3", SFX + "bulb_2.mp3"], "done": SFX + "bulb_in.mp3", "bits": 2,
		"colors": [Color(0.46, 0.26, 0.14), Color(0.34, 0.2, 0.12)], "piece": []},
	"mend": {"strokes": [SFX + "mend_1.mp3", SFX + "mend_2.mp3"], "done": "", "bits": 4,
		"colors": [Color(0.6, 0.46, 0.28), Color(0.4, 0.3, 0.2), Color(0.5, 0.5, 0.48)], "piece": []},
}
const HEARD := 32.0

var _bits: Node3D
var _voices := {}            # who ("" you, a warden's id) -> AudioStreamPlayer3D
var _last := {}              # who -> the sound had last
var _theirs := {}            # warden's id -> [kind, how far]


static func of(world: Node3D) -> Node3D:
	if world == null or not world.is_inside_tree():
		return null
	var n := world.get_node_or_null("OutdoorWork") as Node3D
	if n == null:
		n = load("res://scripts/camp/outdoor_work.gd").new()
		n.name = "OutdoorWork"
		world.add_child(n)
	return n


## Where your tool is: down your eye's line, an arm's length and a half off, no higher than a
## lying trunk when the work lies at `at`.
static func spot(cam: Camera3D, at: Vector3) -> Vector3:
	if cam == null:
		return at
	var fwd := -cam.global_basis.z
	var off := 1.5
	if fwd.y < -0.05:
		off = clampf((cam.global_position.y - at.y - 0.25) / -fwd.y, 0.8, 2.6)
	return cam.global_position + fwd * off


func _ready() -> void:
	_bits = BITS.new()
	add_child(_bits)


## One stroke of `kind` at `at`; `who`: a warden's id, "" you.
func stroke(kind: String, at: Vector3, who := "") -> void:
	var k: Dictionary = KINDS.get(kind, {})
	if k.is_empty():
		return
	var sounds: Array = k["strokes"]
	var pick := randi() % sounds.size()
	if sounds.size() > 1 and str(sounds[pick]) == str(_last.get(who, "")):
		pick = (pick + 1) % sounds.size()
	_last[who] = str(sounds[pick])
	_say(str(sounds[pick]), at, who, randf_range(0.94, 1.06))
	_throw(k["colors"], int(k["bits"]), at, 0.08)


## A piece of the job is out of the way (a clump of the crown, a heap of cans).
func piece_gone(kind: String, at: Vector3) -> void:
	var cols: Array = KINDS.get(kind, {}).get("piece", [])
	if cols.is_empty():
		_bits.puff(at, 0.45)
	else:
		_throw(cols, 14, at + Vector3(0.0, 0.2, 0.0), 0.4)


## All of it done.
func done(kind: String, at: Vector3) -> void:
	var file := str(KINDS.get(kind, {}).get("done", ""))
	if file != "":
		_say(file, at, "done", 1.0)
	if kind in ["saw", "bag"]:
		_bits.puff(at + Vector3(0.0, 0.1, 0.0), 0.6)


func _throw(cols: Array, n: int, at: Vector3, wide: float) -> void:
	var from := PackedVector3Array()
	var of_color := PackedColorArray()
	for i in n:
		from.append(at + Vector3(randf_range(-wide, wide), randf_range(-0.03, 0.06), randf_range(-wide, wide)))
		of_color.append(cols[randi() % cols.size()])
	var way := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	_bits.fly({"at": from, "colors": of_color, "way": way * 0.6}, at.y - 0.5 if at.y > 0.6 else 0.02, false)


## One voice for each pair of hands: a new stroke takes over from the last one.
func _say(file: String, at: Vector3, who: String, pitch: float) -> void:
	if not ResourceLoader.exists(file):
		return
	var p: AudioStreamPlayer3D = _voices.get(who, null)
	if p == null or not is_instance_valid(p):
		p = AudioStreamPlayer3D.new()
		p.unit_size = 5.0
		p.max_distance = HEARD
		p.volume_db = 2.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_voices[who] = p
	p.global_position = at
	p.stream = load(file)
	p.pitch_scale = pitch
	p.play()


## The other wardens' strokes, as their work gets on.
func _process(_delta: float) -> void:
	var coop = INSTANCE.coop(self)
	if coop == null or not coop.has_partner():
		if not _theirs.is_empty():
			_theirs.clear()
		return
	for id in coop.others():
		var aw = coop.state_of(id).get("aw", [])
		if not aw is Array or (aw as Array).size() < 3:
			_theirs.erase(id)
			continue
		var had: Array = _theirs.get(id, [str(aw[0]), 0.0])
		_theirs[id] = [str(aw[0]), float(aw[1])]
		if str(had[0]) != str(aw[0]) or float(aw[1]) <= float(had[1]):
			continue
		var fig: Node3D = coop.figure_of(id)
		if fig != null and is_instance_valid(fig):
			var low := str(aw[0]) in ["saw", "bag"]
			stroke(str(aw[0]), fig.global_position + fig.global_basis.z * -0.7 + Vector3(0.0, 0.3 if low else 1.4, 0.0), str(id))
		if int(aw[2]) >= 0:
			var main = INSTANCE.main_of(self)
			if main != null and main.get("_day_events") != null:
				main._day_events.show_work(int(aw[2]), float(aw[1]))
