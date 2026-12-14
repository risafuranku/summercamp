extends "res://tools/shot_driver.gd"

## What the camp's own code costs a frame: uncapped and without sync, once the frame time has
## settled (it falls for the first ~20 s while things finish loading), each part's processing
## is turned off and on four times and the median difference printed. The rest of the frame is
## the engine's (drawing, physics, nodes). Lines "COST ...".
##   godot --path godot --audio-driver Dummy --resolution 1280x720 res://tools/frame_cost.tscn -- --out=DIR [--quick]
## --quick: the frame, what drawing costs and all the scripts together, no part by part (a
## before-and-after of one change, run turn about with the old files).
## --full: a camp as it is played: ten guests checked in, two lamps, at night
## with two night things out, the warden among the lodgings near the lake. --full --day: the
## same by day, the guests about. --seed=98 sets the map and guest RNGs, not the whole game.
## --seconds=5: sample real frame intervals after warmup. --sample-only skips the off/on tests.
## --menu-wait=7: wait on the title before building the same scene.
## --verify-rooms: require idle views and complete window pictures and save one face per tier.
## --sweep: turn a full circle over the sample, then repeat the same turn for the draw statistics.
## --full --walk: eight seconds walking across the tent row, repeated for the draw statistics.
## 2. 12. 2026, an empty new camp on day 1 at ~17.5 ms a frame: RetroMaterials 4.2 ms (its
## rolling check of 400 nodes a frame), main.gd's own 2.7 ms, the world under Seat1 ~0.6,
## all the game's scripts 7.4 ms. After RetroMaterials looked a share a frame and the light and
## the crosshair's line went to 20 and 30 a second, turn about with the old files: 15.7 and
## 16.4 ms before, 12.8 and 11.1 after; drawing ~2 ms of the CPU and ~3 of the card.

const C := "get_tree().root.get_node('FrameCost')"
const DEV_ACTIONS := preload("res://scripts/dev/dev_actions.gd")
const PARTIES := ["quiet_guy", "drunk", "cheap_chick", "tramp", "family"]
const PARTY_SIZE := 2

var _boot_ms := 0
var _menu_wait := 0.0
var _camp_seed := 98
var _sample_seconds := 5.0
var _sweep := false
var _walk := false
var _walking := false
var _full := false
var _night := false


func _ready() -> void:
	_boot_ms = Time.get_ticks_msec()
	super._ready()
	var args := OS.get_cmdline_user_args()
	_sweep = args.has("--sweep")
	_full = args.has("--full")
	_walk = args.has("--walk")
	if _walk and (_sweep or not _full):
		push_error("COST invalid route: --walk needs --full and its own run without --sweep")
		get_tree().quit(1)
		return
	_night = _full and not args.has("--day")
	for arg in args:
		if arg.begins_with("--seed="):
			_camp_seed = maxi(1, arg.get_slice("=", 1).to_int())
		elif arg.begins_with("--menu-wait="):
			_menu_wait = clampf(arg.get_slice("=", 1).to_float(), 0.0, 60.0)
		elif arg.begins_with("--seconds="):
			_sample_seconds = clampf(arg.get_slice("=", 1).to_float(), 1.0, 120.0)
	_steps = [
		["wait_menu"], ["eval", C + ".begin_camp()"], ["wait_gameplay"], ["wait", 4.0],
		["eval", "weather_system.set_auto_cycle_enabled(false)"], ["eval", "weather_system.set_weather(0)"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 3.0],
	]
	if _menu_wait > 0.0:
		_steps.insert(1, ["wait", _menu_wait])
	if _full:
		_steps.append_array([
			["money", 200000], ["clear", 7, 3, 12, 8], ["wait", 0.5],
			["build", "cabin_1", 8, 4, 0], ["build", "cabin_1", 11, 4, 0], ["build", "cabin_1", 17, 4, 0],
			["build", "tent_1", 8, 8, 0], ["build", "tent_1", 10, 8, 0], ["build", "tent_1", 12, 8, 0], ["build", "tent_1", 14, 8, 0],
			["build", "lamp_post", 16, 8, 0], ["build", "lamp_post", 18, 8, 0], ["wait", 1.0], ["prep_all"], ["shot", "full_0_built"],
			["eval", C + ".fill_camp()"], ["wait", 3.0], ["shot", "full_1_guests"],
		])
		if _night:
			_steps.append_array([
				["eval", "debug_spawn_enemy('silent_man')"], ["eval", "debug_spawn_enemy('tourist')"], ["wait", 2.0],
			])
		_steps.append_array([["player", 12, 10 if _walk else 12, 0.0], ["wait", 8.5], ["shot", "full_2_view"]])
	_steps.append_array([["eval", C + ".run()"], ["wait", 900.0]])


