extends Control

## Builder 98, the site planner (shareware, Stavitel software). Runs in its window on the
## camp computer: the isometric map (crt_map_panel.gd) with the menu over it and the line
## of what goes on under it (builder/ticker.gd), and down the right side the palette
## (builder/palette.gd): the cash, the camp in miniature, the tools and the catalogue.
## What is for sale is builder/catalogue.gd's.
##
## setup(), focus_map(), set_day_mode() are what builder_app.gd calls.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const SPONSOR = preload("res://core/systems/sponsor_rules.gd")
signal exit_requested
signal message_requested(title: String, text: String, kind: String)
## A Yes/No question; `on_yes` runs on Yes (builder_app.gd asks it in a message box).
signal confirm_requested(title: String, text: String, on_yes: Callable)
## Another program wanted (the building card's GuestRack button).
signal program_requested(app_id: String)
## The title picture has gone (builder_app.gd shows the shareware nag after it).
signal splash_finished

const T = preload("res://scripts/os98/os_theme.gd")
const LANG = preload("res://scripts/lang.gd")
const OS_KEYS = preload("res://scripts/os98/os_keys.gd")
const MAP_PANEL_SCRIPT = preload("res://scripts/crt_map_panel.gd")
const MAP3D_SCRIPT = preload("res://scripts/builder/map3d.gd")
const UPKEEP_RULES = preload("res://core/systems/maintenance_rules.gd")
## Keys (the panel's 1-9 are the computer's tabs; S stands you up, D leans you out).
const CATEGORY_KEYS := {KEY_F1: "housing", KEY_F2: "washrooms", KEY_F3: "food", KEY_F4: "fun", KEY_F5: "decor"}
const TOOL_KEYS := {KEY_B: "demolish", KEY_P: "path", KEY_L: "lamp_post", KEY_K: "plot"}
const OVERLAY_SHORT := {"": "Off", "condition": "Wear", "power": "Power", "rooms": "Rooms", "light": "Light"}

const CATALOGUE = preload("res://scripts/builder/catalogue.gd")
const PALETTE = preload("res://scripts/builder/palette.gd")
const ODOMETER = preload("res://scripts/builder/odometer.gd")
const TICKER = preload("res://scripts/builder/ticker.gd")
const TICKER_H := 18.0
const MENU_H := 20.0
## Builder's own clicks (ElevenLabs, tools/audiogen/prompts_builder.tsv): every button,
## card, window and tool has its sound, as in RCT and Theme Hospital.
const UI_SFX := "res://assets/sfx/builder/ui_%s.mp3"
## Builder's title window while it loads (scripts/builder/splash.gd: a 1998 program's,
## drawn; until 2. 11. a painted picture, S9).
const SPLASH = preload("res://scripts/builder/splash.gd")
const SPLASH_SEC := 2.2
const SPLASH_LINES := ["Reading the site plan...", "Counting the trees...", "Measuring the lake...", "Checking the licence..."]

var _grid_manager
var _building_manager
var _map_panel: Control
var _map3d                    # the hidden 3D view (scripts/builder/map3d.gd)
var _grip: Control            # its button: the corner grip at the message line's end
var _grip_hover := false
## (The camera with legs is gone, 4. 11.: W A S D move the map whenever Builder is the screen.)
## (standing, a step: it walks while the map moves).
var _restore_3d := true
var _palette: Panel
## Coins flying from the building that earned them to the cash (guests paying for their
## rooms, the businesses' takings): {from, t, life} on a layer over everything.
const COIN_TEX := "res://assets/textury/builder/coin.png"
var _coin_tex: Texture2D = load(COIN_TEX) if ResourceLoader.exists(COIN_TEX) else null
var _coin_layer: Control
var _coins: Array = []
var _coin_cd := 0.0
var _coin_scan := 0.0
var _takings_seen: Dictionary = {}
var _paid: Dictionary = {}       # coord -> amount waiting to fly (batched)
## No tune of its own: it played over the office's radio (the user 30. 10.).
## The tool in hand on the pointer over the map (os_shell.tool_cursor).
const TOOL_CURSORS := {
	"demolish": "res://assets/textury/builder/tb2_bulldoze.png",
	"path": "res://assets/textury/builder/tb2_path.png",
	"lamp_post": "res://assets/textury/builder/tb2_lamp.png",
	"plot": "res://assets/textury/builder/tb2_plot.png",
	"": "",
	"*": "res://assets/textury/builder/cur_blueprint.png",
}
var _cursor_tex: Dictionary = {}
var _selected := ""
var _icon_cache: Dictionary = {}
var _sfx: AudioStreamPlayer
var _tick := 0.0
var _splash: Control
var _splash_t := -1.0
## The view has been put on the camp once (it is the player's to move after that).
var camp_focused := false
## The building card: what a clicked building is and what can be done about it.
var _inspect: Control
var _insp: Dictionary = {}     # {type, origin, footprint, root} from the map
var _insp_view: Dictionary = {} # what the card shows, worked out on refresh
var _insp_btns: Dictionary = {}
## The message line at the foot of the map (scripts/builder/ticker.gd).
var _ticker: Control
var _ui_players: Dictionary = {}
var _deny_cd := 0.0
## The map's own sound under the pointer (crt_map_panel.sound_under_pointer): the lake,
## the woods, the playground, a pub, the camp; a quiet loop each, crossfading as the
## pointer goes over the map, from the PC's speaker.
const AMB_DB := -26.0
var _amb: Dictionary = {}
var _amb_kind := ""
var _amb_t := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	theme = T.get_theme()
	_build_ui()
	INSTANCE.bus(self).money_changed.connect(_on_money_changed)
	_refresh_info()


func _on_money_changed(_amount: int) -> void:
	_refresh_info()


func setup(grid_mgr, building_mgr) -> void:
	_grid_manager = grid_mgr
	_building_manager = building_mgr
	if _map_panel != null:
		_map_panel.setup(_grid_manager, _building_manager)
		_map_panel.view_rot = int(_shell_stored("builder_view", 1))
	_refresh_info()


func focus_map() -> void:
	if _map_panel != null:
		_map_panel.call_deferred("grab_focus")


func set_day_mode(_is_day: bool) -> void:
	pass   # (the night is CoreRoot's: _tick_night)


## At night Builder looks at the camp and builds nothing (playtest 13. 11.: "at night the
## Builder open, not to build or edit, but to look at the camp"): the tool in hand put away,
## the tools and the catalogue greyed and taking no click, a building's card without its
## upgrade, lamp, crew and demolish.
var _night_view := false


func _tick_night() -> void:
	var n: bool = CoreRoot != null and INSTANCE.core(self).is_night()
	if n == _night_view:
		return
	_night_view = n
	if n and _selected != "":
		_select("")
	_palette.set_night(n)
	_refresh_inspector()


# ── layout ───────────────────────────────────────────────────────────────────

func _build_ui() -> void:
	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_menu()
	var well := Panel.new()
	well.name = "MapWell"
	well.add_theme_stylebox_override("panel", T.box("field", Color8(0, 0, 0), Vector4.ZERO))
	add_child(well)
	_map_panel = MAP_PANEL_SCRIPT.new()
	add_child(_map_panel)
	_map_panel.status_changed.connect(_on_status)
	_map_panel.tool_canceled.connect(func(): _select(""))
	_map_panel.put_away_requested.connect(_put_away)
	_map_panel.building_clicked.connect(_on_building_clicked)
	_map_panel.guest_clicked.connect(_on_guest_clicked)
	_map3d = MAP3D_SCRIPT.new()
	_map_panel.add_child(_map3d)
	_map_panel.map3d = _map3d
	_map3d.left_3d.connect(func(): _grip.queue_redraw())
	if INSTANCE.bus(self).has_signal("BuildConfirmed"):
		EventBus.BuildConfirmed.connect(_on_build_for_nag)
	_palette = PALETTE.new()
	_palette.setup(self)
	_palette.mini.map = _map_panel
	_palette.tool_picked.connect(_select)
	_palette.action.connect(_on_action)
	add_child(_palette)
	_build_grip()
	_ticker = TICKER.new()
	add_child(_ticker)
	add_child(_ticker.popup)
	_ticker.go_to.connect(_go_to)
	_ticker.follow.connect(func(id: int):
		ui_sound("open")
		_on_guest_clicked(id)
		_following = true
		_follow_btn.set_pressed_no_signal(true))
	_build_inspector()
	_build_guest_card()
	_build_splash()
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	if _map_panel == null:
		return
	var w := size.x - PALETTE.W
	_palette.position = Vector2(w, 0)
	_palette.size = Vector2(PALETTE.W, size.y)
	var well: Control = get_node("MapWell")
	well.position = Vector2(0, MENU_H)
	well.size = Vector2(w, size.y - MENU_H - TICKER_H)
	_map_panel.position = well.position + Vector2(2, 2)
	_map_panel.size = well.size - Vector2(4, 4)
	_ticker.position = Vector2(0, size.y - TICKER_H)
	_ticker.size = Vector2(w - _grip.size.x, TICKER_H)
	_ticker.popup.position = well.position + Vector2(8, 8)
	_grip.position = Vector2(w - _grip.size.x, size.y - TICKER_H)
	for card in [_inspect, _gcard]:
		if card != null:
			_place_card(card)
	if _splash != null:
		_splash.size = size


## A card in the map's bottom right corner; in the left one when it would lie over the
## building it is about.
func _place_card(card: Control) -> void:
	var r := _map_panel.get_rect()
	var at := (r.end - card.size - Vector2(6, 6)).floor()
	if card == _inspect and not _insp.is_empty() and _map_panel.grid_manager != null:
		var p: Vector2 = r.position + _map_panel.cell_screen_point(_insp["origin"])
		if Rect2(at, card.size).grow(20.0).has_point(p):
			at.x = r.position.x + 6.0
	card.position = at


