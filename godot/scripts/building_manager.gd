extends Node3D

const INSTANCE = preload("res://scripts/instance/instance.gd")
@export var placement_range: float = 24.0
@export var tent_height: float = 1.8
## A tent's size (width, ridge, length): the room inside it, tent_interior.gd's (1.96 m by
## 1.26 m by 2.5 m), with its canvas round it; the best one bigger.
const TENT_SIZE := Vector3(2.1, 1.4, 2.6)
const TENT_SIZE_BIG := Vector3(2.4, 1.8, 2.8)
@export var cabin_height: float = 2.8
const CABIN_LAYOUT = preload("res://scripts/cabin_layout.gd")
const TEXTURE_STYLE_SCRIPT = preload("res://scripts/texture_style.gd")
const BUILDING_MODELS = preload("res://scripts/building_models.gd")
const PATH_TILES = preload("res://scripts/path_tiles.gd")
const RECEPTION_LAYOUT = preload("res://scripts/reception/reception_layout.gd")
const LAMP_SPOT = preload("res://scripts/lamp_spot.gd")
const CONSTRUCTION = preload("res://core/systems/construction_rules.gd")
const SPONSOR = preload("res://core/systems/sponsor_rules.gd")
const CONSTRUCTION_SITE = preload("res://scripts/camp/construction_site.gd")
const PSX_TEXTURE_DEFAULT_UV := Vector2(1.35, 1.35)
const PATH_MESH_TILE_COVERAGE := 1.0
const PATH_MESH_Y_OFFSET := 0.06
const PATH_ALPHA_SCISSOR_THRESHOLD := 0.33
const LAMP_LIGHT_OCCLUSION_MULTIPLIER := 0.28
const LAMP_LIGHT_NORMALIZATION := 1.45

var _grid_manager
var _structures_root: Node3D
var _texture_style
var _models = null
var _lamps_active: bool = false
## A tube caught (dusk, the power back, a blackout's end): where, for its sound
## (ambient/world_sounds.gd).
signal lamp_struck(at: Vector3)
## The camp lights lamp after lamp out from the reception, this far apart, a big camp faster:
## all of them within LAMPS_ALL_WITHIN.
const LAMP_STEP := 0.45
const LAMPS_ALL_WITHIN := 7.0
var _lamp_runtime: Dictionary = {}
var _lamp_rng := RandomNumberGenerator.new()
var _lamp_flicker_roll_timer: float = 60.0
var _lamp_beam_texture: Texture2D = null
var _lamp_player_cache: Node3D = null


func _ready() -> void:
	_ensure_structures_root()
	_texture_style = TEXTURE_STYLE_SCRIPT.new()
	_lamp_rng.randomize()
	var placed_cb := Callable(self, "_on_building_placed_event")
	if INSTANCE.bus(self).has_signal("building_placed") and not INSTANCE.bus(self).building_placed.is_connected(placed_cb):
		INSTANCE.bus(self).building_placed.connect(placed_cb)
	var removed_cb := Callable(self, "_on_building_removed_event")
	if INSTANCE.bus(self).has_signal("building_removed") and not INSTANCE.bus(self).building_removed.is_connected(removed_cb):
		INSTANCE.bus(self).building_removed.connect(removed_cb)
	var torn_cb := Callable(self, "_on_room_torn_check")
	if INSTANCE.bus(self).has_signal("accommodation_state_changed") and not INSTANCE.bus(self).accommodation_state_changed.is_connected(torn_cb):
		INSTANCE.bus(self).accommodation_state_changed.connect(torn_cb)
	if INSTANCE.bus(self).has_signal("room_task_done"):
		INSTANCE.bus(self).room_task_done.connect(func(key: String, _task: String) -> void: _on_room_torn_check(key, "", 0))


func _process(delta: float) -> void:
	if _lamp_runtime.is_empty():
		return

	_prune_stale_lamp_runtime()
	if _lamp_runtime.is_empty():
		return
	_update_lamp_air()

	if _lamps_active:
		_lamp_flicker_roll_timer -= maxf(delta, 0.0)
		if _lamp_flicker_roll_timer <= 0.0:
			_roll_lamp_flickers()
			_lamp_flicker_roll_timer = _lamp_rng.randf_range(56.0, 68.0)

	var lamp_ids = _lamp_runtime.keys()
	for lamp_id_var in lamp_ids:
		var lamp_id = int(lamp_id_var)
		var entry_any = _lamp_runtime.get(lamp_id, null)
		if not (entry_any is Dictionary):
			continue
		var entry: Dictionary = entry_any
		_update_lamp_beam_orientation(entry)
		# A director's blackout ends: the lamp stutters back on.
		if float(entry.get("dark_until", 0.0)) > 0.0 and float(entry["dark_until"]) <= Time.get_ticks_msec() / 1000.0:
			entry["dark_until"] = 0.0
			entry["waits_turn"] = false
			entry["flicker_remaining"] = 0.7
			_apply_lamp_entry_base_state(entry, _lamps_active)
			if _lamps_active and not _is_lamp_entry_broken(entry):
				lamp_struck.emit(lamp_bulb_at((entry["root"] as Node3D).global_position))
		# A bulb near its end stutters now and then between the rolls.
		var tired := 1.0 - _wear_of(entry)
		if _lamps_active and tired > 0.5 and float(entry.get("flicker_remaining", 0.0)) <= 0.0 and _lamp_rng.randf() < delta * (tired - 0.5) * 0.5:
			entry["flicker_remaining"] = _lamp_rng.randf_range(0.2, 0.9)
			entry["flicker_phase"] = _lamp_rng.randf_range(0.0, TAU)
		_update_lamp_flicker(entry, maxf(delta, 0.0))
		_lamp_runtime[lamp_id] = entry


func _on_building_placed_event(building_id: String, origin: Vector2i, _footprint: Vector2i, rotation_steps: int) -> void:
	# This method is called AFTER state is updated.
	# We just need to spawn the visual representation.
	# We can reuse existing place_ methods but we might need to bypass some checks if they are redundant or rely on old state logic that might conflict?
	# Actually, existing place_ methods call `_grid_manager.occupy_footprint` which updates `GridManager`.
	# We should keep this for now to keep GridManager in sync with GridModel until GridManager is fully replaced.
	if building_id == CONSTRUCTION.TYPE:
		place_site_at(origin, _footprint, rotation_steps)
		return
	place_building_at_visual_only(origin, building_id, rotation_steps)

func _on_building_removed_event(origin: Vector2i) -> void:
	# Find the structure at this origin and remove it.
	# GridManager has get_tile(origin).occupant
	if _grid_manager:
		var tile = _grid_manager.get_tile(origin)
		if tile and tile.occupied and tile.occupant:
			var structure = tile.occupant
			
			# Remove from visual grid
			# If structure is multi-tile, we need to clear all tiles.
			# Using building metadata or grid manager helper if available.
			if building_manager_has_remove_logic():
				remove_structure(structure)
			else:
				# Fallback manual removal
				_grid_manager.set_tile_occupied(origin, false, null) # This is just one tile... not good for multi-tile.
				structure.queue_free()

func building_manager_has_remove_logic() -> bool:
	return has_method("remove_structure")


func setup(grid_manager) -> void:
	_grid_manager = grid_manager
	_ensure_structures_root()


## Lamps whose bulb has gone (a breakdown, a night job): dark until repaired, whatever
## the grid does. Keys are grid origins "x:y".
var _broken_lamps: Dictionary = {}
## How bright each lamp's bulb still is (maintenance_controller: the wear), "x:y" -> 0..1.
var _lamp_wear: Dictionary = {}


func set_lamp_wear(key: String, brightness: float) -> void:
	if absf(float(_lamp_wear.get(key, 1.0)) - brightness) < 0.005:
		return
	_lamp_wear[key] = brightness
	for lamp_id in _lamp_runtime.keys():
		var entry: Dictionary = _lamp_runtime[lamp_id]
		if _lamp_key(entry) == key:
			_apply_lamp_entry_base_state(entry, _lamps_active)
			_lamp_runtime[lamp_id] = entry


func _lamp_key(entry: Dictionary) -> String:
	var root = entry.get("root", null) as Node3D
	if root == null or not is_instance_valid(root):
		return ""
	var origin = root.get_meta("grid_origin", null)
	return "%d:%d" % [(origin as Vector2i).x, (origin as Vector2i).y] if origin is Vector2i else ""


func _wear_of(entry: Dictionary) -> float:
	return float(_lamp_wear.get(_lamp_key(entry), 1.0))


func set_broken_lamps(keys: Array) -> void:
	var next := {}
	for k in keys:
		next[str(k)] = true
	if next == _broken_lamps:
		return
	_broken_lamps = next
	for lamp_id in _lamp_runtime.keys():
		var entry: Dictionary = _lamp_runtime[lamp_id]
		_apply_lamp_entry_base_state(entry, _lamps_active)
		_lamp_runtime[lamp_id] = entry


## The night director: the lamp nearest `pos` within `radius` goes dark for `seconds`,
## then flickers back. Returns where it stands (INF: none near, or already out).
func darken_lamp_near(pos: Vector3, radius: float, seconds: float) -> Vector3:
	if not _lamps_active:
		return Vector3.INF
	var best: Dictionary = {}
	var best_d := radius
	var now := Time.get_ticks_msec() / 1000.0
	for lamp_id in _lamp_runtime.keys():
		var e: Dictionary = _lamp_runtime[lamp_id]
		var root = e.get("root", null) as Node3D
		if root == null or not is_instance_valid(root) or _is_lamp_entry_broken(e):
			continue
		var d: float = root.global_position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = e
	if best.is_empty():
		return Vector3.INF
	best["dark_until"] = now + seconds
	_apply_lamp_entry_base_state(best, false)
	return (best["root"] as Node3D).global_position


## Where the lamps lit now stand (the mushroom granny goes for them,
## scripts/enemies/basket_brain.gd).
## The bulb of the lamp standing at `foot` (out on its arm), a metre over the foot if none.
func lamp_bulb_at(foot: Vector3) -> Vector3:
	var best := foot + Vector3(0, 3.1, 0)
	var best_d := 2.0
	for lamp_id in _lamp_runtime.keys():
		var e: Dictionary = _lamp_runtime[lamp_id]
		var root = e.get("root", null) as Node3D
		var spot = e.get("spot", null) as Node3D
		if root != null and is_instance_valid(root) and spot != null and is_instance_valid(spot):
			var d := Vector2(root.global_position.x - foot.x, root.global_position.z - foot.z).length()
			if d < best_d:
				best_d = d
				best = spot.global_position
	return best


func lit_lamp_positions() -> Array:
	var out: Array = []
	if not _lamps_active:
		return out
	for lamp_id in _lamp_runtime.keys():
		var e: Dictionary = _lamp_runtime[lamp_id]
		var root = e.get("root", null) as Node3D
		if root != null and is_instance_valid(root) and not _is_lamp_entry_broken(e):
			out.append(root.global_position)
	return out


## The lamp nearest `pos` within `radius` darkened by darken_lamp_near is lit again now
## (its bulb back in). Whether there was one.
func relight_lamp_near(pos: Vector3, radius: float) -> bool:
	for lamp_id in _lamp_runtime.keys():
		var e: Dictionary = _lamp_runtime[lamp_id]
		var root = e.get("root", null) as Node3D
		if root == null or not is_instance_valid(root) or float(e.get("dark_until", 0.0)) <= 0.0:
			continue
		if root.global_position.distance_to(pos) <= radius:
			e["dark_until"] = 0.0
			_apply_lamp_entry_base_state(e, _lamps_active)
			return true
	return false


func _is_lamp_entry_broken(entry: Dictionary) -> bool:
	if float(entry.get("dark_until", 0.0)) > Time.get_ticks_msec() / 1000.0:
		return true
	var root = entry.get("root", null) as Node3D
	if root == null or not is_instance_valid(root) or _broken_lamps.is_empty():
		return false
	var origin = root.get_meta("grid_origin", null)
	if not (origin is Vector2i):
		return false
	return _broken_lamps.has("%d:%d" % [(origin as Vector2i).x, (origin as Vector2i).y])


## `in_turn`: one after another (dusk, the power back), else all at once (a load, a jump).
func set_lamps_active(active: bool, in_turn: bool = false) -> void:
	if active and in_turn and not _lamps_active:
		_line_up_lamps()
	_lamps_active = active
	_lamp_flicker_roll_timer = _lamp_rng.randf_range(54.0, 68.0)
	var lamp_ids = _lamp_runtime.keys()
	for lamp_id_var in lamp_ids:
		var lamp_id = int(lamp_id_var)
		var entry_any = _lamp_runtime.get(lamp_id, null)
		if not (entry_any is Dictionary):
			continue
		var entry: Dictionary = entry_any
		entry["flicker_remaining"] = 0.0
		entry["flicker_phase"] = _lamp_rng.randf_range(0.0, TAU)
		_apply_lamp_entry_base_state(entry, _lamps_active)
		_lamp_runtime[lamp_id] = entry


