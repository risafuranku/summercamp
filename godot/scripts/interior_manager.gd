extends Node

const INSTANCE = preload("res://scripts/instance/instance.gd")
signal service_repair_requested(coord: Vector2i, building_type: String)
## A line for the HUD feed (e.g. a room you cannot go into).
signal notice(text: String, kind: int)

const KNOCK_SFX := "res://assets/sfx/rooms/door_knock.mp3"

const BUILDING_INTERIOR_SCRIPT = preload("res://scripts/building_interior.gd")
const CABIN_INTERIOR_SCRIPT = preload("res://scripts/cabin_interior.gd")
const TENT_INTERIOR_SCRIPT = preload("res://scripts/tent_interior.gd")
const CARAVAN_INTERIOR_SCRIPT = preload("res://scripts/caravan_interior.gd")
const SERVICE_INTERIOR_SCRIPT = preload("res://scripts/service_interior.gd")
const BUILDING_UPGRADE_MENU_SCRIPT = preload("res://scripts/building_upgrade_menu.gd")
const LANG := preload("res://scripts/lang.gd")
const GUEST_DIALOG_SCRIPT = preload("res://scripts/guest_dialog.gd")
const MAINT_RULES = preload("res://core/systems/maintenance_rules.gd")
## Through the door and back: the frozen frame breaking up in steps (twelve a second).
const DOOR_TRANSITION_SCRIPT = preload("res://scripts/ui/door_transition.gd")
## Out of the camp: the barrier, the road, the bus stop (scripts/town/town_trip.gd).
const TOWN_TRIP_SCRIPT = preload("res://scripts/town/town_trip.gd")
## Birds, crows, bats and moths over wherever you are outdoors (scripts/ambient/sky_life.gd).
const SKY_LIFE_SCRIPT = preload("res://scripts/ambient/sky_life.gd")
## The businesses' books, sales, wages and deliveries (scripts/business/business_runtime.gd).
const BUSINESS_RUNTIME = preload("res://scripts/business/business_runtime.gd")
const BIZ_RULES_M = preload("res://core/systems/business_rules.gd")
var business: Node
## The staffroom's hands at work (scripts/staff/staff_runtime.gd).
const STAFF_RUNTIME = preload("res://scripts/staff/staff_runtime.gd")
## The businesses' hands to work by the morning bus and home through the gate.
const HANDS_COMMUTE = preload("res://scripts/business/hands_commute.gd")
var _hands_commute: Node
var staff: Node
## Autumn leaves blown about in the wind (scripts/ambient/wind_life.gd).
const WIND_LIFE_SCRIPT = preload("res://scripts/ambient/wind_life.gd")
var _wind_life: Node3D
## Puddles in the rain, mist along the ground at night (scripts/ambient/ground_life.gd).
const GROUND_LIFE_SCRIPT = preload("res://scripts/ambient/ground_life.gd")
var _ground_life: Node3D
const COOP_FIGURE = preload("res://scripts/coop/remote_player.gd")
const COOP_LOOKS = preload("res://scripts/coop/warden_looks.gd")
## The beds of the camp's own tents, cabins and caravans for a warden to sleep in.
const LODGE_BED = preload("res://scripts/lodge_bed.gd")
const CABIN_LAYOUT = preload("res://scripts/cabin_layout.gd")
const HOVER_GLINT = preload("res://scripts/ui/hover_glint.gd")
const DOOR_ANIM = preload("res://scripts/attractions/door_anim.gd")
## On foot through a door, in and out, at every building (scripts/ui/door_through.gd).
const DOOR_THROUGH = preload("res://scripts/ui/door_through.gd")
var through: Node
var lodge_bed: Node

const TIME_NIGHT: int = 2

const INTERIOR_MODULE_MAIN := "main"
const INTERIOR_MODULE_TENT := "tent"
const INTERIOR_MODULE_CARAVAN := "caravan"
const INTERIOR_MODULE_CABIN := "cabin"
const INTERIOR_MODULE_SERVICE := "service"
## "trip_*" and "town_*" things outside the camp (town_trip.handles()).
const INTERIOR_MODULE_TRIP := "trip"
## The corn stand: behind its counter (scripts/corn/stand_view.gd: its two stations in 3D,
## the camp beyond the counter).
const INTERIOR_MODULE_STAND := "stand"
## The bowling alley (scripts/bowling/bowling_interior.gd).
const INTERIOR_MODULE_BOWLING := "bowling"
## The board by the gate: its name painted anew (main.open_camp_sign).
const INTERIOR_MODULE_SIGN := "sign"
const BOWLING_INTERIOR_SCRIPT = preload("res://scripts/bowling/bowling_interior.gd")
const STAND_VIEW = preload("res://scripts/corn/stand_view.gd")
var _corn_stand: CanvasLayer
const INTERIOR_ASSIGNMENTS := [
	{
		"module_id": INTERIOR_MODULE_MAIN,
		"building_types": ["main_building"],
		"hint": "Enter reception",
	},
	{
		"module_id": INTERIOR_MODULE_TENT,
		"building_types": ["tent", "tent_1", "tent_2", "tent_3"],
		"hint": "Enter tent",
	},
	{
		"module_id": INTERIOR_MODULE_CABIN,
		"building_types": ["cabin", "cabin_1", "cabin_2", "cabin_3"],
		"hint": "Enter cabin",
	},
	{
		"module_id": INTERIOR_MODULE_CARAVAN,
		"building_types": ["caravan_1", "caravan_2", "caravan_3"],
		"hint": "Enter caravan",
	},
	{
		"module_id": INTERIOR_MODULE_SERVICE,
		"building_types": ["restaurant", "pub", "toilet_block", "shower_block", "sewer", "power_generator", "vecerka", "staffroom", "warehouse"],
		"hint": "Enter",
		"hints": {
			"restaurant": "Enter bistro",
			"pub": "Enter pub",
			"vecerka": "Go into the Jednota",
			"toilet_block": "Enter toilet",
			"shower_block": "Enter showers",
			"sewer": "Open sewer hatch",
			"power_generator": "Enter generator shed",
			"staffroom": "Go into the staffroom",
			"warehouse": "Go into the warehouse",
		},
	},
	{
		"module_id": INTERIOR_MODULE_STAND,
		"building_types": ["corn_stand"],
		"hint": "Step behind the corn stand",
	},
	{
		"module_id": INTERIOR_MODULE_BOWLING,
		"building_types": ["bowling"],
		"hint": "Go into the bowling",
	},
	{
		"module_id": INTERIOR_MODULE_SIGN,
		"building_types": ["camp_sign"],
		"hint": "Paint a new name",
	},
]

var _world_3d: Node3D
var _player: Node
var _grid_manager: Node
var _building_manager: Node
var _legacy_ui_adapter: Node
var _audio_manager: Node
var _economy_manager: Node

var _building_interior
var _cabin_interior
var _tent_interior
var _caravan_interior
## The business or service room in use: the last one gone into (or walked up to). One room
## a kind of place stays built, `_service_rooms` (kind -> room, service_interior.KINDS).
var _service_interior
var _service_rooms: Dictionary = {}
var _bowling_interior
var _active_bowling_node: Node3D
var _building_upgrade_menu
var _guest_dialog

var _interior_module_lookup: Dictionary = {}
var _interior_hint_lookup: Dictionary = {}
var _interior_instances: Dictionary = {}

var _active_tent_node: Node3D
var _active_caravan_node: Node3D
var _active_cabin_node: Node3D
var _active_service_node: Node3D
var _pending_upgrade_context: Dictionary = {}
var _current_time_state: int = 0
var _grid_power_available: bool = true
var _crt_desktop_state_cache: Dictionary = {}


var _door_fx: CanvasLayer
var _town_trip: Node
var _sky_life: Node3D


func town_trip() -> Node:
	return _town_trip


func _process(delta: float) -> void:
	_tick_tent_doors(delta)
	_coop_rooms_from_camp(delta)
	if _warming_views:
		_tick_eyes()
	if _cubes_pending and not _warming_views:
		_tick_cubes()


## The office may have been running for minutes before the other rooms exist.
## Only start the second pass at handoff, with the camp lighting in place.
var _warming_views := false
var _warm_eye: SubViewport
var _warm_views: Array[SubViewport] = []


## A single draw on the room's own furniture step. Until the handoff the
## following rooms can load without also drawing the world from this one.
func _prime_view(room: Node) -> void:
	var vp := room.get("_viewport") as SubViewport
	if vp != null:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_warm_views.append(vp)


func _tick_eyes() -> void:
	# The renderer consumes UPDATE_ONCE but the viewport can keep reporting
	# it. Retire our request explicitly. An opened door takes over with ALWAYS.
	if is_instance_valid(_warm_eye) and _warm_eye.render_target_update_mode == SubViewport.UPDATE_ONCE:
		_warm_eye.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_warm_eye = null
	if through != null and through.get("_state") != "":
		return
	# One fresh view a frame instead of keeping four whole-world views on
	# together. The six cameras for the first window can start next frame.
	while not _warm_views.is_empty():
		var vp: SubViewport = _warm_views.pop_front()
		if is_instance_valid(vp) and vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
			_warm_eye = vp
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			return
	_warming_views = false
	for it in [_cabin_interior, _tent_interior, _caravan_interior] + _service_rooms.values():
		if it == null or not is_instance_valid(it) or it.is_open():
			continue
		var vp := it.get("_viewport") as SubViewport
		if vp != null:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Bake one lodging at a time. Their views share the camp world.
## Each tier needs six views for one frame. A room in use can wait until it closes.
var _cubes_pending := false


func _tick_cubes() -> void:
	if through != null and through.get("_state") != "":
		return
	var pending := false
	var next_room
	for it in [_cabin_interior, _caravan_interior, _tent_interior]:
		if not is_instance_valid(it):
			continue
		if it._cube_baking:
			return
		if it.cubes.is_empty():
			pending = true
			if next_room == null and not it.is_open():
				next_room = it
	_cubes_pending = pending
	if next_room != null:
		next_room.bake_cubes()


## The camp is about to give way to a room, or a room has just closed: the frame on
## screen still shows what was there; it breaks up into what is there now.
func _door_transition(going_in: bool) -> void:
	# Walked in through a door you opened by hand (_walk_up_first): no frozen frame, no
	# dither; the camp's last frame is the dark doorway at your eyes and the room takes up
	# from its door (_step_in). The brief of 21. 10.: "doors without a seam".
	if going_in and Time.get_ticks_msec() - _walked_in_ms < 1500:
		return
	if _door_fx != null:
		_door_fx.play(going_in)


func setup(
	world_3d: Node3D,
	player: Node,
	grid_manager: Node,
	building_manager: Node,
	legacy_ui_adapter: Node,
	audio_manager: Node,
	economy_manager: Node
) -> void:
	_world_3d = world_3d
	_player = player
	_grid_manager = grid_manager
	_building_manager = building_manager
	_legacy_ui_adapter = legacy_ui_adapter
	_audio_manager = audio_manager
	_economy_manager = economy_manager
	_build_interior_assignment_lookup()
	_bind_guest_visual_event_handlers()
	if _door_fx == null:
		_door_fx = DOOR_TRANSITION_SCRIPT.new()
		add_child(_door_fx)
	if through == null:
		through = DOOR_THROUGH.new()
		through.name = "DoorThrough"
		add_child(through)
	if _town_trip == null:
		_town_trip = TOWN_TRIP_SCRIPT.new()
		_town_trip.name = "TownTrip"
		add_child(_town_trip)
		_register_interior_instance(INTERIOR_MODULE_TRIP, _town_trip)
	_town_trip.setup(self)
	if _sky_life == null and _world_3d != null:
		_sky_life = SKY_LIFE_SCRIPT.new()
		_world_3d.add_child(_sky_life)
		_sky_life.player_getter = func(): return _player
		_sky_life.indoors = func(): return is_any_open()
	if business == null:
		business = BUSINESS_RUNTIME.new()
		add_child(business)
	if staff == null:
		staff = STAFF_RUNTIME.new()
		staff.name = "StaffRuntime"
		add_child(staff)
	if _hands_commute == null:
		_hands_commute = HANDS_COMMUTE.new()
		_hands_commute.name = "HandsCommute"
		add_child(_hands_commute)
	if lodge_bed == null:
		lodge_bed = LODGE_BED.new()
		lodge_bed.name = "LodgeBed"
		lodge_bed.im = self
		add_child(lodge_bed)
	if _wind_life == null and _world_3d != null:
		_wind_life = WIND_LIFE_SCRIPT.new()
		_world_3d.add_child(_wind_life)
		_wind_life.player_getter = func(): return _player
		_wind_life.indoors = func(): return is_any_open()
		_wind_life.weather_getter = func():
			var m := INSTANCE.main_of(self)
			return int(m.get("_weather_state")) if m != null and m.get("_weather_state") != null else 0
		_wind_life.season_getter = func():
			var m := INSTANCE.main_of(self)
			if m == null or m.get("_day_index") == null:
				return Vector2(10, 12)
			return Vector2(float(m.get("_day_index")), float(m.get("_time_of_day_hours")))
		_wind_life.wind_getter = func():
			var m := INSTANCE.main_of(self)
			var wv: Node = m.get("_weather_visuals") if m != null else null
			if wv == null:
				return Vector3.ZERO
			var d: Vector2 = wv.wind_dir
			return Vector3(d.x, float(wv.wind_gust), d.y)
	if _ground_life == null and _world_3d != null:
		_ground_life = GROUND_LIFE_SCRIPT.new()
		_world_3d.add_child(_ground_life)
		_ground_life.player_getter = func(): return _player
		_ground_life.indoors = func(): return is_any_open()
		_ground_life.weather_getter = _wind_life.weather_getter
		_ground_life.hour_getter = func():
			var m := INSTANCE.main_of(self)
			return float(m.get("_time_of_day_hours")) if m != null and m.get("_time_of_day_hours") != null else 12.0
	# setup() is called once before player spawn and again after spawn.
	# Rebind existing interiors so runtime refs (player/audio/grid) stay valid.
	if _building_interior != null and is_instance_valid(_building_interior) and _building_interior.has_method("setup"):
		_building_interior.setup(_grid_manager, _building_manager, _legacy_ui_adapter, _player)
		if _building_interior.has_method("import_crt_desktop_state"):
			# setup() can reconfigure CRT shell bindings; immediately re-apply cached desktop state.
			_building_interior.import_crt_desktop_state(_crt_desktop_state_cache.duplicate(true))


func _bind_guest_visual_event_handlers() -> void:
	if EventBus == null:
		return
	if INSTANCE.bus(self).has_signal("guest_created"):
		var created_cb := Callable(self, "_on_guest_roster_changed")
		if not INSTANCE.bus(self).guest_created.is_connected(created_cb):
			INSTANCE.bus(self).guest_created.connect(created_cb)
	if INSTANCE.bus(self).has_signal("guest_state_changed"):
		var state_cb := Callable(self, "_on_guest_state_transition")
		if not INSTANCE.bus(self).guest_state_changed.is_connected(state_cb):
			INSTANCE.bus(self).guest_state_changed.connect(state_cb)
	if INSTANCE.bus(self).has_signal("accommodation_state_changed"):
		var acc_cb := Callable(self, "_on_accommodation_changed")
		if not INSTANCE.bus(self).accommodation_state_changed.is_connected(acc_cb):
			INSTANCE.bus(self).accommodation_state_changed.connect(acc_cb)


func _on_guest_roster_changed(_guest: Dictionary) -> void:
	_refresh_active_guest_visuals()


func _on_guest_state_transition(_guest_id: int, _old_state: String, _new_state: String) -> void:
	_refresh_active_guest_visuals()


func _on_accommodation_changed(_accommodation_key: String, _status: String, _guest_count: int) -> void:
	_refresh_active_guest_visuals()


func _refresh_active_guest_visuals() -> void:
	_sync_tent_guest_visuals()
	_sync_cabin_guest_visuals()


func _sync_tent_guest_visuals() -> void:
	if _tent_interior == null or not is_instance_valid(_tent_interior):
		return
	if not _tent_interior.has_method("set_guest_occupants"):
		return
	if not _tent_interior.has_method("is_open") or not _tent_interior.is_open():
		return
	_tent_interior.set_guest_occupants(_room_guests_now(_tent_interior, _active_tent_node))