func _build_menu() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(2, 1)
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	var menus := {
		"File": ["Site report", "New site...", "-", "Exit"],
		"View": ["Zoom in", "Zoom out", "Rotate building  (R)", "Turn the view  (T)", "-", "Overlay: off", "Overlay: wear", "Overlay: power", "Overlay: rooms", "Overlay: light at night"],
		"Help": ["Keys", "Help topics", "Register...", "-", "About Builder 98"],
	}
	for name in menus:
		var b := MenuButton.new()
		b.text = name
		b.flat = true
		b.switch_on_hover = true
		var pm := b.get_popup()
		for entry in menus[name]:
			if entry == "-":
				pm.add_separator()
			else:
				pm.add_item(entry)
		pm.index_pressed.connect(func(i: int): _menu(pm.get_item_text(i)))
		row.add_child(b)


func _menu(item: String) -> void:
	match item:
		"Exit":
			exit_requested.emit()
		"Zoom in":
			_map_panel.apply_zoom_step(1)
		"Zoom out":
			_map_panel.apply_zoom_step(-1)
		"Rotate building  (R)":
			_map_panel.rotate_selected_building(1)
		"Turn the view  (T)":
			turn_view(1)
		"Site report":
			message_requested.emit("Site report", _site_report(), "info")
		"New site...":
			message_requested.emit("Builder 98", "The shareware version plans one site only.\n\nRegistered copies too: one camp, one site.", "info")
		"Overlay: off":
			_set_overlay("")
		"Overlay: wear":
			_set_overlay("condition")
		"Overlay: power":
			_set_overlay("power")
		"Overlay: rooms":
			_set_overlay("rooms")
		"Overlay: light at night":
			_set_overlay("light")
		"Keys":
			message_requested.emit("Builder 98 - Keys", "B  bulldozer        P  path        L  lamp\nF1 housing   F2 washrooms   F3 food   F4 fun   F5 decor\nR  turn the building     T  turn the view     X  put the tool away\nO  overlay (wear, power, rooms, light)\nW A S D, arrows  move the map (Shift faster)     +/-  zoom     Ctrl+Z  undo today's build\n\nNo tool in hand: click a building for its card.", "info")
		"Help topics":
			message_requested.emit("Builder 98 Help", "Cannot open BUILDER.HLP.\n\nThe file is missing or damaged.\n\n(Help > Keys still works.)", "error")
		"Register...":
			_register_dialog()
		"About Builder 98":
			_about_dialog()


## The palette's plain buttons.
func _on_action(id: String) -> void:
	if id != "turn_view":
		ui_sound("button")
	match id:
		"turn_view":
			turn_view(1)
		"zoom_in":
			_map_panel.apply_zoom_step(1)
		"zoom_out":
			_map_panel.apply_zoom_step(-1)
		"overlay":
			_next_overlay()
		"graphs":
			toggle_graphs()
		"rotate":
			_map_panel.rotate_selected_building(1)
		"undo":
			_map_panel.undo_last()


## The window's corner grip, as every one of 1998 had; its dots make a little
## cube, and a click on it turns the map into the camp in 3D (and back). No tooltip.
func _build_grip() -> void:
	_grip = Control.new()
	_grip.name = "Grip"
	_grip.size = Vector2(18, TICKER_H)
	_grip.mouse_filter = Control.MOUSE_FILTER_STOP
	_grip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_grip.draw.connect(_draw_grip)
	_grip.mouse_entered.connect(func():
		_grip_hover = true
		_grip.queue_redraw())
	_grip.mouse_exited.connect(func():
		_grip_hover = false
		_grip.queue_redraw())
	_grip.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_grip.accept_event()
			toggle_3d())
	add_child(_grip)


