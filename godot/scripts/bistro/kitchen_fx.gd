extends Node3D

## The kitchen's air in the room itself, in 3D (business/station_steam.gd, standing up off the
## stations' surfaces, twelve steps a second): steam off the pot while it is hot and off
## the fryer's oil while a basket is down, grey smoke off the pan when a slice is going
## black and off the pot when it catches. Seen from the room and from over the station.
## scripts/service_interior.gd makes one in the kitchen.

const LAYOUT := preload("res://scripts/bistro/bistro_layout.gd")
const RULES := preload("res://core/systems/bistro_rules.gd")
const STEAM := preload("res://scripts/business/station_steam.gd")
const STEP := 1.0 / 12.0
## Where on each surface the air comes off (its picture's 640x360 pixels).
const SPOTS := {"pan": ["stove", Vector2(205, 150)], "fryer": ["stove", Vector2(440, 150)], "pot": ["pot", Vector2(160, 150)]}

## How wide and how high it stands there.
const SIZES := {"pan": Vector2(0.3, 0.5), "fryer": Vector2(0.3, 0.55), "pot": Vector2(0.4, 0.65)}

var key := ""
var kitchen: Node

var _sources: Dictionary = {}   # spot -> its steam
var _acc := 0.0


func _ready() -> void:
	var n := 0.0
	for spot in SPOTS:
		var s := STEAM.make(self, _at(str(SPOTS[spot][0]), SPOTS[spot][1]) + Vector3(0, 0.05, 0), SIZES[spot], n)
		s.set("target", 0.0)
		_sources[spot] = s
		n += 1.0


## A point on a station's surface (picture pixels) in this node's space.
func _at(station: String, px: Vector2) -> Vector3:
	var d: Dictionary = LAYOUT.SURFACES[station]
	var sz: Vector2 = d["size"]
	var local := Vector3((px.x / 640.0 - 0.5) * sz.x, 0.0, (px.y / 360.0 - 0.5) * sz.y)
	return (d["at"] as Vector3) + local.rotated(Vector3.UP, deg_to_rad(float(d["yaw"])))


func _process(delta: float) -> void:
	_acc += delta
	if _acc < STEP or kitchen == null or key == "" or not is_visible_in_tree():
		return
	_acc = 0.0
	var s: Dictionary = kitchen.site(key)
	var pot: Dictionary = s["pot"]
	var st: Dictionary = kitchen.stove_state(key)
	_run("pot", int(pot["level"]) > 0 and float(pot["heat"]) >= 0.6, float(pot["catch"]) > 0.75 or kitchen.burnt_flash.has(key))
	_run("fryer", str(s["basket"]["st"]) == "down", false)
	var pan_busy := false
	for slot in s["pan"]:
		pan_busy = pan_busy or not (slot as Dictionary).is_empty()
	_run("pan", pan_busy, bool(st["burning"]))


## The air over one spot: steam, or smoke when it burns, or none.
func _run(spot: String, on: bool, burning: bool) -> void:
	var s: Node3D = _sources[spot]
	s.set("smoke", burning)
	s.set("target", 1.5 if burning else (0.8 if on else 0.0))
