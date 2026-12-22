extends CanvasLayer

## The title's pages as the counter's own things close up (main_menu.gd's sub-pages,
## playtest 14. 11.: "the reception at dusk", the camps as keys with Dymo labels on the key
## board, a new camp a booking form, the warden their ID card). The eye bends down to the
## counter's top, which comes up over the office (materials/title_counter.gdshader: the wood
## and its blotter in the desk lamp's light, the whole window whatever its shape), and slides
## along it from one thing to the next. What lies there is the page's (a page object: paint,
## hotspots, click, key), drawn in 480 x 270 px of its own and scaled up by a whole number.
## Esc or the right button goes back. The arrows go from thing to thing on any page, Enter
## takes it; a page's own keys come first.
##
## Everything that moves is a spring by its name (springs.gd), a page's things too (glide,
## kick); at rest nothing is drawn.

signal back

const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const LANG = preload("res://scripts/lang.gd")
const CAMP_TEXT = preload("res://scripts/ui/title/camp_text.gd")
const WARDEN_LOOKS = preload("res://scripts/coop/warden_looks.gd")
const SPRINGS = preload("res://scripts/ui/title/springs.gd")
const SOUNDS = preload("res://scripts/ui/title/title_sounds.gd")
const COUNTER = preload("res://materials/title_counter.gdshader")
## The title's own cuts of the counter's art (tools/artgen/title_art.py).
const ART := "res://assets/textury/title/"
## The ID card (108 x 70): its grey photograph ground (10, 16, 35, 38) behind a warden's
## photograph (face()).
const ID_CARD := "res://assets/textury/desk/id_card.png"
const PHOTO_GROUND := Rect2(11, 17, 33, 36)
## The tractor-feed paper in parts (feed.png: a margin with its holes each side of the
## middle, FEED_TOP rows of torn edge, a body that repeats) and its green band.
const FEED := ART + "feed.png"
const FEED_GREEN := ART + "feed_green.png"
const FEED_MARGIN := 11.0
const FEED_MID := 96.0
const FEED_TOP := 7.0
const FEED_BODY := 120.0
const TAPE := ART + "tape.png"
const TAPE_H := 14.0
const W := 480
const H := 270
const ROUND := Vector2i(80, 45)
## How far one thing lies from the next along the counter (its picture's own width).
const SPAN := 640.0
## The counter's far edge, seen as it comes up.
const EDGE := 7
## The eye bending down and up again, along the counter (rad/s, no overshoot).
const BEND := 15.0
const ALONG := 13.0
const INK := Color(0.14, 0.16, 0.32)
const PENCIL := Color(0.32, 0.3, 0.28)
const RED := Color(0.66, 0.12, 0.1)
const PAPER := Color(0.93, 0.9, 0.82)
const SHADOW := Color(0.0, 0.0, 0.0, 0.38)
const LABEL := Color(0.92, 0.92, 0.9)
const LABEL_LIT := Color(1.0, 0.93, 0.66)
const FONT_PX := 8
const BIG_PX := 10


## One page's picture on the counter and the fields typed into it. The picture is wider than
## the page (ROUND it), so a sheet laid on it comes from off the counter, not out of a line.
class Sheet:
	extends Control

	var vp := SubViewport.new()
	var canvas := Control.new()
	var picture := TextureRect.new()
	var fields: Array = []

	func _init() -> void:
		vp.size = Vector2i(W + ROUND.x * 2, H + ROUND.y * 2)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		canvas.position = Vector2(ROUND)
		canvas.size = Vector2(W, H)
		canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vp.add_child(canvas)
		picture.texture = vp.get_texture()
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(picture)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func scale_to(k: int) -> void:
		size = Vector2(W, H) * float(k)
		picture.position = -Vector2(ROUND) * float(k)
		picture.size = Vector2(vp.size) * float(k)

	func draw_again() -> void:
		canvas.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	func drop_fields() -> void:
		for f in fields:
			if is_instance_valid(f):
				f.queue_free()
		fields.clear()


