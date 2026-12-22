extends "res://tools/shot_driver.gd"

## Use the real opening scene, its scaled-down room camera and the GUI event route.
## tools/checks.py gives each run its own APPDATA. In a window --out=DIR saves the views.
const PROFILES = preload("res://scripts/profiles.gd")
const PAGES := {"new": "newcamp", "options": "options", "coop": "coop", "warden": "warden", "load": "camps"}
var _failures: Array[String] = []
var _stage
var _menu
var _cam: Camera3D
var _boot_ground_id := 0


func _ready() -> void:
	# The headless display defaults to 64 by 64. Use the same logical canvas as
	# the 720p player and leave real windows at their requested resolution.
	if DisplayServer.get_name() == "headless":
		get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_tree().root.size = Vector2i(1280, 720)
	super._ready()
	_steps = [["wait_menu"], ["wait", 1.0], ["check"]]


func _process(delta: float) -> void:
	super._process(delta)
	if _boot_ground_id != 0 or not is_instance_valid(_main) or _main == self or _main.get("_startup_bootstrap_complete") != false:
		return
	var world = _main.get("world_generator")
	if world != null:
		var ground = world.get_node_or_null("Terrain/Ground")
		if ground != null:
			_boot_ground_id = ground.get_instance_id()
			var view := ground.get_viewport() as SubViewport
			_expect(view != null and view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "boot leaves the unfinished world off screen")


func _run_step(step: Array) -> void:
	if step[0] != "check":
		super._run_step(step)
		return
	set_process(false)
	_stage = _main._title_stage
	_menu = _main._main_menu
	_cam = _stage._bi.title_camera()
	# Window managers may clamp --resolution to the virtual desktop at startup.
	if "--full-hd" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		var window := get_tree().root
		window.mode = Window.MODE_WINDOWED
		await get_tree().process_frame
		window.borderless = true
		window.size = Vector2i(1920, 1080)
		for frame in 8:
			await get_tree().process_frame
		_expect(get_viewport().get_visible_rect().size == Vector2(1920, 1080), "Full HD canvas")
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
	var ground = _main.world_generator.get_node_or_null("Terrain/Ground")
	_expect(ground != null and ground.get_instance_id() == _boot_ground_id, "boot hands its original terrain to the title")
	_expect(_menu._page == "warden", "first run shows the ID")
	await _check_entrance()
	_menu.show_page("main")
	_stage.update(1.0)
	await _settle()
	await _shot("empty")
	_click(_pixel("load"))
	_expect(_menu._page == "main" and not _menu._book.select_id("continue"), "empty book")
	PROFILES.create_profile("Richard", 2, 1)
	PROFILES.create_camp("Liblice", 98, false, false)
	_menu.refresh_saves()
	await _shot("home")
	var book = _menu._book
	await _settle()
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
		await _settle()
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
		await _settle()
		_expect(_stage._bend >= 1.0 and _stage._bi._viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "the office rests under " + id)
		await _shot(id + "_open")
		_key(KEY_ESCAPE)
		_expect(_menu._page == "main", "Esc from " + id)
	await _settle()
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
	_check_name()
	await _check_arrival()
	await _check_counter()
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