func _draw_grip() -> void:
	var lit: bool = _map3d != null and (_map3d.on or _map3d.busy())
	_grip.draw_style_box(T.box("well" if lit else "thin_raised", T.LIGHT if _grip_hover else T.FACE, Vector4.ZERO), Rect2(Vector2.ZERO, _grip.size))
	# A cube's edges in the size grip's embossed dots (a light pixel, its shadow under
	# it); on, its faces lit blue.
	var o := Vector2(3, 2)
	var top := Vector2(6, 1)
	var ul := Vector2(1, 4)
	var ur := Vector2(11, 4)
	var mid := Vector2(6, 7)
	var bl := Vector2(1, 10)
	var br := Vector2(11, 10)
	var bot := Vector2(6, 13)
	if lit:
		_grip.draw_colored_polygon(PackedVector2Array([o + top, o + ur, o + mid, o + ul]), Color8(150, 200, 255))
		_grip.draw_colored_polygon(PackedVector2Array([o + ul, o + mid, o + bot, o + bl]), Color8(70, 120, 200))
		_grip.draw_colored_polygon(PackedVector2Array([o + mid, o + ur, o + br, o + bot]), Color8(30, 60, 130))
	var hi := Color8(255, 255, 255)
	var lo := Color8(10, 25, 70) if lit else Color8(128, 128, 128)
	for e in [[top, ul], [top, ur], [ul, mid], [ur, mid], [ul, bl], [ur, br], [mid, bot], [bl, bot], [br, bot]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		for k in range(0, n + 1, 2):
			var q := (o + a.lerp(b, float(k) / float(maxi(1, n)))).round()
			_grip.draw_rect(Rect2(q + Vector2.ONE, Vector2.ONE), lo)
			_grip.draw_rect(Rect2(q, Vector2.ONE), hi)


## W A S D are the map's while Builder is the screen you look at (not on the other monitor
## or out of the office window, nor with a field to type in).
func walk_keys() -> bool:
	if not is_visible_in_tree() or not OS_KEYS.here(self):
		return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return false
	var s := _shell_node()
	return s == null or not bool(s.get_meta("look_away", false))


func _tick_walk(_delta: float) -> void:
	_map_panel.set("wasd", walk_keys())


## The map between the 2D sprites and the camp's own 3D world; the PC remembers which.
func toggle_3d() -> void:
	if _map3d == null or _map3d.busy():
		return
	if _map3d.on:
		_map3d.leave()
		_store("builder_3d", false)
	elif _map3d.enter():
		_store("builder_3d", true)
		_map_panel.call_deferred("grab_focus")
	_grip.queue_redraw()


func _store(key: String, value: Variant) -> void:
	var s := _shell_node()
	if s != null:
		s.call("store", key, value)


# ── tools ────────────────────────────────────────────────────────────────────

func _click() -> void:
	ui_sound("button")


## One of Builder's own sounds (button, card, open, close, tool, deny), from the PC's
## speaker: as loud as the room has it (os_shell.sound_db).
func ui_sound(id: String, db := -10.0) -> void:
	var path := UI_SFX % id
	if not ResourceLoader.exists(path):
		path = "res://assets/sfx/os98/click.mp3"
	var p: AudioStreamPlayer = _ui_players.get(id)
	if p == null:
		p = AudioStreamPlayer.new()
		p.stream = load(path)
		add_child(p)
		_ui_players[id] = p
	var shell = _shell_node()
	var room := float(shell.call("sound_db")) if shell != null and shell.has_method("sound_db") else 0.0
	if room <= -60.0:
		return
	p.volume_db = db + room
	p.pitch_scale = randf_range(0.96, 1.04)
	p.play()


## The map to a place (the message line's click): there, and its card if it has one.
func _go_to(coord: Vector2i) -> void:
	ui_sound("open")
	_map_panel.debug_center_on(coord)
	var info: Dictionary = _map_panel.structure_at(coord)
	if not info.is_empty():
		_on_building_clicked(info)
		_map_panel.inspect_origin = info.get("origin", Vector2i(-1, -1))
		_map_panel.inspect_footprint = info.get("footprint", Vector2i.ONE)


## A sponsor's billboard is in the catalogue only while an accepted deal waits for it
## (core/systems/sponsor_rules.gd; 1. 12. „Týdně, dokud stojí“).
func offered(type: String) -> bool:
	if type != SPONSOR.TYPE:
		return true
	var st = INSTANCE.core(self).get_state()
	return st != null and SPONSOR.unplaced(SPONSOR.books(st.offers if st.offers is Dictionary else {})) > 0


## The camp's Atlas rating has not opened this blueprint yet: the stars and reviews it
## needs ({} when it is open).
func locked(type: String) -> Dictionary:
	var main0 := INSTANCE.main_of(self) if get_tree() != null else null
	var g0 = main0.get("_goggle") if main0 != null else null
	if g0 != null and bool(g0.get("all_open")):
		return {}
	if type == "mega_gnome":
		_ensure_sw()
		return {} if _sw != null and _sw.unlocked(type) else {"registered": true}
	var main := INSTANCE.main_of(self) if get_tree() != null else null
	var g = main.get("_goggle") if main != null else null
	if g == null or type == "" or g.unlocked(type):
		return {}
	return g.TIERS[g.tier_of(type)]


func _select(tool: String) -> void:
	if tool != "" and _night_view:
		ui_sound("button", -16.0)
		return
	var lock := locked(tool)
	if lock.is_empty() and is_new(tool):
		# Picked once: it is not new any more.
		(_blueprints_state()["fresh"] as Array).erase(tool)
		_save_blueprints()
	if lock.has("registered"):
		message_requested.emit("Builder 98", "The Mega gnome comes with registered copies of Builder 98.\n\nHelp > Register...", "info")
		return
	if not lock.is_empty():
		message_requested.emit("Builder 98", "This blueprint is for Stavitel partner camps.\n\nIt opens when your camp has %d guests at once." % int(lock["guests"]), "info")
		return
	ui_sound("tool" if tool != "" else "button")
	_selected = tool
	if tool != "":
		_put_away()
	_map_panel.set_selected_building(tool)
	_palette.show_selected(tool, tool != "" and _map_panel.can_rotate(tool))
	if not tool.is_empty():
		_map_panel.call_deferred("grab_focus")


## The open card, a building's or a guest's, goes away.
func _put_away() -> void:
	_close_inspector()
	_close_guest_card()


func _set_overlay(id: String) -> void:
	_map_panel.set_overlay(id)
	_palette.show_overlay(_map_panel.overlay != "", "Map overlay: %s  (O for the next)" % OVERLAY_SHORT.get(_map_panel.overlay, "Off"))


func _next_overlay() -> void:
	var all: Array = _map_panel.OVERLAYS
	_set_overlay(str(all[(all.find(_map_panel.overlay) + 1) % all.size()]))


## The keys, while Builder is on the screen (and not under its title picture).
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _splash != null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if not OS_KEYS.here(self):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var k: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if event.ctrl_pressed or event.alt_pressed:
		return
	if k >= KEY_A and k <= KEY_Z:
		_cheat_key(char(k))
	if CATEGORY_KEYS.has(event.keycode):
		_palette.open(str(CATEGORY_KEYS[event.keycode]))
	elif TOOL_KEYS.has(k):
		var tool := str(TOOL_KEYS[k])
		_select("" if _selected == tool else tool)
	elif k == KEY_O:
		_click()
		_next_overlay()
	elif k == KEY_G:
		_click()
		toggle_graphs()
	elif k == KEY_T:
		turn_view(-1 if event.shift_pressed else 1)
	elif k == KEY_R:
		# The building in hand a quarter on, wherever the keyboard's focus lies (the map panel
		# only heard it with the focus on it, after a click on the map: the user 5. 11.).
		_map_panel.rotate_selected_building(-1 if event.shift_pressed else 1)
	elif k == KEY_X or k == KEY_DELETE or k == KEY_BACKSPACE:
		if _selected != "":
			_select("")
		elif not _insp.is_empty() or _gcard_id >= 0:
			_put_away()
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()


# ── the building card ────────────────────────────────────────────────────────

const INSP_SIZE := Vector2(282, 150)


func _build_inspector() -> void:
	_inspect = Control.new()
	_inspect.size = INSP_SIZE
	_inspect.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspect.visible = false
	_inspect.draw.connect(_draw_inspector)
	add_child(_inspect)
	var defs := [["upgrade", "Upgrade"], ["crew", "Send the crew"], ["demolish", "Demolish"], ["rack", "GuestRack"], ["lamp", "Put a lamp here"]]
	for i in defs.size():
		var id := str(defs[i][0])
		var b := _card_button(_inspect, str(defs[i][1]), Rect2(6 + (i % 2) * 136, INSP_SIZE.y - 50 + (i / 2) * 24, 134, 22))
		b.pressed.connect(func(): _insp_action(id))
		_insp_btns[id] = b
	_card_close(_inspect).pressed.connect(_close_inspector)


## A button on a card of the map's. Its size waits for the theme: outside the tree a button
## is measured in Godot's own font and stays as tall as that.
func _card_button(card: Control, text: String, r: Rect2) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.position = r.position
	b.clip_text = true
	b.ready.connect(func(): b.set_deferred("size", r.size))
	card.add_child(b)
	return b


## The card's little cross, in its title band.
func _card_close(card: Control) -> Button:
	var b := _card_button(card, "", Rect2(card.size.x - 21, 5, 15, 13))
	b.draw.connect(func():
		var o := Vector2(4, 3) + (Vector2.ONE if b.is_pressed() else Vector2.ZERO)
		for i in 7:
			b.draw_rect(Rect2(o + Vector2(i, i), Vector2(2, 1)), T.TEXT)
			b.draw_rect(Rect2(o + Vector2(6 - i, i), Vector2(2, 1)), T.TEXT))
	return b


func _on_building_clicked(info: Dictionary) -> void:
	_close_guest_card()
	if not info.is_empty():
		ui_sound("open")
	elif not _insp.is_empty():
		ui_sound("close")
	_insp = info
	_inspect.visible = not info.is_empty()
	if _inspect.visible:
		_refresh_inspector()
		_layout()


func _close_inspector() -> void:
	if not _insp.is_empty():
		ui_sound("close")
	_insp = {}
	_inspect.visible = false
	_map_panel.inspect_origin = Vector2i(-1, -1)


func _main() -> Node:
	return INSTANCE.main_of(self)


# ── the guest card ───────────────────────────────────────────────────────────

## A guest clicked on the map: their name, their party and room, how they are (six needs,
## the mood), what they last thought (theirs; now and then one that is not quite right);
## Follow keeps them in the middle of the map.
const GCARD_SIZE := Vector2(282, 150)
const NEED_SHORT := [["energy", "Sleep"], ["hunger", "Food"], ["bladder", "WC"], ["hygiene", "Wash"], ["fun", "Fun"], ["safety", "Safe"]]
const ODD_THOUGHTS := [
	"The lake looked at me.", "Someone sat on my bed while I was out.", "The boy in the red shoes asked for me.",
	"There is one more tent than yesterday.", "Who whistles out there at night?", "I counted the lamps twice. Not the same.",
	"The man at the desk wrote my name before I said it.",
]
var _gcard: Control
var _gcard_id := -1
var _gcard_odd := ""
var _following := false
var _follow_btn: Button


func _build_guest_card() -> void:
	_gcard = Control.new()
	_gcard.size = GCARD_SIZE
	_gcard.mouse_filter = Control.MOUSE_FILTER_STOP
	_gcard.visible = false
	_gcard.draw.connect(_draw_guest_card)
	add_child(_gcard)
	_follow_btn = _card_button(_gcard, "Follow", Rect2(GCARD_SIZE.x - 82, GCARD_SIZE.y - 28, 76, 22))
	_follow_btn.toggle_mode = true
	_follow_btn.toggled.connect(func(on: bool):
		_click()
		_following = on)
	_card_close(_gcard).pressed.connect(_close_guest_card)


func _on_guest_clicked(id: int) -> void:
	_close_inspector()
	_gcard_id = id
	_following = false
	_follow_btn.set_pressed_no_signal(false)
	# Now and then what they think is not quite right: more so when they are frightened.
	_gcard_odd = ""
	var g := _guest_row(id)
	var safe := float((g.get("needs", {}) as Dictionary).get("safety", 100.0))
	if randf() < (0.3 if safe < 40.0 else 0.04):
		_gcard_odd = str(ODD_THOUGHTS[randi() % ODD_THOUGHTS.size()])
	_gcard.visible = true
	_gcard.queue_redraw()
	_layout()


func _close_guest_card() -> void:
	if _gcard_id >= 0:
		ui_sound("close")
	_gcard_id = -1
	_following = false
	if _gcard != null:
		_gcard.visible = false


func _guest_row(id: int) -> Dictionary:
	if GuestManager == null or not INSTANCE.guests(self).has_method("get_guest_life_snapshot"):
		return {}
	for g in INSTANCE.guests(self).get_guest_life_snapshot():
		if g is Dictionary and int(g.get("id", -2)) == id:
			return g
	return {}


func _tick_guest_card(delta: float) -> void:
	if _gcard == null or not _gcard.visible:
		return
	if _following and not _map_panel.follow_guest(_gcard_id, delta):
		_following = false
		_follow_btn.set_pressed_no_signal(false)
	_gcard_t -= delta
	if _gcard_t <= 0.0:
		_gcard_t = 0.5
		if _guest_row(_gcard_id).is_empty():
			_close_guest_card()
		else:
			_gcard.queue_redraw()


var _gcard_t := 0.0
var _gcard_face: Dictionary = {}
## What a guest is about, for their card ("by the fire", "in the pub").
const DOING_AT := {"bonfire": "by the fire", "sports_field": "on the pitch", "lake_slide": "on the slide", "playground": "at the swings",
	"ping_pong": "at the ping-pong table", "hammock": "in the hammock", "bench": "on a bench", "picnic_table": "at a picnic table",
	"corn_stand": "at the corn stand", "pub": "in the pub", "restaurant": "in the bistro", "vecerka": "in the Jednota", "bowling": "at the bowling",
	"toilet_block": "at the toilets", "shower_block": "in the showers", "main_building": "at the office"}
const DOING := {"sleep": "asleep", "rest": "resting in the room", "wait_gate": "at the gate", "leave": "leaving", "away": "out of the camp",
	"arrive": "settling in"}


func _doing(g: Dictionary) -> String:
	var act: Dictionary = g.get("activity", {})
	var kind := str(act.get("kind", ""))
	if kind == "visit":
		return str(DOING_AT.get(str(act.get("target_type", "")), "about the camp"))
	return str(DOING.get(kind, "about the camp"))


## Their stay from the books: nights booked, what they have paid so far.
func _stay_line(id: int) -> String:
	var st = INSTANCE.core(self).get_state()
	if st == null:
		return ""
	for g in st.guests:
		if g is Dictionary and int(g.get("id", -2)) == id:
			var n := int(g.get("stay_nights", 1))
			return LANG.f("%d night%s, $%d paid", [n, "" if n == 1 else "s", int(g.get("income_paid_total", 0))])
	return ""


func _draw_guest_card() -> void:
	var c := _gcard
	var s := c.size
	var g := _guest_row(_gcard_id)
	c.draw_style_box(T.box("window", T.FACE), Rect2(Vector2.ZERO, s))
	var band := Rect2(3, 3, s.x - 6, 17)
	for i in int(ceil(band.size.x / 8.0)):
		c.draw_rect(Rect2(band.position.x + i * 8, band.position.y, minf(8.0, band.size.x - i * 8), band.size.y), T.TITLE_A.lerp(T.TITLE_B, float(i * 8) / band.size.x))
	if g.is_empty():
		return
	var party := int(g.get("party_size", 1))
	var title := str(g.get("name", "Guest")) + (LANG.f("  and %d more", party - 1) if party > 1 else "")
	c.draw_string(T.FONT_BOLD, band.position + Vector2(4, 13), title, HORIZONTAL_ALIGNMENT_LEFT, s.x - 40, T.FONT_SIZE, T.WHITE)
	# Their face: the top of their figure.
	var face := _guest_face(str(g.get("sprite_path", "")))
	c.draw_rect(Rect2(6, 24, 50, 50), Color8(40, 56, 40))
	if face != null:
		c.draw_texture_rect(face, Rect2(8, 26, 46, 46), false)
	var x := 62.0
	var y := 36.0
	var room := ""
	var lodg = g.get("lodging", null)
	if lodg is Vector2i and (lodg as Vector2i).x >= 0 and GuestManager != null:
		room = INSTANCE.guests(self).room_label("%d:%d" % [lodg.x, lodg.y])
	var stay := _stay_line(_gcard_id)
	c.draw_string(T.FONT, Vector2(x, y), (tr(room) if room != "" else tr("No room")) + ("  -  " + stay if stay != "" else ""), HORIZONTAL_ALIGNMENT_LEFT, s.x - x - 26, T.FONT_SIZE, Color8(60, 60, 110))
	c.draw_string(T.FONT_BOLD, Vector2(x, y + 14), "%s, %s" % [tr(str(g.get("mood_label", ""))), tr(_doing(g))], HORIZONTAL_ALIGNMENT_LEFT, s.x - x - 8, T.FONT_SIZE, Color8(40, 70, 170))
	# Six needs, two columns of little bars.
	var needs: Dictionary = g.get("needs", {})
	for i in NEED_SHORT.size():
		var nx := x + float(i % 2) * 106.0
		var ny := y + 24.0 + float(i / 2) * 13.0
		var v := clampf(float(needs.get(NEED_SHORT[i][0], 100.0)) / 100.0, 0.0, 1.0)
		c.draw_string(T.FONT, Vector2(nx, ny + 9), tr(str(NEED_SHORT[i][1])), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.SHADOW)
		var bar := Rect2(nx + 42, ny + 1, 56, 8)
		c.draw_rect(bar, Color8(60, 60, 60))
		var col := Color8(40, 170, 40) if v > 0.6 else (Color8(220, 160, 0) if v > 0.3 else Color8(200, 30, 20))
		c.draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * v), bar.size.y)), col)
	# What they last thought.
	var thought := _gcard_odd if _gcard_odd != "" else str(g.get("thought", ""))
	if thought != "":
		T.FONT.draw_multiline_string(c.get_canvas_item(), Vector2(8, s.y - 36), char(34) + tr(thought) + char(34), HORIZONTAL_ALIGNMENT_LEFT, s.x - 96, T.FONT_SIZE, 2, Color8(70, 50, 30))