## Each lamp dark till its turn. By where it stands, no dice: every warden sees the same
## lamp catch next.
func _line_up_lamps() -> void:
	var from := Vector3.ZERO
	for c in _structures_root.get_children() if _structures_root != null else []:
		if str(c.get_meta("building_type", "")) == "main_building":
			from = (c as Node3D).global_position
			break
	var now := Time.get_ticks_msec() / 1000.0
	var line: Array = []
	for lamp_id in _lamp_runtime.keys():
		var e: Dictionary = _lamp_runtime[lamp_id]
		var root = e.get("root", null)
		if not is_instance_valid(root) or not (root is Node3D) or not (root as Node3D).is_inside_tree():
			continue
		# One the granny or a blackout holds dark stays theirs.
		if float(e.get("dark_until", 0.0)) > now and not bool(e.get("waits_turn", false)):
			continue
		var at: Vector3 = (root as Node3D).global_position
		line.append([snappedf(at.distance_to(from), 0.01), _lamp_key(e), e])
	line.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else str(a[1]) < str(b[1]))
	var step := minf(LAMP_STEP, LAMPS_ALL_WITHIN / maxf(1.0, line.size()))
	for i in line.size():
		var e: Dictionary = line[i][2]
		# Not a metronome: each a little off its beat.
		var off := float(hash(line[i][1]) % 100) / 100.0
		e["dark_until"] = now + step * (float(i) + 0.6 * off) + 0.05
		e["waits_turn"] = true


func clear_structures() -> void:
	_ensure_structures_root()
	_lamp_runtime.clear()
	var existing_children := _structures_root.get_children()
	for child_any in existing_children:
		var child := child_any as Node
		if child == null:
			continue
		# Detach immediately so same-frame rebuild passes don't see stale structures.
		_structures_root.remove_child(child)
		child.queue_free()


func place_main_building(origin: Vector2i, footprint: Vector2i = Vector2i(2, 2)) -> bool:
	_ensure_structures_root()
	if _grid_manager == null:
		return false
	if not _grid_manager.can_place_footprint(origin, footprint, true):
		return false

	var building = StaticBody3D.new()
	building.name = "MainBuilding"
	_tag_structure(building, origin, footprint, "main_building", true)
	_structures_root.add_child(building)

	# The reception is built from the office's own plan (scripts/reception/reception_layout.gd),
	# a plank cabin whose door and windows are the ones you use inside (playtest
	# 2026-10-17). It used to be a brick box with windows anywhere.
	var bounds: Rect2 = RECEPTION_LAYOUT.local_bounds()
	var size = Vector3(bounds.size.x + 0.3, 3.4, bounds.size.y + 0.3)
	var center = _grid_manager.get_footprint_center(origin, footprint)
	building.position = center + Vector3(0.0, size.y * 0.5 - 0.08, 0.0)
	# Its front (the door, the office window) to the east, onto the gate lane: in from the
	# barrier you come straight up to its door (the user 4. 11.: "turn the reception 90
	# degrees so the main door is right by the way in from the barrier"). Everything inside
	# and every view in and out goes by its transform (ReceptionLayout.room_to_local).
	building.rotation.y = PI * 0.5
	# The turn the Builder draws it by, as for anything built turned (a quarter turn = 1):
	# its picture stood the old way round (the user 5. 11.).
	building.set_meta("build_rotation", 1)
	var ground_y: float = -(size.y * 0.5 - 0.08)

	var collider = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = Vector3(bounds.get_center().x, 0.0, bounds.get_center().y)
	building.add_child(collider)

	var shell := Node3D.new()
	shell.name = "Shell"
	shell.position = Vector3(0.0, ground_y, 0.0)
	building.add_child(shell)
	if _models == null:
		_models = BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
	var glass: Dictionary = _models.reception(shell)
	building.set_meta("reception_glass", glass)

	# The door you walk in by (E): where the office's door is.
	var door_room := Vector3((RECEPTION_LAYOUT.DOOR_X.x + RECEPTION_LAYOUT.DOOR_X.y) * 0.5, 0.0, -2.55)
	var door_local: Vector3 = RECEPTION_LAYOUT.local(door_room)
	var door = StaticBody3D.new()
	door.name = "Door"
	door.add_to_group("crt_interactable")
	var door_col = CollisionShape3D.new()
	var door_shape = BoxShape3D.new()
	door_shape.size = Vector3(1.2, 2.4, 0.32)
	door_col.shape = door_shape
	door.add_child(door_col)
	door.position = Vector3(door_local.x, ground_y + 1.1, bounds.end.y + 0.2)
	building.add_child(door)

	# The standing sign keeps its spot (where it stood by the old building).
	_spawn_office_sign(building, Vector3(7.2, 3.4, 7.2))
	_set_structure_condition_internal(building, _default_condition_for_type("main_building"))
	_grid_manager.occupy_footprint(origin, footprint, building, _grid_manager.TILE_BUILDING, true)
	return true


func get_footprint_for_building(building_type: String) -> Vector2i:
	match building_type:
		"tent_1", "tent_2", "tent_3", "toilet_block", "shower_block", "bonfire", "power_generator", "sewer", "water_pump", "sewage_tank", "dumpsters", "path", "lamp_post":
			return Vector2i(1, 1)
		"cabin", "cabin_1", "cabin_2", "cabin_3", "restaurant", "pub", "staffroom", "warehouse":
			return Vector2i(2, 2)
		"vecerka":
			# The Jednota (agent C, 20. 10.): three by three, its model building_models._jednota.
			return Vector2i(3, 3)
		"bowling":
			# The bowling alley (21. 10.): three by five, its model building_models._bowling.
			return Vector2i(3, 5)
		"caravan_1", "caravan_2", "caravan_3", "sports_field", "lake_slide", "playground":
			return Vector2i(2, 1)
		_:
			return Vector2i(1, 1)


func place_building_at_visual_only(origin: Vector2i, building_id: String, rotation_steps: int) -> void:
	# Calls the legacy placement logic which instantiates the node and updates grid_manager
	# We ignore the return value because Actions should have guaranteed validity.
	var placed_ok := place_building_at(origin, building_id, rotation_steps)
	if placed_ok:
		_apply_structure_rotation_at(origin, building_id, rotation_steps)
		
	if building_manager_has_remove_logic() and false: # Just to use the helper to avoid warning if not unused
		pass 

## A building going up (core/systems/construction_rules.gd): the slab, the walls rising, the
## scaffold and the workers (scripts/camp/construction_site.gd) on `cells` (the footprint
## as it stands, turned); what it will be is in GameState.sites under its origin.
func place_site_at(origin: Vector2i, cells: Vector2i, rotation := 0) -> bool:
	_ensure_structures_root()
	if _grid_manager == null or not _grid_manager.can_place_footprint(origin, cells):
		return false
	var structure := StaticBody3D.new()
	structure.name = "Site"
	structure.add_to_group("sites")
	_tag_structure(structure, origin, cells, CONSTRUCTION.TYPE, false)
	structure.set_meta("build_rotation", wrapi(rotation, 0, 4))
	_structures_root.add_child(structure)
	structure.position = _grid_manager.get_footprint_center(origin, cells) + Vector3(0.0, -0.05, 0.0)
	var ts: float = _grid_manager.tile_size
	var metres := Vector2(ts * cells.x, ts * cells.y)
	if _models == null:
		_models = BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
	var key := CONSTRUCTION.key(origin)
	var state = INSTANCE.core(self).get_state()
	var site: Dictionary = state.sites.get(key, {}) if state != null else {}
	var view := CONSTRUCTION_SITE.new()
	view.name = "SiteView"
	view.setup(key, str(site.get("type", "")), metres, Callable(_models, "_camp_or"))
	structure.add_child(view)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(metres.x * 0.96, 2.4, metres.y * 0.96)
	col.shape = shape
	col.position = Vector3(0.0, 1.2, 0.0)
	structure.add_child(col)
	_grid_manager.occupy_footprint(origin, cells, structure)
	return true


## `rotation`: quarter turns; an oblong one takes its footprint turned (GridModel.turned).
func place_building_at(origin: Vector2i, building_type: String, rotation := 0) -> bool:
	_turn = wrapi(rotation, 0, 4)
	if building_type == "bench" and _get_path_root_at(origin) != null:
		return place_bench_on_path_at(origin, _turn)
	if building_type.begins_with("tent_"):
		var level = 1
		var parts = building_type.split("_")
		if parts.size() >= 2:
			level = int(parts[1])
		return place_tent_at(origin, level)

	match building_type:
		"vecerka":
			return _place_placeholder_at(origin, "vecerka", Vector2i(3, 3), Color(0.58, 0.60, 0.62), Color(0.72, 0.2, 0.16), "services", 3.6)
		"bowling":
			return _place_placeholder_at(origin, "bowling", Vector2i(3, 5), Color(0.58, 0.58, 0.56), Color(0.78, 0.16, 0.18), "services", 4.6)
		"cabin", "cabin_1":
			return place_cabin_at(origin, 1)
		"cabin_2":
			return place_cabin_at(origin, 2)
		"cabin_3":
			return place_cabin_at(origin, 3)
		"path":
			return place_path_at(origin)
		"lamp_post":
			return place_lamp_post_at(origin)
		"caravan_1", "caravan_2", "caravan_3":
			return _place_caravan_at(origin, int(building_type.right(1)))
		"toilet_block":
			return _place_placeholder_at(origin, "toilet_block", Vector2i(1, 1), Color(0.58, 0.56, 0.50), Color(0.46, 0.36, 0.30), "services", 2.28)
		"shower_block":
			return _place_placeholder_at(origin, "shower_block", Vector2i(1, 1), Color(0.56, 0.64, 0.70), Color(0.44, 0.36, 0.30), "services", 3.08)
		"pub":
			return _place_placeholder_at(origin, "pub", Vector2i(2, 2), Color(0.48, 0.30, 0.24), Color(0.70, 0.44, 0.30), "services", 2.10)
		"restaurant":
			return _place_placeholder_at(origin, "restaurant", Vector2i(2, 2), Color(0.56, 0.38, 0.24), Color(0.78, 0.56, 0.34), "services", 2.90)
		"bonfire":
			return _place_placeholder_at(origin, "bonfire", Vector2i(1, 1), Color(0.42, 0.28, 0.20), Color(0.96, 0.56, 0.24), "attractions", 0.7)
		"sports_field":
			return _place_placeholder_at(origin, "sports_field", Vector2i(2, 1), Color(0.30, 0.54, 0.30), Color(0.84, 0.88, 0.86), "attractions", 0.5)
		"lake_slide":
			return _place_placeholder_at(origin, "lake_slide", Vector2i(2, 1), Color(0.26, 0.44, 0.72), Color(0.92, 0.60, 0.22), "attractions", 1.25)
		"power_generator":
			return _place_placeholder_at(origin, "power_generator", Vector2i(1, 1), Color(0.46, 0.44, 0.42), Color(0.90, 0.84, 0.34), "utilities", 1.25)
		"sewer", "water_pump", "sewage_tank":
			return _place_placeholder_at(origin, "sewer", Vector2i(1, 1), Color(0.34, 0.44, 0.36), Color(0.56, 0.66, 0.46), "utilities", 0.54)
		"dumpsters":
			return _place_placeholder_at(origin, "dumpsters", Vector2i(1, 1), Color(0.22, 0.38, 0.28), Color(0.18, 0.30, 0.22), "utilities", 0.9)
		"bench", "picnic_table", "flower_bed", "gnome", "flagpole", "ping_pong", "hammock", "tree_spruce", "tree_birch":
			return _place_placeholder_at(origin, building_type, Vector2i(1, 1), Color(0.4, 0.5, 0.3), Color(0.8, 0.7, 0.5), "attractions", 0.6)
		"pa_pole":
			return _place_placeholder_at(origin, "pa_pole", Vector2i(1, 1), Color(0.55, 0.55, 0.52), Color(0.6, 0.45, 0.3), "attractions", 7.5)
		"billboard":
			return _place_placeholder_at(origin, "billboard", Vector2i(2, 1), Color(0.55, 0.5, 0.42), Color(0.8, 0.2, 0.15), "attractions", 5.0)
		"mega_gnome":
			return _place_placeholder_at(origin, "mega_gnome", Vector2i(2, 2), Color(0.4, 0.5, 0.3), Color(0.8, 0.7, 0.5), "attractions", 2.9)
		"playground":
			return _place_placeholder_at(origin, "playground", Vector2i(2, 1), Color(0.6, 0.5, 0.3), Color(0.9, 0.3, 0.2), "attractions", 1.2)
		"corn_stand":
			return _place_placeholder_at(origin, "corn_stand", Vector2i(1, 1), Color(0.9, 0.8, 0.3), Color(0.8, 0.2, 0.15), "services", 2.4)
		"staffroom":
			return _place_placeholder_at(origin, "staffroom", Vector2i(2, 2), Color(0.7, 0.68, 0.6), Color(0.2, 0.2, 0.2), "services", 2.9)
		"warehouse":
			return _place_placeholder_at(origin, "warehouse", Vector2i(2, 2), Color(0.6, 0.6, 0.58), Color(0.3, 0.3, 0.3), "services", 3.0)
		_:
			return false


func _apply_structure_rotation_at(origin: Vector2i, building_type: String, rotation_steps: int) -> void:
	if _grid_manager == null:
		return
	var tile = _grid_manager.get_tile(origin)
	if tile == null or not tile.occupied or tile.occupant == null:
		return
	var structure = _resolve_structure_root(tile.occupant)
	if structure == null:
		return
	# Only the thing just built: a lamp on a path leaves the tile to the path, and the
	# lamp's rotation (0) turned the path under it (its texture no longer joined up).
	if str(structure.get_meta("building_type", "")) != building_type:
		return
	if not _building_supports_rotation(building_type):
		structure.set_meta("build_rotation", 0)
		return
	var normalized_rotation = wrapi(int(rotation_steps), 0, 4)
	# (An oblong one takes its footprint turned with it: place_building_at.)
	structure.set_meta("build_rotation", normalized_rotation)
	structure.rotation.y = deg_to_rad(float(normalized_rotation) * 90.0)


