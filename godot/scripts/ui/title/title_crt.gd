extends Control

## The game's name on the office PC's monitor while the title has the room (the CRT's own
## picture, 640 x 480, over its desktop: building_interior.gd). The room is drawn some 240
## lines high and the monitor is a third of that, so the name stands in letters big enough to
## come through whole: two lines of it filled with the logo's chipped sign paint, the rest of
## the name under them. power(false) is the tube dark; power(true) warms it up: a line across
## the middle, opened to the picture. jolt() is a knock on the monitor: the picture slips
## sideways and catches itself. At rest nothing moves.

const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const BOOT = preload("res://scripts/ui/boot_screen.gd")
const STEP := 1.0 / 12.0
## The slips of a jolt, a step each (px of the picture).
const SLIPS := [26, -18, 10, -4, 0]
## Each line: its words, a font pixel in picture pixels (the room's own pixel is
## some eight of them: no finer), where its middle is, its colours.
const LINES := [
	["CURSED", 11, 88, Color(1.0, 0.93, 0.58), Color(1.0, 0.66, 0.16)],
	["CAMP", 11, 204, Color(1.0, 0.93, 0.58), Color(1.0, 0.66, 0.16)],
	["MANAGER", 8, 317, Color(0.94, 0.66, 0.3), Color(0.94, 0.66, 0.3)],
	["SIMULATOR", 8, 400, Color(0.94, 0.66, 0.3), Color(0.94, 0.66, 0.3)],
]

var _picture: Control
var _line: ColorRect
var _on := true
var _tween: Tween


func _init() -> void:
	name = "CrtTitle"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func build(area: Vector2) -> void:
	size = area
	clip_contents = true
	var black := ColorRect.new()
	black.color = Color(0.012, 0.01, 0.008)
	black.size = area
	add_child(black)
	_picture = Control.new()
	_picture.size = area
	_picture.pivot_offset = area * 0.5
	add_child(_picture)
	for l in LINES:
		var word := RETRO_UI.PixelTitle.new()
		# (The name of the game: CAMP is a word in the catalogue.)
		word.set_message_translation(false)
		word.configure(RETRO_UI.FONT_BIG, RETRO_UI.SIZE_BIG, int(l[1]))
		word.set_colors(l[3], l[4])
		word.set_text(str(l[0]))
		word.size = word.custom_minimum_size
		word.position = Vector2((area.x - word.size.x) * 0.5, float(l[2]) - word.size.y * 0.5).floor()
		_picture.add_child(word)
		if int(l[1]) > 8:
			BOOT.paint_logo(word, int(l[1]) / 2)
	_line = ColorRect.new()
	_line.color = Color(1.0, 0.93, 0.8)
	_line.visible = false
	add_child(_line)


func is_on() -> bool:
	return _on


func power(on: bool, warm := true) -> void:
	if _tween != null:
		_tween.kill()
	_on = on
	_line.visible = false
	_picture.visible = on
	_picture.scale = Vector2.ONE
	_picture.position = Vector2.ZERO
	_picture.modulate = Color.WHITE
	if not on or not warm:
		return
	_picture.visible = false
	_line.visible = true
	_tween = create_tween()
	_tween.tween_method(_beam, 0.0, 1.0, 0.16)
	_tween.tween_method(_open, 0.0, 1.0, 0.24)
	_tween.tween_callback(_line.hide)


## A spark in the middle drawn out into a line across the tube.
func _beam(k: float) -> void:
	var w := maxf(10.0, size.x * k * k)
	_line.size = Vector2(w, 8)
	_line.position = ((size - _line.size) * 0.5).floor()


## The line opened up and down into the picture, too bright at first.
func _open(k: float) -> void:
	var e := 1.0 - (1.0 - k) * (1.0 - k)
	_picture.visible = true
	_picture.scale = Vector2(1.0, maxf(0.02, e))
	_picture.modulate = Color(1, 1, 1).lerp(Color(3.0, 2.8, 2.4), 1.0 - e)
	_line.size = Vector2(size.x, 8.0 + (size.y - 8.0) * e)
	_line.position = Vector2(0, floorf((size.y - _line.size.y) * 0.5))
	_line.color = Color(1.0, 0.93, 0.8, (1.0 - e) * 0.8)


func jolt() -> void:
	if not _on or (_tween != null and _tween.is_running()):
		return
	_tween = create_tween()
	for x in SLIPS:
		_tween.tween_callback(func() -> void: _picture.position.x = float(x))
		_tween.tween_interval(STEP)