func _sync_cabin_guest_visuals() -> void:
	if _cabin_interior == null or not is_instance_valid(_cabin_interior):
		return
	if not _cabin_interior.has_method("set_guest_occupants"):
		return
	if not _cabin_interior.has_method("is_open") or not _cabin_interior.is_open():
		return
	_cabin_interior.set_guest_occupants(_room_guests_now(_cabin_interior, _active_cabin_node))


## Who a room shows while you are in it: those who left go; one just checked in (at the desk
## without you, by a receptionist) is on their way, not in your face the same second.
func _room_guests_now(room: Node, structure: Node) -> Array:
	var now := _guest_visuals_for_structure(structure)
	var had: Array = room.get("_guest_occupants")
	return had.duplicate(true) if now.size() > had.size() else now


func _guest_visuals_for_structure(structure: Node) -> Array:
	if structure == null or not is_instance_valid(structure):
		return []
	if GuestManager == null or not INSTANCE.guests(self).has_method("get_accommodation_guest_visuals_by_coord"):
		return []
	var coord_any = structure.get_meta("grid_origin", null)
	if not (coord_any is Vector2i):
		return []
	var visuals_any = INSTANCE.guests(self).get_accommodation_guest_visuals_by_coord(coord_any as Vector2i)
	return visuals_any if visuals_any is Array else []


## setup_all's steps that are still to do (the loading bar's, main._furnish_rooms_stepped).
var _cabin_levels_later := false
var _office_later := false


func room_jobs() -> Array:
	var jobs: Array = []
	for pair in [[_building_interior, _setup_building_interior], [_cabin_interior, _setup_cabin_interior], [_tent_interior, _setup_tent_interior],
			[_caravan_interior, _setup_caravan_interior], [_service_interior, _setup_service_interior], [_bowling_interior, _setup_bowling_interior]]:
		if pair[0] == null or not is_instance_valid(pair[0]):
			jobs.append(pair[1])
			if pair[1] == _setup_building_interior:
				_office_later = true
				for i in BUILDING_INTERIOR_SCRIPT.BUILD_JOBS:
					jobs.append(func() -> void: _building_interior.build_job(i))
				jobs.append(_finish_building_interior)
			if pair[1] == _setup_cabin_interior:
				_cabin_levels_later = true
				jobs.append(func() -> void: _cabin_interior.build_level(2))
				jobs.append(func() -> void: _cabin_interior.build_level(3))
	# A room for every kind of business and service, one a step: built here behind the bar,
	# not at its first door.
	for k in SERVICE_INTERIOR_SCRIPT.KINDS:
		var room = _service_rooms.get(k)
		if room == null or not is_instance_valid(room):
			jobs.append(_service_room.bind(k))
	return jobs


## The office alone, a step at a time, for the title screen at boot (main: the title is the
## office, scripts/ui/title/title_stage.gd); [] when it stands. The other rooms come behind
## the loading bar of the first camp (room_jobs).
func office_jobs() -> Array:
	if _building_interior != null and is_instance_valid(_building_interior):
		return []
	HOVER_GLINT.prewarm(_world_3d)
	_office_later = true
	var jobs: Array = [_setup_building_interior]
	for i in BUILDING_INTERIOR_SCRIPT.BUILD_JOBS:
		jobs.append(func() -> void: _building_interior.build_job(i))
	jobs.append(_finish_building_interior)
	return jobs


func setup_all() -> void:
	_setup_building_interior()
	_setup_cabin_interior()
	_setup_tent_interior()
	_setup_caravan_interior()
	_setup_service_interior()
	_setup_bowling_interior()
	_setup_building_upgrade_menu()
	_setup_guest_dialog()
	# Synchronous loads can create several rooms on this very frame.
	for vp in _warm_views:
		if is_instance_valid(vp) and vp.render_target_update_mode == SubViewport.UPDATE_ONCE:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_warming_views = true
	_cubes_pending = DisplayServer.get_name() != "headless"


func sync_time(time_state: int) -> void:
	_current_time_state = time_state
	for interior in _get_registered_interior_nodes():
		_apply_time_to_interior(interior)


func sync_weather(weather_state: int) -> void:
	for interior in _get_registered_interior_nodes():
		if interior != null and interior.has_method("set_weather_state"):
			interior.set_weather_state(weather_state)


func set_grid_power_available(power_available: bool) -> void:
	_grid_power_available = power_available
	for interior in _get_registered_interior_nodes():
		_apply_grid_power_to_interior(interior)


## The camp's light as last pushed (main, every sync): given to a room as it opens, so it
## never shows the light of when it was last open for its first frames.
var _last_light: Array = []


func apply_dynamic_lighting(
	daylight_factor: float,
	sun_color: Color,
	ambient_color: Color,
	ambient_energy: float
) -> void:
	_last_light = [daylight_factor, sun_color, ambient_color, ambient_energy]
	for interior in _get_registered_interior_nodes():
		_apply_dynamic_light_to_interior(interior, daylight_factor, sun_color, ambient_color, ambient_energy)


func is_structure_open() -> bool:
	# This query runs throughout a frame. Check the live rooms without copying the registry.
	for module_id in _interior_instances:
		var interior: Object = _interior_instances[module_id]
		if interior.has_method("is_open") and interior.is_open():
			return true
	return false


## The eye of the room the warden is in now (each room draws through its own camera; the
## warden's head stays the camp's): null out in the camp. What the night's marks and
## jamming are placed by on the view (enemy_base._room_camera, coop_night._eye_cam).
func room_camera() -> Camera3D:
	# The open room's: every room's viewport keeps a current camera of its own, open or not
	# (asking the first current one gave the office's in a cabin).
	var r = _open_room_interior()
	if r == null:
		return null
	var c = r.get("_interior_camera")
	if c is Camera3D and is_instance_valid(c) and (c as Camera3D).is_inside_tree():
		return c
	return null


func is_any_open() -> bool:
	if is_structure_open():
		return true
	if _building_upgrade_menu != null and _building_upgrade_menu.is_open():
		return true
	if _guest_dialog != null and _guest_dialog.is_open():
		return true
	return false


## The pause menu's "Go outside": shuts whatever room or panel is open the way its own
## exit would (each hands the player back their controls). `silent` (back to the main
## menu): no walk out of the door, no door sound; a room left open stayed under the
## menu and went on taking clicks.
func close_everything(silent := false) -> void:
	if _guest_dialog != null and _guest_dialog.is_open():
		_guest_dialog.close_dialog()
	if _building_upgrade_menu != null and _building_upgrade_menu.is_open():
		_building_upgrade_menu.close_menu()
	_no_step_out = silent
	_silent_close = silent
	for interior in _get_registered_interior_nodes():
		if not (interior.has_method("is_open") and interior.is_open()):
			continue
		for m in ["close_interior", "close_cabin", "close_tent", "close_caravan", "close_service", "close_bowling"]:
			if interior.has_method(m):
				interior.call(m)
				break
	# Behind the corn stand (not one of the rooms): its stations and their hand go too (the
	# gloved hand stayed over the title screen: playtest 21. 10.).
	if _corn_stand != null and is_instance_valid(_corn_stand) and _corn_stand.has_method("close_view") and _corn_stand.is_open():
		_corn_stand.close_view()
	_no_step_out = false
	_silent_close = false
	if silent and stepping_out():
		_stepping_out.kill()
		var body := _player as CharacterBody3D
		if body != null:
			body.collision_mask = _walk_mask
	if not stepping_out():
		_set_player_controls_enabled(true)


var _silent_close := false


func _play_door_close() -> void:
	if not _silent_close and _audio_manager != null and _audio_manager.has_method("play_door_close"):
		_audio_manager.play_door_close()


## The reception's own front door (an old wooden door with a glass pane and a shop bell
## over it), not the rooms' generic one.
const OFFICE_DOOR_OPEN := "res://assets/sfx/rooms/office_door_open.mp3"
const OFFICE_DOOR_CLOSE := "res://assets/sfx/rooms/office_door_close.mp3"
var _office_door: AudioStreamPlayer


