extends "res://tools/shot_driver.gd"

## Use the real opening scene, its scaled-down room camera and the GUI event route.
## tools/checks.py gives each run its own APPDATA. In a window --out=DIR saves the views.
const PROFILES = preload("res://scripts/profiles.gd")
const PAGES := {"new": "newcamp", "options": "options", "coop": "coop", "warden": "warden", "load": "camps"}
var _failures: Array[String] = []
var _stage
var _menu
var _cam: Camera3D


func _ready() -> void:
	# The headless display defaults to 64 by 64. Use the same logical canvas as
	# the 720p player and leave real windows at their requested resolution.
	if DisplayServer.get_name() == "headless":
		get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_tree().root.size = Vector2i(1280, 720)
	super._ready()
	_steps = [["wait_menu"], ["wait", 1.0], ["check"]]


func _run_step(step: Array) -> void:
	if step[0] != "check":
		super._run_step(step)
		return
	set_process(false)
	_stage = _main._title_stage
	_menu = _main._main_menu
	_cam = _stage._bi.title_camera()
	print("TITLE canvas ", get_viewport().get_visible_rect().size)
	await _check()
	if "--resume" in OS.get_cmdline_user_args() and _failures.is_empty():
		await _check_resume()
	print("TITLE CHECK: ", "PASS" if _failures.is_empty() else "FAIL " + str(_failures))
	get_tree().quit(0 if _failures.is_empty() else 1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
		print("TITLE failure: ", what)


func _pixel(id: String) -> Vector2:
	var counter = _stage.counter
	return _main.debug_screen_of_cam(_cam, counter.to_global(counter.spot(id)))


func _move(p: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	get_viewport().push_input(motion, true)


func _click(p: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = p
		click.global_position = p
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		get_viewport().push_input(click, true)


func _key(k: Key) -> void:
	for down in [true, false]:
		get_viewport().push_input(_main.debug_key_event(k, down), true)


func _shot(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save_shot(label)


func _check() -> void:
	# A fresh wardens' directory: no clickable keys and no accidental resume.
	if PROFILES.has_profile() or not PROFILES.list_profiles().is_empty():
		_expect(false, "title_check needs empty APPDATA")
		return
	_check_camp()
	_expect(_menu._page == "warden", "first run shows the ID")
	_menu.show_page("main")
	_stage.update(1.0)
	await _shot("empty")
	_click(_pixel("load"))
	_expect(_menu._page == "main" and not _menu._book.select_id("continue"), "empty book")
	PROFILES.create_profile("Richard", 2, 1)
	PROFILES.create_camp("Liblice", 98, false, false)
	_menu.refresh_saves()
	await _shot("home")
	var book = _menu._book
	var line: Vector2 = book.position + Vector2(30, book.ROW0 - 4) * book._k
	_move(line)
	_stage.update(0.04)
	_move(line + Vector2(0, 3 * book.PITCH * book._k))
	_stage.update(0.05)
	_expect(_stage._glance.length() < 0.001, "moving across lines before the dwell")
	_stage.update(0.7)
	_expect(_stage.counter._lit == "coop", "the telephone from the book")
	await _shot("phone")
	_move(Vector2(710, 31))
	_stage.update(1.0)
	_expect(_stage._glance.length() < 0.001 and _stage.counter._lit == "", "empty space releases the view")
	for id in PAGES:
		_menu.show_page("main")
		_stage.update(1.0)
		var p := _pixel(id)
		print("TITLE ", id, " at ", p)
		_expect(get_viewport().get_visible_rect().has_point(p) and not book.get_rect().has_point(p), id + " in view")
		_move(p)
		_expect(_menu._pointed == id and book.items[book._sel].id == id, id + " points to its line")
		_stage.update(0.3)
		_expect(_pixel(id).distance_to(p) < 6.0, id + " stays under pointer")
		await _shot(id)
		_click(p)
		_expect(_menu._page == PAGES[id], "opens " + id)
		await get_tree().process_frame
		await _shot(id + "_open")
		_key(KEY_ESCAPE)
		_expect(_menu._page == "main", "Esc from " + id)
	_menu.show_loading("Loading...")
	_click(_pixel("coop"))
	_expect(_menu._page == "main", "loading blocks the phone")
	_menu.hide_loading()
	_click(_pixel("coop"))
	_expect(_menu._page == "coop", "press without motion")
	_key(KEY_ESCAPE)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_expect(_menu._page == "warden", "keyboard follows the selected telephone")
	_key(KEY_ESCAPE)
	_check_motion()
	var room: Node3D = _stage._bi.room_root()
	var phone := room.get_node("OfficePhone") as Node3D
	var home: Transform3D = _stage.counter._phone_home
	_stage.focus("coop")
	_stage.close()
	_expect(phone.transform == home and not room.has_node("TitleCounter"), "the playable room restored")
	_expect(phone.get_node("PhoneBase").material_overlay == null, "highlight cleared")
	_stage.open()
	_menu.open()
	_expect(_stage.counter != null and _stage._glance == Vector3.ZERO, "the menu opens fresh")
	# Do not free the script cache while the loader is compiling the pub stations.
	var warmup: Node = _main._screen.get_node_or_null("LandWarmup")
	if warmup != null:
		await warmup.tree_exited


## Check the actual structures after all deferred setup and clearing. Successful
## placement alone missed the next item demolishing its neighbours.
func _check_camp() -> void:
	var types: Array[String] = []
	for n in _main.building_manager.get_node("Structures").get_children():
		if not n.is_queued_for_deletion():
			types.append(str(n.get_meta("building_type", "")))
	for item in _main.TITLE_CAMP.PLAN:
		var kind: String = item[0]
		_expect(types.has(kind), "showcase camp missing " + kind)
		types.erase(kind)


## Optional windowed run. Capture a real thumbnail, click it through the GUI,
## and verify the resulting world rather than invoking Continue directly.
func _check_resume() -> void:
	await _main._on_menu_new_camp("U jezera", 81723, false, true, {})
	if not await _wait_play():
		return
	await _shot("desk")
	_main._leave_everything(true)
	await get_tree().create_timer(1.0).timeout
	var path: String = _main.request_manual_save("Title")
	_expect(path != "", "manual save")
	var camp := PROFILES.camp_id
	_main._enter_main_menu()
	await get_tree().create_timer(0.7).timeout
	_check_camp()
	var book = _menu._book
	_expect(book.entry.get("thumb") != null and book.entry.get("name") == "U jezera", "photograph and camp")
	var photo: Vector2 = book.position + Vector2(162, 46) * book._k
	_move(photo)
	await get_tree().create_timer(0.7).timeout
	await _shot("entry")
	_click(photo)
	if not await _wait_play():
		return
	_expect(PROFILES.camp_id == camp and _main.world_generator.world_seed == 81723, "resume from last entry")
	_expect(not _stage.is_open() and not _menu.visible, "back to play")
	await get_tree().create_timer(1.0).timeout
	await _shot("resumed")


func _wait_play() -> bool:
	for frame in 900:
		await get_tree().process_frame
		if _condition_met("gameplay"):
			await get_tree().create_timer(1.0).timeout
			return true
	_expect(false, "waiting for play")
	return false


func _check_motion() -> void:
	var reference: Array[Vector3] = []
	for hz in [30, 60, 144]:
		_stage.focus("")
		_stage._advance(3.0)
		var samples: Array[Vector3] = []
		for id in ["options", "coop", "quit", "load", ""]:
			_stage.focus(id, id == "options")
			for i in int(hz / 6):
				_stage._advance(1.0 / hz)
			samples.append(_stage._glance)
		_stage._advance(1.5)
		_expect(_stage._glance.length() < 0.0001, "settles at %d Hz" % hz)
		if reference.is_empty():
			reference = samples
		for i in samples.size():
			_expect(samples[i].distance_to(reference[i]) < 0.0001, "same pose %d at %d Hz" % [i, hz])