## A full-screen close-up used to stay on top of the loading plate. Start
## on a real form, including its LineEdit, and interrupt a call at the phone.
func _check_arrival() -> void:
	var card = _menu._loading
	var office = _stage._bi
	_menu.show_page("newcamp")
	var form = _menu._desk.page
	form._name.text = "Příliš žluťoučký kemp"
	_menu.show_loading("Generating a fresh camp...", form._name.text, card.Visit.NEW)
	_expect(card.visible and not _menu._desk.visible and not _menu._root.visible, "an opaque layer above both pages")
	_expect(not _stage._hold and office._viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "the covered office rests")
	_expect(office._crt_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "the covered CRT rests")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_click(_pixel("coop"))
	_expect(_menu._page == "newcamp" and card.visible, "a covered form ignores the keys and pointer")
	_menu.advance_loading("Furnishing the rooms", 0.6)
	var before: Vector2i = get_tree().root.size
	if DisplayServer.get_name() == "headless":
		get_tree().root.size = Vector2i(1920, 1080)
		await get_tree().process_frame
		_expect(card._canvas.size == Vector2(1920, 1080), "the counter covers a resized window")
		get_tree().root.size = before
		await get_tree().process_frame
	_expect(card.visible and not card._bar.sweep and is_equal_approx(card._bar.value, 0.6), "loading progress survives layout")
	_expect(card.destination == "PŘÍLIŠ ŽLUŤOUČKÝ KEMP", "the new camp has its own sign")
	await _shot("arrival")
	_menu.hide_loading()
	_expect(_menu._desk.visible and form._name.text == "Příliš žluťoučký kemp", "the same application returns")
	_menu.show_page("coop")
	_menu._desk.page.address = "127.0.0.1"
	_menu.show_call()
	_expect(card._bar.sweep and card.destination.is_empty(), "a call has no local camp or fabricated progress")
	await _shot("calling")
	_main._coop_camp._on_join_failed("No answer.")
	_expect(_menu._page == "coop" and _menu._desk.visible and _menu._desk.page.address == "127.0.0.1", "failed call keeps its number")
	_expect(_stage._hold, "failed call restores dusk")
	_key(KEY_ESCAPE)
	await _settle()
	_expect(office._viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "back at the office its camera runs again")
	_expect(office._crt_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "back at the office the CRT runs again")
	await _main._on_menu_load_requested("")
	_expect(not card.visible and not card._bar.can_process() and _menu._root.visible, "failed save leaves no running loader")
	_expect(_stage.pick(_pixel("coop") / _menu._root.size) == "coop", "the phone works after a failed save")


## The counter and the book come to rest and stay there: nothing worked out, nothing drawn.
func _settle() -> void:
	var until := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if not _menu._entrance.running() and not _menu._desk.is_processing() and not _menu._book.is_processing():
			return
	_expect(false, "the menu comes to rest on " + _menu._page)


## From the dark: the lamp, the monitor, then the first page. A key has it all there at once
## and is only that; a page asked for by name does too.
func _check_entrance() -> void:
	var office = _stage._bi
	_menu._entrance.finish()
	_menu._entrance._warm = false
	_menu.open()
	_expect(_menu._entrance.running() and not office._desk_lamp_on and not office.title_crt().is_on(), "the title starts dark")
	while _menu._entrance.warming():
		await get_tree().process_frame
	await get_tree().process_frame
	_expect(_menu._page == "warden" and _menu._desk.bend() < 0.01, "the counter waits for the light")
	_key(KEY_ESCAPE)
	_expect(not _menu._entrance.running() and office._desk_lamp_on and office.title_crt().is_on(), "a key lights it all")
	await _settle()
	_expect(_menu._page == "warden" and _menu._desk.bend() >= 1.0, "that key did nothing else")


## The game's name on the CRT, in English in every language, whole in the view whatever the
## menu points at.
func _check_name() -> void:
	var crt = _stage._bi.title_crt()
	var words: Array = []
	for c in crt._picture.get_children():
		words.append(c.get_text() if c.has_method("get_text") else str(c.get("text")))
		_expect(not c.can_translate_messages(), "the name is not translated")
	_expect(words == ["CURSED", "CAMP", "MANAGER", "SIMULATOR"], "the name on the CRT %s" % [words])
	for id in ["continue", "new", "load", "coop", "warden", "options"]:
		_stage.focus(id)
		_expect(_stage._aim.x <= _stage.TURN_RIGHT + 0.001, "the view leaves the name whole for " + id)
	_stage.focus("")