func _play_office_door(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	if _office_door == null or not is_instance_valid(_office_door):
		_office_door = AudioStreamPlayer.new()
		_office_door.name = "OfficeDoorSfx"
		_office_door.volume_db = -6.0
		add_child(_office_door)
	_office_door.stream = load(path)
	_office_door.pitch_scale = randf_range(0.96, 1.03)
	_office_door.play()
	return true


func _play_office_door_close() -> void:
	if _silent_close or not _play_office_door(OFFICE_DOOR_CLOSE):
		_play_door_close()


func is_crt_desktop_active() -> bool:
	if _building_interior == null:
		return false
	if not _building_interior.has_method("is_open") or not _building_interior.is_open():
		return false
	if _building_interior.has_method("is_crt_view_active"):
		return bool(_building_interior.is_crt_view_active())
	return true


func export_crt_desktop_state() -> Dictionary:
	if _building_interior != null and is_instance_valid(_building_interior) and _building_interior.has_method("export_crt_desktop_state"):
		var data_any = _building_interior.export_crt_desktop_state()
		if data_any is Dictionary:
			_crt_desktop_state_cache = (data_any as Dictionary).duplicate(true)
	return _crt_desktop_state_cache.duplicate(true)


func import_crt_desktop_state(state: Dictionary) -> void:
	_crt_desktop_state_cache = state.duplicate(true)
	if _building_interior == null or not is_instance_valid(_building_interior):
		return
	if not _building_interior.has_method("import_crt_desktop_state"):
		return
	_building_interior.import_crt_desktop_state(_crt_desktop_state_cache.duplicate(true))


func is_service_sewer_profile_active() -> bool:
	if _service_interior == null:
		return false
	if not _service_interior.has_method("is_open") or not _service_interior.is_open():
		return false
	if _service_interior.has_method("is_sewer_profile_active"):
		return bool(_service_interior.is_sewer_profile_active())
	return false


func is_service_restaurant_basement_active() -> bool:
	if _service_interior == null:
		return false
	if not _service_interior.has_method("is_open") or not _service_interior.is_open():
		return false
	if _service_interior.has_method("is_restaurant_basement_active"):
		return bool(_service_interior.is_restaurant_basement_active())
	return false


## Main may take an interaction first (the distribution board while the breaker is out).
var structure_interact_override: Callable


func handle_structure_interact(structure: Node3D) -> void:
	if structure == null:
		return
	if structure_interact_override.is_valid() and bool(structure_interact_override.call(structure)):
		return
	var building_type = str(structure.get_meta("building_type", ""))
	match _module_for_building_type(building_type):
		INTERIOR_MODULE_MAIN:
			_on_crt_interact()
		INTERIOR_MODULE_TENT:
			_on_tent_interact(structure)
		INTERIOR_MODULE_CABIN:
			_on_cabin_interact(structure)
		INTERIOR_MODULE_CARAVAN:
			_on_caravan_interact(structure)
		INTERIOR_MODULE_SERVICE:
			_on_service_interact(structure)
		INTERIOR_MODULE_TRIP:
			_town_trip.interact(structure)
		INTERIOR_MODULE_STAND:
			_on_corn_stand_interact(structure)
		INTERIOR_MODULE_BOWLING:
			_on_bowling_interact(structure)
		INTERIOR_MODULE_SIGN:
			var main_n := INSTANCE.main_of(self)
			if main_n != null and main_n.has_method("open_camp_sign"):
				main_n.call("open_camp_sign")
		_:
			return


## Behind the corn stand's counter: its stations (the pot, the butter, the salt, the husking)
## with the camp beyond the counter, the books on the frame.
func _on_corn_stand_interact(structure: Node3D) -> void:
	if _corn_stand == null:
		_corn_stand = STAND_VIEW.new()
		add_child(_corn_stand)
		_corn_stand.closed.connect(func():
			_set_player_controls_enabled(true)
			INSTANCE.input(self).set_mouse_mode(Input.MOUSE_MODE_CAPTURED))
	var origin = structure.get_meta("grid_origin", null)
	var key := ""
	if origin is Vector2i:
		key = "%d:%d" % [origin.x, origin.y]
	_set_player_controls_enabled(false)
	_corn_stand.open_for(key, structure)


func open_startup_crt_view() -> void:
	if _building_interior == null:
		return
	_apply_time_to_interior(_building_interior)
	_building_interior.open_interior()
	_set_player_controls_enabled(false)
	_building_interior.call_deferred("enter_crt_view", true)


func close_main_interior_if_open() -> void:
	if _building_interior == null:
		return
	if _building_interior.has_method("is_open") and _building_interior.is_open():
		_building_interior.close_interior()


func resolve_interactable_structure(node: Node) -> Node3D:
	var structure = _resolve_structure_with_building_type(node)
	if structure == null:
		return null
	var building_type = str(structure.get_meta("building_type", ""))
	if not _building_type_has_interior(building_type):
		return null
	return structure


func get_hint_for_building_type(building_type: String) -> String:
	return _hint_for_building_type(building_type)


## The hint for this very thing (things out of the camp word theirs by their state).
func get_hint_for_structure(structure: Node3D) -> String:
	var building_type := str(structure.get_meta("building_type", ""))
	if _town_trip != null and _town_trip.handles(building_type):
		return str(_town_trip.hint_for(structure))
	var hint := _hint_for_building_type(building_type)
	# The toilets and showers get dirty with use and are cleaned inside.
	if MAINT_RULES.soils(building_type) and not hint.is_empty():
		var state = INSTANCE.core(self).get_state()
		var origin: Vector2i = structure.get_meta("grid_origin", Vector2i(-999, -999))
		var cell: Dictionary = state.grid.cells.get(origin, {}) if state != null and state.grid != null else {}
		var condition := float(cell.get("maintenance", 1.0))
		# Each toilet says its own: the door you look at, its own bowl (the user 5. 11.: both
		# doors said dirty for the one dirty bowl).
		if building_type == "toilet_block":
			condition = MAINT_RULES.side_condition(cell, "l" if _toilet_door_of(structure) == "left" else "r")
		# (Each piece in the warden's language: put together they are found by nothing.)
		if condition < MAINT_RULES.FILTHY:
			hint = tr(hint) + tr(" - filthy, clean it")
		elif condition < MAINT_RULES.DIRTY_AT:
			hint = tr(hint) + tr(" - needs cleaning")
	return hint


func _set_player_controls_enabled(enabled: bool) -> void:
	if _player != null and _player.has_method("set_controls_enabled"):
		_player.set_controls_enabled(enabled)


func _apply_time_to_interior(interior: Object) -> void:
	if interior == null:
		return
	if not _last_light.is_empty() and interior.has_method("set_daylight_profile"):
		interior.set_daylight_profile(_last_light[0], _last_light[1], _last_light[2], _last_light[3])
	if interior.has_method("set_time_state"):
		interior.set_time_state(_current_time_state)
	elif interior.has_method("set_is_day"):
		interior.set_is_day(_current_time_state != TIME_NIGHT)
	_apply_grid_power_to_interior(interior)


func _apply_grid_power_to_interior(interior: Object) -> void:
	if interior == null:
		return
	if interior.has_method("set_grid_power_available"):
		interior.set_grid_power_available(_grid_power_available)


func _apply_dynamic_light_to_interior(
	interior: Object,
	daylight_factor: float,
	sun_color: Color,
	ambient_color: Color,
	ambient_energy: float
) -> void:
	if interior == null:
		return
	if interior.has_method("is_open") and not interior.is_open():
		return
	if interior.has_method("set_daylight_profile"):
		interior.set_daylight_profile(daylight_factor, sun_color, ambient_color, ambient_energy)


func _on_crt_interact() -> void:
	if _building_interior == null:
		return
	if _building_interior.is_open() or stepping_out():
		return
	# Near the front door: the warden walks the last steps up to the door, it opens, and
	# the room takes the walk on from its doorway (the user 20. 10.: coming in as smooth as
	# going out). The camp's office is a shell with nothing in it: the walk stops short of
	# its door (the user 21. 10.: "for a moment you see the empty inside" when the eye went
	# through the shut door into it), and the frame the door transition freezes is the door.
	# From further off the room opens as it did.
	var body := _player as CharacterBody3D
	var way: Dictionary = _building_interior.walk_in_handoff() if body != null and _building_interior.has_method("walk_in_handoff") else {}
	if not way.is_empty() and Vector2(body.global_position.x - way["to"].x, body.global_position.z - way["to"].z).length() < WALK_IN_FROM_M:
		# The office stands in its shell in the camp's one world (W26): the door opens on it
		# and the walk goes on into the doorway, where the room's eye takes it on (it stopped
		# short of the shut door and the frame froze over the dark, the user 5. 11.).
		var stop: Vector3 = way["to"]
		var dist := body.global_position.distance_to(stop)
		_set_player_controls_enabled(false)
		var mask := body.collision_mask
		body.collision_mask = 0
		body.velocity = Vector3.ZERO
		var dir: Vector3 = way["dir"]
		body.rotation.y = atan2(-dir.x, -dir.z)
		body.set("_pitch", 0.0)
		body.set("_pitch_target", 0.0)
		var inner := _office_front_leaf()
		if inner != null:
			inner.visible = false
		var shell := _world_3d.find_child("MainBuilding", true, false) as Node3D if _world_3d != null else null
		var leaf := _nearest_door(shell, stop)
		if leaf != null:
			DOOR_ANIM.open(leaf, 3.0)
		INSTANCE.coop(self).send_door("office", 0, 2.6)
		_play_office_door(OFFICE_DOOR_OPEN)
		var tw := create_tween()
		_stepping_out = tw
		# A beat for the leaf to swing in, then on into the doorway.
		tw.tween_interval(0.35)
		tw.tween_property(body, "global_position", stop, clampf(dist / 2.0, 0.35, 1.1)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(body):
				body.collision_mask = mask
			_walked_in_ms = Time.get_ticks_msec()
			if inner != null and is_instance_valid(inner):
				inner.visible = true
			_enter_office(true))
		return
	_enter_office(false)


## The office's own front leaf (the room's side of the front door: reception desk_room).
func _office_front_leaf() -> Node3D:
	var desk = _building_interior.get("_desk_room") if _building_interior != null else null
	return desk.front_door() if desk != null and desk.has_method("front_door") else null


## The leaf of `structure` (door_anim's) nearest to `at`.
func _nearest_door(structure: Node3D, at: Vector3) -> MeshInstance3D:
	if structure == null:
		return null
	var best: MeshInstance3D = null
	var bd := INF
	for d in DOOR_ANIM.find_doors(structure):
		var dd := (d as Node3D).global_position.distance_to(at)
		if dd < bd:
			bd = dd
			best = d
	return best


## How near the front door (m) the warden must be for the walk up to it.
const WALK_IN_FROM_M := 4.5
## A door within this of the view's middle is the one you look at.
const DOOR_AIM_DOT := 0.8


func _enter_office(walked_in: bool) -> void:
	_apply_time_to_interior(_building_interior)
	_door_transition(true)
	if walked_in and _building_interior.has_method("open_interior_walk_in"):
		_building_interior.open_interior_walk_in()
	else:
		_building_interior.open_interior()
		if not _play_office_door(OFFICE_DOOR_OPEN) and _audio_manager != null and _audio_manager.has_method("play_door_open"):
			_audio_manager.play_door_open()
	_set_player_controls_enabled(false)


func _setup_building_interior() -> void:
	if _building_interior != null and is_instance_valid(_building_interior):
		if _building_interior.has_method("setup"):
			_building_interior.setup(_grid_manager, _building_manager, _legacy_ui_adapter, _player)
		if _building_interior.has_method("import_crt_desktop_state"):
			_building_interior.import_crt_desktop_state(_crt_desktop_state_cache.duplicate(true))
		_apply_grid_power_to_interior(_building_interior)
		return
	_building_interior = BUILDING_INTERIOR_SCRIPT.new()
	_building_interior.name = "BuildingInterior"
	_building_interior.build_later = _office_later
	# Here, not in the world: the world is drawn small and scaled up (render style),
	# and so was everything 2D in a room (its prompts, lists, close-ups) with it
	# (playtest 2026-10-17: "render scale makes the HUD huge"). Rooms have their own 3D.
	add_child(_building_interior)
	_register_interior_instance(INTERIOR_MODULE_MAIN, _building_interior)
	if not _office_later:
		_finish_building_interior()


func _finish_building_interior() -> void:
	if _building_interior.has_method("setup"):
		_building_interior.setup(_grid_manager, _building_manager, _legacy_ui_adapter, _player)
	if _building_interior.has_method("import_crt_desktop_state"):
		_building_interior.import_crt_desktop_state(_crt_desktop_state_cache.duplicate(true))
	_apply_grid_power_to_interior(_building_interior)
	_building_interior.visibility_changed.connect(_on_interior_visibility_changed)


func _on_interior_visibility_changed() -> void:
	# The title's room shown or let go (title_stage.gd): nobody was in the office, nobody
	# walks out of it (a game started from the title walked the warden out of the door,
	# with its sound, on a body the load had just freed).
	if _building_interior == null or bool(_building_interior.get("title_mode")):
		return
	if not _building_interior.is_open():
		if bool(_building_interior.get("walked_out")):
			_building_interior.set("walked_out", false)
			_play_office_door_close()
			_walk_on_out_of_office()
			return
		_play_office_door_close()
		_step_out_of(_world_3d.find_child("MainBuilding", true, false) as Node3D if _world_3d != null else null)


## Out of a room any other way (S, the bottom band, the pause menu's Go outside): no
## dissolve (playtest 18. 10.: "totally smooth"); the camp takes over at the building's
## door, the warden a step out of it facing away, walking on off the doorstep. The door
## nearest to where you went in (the toilets have two); a sewer hatch has none to walk from.
const STEP_OUT_FROM := 0.3
const STEP_OUT_TO := 1.3
const NO_STEP_OUT := ["sewer", "sewage_tank"]


var _no_step_out := false
var _stepping_out: Tween
var _walk_mask := 1


func stepping_out() -> bool:
	return _stepping_out != null and _stepping_out.is_valid() and _stepping_out.is_running()


## Out of `room` on foot (door_through): its walk to the door, the leaf opening on the camp;
## `close` shuts the room on the step. false: the caller closes it as it is.
func leave_on_foot(room: Object, structure: Node3D, close: Callable) -> bool:
	if structure == null or not is_instance_valid(structure) or stepping_out():
		return false
	var doors: Array = DOOR_ANIM.find_doors(structure)
	if doors.is_empty():
		doors = structure.find_children("TentFlap", "MeshInstance3D", true, false)
	var body := _player as Node3D
	var pick := 0
	var best := INF
	for i in doors.size():
		var d := body.global_position.distance_to((doors[i] as Node3D).global_position)
		if d < best:
			best = d
			pick = i
	var way: Dictionary = DOOR_ANIM.entry_points(structure, pick)
	return not way.is_empty() and through.leave(room, structure, way, _world_3d, close)


## Where the walk out through a door left the eye in the camp, once; INF for none.
func _through_eye() -> Vector3:
	var eye: Vector3 = through.handoff_eye
	through.handoff_eye = Vector3.INF
	return eye


## How fast that walk went at the door (walk_path Hand), once; null for none.
func _through_hand():
	var h = through.handoff
	through.handoff = null
	return h


## `from_eye`: where the room's own walk out left the eye in the camp (the caravan's
## doorway): the body starts under it, so the camp's view goes on from the same point.
func _step_out_of(structure: Node3D, from_eye := Vector3.INF, crawl := false, hand = null) -> void:
	var body := _player as CharacterBody3D
	if _no_step_out or body == null or structure == null or not is_instance_valid(structure) \
			or str(structure.get_meta("building_type", "")) in NO_STEP_OUT:
		if crawl and body != null and body.has_method("set_stance"):
			body.call("set_stance", 0)
		_set_player_controls_enabled(true)
		return
	var doors: Array = DOOR_ANIM.find_doors(structure)
	if doors.is_empty():
		doors = structure.find_children("TentFlap", "MeshInstance3D", true, false)
	var pick := 0
	var best := INF
	for i in doors.size():
		var d := body.global_position.distance_to((doors[i] as Node3D).global_position)
		if d < best:
			best = d
			pick = i
	var way: Dictionary = DOOR_ANIM.entry_points(structure, pick)
	if way.is_empty():
		if crawl and body.has_method("set_stance"):
			body.call("set_stance", 0)
		_set_player_controls_enabled(true)
		return
	var out: Vector3 = way["outside"] - way["inside"]
	out.y = 0.0
	out = out.normalized()
	var sill: Vector3 = (way["outside"] + way["inside"]) * 0.5 + (way.get("aside", Vector3.ZERO) as Vector3)
	sill.y = body.global_position.y
	if way["door"] != null:
		DOOR_ANIM.open_now(way["door"], WALK_OUT_SEC + 0.6)
	if way.get("pair") != null:
		DOOR_ANIM.open_now(way["pair"], WALK_OUT_SEC + 0.6)
	var from: Vector3 = sill + out * STEP_OUT_FROM
	var head := body.get_node_or_null("Head") as Node3D
	if from_eye.is_finite() and head != null:
		from = from_eye - Vector3(0.0, head.position.y, 0.0)
	_walk_body(body, from, sill + out * STEP_OUT_TO, out, crawl, hand)


## On hands and knees (a tent's low door): metres a second, how long the crawl out of it
## lasts, and how far through it you get up off your knees.
const CRAWL_PACE := 0.9
const CRAWL_OUT_SEC := 1.05
const CRAWL_RISE_AT := 0.5


## The body `u` (0-1) of the way from `a` to `b`, its head going with the steps of `gait`
## (walk_path's WALK or CRAWL, as the room's eye went through its door). Handed on from a
## room's walk: the steps go on from where the room's were (`phase0`) and die away by the
## end; else they fade in and out.
func _walk_at(body: Node3D, a: Vector3, b: Vector3, u: float, gait: Dictionary, phase0: float, handed: bool) -> void:
	if not is_instance_valid(body):
		return
	body.global_position = a.lerp(b, u)
	var k := clampf(u, 0.0, 1.0)
	var env := cos(k * PI * 0.5) if handed else sin(k * PI)
	var off: Array = WALK_PATH.gait_offset(gait, phase0 + a.distance_to(b) * u, env)
	body.set("gait_pos", off[0])
	body.set("gait_rot", (off[1] as Vector3) - Vector3(float(gait.get("dip", 0.0)) * env, 0.0, 0.0))


func _gait_still(body: Node3D) -> void:
	if is_instance_valid(body):
		body.set("gait_pos", Vector3.ZERO)
		body.set("gait_rot", Vector3.ZERO)


## The warden's body from `from` to `to` facing `dir`, no collisions on the way (through
## the door body, over the porch); the keys are his when he is down. `crawl`: out on his knees
## and up off them on the way (a tent). `hand` (walk_path Hand): the room's walk out was still
## going at the door; this goes on at its pace and in its stride and eases to a stand.
func _walk_body(body: CharacterBody3D, from: Vector3, to: Vector3, dir: Vector3, crawl := false, hand = null) -> void:
	var mask := body.collision_mask
	if stepping_out():
		_stepping_out.kill()
		mask = _walk_mask
	_gait_still(body)
	_walk_mask = mask
	_set_player_controls_enabled(false)
	body.global_position = from
	body.rotation.y = atan2(-dir.x, -dir.z)
	body.set("_pitch", 0.0)
	body.set("_pitch_target", 0.0)
	body.velocity = Vector3.ZERO
	body.collision_mask = 0
	var tw := create_tween()
	_stepping_out = tw
	# In a power cut as slow as the room's part of it was (reception_extras.DARK_WALK_K).
	var dark := 1.0 if _grid_power_available else 1.35
	var sec := (CRAWL_OUT_SEC if crawl else WALK_OUT_SEC) * dark
	# W held through the way out: on at a walk, no stop at the porch's foot (playtest 13. 11.:
	# "keep walking, do not stop"); else easing to a stand as before.
	var walking_on = INSTANCE.input(self).is_action_pressed("move_forward") and not crawl
	var gait: Dictionary = WALK_PATH.CRAWL if crawl else WALK_PATH.WALK
	var v0: float = float(hand.speed) if hand != null else 0.0
	var phase0: float = float(hand.phase) if hand != null else 0.0
	var handed := v0 > 0.05
	if handed:
		# At the room's pace from the first frame: a sine easing out sets off at PI/2 times
		# its mean speed (on at a walk with W, its mean is the pace).
		var dist := from.distance_to(to)
		sec = clampf((dist / v0) if walking_on else (PI * 0.5 * dist / v0), 0.25, 1.8)
	# The first frame already in its stride (the head's look down in the doorway went level
	# for a frame).
	_walk_at(body, from, to, 0.0, gait, phase0, handed)
	if body.has_method("refresh_head"):
		body.call("refresh_head")
	var m := tw.tween_method(func(u: float) -> void: _walk_at(body, from, to, u, gait, phase0, handed), 0.0, 1.0, sec)
	if not walking_on:
		m.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if handed or not crawl else Tween.EASE_IN_OUT)
	if crawl:
		# Up off the knees as the head clears the flap, still going: the head comes up on a
		# curve over the rest of the way (it sprang up in a few frames, playtest 14. 11.).
		var rise := maxf(sec * (1.0 - CRAWL_RISE_AT), 0.55)
		tw.parallel().tween_callback(func() -> void:
			if is_instance_valid(body) and body.has_method("set_stance"):
				body.call("set_stance", 0, rise)).set_delay(sec * CRAWL_RISE_AT)
	tw.tween_callback(func() -> void:
		_gait_still(body)
		if is_instance_valid(body):
			body.collision_mask = mask
			var flat := Vector3(dir.x, 0.0, dir.z).normalized()
			body.velocity = flat * float(body.get("move_speed")) if walking_on and INSTANCE.input(self).is_action_pressed("move_forward") and flat != Vector3.ZERO else Vector3.ZERO
		_set_player_controls_enabled(true)
	)


## Out of the office's front door on foot (reception_extras.go_out_front): the warden's
## body is put under the room's eye as the room closes, facing out, and walks on
## through the doorway and off the porch under it, so the camp picks the walk up where
## the room left it (playtest 18. 10.: "absolutely smooth"). Through the building's
## door body and over the porch with no collisions; the keys are his when he is down.
const WALK_OUT_SEC := 0.55


func _walk_on_out_of_office() -> void:
	var body := _player as CharacterBody3D
	var way: Dictionary = _building_interior.walk_out_handoff() if body != null else {}
	if way.is_empty():
		_set_player_controls_enabled(true)
		return
	# The camp building's own leaf is shut (the room's doorway view never showed it): the
	# eye starts right at it, and for some frames the walk out was through a door.
	var office := _world_3d.find_child("MainBuilding", true, false) as Node3D if _world_3d != null else null
	var leaf := DOOR_ANIM.find_door(office) if office != null else null
	if leaf != null:
		DOOR_ANIM.open_now(leaf, WALK_OUT_SEC + 0.6)
	_walk_body(body, way["from"], way["to"], way["dir"], false, way.get("hand"))


## The last steps up to a building's door outside, the door opening as you come, before
## its room opens (the user 20. 10.: every way in as smooth as the way out). `again` is the
## interact once there; true while walking (the caller stops), false to open now (too far
## or too near to walk, a hatch, already walked).
const WALK_UP_FROM_M := 4.0
const STEP12 = preload("res://scripts/ui/step12.gd")
const WALK_PATH = preload("res://scripts/ui/walk_path.gd")
var _walked_up_to := 0
## When the last walk in through a door ended (msec): the room opens with no dissolve.
var _walked_in_ms := -100000


## The other machines swing `structure`'s door as this machine does, when it starts to open:
## told by "in" (the warden gone in, the room up) it opened after they had walked through it (the
## user 9. 11.: "the player goes through and only then the door").
func coop_door_opens(structure: Node3D, door: Variant, seconds := 2.6) -> void:
	if not INSTANCE.coop(self).is_active() or door == null:
		return
	var pick: int = DOOR_ANIM.find_doors(structure).find(door)
	INSTANCE.coop(self).send_door(_room_key_for(structure), maxi(pick, 0), seconds)