## The page on it now: an object with paint(desk, c), hotspots() -> [{id, rect}],
## click(id), key(event) -> bool, opened(), and if it likes closed(), start() (the thing the
## arrows begin at) and reached(id) (they came to it).
var page
## The page's own things in motion; the eye over the counter has springs of its own (the
## page is not drawn again as it only slides by).
var springs := SPRINGS.new()
var _eye := SPRINGS.new()
var _slab: Control
var _ground: ColorRect
var _ground_mat: ShaderMaterial
var _gloom: ColorRect
## The page's sheet and the one it slid away from.
var _view: Sheet
var _last: Sheet
var _side := 1.0
var _home := Vector2.ZERO
var _k := 2
var _held_down := false
var _mouse := Vector2(-1, -1)
var _pointer := Vector2(-1, -1)
var _hover := ""
## The thing the arrows are at; it answers instead of the pointer until that moves.
var _focus := ""
var _by_keys := false
var _audio: AudioStreamPlayer
var _ticks: AudioStreamPlayer
var _tex: Dictionary = {}


func _init() -> void:
	layer = 121
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_slab = Control.new()
	_slab.name = "Counter"
	_slab.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slab)
	# The office darkens a little over the far edge.
	_gloom = ColorRect.new()
	_gloom.color = Color(0, 0, 0, 0.45)
	_gloom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slab.add_child(_gloom)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = COUNTER
	_ground_mat.set_shader_parameter("wood", tex(ART + "counter.png"))
	_ground = ColorRect.new()
	_ground.material = _ground_mat
	_ground.gui_input.connect(_on_ground_input)
	_slab.add_child(_ground)
	_view = _new_sheet()
	_last = _new_sheet()
	_audio = SOUNDS.player(self)
	_ticks = SOUNDS.player(self)
	for path in [FEED, FEED_GREEN, TAPE, ID_CARD]:
		tex(path)
	get_viewport().size_changed.connect(_layout)
	set_process(false)
	_layout()


func _new_sheet() -> Sheet:
	var s := Sheet.new()
	s.canvas.draw.connect(func() -> void:
		if s == _view and page != null:
			page.paint(self, s.canvas))
	s.gui_input.connect(func(event: InputEvent) -> void:
		if s == _view:
			_on_view_input(event))
	_slab.add_child(s)
	return s


# ── opening, closing, sliding along ──────────────────────────────────────────

## `side`: where along the counter it lies from the page before (1 right, -1 left).
func open_page(p, side := 1) -> void:
	_closed()
	var was = page
	var up := visible and was != null
	if up and p != was:
		# The page before keeps its picture as it was and is left behind.
		for f in _view.fields:
			(f as LineEdit).editable = false
			(f as LineEdit).focus_mode = Control.FOCUS_NONE
		var leaving := _view
		_view = _last
		_last = leaving
		_last.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_view.drop_fields()
		_side = float(side)
	elif not up:
		_view.drop_fields()
	else:
		clear_fields()
	page = p
	_hover = ""
	_focus = ""
	springs.clear()
	if not up:
		_eye.kick("along", 0.0)
	elif p != was:
		_eye.kick("along", _side + _eye.value("along"), 0.0, ALONG)
	_eye.to("bend", 0.0 if _held_down else 1.0, BEND)
	_last.visible = up and p != was
	_view.visible = true
	visible = true
	_catch(true)
	_layout()
	if page != null and page.has_method("opened"):
		page.opened()
	redraw()
	set_process(true)
	_place()


func close() -> void:
	_closed()
	page = null
	_hover = ""
	_focus = ""
	for f in _view.fields:
		(f as LineEdit).editable = false
		(f as LineEdit).focus_mode = Control.FOCUS_NONE
	_catch(false)
	if visible:
		_eye.to("bend", 0.0, BEND)
		set_process(true)


func _closed() -> void:
	if page != null and page.has_method("closed"):
		page.closed()


## Out of sight at once (the arrival screen, the game).
func put_away() -> void:
	visible = false
	springs.finish()
	_eye.finish()


## Kept down till the title has come to light (title_entrance.gd), then let up.
func hold_down(on: bool) -> void:
	_held_down = on
	if on:
		_eye.kick("bend", 0.0)
	if page != null:
		_eye.to("bend", 0.0 if on else 1.0, BEND)
	set_process(true)


## How far the eye is bent over the counter: 0 the office, 1 nothing but the counter.
func bend() -> float:
	return _eye.value("bend") if visible else 0.0


