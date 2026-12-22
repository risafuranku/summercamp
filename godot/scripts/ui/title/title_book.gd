extends Control

## The guest book open on the counter: the title screen's own menu (main_menu.gd's main
## page, playtest 14. 11.: "the items in the guest book"). The reception's register
## (assets/textury/title/book.png) drawn at its own pixels with the game's pixel letters
## in ink and scaled up by a whole number, as the counter's close-ups are, in the corner of
## the office at dusk (title_stage.gd), its near corner out of the picture: it lies closer to
## you than the rest. On the left page what you can do, a line each; on the right the last
## entry: the camp CONTINUE goes back to, its photograph glued in, its day, till and warden in
## pencil. The line under the pointer (or chosen with the keys) is underlined with the red
## pencil as it gets there. The book slides aside when something on the counter is taken, and
## back. Nothing moves while nothing is done.

signal activated(id: String)
signal hovered(id: String, pointer: bool)

const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const LANG = preload("res://scripts/lang.gd")
const SPRINGS = preload("res://scripts/ui/title/springs.gd")
const SOUNDS = preload("res://scripts/ui/title/title_sounds.gd")
const BOOK := "res://assets/textury/title/book.png"
const SFX_PEN := "res://assets/sfx/desk/pen.mp3"
const SFX_BOOK := "res://assets/sfx/desk/book.mp3"
const W := 296
const H := 222
## How much of it is out of the picture on the right and at the foot (its own px).
const OUT := Vector2(12, 36)
const INK := Color(0.14, 0.16, 0.32)
const PENCIL := Color(0.25, 0.23, 0.22)
const RED := Color(0.66, 0.12, 0.1)
const OFF := Color(0.55, 0.5, 0.42)
## The left page: where the lines start, the first baseline, one every PITCH (native px; the
## printed lines lie under them: tools/artgen/title_art.py).
const LEFT_X := 28
const ROW0 := 48
const PITCH := 16
const LEFT_W := 112
const HEAD_Y := 22
## The right page.
const RIGHT_X := 168
const RIGHT_W := 100
const PHOTO := Rect2(170, 34, 96, 55)
const FONT_PX := 8
const BIG_PX := 10
## Aside and back (rad/s).
const SLIDE := 14.0

var items: Array[Dictionary] = []
## The last entry: {name, lines: [String], thumb: Texture2D}; {} none.
var entry: Dictionary = {}
var _sel := 0
var _hover := -1
var _k := 2
var _vp: SubViewport
var _canvas: Control
var _view: TextureRect
var _tex: Texture2D
var _audio: AudioStreamPlayer
var _ticks: AudioStreamPlayer
var _springs := SPRINGS.new()
var _here := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tex = load(BOOK) if ResourceLoader.exists(BOOK) else null
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_canvas = Control.new()
	_canvas.size = Vector2(W, H)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_paint)
	_vp.add_child(_canvas)
	_view = TextureRect.new()
	_view.texture = _vp.get_texture()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_audio = SOUNDS.player(self)
	_ticks = SOUNDS.player(self)
	_springs.to("aside", 0.0, SLIDE)
	set_process(false)


## In the lower right of a `vp`-sized screen, as big as a whole number lets it be.
func layout(vp: Vector2) -> void:
	_k = clampi(int(vp.y / 330.0), 2, 8)
	size = Vector2(W, H) * float(_k)
	position = (vp - (Vector2(W, H) - OUT) * float(_k)).floor()
	if _view != null:
		_view.size = size
		_slide()


## On the counter in front of you or slid aside off it. (Only its picture moves: it takes
## the pointer where it is going to lie at once, and none while it is away.)
func bring(here: bool, at_once := false) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if here else Control.MOUSE_FILTER_IGNORE
	if here != _here:
		_hover = -1
		_redraw()
	_here = here
	_springs.to("aside", 0.0 if here else 1.0, SLIDE)
	if at_once:
		_springs.finish()
	visible = true
	_slide()
	set_process(true)


func is_here() -> bool:
	return _here


## Set down on the counter as the title comes to light.
func set_down() -> void:
	bring(true)
	SOUNDS.play(_audio, SFX_BOOK, -9.0)


func tick_off() -> void:
	SOUNDS.play(_audio, SFX_PEN, -11.0)


func _slide() -> void:
	var k := _springs.value("aside")
	_view.position = (Vector2(0.62, 1.04) * k * (size - OUT * float(_k))).round()


func _process(delta: float) -> void:
	var live := _springs.step(minf(delta, 1.0 / 20.0))
	_slide()
	if live:
		_redraw()
		return
	set_process(false)
	if not _here:
		visible = false


func set_items(new_items: Array[Dictionary], select_id := "") -> void:
	items = new_items
	_hover = -1
	_sel = 0
	for i in items.size():
		if str(items[i].get("id", "")) == select_id:
			_sel = i
	if not _enabled(_sel):
		_sel = _next_enabled(_sel, 1)
	_redraw()


func set_entry(d: Dictionary) -> void:
	entry = d
	_redraw()


func _index_of(id: String) -> int:
	for i in items.size():
		if str(items[i].get("id", "")) == id and _enabled(i):
			return i
	return -1


## A thing on the counter can only do what its enabled line in the book can do.
func select_id(id: String, activate := false) -> bool:
	var i := _index_of(id)
	if i < 0:
		return false
	if activate:
		_activate(i)
	elif i != _sel:
		_sel = i
		_tick()
		_redraw()
	return true


func pointing() -> bool:
	return _here and _hover >= 0