func _building_supports_rotation(building_type: String) -> bool:
	return not (building_type == "" or building_type == "path" or building_type == "demolish")


func place_tent_in_front(player: Node3D) -> bool:
	var origin = find_nearest_free_tile_in_front(player, Vector2i(1, 1), placement_range)
	if origin.x < 0:
		return false
	return place_tent_at(origin)


func place_cabin_in_front(player: Node3D) -> bool:
	var footprint = Vector2i(2, 2)
	var origin = find_nearest_free_tile_in_front(player, footprint, placement_range)
	if origin.x < 0:
		return false
	return place_cabin_at(origin)


func place_tent_at(origin: Vector2i, level: int = 1) -> bool:
	_ensure_structures_root()
	if _grid_manager == null:
		return false
	if not _grid_manager.can_place_footprint(origin, Vector2i(1, 1)):
		return false

	var tent_root = StaticBody3D.new()
	tent_root.name = "Tent_Lv%d" % level
	tent_root.add_to_group("tents")
	_tag_structure(tent_root, origin, Vector2i(1, 1), "tent_%d" % level, false)
	_structures_root.add_child(tent_root)

	var tile_size = _grid_manager.tile_size
	var center = _grid_manager.grid_to_world(origin)
	tent_root.position = center + Vector3(0.0, -0.05, 0.0)

	# Tent colors, counts and sizes per level: every tent at least the room you crawl into
	# (tent_interior.gd, its front gable the doorway: building_models.TENT_DOORWAY), the room
	# standing in it in the camp's one world (W26); the best tent bigger round it.
	var tent_color: Color
	var count: int
	var size: Vector3 = TENT_SIZE
	match level:
		1:
			tent_color = Color(1.00, 0.86, 0.16)  # Yellow — small
			count = 1
		2:
			tent_color = Color(0.96, 0.14, 0.10)  # Red — 2x baseline
			count = 2
		3:
			tent_color = Color(0.16, 0.42, 1.00)  # Blue — 1 big tent
			count = 1
			size = TENT_SIZE_BIG
		_:
			tent_color = Color(0.90, 0.80, 0.40)
			count = 1

	# Spawn tent(s) within the tile (the pair side by side, a hand apart).
	var offsets: Array = []
	if count == 1:
		offsets = [Vector3(0.0, 0.0, 0.0)]
	elif count == 2:
		offsets = [Vector3(-size.x * 0.5 - 0.03, 0.0, 0.0), Vector3(size.x * 0.5 + 0.03, 0.0, 0.0)]

	for i in range(count):
		var tent_w = size.x
		var tent_h = size.y
		var tent_d = size.z
		var tent_mesh = _create_tent_prism(tent_w, tent_h, tent_d, tent_color)
		tent_mesh.position = offsets[i]
		tent_mesh.rotation.y = randf_range(-0.15, 0.15)
		tent_mesh.set_meta("tent_size", Vector3(tent_w, tent_h, tent_d))
		tent_root.add_child(tent_mesh)
		# The camp's canvas, pegs, guy ropes, the door flap (stan1/2/3 in the Builder).
		if _models == null:
			_models = BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
		tent_mesh.material_override = _models.tent_cloth(tent_color)
		_models.tent_details(tent_root, tent_w, tent_h, tent_d, offsets[i], tent_mesh.rotation.y, tent_color)

	var collider = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(maxf(tile_size * 0.7, count * size.x + 0.06), tent_height, tile_size * 0.7)
	collider.shape = shape
	collider.position = Vector3(0.0, tent_height * 0.5, 0.0)
	tent_root.add_child(collider)

	_set_structure_condition_internal(tent_root, _default_condition_for_type("tent", level))
	_grid_manager.occupy_footprint(origin, Vector2i(1, 1), tent_root)
	_refresh_tent_tear.call_deferred(tent_root, "%d:%d" % [origin.x, origin.y])
	return true


# ── a tent the mushroom granny tore open (her carnage: mess_rules "slit") ─────

const TENT_TEAR_TEX := "res://assets/textury/mess/carnage_tear.png"
const SMASH_GLASS_TEX := "res://assets/textury/mess/carnage_glass.png"


## The lodging `key` changed: is its tent torn now?
func _on_room_torn_check(key: String, _status: String, _guests: int) -> void:
	if _structures_root == null:
		return
	for child in _structures_root.get_children():
		var o = child.get_meta("grid_origin", null)
		if o is Vector2i and "%d:%d" % [o.x, o.y] == key:
			var t := str(child.get_meta("building_type", ""))
			if t.contains("tent"):
				_refresh_tent_tear(child, key)
			elif t.contains("cabin"):
				_refresh_cabin_smash(child, key)
			return


## Her night left this lodging open to the night (its `kind` of mess in the wall, mess_rules
## CARNAGE_WALL) and nobody has mended it: while the guests she left are still in
## (carnage_pending), then while that task is not done.
func _carnage_open(key: String, kind: String) -> bool:
	var st = INSTANCE.core(self).get_state() if CoreRoot != null else null
	var acc: Dictionary = st.accommodation_states.get(key, {}) if st != null else {}
	var mess: Dictionary = acc.get("mess", {}) if acc.get("mess", {}) is Dictionary else {}
	if bool(mess.get("carnage_pending", false)):
		return true
	if not bool(mess.get("carnage", false)):
		return false
	var room: Dictionary = INSTANCE.guests(self).get_room_state(key)
	for t in room.get("tasks", []):
		if str(t.get("mess", "")) == kind and not (room.get("done", []) as Array).has(t.get("id", "")):
			return true
	return false


## The cabin's back window she smashed, seen from the camp: the shards left in its frame
## (the room's own: interior_prep.smashed_window, cabin_interior), until it is glazed.
func _refresh_cabin_smash(cabin: Node, key: String) -> void:
	if cabin == null or not is_instance_valid(cabin) or not ResourceLoader.exists(SMASH_GLASS_TEX):
		return
	var glass := cabin.get_node_or_null("SmashedGlass") as MeshInstance3D
	if not _carnage_open(key, "smashed"):
		if glass != null:
			glass.queue_free()
		return
	if glass != null:
		return
	var t := str(cabin.get_meta("building_type", "cabin_1"))
	var level := clampi(int(t.right(1)) if t.right(1).is_valid_int() else 1, 1, 3)
	for win in CABIN_LAYOUT.windows(level):
		if str(win["id"]) != "back":
			continue
		var out: Vector3 = win["out"]
		var q := QuadMesh.new()
		q.size = win["size"]
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(SMASH_GLASS_TEX)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.3
		glass = MeshInstance3D.new()
		glass.name = "SmashedGlass"
		glass.mesh = q
		glass.material_override = m
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# On the wall's outer face, facing out of it (the model's own space, cabin_layout).
		glass.transform = Transform3D(Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out),
			(win["centre"] as Vector3) + out * (CABIN_LAYOUT.WALL_T * 0.5 + 0.012))
		cabin.add_child(glass)


## The hole she slit in the back of the tent, seen from the camp, from her night until it is
## sewn up (the room's own hole: interior_prep.tear, tent_interior). Torn while the guests
## she left are still in (carnage_pending), then while its "slit" task is not done.
func _refresh_tent_tear(tent_root: Node, key: String) -> void:
	if tent_root == null or not is_instance_valid(tent_root) or not ResourceLoader.exists(TENT_TEAR_TEX):
		return
	var torn := _carnage_open(key, "slit")
	var tent: MeshInstance3D = null
	for c in tent_root.get_children():
		if c is MeshInstance3D and c.has_meta("tent_size"):
			tent = c
			break
	if tent == null:
		return
	var hole := tent.get_node_or_null("TentTear") as MeshInstance3D
	if not torn:
		if hole != null:
			hole.queue_free()
		return
	if hole != null:
		return
	var size: Vector3 = tent.get_meta("tent_size")
	var tex: Texture2D = load(TENT_TEAR_TEX)
	var aspect := float(tex.get_height()) / float(tex.get_width())
	var w := minf(size.x * 0.55, size.y * 0.95 / aspect)
	var q := QuadMesh.new()
	q.size = Vector2(w, w * aspect)
	var m := ShaderMaterial.new()
	m.shader = preload("res://materials/tent_tear.gdshader")
	m.set_shader_parameter("tear_tex", tex)
	m.set_shader_parameter("texels", float(tex.get_width()))
	# The tent's dark inside through it.
	m.set_shader_parameter("dark", Vector3(0.016, 0.013, 0.011))
	m.set_shader_parameter("wind", 0.45)
	hole = MeshInstance3D.new()
	hole.name = "TentTear"
	hole.mesh = q
	hole.material_override = m
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# On the back gable (-Z), facing out of it, its bottom tip at the ground.
	hole.position = Vector3(0.0, w * aspect * 0.5 - 0.04, -size.z * 0.5 - 0.012)
	hole.rotation.y = PI
	tent.add_child(hole)


func _create_tent_prism(w: float, h: float, d: float, color: Color) -> MeshInstance3D:
	# Triangle prism tent shape using SurfaceTool.
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Vertices of the tent prism.
	var bl = Vector3(-w * 0.5, 0.0, -d * 0.5)
	var br = Vector3(w * 0.5, 0.0, -d * 0.5)
	var fl = Vector3(-w * 0.5, 0.0, d * 0.5)
	var fr = Vector3(w * 0.5, 0.0, d * 0.5)
	var tb = Vector3(0.0, h, -d * 0.5)
	var tf = Vector3(0.0, h, d * 0.5)

	# Left face.
	st.set_normal(Vector3(-h, w * 0.5, 0.0).normalized())
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(bl)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(fl)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(tf)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(bl)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(tf)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(tb)

	# Right face.
	st.set_normal(Vector3(h, w * 0.5, 0.0).normalized())
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(fr)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(br)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(tb)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(fr)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(tb)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(tf)

	# Front face: the canvas round the doorway (the room's front gable, a real opening
	# behind the door flap: building_models.tent_details).
	var dw: Vector2 = BUILDING_MODELS.TENT_DOORWAY
	var a := minf(dw.x * 0.5, w * 0.5 - 0.02)
	var b := minf(dw.y, h - 0.04)
	var hl := Vector3(-a, 0.0, d * 0.5)
	var hr := Vector3(a, 0.0, d * 0.5)
	var ht := Vector3(0.0, b, d * 0.5)
	st.set_normal(Vector3(0.0, 0.0, 1.0))
	for tri in [[fl, hl, tf], [hl, ht, tf], [ht, hr, tf], [hr, fr, tf]]:
		for v in tri:
			st.set_uv(Vector2((v as Vector3).x / w + 0.5, 1.0 - (v as Vector3).y / h))
			st.add_vertex(v)

	# Back face (triangle).
	st.set_normal(Vector3(0.0, 0.0, -1.0))
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(br)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(bl)
	st.set_uv(Vector2(0.5, 0.0))
	st.add_vertex(tb)

	# Bottom face.
	st.set_normal(Vector3(0.0, -1.0, 0.0))
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(bl)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(br)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(fr)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(bl)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(fr)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(fl)

	var mesh_inst = MeshInstance3D.new()
	st.generate_normals()
	mesh_inst.mesh = st.commit()
	# Use StandardMaterial3D — PSX vertex snap distorts small prisms.
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _texture_style != null:
		var tex = _texture_style.pick_texture("fabric", color)
		if tex != null:
			mat.albedo_texture = tex
			# Keep per-level tent tint visible even when textured.
			mat.albedo_color = color.lerp(Color(1.0, 1.0, 1.0, 1.0), 0.20)
	mesh_inst.material_override = mat
	return mesh_inst


func place_cabin_at(origin: Vector2i, level: int = 1) -> bool:
	_ensure_structures_root()
	if _grid_manager == null:
		return false
	var footprint = Vector2i(2, 2)
	if not _grid_manager.can_place_footprint(origin, footprint):
		return false

	var cabin_level = clampi(level, 1, 3)
	var cabin = StaticBody3D.new()
	cabin.name = "CabinLv%d" % cabin_level
	cabin.add_to_group("cabins")
	_tag_structure(cabin, origin, footprint, "cabin_%d" % cabin_level, false)
	_structures_root.add_child(cabin)

	var ts = _grid_manager.tile_size
	var center = _grid_manager.get_footprint_center(origin, footprint)
	cabin.position = center + Vector3(0.0, -0.06, 0.0)

	# The cabin's plan (scripts/cabin_layout.gd): the room inside is this box.
	var plan: Vector2 = CABIN_LAYOUT.size(cabin_level)
	var wall_w: float = plan.x
	var wall_d: float = plan.y
	var wall_h: float = CABIN_LAYOUT.wall_h(cabin_level)
	if _models == null:
		_models = BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
	# Modelled after the Builder's chata1/2/3 (scripts/building_models.gd).
	var cabin_box: Vector3 = _models.cabin(cabin, cabin_level)
	# The room inside looks out of its windows (cabin_interior.gd): where they are.
	cabin.set_meta("wall_size", Vector3(wall_w, wall_h, wall_d))

	# Collider.
	var collider = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(wall_w, cabin_box.y, wall_d)
	collider.shape = shape
	collider.position = Vector3(0.0, cabin_box.y * 0.5, 0.0)
	cabin.add_child(collider)

	_set_structure_condition_internal(cabin, _default_condition_for_type("cabin"))
	_grid_manager.occupy_footprint(origin, footprint, cabin)
	_refresh_cabin_smash.call_deferred(cabin, "%d:%d" % [origin.x, origin.y])
	return true


