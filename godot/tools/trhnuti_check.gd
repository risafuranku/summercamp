extends "res://tools/shot_driver.gd"

## Where the game catches (the polish pass of 4. 11.): every frame over 40 ms from the
## new camp's first frame on, with the time it came; then the second night and every
## thing that comes for the camp made one after another, the head turned to it, the cost
## of making it and the worst frame of its first seconds in sight. Lines "TRHNUTI ...".
##   godot --path godot --audio-driver Dummy --resolution 1280x720 res://tools/trhnuti_check.tscn -- --out=DIR [--part=start|night]

const C := "get_tree().root.get_node('TrhnutiCheck')"
const THINGS := ["silent_man", "tourist", "girl", "stalker", "whistler", "child", "basket"]

var _log := false
var _t0 := 0
var _last := 0
var _worst := 0.0
var _long: Array = []
var _frames_ms := PackedFloat64Array()
var _spec_start := 0
var _look := false


func pl() -> Node3D:
	return _main.get("_player")


func log_frames(on: bool, tag := "") -> void:
	if on:
		_log = true
		_t0 = Time.get_ticks_usec()
		_last = _t0
		_worst = 0.0
		_frames_ms.clear()
		_spec_start = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
		_long.clear()
		return
	_log = false
	var n := _frames_ms.size()
	if n > 0:
		_frames_ms.sort()
		print("TRHNUTI sample %s: %.2f s, %d frames, p50 %.2f ms, p95 %.2f ms, p99 %.2f ms, video %.1f MB, objects %d" % [
			tag, float(_last - _t0) * 0.000001, n, _frames_ms[ceili(0.5 * n) - 1], _frames_ms[ceili(0.95 * n) - 1],
			_frames_ms[ceili(0.99 * n) - 1], Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			int(Performance.get_monitor(Performance.OBJECT_COUNT))])
	print("TRHNUTI %s: worst %.0f ms, %d frames over 40 ms, %d specializations" % [
		tag, _worst / 1000.0, _long.size(),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)) - _spec_start])
	for l in _long:
		print("TRHNUTI   at %.2f s: %.0f ms  %s" % [l[0], l[1], l[2]])


