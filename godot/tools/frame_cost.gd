extends "res://tools/shot_driver.gd"

## What the camp's own code costs a frame: uncapped and without sync, once the frame time has
## settled (it falls for the first ~20 s while things finish loading), each part's processing
## is turned off and on four times and the median difference printed. The rest of the frame is
## the engine's (drawing, physics, nodes). Lines "COST ...".
##   godot --path godot --audio-driver Dummy --resolution 1280x720 res://tools/frame_cost.tscn -- --out=DIR
## 2. 12. 2026, an empty new camp on day 1 at ~17.5 ms a frame: RetroMaterials 4.2 ms (its
## rolling check of 400 nodes a frame), main.gd's own 2.7 ms, the world under Seat1 ~0.6,
## all the game's scripts 7.4 ms.

const C := "get_tree().root.get_node('FrameCost')"


func _ready() -> void:
	super._ready()
	_steps = [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 4.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 3.0],
		["eval", C + ".run()"], ["wait", 600.0],
	]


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


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var last := await _measure(2.0)
	for i in 20:
		var now := await _measure(2.0)
		if absf(now - last) < 0.04 * last:
			break
		last = now
	print("COST frame %.2f ms (%.0f fps)" % [last, 1000.0 / last])
	var main: Node = _main
	var top: Array = get_tree().root.get_children().filter(func(c): return c != self)
	await _ab("all the game's scripts", _off.bind(top), _on.bind(top))
	await _ab("main.gd alone", func(): main.set_process(false); main.set_physics_process(false),
		func(): main.set_process(true); main.set_physics_process(true))
	for c in top:
		if c != main:
			await _ab(str(c.name), _off.bind([c]), _on.bind([c]))
	for c in main.get_children():
		await _ab("Main/" + str(c.name), _off.bind([c]), _on.bind([c]))
	print("COST done")
	get_tree().quit()