## `permanent`: the starter path (world_generator.gd), laid on the reserved entrance
## tiles; the bulldozer leaves it alone (builder_authority.gd).
func place_path_at(origin: Vector2i, permanent := false) -> bool:
	_ensure_structures_root()
	if _grid_manager == null:
		return false
	if not _grid_manager.can_place_footprint(origin, Vector2i(1, 1), permanent):
		return false

	var path_node = StaticBody3D.new()
	path_node.name = "StarterPath" if permanent else "Path"
	path_node.add_to_group("paths")
	_tag_structure(path_node, origin, Vector2i(1, 1), "path", permanent)
	if permanent:
		path_node.set_meta("permanent", true)
	_structures_root.add_child(path_node)

	var ts = _grid_manager.tile_size
	var center = _grid_manager.grid_to_world(origin)
	path_node.position = center

	var mesh = MeshInstance3D.new()
	mesh.name = "PathMesh"
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane = PlaneMesh.new()
	plane.size = Vector2(ts * PATH_MESH_TILE_COVERAGE, ts * PATH_MESH_TILE_COVERAGE)
	mesh.mesh = plane
	mesh.position = Vector3(0.0, PATH_MESH_Y_OFFSET, 0.0)
	mesh.material_override = _make_path_surface_material(PATH_TILES.texture(0))
	path_node.add_child(mesh)

	# No collider needed for flat path — walkable.
	_set_structure_condition_internal(path_node, _default_condition_for_type("path"))
	_grid_manager.occupy_footprint(origin, Vector2i(1, 1), path_node, _grid_manager.TILE_BUILDING, permanent)
	_refresh_path_neighbors(origin)
	return true


## A bench standing on a path tile (playtest 1. 11.: "benches on the path like the lamps,
## at its edge but still on it, by the turn"): the path stays, the bench at the edge its
## turn picks (LampSpot.bench_edge, the Builder's map draws it at the same spot), its back
## to it, facing over the path; a structure of its own on the path's tile ("bench", meta
## on_path, the path's "bench_node"), so the guests sit on it like any bench.
func place_bench_on_path_at(origin: Vector2i, turn: int) -> bool:
	_ensure_structures_root()
	var path_root := _get_path_root_at(origin)
	if path_root == null or path_root.has_meta("lamp_node") or path_root.has_meta("bench_node"):
		return false
	var bench := StaticBody3D.new()
	bench.name = "PathBench"
	bench.add_to_group("attractions")
	_tag_structure(bench, origin, Vector2i(1, 1), "bench", false)
	bench.set_meta("on_path", true)
	bench.set_meta("build_rotation", turn)
	_structures_root.add_child(bench)
	var ts = _grid_manager.tile_size
	var off: Vector2 = LAMP_SPOT.bench_offset(origin, turn, Callable(self, "_is_path_at"))
	bench.position = _grid_manager.grid_to_world(origin) + Vector3(off.x * ts, -0.05, off.y * ts)
	bench.rotation.y = LAMP_SPOT.yaw(off)
	if _models == null:
		_models = BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
	var info: Dictionary = _models.build("bench", bench, ts, Vector2i(1, 1))
	var msize: Vector3 = info["size"]
	bench.set_meta("interaction_target_local", info.get("target", Vector3(0.0, 1.0, msize.z * 0.5)))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(msize.x, maxf(0.3, msize.y), msize.z)
	col.shape = shape
	col.position = Vector3(0.0, shape.size.y * 0.5, 0.0)
	bench.add_child(col)
	_set_structure_condition_internal(bench, _default_condition_for_type("attraction"))
	path_root.set_meta("bench_node", bench)
	return true


func place_lamp_post_at(origin: Vector2i) -> bool:
	_ensure_structures_root()
	if _grid_manager == null:
		return false
	# On a path tile the lamp goes to the edge of the path; the path stays.
	var path_root: Node3D = null
	if not _grid_manager.can_place_footprint(origin, Vector2i(1, 1)):
		path_root = _get_path_root_at(origin)
		if path_root == null or path_root.has_meta("lamp_node"):
			return false

	var lamp = StaticBody3D.new()
	lamp.name = "LampPost"
	lamp.add_to_group("utilities")
	lamp.add_to_group("lamp_posts")
	_tag_structure(lamp, origin, Vector2i(1, 1), "lamp_post", false)
	_structures_root.add_child(lamp)

	var ts = _grid_manager.tile_size
	lamp.position = _grid_manager.grid_to_world(origin) + Vector3(0.0, -0.05, 0.0)
	if path_root != null:
		# Beside the path, or in a corner of a crossing; the head leans over it (LampSpot,
		# the Builder's map draws it at the same spot).
		var off: Vector2 = LAMP_SPOT.offset(origin, Callable(self, "_is_path_at"))
		lamp.position += Vector3(off.x, 0.0, off.y) * ts
		lamp.rotation.y = LAMP_SPOT.yaw(off)
		lamp.set_meta("on_path", true)
		lamp.set_meta("lamp_offset", off)
		path_root.set_meta("lamp_node", lamp)

	var base_size = Vector3(0.42, 0.22, 0.42)
	var models = _models if _models != null else BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
	_models = models
	var concrete: Material = models._camp_or("concrete.png", Color(0.62, 0.62, 0.58), "stone")
	# (Tinted down to half it read as a black bar on its shaded sides.)
	var wood: Material = models._camp("planks_dark.png", Color(1.25, 1.08, 0.92), Vector3(0.6, 2.0, 1.0))
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color(0.2, 0.36, 0.26)
	enamel.roughness = 0.4
	enamel.metallic = 0.2
	enamel.set_meta("base_albedo_color", enamel.albedo_color)
	var iron: Material = models._metal()
	var base_mesh = models._box(lamp, "LampFoot", base_size, Vector3(0.0, base_size.y * 0.5, 0.0), concrete)
	base_mesh.name = "LampFoot"
	var pole_height = 3.3
	models._box(lamp, "LampPole", Vector3(0.14, pole_height, 0.14), Vector3(0.0, base_size.y + pole_height * 0.5, 0.0), wood)
	models._box(lamp, "LampCable", Vector3(0.025, pole_height - 0.4, 0.025), Vector3(0.0, base_size.y + pole_height * 0.5, -0.08), models._flat(Color(0.1, 0.1, 0.1)))
	models._box(lamp, "LampFuse", Vector3(0.18, 0.24, 0.1), Vector3(0.0, 1.25, -0.12), models._flat(Color(0.5, 0.52, 0.5)))
	# The bracket: an arm out over the path and a brace under it.
	var top_y: float = base_size.y + pole_height
	var arm_len := 0.9
	var arm: MeshInstance3D = models._box(lamp, "LampArm", Vector3(0.06, 0.06, arm_len), Vector3(0.0, top_y - 0.12, arm_len * 0.5 - 0.05), iron)
	arm.name = "LampArm"
	var brace: MeshInstance3D = models._box(lamp, "LampBrace", Vector3(0.04, 0.04, 0.62), Vector3(0.0, top_y - 0.38, 0.26), iron)
	# From the pole up to the arm (it used to run down and out past the arm's end).
	brace.rotation.x = -0.62
	var lamp_head_anchor = Vector3(0.0, top_y - 0.12, arm_len - 0.08)
	var bulb_pos = lamp_head_anchor + Vector3(0.0, -0.27, 0.0)
	var beam_height = maxf(2.9, ts * 0.86)
	var beam_width = maxf(1.3, ts * 0.40)
	var cone_ground_y = maxf(base_size.y + 0.12, bulb_pos.y - beam_height * 0.88)
	var cone_ground_local = Vector3(bulb_pos.x, cone_ground_y, bulb_pos.z)
	var head := _lamp_head(lamp, lamp_head_anchor, cone_ground_local, Vector3(bulb_pos.x, cone_ground_y + 0.16, bulb_pos.z),
		{"beam_size": Vector2(beam_width, beam_height), "spot_range": maxf(12.0, ts * 2.8), "fill_range": maxf(6.0, ts * 1.5), "enamel": enamel})
	var lamp_spot: SpotLight3D = head["spot"]
	var lamp_fill: OmniLight3D = head["fill"]
	var beam_mesh: MeshInstance3D = head["beam"]
	var dust: GPUParticles3D = head["dust"]
	var bulb_std: StandardMaterial3D = head["bulb"]
	var enamel_in: StandardMaterial3D = head["glow"]

	var collider = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(maxf(0.44, ts * 0.18), pole_height + 0.40, maxf(0.62, ts * 0.26))
	collider.shape = shape
	collider.position = Vector3(0.0, shape.size.y * 0.5, 0.0)
	lamp.add_child(collider)

	_set_structure_condition_internal(lamp, _default_condition_for_type("utility"))
	if path_root == null:
		_grid_manager.occupy_footprint(origin, Vector2i(1, 1), lamp)
	else:
		# Walk-through: no collider in the middle of the path's neighbours' way.
		collider.position.x = 0.0
	_register_lamp_runtime(lamp, lamp_spot, lamp_fill, beam_mesh, dust, bulb_std, enamel_in)
	return true


## A sponsor's billboard lit at night (Richard 1. 12.: „v noci ať má husté slabé nažloutlé
## osvětlení, lítaj tam mouchy“): two lamps on iron arms over the board's top edge, out in front
## of it, leaning back at the poster; a weak yellow light, a thick cone hanging in front of the
## poster and much dust in it, insects round them (sky_life's moths: the "lamp_posts" group, more
## and wider round these: "moths", "moth_spread"). On and off with the camp's lamps, flickering
## as theirs (_register_lamp_runtime, each head its own).
const BILLBOARD_LIGHT := Color(1.0, 0.78, 0.4)


func _billboard_lights(structure: Node3D) -> void:
	if _models == null:
		_models = BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
	var bw := minf(BUILDING_MODELS.BILLBOARD_BOARD.x, _grid_manager.tile_size * 2.0 - 1.2)
	var foot: float = BUILDING_MODELS.BILLBOARD_FOOT
	var top: float = foot + BUILDING_MODELS.BILLBOARD_BOARD.y
	var iron: Material = _models._metal()
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color(0.3, 0.31, 0.3)
	shade.roughness = 0.5
	shade.metallic = 0.3
	shade.set_meta("base_albedo_color", shade.albedo_color)
	for x: float in [-bw * 0.27, bw * 0.27]:
		var head := Node3D.new()
		head.name = "BillboardLamp"
		head.add_to_group("lamp_posts")
		head.set_meta("moths", 12)
		head.set_meta("moth_spread", 1.7)
		structure.add_child(head)
		head.position = Vector3(x, 0.0, 0.0)
		# The arm: up off the board's top edge and out over the poster.
		_models._box(head, "LampArmFoot", Vector3(0.05, 0.32, 0.05), Vector3(0.0, top + 0.04, 0.1), iron)
		_models._box(head, "LampArm", Vector3(0.05, 0.05, 1.1), Vector3(0.0, top + 0.18, 0.62), iron)
		var anchor := Vector3(0.0, top + 0.18, 1.15)
		var aim := Vector3(0.0, foot + BUILDING_MODELS.BILLBOARD_BOARD.y * 0.45, 0.15)
		var lights := _lamp_head(head, anchor, aim, Vector3(0.0, top - 1.2, 0.8), {
			"enamel": shade, "spot_color": BILLBOARD_LIGHT, "spot_energy": 1.6, "spot_range": 7.0, "spot_angle": 62.0,
			"fill_color": BILLBOARD_LIGHT, "fill_energy": 0.55, "fill_range": 4.5,
			"beam_size": Vector2(2.4, 3.4), "beam_alpha": 0.8, "beam_tint": Color(1.0, 0.86, 0.5), "dust": 26, "dust_radius": 0.5})
		_register_lamp_runtime(head, lights["spot"], lights["fill"], lights["beam"], lights["dust"], lights["bulb"], lights["glow"])