## The seeded menu entry has no profile of its own. Detach the last player's
## camp as the ordinary unseeded test entry does.
func begin_camp() -> void:
	print("COST title ready plus %.1f s wait: %.2f s" % [_menu_wait, float(Time.get_ticks_msec() - _boot_ms) * 0.001])
	preload("res://scripts/profiles.gd").detach()
	_main.call("_on_menu_new_camp", "", _camp_seed, false, false, {})


## Set the hour before check-in: fast-forwarding through a whole day without
## services makes guests storm off. Tick once after check-in for the night status.
func fill_camp() -> void:
	DEV_ACTIONS.to_hour(_main, 22.1 if _night else 11.9)
	GuestManager._rng.seed = _camp_seed
	GuestManager._life._rng.seed = _camp_seed
	for kind in PARTIES:
		GuestManager.debug_check_in_party(kind, kind, PARTY_SIZE, 3)
	DEV_ACTIONS.step_hours(_main, 0.1)


## Do not publish a faster sample if the camp has emptied or the night never started.
func _check_load() -> bool:
	var beds := GuestManager.get_bed_metrics()
	var count := int(beds.get("in_camp", 0))
	var enemies := (_main.get("_enemy_brains") as Array).size()
	var by := {}
	for g in CoreRoot.get_state().guests:
		var status := str(g.get("status", ""))
		by[status] = int(by.get(status, 0)) + int(g.get("party_size", 1))
	print("COST guests by status %s, in camp %d, night things %d, hour %.2f, seed %d" % [
		by, count, enemies, float(_main.get("_time_of_day_hours")), _main.world_generator.world_seed])
	if _full and (count != PARTIES.size() * PARTY_SIZE or CoreRoot.is_night() != _night or enemies != (2 if _night else 0)):
		push_error("COST invalid --full scene")
		get_tree().quit(1)
		return false
	return true


## Face the tents. Use the player's movement actions so collisions, terrain,
## view motion and streaming all run. Reject a blocked or stationary route.
func _walk_path() -> void:
	_walking = true
	var player: Node3D = _main._player
	var origin := player.global_position.x
	var last := origin
	var distance := 0.0
	for leg in [[&"move_left", 2.0], [&"move_right", 4.0], [&"move_left", 2.0]]:
		Input.action_press(leg[0])
		await get_tree().create_timer(leg[1]).timeout
		Input.action_release(leg[0])
		var x := player.global_position.x
		distance += absf(x - last)
		last = x
	_walking = false
	print("COST walk %.2f m, finish offset %.2f m" % [distance, last - origin])
	if distance < 24.0 or absf(last - origin) > 2.0:
		push_error("COST invalid walking distance")
		get_tree().quit(1)


## Both passes follow the same turn at the same speed.
func _turn(player: Node3D, yaw: float, start: int, stop: int, now: int) -> void:
	player.rotation.y = yaw + TAU * minf(1.0, float(now - start) / float(stop - start))


## Real intervals, without GPU timers, screenshots or the script switches.
func _sample() -> bool:
	var frames := PackedFloat64Array()
	var player: Node3D = _main._player
	var yaw := player.rotation.y
	await get_tree().process_frame
	var start := Time.get_ticks_usec()
	var last := start
	var stop := start + int(_sample_seconds * 1000000.0)
	if _walk:
		_walk_path()
	while _walking or (not _walk and last < stop):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append(float(now - last) / 1000.0)
		last = now
		if _sweep:
			_turn(player, yaw, start, stop, now)
	if _sweep:
		player.rotation.y = yaw
	if not _check_load():
		return false
	var n := frames.size()
	var mean := float(last - start) / 1000.0 / n
	var trace := FileAccess.open(_out_dir.path_join("frames.txt"), FileAccess.WRITE)
	if trace != null:
		for ms in frames:
			trace.store_line("%.3f" % ms)
		trace.close()
	frames.sort()
	print("COST frame %.2f ms (%.0f fps), %d frames, p50 %.2f ms, p95 %.2f ms, p99 %.2f ms, worst %.2f ms" % [
		mean, 1000.0 / mean, n, frames[ceili(0.50 * n) - 1], frames[ceili(0.95 * n) - 1], frames[ceili(0.99 * n) - 1], frames[-1]])
	return true


