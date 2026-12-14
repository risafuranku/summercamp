extends SceneTree

## The first installed picture of every category must be the one selected at
## boot, and again for a different tint in a new room, without a colour scan.
const STYLE = preload("res://scripts/texture_style.gd")
const LAND = preload("res://scripts/town/land_warmup.gd")

var _steps := 0


func _initialize() -> void:
	_run.call_deferred()


func _step(_text: String, _progress: float) -> void:
	_steps += 1
	await process_frame


func _run() -> void:
	var a := STYLE.new()
	var b := STYLE.new()
	var t0 := Time.get_ticks_usec()
	await a.ensure_loaded_stepped(_step, 0.45, 0.62)
	var prev := _steps
	await b.ensure_loaded_stepped(_step, 0.45, 0.62)
	var ok := prev > 0 and prev == _steps
	var paths := {}
	for category in STYLE.CATEGORY_OVERRIDES:
		var expected := STYLE.TEXTURE_ROOT.path_join(str(STYLE.CATEGORY_OVERRIDES[category][0]))
		var tex := a.pick_texture(category, Color.WHITE)
		if tex == null or tex.resource_path != expected or tex != b.pick_texture(category, Color.BLACK):
			print("Unexpected texture for ", category)
			ok = false
		paths[expected] = true
	ok = ok and not STYLE._candidates_loaded and STYLE._candidates.is_empty()
	# The loader works backwards. All these pictures must precede the
	# town and the motel, including categories sharing one file.
	var warmup := LAND.new()
	warmup.set_process(false)
	root.add_child(warmup)
	var priority := warmup._todo.slice(-paths.size() - LAND.FIRST.size())
	warmup.free()
	for path in paths.keys() + LAND.FIRST:
		if priority.count(path) != 1:
			print("Unexpected loading priority for ", path)
			ok = false
	print("TEXTURE CHECK: %s (%d categories, %d paths, %d updates, %.1f ms)" % [
		"PASS" if ok else "FAIL", STYLE.CATEGORY_OVERRIDES.size(), paths.size(), _steps,
		float(Time.get_ticks_usec() - t0) * 0.001])
	quit(0 if ok else 1)
