extends "res://tools/shot_driver.gd"

## What the camp's own code costs a frame: uncapped and without sync, once the frame time has
## settled (it falls for the first ~20 s while things finish loading), each part's processing
## is turned off and on four times and the median difference printed. The rest of the frame is
## the engine's (drawing, physics, nodes). Lines "COST ...".
##   godot --path godot --audio-driver Dummy --resolution 1280x720 res://tools/frame_cost.tscn -- --out=DIR [--quick]
## --quick: the frame, what drawing costs and all the scripts together, no part by part (a
## before-and-after of one change, run turn about with the old files).
## --full: a camp as it is played: seven lodgings and two lamps, the guests in, at night
## with two night things out, the warden among the lodgings near the lake. --full --day: the
## same by day, the guests about (the night's hours on the clock lose them for now).
## 2. 12. 2026, an empty new camp on day 1 at ~17.5 ms a frame: RetroMaterials 4.2 ms (its
## rolling check of 400 nodes a frame), main.gd's own 2.7 ms, the world under Seat1 ~0.6,
## all the game's scripts 7.4 ms. After RetroMaterials looked a share a frame and the light and
## the crosshair's line went to 20 and 30 a second, turn about with the old files: 15.7 and
## 16.4 ms before, 12.8 and 11.1 after; drawing ~2 ms of the CPU and ~3 of the card.

const C := "get_tree().root.get_node('FrameCost')"
const DEV_ACTIONS := preload("res://scripts/dev/dev_actions.gd")


func _ready() -> void:
	super._ready()
	_steps = [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 4.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 3.0],
	]
	if OS.get_cmdline_user_args().has("--full"):
		_steps.append_array([
			["money", 200000], ["clear", 7, 3, 12, 8], ["wait", 0.5],
			["build", "cabin_1", 8, 4, 0], ["build", "cabin_1", 11, 4, 0], ["build", "cabin_1", 14, 4, 0], ["build", "cabin_1", 17, 4, 0],
			["build", "tent_1", 8, 8, 0], ["build", "tent_1", 10, 8, 0], ["build", "tent_1", 12, 8, 0], ["build", "tent_1", 14, 8, 0],
			["build", "lamp_post", 16, 8, 0], ["build", "lamp_post", 18, 8, 0], ["wait", 1.0], ["prep_all"], ["shot", "full_0_built"],
			["book", "Novak family", "quiet_guy", 2, 3, 0], ["book", "Pepa", "drunk", 2, 3, 0], ["book", "Kristyna", "cheap_chick", 2, 3, 0],
			["book", "Trampove", "tramp", 2, 3, 0], ["book", "Dvorakovi", "family", 2, 3, 0], ["book", "Houbari", "picker", 2, 3, 0],
			["book", "Mirek", "quiet_guy", 2, 3, 0], ["book", "Lada", "drunk", 2, 3, 0],
			["wait", 3.0], ["hours", 0.25], ["wait", 6.0], ["hours", 0.25], ["wait", 6.0], ["prep_all"], ["shot", "full_1_guests"],
		])
		if not OS.get_cmdline_user_args().has("--day"):
			_steps.append_array([
				["eval", C + ".to_night()"], ["wait", 3.0], ["prep_all"],
				["eval", "debug_spawn_enemy('silent_man')"], ["eval", "debug_spawn_enemy('tourist')"], ["wait", 2.0],
			])
		_steps.append_array([["player", 12, 12, 0.0], ["wait", 2.0], ["shot", "full_2_view"]])
	_steps.append_array([["eval", C + ".run()"], ["wait", 900.0]])


## The clock on to 22:12 an hour at a time (each hour's rolls, as developer mode does it).
func to_night() -> void:
	DEV_ACTIONS.to_hour(_main, 22.2)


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
## CPU's share of the renderer and the graphics card's, over two seconds.
func _render_times() -> void:
	var vps: Array = [get_tree().root]
	for v in get_tree().root.find_children("*", "SubViewport", true, false):
		if (v as SubViewport).render_target_update_mode != SubViewport.UPDATE_DISABLED:
			vps.append(v)
	for v in vps:
		RenderingServer.viewport_set_measure_render_time((v as Viewport).get_viewport_rid(), true)
	var cpu := {}
	var gpu := {}
	var n := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await get_tree().process_frame
		n += 1
		for v in vps:
			if not is_instance_valid(v):
				continue
			var rid: RID = (v as Viewport).get_viewport_rid()
			cpu[v] = float(cpu.get(v, 0.0)) + RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu[v] = float(gpu.get(v, 0.0)) + RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var tc := 0.0
	var tg := 0.0
	for v in cpu:
		var c := float(cpu[v]) / n
		var g := float(gpu[v]) / n
		tc += c
		tg += g
		if c + g >= 0.05:
			print("COST draw %-44s cpu %5.2f ms  gpu %5.2f ms" % [str((v as Node).get_path()).right(44), c, g])
	print("COST draw all: cpu %.2f ms, gpu %.2f ms" % [tc, tg])


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var last := await _measure(2.0)
	for i in 20:
		var now := await _measure(2.0)
		if absf(now - last) < 0.04 * last:
			break
		last = now
	var by := {}
	for g in CoreRoot.get_state().guests:
		if g is Dictionary:
			by[str(g.get("status", ""))] = int(by.get(str(g.get("status", "")), 0)) + int(g.get("party_size", 1))
	print("COST guests by status %s" % [by])
	print("COST frame %.2f ms (%.0f fps), guests %d, night things %d, %02d:%02d" % [last, 1000.0 / last, CoreRoot.get_state().guests.size(),
		(_main.get("_enemy_brains") as Array).size() if _main.get("_enemy_brains") is Array else -1, int(_main.get("_time_of_day_hours")), int(fposmod(float(_main.get("_time_of_day_hours")), 1.0) * 60.0)])
	await _render_times()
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
