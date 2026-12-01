extends CanvasLayer

## Developer mode's Builder (docs/devmode.md „Jen Builder ve 3D“): Builder 98 alone over the
## whole screen, from wherever the warden stands, in its 3D view; F2 or its own Exit and you are
## back where you stood. The game runs on behind it. It is the same Builder 98 the office PC runs
## (builder_module.gd on the camp's grid and buildings: every rule, the co-op requests, the
## sites), drawn at the PC's 480 lines high and as wide as the screen's shape allows, scaled up
## to fill it. Builder 98 finds its computer by climbing to a node that answers `stored`: Shell
## here stands in for the office PC's os_shell (what it remembers comes from the real one when the
## office is built, the 3D view always on; its message boxes in Okna 98's grey).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const T = preload("res://scripts/os98/os_theme.gd")
const BUILDER := preload("res://scripts/builder_module.gd")
## The PC's lines: Builder 98 is drawn for them.
const LINES := 480

var main: Node
var _box: SubViewportContainer
var _vp: SubViewport
var _shell: Control
var _module: Control
var _prev_mouse := Input.MOUSE_MODE_CAPTURED


func is_open() -> bool:
	return _module != null and is_instance_valid(_module)


func set_open(on: bool) -> void:
	if on == is_open():
		return
	var input = INSTANCE.input(self)
	if on:
		_prev_mouse = input.get_mouse_mode()
		input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_build()
	else:
		if _box != null:
			_box.queue_free()
		_box = null
		_vp = null
		_shell = null
		_module = null
		input.set_mouse_mode(_prev_mouse)


func _ready() -> void:
	layer = 110


func _build() -> void:
	var screen := get_viewport().get_visible_rect().size
	var k := screen.y / float(LINES)
	var size := Vector2i(int(round(screen.x / k)), LINES)
	_box = SubViewportContainer.new()
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_box.size = Vector2(size)
	_box.scale = Vector2(k, k)
	add_child(_box)
	_vp = SubViewport.new()
	_vp.size = size
	_vp.handle_input_locally = true
	_vp.gui_embed_subwindows = true
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_box.add_child(_vp)
	_shell = Shell.new()
	_shell.dev_builder = self
	_shell.theme = T.get_theme()
	_shell.size = Vector2(size)
	_vp.add_child(_shell)
	_module = BUILDER.new()
	_module.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shell.add_child(_module)
	_module.setup(main.get("grid_manager"), main.get("building_manager"))
	_module.exit_requested.connect(func(): set_open.call_deferred(false))
	_module.message_requested.connect(func(t: String, text: String, kind: String): _shell.message_box(t, text, kind))
	_module.confirm_requested.connect(func(t: String, text: String, on_yes: Callable):
		_shell.message_box(t, text, "question", ["Yes", "No"], func(b: String):
			if b == "Yes":
				on_yes.call()))


## The office PC's shell (os_shell), when the office has been built.
func office_shell() -> Node:
	var im = main.get("_interior_manager") if main != null else null
	var bi = im.get("_building_interior") if im != null else null
	var crt = bi.get("_crt_ui") if bi != null else null
	return crt if crt != null and is_instance_valid(crt) and crt.has_method("stored") else null


## What Builder 98 asks of its computer.
class Shell:
	extends Control

	var dev_builder
	var tool_cursor: Texture2D = null
	var _store := {}

	func stored(key: String, default: Variant = null) -> Variant:
		# (Over the whole screen it is always the 3D view.)
		if key == "builder_3d":
			return true
		var office = dev_builder.office_shell() if dev_builder != null else null
		return office.stored(key, default) if office != null else _store.get(key, default)

	func store(key: String, value: Variant) -> void:
		var office = dev_builder.office_shell() if dev_builder != null else null
		if office != null:
			office.store(key, value)
		else:
			_store[key] = value

	func sound_db() -> float:
		return 0.0

	## A small grey box with its words and buttons in the middle; `cb` gets the button's words.
	func message_box(p_title: String, text: String, _kind := "info", buttons := ["OK"], cb: Callable = Callable()) -> void:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", T.box("window", T.FACE, Vector4(8, 6, 8, 8)))
		add_child(panel)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		panel.add_child(col)
		var head := Label.new()
		head.text = p_title
		head.add_theme_font_override("font", T.FONT_BOLD)
		col.add_child(head)
		var words := Label.new()
		words.text = text
		col.add_child(words)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		col.add_child(row)
		for b in buttons:
			var btn := Button.new()
			btn.text = str(b)
			btn.custom_minimum_size = Vector2(75, 23)
			var said := str(b)
			btn.pressed.connect(func():
				panel.queue_free()
				if cb.is_valid():
					cb.call(said))
			row.add_child(btn)
		panel.reset_size()
		panel.position = ((size - panel.get_combined_minimum_size()) * 0.5).floor()