## Each page drawn once, a frame a page, under something that hides it (title_entrance.gd).
func warm(pages: Array) -> void:
	var was = page
	for p in pages:
		if p == was:
			continue
		page = p
		_view.drop_fields()
		if p.has_method("opened"):
			p.opened()
		visible = true
		_eye.kick("bend", 1.0)
		_eye.to("bend", 1.0)
		_place()
		_view.draw_again()
		await get_tree().process_frame
		if page != p:
			# Something else was asked for meanwhile.
			return
		if p.has_method("closed"):
			p.closed()
	_view.drop_fields()
	page = null
	springs.clear()
	_eye.clear()
	_eye.to("bend", 0.0)
	visible = false
	if was != null:
		open_page(was)


## Straight to where everything is going (a page wanted at once: the shot driver, checks).
func settle() -> void:
	springs.finish()
	_eye.finish()
	_process(0.0)


func _process(delta: float) -> void:
	# (The frame that opens a page may be a long one: no jump over the motion.)
	delta = minf(delta, 1.0 / 20.0)
	var moving := _eye.step(delta)
	var live := springs.step(delta)
	_place()
	if page != null and live:
		_redraw_page()
	if live or moving:
		return
	set_process(false)
	_last.visible = false
	_last.drop_fields()
	if page == null and _eye.value("bend") <= 0.0:
		visible = false
		_view.drop_fields()
	else:
		_point_at(_pointer)


func _place() -> void:
	var area := get_viewport().get_visible_rect().size
	var away := roundf(_eye.value("along") * SPAN * float(_k))
	_slab.position.y = roundf((1.0 - _eye.value("bend")) * (area.y + float(EDGE * 2 * _k)))
	_view.position = _home + Vector2(away, 0.0)
	_last.position = _home + Vector2(away - _side * SPAN * float(_k), 0.0)
	_ground_mat.set_shader_parameter("slide", -away)


func _layout() -> void:
	if _view == null:
		return
	var vp := get_viewport().get_visible_rect().size
	_k = maxi(1, mini(int(vp.x / float(W)), int(vp.y / float(H))))
	_home = ((vp - Vector2(W, H) * float(_k)) * 0.5).floor()
	var edge := float(EDGE * _k)
	_ground.position = Vector2(0.0, -edge)
	_ground.size = Vector2(vp.x, vp.y + edge)
	_gloom.position = Vector2(0.0, -edge - float(EDGE * _k))
	_gloom.size = Vector2(vp.x, float(EDGE * _k))
	_ground_mat.set_shader_parameter("area", vp)
	_ground_mat.set_shader_parameter("px", float(_k))
	_ground_mat.set_shader_parameter("edge", edge)
	for s in [_view, _last]:
		s.scale_to(_k)
		for f in s.fields:
			_place_field(f)
	_place()


func _catch(on: bool) -> void:
	var filter := Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	_ground.mouse_filter = filter
	_view.mouse_filter = filter


func redraw() -> void:
	if _view == null:
		return
	_redraw_page()
	# What it draws may set things moving.
	set_process(true)


func _redraw_page() -> void:
	_view.draw_again()


# ── sound ────────────────────────────────────────────────────────────────────

func play(path: String, db := -8.0) -> void:
	SOUNDS.play(_audio, path, db)


## Touched, not taken.
func _tick() -> void:
	SOUNDS.play(_ticks, SOUNDS.TICK, -24.0)


# ── what a page asks ─────────────────────────────────────────────────────────

## The thing under the pointer, or the one the arrows are at.
func hovered() -> String:
	return _focus if _by_keys else _hover


## The arrows are being used, not the pointer.
func by_keys() -> bool:
	return _by_keys


func mouse() -> Vector2:
	return _mouse


## A picture by path (cached), null when it is not there.
func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


## A value of the page's own on its way to `to` (springs.gd), the page drawn again until it
## is there. Gone with the page.
func glide(id: String, to: float, rate := 26.0, damping := 1.0) -> float:
	var at := springs.to(id, to, rate, damping)
	if springs.awake:
		set_process(true)
	return at


func kick(id: String, value: float, speed := 0.0, rate := 26.0, damping := 1.0) -> void:
	springs.kick(id, value, speed, rate, damping)
	set_process(true)


# ── fields ───────────────────────────────────────────────────────────────────

