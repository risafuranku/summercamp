extends "res://tools/shot_driver.gd"

## Three days and nights of a camp with every kind of guest, the clock fast (the polish
## pass of 4. 11.): every system at once, as a long session plays, the warden kept alive.
## An hourly line "SOAK day d hh:00 money, guests, things out, fps", a picture at noon,
## dusk and midnight; then grep the log for SCRIPT ERROR. Lines "SOAK ...".
##   godot --path godot --audio-driver Dummy --resolution 1280x720 res://tools/soak_check.tscn -- --out=DIR [--days=3] [--speed=12] [--seed=98] [--repeat-view]

const C := "get_tree().root.get_node('SoakCheck')"
const KINDS := ["quiet_guy", "drunk", "cheap_chick", "tramp", "family", "picker"]

var _camp_seed := 98
var _days := 3
var _speed := 12.0
var _last_hour := -1
var _start_day := 1
var _frames := 0
var _since := 0
var _worst := 0.0
var _last_us := 0
var _running := false
var _repeat_view := false
var _post: Transform3D


func begin_camp() -> void:
	preload("res://scripts/profiles.gd").detach()
	_main.call("_on_menu_new_camp", "", _camp_seed, false, true, {})


func camp() -> void:
	_main.call("_build_test_camp", "")
	# The small night camp only has eight beds. Leave space for two parties
	# of every kind and their own lodgings, including six pairs.
	var gate: Vector2i = _main.world_generator.gate_tile()
	for y in [6, 11]:
		for dx in [-6, -4]:
			EventBus.RequestBuild.emit("cabin_1", Vector2i(gate.x + dx, y), 0)
		for dx in [-2, -1, 1]:
			EventBus.RequestBuild.emit("tent_1", Vector2i(gate.x + dx, y), 0)


func check_in() -> void:
	GuestManager._rng.seed = _camp_seed
	GuestManager._life._rng.seed = _camp_seed
	_main._night_roll.rng.seed = _camp_seed
	_main.weather_system.set_seed(_camp_seed)
	_main.weather_system.set_weather(0)
	var n := 0
	var expected := 0
	for k in KINDS:
		for size in [1, 2]:
			expected += size
			if GuestManager.debug_check_in_party("%s %d" % [k, size], k, size, _days + 1) >= 0:
				n += 1
	var beds := GuestManager.get_bed_metrics()
	print("SOAK camp seed %d, %d parties in, %d guests, %d beds" % [
		_main.world_generator.world_seed, n, beds.in_camp, beds.capacity])
	if n != 2 * KINDS.size() or beds.in_camp != expected or _main.world_generator.world_seed != _camp_seed:
		push_error("SOAK invalid starting population or map")
		get_tree().quit(1)


func go() -> void:
	if not is_instance_valid(_main._player):
		push_error("SOAK invalid starting player")
		get_tree().quit(1)
		return
	_post = _main._player.global_transform
	_start_day = int(_main.get("_day_index"))
	_running = true
	_since = Time.get_ticks_usec()
	_last_us = _since
	Engine.time_scale = _speed


func _process(delta: float) -> void:
	super._process(delta)
	if not _running or _main == null:
		return
	var now := Time.get_ticks_usec()
	_worst = maxf(_worst, float(now - _last_us))
	_last_us = now
	_frames += 1
	if _main._game_over_active:
		push_error("SOAK invalid game over: " + str(_main._game_over_reason))
		get_tree().quit(1)
		return
	var p: Node3D = _main.get("_player")
	if p != null and _main.has_method("_set_player_health") and int(_main.get("_player_health")) < 60:
		_main.call("_set_player_health", 100, false)
	var ts = _main.get("time_system")
	var h := int(float(ts.get("time_of_day_hours")))
	var day := int(_main.get("_day_index"))
	if h == _last_hour:
		return
	_last_hour = h
	# Keep a long unattended run alive. The first bill falls due on day
	# five at 20:00. Otherwise the UPS ends the game at 03:30 on day six.
	if h == 10:
		for bill in _main.get_electricity_ui_snapshot().get("bills", []):
			var paid: Dictionary = _main.request_pay_electricity_bill(str(bill["id"]))
			if not paid.get("ok", false):
				push_error("SOAK invalid bill payment: " + str(paid))
				get_tree().quit(1)
				return
			print("SOAK paid day %d: %s" % [day, str(paid.get("amount", 0))])
	var secs := float(now - _since) / 1000000.0
	var brains: Array = _main.get("_enemy_brains")
	var ids := []
	for b in brains:
		if b != null and b.has_method("get_enemy_id"):
			ids.append(str(b.get_enemy_id()))
	var beds := GuestManager.get_bed_metrics()
	print("SOAK day %d %02d:00 money %s, in camp %s, things %s, fps %.0f, worst frame %.0f ms" % [day, h, str(CoreRoot.state.money),
		str(beds.get("in_camp", beds.get("occupied", "?"))), str(ids), float(_frames) / maxf(secs, 0.01), _worst / 1000.0])
	_frames = 0
	_worst = 0.0
	_since = now
	if h in [19, 0]:
		_shot_now("soak_d%d_%02d" % [day, h])
	if h == 12:
		_costs(day)
	if day >= _start_day + _days and h >= 7:
		_running = false
		Engine.time_scale = 1.0
		print("SOAK: done")
		get_tree().quit()


