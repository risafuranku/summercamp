extends CanvasLayer

## Developer mode's record (docs/devmode.md; Richard 1. 12.: „udělá se snímek obrazovky, zapíšou
## se nějaké debug data o tom co se ve hře zrovna dělo, a otevřeš mi textové pole abych zapsal co
## je špatně... ESC to zrušim, enterem odešlu, myší můžu ještě kreslit a kroužkovat“). F12: the
## screen as it was stays up, the game stops (alone; in co-op the camp runs on for the others,
## your screen is the picture), the left button draws in red on it, the right takes the last
## stroke off, the line at the bottom takes the note. Enter keeps it (dev_records.gd: a folder in
## zaznamy/; a co-op client's goes to the host's machine, request "dev_record"), Esc throws it
## away. The state is taken the moment F12 is pressed (dev_state.gd).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const STATE = preload("res://scripts/dev/dev_state.gd")
const RECORDS = preload("res://scripts/dev/dev_records.gd")
const INK := Color(0.92, 0.08, 0.06)

var dev
var _shot: Image
var _state: Dictionary = {}
var _strokes: Array = []
var _view: TextureRect
var _pen: Control
var _note: LineEdit
var _paused_by_me := false
var _prev_mouse := Input.MOUSE_MODE_CAPTURED
var _sending := false


func _ready() -> void:
	layer = 130
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_open() -> bool:
	return _view != null and is_instance_valid(_view)


func open() -> void:
	if is_open():
		return
	_shot = get_viewport().get_texture().get_image()
	_state = STATE.gather(dev.main)
	_strokes.clear()
	if not INSTANCE.coop(self).has_partner() and not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	var input = INSTANCE.input(self)
	_prev_mouse = input.get_mouse_mode()
	input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var scale := RETRO_UI.ui_scale(get_viewport().get_visible_rect().size.y, get_viewport().get_visible_rect().size.x)
	_view = TextureRect.new()
	_view.texture = ImageTexture.create_from_image(_shot)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_pen = Control.new()
	_pen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pen.mouse_filter = Control.MOUSE_FILTER_STOP
	_pen.draw.connect(_draw_strokes)
	_pen.gui_input.connect(_on_pen)
	add_child(_pen)
	_note = LineEdit.new()
	_note.add_theme_font_override("font", RETRO_UI.FONT_TEXT)
	_note.add_theme_font_size_override("font_size", RETRO_UI.SIZE_TEXT * scale)
	_note.add_theme_color_override("font_color", RETRO_UI.C_BONE)
	_note.add_theme_color_override("caret_color", RETRO_UI.C_AMBER)
	_note.add_theme_stylebox_override("normal", RETRO_UI.flat_box(RETRO_UI.C_LCD, RETRO_UI.C_AMBER_DIM, scale, 1, 3))
	_note.add_theme_stylebox_override("focus", RETRO_UI.flat_box(RETRO_UI.C_LCD, RETRO_UI.C_AMBER, scale, 1, 3))
	_note.text_submitted.connect(func(t: String): _keep(t))
	add_child(_note)
	# (Placed once in the layer: anchors set before it is in the tree took the window's size on
	# top of the position, and it sat off the screen.)
	var vp := get_viewport().get_visible_rect().size
	_note.size = Vector2(vp.x * 0.7, RETRO_UI.SIZE_TEXT * scale + 8 * scale)
	_note.position = Vector2((vp.x - _note.size.x) * 0.5, vp.y - _note.size.y - 10 * scale)
	_note.grab_focus.call_deferred()


func _input(event: InputEvent) -> void:
	if not is_open() or _sending:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _on_pen(event: InputEvent) -> void:
	var b := event as InputEventMouseButton
	if b != null and b.pressed:
		if b.button_index == MOUSE_BUTTON_LEFT:
			_strokes.append(PackedVector2Array([b.position]))
		elif b.button_index == MOUSE_BUTTON_RIGHT and not _strokes.is_empty():
			_strokes.pop_back()
		_pen.queue_redraw()
		_note.grab_focus()
		return
	var m := event as InputEventMouseMotion
	if m != null and (m.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and not _strokes.is_empty():
		var s: PackedVector2Array = _strokes[-1]
		s.append(m.position)
		_strokes[-1] = s
		_pen.queue_redraw()


func _draw_strokes() -> void:
	var w := maxf(3.0, _pen.size.y / 240.0)
	for s in _strokes:
		var pts: PackedVector2Array = s
		if pts.size() == 1:
			_pen.draw_circle(pts[0], w * 0.5, INK)
		elif pts.size() > 1:
			_pen.draw_polyline(pts, INK, w)


## Enter: the picture as drawn on taken off the screen, written (or sent to the host).
func _keep(text: String) -> void:
	if _sending:
		return
	_sending = true
	_note.visible = false
	await RenderingServer.frame_post_draw
	var drawn := get_viewport().get_texture().get_image()
	var coop = INSTANCE.coop(self)
	var warden := _warden()
	if coop.is_client():
		coop.send_request("dev_record", [warden, text, _state, drawn.save_jpg_to_buffer(0.9), _shot.save_jpg_to_buffer(0.9)])
	else:
		RECORDS.write(warden, text, _state, drawn.save_png_to_buffer(), _shot.save_png_to_buffer(), "png")
	_close()
	var hud = dev.main.get("_hud_manager")
	if hud != null:
		hud.push_status(tr("Record kept."), 1)


func _close() -> void:
	for n in [_view, _pen, _note]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_view = null
	_pen = null
	_note = null
	_sending = false
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false
	INSTANCE.input(self).set_mouse_mode(_prev_mouse)


func _warden() -> String:
	var coop = INSTANCE.coop(self)
	var n := ""
	if coop.has_method("my_look"):
		n = str((coop.my_look() as Dictionary).get("n", ""))
	return n if n != "" else "warden"