const PIPE_KINDS := [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
	Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
const PIPE_NAMES := ["canvas", "mesh", "surface", "draw", "spec"]


## The pipelines compiled so far (the engine's counters are totals).
static func pipelines() -> int:
	var pc := 0
	for m in PIPE_KINDS:
		pc += int(Performance.get_monitor(m))
	return pc


static func pipeline_kinds() -> Array:
	var out := []
	for m in PIPE_KINDS:
		out.append(int(Performance.get_monitor(m)))
	return out


var _pipes_before := 0
var _kinds_before: Array = [0, 0, 0, 0, 0]


## The kinds compiled in the last frame ("canvas 3 surface 9").
func _kinds_line() -> String:
	var now := pipeline_kinds()
	var parts := []
	for i in now.size():
		var d: int = int(now[i]) - int(_kinds_before[i])
		if d > 0:
			parts.append("%s %d" % [PIPE_NAMES[i], d])
	return " ".join(parts)


## What the last frame did: script time, physics, the pipelines compiled (shaders: in it,
## and so far).
func _monitors() -> String:
	var pc := pipelines()
	return "process %.0f ms, physics %.0f ms, pipelines +%d [%s] (%d), objects %d, video %.0f MB, started %s card %s crt %s" % [
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		pc - _pipes_before, _kinds_line(), pc, int(Performance.get_monitor(Performance.OBJECT_COUNT)), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		str(_main.get("_gameplay_started")) if _main != null else "-", str(_main.get("_revealing") or (_main.get("_main_menu") != null and _main.get("_main_menu").visible)) if _main != null else "-", str(_main.call("_is_crt_desktop_active")) if _main != null and _main.has_method("_is_crt_desktop_active") else "-"]


func _frame() -> void:
	var now := Time.get_ticks_usec()
	if _log:
		var d := float(now - _last)
		_frames_ms.append(d / 1000.0)
		_worst = maxf(_worst, d)
		if d > 40000.0:
			_long.append([float(now - _t0) / 1000000.0, d / 1000.0, _monitors() + " at " + str(_main.get("time_system").call("get_time_string")) if _main != null and _main.get("time_system") != null else _monitors()])
	_last = now
	_pipes_before = pipelines()
	_kinds_before = pipeline_kinds()
	if _look:
		_turn_to_thing()


func _turn_to_thing() -> void:
	var brains: Array = _main.get("_enemy_brains")
	var p := pl()
	if brains.is_empty() or p == null:
		return
	var body = brains.back().get("_body")
	if body == null or not is_instance_valid(body):
		return
	var to: Vector3 = (body as Node3D).global_position - p.global_position
	p.rotation.y = atan2(-to.x, -to.z)


## One thing made now: what making it costs, then the worst frame of its first 4 s with
## the head on it.
func thing(id: String) -> void:
	_main.call("_stop_active_enemy_brain")
	var t := Time.get_ticks_usec()
	_main.call("debug_spawn_enemy", id, 3)
	print("TRHNUTI %s made in %.0f ms" % [id, float(Time.get_ticks_usec() - t) / 1000.0])
	_look = true
	log_frames(true)


func thing_done(id: String) -> void:
	_look = false
	log_frames(false, id + " first seconds")


func brains() -> void:
	var ids := []
	for b in _main.get("_enemy_brains"):
		ids.append(str(b.get_enemy_id()))
	print("TRHNUTI out tonight: %s" % str(ids))


## A party of every kind of guest in (each brings its thing).
func guests() -> void:
	var gm = get_node_or_null("/root/GuestManager")
	for k in ["quiet_guy", "drunk", "cheap_chick", "tramp", "family", "picker"]:
		gm.call("debug_check_in_party", "Test " + k, k, 2, 4)


## What getting a business's room ready at its door costs.
func make_up(ty: String, round: int) -> void:
	# (One room a kind of place since 12. 11.: the building's own, as its door does.)
	var im = _main.get("_interior_manager")
	im.call("_use_service_room", ty)
	var si = im.get("_service_interior")
	var st: Node3D = _main.call("debug_structure_of_type", ty)
	var o0 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var v0 := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var before := _cached()
	var t := Time.get_ticks_usec()
	si.call("door_ready", st)
	var ms := float(Time.get_ticks_usec() - t) / 1000.0
	var fresh := PackedStringArray()
	for p in _cached():
		if not before.has(p):
			fresh.append(p)
	print("TRHNUTI make up %s, round %d: %.0f ms, %d objects, %.0f MB, %d files loaded" % [ty, round, ms,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)) - o0, (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - v0) / 1048576.0, fresh.size()])
	for p in fresh:
		print("LOADED %s %s" % [ty, p])


## Everything the loader holds now, of what is in the project.
var _all_files := PackedStringArray()


func _cached() -> Dictionary:
	if _all_files.is_empty():
		for r in ["res://assets", "res://scripts", "res://data", "res://materials"]:
			_walk(r)
	var out := {}
	for p in _all_files:
		if ResourceLoader.has_cached(p):
			out[p] = true
	return out


func _walk(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_walk(dir + "/" + d)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".import"):
			_all_files.append(dir + "/" + f.trim_suffix(".import"))
		elif not f.ends_with(".uid"):
			_all_files.append(dir + "/" + f)


## Which rooms' eyes are open now (each room's viewport, 0 shut, 4 drawing).
func eyes(tag: String) -> void:
	var im: Node = _main.get("_interior_manager")
	var out := []
	for k in ["_building_interior", "_cabin_interior", "_tent_interior", "_caravan_interior", "_service_interior", "_bowling_interior"]:
		var it = im.get(k)
		var vp = it.get("_viewport") if it != null else null
		out.append("%s %s" % [k.replace("_interior", "").trim_prefix("_"), str(vp.render_target_update_mode) if vp != null else "-"])
	print("TRHNUTI eyes %s: %s" % [tag, ", ".join(out)])


## What one autosave costs on its own, its parts apart.
func time_save() -> void:
	var t := Time.get_ticks_usec()
	var snap: Dictionary = _main.call("_build_save_snapshot", "Autosave", "autosave")
	var t1 := Time.get_ticks_usec()
	var path: String = SaveManager.write_save(snap, "Autosave", "autosave")
	var t2 := Time.get_ticks_usec()
	_main.call("_after_save", snap)
	var t3 := Time.get_ticks_usec()
	print("TRHNUTI autosave: snapshot %.0f ms, write %.0f ms (%s), after %.0f ms, %d KB" % [float(t1 - t) / 1000.0, float(t2 - t1) / 1000.0, path,
		float(t3 - t2) / 1000.0, (FileAccess.get_file_as_bytes(path).size() / 1024) if path != "" else -1])