## An encounter can turn or move the warden. Optionally put the player
## back on the same mark for each noon sample, then let the view settle.
func _costs(day: int) -> void:
	Engine.time_scale = 1.0
	var player: CharacterBody3D = _main._player
	if not is_instance_valid(player):
		push_error("SOAK invalid player at noon")
		get_tree().quit(1)
		return
	if _repeat_view:
		player.global_transform = _post
		player.velocity = Vector3.ZERO
		player.call("set_stance", 0)
		player.set("_pitch_target", 0.0)
		player.reset_physics_interpolation()
	# The current frame can still carry half a second at the accelerated
	# rate. Let the next physics step run at normal speed before settling.
	await get_tree().physics_frame
	await get_tree().create_timer(0.75).timeout
	var cam := player.get_viewport().get_camera_3d() if is_instance_valid(player) else null
	if cam == null:
		push_error("SOAK invalid camera at noon")
		get_tree().quit(1)
		return
	print("SOAK view day %d: at %s facing %s fov %.1f, body %s stance %d" % [
		day, cam.global_position, -cam.global_basis.z, cam.fov, player.global_position, player.get("stance")])
	await _shot_now("soak_d%d_12" % day)
	var views: Array = [get_tree().root]
	for v in get_tree().root.find_children("*", "SubViewport", true, false):
		if (v as SubViewport).render_target_update_mode != SubViewport.UPDATE_DISABLED:
			views.append(v)
	for v in views:
		RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	for i in 4:
		await get_tree().process_frame
	var frames := PackedFloat64Array()
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0.0
	var prims := 0.0
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < 3000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append(float(now - last) * 0.001)
		last = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		for v in views:
			if not is_instance_valid(v):
				continue
			var rid: RID = v.get_viewport_rid()
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	for v in views:
		if is_instance_valid(v):
			RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), false)
	var n := frames.size()
	frames.sort()
	print("SOAK cost day %d: objects %d, nodes %d, draws %.0f, primitives %.0f, bodies %d, video %.0f MB, static %.0f MB" % [
		day, int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		draws / n, prims / n, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	print("SOAK cost day %d: normal speed %d frames, %.2f ms, p50 %.2f ms, p95 %.2f ms, p99 %.2f ms, worst %.2f ms, draw cpu %.2f ms, gpu %.2f ms, weather %d, guests %d" % [
		day, n, float(last - start) * 0.001 / n, frames[ceili(0.5 * n) - 1], frames[ceili(0.95 * n) - 1],
		frames[ceili(0.99 * n) - 1], frames[-1], cpu / n, gpu / n, _main._weather_state, GuestManager.get_bed_metrics().in_camp])
	Engine.time_scale = _speed


func _shot_now(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join(name + ".png"))


func _ready() -> void:
	super._ready()
	_repeat_view = OS.get_cmdline_user_args().has("--repeat-view")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--days="):
			_days = maxi(1, int(a.substr(7)))
		elif a.begins_with("--speed="):
			_speed = maxf(1.0, float(a.substr(8)))
		elif a.begins_with("--seed="):
			_camp_seed = maxi(1, int(a.substr(7)))
	_steps = [
		["wait_menu"], ["eval", C + ".begin_camp()"], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["eval", C + ".camp()"], ["prep_all"], ["eval", C + ".check_in()"], ["wait", 2.0],
		# The player step starts just above ground. Save the standing pose.
		["player", 10, 9, 180.0], ["wait", 1.0],
		["eval", C + ".go()"],
		# Held here till the days are done (_process quits).
		["wait", 1000000.0],
	]
