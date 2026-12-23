extends "res://scripts/closeup/closeup_view.gd"

## The camp's account books, close up: what every one of them has alike. The open book
## (assets/textury/closeup/ledger.png), its pages under paper tabs along the top edge, the
## writing in ink and pencil, the pencilled boxes and buttons, the ID photo, the rubber
## stamp that lands on the page. A book says its pages (`_pages`, `_tab_word`) and what is
## on them; built on it: business/ledger_closeup.gd (a business), staff/staff_ledger.gd
## (the staffroom).

const BUSINESS := preload("res://scripts/business/business_runtime.gd")
const LANG := preload("res://scripts/lang.gd")
const PIC := "res://assets/textury/closeup/ledger.png"
const PARTS := "res://assets/textury/closeup/parts/"
const PHOTOS := "res://assets/textury/os98/photos/"
const SFX_STAMP := "res://assets/sfx/desk/stamp.mp3"
const SFX_PAGE := "res://assets/sfx/desk/paper_slide.mp3"
const LEFT := Rect2(38, 40, 100, 140)
const RIGHT := Rect2(160, 40, 92, 140)
## The first row of writing, under the page's head and its title line.
const TOP := 74.0
## The head's own line, clear of the tabs (a Czech capital's hook ran up under them).
const HEAD_Y := 50.0
const INK := Color(0.16, 0.18, 0.34)
const PENCIL := Color(0.3, 0.29, 0.28)
const RED := Color(0.66, 0.12, 0.1)
const GREEN := Color(0.1, 0.4, 0.14)
## A yellow highlighter over the row picked, fainter over the one under the pointer.
const PICKED := Color(1, 0.9, 0.5, 0.35)
const HOVERED := Color(1, 0.9, 0.5, 0.18)
const STAMP_SEC := 1.6

var _page := ""
var _candidate := 0
var _stamp_t := -1.0
var _stamp_text := ""
var _tex: Dictionary = {}
var _boxes: Dictionary = {}           # colour -> the pencil box's nine-slice


func _ready() -> void:
	strip_over = true
	super._ready()
	picture = load(PIC) if ResourceLoader.exists(PIC) else null


# ── what a book says for itself ──────────────────────────────────────────────

## Its pages, in order.
func _pages() -> Array:
	return []


## The word on a page's tab.
func _tab_word(_id: String) -> String:
	return ""


# ── the tabs and the stamp ───────────────────────────────────────────────────

## The tabs along the top edge, each as wide as its word.
func _tab_rect(i: int) -> Rect2:
	var x := 38.0
	for j in i:
		x += _tab_w(j) + 1.0
	return Rect2(x, 24, _tab_w(i), 13)


## (Close round the word: the six in Czech ran off the picture, Z REPORT cut in half.)
func _tab_w(i: int) -> float:
	var w := RETRO_UI.FONT_LABEL.get_string_size(tr(_tab_word(str(_pages()[i]))), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	return maxf(26.0, w + 5.0)


func _tab_spots() -> Array:
	var out: Array = []
	var pages := _pages()
	for i in pages.size():
		out.append({"id": "tab:" + str(pages[i]), "rect": _tab_rect(i)})
	return out


## Paper slips stuck in along the top edge, the open page's the highest.
func _paint_tabs(c: Control) -> void:
	var pages := _pages()
	for i in pages.size():
		var r := _tab_rect(i)
		var on: bool = pages[i] == _page
		var rr := r if on else Rect2(r.position + Vector2(0, 2), r.size - Vector2(0, 2))
		var tab := _part("paper_tab")
		if tab != null:
			c.draw_texture_rect(tab, rr, false, Color(1, 1, 1) if on else Color(0.82, 0.78, 0.7))
		_centre(c, rr, tr(_tab_word(str(pages[i]))), INK if on else PENCIL, RETRO_UI.FONT_LABEL)
		if hovered() == "tab:" + str(pages[i]):
			c.draw_rect(rr, HOVERED)


## The left page's head: whose book it is and the day.
func _paint_head(c: Control, title: String) -> void:
	_text(c, Vector2(LEFT.position.x, HEAD_Y), title, INK, 10, RETRO_UI.FONT_BIG)
	_right(c, LEFT.end.x, HEAD_Y, LANG.f("Day %d", INSTANCE.core(self).get_day()), PENCIL)


func _stamp(text: String) -> void:
	_stamp_t = 0.0
	_stamp_text = tr(text)
	play(SFX_STAMP, -4.0)


func _tick(delta: float) -> void:
	if _stamp_t >= 0.0:
		_stamp_t += delta
		if _stamp_t > STAMP_SEC:
			_stamp_t = -1.0


## The stamp coming down on the right page: big, then its own size, then dry.
func _paint_stamp(c: Control) -> void:
	if _stamp_t < 0.0:
		return
	var k := clampf(_stamp_t * 6.0, 0.0, 1.0)
	var sz := lerpf(2.0, 1.0, k)
	var col := Color(0.72, 0.1, 0.12, 0.85 * clampf(2.0 - _stamp_t, 0.0, 1.0))
	var font: Font = RETRO_UI.FONT_BIG
	var w := font.get_string_size(_stamp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * sz)).x
	var at := Vector2(RIGHT.get_center().x - w * 0.5, 120)
	var frame := _part("stamp_frame")
	if frame != null:
		c.draw_texture_rect(frame, Rect2(at - Vector2(8, 15 * sz), Vector2(w + 16, 20 * sz)), false, Color(1, 1, 1, col.a))
	c.draw_string(font, at, _stamp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * sz), col)