## Every page in both languages: nothing on it reaches past the counter seen in a Full HD
## window, the arrows get to every thing on it, and back again shuts it.
func _check_counter() -> void:
	var desk = _menu._desk
	var whole := Rect2(0, 0, desk.W, desk.H)
	var was: String = PROFILES.profile_lang()
	for lang in ["en", "cs"]:
		PROFILES.set_profile_lang(PROFILES.profile_id, lang)
		for name in ["camps", "saves", "newcamp", "coop", "options"]:
			_menu.show_page(name)
			var views: Array = [""]
			if name == "options":
				views = desk.page.SHEETS.map(func(s: Array) -> String: return "tape:" + str(s[0]))
			elif name == "newcamp":
				views = ["story", "sandbox"]
			elif name == "camps" or name == "saves":
				views = ["", "delete"]
			for view in views:
				if view != "":
					desk.page.click(view)
				var what := "%s %s %s" % [name, view, lang]
				var stops: Array = desk._stops()
				for s in stops:
					_expect(whole.encloses(s["rect"]), "%s: %s past the counter %s" % [what, s["id"], s["rect"]])
				var seen := {}
				var todo: Array = [str(desk.page.start())]
				while not todo.is_empty():
					var at: String = todo.pop_back()
					if seen.has(at):
						continue
					seen[at] = true
					for way in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
						desk.focus(at)
						desk._go(way)
						todo.append(desk.hovered())
				for s in stops:
					_expect(seen.has(str(s["id"])), "%s: the arrows miss %s" % [what, s["id"]])
			_menu.show_page("main")
	PROFILES.set_profile_lang(PROFILES.profile_id, was)
	await _settle()
	_expect(not desk.visible and _menu._book.is_here(), "the counter goes down again")


## Check the actual structures after all deferred setup and clearing. Successful
## placement alone missed the next item demolishing its neighbours.
func _check_camp() -> void:
	_expect(_main.world_generator.world_seed == _main.TITLE_CAMP.SEED, "fixed title seed")
	var grid = _main.grid_manager
	_expect(grid.get_tile(Vector2i(0, grid.grid_height - 1)).tile_type == grid.TILE_LAKE, "showcase shore")
	_expect(grid.get_tile(Vector2i(15, 0)).tile_type == grid.TILE_RESERVED, "showcase entrance")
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
	var rooms = _main._interior_manager
	var views := [rooms._cabin_interior, rooms._tent_interior, rooms._caravan_interior, rooms._service_interior]
	_expect(rooms._warm_views.size() == views.size(), "four room views at handoff")
	var seen := {}
	var peak := 0
	for frame in 6:
		if DisplayServer.get_name() == "headless":
			await get_tree().process_frame
		else:
			await RenderingServer.frame_pre_draw
		# Inspect the actual viewports before queued one-shot updates retire.
		var drawing := 0
		for room in views:
			if room._viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
				seen[room.name] = true
				drawing += 1
		peak = maxi(peak, drawing)
		if drawing > 0:
			_expect(drawing == 1, "overlapping warm cameras")
			_expect(rooms._cabin_interior.cubes.is_empty(), "warm view and window cube overlap")
		if not rooms._warming_views:
			break
	print("TITLE handoff ", seen.keys(), " simultaneous room cameras ", peak)
	_expect(seen.size() == views.size(), "every new room seen before the distant windows")
	if not await _wait_play():
		return
	for room in views:
		_expect(room._viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "closed view of " + str(room.name))
	if DisplayServer.get_name() != "headless":
		var faces := 0
		for lodging in [rooms._cabin_interior, rooms._tent_interior, rooms._caravan_interior]:
			for tier in [1, 2, 3]:
				var baked: Array = lodging.cubes.get(tier, [])
				for child in lodging.get_children():
					if child is SubViewport and baked.has(child.get_texture()) and child.render_target_update_mode == SubViewport.UPDATE_DISABLED and child.positional_shadow_atlas_size == 0:
						faces += 1
		print("TITLE distant windows ", faces, "/54 resting")
		_expect(faces == 54, "all window faces finished after handoff")
	await _shot("desk")
	_main._leave_everything(true)
	await get_tree().create_timer(1.0).timeout
	var outside := _main._world_3d.get_viewport() as SubViewport
	_expect(outside.render_target_update_mode != SubViewport.UPDATE_DISABLED, "leaving the desk restores the outdoor view")
	var path: String = _main.request_manual_save("Title")
	_expect(path != "", "manual save")
	var camp := PROFILES.camp_id
	_main._enter_main_menu()
	await get_tree().create_timer(0.7).timeout
	_check_camp()
	var book = _menu._book
	_expect(book.entry.get("thumb") != null and book.entry.get("name") == "U jezera", "photograph and camp")
	await _settle()
	var photo: Vector2 = book.position + book.PHOTO.get_center() * book._k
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