## The mean frame over `sec` seconds, in ms.
func _measure(sec: float) -> float:
	var t0 := Time.get_ticks_usec()
	var f0 := Engine.get_process_frames()
	while Time.get_ticks_usec() - t0 < int(sec * 1000000.0):
		await get_tree().process_frame
	return float(Time.get_ticks_usec() - t0) / 1000.0 / float(maxi(1, Engine.get_process_frames() - f0))


## Off and on four times; the median of (off - the mean of the frames either side).
func _ab(label: String, off: Callable, on: Callable) -> void:
	var ds: Array = []
	for r in 4:
		await _measure(0.3)
		var b1 := await _measure(1.0)
		off.call()
		await _measure(0.3)
		var d := await _measure(1.0)
		on.call()
		await _measure(0.3)
		var b2 := await _measure(1.0)
		ds.append(d - (b1 + b2) * 0.5)
	ds.sort()
	print("COST %-40s %+5.2f ms  (%s)" % [label, (float(ds[1]) + float(ds[2])) * 0.5, ", ".join(ds.map(func(x): return "%+.2f" % x))])


func _off(nodes: Array) -> void:
	for n in nodes:
		n.process_mode = Node.PROCESS_MODE_DISABLED


func _on(nodes: Array) -> void:
	for n in nodes:
		n.process_mode = Node.PROCESS_MODE_INHERIT


## What drawing each picture costs (the window's and every SubViewport that draws): the
## CPU's share of the renderer and the graphics card's. Two seconds standing
## still, or a full repeat of the movement measured above.
func _render_times() -> bool:
	var vps: Array = [get_tree().root]
	# A turn can bring the lake into view. Arm its timer with the
	# others, even if its camera is still off when the sample starts.
	vps.append_array(get_tree().root.find_children("*", "SubViewport", true, false))
	var active := {}
	for v in vps:
		RenderingServer.viewport_set_measure_render_time((v as Viewport).get_viewport_rid(), true)
	var cpu := {}
	var gpu := {}
	var n := 0
	var objects := 0.0
	var calls := 0.0
	var primitives := 0.0
	var player: Node3D = _main._player
	var yaw := player.rotation.y
	var directions := 0
	var start := Time.get_ticks_usec()
	var stop := start + int((_sample_seconds if _sweep else 2.0) * 1000000.0)
	var now := start
	if _walk:
		_walk_path()
	while _walking or (not _walk and now < stop):
		await get_tree().process_frame
		now = Time.get_ticks_usec()
		if _sweep:
			_turn(player, yaw, start, stop, now)
			var cam := player.get_viewport().get_camera_3d()
			if cam != null:
				var z := cam.global_basis.z
				directions |= 1 << (int(z.x > 0) + 2 * int(z.z > 0))
		n += 1
		objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		for v in vps:
			if not is_instance_valid(v):
				continue
			# A disabled viewport can still report its last drawn frame.
			if v is SubViewport and v.render_target_update_mode == SubViewport.UPDATE_DISABLED:
				continue
			active[v] = int(active.get(v, 0)) + 1
			var rid: RID = (v as Viewport).get_viewport_rid()
			cpu[v] = float(cpu.get(v, 0.0)) + RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu[v] = float(gpu.get(v, 0.0)) + RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if _sweep:
		player.rotation.y = yaw
		if directions != 15:
			push_error("COST invalid drawing turn: missed a quadrant")
		else:
			print("COST draw sweep 4/4 directions, %.2f s" % ((now - start) * 0.000001))
	print("COST per frame: %.0f objects, %.0f draw calls, %.0f primitives" % [objects / n, calls / n, primitives / n])
	var tc := 0.0
	var tg := 0.0
	for v in vps:
		if not is_instance_valid(v):
			continue
		RenderingServer.viewport_set_measure_render_time((v as Viewport).get_viewport_rid(), false)
		if not active.has(v):
			continue
		if int(active[v]) < n:
			print("COST coverage %s %d/%d frames" % [v.name, int(active[v]), n])
		# Divide by all frames so a temporary reflection only adds its share.
		var c := float(cpu[v]) / n
		var g := float(gpu[v]) / n
		tc += c
		tg += g
		if c + g >= 0.05:
			if v.get_camera_3d() != null:
				print("COST 3D ", v.get_visible_rect().size, " window ", get_tree().root.size, " ", RetroRender.current_preset())
			print("COST draw %-44s cpu %5.2f ms  gpu %5.2f ms" % [str((v as Node).get_path()).right(44), c, g])
	print("COST draw all: cpu %.2f ms, gpu %.2f ms" % [tc, tg])
	return not _sweep or directions == 15