## The line's parts apart: the course, its stretches, a round's plan, one bus.
func time_line() -> void:
	var trip = _main.get("_interior_manager").get("_town_trip")
	var LINE = load("res://scripts/town/bus_line.gd")
	var t := Time.get_ticks_usec()
	var l = LINE.new()
	l.build(trip._road())
	var t1 := Time.get_ticks_usec()
	for pair in [["start", "l_down"], ["l_down", "p_down"], ["p_down", "camp"], ["l_down", "camp"], ["camp", "p_up"], ["p_up", "l_up"], ["camp", "l_up"], ["l_up", "end"]]:
		l.hours(pair[0], pair[1])
	var t2 := Time.get_ticks_usec()
	var n: int = l.on_road(trip.abs_hour()).size()
	var t3 := Time.get_ticks_usec()
	var bus = trip._new_bus()
	var t4 := Time.get_ticks_usec()
	bus.queue_free()
	print("TRHNUTI line: course %.0f ms, stretches %.0f ms, on_road %.0f ms (%d), one bus %.0f ms" % [float(t1 - t) / 1000.0, float(t2 - t1) / 1000.0,
		float(t3 - t2) / 1000.0, n, float(t4 - t3) / 1000.0])


## The land's build, step by step, a second one off the tree (its parts' cost).
func time_geo() -> void:
	var trip = _main.get("_interior_manager").get("_town_trip")
	var G = load("res://scripts/geo/geo_world.gd")
	var g = G.new()
	var wg = trip._worldgen()
	var out := []
	var t := Time.get_ticks_usec()
	g.worldgen = wg
	g._data = load("res://scripts/geo/geo_data.gd").data()
	for step in ["_make_index", "_keep_lake_clear", "_hide_horizon_hills", "_ground", "_land", "_water", "_roads", "_benzina", "_village_signs"]:
		var t0 := Time.get_ticks_usec()
		g.call(step)
		out.append("%s %.0f" % [step, float(Time.get_ticks_usec() - t0) / 1000.0])
	print("TRHNUTI geo build parts (ms): " + ", ".join(out) + " total %.0f" % (float(Time.get_ticks_usec() - t) / 1000.0))
	var t1 := Time.get_ticks_usec()
	trip._place_towns()
	print("TRHNUTI place_towns %.0f ms" % (float(Time.get_ticks_usec() - t1) / 1000.0))
	g.free()


func time_call(method: String, args: Array) -> void:
	var t := Time.get_ticks_usec()
	_main.callv(method, args)
	print("TRHNUTI %s took %.0f ms" % [method, float(Time.get_ticks_usec() - t) / 1000.0])


## Fail a timed visit if it never got into its room, or never made it back to camp.
func check_room(tag: String, field: String, inside: bool) -> void:
	log_frames(false, tag)
	var im = _main.get("_interior_manager")
	var room = im.get(field)
	var ok: bool = (room != null and bool(room.is_open()) and im.room_camera() != null) if inside else not bool(im.is_structure_open())
	if inside and ok and field == "_service_interior" and not room.USE_LEGACY_SEWER_AMBIENCE:
		ok = not room.has_node("SewerAmbience")
	if not ok:
		push_error("TRHNUTI invalid visit: " + tag)
		get_tree().quit(1)


## The hand can be visible even with the bulb stuck at zero after walking in.
func check_torch(tag: String, inside: bool, on: bool) -> void:
	var player = _main.get("_player")
	var beam: SpotLight3D = player.get("_flashlight")
	var lit := beam.is_visible_in_tree() and beam.light_energy > 0.0
	for lamp: Light3D in [beam, player._flashlight_halo, player._flashlight_fill]:
		if (lamp.light_cull_mask & preload("res://scripts/one_world_room.gd").NO_EYE) == 0:
			push_error("TRHNUTI invalid torch layer: " + tag)
			get_tree().quit(1)
			return
	print("TRHNUTI torch %s: energy %.2f, fade %.2f" % [tag, beam.light_energy, player.torch_fade])
	if player.in_room != inside or player.is_flashlight_active() != on or lit != on or (on and player.torch_fade < 0.99):
		push_error("TRHNUTI invalid torch: " + tag)
		get_tree().quit(1)