## Fields typed into (a LineEdit over the picture): put over `rect` (native px), in the ink
## and letters the page is written in, as big as the picture is.
func field(rect: Rect2, placeholder := "", font: Font = null) -> LineEdit:
	var e := LineEdit.new()
	e.set_meta("rect", rect)
	e.set_meta("font_px", BIG_PX if font == RETRO_UI.FONT_BIG else FONT_PX)
	e.placeholder_text = placeholder
	var flat := StyleBoxEmpty.new()
	for s in ["normal", "focus", "read_only"]:
		e.add_theme_stylebox_override(s, flat)
	e.add_theme_color_override("font_color", INK)
	e.add_theme_color_override("font_uneditable_color", INK)
	e.add_theme_color_override("font_placeholder_color", Color(PENCIL, 0.6))
	e.add_theme_color_override("caret_color", RED)
	e.add_theme_color_override("selection_color", Color(RED, 0.25))
	e.add_theme_color_override("font_selected_color", INK)
	e.add_theme_font_override("font", font if font != null else RETRO_UI.FONT_TEXT)
	e.context_menu_enabled = false
	var id := "field:%d" % _view.fields.size()
	# LineEdit otherwise consumes Escape before the page sees it. Leave with
	# one press even while the camp name, seed or phone number has focus.
	e.gui_input.connect(func(event: InputEvent) -> void:
		if not visible or page == null:
			return
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			back.emit()
		elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_focus_next", true):
			e.accept_event()
			_go(Vector2.DOWN)
		elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_focus_prev", true):
			e.accept_event()
			_go(Vector2.UP))
	e.focus_entered.connect(func() -> void:
		_focus = id
		redraw())
	_view.add_child(e)
	_view.fields.append(e)
	_place_field(e)
	return e


func clear_fields() -> void:
	_view.drop_fields()


func _place_field(e: LineEdit) -> void:
	var r: Rect2 = e.get_meta("rect")
	e.position = r.position * float(_k)
	e.size = r.size * float(_k)
	e.add_theme_font_size_override("font_size", int(e.get_meta("font_px")) * _k)


# ── input ────────────────────────────────────────────────────────────────────

func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = _view.position + (event as InputEventMouseMotion).position
		_by_keys = false
		_point_at(_pointer)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			back.emit()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_by_keys = false
			_take(_hit((mb.position / float(_k)).floor()))


## The counter round the page.
func _on_ground_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = (event as InputEventMouseMotion).position + _ground.position
		_by_keys = false
		_point_at(_pointer)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		back.emit()


func _point_at(at: Vector2) -> void:
	if page == null:
		return
	_mouse = ((at - _view.position) / float(_k)).floor()
	var h := _hit(_mouse)
	if h != _hover:
		_hover = h
		if h != "" and not _by_keys:
			_tick()
		redraw()
	HandCursor.want(HandCursor.POINT if h != "" else HandCursor.ARROW, self)


func _take(id: String) -> void:
	if id == "" or page == null:
		return
	springs.kick("press:" + id, 1.0, 0.0, 22.0)
	page.click(id)
	redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or page == null:
		return
	if event.is_action_pressed("ui_cancel"):
		back.emit()
		get_viewport().set_input_as_handled()
		return
	var used: bool = page.has_method("key") and page.key(event)
	if used:
		redraw()
	else:
		used = _keys(event)
	if used:
		get_viewport().set_input_as_handled()


func _hit(p: Vector2) -> String:
	if page == null:
		return ""
	for h in page.hotspots():
		if (h["rect"] as Rect2).has_point(p):
			return str(h["id"])
	return ""


## The arrows from thing to thing, Enter to take it.
func _keys(event: InputEvent) -> bool:
	for way in [["ui_down", Vector2.DOWN], ["ui_up", Vector2.UP], ["ui_right", Vector2.RIGHT], ["ui_left", Vector2.LEFT]]:
		if event.is_action_pressed(way[0], true):
			_go(way[1])
			return true
	if event.is_action_pressed("ui_accept") and hovered() != "":
		_take(hovered())
		return true
	return false


func _stops() -> Array:
	var out: Array = page.hotspots()
	for i in _view.fields.size():
		if is_instance_valid(_view.fields[i]):
			out.append({"id": "field:%d" % i, "rect": _view.fields[i].get_meta("rect")})
	return out


