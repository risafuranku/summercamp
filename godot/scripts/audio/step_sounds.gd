extends RefCounted

## Steps on foot out in the camp, the same for everyone who walks there: your own
## (player_controller.gd), the other warden's (coop/remote_player.gd), the ones behind you at
## night (night/director_effects.gd). One sound a step (assets/sfx/steps/<surface>_a..d.mp3)
## by what is under the foot: grass, the gravel of a path or the road, the planks of the
## jetty or a porch, mud when the ground is wet through, a puddle, snow once it lies.
## All of them deep and round, nothing above half a kilohertz: a step comes twice a second
## for hours (Richard 22. 12. 2026: "jenom hluboký dun dun většinou, ať to neruší").
## Made by tools/audiogen/steps_deep.py out of prompts_steps.tsv.

const DIR := "res://assets/sfx/steps/"
const SURFACES := ["grass", "gravel", "wood", "mud", "snow", "puddle"]
## A foot on the edge of a path is on the path when most of it is.
const FOOT: Array[Vector2] = [Vector2.ZERO, Vector2(0.24, 0.22), Vector2(-0.24, 0.22), Vector2(0.24, -0.22), Vector2(-0.24, -0.22)]

static var _takes: Dictionary = {}   # surface -> [AudioStream]
static var _land: AudioStream

var _ground_life: Node               # the puddles (scripts/ambient/ground_life.gd)
var _lake: Node                      # the camp's lake (scripts/camp_lake.gd)
var _last := -1


func _init() -> void:
	if not _takes.is_empty():
		return
	for surf in SURFACES:
		var set: Array = []
		for v in ["a", "b", "c", "d"]:
			var path := "%s%s_%s.mp3" % [DIR, surf, v]
			if ResourceLoader.exists(path):
				set.append(load(path))
		_takes[surf] = set
	if ResourceLoader.exists(DIR + "land.mp3"):
		_land = load(DIR + "land.mp3")


## A step on `surface`, never the same take twice running. Null when there is none.
func take(surface: String) -> AudioStream:
	var set: Array = _takes.get(surface, [])
	if set.is_empty():
		set = _takes.get("grass", [])
	if set.is_empty():
		return null
	var k := randi() % set.size()
	if k == _last and set.size() > 1:
		k = (k + 1) % set.size()
	_last = k
	return set[k]


## Both feet down from a jump or a ledge.
func land() -> AudioStream:
	return _land


## What a foot at `at` stands on. `main`: the camp's; `skip`: the walker's own body.
func surface_at(main: Node, world: World3D, at: Vector3, skip: Array[RID] = []) -> String:
	var ground := _ground_at(main, world, at, skip)
	if ground == "wood" or main == null:
		return ground
	if _ground_life == null or not is_instance_valid(_ground_life):
		_ground_life = main.find_child("GroundLife", true, false)
	if _ground_life != null and _ground_life.has_method("puddle_at") and bool(_ground_life.puddle_at(at)):
		return "puddle"
	# In the lake's shallows (camp_lake.gd lets you wade a stride in): the water's splash.
	if _lake == null or not is_instance_valid(_lake):
		_lake = main.find_child("CampLake", true, false)
	if _lake != null and _lake.has_method("in_water") and bool(_lake.in_water(at)):
		return "puddle"
	if main.get("_day_index") != null and main.get("_time_of_day_hours") != null:
		if Season.snow_cover(int(main.get("_day_index")), float(main.get("_time_of_day_hours"))) >= 0.2:
			return "snow"
	return ground


func _ground_at(main: Node, world: World3D, at: Vector3, skip: Array[RID]) -> String:
	if _on_path(main, at):
		return "gravel"
	var space := world.direct_space_state if world != null else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.8)
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var n := hit["collider"] as Node
			while n != null and not (n is Window):
				var nm := String(n.name).to_lower()
				if n.has_meta("surface"):
					return str(n.get_meta("surface"))
				if n.is_in_group("paths") or n.is_in_group("road_south") or nm.contains("road") or nm.contains("path"):
					return "gravel"
				if nm.contains("jetty") or nm.contains("pier") or nm.contains("porch") or nm.contains("deck"):
					return "wood"
				# Up on a building (a porch, a step): its boards.
				if n.has_meta("building_type") and (hit["position"] as Vector3).y > 0.08:
					return "wood"
				n = n.get_parent()
	var look = main.get("_season_look") if main != null else null
	if look != null and float(look.get("wet")) > 0.45:
		return "mud"
	return "grass"


## Most of the foot on a path's tile.
func _on_path(main: Node, at: Vector3) -> bool:
	var grid = main.get("grid_manager") if main != null else null
	if grid == null:
		return false
	var on := 0
	for o in FOOT:
		var coord: Vector2i = grid.world_to_grid(at + Vector3(o.x, 0.0, o.y))
		var tile = grid.get_tile(coord) if grid.is_in_bounds(coord) else null
		var there = tile.occupant if tile != null and bool(tile.occupied) else null
		if there is Node and ((there as Node).is_in_group("paths") or str(there.get_meta("building_type", "")) == "path"):
			on += 1
	return on * 2 > FOOT.size()