## The three shades must go out with the pendants. The wall switch
## does not operate the sky outside. Trip the actual camp supply too.
func breaker(tripped: bool) -> void:
	_main._night_jobs.breaker_tripped = tripped
	_main._apply_time_from_clock()


var _sky_before_switch := 0.0


func check_lamps(building: String, tag: String, manual: bool, grid: bool) -> void:
	var room = _main._interior_manager._service_interior
	var level := 0.25 if tag == "flicker" else (0.0 if tag == "trip" else 1.0)
	var on := manual and grid and level > 0.0
	var ok: bool = room.is_open() and room._manual_lights_on == manual and room._grid_power_available == grid
	ok = ok and room._service_type == building and (room._main_light.light_energy > 0.0) == on
	if tag in ["flicker", "trip", "recovered"]:
		# The normal light profile can be refreshed mid-flicker.
		room._apply_time_profile()
		ok = ok and is_equal_approx(room._main_light.light_energy, room._lamp_target * level if on else 0.0)
	ok = ok and room._pub_lamps.size() == (3 if building == "pub" else 0)
	for lamp in room._pub_lamps:
		ok = ok and (lamp.light_energy > 0.0) == on
		ok = ok and is_equal_approx(lamp.glass.emission_energy_multiplier, 0.7 * level if on else 0.0)
	if building in ["restaurant", "vecerka"]:
		var glass: StandardMaterial3D = room.tube_glass
		var tubes := 0
		for root in [room._restaurant_dining_root, room._restaurant_kitchen_root, room._vecerka_shop_root]:
			if root == null:
				continue
			for mesh in root.get_children():
				if mesh is MeshInstance3D and mesh.material_override == glass:
					tubes += 1
		ok = ok and tubes == 4 and glass != null and is_equal_approx(glass.emission_energy_multiplier, 1.2 * level if on else 0.0)
	if building == "pub":
		var site: Dictionary = CoreRoot.get_state().biz.get("sites", {}).get(room._anchor_key(), {})
		ok = ok and site.get("kind") == "pub" and bool(site.get("lights_off", false)) != manual
	var sky: float = room._one_probe.ambient_color_energy
	if tag == "noon" or tag == "night":
		_sky_before_switch = sky
	elif tag != "dusk":
		# The clock keeps running for a few minutes between pictures.
		ok = ok and absf(_sky_before_switch - sky) < 0.025
	print("TRHNUTI %s lamps %s: %d, switch %s, grid %s, sky %.3f" % [
		building, tag, room._pub_lamps.size(), room._manual_lights_on, room._grid_power_available, sky])
	if not ok:
		push_error("TRHNUTI invalid lights: " + building + " " + tag)
		get_tree().quit(1)


func _service_lighting(building: String, visit: int) -> Array:
	var flip := "_interior_manager._service_interior._toggle_manual_service_lights()"
	var prefix := "" if building == "pub" else building + "_"
	var tests := [["noon", "debug_jump_to(1, 13.0)", true, true], ["day_off", flip, false, true], ["day_again", flip, true, true],
			["dusk", "debug_jump_to(1, 18.45)", true, true], ["night", "debug_jump_to(1, 21.5)", true, true],
			["off", flip, false, true], ["again", flip, true, true], ["cut", C + ".breaker(true)", true, false],
			["restored", C + ".breaker(false)", true, true]]
	if visit == 1:
		if building != "pub":
			return []
		tests = [["reopen", "", false, true], ["back_on", flip, true, true]]
	elif building in ["pub", "restaurant", "vecerka"]:
		# Hold the existing late-shift effect through a clock update,
		# then restore it while the player has switched the room off.
		var dim := "_interior_manager._service_interior._late_dim"
		tests.append_array([["flicker", dim + "(0.25)", true, true], ["trip", dim + "(0.0)", true, true],
			["trip_off", flip, false, true], ["recovered", dim + "(1.0)", false, true]])
		if building != "pub":
			tests.append(["back_on", flip, true, true])
	var out := []
	for test in tests:
		if test[1] != "":
			out += [["eval", test[1]], ["wait", 2.5]]
		out += [["eval", C + ".check_lamps('%s', '%s', %s, %s)" % [building, test[0], test[2], test[3]]], ["shot", prefix + str(test[0])]]
	return out