## A lamp's head under its bracket at `anchor` (a lamp post's, a sponsor's billboard's): the
## enamel shade, its white inside, the bulb, the spotlight aimed at `aim` (local), the fill light
## at `fill_at`, the cone of light hanging under the bulb (Grok `lamp_beam`) and the dust in it.
## `o` is what differs from a lamp post's: enamel (the shade's material), spot_color, spot_energy,
## spot_range, spot_angle, fill_color, fill_energy, fill_range, beam_size, beam_alpha, dust
## (how many motes), dust_radius. For _register_lamp_runtime: {spot, fill, beam, dust, bulb, glow}.
func _lamp_head(lamp: Node3D, lamp_head_anchor: Vector3, aim: Vector3, fill_at: Vector3, o := {}) -> Dictionary:
	var enamel: Material = o.get("enamel", null)
	if enamel == null:
		var en := StandardMaterial3D.new()
		en.albedo_color = Color(0.2, 0.36, 0.26)
		en.roughness = 0.4
		en.metallic = 0.2
		en.set_meta("base_albedo_color", en.albedo_color)
		enamel = en
	var enamel_in := StandardMaterial3D.new()
	enamel_in.albedo_color = Color(0.96, 0.95, 0.9)
	enamel_in.emission_enabled = true
	enamel_in.emission = o.get("fill_color", Color(1.0, 0.9, 0.62))
	enamel_in.emission_energy_multiplier = 0.25
	enamel_in.set_meta("base_albedo_color", enamel_in.albedo_color)
	var shade := MeshInstance3D.new()
	shade.name = "LampShade"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.06
	cone.bottom_radius = 0.34
	cone.height = 0.2
	cone.radial_segments = 10
	shade.mesh = cone
	shade.material_override = enamel
	shade.position = lamp_head_anchor + Vector3(0.0, -0.1, 0.0)
	lamp.add_child(shade)
	var shade_in := MeshInstance3D.new()
	var cone_in := CylinderMesh.new()
	cone_in.top_radius = 0.05
	cone_in.bottom_radius = 0.31
	cone_in.height = 0.004
	cone_in.radial_segments = 10
	shade_in.mesh = cone_in
	shade_in.material_override = enamel_in
	shade_in.set_meta("retro_skip", true)
	# Just under the shade's bottom, not in it (the two faces fought: flicker at the top).
	shade_in.position = lamp_head_anchor + Vector3(0.0, -0.208, 0.0)
	lamp.add_child(shade_in)
	var hood_pos = lamp_head_anchor + Vector3(0.0, 0.05, 0.0)

	var bulb_mesh = MeshInstance3D.new()
	var bulb_box = BoxMesh.new()
	bulb_box.size = Vector3(0.11, 0.14, 0.11)
	bulb_mesh.mesh = bulb_box
	var bulb_pos = lamp_head_anchor + Vector3(0.0, -0.27, 0.0)
	bulb_mesh.position = bulb_pos
	var bulb_light_color: Color = o.get("spot_color", Color(1.0, 0.90, 0.56))
	var bulb_material = _make_psx_material(Color(1.0, 0.94, 0.78, 0.52), 0.004, 20.0, 6.0, 0.0, "building_window", 0.20)
	var bulb_std = bulb_material as StandardMaterial3D
	if bulb_std != null:
		bulb_std.emission_enabled = true
		bulb_std.emission = bulb_light_color
		bulb_std.emission_energy_multiplier = 0.0
		bulb_std.albedo_color = Color(1.0, 0.94, 0.78)
	bulb_mesh.material_override = bulb_material
	# The bulb and the shade's white inside are the light itself (lit with the lamp, at full
	# brightness, by _apply_lamp_entry_base_state): their own materials, not shaded by
	# distance like the rest (scripts/retro_materials.gd), changed at once when it flickers.
	bulb_mesh.set_meta("retro_skip", true)
	lamp.add_child(bulb_mesh)
	var beam_size: Vector2 = o.get("beam_size", Vector2(1.3, 2.9))
	var beam_width := beam_size.x
	var beam_height := beam_size.y

	var lamp_spot = SpotLight3D.new()
	lamp_spot.name = "LampSpot"
	lamp_spot.position = bulb_pos + Vector3(0.0, -0.05, 0.0)
	lamp_spot.light_color = o.get("spot_color", Color(1.0, 0.92, 0.66))
	lamp_spot.light_energy = float(o.get("spot_energy", 5.2))
	lamp_spot.spot_range = float(o.get("spot_range", 12.0))
	lamp_spot.spot_angle = float(o.get("spot_angle", 56.0))
	lamp_spot.spot_attenuation = 0.6
	lamp_spot.shadow_enabled = false
	lamp.add_child(lamp_spot)
	lamp_spot.look_at(lamp.to_global(aim), Vector3.FORWARD)

	var lamp_fill = OmniLight3D.new()
	lamp_fill.name = "LampFill"
	lamp_fill.position = fill_at
	lamp_fill.light_color = o.get("fill_color", Color(1.0, 0.90, 0.62))
	lamp_fill.light_energy = float(o.get("fill_energy", 1.2))
	lamp_fill.omni_range = float(o.get("fill_range", 6.0))
	lamp_fill.omni_attenuation = 2.1
	lamp_fill.shadow_enabled = false
	lamp.add_child(lamp_fill)

	var beam_mesh = MeshInstance3D.new()
	beam_mesh.name = "LampBeam"
	beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beam_geo = QuadMesh.new()
	beam_geo.size = Vector2(beam_width, beam_height)
	beam_mesh.mesh = beam_geo
	beam_mesh.position = bulb_pos + Vector3(0.0, -beam_height * 0.52, 0.0)
	var beam_mat = StandardMaterial3D.new()
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# (Smooth in the picture: the screen's own pass gives it its dither.)
	beam_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	beam_mat.albedo_texture = _get_lamp_beam_texture()
	# Light adds to what is behind it: laid over it, through the distance shading, the cone
	# was a grey column (inventory 20. 10.). Its alpha is how much it adds.
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var beam_tint: Color = o.get("beam_tint", Color(1.0, 1.0, 1.0))
	beam_mat.albedo_color = Color(beam_tint.r, beam_tint.g, beam_tint.b, float(o.get("beam_alpha", 0.5)))
	beam_mat.set_meta("beam_base_alpha", beam_mat.albedo_color.a)
	# Only near: from across the camp every lamp stood on a tan pyramid. (Min over max: the
	# material's fade the other way round, gone by the far end.)
	beam_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	beam_mat.distance_fade_max_distance = 9.0
	beam_mat.distance_fade_min_distance = 34.0
	beam_mesh.material_override = beam_mat
	beam_mesh.set_meta("retro_skip", true)
	beam_mesh.visible = beam_mat.albedo_texture != null
	lamp.add_child(beam_mesh)

	var dust = GPUParticles3D.new()
	dust.name = "LampDust"
	dust.amount = int(o.get("dust", 9))
	dust.lifetime = 3.4
	dust.one_shot = false
	dust.explosiveness = 0.0
	dust.randomness = 0.24
	dust.preprocess = 2.6
	dust.local_coords = true
	var dr := float(o.get("dust_radius", 0.05))
	dust.visibility_aabb = AABB(Vector3(-0.24 - dr, -0.42 - dr, -0.24 - dr), Vector3(0.48 + dr * 2.0, 0.68 + dr * 2.0, 0.48 + dr * 2.0))
	dust.position = hood_pos + Vector3(0.0, -0.16, 0.0)
	var dust_process = ParticleProcessMaterial.new()
	dust_process.direction = Vector3(0.0, -1.0, 0.0)
	dust_process.spread = 8.0
	dust_process.initial_velocity_min = 0.004
	dust_process.initial_velocity_max = 0.018
	dust_process.gravity = Vector3(0.0, 0.02, 0.0)
	dust_process.linear_accel_min = -0.01
	dust_process.linear_accel_max = 0.01
	dust_process.damping_min = 0.10
	dust_process.damping_max = 0.20
	dust_process.scale_min = 0.006
	dust_process.scale_max = 0.014
	dust_process.color = Color(0.98, 0.88, 0.64, 0.11)
	dust_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	dust_process.emission_sphere_radius = dr
	dust.process_material = dust_process
	var dust_quad = QuadMesh.new()
	dust_quad.size = Vector2(0.011, 0.011)
	dust.draw_pass_1 = dust_quad
	var dust_material = StandardMaterial3D.new()
	dust_material.albedo_color = Color(0.98, 0.88, 0.64, 0.08)
	dust_material.emission_enabled = true
	dust_material.emission = Color(1.0, 0.86, 0.56)
	dust_material.emission_energy_multiplier = 0.10
	dust_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	dust_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	dust_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dust.material_override = dust_material
	lamp.add_child(dust)
	return {"spot": lamp_spot, "fill": lamp_fill, "beam": beam_mesh, "dust": dust, "bulb": bulb_std, "glow": enamel_in}


## The lamp's cone of light: Grok `spr_lamp_beam` (warm bands of light in steps, dust and
## a moth in it); it was a smooth gradient drawn in code.
const LAMP_BEAM_TEX := "res://assets/textury/camp/lamp_beam.png"


func _get_lamp_beam_texture() -> Texture2D:
	if _lamp_beam_texture == null and ResourceLoader.exists(LAMP_BEAM_TEX):
		_lamp_beam_texture = load(LAMP_BEAM_TEX)
	return _lamp_beam_texture


## The quarter turns of the building place_building_at is placing (its oblong footprint
## turned for the grid; the model is built along its own and the structure turned).
var _turn := 0


func _place_caravan_at(origin: Vector2i, level: int = 1) -> bool:
	_ensure_structures_root()
	if _grid_manager == null:
		return false
	var footprint := GridModel.turned(Vector2i(2, 1), _turn)
	if not _grid_manager.can_place_footprint(origin, footprint):
		return false
	var lv := clampi(level, 1, 3)

	var caravan = StaticBody3D.new()
	caravan.name = "CaravanLv%d" % lv
	caravan.add_to_group("housing")
	_tag_structure(caravan, origin, footprint, "caravan_%d" % lv, false)
	_structures_root.add_child(caravan)
	caravan.position = _grid_manager.get_footprint_center(origin, footprint) + Vector3(0.0, -0.05, 0.0)

	var ts = _grid_manager.tile_size
	if _models == null:
		_models = BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
	# Modelled after the Builder's caravan (scripts/building_models.gd).
	var body_size: Vector3 = _models.caravan(caravan, ts * 2.0, ts, lv)
	caravan.set_meta("interaction_target_local", Vector3(-body_size.x * 0.2, 1.1, body_size.z * 0.5))

	var collider = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(body_size.x, body_size.y, body_size.z)
	collider.shape = shape
	collider.position = Vector3(0.0, body_size.y * 0.5, 0.0)
	caravan.add_child(collider)

	_set_structure_condition_internal(caravan, _default_condition_for_type("caravan"))
	_grid_manager.occupy_footprint(origin, footprint, caravan)
	return true


## The poster of the sponsor whose billboard stands (or is about to) at `origin`: its deal's, or
## the oldest deal still without a board (sponsor_rules.of_board; the ledger gives it that one).
func _billboard_poster(origin: Vector2i) -> String:
	var st = INSTANCE.core(self).get_state()
	var books := SPONSOR.books(st.offers if st != null and st.offers is Dictionary else {})
	var s := SPONSOR.sponsor(SPONSOR.of_board(books, "%d:%d" % [origin.x, origin.y]))
	return str(s[2]) if not s.is_empty() else str(SPONSOR.SPONSORS[0][2])