## The title can stay up long enough to outlive a timer meant for gameplay.
## In camp all closed rooms should be idle and every lodging have three tiers.
func _report_rooms() -> bool:
	var im: Node = _main._interior_manager
	var lodgings: Array = [im._cabin_interior, im._caravan_interior, im._tent_interior]
	var cubes := 0
	var idle_draws := 0
	for room in lodgings:
		cubes += room.cubes.size()
	for room in lodgings + im._service_rooms.values():
		if not room.is_open() and room._viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			idle_draws += 1
	print("COST closed rooms updating %d, baked tiers %d/9, texture candidates %d" % [
		idle_draws, cubes, preload("res://scripts/texture_style.gd")._candidates.size()])
	if not OS.get_cmdline_user_args().has("--verify-rooms"):
		return true
	if idle_draws != 0 or cubes != 9:
		return false
	var baked := 0
	for room in lodgings:
		for tier in [1, 2, 3]:
			var faces: Array = room.cubes.get(tier, [])
			if faces.size() != 6:
				return false
			# Identify just the single-use cameras by their actual window textures.
			for view in room.get_children():
				if view is SubViewport and faces.has(view.get_texture()):
					if view.positional_shadow_atlas_size != 0 or view.render_target_update_mode != SubViewport.UPDATE_DISABLED:
						print("COST face %s atlas %d mode %d" % [view.get_path(), view.positional_shadow_atlas_size, view.render_target_update_mode])
						return false
					baked += 1
			var picture: Image = faces[0].get_image()
			var path := _out_dir.path_join("%s_%d.png" % [room.name, tier])
			if picture == null or picture.is_empty() or picture.save_png(path) != OK:
				return false
	print("COST finished faces %d/54 without shadow atlases, textures %.2f MiB, video %.2f MiB" % [
		baked, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	return baked == 54


func run() -> void:
	if not _report_rooms():
		push_error("COST invalid room views")
		get_tree().quit(1)
		return
	print("COST before uncapping: %.1f Hz, cap %d, vsync %d, sweep %s" % [
		DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()),
		Engine.max_fps, DisplayServer.window_get_vsync_mode(), _sweep])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var last := await _measure(2.0)
	for i in 20:
		var now := await _measure(2.0)
		if absf(now - last) < 0.04 * last:
			break
		last = now
	if not _check_load():
		return
	if not await _sample():
		return
	if _sweep or _walk:
		await _measure(0.5)
	if not await _render_times():
		get_tree().quit(1)
		return
	if OS.get_cmdline_user_args().has("--sample-only"):
		print("COST done")
		get_tree().quit()
		return
	var main: Node = _main
	var top: Array = get_tree().root.get_children().filter(func(c): return c != self)
	await _ab("all the game's scripts", _off.bind(top), _on.bind(top))
	if OS.get_cmdline_user_args().has("--quick"):
		print("COST done")
		get_tree().quit()
		return
	await _ab("main.gd alone", func(): main.set_process(false); main.set_physics_process(false),
		func(): main.set_process(true); main.set_physics_process(true))
	for c in top:
		if c != main:
			await _ab(str(c.name), _off.bind([c]), _on.bind([c]))
	for c in main.get_children():
		await _ab("Main/" + str(c.name), _off.bind([c]), _on.bind([c]))
	print("COST done")
	get_tree().quit()