func _walk_up_first(structure: Node3D, again: Callable, room: Object = null) -> bool:
	if structure == null or not is_instance_valid(structure):
		return false
	if _walked_up_to == structure.get_instance_id():
		_walked_up_to = 0
		return false
	var body := _player as CharacterBody3D
	if body == null or stepping_out() or str(structure.get_meta("building_type", "")) in NO_STEP_OUT:
		return false
	var doors: Array = DOOR_ANIM.find_doors(structure)
	if doors.is_empty():
		doors = structure.find_children("TentFlap", "MeshInstance3D", true, false)
	var pick := _door_in_view(doors)
	var way: Dictionary = DOOR_ANIM.entry_points(structure, pick)
	if way.is_empty():
		return false
	var into: Vector3 = way["inside"] - way["outside"]
	into.y = 0.0
	into = into.normalized()
	# Up to the door and into the doorway, the eye at the door's own plane: the hand takes
	# the handle (reach_hand.gd), the leaf swings with its weight (door_anim.open), and
	# the dark of the room is in front of you as it opens.
	var to: Vector3 = (way["outside"] as Vector3).lerp(way["inside"], 0.42) + (way.get("aside", Vector3.ZERO) as Vector3)
	to.y = body.global_position.y
	var d := Vector2(body.global_position.x - to.x, body.global_position.z - to.z).length()
	if d > WALK_UP_FROM_M or d < 0.2:
		return false
	# A tent: its door unzipped as you come, and down on your knees to it.
	if bool(way.get("duck", false)):
		set_tent_door(_room_key_for(structure), true)
		if body.has_method("set_stance"):
			body.call("set_stance", 2)
	# The room on the other side, seen through the door as it opens.
	if room != null:
		_apply_time_to_interior(room)
		through.approach(room, structure, way, _world_3d)
		_push_room_state(room, structure)
	if way["door"] != null:
		DOOR_ANIM.open(way["door"], 3.0)
	if way.get("pair") != null:
		DOOR_ANIM.open(way["pair"], 3.0)
	coop_door_opens(structure, way.get("door"))
	_set_player_controls_enabled(false)
	var mask := body.collision_mask
	body.collision_mask = 0
	body.velocity = Vector3.ZERO
	body.set("_pitch_target", 0.0)
	var yaw := body.rotation.y + wrapf(atan2(-into.x, -into.z) - body.rotation.y, -PI, PI)
	var dur := clampf(d / 2.0, 0.35, 1.0)
	var ducking := bool(way.get("duck", false))
	var tw := create_tween()
	_stepping_out = tw
	# A beat for the hand on the handle and the leaf to swing in.
	tw.tween_interval(0.4)
	if ducking:
		# Down on the knees and up to the flap on them, the head going with it.
		dur = clampf(d / CRAWL_PACE, 0.6, 1.8)
		var from_p := body.global_position
		tw.tween_method(func(u: float) -> void: _walk_at(body, from_p, to, u, WALK_PATH.CRAWL, 0.0, false), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tw.tween_property(body, "global_position", to, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(body, "rotation:y", yaw, dur * 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if room != null:
		tw.parallel().tween_property(body, "torch_fade", 0.0, dur * 0.6)
		tw.parallel().tween_callback(through.prime.bind(room)).set_delay(dur - 0.16)
	var id := structure.get_instance_id()
	tw.tween_callback(func() -> void:
		_gait_still(body)
		if is_instance_valid(body):
			body.collision_mask = mask
		_walked_up_to = id
		_walked_in_ms = Time.get_ticks_msec()
		again.call())
	return true


## Inside, the room's eye takes the last step in from the doorway to where it stands.
func _step_in(interior: Object) -> void:
	if through.coming_to(interior):
		through.step_in()
		return
	var cam := interior.get("_interior_camera") as Camera3D if interior != null else null
	if cam == null or not (interior is Node):
		return
	var at := cam.position
	cam.position = at + cam.transform.basis.z.normalized() * 0.45 + Vector3(0, 0.04, 0)
	STEP12.move(interior as Node, cam, {"position": at}, 0.42)


func _on_tent_interact(tent_node: Node) -> void:
	if _tent_interior == null:
		return
	if _tent_interior.is_open():
		return
	if _refuse_if_occupied(tent_node as Node3D, "tent"):
		return
	if _walk_up_first(tent_node as Node3D, _on_tent_interact.bind(tent_node), _tent_interior):
		return
	var level = 1
	var tent_type = str(tent_node.get_meta("building_type", "tent_1"))
	if tent_type == "tent_2":
		level = 2
	elif tent_type == "tent_3":
		level = 3
	elif tent_node.name.contains("Lv2"):
		level = 2
	elif tent_node.name.contains("Lv3"):
		level = 3
	_active_tent_node = tent_node as Node3D
	# On your knees in it (the walk up put you down already; a tent opened from right at it
	# too), so the way out crawls from the eye's height in it.
	if _player != null and _player.has_method("set_stance"):
		_player.call("set_stance", 2)
	_apply_time_to_interior(_tent_interior)
	_door_transition(true)
	_tent_interior.open_tent(level)
	_step_in(_tent_interior)
	_sync_tent_guest_visuals()
	_push_room_state(_tent_interior, _active_tent_node)
	_set_player_controls_enabled(false)


func _setup_tent_interior() -> void:
	if _tent_interior != null and is_instance_valid(_tent_interior):
		_apply_grid_power_to_interior(_tent_interior)
		return
	_tent_interior = TENT_INTERIOR_SCRIPT.new()
	_tent_interior.name = "TentInterior"
	# Here, not in the world: the world is drawn small and scaled up (render style),
	# and so was everything 2D in a room (its prompts, lists, close-ups) with it
	# (playtest 2026-10-17: "render scale makes the HUD huge"). Rooms have their own 3D.
	add_child(_tent_interior)
	_register_interior_instance(INTERIOR_MODULE_TENT, _tent_interior)
	_prime_view(_tent_interior)
	if _tent_interior.has_signal("request_close"):
		_tent_interior.request_close.connect(_on_tent_closed)
	if _tent_interior.has_signal("request_upgrade"):
		_tent_interior.request_upgrade.connect(_on_tent_upgrade_requested)
	if _tent_interior.has_signal("room_task_completed"):
		_tent_interior.room_task_completed.connect(func(task_id: String): _on_room_task_completed(_tent_interior, _active_tent_node, task_id))
	_apply_grid_power_to_interior(_tent_interior)


func _setup_caravan_interior() -> void:
	if _caravan_interior != null and is_instance_valid(_caravan_interior):
		_apply_grid_power_to_interior(_caravan_interior)
		return
	_caravan_interior = CARAVAN_INTERIOR_SCRIPT.new()
	_caravan_interior.name = "CaravanInterior"
	add_child(_caravan_interior)
	_register_interior_instance(INTERIOR_MODULE_CARAVAN, _caravan_interior)
	_prime_view(_caravan_interior)
	_caravan_interior.request_close.connect(_on_caravan_closed)
	_caravan_interior.request_upgrade.connect(_on_caravan_upgrade_requested)
	_caravan_interior.room_task_completed.connect(func(task_id: String): _on_room_task_completed(_caravan_interior, _active_caravan_node, task_id))
	_apply_grid_power_to_interior(_caravan_interior)


func _on_caravan_interact(caravan_node: Node) -> void:
	if _caravan_interior == null or _caravan_interior.is_open():
		return
	if _refuse_if_occupied(caravan_node as Node3D, "caravan"):
		return
	if _walk_up_first(caravan_node as Node3D, _on_caravan_interact.bind(caravan_node), _caravan_interior):
		return
	var t := str(caravan_node.get_meta("building_type", "caravan_1"))
	var level := clampi(int(t.right(1)), 1, 3)
	_active_caravan_node = caravan_node as Node3D
	_apply_time_to_interior(_caravan_interior)
	_door_transition(true)
	# The room takes the walk on from the doorstep: up the step, down the van (the camp
	# walked you up to the door and opened it), from your very eye in the doorway when you
	# walked up to it (door_through).
	var on_foot: bool = through.coming_to(_caravan_interior)
	_caravan_interior.open_caravan(level, not on_foot)
	if on_foot:
		_step_in(_caravan_interior)
	call_deferred("_restore_curtains")
	_push_room_state(_caravan_interior, _active_caravan_node)
	if not on_foot and _audio_manager != null and _audio_manager.has_method("play_door_open"):
		_audio_manager.play_door_open()
	_set_player_controls_enabled(false)


func _on_caravan_closed() -> void:
	var was: Node3D = _active_caravan_node
	_active_caravan_node = null
	_play_door_close()
	var eye: Vector3 = _caravan_interior.handoff_eye
	_caravan_interior.handoff_eye = Vector3.INF
	var hand = _caravan_interior.get("handoff")
	_caravan_interior.set("handoff", null)
	_step_out_of(was, eye, false, hand)


func _on_caravan_upgrade_requested() -> void:
	var caravan = _active_caravan_node
	if caravan == null or not is_instance_valid(caravan) or _economy_manager == null:
		return
	var origin = caravan.get_meta("grid_origin", Vector2i(-1, -1))
	var current_type = str(caravan.get_meta("building_type", "caravan_1"))
	var next_type := {"caravan_1": "caravan_2", "caravan_2": "caravan_3"}.get(current_type, "") as String
	if next_type == "":
		_pending_upgrade_context.clear()
		_open_upgrade_menu("Caravan: Max Level", "This caravan is already Lv3.", "MAX", false)
		return
	var cost = max(30, _economy_manager.get_cost(next_type) - _economy_manager.get_cost(current_type))
	_pending_upgrade_context = {"mode": "replace", "origin": origin, "old_type": current_type, "new_type": next_type, "cost": cost}
	# What the next one brings (the balance of 21. 10.: the families' lodging; warm
	# on a frost night only with the heater of Lv3).
	var desc := "The bunk at the end: a third bed. The big striped awning with a table and two chairs out front. Families love a bunk."
	if next_type == "caravan_3":
		desc = "The top bunk: a fourth bed. A gas heater: warm on frost nights. The telly, flowers and fairy lights."
	_open_upgrade_menu("Caravan: Upgrade", desc, "$%d" % cost, _economy_manager.get_money() >= cost)


## Into the bowling alley: its hall (scripts/bowling/bowling_interior.gd) with its key.
func _on_bowling_interact(structure: Node3D) -> void:
	if _bowling_interior == null or _bowling_interior.is_open():
		return
	if _walk_up_first(structure, _on_bowling_interact.bind(structure), _bowling_interior):
		return
	var origin = structure.get_meta("grid_origin", null)
	var bkey := "%d:%d" % [origin.x, origin.y] if origin is Vector2i else ""
	_active_bowling_node = structure
	_apply_time_to_interior(_bowling_interior)
	_door_transition(true)
	var on_foot: bool = through.coming_to(_bowling_interior)
	_bowling_interior.open_bowling(bkey)
	_step_in(_bowling_interior)
	if not on_foot and _audio_manager != null and _audio_manager.has_method("play_door_open"):
		_audio_manager.play_door_open()
	_set_player_controls_enabled(false)


func _setup_bowling_interior() -> void:
	if _bowling_interior != null and is_instance_valid(_bowling_interior):
		_apply_grid_power_to_interior(_bowling_interior)
		return
	_bowling_interior = BOWLING_INTERIOR_SCRIPT.new()
	_bowling_interior.name = "BowlingInterior"
	add_child(_bowling_interior)
	_register_interior_instance(INTERIOR_MODULE_BOWLING, _bowling_interior)
	_bowling_interior.request_close.connect(_on_bowling_closed)
	_apply_grid_power_to_interior(_bowling_interior)


func _on_bowling_closed() -> void:
	var was: Node3D = _active_bowling_node
	_active_bowling_node = null
	_play_door_close()
	_step_out_of(was, _through_eye(), false, _through_hand())


func _on_tent_closed() -> void:
	if _tent_interior != null and _tent_interior.has_method("set_guest_occupants"):
		_tent_interior.set_guest_occupants([])
	var was: Node3D = _active_tent_node
	_active_tent_node = null
	# Out on your knees and up off them outside (_walk_body).
	_step_out_of(was, _through_eye(), true, _through_hand())


func _setup_cabin_interior() -> void:
	if _cabin_interior != null and is_instance_valid(_cabin_interior):
		_apply_grid_power_to_interior(_cabin_interior)
		return
	_cabin_interior = CABIN_INTERIOR_SCRIPT.new()
	_cabin_interior.name = "CabinInterior"
	_cabin_interior.levels_later = _cabin_levels_later
	# Here, not in the world: the world is drawn small and scaled up (render style),
	# and so was everything 2D in a room (its prompts, lists, close-ups) with it
	# (playtest 2026-10-17: "render scale makes the HUD huge"). Rooms have their own 3D.
	add_child(_cabin_interior)
	_register_interior_instance(INTERIOR_MODULE_CABIN, _cabin_interior)
	_prime_view(_cabin_interior)
	if _cabin_interior.has_signal("request_close"):
		_cabin_interior.request_close.connect(_on_cabin_closed)
	if _cabin_interior.has_signal("request_upgrade"):
		_cabin_interior.request_upgrade.connect(_on_cabin_upgrade_requested)
	if _cabin_interior.has_signal("room_task_completed"):
		_cabin_interior.room_task_completed.connect(func(task_id: String): _on_room_task_completed(_cabin_interior, _active_cabin_node, task_id))
	_apply_grid_power_to_interior(_cabin_interior)


func _on_cabin_interact(cabin_node: Node) -> void:
	if _cabin_interior == null:
		return
	if _cabin_interior.is_open():
		return
	if _refuse_if_occupied(cabin_node as Node3D, "cabin"):
		return
	if _walk_up_first(cabin_node as Node3D, _on_cabin_interact.bind(cabin_node), _cabin_interior):
		return
	var level = 1
	var cabin_type = str(cabin_node.get_meta("building_type", "cabin_1"))
	if cabin_type == "cabin_2":
		level = 2
	elif cabin_type == "cabin_3":
		level = 3
	elif cabin_type == "cabin":
		level = 1
	elif cabin_node.name.contains("Lv2"):
		level = 2
	elif cabin_node.name.contains("Lv3"):
		level = 3
	_active_cabin_node = cabin_node as Node3D
	_apply_time_to_interior(_cabin_interior)
	if _cabin_interior.has_method("set_world_anchor"):
		_cabin_interior.set_world_anchor(_active_cabin_node)
	_door_transition(true)
	var on_foot: bool = through.coming_to(_cabin_interior)
	_cabin_interior.open_cabin(level)
	_step_in(_cabin_interior)
	call_deferred("_restore_curtains")
	_sync_cabin_guest_visuals()
	_push_room_state(_cabin_interior, _active_cabin_node)
	if not on_foot and _audio_manager != null and _audio_manager.has_method("play_door_open"):
		_audio_manager.play_door_open()
	_set_player_controls_enabled(false)


func _on_cabin_closed() -> void:
	if _cabin_interior != null and _cabin_interior.has_method("set_guest_occupants"):
		_cabin_interior.set_guest_occupants([])
	var was: Node3D = _active_cabin_node
	_active_cabin_node = null
	_play_door_close()
	_step_out_of(was, _through_eye(), false, _through_hand())


## Room preparation: the interior shows the mess for what is not done yet.
func _room_key_for(structure: Node3D) -> String:
	if structure == null or not is_instance_valid(structure):
		return ""
	# (A door out of the camp: Liblice's, town_trip.door_node.)
	if structure.has_meta("door_key"):
		return str(structure.get_meta("door_key"))
	# (get_meta with a default still complains when the key is missing.)
	if not structure.has_meta("grid_origin"):
		return ""
	var origin_any = structure.get_meta("grid_origin")
	if not (origin_any is Vector2i):
		return ""
	return "%d:%d" % [(origin_any as Vector2i).x, (origin_any as Vector2i).y]


## A room with guests checked in is theirs: you knock, somebody answers, you stay out.
func _refuse_if_occupied(structure: Node3D, kind: String) -> bool:
	var key := _room_key_for(structure)
	if key.is_empty() or GuestManager == null:
		return false
	if not bool(INSTANCE.guests(self).get_room_state(key).get("occupied", false)):
		return false
	var knock := AudioStreamPlayer3D.new()
	knock.stream = load(KNOCK_SFX)
	knock.unit_size = 4.0
	add_child(knock)
	knock.global_position = structure.global_position + Vector3(0, 1.2, 0)
	knock.finished.connect(knock.queue_free)
	knock.play()
	# The complaint's mark leads here when the noisy lot are in: the knock is the word with them.
	var de = INSTANCE.main_of(self).get("_day_events") if INSTANCE.main_of(self) != null else null
	if de != null and de.has_method("on_knocked") and bool(de.on_knocked(key)):
		return true
	var replies := ["\"Occupied!\"", "\"We're asleep!\"", "\"Come back later.\"", "\"Who is it?\""]
	# Each whole, looked up (the kind put into "The %s is taken. %s" stayed English, and
	# a Czech room is of its own gender: the playtest of 4. 11., "check the messages").
	var taken: String = {"cabin": "The cabin is taken.", "tent": "The tent is taken.", "caravan": "The caravan is taken."}.get(kind, "The room is taken.")
	notice.emit("%s %s" % [tr(taken), tr(replies[randi() % replies.size()])], 1)
	return true


func _push_room_state(interior: Object, structure: Node3D) -> void:
	var key := _room_key_for(structure)
	if interior == null or key.is_empty() or not interior.has_method("set_room"):
		return
	interior.set_room(INSTANCE.guests(self).get_room_state(key))


func _on_room_task_completed(interior: Object, structure: Node3D, task_id: String) -> void:
	var key := _room_key_for(structure)
	if key.is_empty():
		return
	var was_ready := str(INSTANCE.guests(self).get_room_state(key).get("status", "")) == "ready"
	INSTANCE.guests(self).complete_room_task(key, task_id)
	# Co-op: done here at once, and for real in the host's camp (which sends it back).
	INSTANCE.coop(self).send_room_task(key, task_id)
	var room: Dictionary = INSTANCE.guests(self).get_room_state(key)
	interior.set_room(room)
	if not was_ready and str(room.get("status", "")) == "ready" and interior.has_method("play_room_ready"):
		interior.play_room_ready()


func _setup_service_interior() -> void:
	if _service_interior != null and is_instance_valid(_service_interior):
		_apply_grid_power_to_interior(_service_interior)
		return
	_service_interior = _service_room(SERVICE_INTERIOR_SCRIPT.KINDS[0])


## The room of `kind` (service_interior.KINDS), built the first time it is wanted and kept.
func _service_room(kind: String) -> Node:
	var room = _service_rooms.get(kind)
	if room != null and is_instance_valid(room):
		return room
	room = SERVICE_INTERIOR_SCRIPT.new()
	room.kind = kind
	room.name = "ServiceInterior_" + kind
	# Here, not in the world: the world is drawn small and scaled up (render style),
	# and so was everything 2D in a room (its prompts, lists, close-ups) with it
	# (playtest 2026-10-17: "render scale makes the HUD huge"). Rooms have their own 3D.
	add_child(room)
	_service_rooms[kind] = room
	_register_interior_instance(INTERIOR_MODULE_SERVICE + ":" + kind, room)
	if room.has_signal("request_close"):
		room.request_close.connect(_on_service_closed)
	if room.has_signal("request_repair"):
		room.request_repair.connect(_on_service_repair_requested)
	_apply_grid_power_to_interior(room)
	_apply_time_to_interior(room)
	# Only the first service room warms its view under the loading card (_tick_eyes).
	var vp := room.get("_viewport") as SubViewport
	if _service_rooms.size() == 1:
		_prime_view(room)
	elif vp != null:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return room


## The room you are in or going into, the building's kind's.
func _use_service_room(building_type: String) -> void:
	_service_interior = _service_room(SERVICE_INTERIOR_SCRIPT.profile_for(building_type))


## A business or service room open now (null none).
func _open_service_room():
	for room in _service_rooms.values():
		if room != null and is_instance_valid(room) and room.is_open():
			return room
	return null


func _on_service_interact(service_node: Node) -> void:
	if _open_service_room() != null:
		return
	var structure = _resolve_service_structure(service_node)
	if structure == null:
		return
	var building_type = str(structure.get_meta("building_type", ""))
	if not _is_supported_service_building_type(building_type):
		return
	_use_service_room(building_type)
	if _walk_up_first(structure as Node3D, _on_service_interact.bind(service_node), _service_interior):
		return
	_active_service_node = structure
	_apply_time_to_interior(_service_interior)
	if building_type == "toilet_block" and "toilet_entry" in _service_interior:
		_service_interior.toilet_entry = _toilet_door_of(structure as Node3D)
	_door_transition(true)
	var on_foot: bool = through.coming_to(_service_interior)
	_service_interior.open_service(building_type)
	if on_foot:
		through.step_in()
	if _service_interior.has_method("set_upkeep_target"):
		_service_interior.set_upkeep_target(structure.get_meta("grid_origin", Vector2i(-999, -999)), building_type)
	call_deferred("_restore_curtains")
	if _service_interior.has_method("set_sewer_broken"):
		var origin: Vector2i = structure.get_meta("grid_origin", Vector2i(-999, -999))
		var state = INSTANCE.core(self).get_state() if CoreRoot != null else null
		_service_interior.set_sewer_broken(state != null and state.failures.has("%d:%d" % [origin.x, origin.y]))
	if not on_foot and _audio_manager != null and _audio_manager.has_method("play_door_open"):
		_audio_manager.play_door_open()
	_set_player_controls_enabled(false)
	_tell_the_place(structure)


## A business you walk into says how it stands (Richard 8. 11.: "the more complex things by
## visiting the businesses"): today's sales and what is running out, a line on the feed;
## the rest is in its books on the counter.
func _tell_the_place(structure: Node) -> void:
	var origin = structure.get_meta("grid_origin", null)
	var main := INSTANCE.main_of(self)
	var hud = main.get("_hud_manager") if main != null else null
	if not (origin is Vector2i) or hud == null:
		return
	var s: Dictionary = BUSINESS_RUNTIME.site("%d:%d" % [origin.x, origin.y])
	if s.is_empty():
		return
	var kind := str(s.get("kind", ""))
	var today: Dictionary = s.get("today", {})
	var line: String = LANG.f("Today: %d sold, $%d.", [int(today.get("sold", 0)), int(today.get("takings", 0))])
	var goods: Dictionary = BIZ_RULES_M.goods(kind)
	for g in goods:
		if BIZ_RULES_M.kept(kind, g) and BIZ_RULES_M.is_low(kind, g, int((s.get("stock", {}) as Dictionary).get(g, 0))):
			line += " " + LANG.f("Low: %s", tr(str((goods[g] as Dictionary).get("label", ""))))
			break
	hud.push_status(line, 0, "biz_visit")


## The toilet block has a door per stall (building_models._toilets): the one you look at,
## left or right as seen from its front.
func _toilet_door_of(structure: Node3D) -> String:
	var p := _player as Node3D
	if structure == null or p == null:
		return "left"
	var doors: Array = DOOR_ANIM.find_doors(structure)
	if doors.is_empty():
		return "left" if structure.to_local(p.global_position).x < 0.0 else "right"
	var door := doors[_door_in_view(doors)] as Node3D
	return "left" if structure.to_local(door.global_position).x < 0.0 else "right"


## Which of a building's `doors` you mean: the one in the middle of your view; the nearest
## when you look at none of them.
func _door_in_view(doors: Array) -> int:
	var p := _player as Node3D
	if p == null or doors.is_empty():
		return 0
	var cam := p.get("_camera") as Camera3D
	var pick := 0
	var best := INF
	for i in doors.size():
		var dd := p.global_position.distance_to((doors[i] as Node3D).global_position)
		if dd < best:
			best = dd
			pick = i
	if cam == null or doors.size() < 2:
		return pick
	var fwd := -cam.global_basis.z
	var aim := DOOR_AIM_DOT
	for i in doors.size():
		var dot := ((doors[i] as Node3D).global_position - cam.global_position).normalized().dot(fwd)
		if dot > aim:
			aim = dot
			pick = i
	return pick


func _on_service_closed() -> void:
	var was: Node3D = _active_service_node as Node3D
	_active_service_node = null
	_play_door_close()
	_step_out_of(was, _through_eye(), false, _through_hand())


func _on_service_repair_requested() -> void:
	if _active_service_node == null or not is_instance_valid(_active_service_node):
		return
	if not _active_service_node.has_meta("grid_origin"):
		return
	var coord = _active_service_node.get_meta("grid_origin", Vector2i.ZERO)
	var building_type = str(_active_service_node.get_meta("building_type", ""))
	if building_type == "water_pump" or building_type == "sewage_tank":
		building_type = "sewer"
	var is_sewer_service = (building_type == "sewer")
	if not is_sewer_service:
		if _economy_manager == null or not _economy_manager.has_method("has_failed_utility_at"):
			return
		if not _economy_manager.has_failed_utility_at(coord):
			return
	if _service_interior != null and _service_interior.is_open():
		# Straight into the repair: no walk out of the door under it.
		_no_step_out = true
		_service_interior.close_service()
		_no_step_out = false
	service_repair_requested.emit(coord, building_type)


func _build_interior_assignment_lookup() -> void:
	_interior_module_lookup.clear()
	_interior_hint_lookup.clear()
	for assignment in INTERIOR_ASSIGNMENTS:
		var module_id = str(assignment.get("module_id", ""))
		if module_id == "":
			continue
		var default_hint = str(assignment.get("hint", ""))
		var custom_hints: Dictionary = assignment.get("hints", {})
		var building_types: Array = assignment.get("building_types", [])
		for raw_type in building_types:
			var canonical_type = _canonical_building_type(str(raw_type))
			if canonical_type == "":
				continue
			_interior_module_lookup[canonical_type] = module_id
			var custom_hint = default_hint
			if custom_hints.has(canonical_type):
				custom_hint = str(custom_hints[canonical_type])
			_interior_hint_lookup[canonical_type] = custom_hint


func _register_interior_instance(module_id: String, interior: Object) -> void:
	if module_id == "" or interior == null:
		return
	_interior_instances[module_id] = interior


func _get_registered_interior_nodes() -> Array:
	return _interior_instances.values()


func _canonical_building_type(building_type: String) -> String:
	var normalized = building_type.strip_edges()
	if normalized == "tent":
		return "tent_1"
	if normalized == "cabin":
		return "cabin_1"
	if normalized == "water_pump" or normalized == "sewage_tank":
		return "sewer"
	return normalized


func _module_for_building_type(building_type: String) -> String:
	var canonical_type = _canonical_building_type(building_type)
	if canonical_type == "":
		return ""
	if _town_trip != null and _town_trip.handles(canonical_type):
		return INTERIOR_MODULE_TRIP
	if not _interior_module_lookup.has(canonical_type):
		return ""
	return str(_interior_module_lookup[canonical_type])


func _hint_for_building_type(building_type: String) -> String:
	var canonical_type = _canonical_building_type(building_type)
	if canonical_type == "":
		return ""
	if not _interior_hint_lookup.has(canonical_type):
		return ""
	return str(_interior_hint_lookup[canonical_type])


func _building_type_has_interior(building_type: String) -> bool:
	return _module_for_building_type(building_type) != ""


func _resolve_structure_with_building_type(node: Node) -> Node3D:
	var current = node
	while current != null:
		if current is Node3D and current.has_meta("building_type"):
			return current as Node3D
		current = current.get_parent()
	return null


func _setup_building_upgrade_menu() -> void:
	if _building_upgrade_menu != null and is_instance_valid(_building_upgrade_menu):
		return
	_building_upgrade_menu = BUILDING_UPGRADE_MENU_SCRIPT.new()
	_building_upgrade_menu.name = "BuildingUpgradeMenu"
	add_child(_building_upgrade_menu)
	if _building_upgrade_menu.has_signal("upgrade_confirmed"):
		_building_upgrade_menu.upgrade_confirmed.connect(_on_upgrade_confirmed)
	if _building_upgrade_menu.has_signal("menu_closed"):
		_building_upgrade_menu.menu_closed.connect(_on_upgrade_menu_closed)


func _setup_guest_dialog() -> void:
	if _guest_dialog != null and is_instance_valid(_guest_dialog):
		return
	_guest_dialog = GUEST_DIALOG_SCRIPT.new()
	_guest_dialog.name = "GuestDialog"
	add_child(_guest_dialog)
	if _guest_dialog.has_signal("dialog_closed"):
		_guest_dialog.dialog_closed.connect(_on_guest_dialog_closed)


func _on_guest_dialog_closed() -> void:
	_set_player_controls_enabled(true)
	INSTANCE.input(self).set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_tent_upgrade_requested() -> void:
	var tent = _active_tent_node
	if tent == null or not is_instance_valid(tent):
		return
	if _economy_manager == null:
		return
	var origin = tent.get_meta("grid_origin", Vector2i(-1, -1))
	var current_type = str(tent.get_meta("building_type", "tent_1"))
	var next_type = ""
	match current_type:
		"tent_1":
			next_type = "tent_2"
		"tent_2":
			next_type = "tent_3"
		_:
			next_type = ""

	if current_type == "tent_3":
		_pending_upgrade_context.clear()
		_open_upgrade_menu("Tent: Max Level", "This tent is already Lv3. No further upgrade available.", "MAX", false)
		return

	if next_type == "":
		_pending_upgrade_context.clear()
		_open_upgrade_menu("Tent: Upgrade", "Invalid tent level.", "N/A", false)
		return

	var cost = max(20, _economy_manager.get_cost(next_type) - _economy_manager.get_cost(current_type))
	_pending_upgrade_context = {
		"mode": "replace",
		"origin": origin,
		"old_type": current_type,
		"new_type": next_type,
		"cost": cost,
	}
	var can_pay = _economy_manager.get_money() >= cost
	var desc = "Upgrade %s -> %s (better comfort + capacity)." % [_economy_manager.get_label(current_type), _economy_manager.get_label(next_type)]
	_open_upgrade_menu("Tent: Upgrade", desc, "$%d" % cost, can_pay)


func _on_cabin_upgrade_requested() -> void:
	var cabin = _active_cabin_node
	if cabin == null or not is_instance_valid(cabin):
		return
	if _economy_manager == null:
		return
	var origin = cabin.get_meta("grid_origin", Vector2i(-1, -1))
	var current_type = str(cabin.get_meta("building_type", "cabin_1"))
	if current_type == "cabin":
		current_type = "cabin_1"
	var next_type = ""
	match current_type:
		"cabin_1":
			next_type = "cabin_2"
		"cabin_2":
			next_type = "cabin_3"
		_:
			next_type = ""

	if current_type == "cabin_3":
		_pending_upgrade_context.clear()
		_open_upgrade_menu("Cabin: Max Level", "This cabin is already Lv3. No further upgrade available.", "MAX", false)
		return

	if next_type == "":
		_pending_upgrade_context.clear()
		_open_upgrade_menu("Cabin: Upgrade", "Invalid cabin level.", "N/A", false)
		return

	var cost = max(30, _economy_manager.get_cost(next_type) - _economy_manager.get_cost(current_type))
	_pending_upgrade_context = {
		"mode": "replace",
		"origin": origin,
		"old_type": current_type,
		"new_type": next_type,
		"cost": cost,
	}
	var can_pay = _economy_manager.get_money() >= cost
	var desc = "Upgrade %s -> %s (bigger comfort + capacity)." % [_economy_manager.get_label(current_type), _economy_manager.get_label(next_type)]
	_open_upgrade_menu("Cabin: Upgrade", desc, "$%d" % cost, can_pay)


func _open_upgrade_menu(title_text: String, desc_text: String, cost_text: String, enabled: bool) -> void:
	# Not until the camp is rated well enough on Goggle.
	var need := _upgrade_locked(str(_pending_upgrade_context.get("new_type", "")))
	if need > 0.0:
		_pending_upgrade_context.clear()
		cost_text = LANG.f("UPGRADE AT %d GUESTS", int(need))
		enabled = false
	if _building_upgrade_menu == null:
		return
	var room: Node = null
	for r in [_tent_interior, _cabin_interior, _caravan_interior]:
		if r != null and is_instance_valid(r) and r.has_method("is_open") and r.is_open():
			room = r
			break
	_building_upgrade_menu.open_menu(title_text, desc_text, cost_text, enabled, room)
	INSTANCE.input(self).set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_upgrade_confirmed() -> void:
	if _pending_upgrade_context.is_empty():
		if _building_upgrade_menu != null:
			_building_upgrade_menu.close_menu()
		return
	if _economy_manager == null:
		if _building_upgrade_menu != null:
			_building_upgrade_menu.close_menu()
		return

	var mode = str(_pending_upgrade_context.get("mode", ""))
	var cost = int(_pending_upgrade_context.get("cost", 0))
	# Co-op: bought in the host's camp (the new building comes back as a fact).
	if INSTANCE.coop(self).is_client():
		INSTANCE.coop(self).send_request("upgrade", [_pending_upgrade_context.duplicate()])
		if _building_upgrade_menu != null:
			_building_upgrade_menu.close_menu()
		return
	if not _economy_manager.has_method("spend_money") or not _economy_manager.spend_money(cost):
		if _building_upgrade_menu != null:
			_building_upgrade_menu.close_menu()
		return
	INSTANCE.core(self).actions.note_camp("invest", int(cost))

	if mode == "replace":
		var origin = _pending_upgrade_context.get("origin", Vector2i.ZERO)
		var old_type = str(_pending_upgrade_context.get("old_type", ""))
		var new_type = str(_pending_upgrade_context.get("new_type", ""))
		_handle_replace_upgrade(origin, old_type, new_type, cost)
	elif mode == "comfort":
		var origin_c = _pending_upgrade_context.get("origin", Vector2i.ZERO)
		var comfort_delta = float(_pending_upgrade_context.get("comfort_delta", 0.15))
		_economy_manager.upgrade_comfort(origin_c, comfort_delta)

	if _building_upgrade_menu != null:
		_building_upgrade_menu.close_menu()


## The next level of a lodging (tent, cabin, caravan), or "" at the top.
const NEXT_LEVEL := {"tent_1": "tent_2", "tent_2": "tent_3", "cabin": "cabin_2", "cabin_1": "cabin_2", "cabin_2": "cabin_3", "caravan_1": "caravan_2", "caravan_2": "caravan_3"}
## The least an upgrade costs, by kind (the brochures' own floors).
const UPGRADE_FLOOR := {"tent": 20, "cabin": 30, "caravan": 30}


## Builder's map: what upgrading the lodging at `origin` would be ({} if it cannot be).
## The same rule and price as the brochure in the room.
func map_upgrade_offer(origin: Vector2i, current_type: String) -> Dictionary:
	if _economy_manager == null:
		return {}
	var cur := "cabin_1" if current_type == "cabin" else current_type
	var next := str(NEXT_LEVEL.get(cur, ""))
	if next == "":
		return {"max": true, "old_type": cur}
	var floor_cost := int(UPGRADE_FLOOR.get(cur.get_slice("_", 0), 20))
	var cost: int = max(floor_cost, _economy_manager.get_cost(next) - _economy_manager.get_cost(cur))
	return {"mode": "replace", "origin": origin, "old_type": cur, "new_type": next, "cost": cost,
		"label": str(_economy_manager.get_label(next)), "locked": _upgrade_locked(next)}


## An upgrade to `new_type` waits for the camp's Goggle rating (scripts/reviews/goggle.gd):
## the guests in the camp it needs, or 0.0 when it is open.
func _upgrade_locked(new_type: String) -> float:
	var main := INSTANCE.main_of(self) if get_tree() != null else null
	var g = main.get("_goggle") if main != null else null
	if g == null:
		return 0.0
	var lvl := new_type.get_slice("_", 1)
	if lvl != "2" and lvl != "3":
		return 0.0
	var item := "upgrade:" + lvl
	if g.unlocked(item):
		return 0.0
	return float(g.TIERS[g.tier_of(item)]["guests"])


## Builder's map: buy the upgrade there and then. False if it could not be paid or done.
func map_upgrade(origin: Vector2i, current_type: String) -> bool:
	var offer := map_upgrade_offer(origin, current_type)
	if offer.is_empty() or bool(offer.get("max", false)) or float(offer.get("locked", 0.0)) > 0.0:
		return false
	if INSTANCE.coop(self).is_client():
		INSTANCE.coop(self).send_request("upgrade", [offer.duplicate()])
		return true
	if not _economy_manager.has_method("spend_money") or not _economy_manager.spend_money(int(offer["cost"])):
		return false
	INSTANCE.core(self).actions.note_camp("invest", int(offer["cost"]))
	# The replace points the open room at the new building; from the map no room is
	# open on it, so whatever was open stays as it was.
	var keep := [_active_tent_node, _active_cabin_node, _active_caravan_node]
	_handle_replace_upgrade(origin, str(offer["old_type"]), str(offer["new_type"]), int(offer["cost"]))
	_active_tent_node = keep[0]
	_active_cabin_node = keep[1]
	_active_caravan_node = keep[2]
	return true


## The host: the other warden bought an upgrade (the menu's context, as it was there).
func coop_upgrade(ctx: Dictionary) -> void:
	if _economy_manager == null or not _economy_manager.has_method("spend_money"):
		return
	var cost := int(ctx.get("cost", 0))
	if not _economy_manager.spend_money(cost):
		return
	INSTANCE.core(self).actions.note_camp("invest", cost)
	match str(ctx.get("mode", "")):
		"replace":
			_handle_replace_upgrade(ctx.get("origin", Vector2i.ZERO), str(ctx.get("old_type", "")), str(ctx.get("new_type", "")), cost)
		"comfort":
			_economy_manager.upgrade_comfort(ctx.get("origin", Vector2i.ZERO), float(ctx.get("comfort_delta", 0.15)))


func _handle_replace_upgrade(origin: Vector2i, old_type: String, new_type: String, cost: int) -> void:
	if _grid_manager == null or _building_manager == null or _economy_manager == null:
		_refund_upgrade_cost(cost)
		return
	if not _building_manager.has_method("place_building_at"):
		_refund_upgrade_cost(cost)
		return

	var tile = _grid_manager.get_tile(origin)
	if tile == null or not tile.occupied or tile.occupant == null:
		_refund_upgrade_cost(cost)
		return

	var root = _resolve_failed_utility_structure(tile.occupant)
	var preserved_rotation := 0
	if root != null:
		preserved_rotation = wrapi(int(root.get_meta("build_rotation", 0)), 0, 4)

	if not _building_manager.remove_structure(tile.occupant):
		_refund_upgrade_cost(cost)
		return
	var placed_ok = _building_manager.place_building_at(origin, new_type, preserved_rotation)
	if not placed_ok:
		_building_manager.place_building_at(origin, old_type, preserved_rotation)
		_refund_upgrade_cost(cost)
		return

	# The core grid is what guests, rooms and saves read: it must know the new type.
	if CoreRoot != null and INSTANCE.core(self).actions != null:
		INSTANCE.core(self).actions.retype_building(origin, new_type)
	# Co-op: the other warden's camp gets the same upgrade.
	INSTANCE.coop(self).send_fact("upgrade", [origin, old_type, new_type])
	var removed_registered = _economy_manager.unregister_building_at(origin, old_type)
	if not removed_registered and old_type == "cabin_1":
		_economy_manager.unregister_building_at(origin, "cabin")
	_economy_manager.register_building(new_type, origin)

	var updated_tile = _grid_manager.get_tile(origin)
	if updated_tile != null and updated_tile.occupied and updated_tile.occupant != null:
		var updated_node = _resolve_failed_utility_structure(updated_tile.occupant) as Node3D
		if updated_node != null:
			updated_node.set_meta("build_rotation", preserved_rotation)
			updated_node.rotation.y = deg_to_rad(float(preserved_rotation) * 90.0)
			if new_type.begins_with("tent_"):
				_active_tent_node = updated_node
			elif new_type.begins_with("cabin_"):
				_active_cabin_node = updated_node
			elif new_type.begins_with("caravan_"):
				_active_caravan_node = updated_node

	_refresh_upgraded_interior_state(new_type)


func _refresh_upgraded_interior_state(new_type: String) -> void:
	if new_type.begins_with("tent_") and _tent_interior != null and _tent_interior.is_open():
		var upgraded_level = clampi(int(new_type.get_slice("_", 1)), 1, 3)
		_apply_time_to_interior(_tent_interior)
		_tent_interior.open_tent(upgraded_level)
	if new_type.begins_with("caravan_") and _caravan_interior != null and _caravan_interior.is_open():
		_apply_time_to_interior(_caravan_interior)
		_caravan_interior.open_caravan(clampi(int(new_type.get_slice("_", 1)), 1, 3))
		_push_room_state(_caravan_interior, _active_caravan_node)
	if new_type.begins_with("cabin_") and _cabin_interior != null and _cabin_interior.is_open():
		var upgraded_cabin_level = clampi(int(new_type.get_slice("_", 1)), 1, 3)
		_apply_time_to_interior(_cabin_interior)
		_cabin_interior.open_cabin(upgraded_cabin_level)


func _refund_upgrade_cost(cost: int) -> void:
	if _economy_manager != null and _economy_manager.has_method("add_money"):
		_economy_manager.add_money(cost)


func _on_upgrade_menu_closed() -> void:
	_pending_upgrade_context.clear()
	var keep_visible_mouse = is_structure_open()
	INSTANCE.input(self).set_mouse_mode(Input.MOUSE_MODE_VISIBLE if keep_visible_mouse else Input.MOUSE_MODE_CAPTURED)


func _resolve_failed_utility_structure(node: Node) -> Node3D:
	var current = node
	while current != null:
		if current is Node3D and current.has_meta("grid_origin"):
			return current as Node3D
		current = current.get_parent()
	return null


func _resolve_service_structure(node: Node) -> Node3D:
	var structure = _resolve_structure_with_building_type(node)
	if structure == null:
		return null
	var building_type = str(structure.get_meta("building_type", ""))
	return structure if _is_supported_service_building_type(building_type) else null


func _is_supported_service_building_type(building_type: String) -> bool:
	return _module_for_building_type(building_type) == INTERIOR_MODULE_SERVICE


# ── windows: what is outside sees in (scripts/ui/window_portal.gd) ────────────

## The windows of the room you are in, for whatever is outside at night (the
## Photographer, scripts/enemies/tourist_brain.gd; the Silent Man watching): [{pos, out
## (world), facing (how squarely you look at it), open (its curtain 0..1), flash: Callable,
## view (your eye out in the camp: the window's camera)}]; [] outdoors or in a room with
## none.
## The flash from outside, through a tent's canvas (it has no windows to shoot through).
func tent_flash() -> void:
	if _tent_interior != null and is_instance_valid(_tent_interior) and _tent_interior.has_method("flash"):
		_tent_interior.flash()


func photo_windows() -> Array:
	var it = _open_room_interior()
	if it != null and it.has_method("photo_windows"):
		return it.photo_windows()
	return []


## The building whose windows those are ("office", "x:y"), "" none.
func photo_building() -> String:
	var r := coop_room()
	return str(r.get("k", ""))


## The tents' doors as the wardens left them, "x:y" -> unzipped (the user 4. 11.: unzipped
## from inside, it is unzipped from outside too and you see in, the warden in it too; it
## stays so for everybody till somebody zips it up; a guest who checks in zips it).
var tent_doors: Dictionary = {}
var _tent_doors_t := 0.0


func tent_door_open(key: String) -> bool:
	return bool(tent_doors.get(key, false))


## The pull of a tent's zip under the crosshair, in reach (null none): zipped or unzipped from
## outside by its own click, a tent with guests in it is theirs. The nearest to the line of your
## look (a spot in the air: the tent's own box stands in front of its door).
const TENT_ZIP_REACH := 2.8
const TENT_ZIP_SPOT := 0.2
const SFX_TENT_ZIP := "res://assets/sfx/rooms/tent_zip.mp3"
var _zip_glint = HOVER_GLINT.new()


func _tent_zip_under() -> Node3D:
	var body := _player as Node3D
	var cam := body.get_node_or_null("Head/Camera3D") as Camera3D if body != null else null
	if cam == null or _world_3d == null:
		return null
	# (Where the crosshair really is: looking down the picture is sheared, player_controller.)
	var from := cam.global_position
	var way: Vector3 = -(body.call("look_basis") as Basis).z
	var best: Node3D = null
	var near := INF
	for z in get_tree().get_nodes_in_group("tent_zip"):
		var to: Vector3 = (z as Node3D).global_position - from
		var along := to.dot(way)
		if along < 0.2 or along > TENT_ZIP_REACH:
			continue
		var off := (to - way * along).length()
		if off < TENT_ZIP_SPOT + 0.03 * along and off < near:
			near = off
			best = z
	if best == null:
		return null
	var key := _room_key_for(resolve_interactable_structure(best))
	if key == "" or bool(INSTANCE.guests(self).get_room_state(key).get("occupied", false)):
		return null
	return best


## What the pull under the crosshair would do ("" none), its glint with it.
func tent_zip_hint() -> String:
	var n := _tent_zip_under()
	if n == null:
		_zip_glint.show_on([])
		return ""
	_zip_glint.show_on([n])
	return "Unzip" if not tent_door_open(_room_key_for(resolve_interactable_structure(n))) else "Zip up"


## E or the left button on it: true when it took it.
func tent_zip_use() -> bool:
	var n := _tent_zip_under()
	if n == null:
		return false
	var key := _room_key_for(resolve_interactable_structure(n))
	set_tent_door(key, not tent_door_open(key))
	var s := AudioStreamPlayer3D.new()
	s.stream = load(SFX_TENT_ZIP)
	s.unit_size = 3.0
	s.volume_db = -6.0
	s.finished.connect(s.queue_free)
	n.add_child(s)
	s.play()
	return true


func set_tent_door(key: String, open: bool, send := true) -> void:
	if key == "":
		return
	var was := tent_door_open(key)
	if open:
		tent_doors[key] = true
	else:
		tent_doors.erase(key)
	_show_tent_door(key, open)
	if send and was != open and INSTANCE.coop(self).is_active():
		INSTANCE.coop(self).send_tent_door(key, open)


## The camp's tent at `key` as its door is: the flap, or the doorway with the flap rolled up.
func _show_tent_door(key: String, open: bool) -> void:
	var parts := key.split(":")
	if parts.size() != 2:
		return
	var s: Node3D = DOOR_ANIM.structure_at(Vector2i(int(parts[0]), int(parts[1])))
	if s == null:
		return
	for f in s.find_children("TentFlap", "MeshInstance3D", true, false):
		(f as Node3D).visible = not open
	for w in s.find_children("TentDoorWay", "MeshInstance3D", true, false):
		(w as Node3D).visible = open
	for r in s.find_children("TentDoorRoll*", "MeshInstance3D", true, false):
		(r as Node3D).visible = open


## Each second: a guest in a tent has zipped it; a tent built again shows its door as it is.
func _tick_tent_doors(delta: float) -> void:
	_tent_doors_t -= delta
	if _tent_doors_t > 0.0:
		return
	_tent_doors_t = 1.0
	for key in tent_doors.keys():
		if GuestManager != null and bool(INSTANCE.guests(self).get_room_state(str(key)).get("occupied", false)) \
				and not (_tent_interior != null and _tent_interior.is_open() and _room_key_for(_active_tent_node) == str(key)):
			set_tent_door(str(key), false)
		else:
			_show_tent_door(str(key), true)


## Curtains drawn here: to the other wardens (they see them drawn when in the same room).
var _curtains_by_room: Dictionary = {}


func coop_send_curtains(state: Array) -> void:
	var key := photo_building()
	if key == "":
		return
	_curtains_by_room[key] = state.duplicate()
	if INSTANCE.coop(self).is_active():
		INSTANCE.coop(self).send_curtains(key, state)


func coop_take_curtains(key: String, state: Array) -> void:
	_curtains_by_room[key] = state.duplicate()
	if photo_building() != key:
		return
	var it = _open_room_interior()
	if it != null and it.has_method("take_curtains"):
		it.take_curtains(state)


## Coming into a room: its curtains as somebody left them.
func _restore_curtains() -> void:
	var key := photo_building()
	var it = _open_room_interior()
	if key != "" and _curtains_by_room.has(key) and it != null and it.has_method("take_curtains"):
		it.take_curtains(_curtains_by_room[key])


# ── co-op: the other warden in the same room (scripts/coop/coop.gd) ─────────

## The other wardens' figures in the room you are in: peer id -> {fig, in: the interior
## it is in, spot: where they stand about, sleeper: the one along a bed, job: theirs}.
var _coop_figs: Dictionary = {}


func _coop_entry(id: int) -> Dictionary:
	if not _coop_figs.has(id):
		_coop_figs[id] = {"fig": null, "in": null, "spot": Vector3.ZERO, "sleeper": null, "job": ""}
	return _coop_figs[id]


## The jobs the other wardens in your room have their hands on (theirs while they are at
## them), to the room's tasks and the businesses' marks.
func _coop_push_jobs() -> void:
	var jobs: Array = []
	for id in _coop_figs.keys():
		var j := str(_coop_figs[id].get("job", ""))
		if j != "":
			jobs.append(j)
	var it = _open_room_interior()
	if it == null:
		return
	var room_tasks = _room_tasks(it) if it != _building_interior else null
	if room_tasks != null and "coop_taken" in room_tasks:
		room_tasks.coop_taken = jobs
	if it == _service_interior and "coop_partner_jobs" in it:
		it.coop_partner_jobs = jobs


## The room you are in, for the other machine: {k: room key, t: kind, s: which part
## of it, w: the job your hands are on}, or {} outside the rooms.
func coop_room() -> Dictionary:
	# Behind the corn stand: which station (scripts/corn/stand_view.gd).
	if _corn_stand != null and _corn_stand.is_open():
		return _corn_stand.coop_room()
	var it = _open_room_interior()
	if it == null:
		return {}
	if it == _building_interior:
		var extras = it.get("_extras")
		var part := str(extras.get("where")) if extras != null else "office"
		var desk = it.get("_desk_room")
		var job := "pc" if it.is_crt_view_active() else ("desk" if desk != null and desk.is_open() else "")
		# Reading the board or on the phone: the other warden sees them at it (the user
		# 20. 10.: "a visible action for the others").
		if job == "" and extras != null:
			var bv = extras.get("board_view")
			var pv = extras.get("phone_view")
			if bv != null and is_instance_valid(bv) and bool(bv.get("visible")):
				job = "board"
			elif pv != null and is_instance_valid(pv) and bool(pv.get("visible")):
				job = "phone"
		var info := {"k": "office", "t": "office", "s": part, "w": job}
		if job == "desk":
			info["g"] = int(desk.desk.current_guest_id())
		# Walking between the office's rooms: where from, how far along (the other machine
		# walks their figure through the doorway).
		var walk: Dictionary = extras.coop_walk() if extras != null and extras.has_method("coop_walk") else {}
		if not walk.is_empty():
			info["go"] = walk
		return info
	var node: Node3D = _open_room_node(it)
	var out := {"k": _room_key_for(node), "t": _room_kind(it), "s": _room_part(it), "w": _room_job(it)}
	# Where in it you stand and which way you look, for whoever looks in from the camp.
	var root := _room_root_of(it)
	var cam := it.get("_interior_camera") as Camera3D
	if root != null and cam != null and cam.is_inside_tree():
		var at := root.to_local(cam.global_position)
		var f: Vector3 = root.global_basis.inverse() * (-cam.global_basis.z)
		out["e"] = [snappedf(at.x, 0.01), snappedf(at.z, 0.01), snappedf(atan2(-f.x, -f.z), 0.02)]
	# What is begun in it and not done: the half-swept floor is the same for all.
	var tasks = _room_tasks(it)
	var begun: Dictionary = tasks.work_state() if tasks != null and tasks.has_method("work_state") else {}
	if not begun.is_empty():
		out["ws"] = begun
	return out


## Whom another warden is seeing to at the counter now (-999 nobody).
func coop_desk_guest() -> int:
	if INSTANCE.coop(self).is_active():
		for id in INSTANCE.coop(self).others():
			var info: Dictionary = INSTANCE.coop(self).state_of(id).get("room", {})
			if str(info.get("k", "")) == "office" and str(info.get("w", "")) == "desk":
				return int(info.get("g", -999))
	return -999


## Where the other warden stands in the office building (its rooms' own coordinates,
## on the floor): in the office behind the counter at your back (both have the same eyes
## there: Richard 24. 11., „vždy půjde tak aby mi šel za zády, mimo záběr“; they stood on
## the guests' side and walked through the counter), by the set at the foot of the bed, at
## the back of the store; at the PC, on its chair.
const COOP_OFFICE_SPOTS := {"office": Vector3(-0.9, 0.0, 1.75), "back": Vector3(-4.3, 0.0, 1.85), "store": Vector3(-0.3, 0.0, 3.95), "bench": Vector3(-1.05, 0.0, -1.5), "side": Vector3(1.8, 0.0, 1.34)}
## At the check-in desk: on their feet at the counter's end to your right, turned to the
## guests (the hips-up "write" picture stood on air there: playtest 24. 11., „divně posunutý
## sprite do výšky“; at the desk itself they would stand in your face).
const COOP_DESK_SPOT := Vector3(1.15, 0.0, 0.74)
## At the cork board on the right wall (reception_extras._build_board), and behind the
## counter at the phone (_build_phone), on the floor.
const COOP_BOARD_SPOT := Vector3(1.98, 0.0, -0.45)
const COOP_PHONE_SPOT := Vector3(1.42, 0.0, 0.8)
## The ways between the office's places (OFFICE_ZONE: L the left behind the counter, the
## PC; R the right behind it, the desk, the phone, the stove's window; F before the
## counter's right end, the board): behind your back from one side to the other, round
## the counter's end to its front.
const COOP_BEHIND_L := Vector3(-0.6, 0.0, 1.85)
const COOP_BEHIND_R := Vector3(0.85, 0.0, 1.85)
const COOP_BACK_END := Vector3(1.95, 0.0, 0.62)
const COOP_OFFICE_ZONE := {"office": "L", "pc": "L", "desk": "R", "phone": "R", "side": "R", "board": "F"}
## The back room's bed (back_room.BED), the mattress's top.
const COOP_BED := Vector3(-5.1, 0.5, -1.55)
## From the office's own spot to the doorway and through it (the floor under the camera's
## way in reception_extras.go_back_room / go_store), to the room's spot.
const COOP_OFFICE_WAYS := {
	"back": [Vector3(-0.9, 0.0, 1.75), Vector3(-1.25, 0.0, 1.3), Vector3(-2.15, 0.0, 1.28), Vector3(-3.15, 0.0, 1.32), Vector3(-4.3, 0.0, 1.85)],
	"store": [Vector3(-0.9, 0.0, 1.75), Vector3(0.0, 0.0, 1.95), Vector3(0.0, 0.0, 2.55), Vector3(-0.3, 0.0, 3.95)],
	# By the bench under the window (reception_extras.go_bench): behind your back, round the
	# counter's right end (as their own eyes go, BENCH_WAY).
	"bench": [Vector3(-0.9, 0.0, 1.75), Vector3(0.85, 0.0, 1.85), Vector3(1.95, 0.0, 0.62), Vector3(1.86, 0.0, -0.75), Vector3(0.4, 0.0, -1.15), Vector3(-1.05, 0.0, -1.5)],
	# To the side window by the stove (go_side): behind your back.
	"side": [Vector3(-0.9, 0.0, 1.75), Vector3(0.85, 0.0, 1.85), Vector3(1.8, 0.0, 1.34)],
}


## From one of the office's places to another (the room's space, on the floor): straight on
## the same side, else behind your back and round the counter's end (COOP_OFFICE_ZONE).
func _coop_office_route(a: Vector3, za: String, b: Vector3, zb: String) -> Array:
	var way: Array = [a]
	if za != zb:
		var out_a: Array = {"L": [COOP_BEHIND_L], "R": [COOP_BEHIND_R], "F": [COOP_BACK_END, COOP_BEHIND_R]}[za]
		var in_b: Array = ({"L": [COOP_BEHIND_L], "R": [COOP_BEHIND_R], "F": [COOP_BACK_END, COOP_BEHIND_R]}[zb] as Array).duplicate()
		in_b.reverse()
		if (za == "R" and zb == "F") or (za == "F" and zb == "R"):
			way.append(COOP_BACK_END)
		else:
			way.append_array(out_a)
			way.append_array(in_b)
	way.append(b)
	# (No step of nothing: a place on the way's own corner.)
	var out: Array = []
	for p in way:
		if out.is_empty() or (out[-1] as Vector3).distance_to(p) > 0.05:
			out.append(p)
	return out


func _coop_office_path(from: String, to: String) -> Array:
	if COOP_OFFICE_WAYS.has(to):
		return COOP_OFFICE_WAYS[to]
	var back: Array = (COOP_OFFICE_WAYS.get(from, COOP_OFFICE_WAYS["back"]) as Array).duplicate()
	back.reverse()
	return back


func _coop_along(path: Array, k: float) -> Vector3:
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i] as Vector3).distance_to(path[i - 1])
	var want := total * k
	for i in range(1, path.size()):
		var seg := (path[i] as Vector3).distance_to(path[i - 1])
		if want <= seg or i == path.size() - 1:
			return (path[i - 1] as Vector3).lerp(path[i], clampf(want / maxf(seg, 0.001), 0.0, 1.0))
		want -= seg
	return path[0]


func _open_room_interior():
	for it in [_cabin_interior, _tent_interior, _caravan_interior, _service_interior, _building_interior]:
		if it != null and is_instance_valid(it) and it.has_method("is_open") and it.is_open():
			return it
	return null


func _room_root_of(it) -> Node3D:
	var n: Variant = null
	if it == _cabin_interior:
		n = it.get("_cabin_root")
	elif it == _tent_interior:
		n = it.get("_tent_root")
	elif it == _caravan_interior:
		n = it.get("_root")
	elif it == _service_interior:
		n = it.get("_room_root")
	return n as Node3D


## The other wardens in a cabin, a van or a business seen from the camp through its windows,
## where they stand and walking as they walk (the user 9. 11.: "from outside I do not see the
## player go about the cabin to its windows, check all the interiors"; a tent shows its own
## through its door: tent_interior._inview_wardens): `_inview_*` is
## the one room of each kind the camp looks into now, the room built in the building a
## business's (its copy behind the glass). id -> {fig, at (room space), walk}.
const ROOM_FIG_SPEED := 2.6
var _room_figs: Dictionary = {}


func _coop_room_seen(info: Dictionary) -> Array:
	var kind := str(info.get("t", ""))
	var key := str(info.get("k", ""))
	var it = null
	var host: Node3D = null
	match kind:
		"cabin":
			it = _cabin_interior
			host = it.get("_inview_cabin") as Node3D if it != null else null
		"caravan":
			it = _caravan_interior
			host = it.get("_inview_van") as Node3D if it != null else null
		"service":
			# A business's room behind its glass; the back rooms have no windows on the camp.
			var part := str(info.get("s", ""))
			if not (part == "rest/dining" or part == "pub/main" or part.begins_with("vecerka/shop")):
				return []
			var st: Node3D = DOOR_ANIM.structure_at(Vector2i(int(key.get_slice(":", 0)), int(key.get_slice(":", 1)))) if key.contains(":") else null
			if st == null:
				return []
			for c in st.find_children("*Room", "Node3D", true, false):
				if (c as Node).has_meta("no_wear"):
					return [c, _world_3d, 0.0]
			return []
	if it == null or not is_instance_valid(it) or it.is_open() or host == null or not is_instance_valid(host) or _room_key_for(host) != key:
		return []
	var root := _room_root_of(it)
	if root == null:
		return []
	var floor_y := 0.0
	if kind == "cabin":
		floor_y = CABIN_LAYOUT.ROOM_FLOOR
	elif kind == "caravan":
		floor_y = 0.04
	return [root, it.get("_viewport"), floor_y]


func _coop_rooms_from_camp(delta: float) -> void:
	if _room_figs.is_empty() and not INSTANCE.coop(self).has_partner():
		return
	var seen := {}
	for id in INSTANCE.coop(self).others():
		var info: Dictionary = INSTANCE.coop(self).state_of(id).get("room", {})
		var e: Variant = info.get("e", null)
		if not (e is Array) or (e as Array).size() < 3:
			continue
		var where := _coop_room_seen(info)
		if where.is_empty() or where[1] == null:
			continue
		seen[id] = true
		var rec: Dictionary = _room_figs.get(id, {})
		var want := Vector3(float(e[0]), float(where[2]), float(e[1]))
		if rec.is_empty() or not is_instance_valid(rec["fig"]) or (rec["fig"] as Node).get_parent() != where[1]:
			if not rec.is_empty() and is_instance_valid(rec["fig"]):
				(rec["fig"] as Node).queue_free()
			var look: Dictionary = INSTANCE.coop(self).look_of(id)
			var fig = COOP_FIGURE.new()
			fig.setup(int(look.get("m", 1)), int(look.get("c", 0)), true)
			(where[1] as Node).add_child(fig)
			rec = {"fig": fig, "at": want}
			_room_figs[id] = rec
		var root: Node3D = where[0]
		var at: Vector3 = (rec["at"] as Vector3).move_toward(want, ROOM_FIG_SPEED * delta)
		rec["at"] = at
		var yaw := float(e[2])
		var face: Vector3 = root.global_basis * Vector3(-sin(yaw), 0.0, -cos(yaw))
		rec["fig"].show_at(root.global_transform * at, "stand", false, face)
		rec["fig"].set_walking(at.distance_to(want) > 0.03)
	for id in _room_figs.keys():
		if not seen.has(id):
			var f = _room_figs[id]["fig"]
			if is_instance_valid(f):
				(f as Node).queue_free()
			_room_figs.erase(id)


func _open_room_node(it) -> Node3D:
	if it == _cabin_interior:
		return _active_cabin_node
	if it == _tent_interior:
		return _active_tent_node
	if it == _caravan_interior:
		return _active_caravan_node
	return _active_service_node


func _room_kind(it) -> String:
	if it == _cabin_interior:
		return "cabin"
	if it == _tent_interior:
		return "tent"
	if it == _caravan_interior:
		return "caravan"
	return "service"


## Which part of the room (the cabin's bathroom, a block's left stall, the pub's cellar).
func _room_part(it) -> String:
	if it == _cabin_interior:
		return str(it.get("_active_room"))
	if it == _service_interior:
		return str(it.coop_part()) if it.has_method("coop_part") else "%s/%s/%s" % [str(it.get("_current_profile")), str(it.get("_active_subroom")), str(it.get("toilet_entry"))]
	return "main"


func _room_tasks(it):
	var prep = it.get("_prep") if it != _service_interior else it.get("_upkeep_prep")
	if prep == null:
		return null
	return prep.get("tasks")


func _room_job(it) -> String:
	var tasks = _room_tasks(it)
	var w := str(tasks.working_on()) if tasks != null and tasks.has_method("working_on") else ""
	# A business's counter games: the tap, the pass, the till... (service_interior.coop_job).
	if w == "" and it == _service_interior and it.has_method("coop_job"):
		w = str(it.coop_job())
	return w


## Another warden's place in your room (`id`: theirs), each time their state comes in:
## their figure stands across the room from you (where you were looking when they came
## in; the next one a pace further along), or at the job they are doing (the broom for
## sweeping and mopping, down on a knee for the rest; a job at your feet has them on its
## far side). In a tent they lie on their belly down its middle, under the ridge (at the
## back, or by their job). Not in your room: no figure.
func coop_partner(info: Dictionary, id := 0) -> void:
	if id == 0:
		id = INSTANCE.coop(self).remote_id
	var look: Dictionary = INSTANCE.coop(self).look_of(id)
	var model := int(look.get("m", 1))
	var mine := coop_room()
	var same: bool = not info.is_empty() and not mine.is_empty() and str(info.get("k", "")) == str(mine["k"]) \
		and str(info.get("t", "")) == str(mine["t"]) and str(info.get("s", "")) == str(mine["s"]) and str(mine["k"]) != ""
	# The office building is one space (the office, the back room and the store are built
	# side by side; the walls and doors between them are real): whoever is anywhere in it
	# stands where they are, seen from wherever the walls let you (playtest 20. 10.: "from
	# the little room you cannot see the player in the reception, at the PC").
	if not same and not info.is_empty() and str(info.get("k", "")) == "office" and str(mine.get("k", "")) == "office":
		same = true
	# Their work in the room, whichever part of it they are in (the cabin's bathroom).
	if info.has("ws") and not mine.is_empty() and str(info.get("k", "")) == str(mine["k"]) and str(info.get("t", "")) == str(mine["t"]):
		var room_tasks = _room_tasks(_open_room_interior())
		if room_tasks != null and room_tasks.has_method("coop_work"):
			room_tasks.coop_work(info["ws"])
	if not same:
		coop_drop_partner(id)
		return
	var it = _open_room_interior()
	if it == null:
		# Both behind the corn stand: they are seen there in the camp, as they are.
		coop_drop_partner(id)
		return
	var e := _coop_entry(id)
	# Their job is theirs while they are at it.
	e["job"] = str(info.get("w", ""))
	_coop_push_jobs()
	var vp: Node = it.get("_viewport")
	var cam: Camera3D = it.get("_interior_camera")
	if vp == null or cam == null:
		return
	# In bed: seen lying on it from the back room, or in the tent, cabin or caravan
	# they turned in in (lodge_bed.gd), nowhere else.
	var has_bed: bool = COOP_LOOKS.has_pose(model, "bed")
	# The staffroom's boiler room has a bed too (lodge_bed "staff").
	var bed_kind := "staff" if str(mine["t"]) == "service" and str(mine.get("s", "")).begins_with("staff/") else str(mine["t"])
	var lodge: bool = not LODGE_BED.bed_spot(bed_kind).is_empty()
	if bool(info.get("b", false)) and not (has_bed and (lodge or str(mine["t"]) == "office")):
		coop_drop_partner(id)
		return
	var tent: bool = str(mine["t"]) == "tent"
	# The camera is a child of the room's root, which stands on the floor: its own height
	# is your eyes' (low in a tent).
	var root := cam.get_parent() as Node3D
	var floor_y := cam.global_position.y - cam.position.y
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var fig: Node3D = e["fig"]
	if fig == null or not is_instance_valid(fig) or e["in"] != it or fig.get_parent() != vp:
		coop_drop_partner(id)
		e = _coop_entry(id)
		e["job"] = str(info.get("w", ""))
		fig = COOP_FIGURE.new()
		fig.setup(model, int(look.get("c", 0)), true)
		vp.add_child(fig)
		e["fig"] = fig
		e["in"] = it
		var right := cam.global_basis.x
		right.y = 0.0
		right = right.normalized() if right.length() > 0.01 else Vector3.RIGHT
		# Across the room from you (a cabin is three paces deep), a little to one side, the
		# next of them a pace along the other way; in a tent at its back, one behind another.
		var nth := maxi(0, INSTANCE.coop(self).others().find(id))
		var side := 0.3 + 0.6 * float(nth)
		var spot: Vector3 = cam.global_position + fwd * 1.8 + right * (side if nth % 2 == 0 else -side)
		if tent and root != null:
			spot = _coop_tent_spot(root, root.global_transform * Vector3(0.0, 0.0, -0.6 + 0.25 * float(nth)))
		spot.y = floor_y
		e["spot"] = spot
	if not (bool(info.get("b", false)) and lodge):
		_coop_hide_sleeper(id)
	if bool(info.get("b", false)) and lodge and root != null:
		# On their back on the bed, the head on the pillow end.
		var spot: Dictionary = LODGE_BED.bed_spot(bed_kind)
		var head: Vector3 = root.global_transform * (spot["head"] as Vector3)
		var mid: Vector3 = root.global_transform * (spot["centre"] as Vector3)
		fig.set_walking(false)
		# Seen along the bed (a cabin's, a tent's from the door): from the foot end; seen
		# across it (the caravan's dinette): from the side.
		var axis := head - mid
		axis.y = 0.0
		var along: bool = axis.length() > 0.01 and absf(axis.normalized().dot(fwd)) > 0.6
		if along and COOP_LOOKS.has_pose(model, "bedfoot"):
			fig.visible = false
			_coop_lay_sleeper(id, vp, root.global_transform * (spot["foot"] as Vector3), head)
			return
		_coop_hide_sleeper(id)
		fig.show_at(mid, "bed")
		fig.set_flip((head - mid).dot(cam.global_basis.x) > 0.0)
		return
	if str(mine["t"]) == "office" and root != null:
		_place_office_fig(fig, info, model, root, cam.global_basis.x)
		return
	var job := str(info.get("w", ""))
	if it == _service_interior and it.has_method("coop_job_spot"):
		var at_job: Dictionary = it.coop_job_spot(job) if job != "" else {}
		if not at_job.is_empty():
			# Behind the counter at the job they have open (the tap, the pass, the till).
			var pose := str(at_job["pose"])
			if not COOP_LOOKS.has_pose(model, pose):
				pose = "stand"
			fig.set_walking(false)
			fig.show_at(at_job["pos"], pose)
			return
	if job != "":
		var tasks = _room_tasks(it)
		var t: Dictionary = tasks.target_info(job) if tasks != null and tasks.has_method("target_info") else {}
		if not t.is_empty():
			# Just this side of the job, but a pace and a half from you at least.
			var to: Vector3 = (t["pos"] as Vector3) - cam.global_position
			to.y = 0.0
			var dist := to.length()
			var dir := to / dist if dist > 0.01 else fwd
			var near := 0.8 if tent else 1.5
			var at := cam.global_position + dir * clampf(dist - 0.45, near, dist + 0.6)
			if tent and root != null:
				at = _coop_tent_spot(root, at)
			at.y = floor_y
			# What they pick up goes to their hands.
			tasks.set("partner_spot", at + Vector3(0.0, 0.45 if tent else 0.95, 0.0))
			var verb := str(t.get("verb", ""))
			var pose := "sweep" if verb in ["Sweeping", "Mopping"] else ("stand" if verb in ["Making the bed", "Rolling out"] else "crouch")
			# Facing the job (seen from eight sides they turn to it).
			fig.show_at(at, "prone" if tent else pose, false, (t["pos"] as Vector3) - at)
			return
	fig.show_at(e["spot"], "prone" if tent else "stand")


## A warden in the office building where their state says they are (their part of it,
## their job, the bed, the walk through a doorway), in the office's own world: for whoever
## is in it with them, and seen from the camp through its windows (_coop_office_from_camp).
## `right`: the eye's right, for which way a sleeper is drawn.
## A warden at the register or the PC from where you see them (the user 30. 10.: "the
## wardens from more sides, checking in and at the PC: from the bench or the window you
## see them from the front, from the back room from behind"): `pose` as drawn from the
## front, or its _side / _back picture where it is drawn (warden_<x>_write_side.png...);
## [pose, flip]. `face`: the way they face (global), `eye_fwd`: the way you look.
## The side pictures look one way: the register's to the left, the PC's to the right.
const SIDE_LOOKS_RIGHT := {"write": false, "desk": true}


func _pose_seen(model: int, pose: String, face: Vector3, eye_fwd: Vector3) -> Array:
	face.y = 0.0
	eye_fwd.y = 0.0
	if face.length_squared() < 0.0001 or eye_fwd.length_squared() < 0.0001:
		return [pose, false]
	face = face.normalized()
	eye_fwd = eye_fwd.normalized()
	var toward := face.dot(-eye_fwd)
	# The PC's own picture is from behind (nobody sees a face at a monitor on the wall).
	var front_drawn := pose != "desk"
	if toward < -0.45 and COOP_LOOKS.has_pose(model, pose + "_back"):
		return [pose + "_back", false]
	if (toward < 0.45 or not front_drawn) and toward > -0.45 and COOP_LOOKS.has_pose(model, pose + "_side"):
		var looks_right := face.dot(eye_fwd.cross(Vector3.UP)) > 0.0
		return [pose + "_side", looks_right != bool(SIDE_LOOKS_RIGHT.get(pose, false))]
	return [pose, false]


func _place_office_fig(fig: Node3D, info: Dictionary, model: int, root: Node3D, right: Vector3, eye_fwd := Vector3.ZERO) -> void:
	if eye_fwd == Vector3.ZERO:
		eye_fwd = Vector3.UP.cross(right)
	var it = _building_interior
	if bool(info.get("b", false)):
		fig.set_meta("office_at", "bed")
		fig.set_walking(false)
		fig.set_flip(false)
		# On their back on the bed, the head on the pillow (back_room.lie_pose's end).
		var head: Vector3 = root.global_transform * (COOP_BED + Vector3(0.0, 0.0, -0.75))
		var feet: Vector3 = root.global_transform * (COOP_BED + Vector3(0.0, 0.0, 0.75))
		fig.show_at(root.global_transform * COOP_BED, "bed")
		fig.set_flip((head - feet).dot(right) > 0.0)
		return
	var go: Dictionary = info.get("go", {})
	if not go.is_empty():
		fig.set_meta("office_at", "go")
		fig.set_flip(false)
		# Through the doorway, as their camera goes (reception_extras.go_*).
		var path := _coop_office_path(str(go.get("f", "")), str(go.get("to", "")))
		var at := _coop_along(path, clampf(float(go.get("k", 0.0)), 0.0, 1.0))
		fig.show_at(root.global_transform * at, "stand")
		fig.set_walking(true)
		return
	# Where they are (their part of the building, not yours) and what at.
	var job := str(info.get("w", ""))
	var key := job if job in ["desk", "board", "phone", "pc"] else str(info.get("s", "office"))
	var spot: Vector3 = COOP_OFFICE_SPOTS.get(str(info.get("s", "office")), COOP_OFFICE_SPOTS["office"])
	var pose := "stand"
	var face := Vector3.ZERO
	if job == "desk":
		# On their feet at the counter's end, turned to the guests.
		spot = COOP_DESK_SPOT
		face = root.global_basis * Vector3(0, 0, -1)
	elif job == "board":
		# In front of the board, reading it.
		spot = COOP_BOARD_SPOT
		face = root.global_basis * Vector3(1, 0, 0)
	elif job == "phone":
		# At the phone behind the counter, the handset up.
		spot = COOP_PHONE_SPOT
	if job == "pc":
		# On the chair at the PC, their back to the room: you look over their shoulder.
		var seat: Vector3 = it.get("_crt_full_cam_pos")
		# The eyes' seat is a little back from the keyboard: the body sits in nearer.
		var screen: Vector3 = it.PC_OFFSET + it.CRT_PIVOT
		var at_desk := seat.lerp(screen, 0.38)
		spot = Vector3(at_desk.x, 0.0, at_desk.z)
		pose = "desk"
		face = root.global_basis * (screen - seat)
	# From where they were to here they walk it, round the counter's end and behind your back
	# (playtest 24. 11.: „vidím jak projde skrz pult když jde k počítači“: they were there at
	# once, across it).
	var walking: bool = fig.has_method("walking_way") and fig.walking_way()
	if walking and str(fig.get_meta("office_to", "")) == key:
		return
	var was := str(fig.get_meta("office_at", ""))
	fig.set_meta("office_at", key)
	if COOP_OFFICE_ZONE.has(key) and (walking or (was != key and COOP_OFFICE_ZONE.has(was))):
		var inv := root.global_transform.affine_inverse()
		var from: Vector3 = inv * fig.global_position
		from.y = 0.0
		var pts := PackedVector3Array()
		for p in _coop_office_route(from, _coop_zone_at(from), spot, str(COOP_OFFICE_ZONE[key])):
			pts.append(root.global_transform * (p as Vector3))
		fig.set_meta("office_to", key)
		fig.walk_way(pts, pose, face)
		return
	fig.set_walking(false)
	fig.set_flip(false)
	var flip := false
	if face != Vector3.ZERO:
		var seen := _pose_seen(model, pose, face, eye_fwd)
		pose = str(seen[0])
		flip = bool(seen[1])
	fig.show_at(root.global_transform * spot, pose, false, face)
	if flip:
		fig.set_flip(true)


## Which side of the office a point is (COOP_OFFICE_ZONE): the left behind the counter, the
## right behind it, or before the counter's right end.
func _coop_zone_at(p: Vector3) -> String:
	if p.x < 0.0:
		return "L"
	return "F" if p.z < 0.3 and p.x > 1.5 else "R"


## The other wardens in the office building seen from the camp through its windows (the
## user 21. 10.: "players walking about inside, at the PC, going into the other room: all
## of it seen from outside and in step"): while the office is not open here and its
## windows look into it (building_interior._inview_live), each warden whose room is the
## office gets a figure in the office's world, placed as inside (_place_office_fig).
var _office_figs: Dictionary = {}
var _office_figs_t := 0.0


func _coop_office_from_camp(delta: float) -> void:
	var bi = _building_interior
	var live: bool = bi != null and INSTANCE.coop(self).is_active() and not bi.is_open() and bool(bi.get("_inview_live"))
	if not live:
		if not _office_figs.is_empty():
			for id in _office_figs.keys():
				var f = _office_figs[id]
				if f != null and is_instance_valid(f):
					f.queue_free()
			_office_figs.clear()
		return
	_office_figs_t -= delta
	if _office_figs_t > 0.0:
		return
	_office_figs_t = 0.1
	var vp: Node = bi.get("_viewport")
	var root: Node3D = bi.get("_room_root")
	if vp == null or root == null:
		return
	var seen: Array = []
	for id in INSTANCE.coop(self).others():
		var info: Dictionary = INSTANCE.coop(self).state_of(id).get("room", {})
		if str(info.get("k", "")) != "office":
			continue
		seen.append(id)
		var look: Dictionary = INSTANCE.coop(self).look_of(id)
		var model := int(look.get("m", 1))
		var fig = _office_figs.get(id)
		if fig == null or not is_instance_valid(fig):
			fig = COOP_FIGURE.new()
			fig.setup(model, int(look.get("c", 0)), true)
			vp.add_child(fig)
			_office_figs[id] = fig
		# Seen from the camp through the front window: looking in, +z of the room.
		_place_office_fig(fig, info, model, root, Vector3.RIGHT, root.global_basis * Vector3(0, 0, 1))
	for id in _office_figs.keys():
		if not id in seen:
			var f = _office_figs[id]
			if f != null and is_instance_valid(f):
				f.queue_free()
			_office_figs.erase(id)


## A place in a tent for the other warden: down its middle (the walls slope in to the
## ridge), between your knees and the back.
func _coop_tent_spot(root: Node3D, at: Vector3) -> Vector3:
	var loc := root.global_transform.affine_inverse() * at
	loc.x = clampf(loc.x, -0.12, 0.12)
	loc.z = clampf(loc.z, -0.75, -0.1)
	loc.y = 0.0
	return root.global_transform * loc


## The other warden asleep in a lodging's bed, seen along it (lodge_bed.gd): their
## picture from the foot end laid back along the mattress (the head on the pillow, the
## boots towards the foot, tilted up enough to be seen), not turning to face you.
const COOP_SLEEPER_TILT := 28.0
const COOP_SLEEPER_LENGTH := 0.72


func _coop_lay_sleeper(id: int, vp: Node, foot: Vector3, head: Vector3) -> void:
	var e := _coop_entry(id)
	var sl: Sprite3D = e["sleeper"]
	if sl == null or not is_instance_valid(sl) or sl.get_parent() != vp:
		_coop_hide_sleeper(id)
		var look: Dictionary = INSTANCE.coop(self).look_of(id)
		var tex: Texture2D = COOP_LOOKS.texture(int(look.get("m", 1)), int(look.get("c", 0)), "bedfoot")
		if tex == null:
			return
		var s := Sprite3D.new()
		s.name = "CoopSleeper"
		s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		s.double_sided = true
		s.shaded = true
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.texture = tex
		s.pixel_size = COOP_SLEEPER_LENGTH / float(tex.get_height())
		s.offset = Vector2(0.0, tex.get_height() * 0.5)
		vp.add_child(s)
		e["sleeper"] = s
		sl = s
	var along := head - foot
	along.y = 0.0
	along = along.normalized()
	var tilt := deg_to_rad(COOP_SLEEPER_TILT)
	var up := (along * cos(tilt) + Vector3.UP * sin(tilt)).normalized()
	var n := (Vector3.UP * cos(tilt) - along * sin(tilt)).normalized()
	var right := up.cross(n)
	sl.global_transform = Transform3D(Basis(right, up, n), head - along * (COOP_SLEEPER_LENGTH * cos(tilt)) + Vector3(0, 0.04, 0))


func _coop_hide_sleeper(id: int) -> void:
	if not _coop_figs.has(id):
		return
	var sl = _coop_figs[id].get("sleeper")
	if sl != null and is_instance_valid(sl):
		sl.queue_free()
	_coop_figs[id]["sleeper"] = null


## A warden's figure gone from your room (`id` -1: every one of them).
func coop_drop_partner(id := -1) -> void:
	var ids: Array = _coop_figs.keys() if id == -1 else [id]
	for i in ids:
		if not _coop_figs.has(i):
			continue
		_coop_hide_sleeper(i)
		var fig = _coop_figs[i].get("fig")
		if fig != null and is_instance_valid(fig):
			fig.queue_free()
		_coop_figs.erase(i)
	_coop_push_jobs()


## A warden's look changed: their figure in the room changes with it (`id` 0: all).
func coop_partner_look(look: Dictionary, id := 0) -> void:
	for i in _coop_figs.keys():
		if id != 0 and i != id:
			continue
		var fig = _coop_figs[i].get("fig")
		if fig != null and is_instance_valid(fig) and fig.has_method("set_look"):
			var l: Dictionary = INSTANCE.coop(self).look_of(i) if id == 0 else look
			fig.set_look(int(l.get("m", 1)), int(l.get("c", 0)))


## A room's state changed under you (the host's camp sent it, or did the other
## warden's job): the room you are in, if it is that one, shows it.
func coop_refresh_room(key: String) -> void:
	var it = _open_room_interior()
	if it == null or it == _service_interior:
		return
	var node: Node3D = _open_room_node(it)
	if _room_key_for(node) == key:
		_push_room_state(it, node)