func _place_placeholder_at(origin: Vector2i, building_type: String, footprint: Vector2i, base_color: Color, accent_color: Color, group_name: String, structure_height: float) -> bool:
	_ensure_structures_root()
	if _grid_manager == null:
		return false
	# The tiles it takes, turned; `footprint` stays the model's own.
	var cells := GridModel.turned(footprint, _turn)
	if not _grid_manager.can_place_footprint(origin, cells):
		return false

	var structure = StaticBody3D.new()
	structure.name = "Placeholder_%s" % building_type
	structure.add_to_group(group_name)
	_tag_structure(structure, origin, cells, building_type, false)
	_structures_root.add_child(structure)
	structure.position = _grid_manager.get_footprint_center(origin, cells) + Vector3(0.0, -0.05, 0.0)

	# A sponsor's billboard: its sponsor's poster on it (core/systems/sponsor_rules.gd).
	if building_type == SPONSOR.TYPE:
		structure.set_meta("poster", _billboard_poster(origin))
	# Modelled after the Builder's pixel art (scripts/building_models.gd).
	if BUILDING_MODELS.has_model(building_type):
		if _models == null:
			_models = BUILDING_MODELS.new(Callable(self, "_make_psx_material"))
		var info: Dictionary = _models.build(building_type, structure, _grid_manager.tile_size, footprint)
		var msize: Vector3 = info["size"]
		structure.set_meta("interaction_target_local", info.get("target", Vector3(0.0, 1.0, msize.z * 0.5)))
		var mcol := CollisionShape3D.new()
		var mshape := BoxShape3D.new()
		mshape.size = Vector3(msize.x, maxf(0.3, msize.y), msize.z)
		mcol.shape = mshape
		mcol.position = Vector3(0.0, mshape.size.y * 0.5, 0.0)
		structure.add_child(mcol)
		if building_type == SPONSOR.TYPE:
			_billboard_lights(structure)
		var mcondition := "attraction"
		if group_name == "utilities":
			mcondition = "utility"
		elif group_name == "services":
			mcondition = "service"
		_set_structure_condition_internal(structure, _default_condition_for_type(mcondition))
		_grid_manager.occupy_footprint(origin, cells, structure)
		return true

	var ts = _grid_manager.tile_size
	var body_size = Vector3(ts * footprint.x * 0.86, structure_height, ts * footprint.y * 0.86)
	if building_type == "toilet_block":
		body_size = Vector3(ts * footprint.x * 0.66, structure_height, ts * footprint.y * 0.92)
	elif building_type == "shower_block":
		body_size = Vector3(ts * footprint.x * 0.92, structure_height, ts * footprint.y * 0.66)
	elif building_type == "power_generator":
		var cube_edge = maxf(body_size.x, body_size.z)
		body_size = Vector3(cube_edge, cube_edge, cube_edge)
	structure.set_meta(
		"interaction_target_local",
		Vector3(0.0, min(1.18, body_size.y * 0.62), body_size.z * 0.52)
	)
	var body_mesh = MeshInstance3D.new()
	var body_box = BoxMesh.new()
	body_box.size = body_size
	body_mesh.mesh = body_box
	body_mesh.position = Vector3(0.0, body_size.y * 0.5, 0.0)
	var body_category := "metal"
	if group_name == "utilities":
		body_category = "utility_exterior_wall"
	elif group_name == "services":
		match building_type:
			"restaurant":
				body_category = "service_block_exterior_wall"
			"pub":
				body_category = "cabin_lv1_exterior_wood"
			"toilet_block", "shower_block":
				body_category = "service_block_exterior_wall"
			_:
				body_category = "brick"
	elif group_name == "attractions":
		body_category = "stone"
	body_mesh.material_override = _make_psx_material(base_color, 0.010, 24.0, 6.0, 0.10, body_category)
	structure.add_child(body_mesh)
	if building_type == "toilet_block" or building_type == "shower_block":
		_add_service_block_side_patterns(structure, building_type, body_size)
	elif building_type == "power_generator":
		_add_power_generator_side_back_panels(structure, body_size)

	var roof_size = Vector3(body_size.x * 0.98, max(0.05, body_size.y * 0.12), body_size.z * 0.98)
	if building_type == "sewer":
		roof_size = Vector3(body_size.x * 0.92, max(0.04, body_size.y * 0.10), body_size.z * 0.92)
	var roof_mesh = MeshInstance3D.new()
	var roof_box = BoxMesh.new()
	roof_box.size = roof_size
	roof_mesh.mesh = roof_box
	var roof_vertical_factor := 0.35
	if building_type == "sewer":
		roof_vertical_factor = 0.18
	elif building_type == "pub":
		roof_vertical_factor = 0.02
	elif building_type == "toilet_block" or building_type == "shower_block":
		roof_vertical_factor = 0.22
	roof_mesh.position = Vector3(0.0, body_size.y + roof_size.y * roof_vertical_factor, 0.0)
	var roof_category = "roof" if group_name != "utilities" else "metal"
	if building_type == "toilet_block" or building_type == "shower_block":
		roof_category = "service_block_exterior_roof"
	elif building_type == "pub":
		roof_category = "cabin_lv1_exterior_wood"
	if building_type == "toilet_block" or building_type == "shower_block":
		# Roof slopes down away from the entrance (door is on +Z/front side).
		roof_mesh.rotation = Vector3(deg_to_rad(-11.0), 0.0, 0.0)
	var roof_mat = _make_psx_material(accent_color, 0.008, 24.0, 6.0, 0.06, roof_category)
	var roof_std = roof_mat as StandardMaterial3D
	if roof_std != null:
		roof_std.uv1_scale = Vector3(2.0, 1.0, 1.0) # Larger tiles for roof plates
	roof_mesh.material_override = roof_mat
	roof_mesh.material_override = roof_mat
	structure.add_child(roof_mesh)

	if building_type == "toilet_block" or building_type == "shower_block":
		_add_service_roof_wedges(structure, body_size, roof_size, roof_mesh.position.y, roof_mesh.rotation.x, "service_block_exterior_wall")
	if building_type == "sewer":
		var roof_patch = MeshInstance3D.new()
		var roof_patch_box = BoxMesh.new()
		roof_patch_box.size = Vector3(body_size.x * 0.34, max(0.03, roof_size.y * 0.62), body_size.z * 0.34)
		roof_patch.mesh = roof_patch_box
		roof_patch.position = Vector3(
			0.0,
			roof_mesh.position.y + (roof_size.y * 0.5) + (roof_patch_box.size.y * 0.5) - 0.006,
			0.0
		)
		roof_patch.material_override = _make_psx_material(
			Color(0.62, 0.64, 0.58),
			0.006,
			24.0,
			6.0,
			0.04,
			"service_sewer_roof_patch"
		)
		structure.add_child(roof_patch)

	if building_type != "bonfire" and building_type != "sports_field" and building_type != "lake_slide":
		var door_mesh = MeshInstance3D.new()
		var door_box = BoxMesh.new()
		door_box.size = Vector3(min(0.78, body_size.x * 0.42), min(1.86, body_size.y * 0.82), 0.05)
		door_mesh.mesh = door_box
		door_mesh.position = Vector3(0.0, door_box.size.y * 0.5, body_size.z * 0.5 + 0.03)
		door_mesh.material_override = _make_psx_material(Color(0.46, 0.30, 0.22), 0.006, 28.0, 6.0, 0.06, "building_door")
		structure.add_child(door_mesh)

	if building_type == "bonfire":
		var flame = MeshInstance3D.new()
		var flame_box = BoxMesh.new()
		flame_box.size = Vector3(0.26, 0.32, 0.26)
		flame.mesh = flame_box
		flame.position = Vector3(0.0, body_size.y + 0.22, 0.0)
		flame.material_override = _make_psx_material(Color(0.98, 0.44, 0.16), 0.014, 20.0, 6.0, 0.0, "decor")
		structure.add_child(flame)
	elif building_type == "sports_field":
		var stripe_a = MeshInstance3D.new()
		var stripe_b = MeshInstance3D.new()
		var stripe_box = BoxMesh.new()
		stripe_box.size = Vector3(body_size.x * 0.92, 0.03, 0.08)
		stripe_a.mesh = stripe_box
		stripe_b.mesh = stripe_box
		stripe_a.position = Vector3(0.0, body_size.y + 0.04, -body_size.z * 0.22)
		stripe_b.position = Vector3(0.0, body_size.y + 0.04, body_size.z * 0.22)
		var stripe_mat = _make_psx_material(Color(0.92, 0.94, 0.88), 0.006, 24.0, 6.0, 0.0, "decor_paper")
		stripe_a.material_override = stripe_mat
		stripe_b.material_override = stripe_mat
		structure.add_child(stripe_a)
		structure.add_child(stripe_b)
	elif building_type == "lake_slide":
		var slide = MeshInstance3D.new()
		var slide_box = BoxMesh.new()
		slide_box.size = Vector3(body_size.x * 0.25, body_size.y * 0.9, body_size.z * 0.75)
		slide.mesh = slide_box
		slide.position = Vector3(body_size.x * 0.18, body_size.y + slide_box.size.y * 0.25, 0.0)
		slide.material_override = _make_psx_material(Color(0.92, 0.62, 0.26), 0.009, 24.0, 6.0, 0.04, "decor_metal")
		structure.add_child(slide)

	if building_type != "bonfire" and building_type != "sewer" and building_type != "toilet_block" and building_type != "shower_block":
		_spawn_building_windows(structure, body_size, building_type)

	var collider = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(body_size.x, max(0.5, body_size.y + roof_size.y), body_size.z)
	collider.shape = shape
	collider.position = Vector3(0.0, shape.size.y * 0.5, 0.0)
	structure.add_child(collider)

	var condition_type = "placeholder"
	if group_name == "utilities":
		condition_type = "utility"
	elif group_name == "services":
		condition_type = "service"
	elif group_name == "attractions":
		condition_type = "attraction"
	_set_structure_condition_internal(structure, _default_condition_for_type(condition_type))
	_grid_manager.occupy_footprint(origin, cells, structure)
	return true


func _add_service_block_side_patterns(structure: Node3D, building_type: String, body_size: Vector3) -> void:
	if structure == null:
		return
	var panel_thickness: float = 0.03
	var panel_height: float = maxf(0.8, body_size.y * 0.92)
	var panel_y: float = panel_height * 0.5
	var front_back_width: float = maxf(0.34, body_size.x * 0.92)
	var left_right_depth: float = maxf(0.34, body_size.z * 0.92)
	var front_category := "service_block_ext_427"
	var right_category := "service_block_ext_428"
	var back_category := "service_block_ext_429"
	var left_category := "service_block_ext_430"
	if building_type == "shower_block":
		front_category = "service_block_ext_430"
		right_category = "service_block_ext_427"
		back_category = "service_block_ext_428"
		left_category = "service_block_ext_429"
	_add_service_pattern_panel(
		structure,
		"PatternFront",
		Vector3(front_back_width, panel_height, panel_thickness),
		Vector3(0.0, panel_y, body_size.z * 0.5 + panel_thickness * 0.25),
		front_category
	)
	_add_service_pattern_panel(
		structure,
		"PatternBack",
		Vector3(front_back_width, panel_height, panel_thickness),
		Vector3(0.0, panel_y, -body_size.z * 0.5 - panel_thickness * 0.25),
		back_category
	)
	_add_service_pattern_panel(
		structure,
		"PatternRight",
		Vector3(panel_thickness, panel_height, left_right_depth),
		Vector3(body_size.x * 0.5 + panel_thickness * 0.25, panel_y, 0.0),
		right_category
	)
	_add_service_pattern_panel(
		structure,
		"PatternLeft",
		Vector3(panel_thickness, panel_height, left_right_depth),
		Vector3(-body_size.x * 0.5 - panel_thickness * 0.25, panel_y, 0.0),
		left_category
	)


func _add_power_generator_side_back_panels(structure: Node3D, body_size: Vector3) -> void:
	if structure == null:
		return
	var panel_thickness: float = 0.03
	var panel_height: float = maxf(0.8, body_size.y * 0.92)
	var panel_y: float = panel_height * 0.5
	var back_width: float = maxf(0.34, body_size.x * 0.92)
	var side_depth: float = maxf(0.34, body_size.z * 0.92)
	_add_service_pattern_panel(
		structure,
		"PowerSideLeft610",
		Vector3(panel_thickness, panel_height, side_depth),
		Vector3(-body_size.x * 0.5 - panel_thickness * 0.25, panel_y, 0.0),
		"utility_power_side_610"
	)
	_add_service_pattern_panel(
		structure,
		"PowerSideRight610",
		Vector3(panel_thickness, panel_height, side_depth),
		Vector3(body_size.x * 0.5 + panel_thickness * 0.25, panel_y, 0.0),
		"utility_power_side_610"
	)
	_add_service_pattern_panel(
		structure,
		"PowerBack609",
		Vector3(back_width, panel_height, panel_thickness),
		Vector3(0.0, panel_y, -body_size.z * 0.5 - panel_thickness * 0.25),
		"utility_power_back_609"
	)


func _add_service_pattern_panel(
	structure: Node3D,
	panel_name: String,
	panel_size: Vector3,
	panel_position: Vector3,
	panel_category: String
) -> void:
	if structure == null:
		return
	var panel_mesh := MeshInstance3D.new()
	panel_mesh.name = panel_name
	var box := BoxMesh.new()
	box.size = panel_size
	panel_mesh.mesh = box
	panel_mesh.position = panel_position
	panel_mesh.material_override = _make_psx_material(
		Color(1.0, 1.0, 1.0, 1.0),
		0.006,
		24.0,
		6.0,
		0.02,
		panel_category,
		1.0
	)
	structure.add_child(panel_mesh)


func _register_lamp_runtime(lamp_root: Node3D, spot: SpotLight3D, fill: OmniLight3D, beam: MeshInstance3D, dust: GPUParticles3D, bulb: StandardMaterial3D = null, glow: StandardMaterial3D = null) -> void:
	if lamp_root == null:
		return
	var lamp_id = int(lamp_root.get_instance_id())
	var entry: Dictionary = {
		"root": lamp_root,
		"spot": spot,
		"fill": fill,
		"beam": beam,
		"dust": dust,
		"bulb": bulb,
		"glow": glow,
		"base_spot_energy": spot.light_energy if spot != null else 1.0,
		"base_fill_energy": fill.light_energy if fill != null else 0.0,
		"flicker_remaining": 0.0,
		"flicker_phase": _lamp_rng.randf_range(0.0, TAU),
	}
	_update_lamp_beam_orientation(entry)
	_apply_lamp_entry_base_state(entry, _lamps_active)
	_lamp_runtime[lamp_id] = entry


func _prune_stale_lamp_runtime() -> void:
	var stale_ids: Array[int] = []
	for lamp_id_var in _lamp_runtime.keys():
		var lamp_id = int(lamp_id_var)
		var entry_any = _lamp_runtime.get(lamp_id, null)
		if not (entry_any is Dictionary):
			stale_ids.append(lamp_id)
			continue
		var entry: Dictionary = entry_any
		var root = entry.get("root", null)
		# (A lamp pulled down is freed: asked what it is first, it is an error every frame.)
		if not is_instance_valid(root) or not (root is Node):
			stale_ids.append(lamp_id)
	for lamp_id in stale_ids:
		_lamp_runtime.erase(lamp_id)


func _unregister_lamp_runtime(lamp_root: Node3D) -> void:
	if lamp_root == null:
		return
	_lamp_runtime.erase(int(lamp_root.get_instance_id()))
	if _lamp_runtime.is_empty():
		_lamp_player_cache = null


func _resolve_lamp_target_player() -> Node3D:
	if _lamp_player_cache != null and is_instance_valid(_lamp_player_cache):
		return _lamp_player_cache
	_lamp_player_cache = null
	var tree = get_tree()
	if tree == null or tree.root == null:
		return null
	_lamp_player_cache = tree.root.find_child("Player", true, false) as Node3D
	return _lamp_player_cache