func _guest_face(path: String) -> Texture2D:
	if _gcard_face.has(path):
		return _gcard_face[path]
	var tex: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		var src := (load(path) as Texture2D).get_image().duplicate() as Image
		if src.is_compressed():
			src.decompress()
		var used := src.get_used_rect()
		var side := mini(used.size.x, int(used.size.y * 0.34))
		var crop := src.get_region(Rect2i(used.position.x + (used.size.x - side) / 2, used.position.y, side, side))
		crop.resize(46, 46, Image.INTERPOLATE_NEAREST)
		tex = ImageTexture.create_from_image(crop)
	_gcard_face[path] = tex
	return tex


## What the card says about the building now: worked out twice a second while it is up.
func _refresh_inspector() -> void:
	if _insp.is_empty() or _inspect == null:
		return
	var root = _insp.get("root")
	if root == null or not is_instance_valid(root):
		_close_inspector()
		return
	var t := str(_insp["type"])
	var o: Vector2i = _insp["origin"]
	var fp: Vector2i = _insp.get("footprint", Vector2i.ONE)
	var def = INSTANCE.core(self).registry.get_def(StringName(t)) if INSTANCE.core(self).registry != null else null
	var key := "%d:%d" % [o.x, o.y]
	var v := {"title": _nice_type(t, def), "sub": "", "lines": [], "icon": _texture(str(CATALOGUE.ITEM_ICONS.get(_base_type(t), ""))), "type": t}
	var lines: Array = []
	var m := _main()
	# Lodgings: the room, who is in it, how many beds, what is still to do.
	var lodging := t.begins_with("tent") or t.begins_with("cabin") or t.begins_with("caravan")
	if lodging and GuestManager != null:
		v["sub"] = tr(INSTANCE.guests(self).room_label(key))
		var rs: Dictionary = INSTANCE.guests(self).get_room_state(key)
		var st := str(rs.get("status", ""))
		var who := _guests_in(key)
		var beds := int(def.capacity) if def != null else 0
		if bool(rs.get("occupied", false)) or not who.is_empty():
			lines.append([tr("Guests"), "%s  (%d/%d)" % [", ".join(who.slice(0, 2)), who.size(), beds] if not who.is_empty() else tr("taken"), Color8(40, 70, 170)])
		else:
			lines.append([tr("Room"), {"ready": LANG.f("ready, %d bed%s", [beds, "" if beds == 1 else "s"]), "dirty": tr("DIRTY: clean it"), "unprepared": tr("not made up yet")}.get(st, st), Color8(0, 110, 0) if st == "ready" else Color8(170, 0, 0)])
	elif t == "path":
		# A path: whether it is lit; the lamp is put on it from here.
		var lit := bool(_insp.get("lamp", false))
		v["title"] = tr("Path with a lamp") if lit else tr("Path")
		v["icon"] = CATALOGUE.tool_art("lamp_post" if lit else "path")
		v["sub"] = tr(str(CATALOGUE.BLURBS["lamp_post" if lit else "path"]))
		lines.append([tr("Light"), tr("lit at night") if lit else tr("dark at night"), Color8(0, 110, 0) if lit else Color8(150, 100, 0)])
	elif CATALOGUE.BLURBS.has(_base_type(t)):
		v["sub"] = tr(str(CATALOGUE.BLURBS[_base_type(t)]))
	# A toilet or shower block: how clean it is (the guests' use soils it).
	if t == "toilet_block" or t == "shower_block":
		var cell: Dictionary = INSTANCE.core(self).get_state().grid.cells.get(o, {})
		var clean := float(cell.get("maintenance", 1.0))
		lines.append([tr("Clean"), tr("FILTHY") if clean < UPKEEP_RULES.FILTHY else "%d%%" % int(round(clean * 100.0)), Color8(170, 0, 0) if clean < UPKEEP_RULES.FILTHY else (Color8(150, 100, 0) if clean < 0.7 else Color8(0, 110, 0))])
	# A business: today in its books (what it took, how many it served).
	var biz: Dictionary = (INSTANCE.core(self).get_state().biz.get("sites", {}) as Dictionary).get(key, {}) if INSTANCE.core(self).get_state().biz is Dictionary else {}
	if not biz.is_empty():
		var today: Dictionary = biz.get("today", {})
		lines.append([tr("Today"), LANG.f("$%d, %d served", [int(today.get("takings", 0)), int(today.get("sold", 0))]), Color8(0, 110, 0)])
	# Wear and repairs.
	var crew_cost := 0
	var worn := false
	if m != null and m.has_method("get_upkeep_snapshot"):
		for r in (m.get_upkeep_snapshot() as Dictionary).get("rows", []):
			if Vector2i(r["coord"]) == o:
				var cond := float(r.get("condition", 1.0))
				var broken := bool(r.get("broken", false))
				lines.append([tr("Condition"), tr("BROKEN") if broken else "%d%%" % int(round(cond * 100.0)), Color8(170, 0, 0) if broken or cond < 0.5 else (Color8(150, 100, 0) if cond < UPKEEP_RULES.WORN_CONDITION else Color8(0, 110, 0))])
				v["cond"] = 0.0 if broken else cond
				worn = broken or cond < 0.999
				crew_cost = int(ceil(float(r.get("cost", 0)) * UPKEEP_RULES.CREW_PREMIUM))
				break
	# Power.
	if def != null and int(def.power_use) > 0 and m != null and m.has_method("get_electricity_ui_snapshot"):
		var kwh := 0.0
		for l in (m.get_electricity_ui_snapshot() as Dictionary).get("consumption_lines", []):
			if (l as Dictionary).get("coord", null) == o:
				kwh = float(l.get("kwh_per_day", 0.0))
		lines.append([tr("Power"), LANG.f("%.1f kWh a day", kwh), Color8(150, 100, 0)])
	v["lines"] = lines
	_insp_view = v
	# The buttons.
	var im = m.get("_interior_manager") if m != null else null
	var up: Dictionary = im.map_upgrade_offer(o, t) if im != null and lodging and im.has_method("map_upgrade_offer") else {}
	var ub: Button = _insp_btns["upgrade"]
	ub.visible = lodging
	if not up.is_empty() and float(up.get("locked", 0.0)) > 0.0:
		ub.text = "Upgrade at %d guests" % int(up["locked"])
		ub.disabled = true
		ub.tooltip_text = "Opens when the camp has had %d guests at once" % int(up["locked"])
	elif not up.is_empty() and not bool(up.get("max", false)):
		ub.text = "Upgrade  $%d" % int(up["cost"])
		ub.disabled = INSTANCE.core(self).get_money() < int(up["cost"])
		ub.tooltip_text = "To %s" % str(up.get("label", ""))
	else:
		ub.text = "Top level"
		ub.disabled = true
	# The crew only where there is something for them (what wears: lamps, a derelict one).
	var cb: Button = _insp_btns["crew"]
	cb.visible = worn
	cb.text = "Send the crew  $%d" % crew_cost
	cb.disabled = INSTANCE.core(self).is_night() or INSTANCE.core(self).get_money() < crew_cost
	cb.tooltip_text = "The crew does not come out after dark." if INSTANCE.core(self).is_night() else ""
	var sum: Dictionary = INSTANCE.core(self).builder_authority.summarize_demolish(Rect2i(o, fp)) if INSTANCE.core(self).builder_authority != null and INSTANCE.core(self).builder_authority.has_method("summarize_demolish") else {}
	var db: Button = _insp_btns["demolish"]
	var net := int(sum.get("refund", 0)) - int(sum.get("fee", 0))
	db.text = "Demolish  %s$%d" % ["+" if net >= 0 else "-", absi(net)]
	db.disabled = int(sum.get("count", 0)) <= 0 or bool(root.get_meta("permanent", false))
	var rb: Button = _insp_btns["rack"]
	rb.visible = lodging
	if _night_view:
		for id in ["upgrade", "crew", "demolish"]:
			(_insp_btns[id] as Button).visible = false
	var lb: Button = _insp_btns["lamp"]
	lb.visible = t == "path" and not bool(_insp.get("lamp", false))
	lb.text = "Put a lamp here  $%d" % cost("lamp_post")
	lb.disabled = INSTANCE.core(self).get_money() < cost("lamp_post")
	lb.visible = lb.visible and not _night_view
	# The buttons that are there, two to a row from the bottom up, no gaps.
	var shown: Array = []
	for id in ["upgrade", "lamp", "crew", "rack", "demolish"]:
		if (_insp_btns[id] as Button).visible:
			shown.append(_insp_btns[id])
	var rows := int(ceil(float(shown.size()) / 2.0))
	# As tall as what it says and the buttons under it.
	var sub_h := 0.0
	if str(v.get("sub", "")) != "":
		sub_h = 14.0 if T.FONT.get_string_size(str(v["sub"]), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x < INSP_SIZE.x - 70 else 27.0
	var text_bottom := maxf(78.0, 26.0 + sub_h + 14.0 * lines.size() + 6.0)
	var h := text_bottom + rows * 24 + 6
	if absf(_inspect.size.y - h) > 0.5:
		_inspect.size = Vector2(INSP_SIZE.x, h)
		_layout()
	for i in shown.size():
		var b: Button = shown[i]
		var row := i / 2
		b.position = Vector2(6 + (i % 2) * 136, h - 6 - (rows - row) * 24)
	_inspect.queue_redraw()


func _base_type(t: String) -> String:
	for b in ["tent", "cabin", "caravan"]:
		if t.begins_with(b):
			return b + "_1"
	return t


func _nice_type(t: String, def) -> String:
	var name := tr(str(CATALOGUE.SHORT_NAMES.get(_base_type(t), def.display_name.split(" (")[0] if def != null else t)))
	var lv := t.get_slice("_", 1)
	if (t.begins_with("tent") or t.begins_with("cabin") or t.begins_with("caravan")) and lv.is_valid_int():
		name += LANG.f("  Lv%s", lv)
	return name


## The names of the guests sleeping in a room (by their lodging slots).
func _guests_in(key: String) -> Array:
	var out: Array = []
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return out
	for g in state.guests:
		if not (g is Dictionary) or not (str(g.get("status", "")) in ["active", "sleep"]):
			continue
		for s in g.get("lodging_slots", []):
			if s is Dictionary and str(s.get("accommodation_key", "")) == key:
				out.append(str(g.get("name", "Guest")).split(" ")[0])
				break
	return out


func _insp_action(id: String) -> void:
	if _insp.is_empty() or (_night_view and id in ["upgrade", "crew", "demolish", "lamp"]):
		return
	var t := str(_insp["type"])
	var o: Vector2i = _insp["origin"]
	var fp: Vector2i = _insp.get("footprint", Vector2i.ONE)
	var m := _main()
	_click()
	match id:
		"upgrade":
			var im = m.get("_interior_manager") if m != null else null
			if im != null and im.map_upgrade(o, t):
				_map_panel._add_fx("pop", Vector2(o), 1.4, "UPGRADED", Color8(255, 220, 80))
				_map_panel._play("money", -8.0)
				# The building is a new node now: the card follows it.
				(func():
					var again: Dictionary = _map_panel.structure_at(o)
					_on_building_clicked(again)
					_map_panel.inspect_origin = again.get("origin", Vector2i(-1, -1))
					_map_panel.inspect_footprint = again.get("footprint", Vector2i.ONE)
				).call_deferred()
			else:
				message_requested.emit("Builder 98", "The upgrade could not be done.\n\nThe camp has $%d." % INSTANCE.core(self).get_money(), "error")
		"crew":
			var res: Dictionary = m.request_maintenance_crew_at(o) if m != null and m.has_method("request_maintenance_crew_at") else {}
			if bool(res.get("ok", false)):
				_map_panel._add_fx("pop", Vector2(o), 1.4, "-$%d" % int(res.get("amount", 0)), Color8(255, 220, 80))
				_on_status("The crew sorted it out. -$%d" % int(res.get("amount", 0)), MAP_PANEL_SCRIPT.STATUS_GOOD)
			else:
				match str(res.get("reason", "")):
					"night":
						message_requested.emit("Builder 98", "The crew does not come out after dark.", "info")
					"insufficient_funds":
						message_requested.emit("Builder 98", "Not enough money for the crew ($%d)." % int(res.get("amount", 0)), "error")
					_:
						_on_status("Nothing for the crew to do there.", MAP_PANEL_SCRIPT.STATUS_INFO)
		"demolish":
			var rect := Rect2i(o, fp)
			var name := str(_insp_view.get("title", t))
			confirm_requested.emit("Builder 98", "Demolish %s?\n\nIt cannot be undone." % name, func():
				_map_panel._send_demolish_request(rect)
				_close_inspector())
		"rack":
			program_requested.emit("guestrack")
		"lamp":
			_map_panel._send_build_request("lamp_post", o, 0)
			# The card shows the lamp once the camp has it.
			get_tree().create_timer(0.35).timeout.connect(func():
				if not _insp.is_empty() and _insp.get("origin") == o:
					_on_building_clicked(_map_panel.structure_at(o)))
	_refresh_inspector()


func _draw_inspector() -> void:
	var c := _inspect
	var s := c.size
	c.draw_style_box(T.box("window", T.FACE), Rect2(Vector2.ZERO, s))
	var band := Rect2(3, 3, s.x - 6, 17)
	for i in int(ceil(band.size.x / 8.0)):
		c.draw_rect(Rect2(band.position.x + i * 8, band.position.y, minf(8.0, band.size.x - i * 8), band.size.y), T.TITLE_A.lerp(T.TITLE_B, float(i * 8) / band.size.x))
	c.draw_string(T.FONT_BOLD, band.position + Vector2(4, 13), str(_insp_view.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, s.x - 40, T.FONT_SIZE, T.WHITE)
	var ic: Texture2D = _insp_view.get("icon")
	# A little live view: the building as the camp has it, turning slowly round, a side
	# at a time (its four pictures from the 3D model).
	var turning: Texture2D = _map_panel.card_view(str(_insp_view.get("type", "")), _card_side) if _map_panel != null else null
	if turning != null:
		ic = turning
	if ic != null:
		var isz := ic.get_size()
		var k := minf(46.0 / isz.x, 46.0 / isz.y)
		var d := (isz * k).floor()
		c.draw_rect(Rect2(6, 24, 50, 50), Color8(40, 56, 40))
		c.draw_texture_rect(ic, Rect2(Vector2(8, 26) + ((Vector2(46, 46) - d) * 0.5).floor(), d), false)
	var x := 62.0
	var y := 36.0
	var sub := str(_insp_view.get("sub", ""))
	if sub != "":
		T.FONT.draw_multiline_string(c.get_canvas_item(), Vector2(x, y), sub, HORIZONTAL_ALIGNMENT_LEFT, s.x - x - 8, T.FONT_SIZE, 2, Color8(60, 60, 110))
		y += 14.0 if T.FONT.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x < s.x - x - 8 else 27.0
	for l in _insp_view.get("lines", []):
		c.draw_string(T.FONT, Vector2(x, y), str(l[0]) + ":", HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.SHADOW)
		c.draw_string(T.FONT_BOLD, Vector2(x + 62, y), str(l[1]), HORIZONTAL_ALIGNMENT_LEFT, s.x - x - 70, T.FONT_SIZE, l[2])
		y += 14.0


# ── the splash ───────────────────────────────────────────────────────────────

func _build_splash() -> void:
	_ensure_sw()
	_splash = SPLASH.new()
	_splash.total = SPLASH_SEC
	_splash.lines = SPLASH_LINES
	_splash.registered = _sw != null and _sw.registered
	_splash.serial = _sw.key if _sw != null else ""
	_splash.licensee = _licensee()
	_splash.days_left = maxi(1, 30 - INSTANCE.core(self).get_day())
	_splash.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_splash_t = SPLASH_SEC
	)
	add_child(_splash)
	_splash_t = 0.0


## Who the copy is registered to: the camp, by its name in the warden's list.
func _licensee() -> String:
	var profiles = load("res://scripts/profiles.gd")
	var n := str(profiles.camp_info(profiles.camp_id).get("name", "")) if str(profiles.camp_id) != "" else ""
	return n if n != "" else tr("Camp Cerne Jezero")


## How many of a thing the camp has (every level of a lodging; trees and paths not counted).
func standing(type: String) -> int:
	var st = INSTANCE.core(self).get_state()
	if st == null or type == "path" or type == "plot" or type.begins_with("tree"):
		return 0
	var n := 0
	for c in st.grid.cells:
		var d: Dictionary = st.grid.cells[c]
		if d.get("root_coord", c) == c and _base_type(str(d.get("type", ""))) == _base_type(type):
			n += 1
	return n


func cost(type: String) -> int:
	# The land tool: the next strip's price (plot_rules.gd).
	if type == "plot":
		var st = INSTANCE.core(self).get_state()
		return preload("res://core/systems/plot_rules.gd").price(int(st.plot.get("bought", 0))) if st != null and st.plot is Dictionary else 0
	var def = INSTANCE.core(self).registry.get_def(StringName(type)) if INSTANCE.core(self).registry != null else null
	return int(def.cost) if def != null else 0


# ── info ─────────────────────────────────────────────────────────────────────

var _card_side := 0
var _card_t := 0.0


## The land tool only while the camp has land to buy (a sandbox's plot, plot_rules.gd).
func _show_plot_tool() -> void:
	var st = INSTANCE.core(self).get_state()
	var has := st != null and st.plot is Dictionary and not (st.plot.get("rect", []) as Array).is_empty()
	_palette.show_plot(has)
	if not has and _selected == "plot":
		_select("")


func _process(delta: float) -> void:
	_deny_cd -= delta
	_tick_night()
	if _inspect != null and _inspect.visible:
		_card_t += delta
		if _card_t >= 1.4:
			_card_t = 0.0
			_card_side = (_card_side + 1) % 4
			_inspect.queue_redraw()
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_show_plot_tool()
		_refresh_info()
	_palette.tick(delta)
	_tick_news(delta)
	_tick_guest_card(delta)
	_tick_coins(delta)
	_tick_ambience(delta)
	_tick_cursor()
	_tick_walk(delta)
	# The first time the map has a size: the camp in the middle, near enough to read.
	if not camp_focused and _map_panel != null and _map_panel.size.x > 0.0 and is_visible_in_tree():
		camp_focused = _map_panel.focus_camp()
	# Left in 3D last time: back in it (once the map has its place and the title is gone).
	if _restore_3d and camp_focused and _splash == null and _map_panel.grid_manager != null:
		_restore_3d = false
		if bool(_shell_stored("builder_3d", false)) and _map3d.enter(true):
			_grip.queue_redraw()
	if _splash != null and _splash_t >= 0.0:
		_splash_t += delta
		_splash.t = _splash_t
		if _splash_t >= SPLASH_SEC:
			_splash_t = -1.0
			_splash.queue_free()
			_splash = null
			splash_finished.emit()


## A guest paid for their room: coins from the room to the cash.
func _on_guest_paid(amount: int, guest_id: int) -> void:
	if not is_visible_in_tree() or amount <= 0:
		return
	var st = INSTANCE.core(self).get_state()
	if st == null:
		return
	for g in st.guests:
		if g is Dictionary and int(g.get("id", -2)) == guest_id:
			var slots: Array = g.get("lodging_slots", []) if g.get("lodging_slots", []) is Array else []
			if not slots.is_empty() and slots[0] is Dictionary:
				var key := str((slots[0] as Dictionary).get("accommodation_key", ""))
				if key.contains(":"):
					var c := Vector2i(int(key.get_slice(":", 0)), int(key.get_slice(":", 1)))
					_paid[c] = int(_paid.get(c, 0)) + amount
			return


func _tick_coins(delta: float) -> void:
	_coin_cd -= delta
	if _coin_layer == null:
		_coin_layer = Control.new()
		_coin_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_coin_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_coin_layer.z_index = 50
		_coin_layer.draw.connect(_draw_coins)
		add_child(_coin_layer)
		if INSTANCE.bus(self).has_signal("guest_payment_received"):
			INSTANCE.bus(self).guest_payment_received.connect(_on_guest_paid)
	# The businesses' takings since the last look (their books in GameState.biz).
	_coin_scan -= delta
	if _coin_scan <= 0.0:
		_coin_scan = 0.6
		var st = INSTANCE.core(self).get_state()
		var sites: Dictionary = st.biz.get("sites", {}) if st != null and st.biz is Dictionary else {}
		for key in sites:
			var today: Dictionary = (sites[key] as Dictionary).get("today", {}) if sites[key] is Dictionary else {}
			var tk := int(today.get("takings", 0))
			var seen := int(_takings_seen.get(key, -1))
			if seen >= 0 and tk > seen and str(key).contains(":"):
				var c := Vector2i(int(str(key).get_slice(":", 0)), int(str(key).get_slice(":", 1)))
				_paid[c] = int(_paid.get(c, 0)) + tk - seen
			_takings_seen[key] = tk
		for c in _paid.keys():
			_launch_coins(c, int(_paid[c]))
		_paid.clear()
	for i in range(_coins.size() - 1, -1, -1):
		_coins[i]["t"] = float(_coins[i]["t"]) + delta
		if float(_coins[i]["t"]) >= float(_coins[i]["life"]):
			_coins.remove_at(i)
			_palette.cash.light()
	if not _coins.is_empty() or _coin_layer.has_meta("drawn"):
		_coin_layer.queue_redraw()
		if _coins.is_empty():
			_coin_layer.remove_meta("drawn")


func _launch_coins(coord: Vector2i, amount: int) -> void:
	if _map_panel == null or not is_visible_in_tree() or amount <= 0:
		return
	var p: Vector2 = _map_panel.cell_screen_point(coord)
	if not p.is_finite():
		return
	var to_layer := _coin_layer.get_global_transform().affine_inverse()
	var from: Vector2 = to_layer * (_map_panel.get_global_transform() * p)
	var n := clampi(amount / 8 + 1, 1, 6)
	for i in n:
		_coins.append({"from": from + Vector2(randf_range(-5, 5), randf_range(-3, 3)), "t": -0.08 * float(i), "life": randf_range(0.7, 0.9)})
	if _coin_cd <= 0.0 and _map_panel.has_method("_play"):
		_map_panel._play("coins", -16.0)
		_coin_cd = 0.6


## Each coin on an arc to the cash, turning in four steps (face, edge, back, edge).
func _draw_coins() -> void:
	if _coin_tex == null:
		return
	_coin_layer.set_meta("drawn", true)
	var to_layer := _coin_layer.get_global_transform().affine_inverse()
	var target: Vector2 = to_layer * (_palette.cash.get_global_transform() * (_palette.cash.size * 0.5))
	for c in _coins:
		var t := float(c["t"])
		if t < 0.0:
			continue
		var k := t / float(c["life"])
		var a: Vector2 = c["from"]
		var mid := (a + target) * 0.5 + Vector2(0, -60.0)
		var p := a.lerp(mid, k).lerp(mid.lerp(target, k), k)
		var turn: float = [1.0, 0.55, 0.15, 0.55][int(t * 12.0) % 4]
		var sz := _coin_tex.get_size()
		var w := maxf(2.0, sz.x * turn)
		_coin_layer.draw_texture_rect(_coin_tex, Rect2((p - Vector2(w, sz.y) * 0.5).floor(), Vector2(w, sz.y)), false)


func _tick_ambience(delta: float) -> void:
	_amb_t -= delta
	if _amb_t <= 0.0:
		_amb_t = 0.4
		_amb_kind = _map_panel.sound_under_pointer() if is_visible_in_tree() and _splash == null and _map_panel != null else ""
	var shell = _shell_node()
	var room := float(shell.call("sound_db")) if shell != null and shell.has_method("sound_db") else 0.0
	for k in ["lake", "forest", "play", "pub", "camp"]:
		var want: bool = k == _amb_kind and room > -60.0
		var p: AudioStreamPlayer = _amb.get(k)
		if p == null:
			if not want:
				continue
			var path := "res://assets/sfx/builder/amb_%s.mp3" % k
			if not ResourceLoader.exists(path):
				continue
			var st = load(path)
			if st is AudioStreamMP3:
				(st as AudioStreamMP3).loop = true
			p = AudioStreamPlayer.new()
			p.stream = st
			p.volume_db = -60.0
			add_child(p)
			_amb[k] = p
		if want and not p.playing:
			p.play(randf() * 6.0)
		p.volume_db = move_toward(p.volume_db, (AMB_DB + room) if want else -60.0, delta * 24.0)
		if not want and p.playing and p.volume_db <= -59.5:
			p.stop()


var _graphs: Control


## The Graphs window, in the middle of the map; again to put it away.
func toggle_graphs() -> void:
	if _graphs != null and is_instance_valid(_graphs):
		_graphs.queue_free()
		_graphs = null
		ui_sound("close")
		return
	ui_sound("open")
	_graphs = load("res://scripts/builder/graphs_window.gd").new()
	add_child(_graphs)
	_graphs.closed.connect(func():
		_click()
		toggle_graphs())
	var well := _map_panel.get_rect()
	_graphs.position = (well.position + (well.size - Vector2(440, 268)) * 0.5).floor()


# ── shareware and cheats (scripts/builder/shareware.gd) ─────────────────────

var _sw = null
## The tool and the overlay before each of the last letters typed: a cheat's letters
## are tool keys too (B the bulldozer, O the overlay...), put back once it is typed.
var _cheat_undo: Array = []


func _ensure_sw() -> void:
	if _sw != null:
		return
	var shell := _shell_node()
	if shell == null:
		return
	_sw = load("res://scripts/builder/shareware.gd").new()
	var d = shell.call("stored", "builder98", {})
	if d is Dictionary and not (d as Dictionary).is_empty():
		_sw.import_state(d)
	else:
		var wg = _main().get("world_generator") if _main() != null else null
		_sw.reset(int(wg.get("world_seed")) if wg != null else 0)


func _save_sw() -> void:
	var shell := _shell_node()
	if shell != null and _sw != null:
		shell.call("store", "builder98", _sw.export_state())


## A build here: the nag now and then (unregistered copies).
func _on_build_for_nag(_type: String, _pos: Vector2i, _rot: int) -> void:
	if not is_visible_in_tree():
		return
	_ensure_sw()
	if _sw == null:
		return
	var nag: bool = _sw.note_build()
	_save_sw()
	if nag:
		message_requested.emit("Builder 98 - Unregistered", "You have built %d things with an unregistered copy\nof Builder 98. Thank you for trying it!\n\nRegister for $99: Help > Register...\nRegistered copies plan without this reminder\nand come with the Mega gnome." % int(_sw.builds), "info")


func _mail_tomorrow(kind: String, extra: String) -> void:
	if INSTANCE.coop(self).is_client():
		INSTANCE.coop(self).send_request("builder98_mail", [kind, extra])
	elif EmailManager != null and INSTANCE.mail(self).has_method("schedule_pool_mail"):
		INSTANCE.mail(self).schedule_pool_mail(load("res://scripts/builder/shareware.gd").mail_for(kind, extra, INSTANCE.core(self).get_day()))


func _register_dialog() -> void:
	_ensure_sw()
	var shell := _shell_node()
	if _sw == null or shell == null:
		return
	if _sw.registered:
		message_requested.emit("Register Builder 98", "This copy of Builder 98 is registered\nto Camp Cerne Jezero.\n\nThank you!", "info")
		return
	# One click: the money goes, a fanfare, registered (the user 30. 10.: "no waiting for
	# a mail till the next day"). A copy ordered the old way, its key still in the post,
	# is registered the same at once.
	var done := func():
		var key: String = _sw.order(INSTANCE.core(self).get_day())
		_sw.register(key)
		_save_sw()
		_map_panel._play("diploma", -9.0)
		message_requested.emit("Builder 98", "Thank you for registering Builder 98!\n\nRegistered to: Camp Cerne Jezero\nThe Mega gnome is in the Decor catalogue.", "info")
		_palette.open("decor")
		_palette.redraw()
	if _sw.key != "":
		done.call()
		return
	confirm_requested.emit("Register Builder 98", "Register Builder 98 for $99?", func():
		if not INSTANCE.core(self).actions.spend_money(load("res://scripts/builder/shareware.gd").PRICE):
			message_requested.emit("Register Builder 98", "The camp has not got $99.", "error")
			return
		done.call())


func _cheat_key(ch: String) -> void:
	_ensure_sw()
	if _sw == null:
		return
	_cheat_undo.append([_selected, _map_panel.overlay, _palette.active])
	while _cheat_undo.size() > 12:
		_cheat_undo.pop_front()
	var cheat: String = _sw.type_key(ch)
	if cheat == "":
		return
	# The letters did their tool jobs on the way: undo them (the state before the first).
	var before: Array = _cheat_undo[maxi(0, _cheat_undo.size() - cheat.length())]
	_cheat_undo.clear()
	call_deferred("_after_cheat", before, cheat)


func _after_cheat(before: Array, cheat: String) -> void:
	_select(str(before[0]))
	_set_overlay(str(before[1]))
	_palette.open(str(before[2]))
	match cheat:
		"BOHEMIA":
			INSTANCE.core(self).actions.add_money(5000)
			_map_panel._emit_status("BOHEMIA: +$5,000.", 1)
			_map_panel._play("coins", -8.0)
			_mail_tomorrow("bohemia", "")
		"KAREL":
			_map_panel.show_old_camp(5.0)
		"MOLE":
			_map_panel.show_buried(6.0)
		"VERA":
			_map_panel._emit_status("Vera: \"Stop playing with the computer and go and look at the toilets.\"")


## About: the credits, and in the box below them a little bulldozer flattening tents
## (it drives itself; the arrows take it).
func _about_dialog() -> void:
	var shell := _shell_node()
	if shell == null:
		return
	_ensure_sw()
	var win = shell.call("_make_dialog", "b98about", "About Builder 98", null, Rect2(Vector2(150, 70), Vector2(340, 330)))
	win.can_minimize = false
	var c: Control = win.content
	var l := Label.new()
	var reg := "Registered to: Camp Cerne Jezero" if _sw != null and _sw.registered else "UNREGISTERED SHAREWARE  -  %d days of the trial left" % maxi(0, 30 - INSTANCE.core(self).get_day())
	l.text = "Builder 98  version 1.2\n(c) 1996-98 Stavitel software, Jihlava\n%s\n\nPlanning: Ing. Pavel Stavitel\nPictures: Jana Stavitelova\nMusic: the Sound Blaster\nThe game around it: UNDO LABS" % reg
	l.position = Vector2(12, 8)
	c.add_child(l)
	var toy = load("res://scripts/builder/about_dozer.gd").new()
	toy.position = Vector2(12, 144)
	toy.size = Vector2(c.size.x - 24 if c.size.x > 100 else 300, 118)
	c.add_child(toy)
	var ok := Button.new()
	ok.text = "OK"
	ok.position = Vector2(126, 272)
	ok.size = Vector2(75, 23)
	ok.pressed.connect(func(): shell.call("_close_window", win))
	c.add_child(ok)


# ── the Courier's extra editions and the district's diplomas ─────────────────

var _courier = null
var _news_queue: Array = []
var _news_open: Control
var _news_t := 3.0
## What each edition's picture is (the catalogue's own, printed as a halftone).
const NEWS_PICTURES := {
	"caravan": "caravan_1", "slide": "lake_slide", "pub": "pub", "jednota": "vecerka", "mega_gnome": "mega_gnome",
	"guests": "tent_1",
}


func _ensure_courier() -> void:
	if _courier != null:
		return
	var shell := _shell_node()
	if shell == null or _map_panel == null:
		return
	_courier = load("res://scripts/builder/courier_news.gd").new()
	var d = shell.call("stored", "courier", {})
	if d is Dictionary and not (d as Dictionary).is_empty():
		_courier.import_state(d)
	else:
		# A camp already going: what it has now is old news, not an extra edition.
		_courier.check(_camp_facts())
		shell.call("store", "courier", _courier.export_state())


## What the camp has now, for the Courier (the map's last picture of it, Atlas, the
## guests, the upkeep).
func _camp_facts() -> Dictionary:
	var types := {}
	var buildings := 0
	for o in _map_panel._known:
		var t := str(_map_panel._known[o][0])
		types[t] = true
		if t != "path" and t != "lamp_post":
			buildings += 1
	var m := _main()
	var day = INSTANCE.core(self).get_day() if CoreRoot != null else 1
	var g = m.get("_goggle") if m != null else null
	var people := 0
	if GuestManager != null and INSTANCE.guests(self).has_method("get_guest_life_snapshot"):
		for x in INSTANCE.guests(self).get_guest_life_snapshot():
			people += int((x as Dictionary).get("party_size", 1)) if x is Dictionary else 0
	var mood := 0.0
	if GuestManager != null and INSTANCE.guests(self).has_method("get_camp_mood_summary"):
		mood = float((INSTANCE.guests(self).get_camp_mood_summary() as Dictionary).get("avg_mood", 0.0))
	var repair := 0.0
	if m != null and m.has_method("get_upkeep_snapshot"):
		var rows: Array = (m.get_upkeep_snapshot() as Dictionary).get("rows", [])
		var sum := 0.0
		for r in rows:
			sum += 0.0 if bool(r.get("broken", false)) else float(r.get("condition", 1.0))
		repair = sum / float(rows.size()) if not rows.is_empty() else 0.0
	var caught := false
	# Most Improved Camp: a star over the district's middle (a new camp has no page).
	var start := 3.0
	var tier_stars := {}
	if g != null:
		for e in g.reviews:
			if bool(e.get("flagged", false)):
				caught = true
		for i in g.TIERS.size():
			tier_stars[i] = "%d" % int(g.TIERS[i]["guests"])
	return {
		"caravan": types.keys().any(func(t): return str(t).begins_with("caravan")),
		"slide": types.has("lake_slide"), "pub": types.has("pub") or types.has("pub_2"),
		"jednota": types.has("vecerka"), "mega_gnome": types.has("mega_gnome"),
		"tier": int(g.tier) if g != null else 0, "tier_stars": tier_stars,
		"rating": float(g.rating(day)) if g != null else 0.0, "start_rating": start,
		"caught": caught, "guests": people, "mood": mood, "buildings": buildings, "repair": repair,
	}


func _tick_news(delta: float) -> void:
	if not is_visible_in_tree() or _splash != null:
		return
	_news_t -= delta
	if _news_t <= 0.0:
		_news_t = 3.0
		_ensure_courier()
		if _courier != null:
			var due: Array = _courier.check(_camp_facts())
			if not due.is_empty():
				_news_queue.append_array(due)
				var shell := _shell_node()
				if shell != null:
					shell.call("store", "courier", _courier.export_state())
		_check_blueprints()
	if (_news_open == null or not is_instance_valid(_news_open)) and not _news_queue.is_empty():
		_show_news(_news_queue.pop_front())


func _show_news(item: Dictionary) -> void:
	if str(item.get("kind", "")) == "blueprints":
		_show_blueprints(item)
		return
	var pic: Texture2D = null
	var id := str(item.get("id", ""))
	if id.begins_with("tier"):
		# The paper's picture: the best of what that tier opened.
		var best := _best_of_tier(int(id.substr(4)))
		pic = item_icon(best) if best != "" else _texture("res://assets/textury/os98/icons/atlas.png")
	elif id == "caught":
		pic = _texture("res://assets/textury/os98/web/spotless_banner.png")
	else:
		var key := id.rstrip("0123456789")
		if NEWS_PICTURES.has(key):
			pic = item_icon(str(NEWS_PICTURES[key]))
	if _ticker != null:
		var diploma := str(item.get("kind", "")) == "diploma"
		_ticker.add(LANG.f("Your camp won a diploma: %s." if diploma else "Hlubocany Courier: %s", load("res://scripts/builder/courier_news.gd").part(item, "title").rstrip(".")), "medal" if diploma else "cabin")
	_news_open = load("res://scripts/builder/news_paper.gd").new()
	_news_open.setup(item, pic)
	add_child(_news_open)
	var well := _map_panel.get_rect()
	_news_open.position = (well.position + (well.size - _news_open.size) * 0.5).floor()
	_news_open.done.connect(func():
		_click()
		_news_open.queue_free()
		_news_open = null)
	_map_panel._play("diploma" if str(item.get("kind", "")) == "diploma" else "news", -9.0)


func _tick_cursor() -> void:
	var shell := _shell_node()
	if shell == null or _map_panel == null:
		return
	var tex: Texture2D = null
	# Where the shell draws its pointer (the PC's own mouse, in its screen's pixels).
	var m = shell.get("_mouse")
	var at: Vector2 = m if m is Vector2 else _map_panel.get_global_mouse_position()
	if is_visible_in_tree() and _map_panel.get_global_rect().has_point(at):
		tex = cursor_texture(_selected)
	if shell.get("tool_cursor") != tex:
		shell.set("tool_cursor", tex)


## The tools on the pointer move (Grok bld_cursors, builder/cursors/<tool>_<n>.png): the
## bulldozer's blade up and down, the spade digging, the lamp blinking, the blueprint
## unrolling; four frames a second.
const CURSOR_FRAMES := {"demolish": ["dozer", 3], "path": ["path", 3], "lamp_post": ["lamp", 2], "*": ["bp", 3]}
var _cursor_frames: Dictionary = {}


## The picture beside the arrow for a tool ("" none, any building the blueprint).
func cursor_texture(tool: String) -> Texture2D:
	var fk := tool if CURSOR_FRAMES.has(tool) else ("*" if tool != "" else "")
	if fk != "":
		if not _cursor_frames.has(fk):
			var frames: Array = []
			for i in int(CURSOR_FRAMES[fk][1]):
				var p := "res://assets/textury/builder/cursors/%s_%d.png" % [str(CURSOR_FRAMES[fk][0]), i]
				if not ResourceLoader.exists(p):
					frames = []
					break
				frames.append(load(p))
			_cursor_frames[fk] = frames
		var fr: Array = _cursor_frames[fk]
		if not fr.is_empty():
			return fr[int(Time.get_ticks_msec() / 250) % fr.size()]
	var key := tool if TOOL_CURSORS.has(tool) else "*"
	if not _cursor_tex.has(key):
		var p := str(TOOL_CURSORS[key])
		_cursor_tex[key] = load(p) if p != "" and ResourceLoader.exists(p) else null
	return _cursor_tex[key]


func _exit_tree() -> void:
	var shell := _shell_node()
	if shell != null and shell.get("tool_cursor") != null:
		shell.set("tool_cursor", null)


func _shell_node() -> Node:
	var n: Node = self
	while n != null and not n.has_method("stored"):
		n = n.get_parent()
	return n


# -- new blueprints (scripts/builder/blueprint_news.gd) ---------------------------
# The tiers opened since Builder 98 last showed them (the PC's store "blueprints": {seen,
# fresh}: with the camp's save and the other wardens' PCs): the best three in their window,
# then on their cards in the catalogue the padlock drops off, the grey goes, and NEW
# stays on them till they are first picked.
var _bp: Dictionary = {}


func _goggle_now():
	var m := _main()
	return m.get("_goggle") if m != null else null


func _blueprints_state() -> Dictionary:
	if _bp.is_empty():
		var d = _shell_stored("blueprints", {})
		_bp = (d as Dictionary).duplicate(true) if d is Dictionary and not (d as Dictionary).is_empty() else {"seen": 0, "fresh": []}
	return _bp


func _save_blueprints() -> void:
	var sh := _shell_node()
	if sh != null:
		sh.call("store", "blueprints", _bp.duplicate(true))


func is_new(type: String) -> bool:
	return (_blueprints_state().get("fresh", []) as Array).has(type)


func _tier_items(t: int) -> Array:
	var g = _goggle_now()
	var out: Array = []
	if g == null or t < 0 or t >= g.TIERS.size():
		return out
	for it in g.TIERS[t]["items"]:
		if not str(it).begins_with("upgrade:"):
			out.append(str(it))
	return out


func _best_of_tier(t: int) -> String:
	var items := _tier_items(t)
	items.sort_custom(func(a, b): return cost(a) > cost(b))
	return str(items[0]) if not items.is_empty() else ""


func _check_blueprints() -> void:
	var g = _goggle_now()
	if g == null:
		return
	var st := _blueprints_state()
	var seen := int(st.get("seen", 0))
	var tier := int(g.tier)
	if tier <= seen:
		return
	var opened: Array = []
	for t in range(seen + 1, tier + 1):
		opened.append_array(_tier_items(t))
	st["seen"] = tier
	var fresh: Array = st.get("fresh", [])
	for it in opened:
		if not fresh.has(it):
			fresh.append(it)
	st["fresh"] = fresh
	_save_blueprints()
	opened.sort_custom(func(a, b): return cost(a) > cost(b))
	var best: Array = opened.slice(0, 3)
	_news_queue.append({"kind": "blueprints", "items": best, "more": opened.size() - best.size(), "guests": int(g.TIERS[tier]["guests"]), "all": opened})


func _show_blueprints(item: Dictionary) -> void:
	var rows: Array = []
	for type in item.get("items", []):
		rows.append({"type": type, "name": str(CATALOGUE.SHORT_NAMES.get(type, type)), "price": cost(str(type)), "icon": item_icon(str(type))})
	_news_open = load("res://scripts/builder/blueprint_news.gd").new()
	_news_open.play = func(id: String) -> void:
		if id == "diploma":
			_map_panel._play("diploma", -9.0)
		else:
			ui_sound(id)
	_news_open.setup(rows, int(item.get("guests", 0)), int(item.get("more", 0)))
	add_child(_news_open)
	var well := _map_panel.get_rect()
	_news_open.position = (well.position + (well.size - _news_open.size) * 0.5).floor()
	_news_open.done.connect(func():
		_click()
		# The palette on the best of them, their padlocks dropping off.
		if not (item.get("items", []) as Array).is_empty():
			_palette.show_type(str(item["items"][0]))
		_palette.unlock(item.get("all", []))
		_news_open.queue_free()
		_news_open = null)


func _shell_stored(key: String, default: Variant) -> Variant:
	var s := _shell_node()
	return s.call("stored", key, default) if s != null else default


## The map a quarter round; the PC remembers which way it was left.
func turn_view(step: int) -> void:
	if _map3d != null and _map3d.on:
		_map3d.turn(step)
		return
	_map_panel.rotate_view(step)
	_palette.redraw()
	var s := _shell_node()
	if s != null:
		s.call("store", "builder_view", int(_map_panel.view_rot))


func _refresh_info() -> void:
	if _palette == null or not is_inside_tree():
		return
	var beds: Dictionary = INSTANCE.guests(self).get_bed_metrics() if GuestManager != null else {}
	_palette.refresh(INSTANCE.core(self).get_day(), INSTANCE.core(self).get_money(), Vector2i(int(beds.get("occupied", 0)), int(beds.get("capacity", 0))), _map_panel.can_undo())
	if _inspect != null and _inspect.visible:
		_refresh_inspector()


func _on_status(text: String, kind: int) -> void:
	if _ticker != null:
		_ticker.tell(text, kind)
	# A no has its sound (not one per tile of a refused row).
	if kind == MAP_PANEL_SCRIPT.STATUS_DENY and _deny_cd <= 0.0 and is_visible_in_tree():
		ui_sound("deny", -9.0)
		_deny_cd = 0.4


func _site_report() -> String:
	var counts := {}
	var seen := {}
	if _grid_manager != null:
		for y in int(_grid_manager.grid_height):
			for x in int(_grid_manager.grid_width):
				var tile = _grid_manager.get_tile(Vector2i(x, y))
				if tile == null or not tile.occupied or tile.occupant == null:
					continue
				var root: Node = tile.occupant
				while root.get_parent() != null and not root.has_meta("building_type") and not root.is_in_group("trees"):
					root = root.get_parent()
				if seen.has(root.get_instance_id()) or root.is_in_group("trees"):
					continue
				seen[root.get_instance_id()] = true
				var k := str(root.get_meta("building_type", ""))
				if not k.is_empty():
					counts[k] = int(counts.get(k, 0)) + 1
	var beds: Dictionary = INSTANCE.guests(self).get_bed_metrics() if GuestManager != null else {}
	var t := "Site: Kemp Cerne jezero\nDay %d\n\nBeds: %d (%d free)\nCash: $%s" % [INSTANCE.core(self).get_day(), int(beds.get("capacity", 0)), int(beds.get("free", 0)), ODOMETER.grouped(INSTANCE.core(self).get_money())]
	var guests := 0
	if GuestManager != null and INSTANCE.guests(self).has_method("get_guest_life_snapshot"):
		for g in INSTANCE.guests(self).get_guest_life_snapshot():
			guests += int((g as Dictionary).get("party_size", 1)) if g is Dictionary else 0
	var m := _main()
	var h := float(m.get("_time_of_day_hours")) if m != null and m.get("_time_of_day_hours") != null else 12.0
	if guests > 0 and h >= 18.0 and randf() < 0.12:
		guests += 1
	t += "\nGuests: %d" % guests
	if not counts.is_empty():
		t += "\n"
		for k in counts:
			if k != "path" and k != "tree":
				t += "\n%s: %d" % [CATALOGUE.SHORT_NAMES.get(k, k), counts[k]]
	return t


# ── art ──────────────────────────────────────────────────────────────────────

## A thing's picture in the catalogue, its card and the paper: the map's own of it (from
## the 3D model, the side the map's view shows), else the old catalogue picture.
func item_icon(type: String, side := -1) -> Texture2D:
	var v: Texture2D = _map_panel.card_view(type, int(_map_panel.view_rot) if side < 0 else side) if _map_panel != null else null
	return v if v != null else _texture(str(CATALOGUE.ITEM_ICONS.get(type, "")))


func _texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _icon_cache.has(path):
		return _icon_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_icon_cache[path] = tex
	return tex