## To the nearest thing that way: what lies straight ahead before what lies aside.
func _go(way: Vector2) -> void:
	var stops := _stops()
	var from := Rect2()
	var here := _focus if _focus != "" else _hover
	for s in stops:
		if str(s["id"]) == here:
			from = s["rect"]
	if not from.has_area():
		focus(str(page.start()) if page.has_method("start") else (str(stops[0]["id"]) if not stops.is_empty() else ""))
		return
	var best := ""
	var least := INF
	for s in stops:
		var r: Rect2 = s["rect"]
		var d := r.get_center() - from.get_center()
		var ahead := d.dot(way)
		if str(s["id"]) == here or ahead < 3.0:
			continue
		var across := absf(d.dot(way.orthogonal()))
		var half := absf(((r.size + from.size) * 0.5).dot(way.orthogonal().abs()))
		var cost := ahead + maxf(0.0, across - half) * 3.0 + across * 0.35
		if cost < least:
			least = cost
			best = str(s["id"])
	if best != "":
		focus(best)
	else:
		focus(here)


func focus(id: String) -> void:
	_by_keys = true
	if id != _focus:
		_tick()
	_focus = id
	for i in _view.fields.size():
		var f: LineEdit = _view.fields[i]
		if not is_instance_valid(f):
			continue
		if id == "field:%d" % i:
			if not f.has_focus():
				f.grab_focus()
		elif f.has_focus():
			f.release_focus()
	if page.has_method("reached"):
		page.reached(id)
	redraw()


# ── what pages draw with (native px) ─────────────────────────────────────────