func _update_lamp_beam_orientation(entry: Dictionary) -> void:
	var beam = entry.get("beam", null) as Node3D
	if beam == null or not is_instance_valid(beam):
		return
	var player = _resolve_lamp_target_player()
	if player == null or not is_instance_valid(player):
		return
	var target = player.global_position
	target.y = beam.global_position.y
	var dir = target - beam.global_position
	# Not in your face: stood under the lamp the cone was a wall across the view; it comes
	# in from two metres off. Stronger in mist and rain (_lamp_air).
	entry["beam_k"] = clampf((dir.length() - 1.8) / 2.2, 0.0, 1.0) * _lamp_air
	if float(entry.get("flicker_remaining", 0.0)) <= 0.0 and _lamps_active and not _is_lamp_entry_broken(entry):
		_set_lamp_glow(entry, 1.0)
	if dir.length_squared() <= 0.0001:
		return
	beam.look_at(beam.global_position + dir.normalized(), Vector3.UP)


## How much the lamps' light shows in the air: a clear night a little, fog, rain and the
## storm (light catching in the wet) fully. Set once a frame (_process).
var _lamp_air := 0.3


func _update_lamp_air() -> void:
	var main := INSTANCE.main_of(self) if is_inside_tree() else null
	var w = main.get("_weather_state") if main != null else null
	_lamp_air = 1.0 if w != null and int(w) in [2, 3, 4, 5] else 0.3


## The bulb, the shade's inside and the cone at `level` of the lamp's light (1 steady, less
## in a stutter), worn bulbs dimmer.
func _set_lamp_glow(entry: Dictionary, level: float) -> void:
	var wear := _wear_of(entry)
	var bulb = entry.get("bulb", null) as StandardMaterial3D
	if bulb != null:
		bulb.emission_energy_multiplier = 2.6 * wear * level
	var glow = entry.get("glow", null) as StandardMaterial3D
	if glow != null:
		glow.emission_energy_multiplier = 1.1 * wear * level
	var beam = entry.get("beam", null) as MeshInstance3D
	var beam_mat = beam.material_override as StandardMaterial3D if beam != null else null
	if beam_mat != null:
		var a := float(beam_mat.get_meta("beam_base_alpha", 0.5)) * wear * level * float(entry.get("beam_k", 1.0))
		beam_mat.albedo_color.a = a
		beam.visible = a > 0.01 and beam_mat.albedo_texture != null


func _roll_lamp_flickers() -> void:
	if not _lamps_active or _lamp_runtime.is_empty():
		return
	var lamp_ids = _lamp_runtime.keys()
	for lamp_id_var in lamp_ids:
		var lamp_id = int(lamp_id_var)
		var entry_any = _lamp_runtime.get(lamp_id, null)
		if not (entry_any is Dictionary):
			continue
		var entry: Dictionary = entry_any
		if float(entry.get("flicker_remaining", 0.0)) > 0.0:
			continue
		# A tired bulb flickers more and longer.
		var tired := 1.0 - _wear_of(entry)
		if _lamp_rng.randf() <= 0.10 + tired * 0.6:
			entry["flicker_remaining"] = _lamp_rng.randf_range(0.10, 0.30)
			entry["flicker_phase"] = _lamp_rng.randf_range(0.0, TAU)
			_lamp_runtime[lamp_id] = entry


func _apply_lamp_entry_base_state(entry: Dictionary, active: bool) -> void:
	active = active and not _is_lamp_entry_broken(entry)
	var spot = entry.get("spot", null) as SpotLight3D
	var fill = entry.get("fill", null) as OmniLight3D
	var dust = entry.get("dust", null) as GPUParticles3D
	var wear := _wear_of(entry)
	var base_spot = float(entry.get("base_spot_energy", 1.0)) * wear
	var base_fill = float(entry.get("base_fill_energy", 0.0)) * wear
	if wear <= 0.0:
		active = false
	if active:
		if spot != null:
			spot.visible = true
			spot.light_energy = base_spot
		if fill != null:
			fill.visible = true
			fill.light_energy = base_fill
		_set_lamp_glow(entry, 1.0)
		if dust != null:
			dust.emitting = true
	else:
		if spot != null:
			spot.visible = false
			spot.light_energy = 0.0
		if fill != null:
			fill.visible = false
			fill.light_energy = 0.0
		_set_lamp_glow(entry, 0.0)
		if dust != null:
			dust.emitting = false


func _update_lamp_flicker(entry: Dictionary, delta: float) -> void:
	if not _lamps_active or _is_lamp_entry_broken(entry):
		return
	var remaining = float(entry.get("flicker_remaining", 0.0))
	if remaining <= 0.0:
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		# The stutter is over: back to the bulb's steady light.
		entry["flicker_remaining"] = 0.0
		_apply_lamp_entry_base_state(entry, _lamps_active)
		return
	# The stutter in steps, twelve a second: full, half, a glimmer or out, as a failing
	# bulb does (it was a smooth pulse).
	var phase = float(entry.get("flicker_phase", 0.0)) + delta
	entry["flicker_remaining"] = remaining
	entry["flicker_phase"] = phase
	if phase >= 1.0 / 12.0 or not entry.has("pulse"):
		entry["flicker_phase"] = 0.0
		entry["pulse"] = [1.0, 0.55, 0.15, 0.0][_lamp_rng.randi() % 4]
	var pulse := float(entry["pulse"])
	var spot = entry.get("spot", null) as SpotLight3D
	var fill = entry.get("fill", null) as OmniLight3D
	var wear := _wear_of(entry)
	var base_spot = float(entry.get("base_spot_energy", 1.0)) * wear
	var base_fill = float(entry.get("base_fill_energy", 0.0)) * wear
	if spot != null:
		spot.light_energy = base_spot * pulse
	if fill != null:
		fill.light_energy = base_fill * pulse
	_set_lamp_glow(entry, pulse)

	if remaining <= 0.0:
		_apply_lamp_entry_base_state(entry, true)


func get_light_level_at(world_pos: Vector3) -> float:
	if not _lamps_active:
		return 0.0
	_prune_stale_lamp_runtime()
	if _lamp_runtime.is_empty():
		return 0.0

	var sample_pos = world_pos + Vector3(0.0, 0.2, 0.0)
	var total := 0.0
	var space_state: PhysicsDirectSpaceState3D = null
	if get_world_3d() != null:
		space_state = get_world_3d().direct_space_state

	for entry_any in _lamp_runtime.values():
		if not (entry_any is Dictionary):
			continue
		var entry: Dictionary = entry_any
		if not is_instance_valid(entry.get("root", null)):
			continue
		var root = entry.get("root", null) as Node3D
		if root == null:
			continue

		var spot = entry.get("spot", null) as SpotLight3D
		if spot != null and spot.visible and spot.light_energy > 0.001:
			total += _sample_spot_light_contribution(sample_pos, root, spot, entry, space_state)

		var fill = entry.get("fill", null) as OmniLight3D
		if fill != null and fill.visible and fill.light_energy > 0.001:
			total += _sample_fill_light_contribution(sample_pos, root, fill, entry, space_state)

	return clampf(total / LAMP_LIGHT_NORMALIZATION, 0.0, 1.0)


func _sample_spot_light_contribution(
	sample_pos: Vector3,
	lamp_root: Node3D,
	spot: SpotLight3D,
	entry: Dictionary,
	space_state: PhysicsDirectSpaceState3D
) -> float:
	var to_sample = sample_pos - spot.global_position
	var dist = to_sample.length()
	var range = maxf(0.01, spot.spot_range)
	if dist > range:
		return 0.0
	if dist <= 0.0001:
		return 0.0

	var dir_to_sample = to_sample / dist
	var spot_forward = (-spot.global_transform.basis.z).normalized()
	var cone_limit = cos(deg_to_rad(maxf(4.0, spot.spot_angle) * 0.5))
	var cone_dot = spot_forward.dot(dir_to_sample)
	if cone_dot < cone_limit:
		return 0.0

	var cone_t = clampf((cone_dot - cone_limit) / maxf(1.0 - cone_limit, 0.0001), 0.0, 1.0)
	var distance_t = 1.0 - clampf(dist / range, 0.0, 1.0)
	var energy_scale = clampf(float(entry.get("base_spot_energy", spot.light_energy)) / 1.10, 0.05, 1.80)
	var occlusion = _lamp_line_of_sight_multiplier(sample_pos, spot.global_position, lamp_root, space_state)
	return (distance_t * distance_t) * cone_t * energy_scale * occlusion


func _sample_fill_light_contribution(
	sample_pos: Vector3,
	lamp_root: Node3D,
	fill: OmniLight3D,
	entry: Dictionary,
	space_state: PhysicsDirectSpaceState3D
) -> float:
	var to_sample = sample_pos - fill.global_position
	var dist = to_sample.length()
	var range = maxf(0.01, fill.omni_range)
	if dist > range:
		return 0.0
	var distance_t = 1.0 - clampf(dist / range, 0.0, 1.0)
	var energy_scale = clampf(float(entry.get("base_fill_energy", fill.light_energy)) / 0.20, 0.05, 1.60)
	var occlusion = _lamp_line_of_sight_multiplier(sample_pos, fill.global_position, lamp_root, space_state)
	return (distance_t * distance_t) * 0.52 * energy_scale * occlusion


func _lamp_line_of_sight_multiplier(
	sample_pos: Vector3,
	light_pos: Vector3,
	lamp_root: Node3D,
	space_state: PhysicsDirectSpaceState3D
) -> float:
	if space_state == null:
		return 1.0
	var query := PhysicsRayQueryParameters3D.create(sample_pos, light_pos)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit = space_state.intersect_ray(query)
	if hit.is_empty():
		return 1.0
	var collider = hit.get("collider", null)
	if collider == null:
		return 1.0
	if collider == lamp_root:
		return 1.0
	if collider is Node and lamp_root.is_ancestor_of(collider as Node):
		return 1.0
	return LAMP_LIGHT_OCCLUSION_MULTIPLIER


func remove_structure(node: Node) -> bool:
	# A path takes its lamp or its bench with it.
	for edge_meta in ["lamp_node", "bench_node"]:
		if node != null and node.has_meta(edge_meta):
			var edge_node = node.get_meta(edge_meta)
			if edge_node != null and is_instance_valid(edge_node):
				(edge_node as Node).queue_free()
	if _grid_manager == null or node == null:
		return false

	var structure = _resolve_structure_root(node)
	if structure == null:
		return false

	var origin = structure.get_meta("grid_origin", _grid_manager.world_to_grid(structure.global_position))
	var footprint = structure.get_meta("grid_footprint", Vector2i(1, 1))
	var preserve_reserved = bool(structure.get_meta("preserve_reserved", false))
	var building_type = str(structure.get_meta("building_type", ""))
	var was_path = building_type == "path" or structure.is_in_group("paths")
	var was_lamp = building_type == "lamp_post" or structure.is_in_group("lamp_posts")

	for oy in range(footprint.y):
		for ox in range(footprint.x):
			var coord = origin + Vector2i(ox, oy)
			if not _grid_manager.is_in_bounds(coord):
				continue
			_grid_manager.set_tile_occupied(coord, false, null)
			if preserve_reserved:
				continue
			_grid_manager.set_tile_type(coord, _grid_manager.TILE_GRASS)

	if was_lamp:
		_unregister_lamp_runtime(structure)
	structure.queue_free()
	if was_path:
		_refresh_path_neighbors(origin)
	return true


func _refresh_path_neighbors(origin: Vector2i) -> void:
	_refresh_path_visual_at(origin)
	# All eight: a corner's tile changes with it (scripts/path_tiles.gd).
	for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		_refresh_path_visual_at(origin + offset)


func _refresh_path_visual_at(coord: Vector2i) -> void:
	var path_root = _get_path_root_at(coord)
	if path_root == null:
		return
	var path_mesh = path_root.get_node_or_null("PathMesh") as MeshInstance3D
	if path_mesh == null:
		return
	# Composed from its eight neighbours: a block of paths is one gravel yard, the grass
	# round it the camp's own ground.
	var mask := PATH_TILES.mask_at(coord, Callable(self, "_is_path_at"))
	path_mesh.material_override = _make_path_surface_material(PATH_TILES.texture(mask))
	path_root.rotation_degrees = Vector3.ZERO


func _is_path_at(coord: Vector2i) -> bool:
	return _get_path_root_at(coord) != null


func _get_path_root_at(coord: Vector2i) -> Node3D:
	if _grid_manager == null or not _grid_manager.is_in_bounds(coord):
		return null
	var tile = _grid_manager.get_tile(coord)
	if tile == null or not tile.occupied or tile.occupant == null:
		return null
	var root = _resolve_structure_root(tile.occupant)
	if root == null:
		return null
	if root.is_in_group("paths"):
		return root
	if str(root.get_meta("building_type", "")) == "path":
		return root
	return null