## Keys and pad on the main page (main_menu._unhandled_input): true when used.
func handle_input(event: InputEvent) -> bool:
	if items.is_empty():
		return false
	if event.is_action_pressed("ui_down"):
		_move(1)
		return true
	if event.is_action_pressed("ui_up"):
		_move(-1)
		return true
	if event.is_action_pressed("ui_accept"):
		_activate(_sel)
		return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var row := _row_at(_native((event as InputEventMouseMotion).position))
		if row != _hover:
			_hover = row
			if row >= 0:
				if row != _sel:
					_tick()
				_sel = row
			hovered.emit(str(items[row].get("id", "")) if row >= 0 else "", true)
			_redraw()
		HandCursor.want(HandCursor.POINT if row >= 0 else HandCursor.ARROW, self)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var row := _row_at(_native(mb.position))
			if row >= 0:
				_activate(row)
				accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover >= 0:
		_hover = -1
		_redraw()


func _native(p: Vector2) -> Vector2:
	return p / float(_k)


## The last entry on the right, or the line on the left under `p` (native px), -1 none.
func _row_at(p: Vector2) -> int:
	if not entry.is_empty() and Rect2(RIGHT_X - 6, 8, RIGHT_W + 12, 136).has_point(p):
		return _index_of("continue")
	if p.x < LEFT_X - 14 or p.x > LEFT_X + LEFT_W + 6:
		return -1
	for i in items.size():
		var base := float(ROW0 + PITCH * i)
		if p.y >= base - PITCH + 4.0 and p.y < base + 4.0:
			return i if _enabled(i) else -1
	return -1


func _enabled(i: int) -> bool:
	return i >= 0 and i < items.size() and bool(items[i].get("enabled", true))


func _next_enabled(from: int, dir: int) -> int:
	var i := from
	for _n in items.size():
		i = posmod(i + dir, items.size())
		if _enabled(i):
			return i
	return from


func _move(dir: int) -> void:
	_sel = _next_enabled(_sel, dir)
	_hover = -1
	_tick()
	hovered.emit(str(items[_sel].get("id", "")), false)
	_redraw()


func _activate(i: int) -> void:
	if not _enabled(i):
		return
	_sel = i
	_redraw()
	activated.emit(str(items[i].get("id", "")))


func _tick() -> void:
	SOUNDS.play(_ticks, SOUNDS.TICK, -24.0)


func _redraw() -> void:
	if _canvas == null:
		return
	_canvas.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _glide(id: String, to: float, rate: float) -> float:
	var at := _springs.to(id, to, rate)
	if _springs.awake:
		set_process(true)
	return at


# ── drawing (native px) ──────────────────────────────────────────────────────

func _paint() -> void:
	var c := _canvas
	if _tex != null:
		c.draw_texture(_tex, Vector2.ZERO)
	_text(c, Vector2(LEFT_X, HEAD_Y), tr("GUEST BOOK"), RED)
	for i in items.size():
		var base := float(ROW0 + PITCH * i)
		var on := i == _sel and _enabled(i)
		var in_by := roundf(3.0 * _glide("in:" + str(items[i].get("id", "")), 1.0 if on else 0.0, 32.0))
		var s := tr(str(items[i].get("text", "")))
		var x := float(LEFT_X) + in_by
		_big(c, Vector2(x, base), s, INK if _enabled(i) else OFF)
		if on:
			# Underlined as far as the pencil has got, a red mark before it.
			var drawn := maxf(0.15, _springs.value("in:" + str(items[i].get("id", ""))))
			c.draw_rect(Rect2(x - 1, base + 2, roundf((_big_w(s) + 2) * drawn), 1), RED)
			for d in 4:
				c.draw_rect(Rect2(x - 8 + d, base - 8 + d, 1, 7 - d * 2), RED)
	_paint_entry(c)


func _paint_entry(c: Control) -> void:
	if entry.is_empty():
		_text(c, Vector2(RIGHT_X, HEAD_Y), "1998", PENCIL)
		return
	var name := str(entry.get("name", ""))
	if _big_w(name) <= RIGHT_W:
		_big(c, Vector2(RIGHT_X, HEAD_Y), name, INK)
	else:
		while name.length() > 1 and _small_w(name + "..") > RIGHT_W:
			name = name.left(name.length() - 1)
		_text(c, Vector2(RIGHT_X, HEAD_Y), name if name == str(entry.get("name", "")) else name + "..", INK)
	var thumb: Texture2D = entry.get("thumb")
	var y := float(ROW0)
	if thumb != null:
		# Glued in, a white edge round it, a strip of tape over its top.
		c.draw_rect(Rect2(PHOTO.position + Vector2(-1, -1), PHOTO.size + Vector2(4, 4)), Color(0, 0, 0, 0.28))
		c.draw_rect(PHOTO.grow(2), Color(0.94, 0.92, 0.86))
		c.draw_texture_rect(thumb, PHOTO, false)
		c.draw_rect(Rect2(PHOTO.position.x + PHOTO.size.x * 0.5 - 11, PHOTO.position.y - 5, 22, 7), Color(0.92, 0.88, 0.7, 0.62))
		y = float(ROW0 + PITCH * 4)
	for line in entry.get("lines", []):
		# (Drawn, not a Label: the dollars to crowns by hand, LANG.money.)
		_text(c, Vector2(RIGHT_X, y), LANG.money(str(line)).to_upper(), PENCIL)
		y += float(PITCH)


func _text(c: Control, pos: Vector2, s: String, col: Color) -> void:
	c.draw_string(RETRO_UI.FONT_TEXT, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, col)


func _small_w(s: String) -> float:
	return RETRO_UI.FONT_TEXT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x


func _big(c: Control, pos: Vector2, s: String, col: Color) -> void:
	c.draw_string(RETRO_UI.FONT_BIG, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG_PX, col)


func _big_w(s: String) -> float:
	return RETRO_UI.FONT_BIG.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG_PX).x