func text(c: Control, pos: Vector2, s: String, col := INK, size := FONT_PX, font: Font = null) -> void:
	c.draw_string(font if font != null else RETRO_UI.FONT_TEXT, pos, LANG.money(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func text_w(s: String, size := FONT_PX, font: Font = null) -> float:
	return (font if font != null else RETRO_UI.FONT_TEXT).get_string_size(LANG.money(s), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## The bigger hand: what a page says first and what can be chosen.
func big(c: Control, pos: Vector2, s: String, col := INK) -> void:
	text(c, pos, s, col, BIG_PX, RETRO_UI.FONT_BIG)


func big_w(s: String) -> float:
	return text_w(s, BIG_PX, RETRO_UI.FONT_BIG)


## `s` in the bigger hand where it fits in `width`, or in the small one, its end cut if even
## that is too long.
func name_line(c: Control, pos: Vector2, s: String, width: float, col := INK) -> void:
	if big_w(s) <= width:
		big(c, pos, s, col)
	else:
		text(c, pos + Vector2(0, -1), clip(s, width), col)


func clip(s: String, width: float, size := FONT_PX, font: Font = null) -> String:
	if text_w(s, size, font) <= width:
		return s
	while s.length() > 1 and text_w(s + "..", size, font) > width:
		s = s.left(s.length() - 1).strip_edges()
	return s + ".."


## An ink line you can click: underlined in red with a mark before it while hovered.
func link(c: Control, pos: Vector2, s: String, id: String, col := INK) -> Rect2:
	var w := text_w(s)
	text(c, pos, s, col)
	var r := Rect2(pos + Vector2(-2, -8), Vector2(w + 4, 11))
	if hovered() == id:
		mark(c, pos, w)
	return r


## The red pencil's mark on the line written at `pos` (`w` long): under it and before it.
## `drawn` 0..1 of the line under it.
func mark(c: Control, pos: Vector2, w: float, drawn := 1.0, tall := 5) -> void:
	c.draw_rect(Rect2(pos.x - 1, pos.y + 2, roundf((w + 2) * drawn), 1), RED)
	for d in (tall + 1) / 2:
		c.draw_rect(Rect2(pos.x - 5 - (tall + 1) / 2 + 1 + d, pos.y - tall + d, 1, tall - d * 2), RED)


## The mark following a thing by its id: drawn in as the pointer comes, gone as it leaves.
func mark_for(c: Control, id: String, pos: Vector2, w: float, tall := 5) -> void:
	var drawn := glide("mark:" + id, 1.0 if hovered() == id else 0.0, 30.0)
	if hovered() == id:
		mark(c, pos, w, maxf(drawn, 0.2), tall)


## Computer paper of any size put together from the tractor-feed sheet (FEED): its holed
## margins down both sides, a torn top, a shadow under it. With `band` every other `band`
## rows from `from` (native px from the sheet's top) down are its pale green.
func paper(c: Control, r: Rect2, band := 0.0, from := 0.0) -> void:
	r = Rect2(r.position.floor(), r.size.floor())
	if r.size.y < 1.0:
		return
	c.draw_rect(Rect2(r.position + Vector2(3, FEED_TOP + 2), r.size - Vector2(0, FEED_TOP - 2)), SHADOW)
	var t := tex(FEED)
	if t == null:
		c.draw_rect(r, PAPER)
		return
	var y := 0.0
	while y < r.size.y:
		var sy := 0.0 if y == 0.0 else FEED_TOP
		var sh := minf(FEED_TOP + FEED_BODY - sy, r.size.y - y)
		_paper_rows(c, t, Rect2(r.position + Vector2(0, y), Vector2(r.size.x, sh)), sy)
		y += sh
	var g := tex(FEED_GREEN)
	if g == null or band <= 0.0:
		return
	y = from
	while y < r.size.y - 4.0:
		_paper_mid(c, g, Rect2(r.position + Vector2(FEED_MARGIN + 1, y), Vector2(r.size.x - FEED_MARGIN * 2.0 - 2, minf(band, r.size.y - y))), 0.0, fmod(y, 60.0))
		y += band * 2.0


func _paper_rows(c: Control, t: Texture2D, r: Rect2, sy: float) -> void:
	c.draw_texture_rect_region(t, Rect2(r.position, Vector2(FEED_MARGIN, r.size.y)), Rect2(0, sy, FEED_MARGIN, r.size.y))
	c.draw_texture_rect_region(t, Rect2(r.position + Vector2(r.size.x - FEED_MARGIN, 0), Vector2(FEED_MARGIN, r.size.y)), Rect2(FEED_MARGIN + FEED_MID, sy, FEED_MARGIN, r.size.y))
	_paper_mid(c, t, Rect2(r.position + Vector2(FEED_MARGIN, 0), Vector2(r.size.x - FEED_MARGIN * 2.0, r.size.y)), FEED_MARGIN, sy)


func _paper_mid(c: Control, t: Texture2D, r: Rect2, sx: float, sy: float) -> void:
	var x := 0.0
	while x < r.size.x:
		var tw := minf(FEED_MID, r.size.x - x)
		c.draw_texture_rect_region(t, Rect2(r.position + Vector2(x, 0), Vector2(tw, r.size.y)), Rect2(sx, sy, tw, r.size.y))
		x += tw


## A camp's card as the key board lays it beside the board (a slip of the paper: the camp's
## photograph glued on, its name in ink, its mode and day, till and guests in pencil).
const CARD := Vector2(98, 122)


func camp_card(c: Control, at: Vector2, camp: Dictionary) -> void:
	paper(c, Rect2(at, CARD))
	if camp.is_empty():
		return
	photo(c, Rect2(at + Vector2(14, 13), Vector2(70, 40)), CAMP_TEXT.thumb(str(camp.get("thumb", ""))))
	var x := at.x + 14
	name_line(c, Vector2(x, at.y + 71), str(camp.get("name", "Camp")), CARD.x - 28)
	# A developer camp marked DEV in red (docs/devmode.md 1. 12. „Zvlášť s cedulkou DEV“).
	if bool(camp.get("dev", false)):
		text(c, Vector2(x, at.y + 84), "DEV", RED)
		text(c, Vector2(x + text_w("DEV  "), at.y + 84), tr("DAY %d") % int(camp.get("day", 1)), PENCIL)
	else:
		text(c, Vector2(x, at.y + 84), (tr("SANDBOX") if bool(camp.get("sandbox", false)) else tr("STORY")) + "  " + tr("DAY %d") % int(camp.get("day", 1)), PENCIL)
	text(c, Vector2(x, at.y + 96), "$" + CAMP_TEXT.money(int(camp.get("money", 0))), PENCIL)
	text(c, Vector2(x, at.y + 108), tr("%d GUESTS") % int(camp.get("guests", 0)), PENCIL)


## A warden's photograph as on an ID: their figure (warden_looks.gd, in their jacket),
## head and shoulders (35 x 38 of it) at `k` times its pixels; with `edge`, glued on in a
## white edge on the ID card's grey ground (without: into a frame already there).
const FACE := Vector2i(35, 38)


func face(c: Control, at: Vector2, model: int, color: int, k := 1, edge := true) -> Rect2:
	var r := Rect2(at.floor(), Vector2(FACE) * float(k))
	if edge:
		c.draw_rect(Rect2(r.position + Vector2(2, 2), r.size + Vector2(4, 4)), Color(0, 0, 0, 0.35))
		c.draw_rect(r.grow(2), Color(0.94, 0.92, 0.86))
		var ground := tex(ID_CARD)
		if ground != null:
			c.draw_texture_rect_region(ground, r, PHOTO_GROUND)
	var t := WARDEN_LOOKS.texture(model, color, "stand")
	if t != null:
		c.draw_texture_rect_region(t, r, Rect2(t.get_width() / 2 - FACE.x / 2, 0, FACE.x, FACE.y))
	return r


## `s` broken into lines no wider than `width` (whole words).
func wrap(s: String, width: float) -> Array[String]:
	var out: Array[String] = []
	var line := ""
	for word in s.split(" ", false):
		var next := word if line == "" else line + " " + word
		if line != "" and text_w(next) > width:
			out.append(line)
			line = word
		else:
			line = next
	if line != "":
		out.append(line)
	return out


## A strip of label tape you can click, `s` printed on it: it lifts off the counter under the
## pointer, its letters lit, and is pressed down by the click.
func tape(c: Control, center: Vector2, s: String, id: String, col := Color8(24, 24, 26)) -> Rect2:
	var lit := hovered() == id
	var lift := glide("lift:" + id, 1.0 if lit else 0.0, 30.0)
	var press := springs.value("press:" + id)
	var r := _tape_at(center, s)
	var up := roundf(2.0 * lift - 3.0 * press)
	var over := Rect2(r.position - Vector2(roundf(lift - press), up), r.size)
	c.draw_rect(Rect2(r.position + Vector2(1, 1) + Vector2.ONE * maxf(0.0, up), r.size), SHADOW)
	_vinyl(c, over, col.lightened(0.16 * lift))
	text(c, over.position + Vector2(6, 11), s, LABEL_LIT if lit else LABEL, BIG_PX, RETRO_UI.FONT_BIG)
	return r


## Where a tape of `s` centred on `center` lies (for hotspots, before it is drawn).
func tape_rect(center: Vector2, s: String) -> Rect2:
	return _tape_at(center, s).grow_individual(2, 0, 2, 1)


func _tape_at(center: Vector2, s: String) -> Rect2:
	var w := maxf(24.0, big_w(s) + 11.0)
	return Rect2((center - Vector2(w * 0.5, 7)).floor(), Vector2(w, TAPE_H))


func _vinyl(c: Control, r: Rect2, col: Color) -> void:
	var t := tex(TAPE)
	if t == null:
		c.draw_rect(r, col)
		return
	# The strip's picture is a middle grey: a colour half as bright again comes out as itself.
	var tint := Color(col.r * 1.7, col.g * 1.7, col.b * 1.7)
	var h := t.get_height()
	var bottom := 3.0
	for part in [[0.0, 2.0, 0.0], [2.0, r.size.x - 4.0, 2.0], [r.size.x - 2.0, 2.0, 62.0]]:
		var x: float = part[0]
		var left: float = part[1]
		while left > 0.0:
			var w := minf(left, 60.0)
			c.draw_texture_rect_region(t, Rect2(r.position + Vector2(x, 0), Vector2(w, r.size.y - bottom)), Rect2(part[2], 0, w, r.size.y - bottom), tint)
			c.draw_texture_rect_region(t, Rect2(r.position + Vector2(x, r.size.y - bottom), Vector2(w, bottom)), Rect2(part[2], h - bottom, w, bottom), tint)
			x += w
			left -= w


## A photograph glued in: a white edge, a strip of tape over its top.
func photo(c: Control, r: Rect2, t: Texture2D) -> void:
	c.draw_rect(Rect2(r.position + Vector2(-1, -1), r.size + Vector2(4, 4)), Color(0, 0, 0, 0.3))
	c.draw_rect(r.grow(2), Color(0.94, 0.92, 0.86))
	if t != null:
		c.draw_texture_rect(t, r, false)
	else:
		c.draw_rect(r, Color(0.2, 0.2, 0.2))
	c.draw_rect(Rect2(r.position.x + floorf(r.size.x * 0.5) - 9, r.position.y - 4, 18, 6), Color(0.92, 0.88, 0.7, 0.62))


## A small strip of tape with `s` punched into it, white on `col`: a thing's name.
func dymo(c: Control, center: Vector2, s: String, col := Color8(24, 24, 26)) -> Rect2:
	var t := s.to_upper()
	var w := maxf(14.0, text_w(t) + 7.0)
	var r := Rect2((center - Vector2(w * 0.5, 5)).floor(), Vector2(w, 11))
	c.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), SHADOW)
	_vinyl(c, r, col)
	text(c, r.position + Vector2(4, 8), t, LABEL)
	return r