func _make_path_surface_material(albedo_tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.roughness = 0.95
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = PATH_ALPHA_SCISSOR_THRESHOLD
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	if albedo_tex != null:
		mat.albedo_texture = albedo_tex
	mat.set_meta("base_albedo_color", mat.albedo_color)
	return mat


func set_structure_condition(node: Node, condition: float) -> bool:
	if node == null:
		return false
	var structure = _resolve_structure_root(node)
	if structure == null:
		return false
	_set_structure_condition_internal(structure, condition)
	return true


func get_structure_condition(node: Node) -> float:
	if node == null:
		return 1.0
	var structure = _resolve_structure_root(node)
	if structure == null:
		return 1.0
	return float(structure.get_meta("condition", 1.0))


func find_nearest_free_tile_in_front(player: Node3D, footprint: Vector2i = Vector2i(1, 1), max_distance: float = 24.0) -> Vector2i:
	if _grid_manager == null or player == null:
		return Vector2i(-1, -1)

	var camera = player.get_node_or_null("Head/Camera3D") as Camera3D
	var forward = -player.global_transform.basis.z
	if camera != null:
		forward = -camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	if forward.length_squared() <= 0.0001:
		forward = Vector3(0.0, 0.0, -1.0)

	var player_pos = player.global_position
	var best_coord = Vector2i(-1, -1)
	var best_score = 1.0e20

	for coord in _grid_manager.get_all_coords():
		if not _grid_manager.can_place_footprint(coord, footprint):
			continue

		var tile_center = _grid_manager.get_footprint_center(coord, footprint)
		var to_tile = tile_center - player_pos
		to_tile.y = 0.0
		var distance = to_tile.length()
		if distance > max_distance or distance < 0.2:
			continue

		var dir = to_tile / distance
		var front_dot = dir.dot(forward)
		if front_dot < 0.12:
			continue

		var score = distance + ((1.0 - front_dot) * 8.0)
		if score < best_score:
			best_score = score
			best_coord = coord

	return best_coord


func _spawn_building_windows(building: Node3D, building_size: Vector3, building_type: String = "") -> void:
	if building == null:
		return
	if building_type == "bonfire" or building_type == "path":
		return

	var win_w = clampf(building_size.x * 0.20, 0.22, 0.74)
	var win_h = clampf(building_size.y * 0.24, 0.24, 0.56)
	var win_t = 0.04
	var win_y = -building_size.y * 0.5 + building_size.y * 0.68
	var window_mat = _make_psx_material(Color(0.56, 0.74, 0.90), 0.004, 24.0, 6.0, 0.03, "building_window")

	var offsets: Array[float] = [0.0]
	if building_size.x > 1.8:
		offsets = [-building_size.x * 0.23, building_size.x * 0.23]

	for x in offsets:
		var front_window = MeshInstance3D.new()
		var front_box = BoxMesh.new()
		front_box.size = Vector3(win_w, win_h, win_t)
		front_window.mesh = front_box
		front_window.position = Vector3(x, win_y, building_size.z * 0.5 + 0.02)
		front_window.material_override = window_mat
		building.add_child(front_window)

	if building_size.z > 1.2:
		for side in [-1.0, 1.0]:
			var side_window = MeshInstance3D.new()
			var side_box = BoxMesh.new()
			side_box.size = Vector3(clampf(building_size.z * 0.22, 0.20, 0.66), win_h * 0.86, win_t)
			side_window.mesh = side_box
			side_window.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			side_window.position = Vector3(float(side) * (building_size.x * 0.5 + 0.02), win_y, 0.0)
			side_window.material_override = window_mat
			building.add_child(side_window)


func _spawn_office_sign(building: Node3D, building_size: Vector3) -> void:
	var sign_node = Node3D.new()
	sign_node.name = "OfficeSign"
	building.add_child(sign_node)
	sign_node.position = Vector3(building_size.x * 0.34, -building_size.y * 0.5 + 0.02, building_size.z * 0.5 + 0.64)

	var post_h = 1.52
	var post_spacing = 0.78
	var post_size = Vector3(0.08, post_h, 0.08)
	for side in [-1.0, 1.0]:
		var post_mesh = MeshInstance3D.new()
		var post_box = BoxMesh.new()
		post_box.size = post_size
		post_mesh.mesh = post_box
		post_mesh.position = Vector3(float(side) * post_spacing * 0.5, post_h * 0.5, 0.0)
		post_mesh.material_override = _make_psx_material(Color(0.38, 0.28, 0.18), 0.006, 24.0, 6.0, 0.08, "office_sign_post")
		sign_node.add_child(post_mesh)

	var board_w = 1.08
	var board_h = 0.56
	var board_t = 0.03
	var board_y = post_h * 0.72

	var front_board = MeshInstance3D.new()
	var front_box = BoxMesh.new()
	front_box.size = Vector3(board_w, board_h, board_t)
	front_board.mesh = front_box
	front_board.position = Vector3(0.0, board_y, board_t * 0.5)
	front_board.material_override = _make_psx_material(Color(0.90, 0.84, 0.70), 0.004, 24.0, 6.0, 0.02, "office_sign_front")
	sign_node.add_child(front_board)

	var back_board = MeshInstance3D.new()
	var back_box = BoxMesh.new()
	back_box.size = Vector3(board_w, board_h, board_t)
	back_board.mesh = back_box
	back_board.position = Vector3(0.0, board_y, -board_t * 0.5)
	back_board.material_override = _make_psx_material(Color(0.44, 0.30, 0.20), 0.004, 24.0, 6.0, 0.02, "office_sign_back")
	sign_node.add_child(back_board)


func _get_or_create_child(node_name: String) -> Node3D:
	var existing = get_node_or_null(node_name) as Node3D
	if existing != null:
		return existing
	var created = Node3D.new()
	created.name = node_name
	add_child(created)
	return created


func _ensure_structures_root() -> void:
	if _structures_root == null:
		_structures_root = _get_or_create_child("Structures")


func _resolve_structure_root(node: Node) -> Node3D:
	var current = node
	while current != null:
		if current is Node3D and current.get_parent() == _structures_root:
			return current as Node3D
		current = current.get_parent()
	return null


func _tag_structure(structure: Node3D, origin: Vector2i, footprint: Vector2i, building_type: String, preserve_reserved: bool) -> void:
	structure.set_meta("grid_origin", origin)
	structure.set_meta("grid_footprint", footprint)
	structure.set_meta("building_type", building_type)
	structure.set_meta("preserve_reserved", preserve_reserved)
	structure.set_meta("condition", 1.0)
	structure.set_meta("guest_count", 0)
	structure.set_meta("has_guest", false)


func _make_psx_material(base_color: Color, _wobble_strength: float, _snap_amount: float, _color_steps: float, _corrosion_amount: float = 0.0, texture_category: String = "", _texture_influence: float = 0.62) -> Material:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_color
	mat.roughness = 0.96
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var category = texture_category if texture_category != "" else _guess_texture_category(base_color)
	if _texture_style != null:
		var albedo_tex = _texture_style.pick_texture(category, base_color)
		if albedo_tex != null:
			mat.albedo_texture = albedo_tex
	_apply_psx_texture_profile(mat, category, _texture_influence, base_color)
	return mat


func _apply_psx_texture_profile(mat: StandardMaterial3D, category: String, requested_influence: float, base_color: Color) -> void:
	var canonical = category.to_lower()
	var uv_scale := PSX_TEXTURE_DEFAULT_UV
	var min_influence := 0.44

	if canonical.contains("wall") or canonical == "brick":
		uv_scale = Vector2(2.3, 1.8)
		min_influence = 0.62
	elif canonical.contains("roof"):
		uv_scale = Vector2(2.0, 2.0)
		min_influence = 0.56
	elif canonical.contains("wood"):
		uv_scale = Vector2(1.8, 1.2)
		min_influence = 0.52
	elif canonical == "building_door":
		uv_scale = Vector2(1.4, 1.4)
		min_influence = 0.36
	elif canonical == "building_window":
		uv_scale = Vector2(1.0, 1.0)
		min_influence = 0.42
	elif canonical.contains("sign"):
		uv_scale = Vector2(1.2, 1.2)
		min_influence = 0.52
	elif canonical.contains("road") or canonical.contains("floor"):
		uv_scale = Vector2(1.6, 1.6)
		min_influence = 0.50
	elif canonical.contains("metal"):
		uv_scale = Vector2(1.4, 1.4)
		min_influence = 0.46

	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	var influence = maxf(clampf(requested_influence, 0.0, 1.0), min_influence)
	if mat.albedo_texture != null:
		mat.albedo_color = base_color.lerp(Color(1.0, 1.0, 1.0, 1.0), influence)
	else:
		mat.albedo_color = base_color
	mat.set_meta("base_albedo_color", mat.albedo_color)


func _guess_texture_category(base_color: Color) -> String:
	var h = base_color.h
	var s = base_color.s
	var v = base_color.v

	if s < 0.18 and v < 0.35:
		return "decor_metal"
	if s < 0.22 and v > 0.65:
		return "wall"
	if h >= 0.50 and h <= 0.66:
		return "water"
	if h >= 0.22 and h <= 0.42 and s > 0.24:
		return "grass"
	if h >= 0.03 and h <= 0.17 and s > 0.25:
		return "decor_wood"
	if h >= 0.55 and s < 0.28:
		return "decor_metal"
	if h >= 0.08 and h <= 0.18 and v < 0.55:
		return "floor"
	if h >= 0.90 or h <= 0.06:
		return "roof"
	return "decor"


func _default_condition_for_type(building_type: String, level: int = 1) -> float:
	match building_type:
		"main_building":
			return 0.88
		"cabin":
			return 0.82
		"caravan":
			return 0.80
		"path":
			return 0.72
		"service":
			return 0.86
		"attraction":
			return 0.84
		"utility":
			return 0.78
		"placeholder":
			return 0.86
		"tent":
			if level <= 1:
				return 0.74
			if level == 2:
				return 0.84
			return 0.92
		_:
			return 0.90


func _set_structure_condition_internal(structure: Node3D, condition: float) -> void:
	var clamped = clamp(condition, 0.0, 1.0)
	structure.set_meta("condition", clamped)
	var corrosion_amount = clamp(1.0 - clamped, 0.0, 1.0)
	_apply_corrosion_recursive(structure, corrosion_amount)


func _apply_corrosion_recursive(node: Node, corrosion_amount: float) -> void:
	# A business's room inside it and its glass (building_models._room_inside): their own
	# materials, shared with the room in the service interior; the wear is the outside's.
	if node.has_meta("no_wear"):
		return
	if node is MeshInstance3D:
		var mesh = node as MeshInstance3D
		var std_mat = mesh.material_override as StandardMaterial3D
		if std_mat != null:
			# (As it is, the first time: with no colour noted it went white and whole, alpha and all:
			# the reception's clear glass came out a solid white pane by day, from the first wear
			# on, and nothing could be seen in through it: the user 6. and 7. 11.)
			if not std_mat.has_meta("base_albedo_color"):
				std_mat.set_meta("base_albedo_color", std_mat.albedo_color)
			var base_color = Color(1.0, 1.0, 1.0, 1.0)
			var stored = std_mat.get_meta("base_albedo_color")
			if stored is Color:
				base_color = stored
			var darken = lerpf(1.0, 0.62, corrosion_amount)
			std_mat.albedo_color = Color(base_color.r * darken, base_color.g * darken, base_color.b * darken, base_color.a)
		var shader_mat = mesh.material_override as ShaderMaterial
		if shader_mat != null:
			shader_mat.set_shader_parameter("corrosion_amount", corrosion_amount)

	for child in node.get_children():
		_apply_corrosion_recursive(child, corrosion_amount)


func _add_service_roof_wedges(structure: Node3D, body_size: Vector3, _roof_size: Vector3, _roof_y: float, roof_rot_x: float, wall_category: String) -> void:
	if structure == null:
		return

	# The roof is rotated by roof_rot_x around its X-axis (approx -11 deg).
	# Negative X rotation in Godot = front (+Z) rises, back (-Z) dips.
	# This creates a triangular gap on each side wall between the flat
	# wall top (at body_size.y) and the angled underside of the roof.
	# The gap is tallest at the front (+Z) and zero at the back (-Z).

	var depth = body_size.z
	var angle_rad = abs(roof_rot_x)
	var gap_height = tan(angle_rad) * depth + 0.02  # slight overlap to avoid z-fighting

	# PrismMesh creates a triangular prism.
	# left_to_right = 0.0 places the apex at the -X side.
	# We set size so X = depth (along the wall), Y = gap height, Z = wall thickness.
	# Then rotate -90° around Y so the prism's X-axis aligns with world Z (depth).
	# After rotation: the tall edge (apex) maps to +Z (front), tapering to 0 at -Z (back).

	var thickness = body_size.x * 0.08  # match approximate wall panel thickness
	thickness = maxf(thickness, 0.08)

	var wedge_mesh = PrismMesh.new()
	wedge_mesh.left_to_right = 0.0
	wedge_mesh.size = Vector3(depth, gap_height, thickness)

	var mat = _make_psx_material(Color(0.58, 0.56, 0.50), 0.01, 24.0, 6.0, 0.10, wall_category)

	# Left side wall wedge
	var w_left = MeshInstance3D.new()
	w_left.name = "RoofWedgeLeft"
	w_left.mesh = wedge_mesh
	w_left.rotation_degrees = Vector3(0, -90, 0)
	w_left.position = Vector3(-body_size.x * 0.5, body_size.y + gap_height * 0.5, 0.0)
	w_left.material_override = mat
	structure.add_child(w_left)

	# Right side wall wedge
	var w_right = MeshInstance3D.new()
	w_right.name = "RoofWedgeRight"
	w_right.mesh = wedge_mesh
	w_right.rotation_degrees = Vector3(0, -90, 0)
	w_right.position = Vector3(body_size.x * 0.5, body_size.y + gap_height * 0.5, 0.0)
	w_right.material_override = mat
	structure.add_child(w_right)