var _last_visit: WeakRef


func check_late_exit(visit: int, inside: bool) -> void:
	var room = _main._interior_manager._service_interior
	var effect = room._late_night
	var ok: bool = room.is_open() == inside
	if inside:
		ok = ok and is_instance_valid(effect) and effect._hum.playing and effect._static.playing
		ok = ok and effect.shift.broke == (visit == 2) and effect.shift.had_figure == (visit == 2)
		if ok:
			_last_visit = weakref(effect)
			effect.shift.broke = true
			effect.shift.had_figure = true
			effect._dark = 6.0
			effect._set_dim(0.0)
			ok = is_zero_approx(room._main_light.light_energy)
	else:
		ok = ok and effect == null and _last_visit != null and _last_visit.get_ref() == null
		ok = ok and is_equal_approx(room._late_level, 1.0) and room._main_light.light_energy > 0.0
	if not ok:
		push_error("TRHNUTI invalid late exit visit %d, inside %s" % [visit, inside])
		get_tree().quit(1)
		return
	print("TRHNUTI late visit %d inside %s PASS" % [visit, inside])


func _ready() -> void:
	super._ready()
	get_tree().process_frame.connect(_frame)
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.substr(7)
	var steps: Array = [["wait_menu"], ["wait", 1.0]]
	if part == "lateexit":
		preload("res://scripts/profiles.gd").detach()
		_steps = steps + [["call", "_on_menu_new_camp", ["", 98, false, true, {"threats": false, "events": false, "weather": false}]],
			["wait_gameplay"], ["wait", 4.0], ["eval", "_interior_manager.close_everything(true)"], ["wait", 1.0],
			["money", 400000], ["clear", 9, 9, 5, 5], ["wait", 0.5], ["build", "pub", 10, 10, 0], ["wait", 1.5],
			["eval", "get_node('/root/CoreRoot').actions.biz_set_late('10:10', true)"], ["eval", "debug_jump_to(1, 21.5)"], ["wait", 1.5]]
		for visit in [1, 2, 3]:
			if visit == 3:
				_steps += [["eval", "debug_jump_to(2, 21.5)"], ["wait", 1.5]]
			_steps += [["eval", "_interior_manager._on_service_interact(debug_structure_of_type('pub'))"], ["wait", 6.0],
				["eval", C + ".check_late_exit(%d, true)" % visit], ["wait", 0.5], ["shot", "trip_%d" % visit],
				["eval", "_interior_manager._service_interior.close_service()"], ["wait", 2.0],
				["eval", C + ".check_late_exit(%d, false)" % visit]]
		return
	if part == "bizrooms":
		# The businesses, each room built the first time and the second: what it costs at the
		# door (door_ready), then each walked into. "TRHNUTI make up ...".
		var bt: Array = ["pub", "restaurant", "vecerka", "staffroom", "toilet_block", "shower_block"]
		var st: Array = steps + [["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 8.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 2.0],
			["money", 400000], ["clear", 4, 9, 5, 5], ["clear", 9, 9, 5, 5], ["clear", 9, 14, 5, 5], ["clear", 4, 14, 5, 5], ["clear", 14, 9, 5, 5], ["clear", 14, 14, 5, 5],
			["build", "pub", 5, 10, 0], ["build", "restaurant", 10, 10, 0], ["build", "vecerka", 10, 15, 0], ["build", "staffroom", 5, 15, 0], ["build", "toilet_block", 15, 10, 0], ["build", "shower_block", 15, 15, 0],
			["wait", 2.0], ["eval", "debug_jump_to(1, 13.0)"], ["wait", 2.0]]
		for round in 2:
			for ty in bt:
				st += [["eval", C + ".make_up('%s', %d)" % [ty, round + 1]], ["wait", 1.0]]
		for ty in bt:
			st += [["door_front", ty, 2.0], ["wait", 1.5], ["eval", C + ".log_frames(true)"],
				["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('%s'))" % ty], ["wait", 5.0],
				["eval", C + ".log_frames(false, '%s in')" % ty], ["shot", ty], ["eval", C + ".eyes('%s')" % ty],
				["eval", C + ".log_frames(true)"], ["eval", "_interior_manager._service_interior.close_service()"], ["wait", 3.0],
				["eval", C + ".log_frames(false, '%s out')" % ty], ["eval", C + ".eyes('%s out')" % ty]]
		_steps = st + [["eval", "get_tree().quit()"]]
		return
	if part == "firstrooms":
		# Every kind of room walked into by its door, the first time and the second, its eye
		# shut till then (interior_manager._tick_eyes): the worst frames in and out, a picture.
		var only := PackedStringArray()
		var hour := 13.0
		var torch := OS.get_cmdline_user_args().has("--torch")
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--rooms="):
				only = arg.substr(8).split(",", false)
			elif arg.begins_with("--hour="):
				hour = clampf(arg.substr(7).to_float(), 0.0, 23.0)
		var lamps := OS.get_cmdline_user_args().has("--lamps")
		if lamps and (torch or only.is_empty() or not only.has("pub") and not only.has("restaurant") and not only.has("toilet_block") and not only.has("vecerka")):
			push_error("TRHNUTI invalid --lamps: choose service rooms with --rooms, without --torch")
			get_tree().quit(1)
			return
		preload("res://scripts/profiles.gd").detach()
		log_frames(true)
		# Use a fixed layout. _build_test_camp() clears ground the businesses need.
		var st: Array = [
			["wait_menu"], ["eval", C + ".log_frames(false, 'menu')"], ["wait", 1.0],
			["eval", C + ".log_frames(true)"], ["call", "_on_menu_new_camp", ["", 98, false, true, {"threats": false, "events": false, "weather": false}]],
			["wait_gameplay"], ["eval", C + ".log_frames(false, 'new camp')"], ["wait", 8.0],
			["eval", "weather_system.set_auto_cycle_enabled(false)"], ["eval", "weather_system.set_weather(0)"],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 2.0],
			["money", 400000], ["clear", 4, 9, 5, 5], ["clear", 9, 9, 5, 5], ["clear", 9, 14, 5, 5], ["clear", 4, 14, 5, 5],
			["clear", 7, 3, 5, 5], ["wait", 0.5],
			["build", "caravan_1", 5, 10, 0], ["build", "pub", 10, 10, 0], ["build", "restaurant", 10, 15, 0], ["build", "toilet_block", 5, 15, 0],
			["build", "cabin_1", 8, 4, 0], ["build", "tent_1", 11, 4, 0], ["wait", 1.0]]
		if only.has("vecerka"):
			st += [["clear", 14, 14, 5, 5], ["wait", 0.5], ["build", "vecerka", 15, 15, 0], ["wait", 1.0]]
		st += [["prep_all"], ["eval", "debug_jump_to(1, %.2f)" % hour], ["wait", 5.0]]
		var rooms := [["tent_1", 1.4, "_tent_interior.close_tent()"], ["cabin_1", 1.6, "_cabin_interior.close_cabin()"], ["caravan_1", 1.6, "_caravan_interior.close_caravan()"],
			["pub", 2.0, "_service_interior.close_service()"], ["restaurant", 2.0, "_service_interior.close_service()"], ["toilet_block", 2.0, "_service_interior.close_service()"]]
		if only.has("vecerka"):
			rooms.append(["vecerka", 2.0, "_service_interior.close_service()"])
		var visited := 0
		for r in rooms:
			if not only.is_empty() and not only.has(r[0]):
				continue
			visited += 1
			var field := str(r[2]).get_slice(".", 0)
			for visit in 2:
				var tag := "%s %d" % [r[0], visit + 1]
				if torch:
					# Walk in with the beam on first, switch on after entering the second time.
					st += [["torch", visit == 0]]
				st += [["door_front", r[0], r[1]], ["wait", 1.5], ["eval", C + ".log_frames(true)"],
					["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('%s'))" % r[0]], ["wait", 5.0],
					["eval", C + ".check_room('%s in', '%s', true)" % [tag, field]], ["shot", "%s_%d" % [r[0], visit + 1]],
					["eval", C + ".eyes('%s')" % tag]]
				if torch:
					if visit == 1:
						st += [["eval", C + ".check_torch('%s off', true, false)" % tag], ["torch", true], ["wait", 1.0],
							["shot", "%s_on" % r[0]]]
					st += [["eval", C + ".check_torch('%s in', true, true)" % tag]]
				if lamps and field == "_service_interior":
					st += _service_lighting(r[0], visit)
				st += [["eval", C + ".log_frames(true)"], ["eval", "_interior_manager." + str(r[2])], ["wait", 3.0],
					["eval", C + ".check_room('%s out', '%s', false)" % [tag, field]], ["eval", C + ".eyes('%s out')" % tag]]
				if torch:
					st += [["eval", C + ".check_torch('%s out', false, true)" % tag]]
		if visited == 0 or (not only.is_empty() and visited != only.size()):
			push_error("TRHNUTI invalid --rooms list")
			get_tree().quit(1)
			return
		_steps = st
		return
	if part == "walkout":
		# The way everybody first leaves: up from the PC, out by the door, in and out again.
		var bi := "_interior_manager._building_interior"
		_steps = steps + [["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 10.0],
			["eval", C + ".log_frames(true)"], ["eval", bi + "._exit_crt_view()"], ["wait", 3.0], ["eval", C + ".log_frames(false, 'up from the pc')"],
			["eval", C + ".log_frames(true)"], ["eval", bi + "._extras.handle_exit()"], ["wait", 6.0], ["eval", C + ".log_frames(false, 'out by the door')"],
			["eval", C + ".log_frames(true)"], ["door_front", "main_building", 2.0], ["wait", 0.5],
			["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('main_building'))"], ["wait", 6.0], ["eval", C + ".log_frames(false, 'in by the door')"],
			["eval", C + ".log_frames(true)"], ["eval", bi + "._extras.handle_exit()"], ["wait", 6.0], ["eval", C + ".log_frames(false, 'out again')"],
			["eval", "get_tree().quit()"]]
		return
	if part != "night" and part != "nightstart" and part != "latenight":
		steps += [
			["eval", C + ".log_frames(true)"],
			["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 12.0],
			["eval", C + ".log_frames(false, 'new camp')"],
			["eval", C + ".log_frames(true)"],
			["call_on", "_interior_manager", "close_main_interior_if_open", []], ["wait", 2.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 3.0],
			["eval", C + ".log_frames(false, 'up and out')"],
			["eval", C + ".time_save()"], ["wait", 0.5], ["eval", C + ".time_line()"], ["wait", 0.5], ["eval", C + ".time_line()"],
			["wait", 0.5], ["eval", C + ".time_geo()"],
		]
	else:
		steps += [["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 4.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 2.0]]
	if part == "latenight":
		# The small hours of the second night at the real clock, a thing out: every frame
		# over 40 ms with the clock's time (the fast-clock soak had 150-216 ms at 2-3 am).
		steps += [
			["eval", "_build_test_camp('')"], ["wait", 1.0],
			["eval", C + ".guests()"], ["wait", 1.0],
			["eval", "debug_jump_to(2, 19.95)"], ["until", "_enemy_brains.size() > 0", 30.0],
			["eval", "debug_jump_to(3, 1.6)"], ["wait", 3.0],
			["eval", C + ".log_frames(true)"], ["wait", 150.0],
			["eval", C + ".log_frames(false, 'the small hours, 1:36 to 4:40')"],
			["eval", "get_tree().quit()"],
		]
		_steps = steps
		return
	if part == "nightstart":
		# The second night's start with a guest of every kind in: every thing made at 20:00.
		steps += [
			["eval", "_build_test_camp('')"], ["wait", 1.0],
			["eval", C + ".guests()"], ["wait", 1.0],
			["eval", "debug_jump_to(2, 19.9)"], ["wait", 3.0],
			["eval", C + ".log_frames(true)"],
			["until", "_enemy_brains.size() > 0", 30.0], ["wait", 3.0],
			["eval", C + ".log_frames(false, 'night 2 begins, every kind in')"],
			["eval", C + ".brains()"],
			["eval", "get_tree().quit()"],
		]
		_steps = steps
		return
	if part != "start":
		steps += [
			["eval", C + ".log_frames(true)"],
			["eval", "debug_jump_to(2, 20.05)"], ["wait", 6.0],
			["eval", C + ".log_frames(false, 'the second night begins')"],
		]
		for id in THINGS:
			steps += [["eval", C + ".thing('%s')" % id], ["wait", 4.0], ["eval", C + ".thing_done('%s')" % id], ["wait", 1.0]]
	steps += [["eval", "get_tree().quit()"]]
	_steps = steps