## A pencilled button at the bottom of the right page (0 the lowest), clear of the stamp.
func _rbutton(i: int) -> Rect2:
	return Rect2(RIGHT.position.x, 160 - i * 18, 68, 14)


# ── the writing ──────────────────────────────────────────────────────────────

func _font() -> Font:
	return RETRO_UI.FONT_TEXT


func _text(c: Control, pos: Vector2, s: String, col := INK, size := 8, font: Font = null) -> void:
	c.draw_string(font if font != null else _font(), pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _right(c: Control, x: float, y: float, s: String, col := INK) -> void:
	c.draw_string(_font(), Vector2(x - _width(s), y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


func _centre(c: Control, r: Rect2, s: String, col: Color, font: Font = null) -> void:
	var f: Font = font if font != null else _font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	c.draw_string(f, Vector2(r.get_center().x - w * 0.5, r.position.y + r.size.y * 0.5 + 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


## Words wrapped to `width` px, from `at` down, `pitch` apart; returns the next y.
func _wrap_at(c: Control, at: Vector2, s: String, width: float, col := INK, pitch := 9.0) -> float:
	var y := at.y
	for line in _wrap(s, _font(), 8, width):
		_text(c, Vector2(at.x, y), str(line), col)
		y += pitch
	return y


func _width(s: String) -> float:
	return _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x


## `s` cut to `room` (a long Czech name ran into its price).
func _fit(s: String, room: float) -> String:
	if _width(s) <= room:
		return s
	var out := s
	while out.length() > 3 and _width(out + ".") > room:
		out = out.left(-1)
	return out.strip_edges() + "."


func _part(key: String) -> Texture2D:
	if not _tex.has(key):
		_tex[key] = load(PARTS + key + ".png") if ResourceLoader.exists(PARTS + key + ".png") else null
	return _tex[key]


## Somebody's ID photo, glued in at `r`.
func _paint_photo(c: Control, slug: String, r: Rect2) -> void:
	var name := BUSINESS.photo_of(slug)
	var k := "photo:" + name
	if not _tex.has(k):
		var p := PHOTOS + name + ".png"
		_tex[k] = load(p) if ResourceLoader.exists(p) else null
	if _tex[k] != null:
		c.draw_texture_rect(_tex[k], r, false)
	c.draw_rect(r.grow(1.0), PENCIL, false, 1.0)


# ── the pencil ───────────────────────────────────────────────────────────────

## A box pencilled round `r`: the render of a pencilled box, nine-sliced, in `col`.
func _pencil_box(c: Control, r: Rect2, col := PENCIL) -> void:
	var t := _part("pencil_box")
	if t == null:
		c.draw_rect(r, col, false, 1.0)
		return
	var key := col.to_html()
	if not _boxes.has(key):
		var sb := StyleBoxTexture.new()
		sb.texture = t
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			sb.set_texture_margin(side, 4.0)
		sb.modulate_color = Color(col.r * 1.6, col.g * 1.6, col.b * 1.6)
		_boxes[key] = sb
	c.draw_style_box(_boxes[key], r)


## A button pencilled on the page (`label` goes through the translation).
func _pencil_button(c: Control, r: Rect2, label: String, col: Color, id: String) -> void:
	if hovered() == id:
		c.draw_rect(r, Color(col.r, col.g, col.b, 0.22))
	_pencil_box(c, r, col)
	_centre(c, r, tr(label), col, RETRO_UI.FONT_LABEL)


## A small box to tick, nine pixels a side, its corner at `at`; `col` the box's, the tick
## in `tick`.
func _tick_box(c: Control, at: Vector2, on: bool, col := PENCIL, tick := GREEN) -> void:
	var t := _part("pencil_tick_box")
	if t != null:
		c.draw_texture(t, at.floor(), Color(col.r * 1.6, col.g * 1.6, col.b * 1.6))
	if on:
		for p in [Vector2(2, 4), Vector2(3, 5), Vector2(4, 6), Vector2(5, 5), Vector2(6, 4), Vector2(7, 3), Vector2(8, 2), Vector2(9, 1)]:
			c.draw_rect(Rect2(at.floor() + p + Vector2(0, -1), Vector2(1, 2)), tick)
