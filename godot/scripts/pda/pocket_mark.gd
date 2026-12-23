extends Control

## The PDA in your pocket, in the corner of the view: what its last message is about as the
## camp's own little picture (a broken pipe, a bell at the desk, a letter), how many wait unread
## beside it. What wants something of you shakes it and blinks a few times; then, and for
## everything else, it stands still until you look (22. 12.; before it was the same bell for
## everything and gone after 14 seconds).

const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const GLYPHS := preload("res://scripts/pda/glyphs.gd")
const SHAKE_SEC := 0.55
const BLINK_SEC := 3.6
const BLINK_PERIOD := 0.3
const PLATE := Color(0.055, 0.045, 0.032, 0.76)

var _picture: Texture2D
var _count := 0
var _px := 3.0
var _age := 100.0
var _step := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


## A message came: `kind` a job's or a message's (glyphs.gd), `pressing` when it wants you.
func ring(kind: String, pressing: bool) -> void:
	_picture = GLYPHS.picture(kind)
	_age = 0.0 if pressing else BLINK_SEC
	_step = -1
	set_process(pressing)
	queue_redraw()


func set_count(count: int) -> void:
	if count != _count:
		_count = count
		queue_redraw()


## The bottom left corner it stands in, and the size of a pixel of it.
func place(corner: Vector2, px: float) -> void:
	_px = px
	size = Vector2(32, 16) * px
	position = corner - Vector2(0, size.y)
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	var step := int(_age / (0.05 if _age < SHAKE_SEC else BLINK_PERIOD))
	if step != _step:
		_step = step
		queue_redraw()
	if _age > BLINK_SEC:
		set_process(false)
		queue_redraw()


func _draw() -> void:
	if _picture == null or _count <= 0:
		return
	if _age > SHAKE_SEC and _age < BLINK_SEC and int(_age / BLINK_PERIOD) % 2 == 1:
		return
	var shake := (1.0 if int(_age / 0.05) % 2 == 0 else -1.0) if _age < SHAKE_SEC else 0.0
	draw_set_transform(Vector2(shake * _px, 0.0), 0.0, Vector2.ONE * _px)
	var art := _picture.get_size()
	var font: Font = RETRO_UI.FONT_TEXT
	var n := str(_count) if _count > 1 else ""
	var wide := 17.0 + (font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 3.0 if n != "" else 0.0)
	draw_rect(Rect2(0, 0, wide, 16), PLATE)
	draw_texture_rect(_picture, Rect2(((Vector2(17, 16) - art) * 0.5).floor(), art), false)
	if n != "":
		draw_string(font, Vector2(17, 4 + font.get_ascent(8)), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, RETRO_UI.C_AMBER)
