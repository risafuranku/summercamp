extends Control

## The cash as a 1998 odometer: the shown sum rolls to the camp's money, its digits turning
## over one into the next (green coming in, red going out); the day at its left. The coins
## fly here (builder_module._launch_coins).

const T = preload("res://scripts/os98/os_theme.gd")
const LANG = preload("res://scripts/lang.gd")
const GREEN := Color8(80, 255, 80)
const DIM := Color8(40, 128, 40)
const DIGIT_W := 7.0

var day := 1:
	set(v):
		if v != day:
			day = v
			queue_redraw()
var _v := -1.0
var _dir := 0
var _flash := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func roll(delta: float, money: int) -> void:
	var target := float(money)
	if _v < 0.0:
		# The first look: the sum as it is (it was drawn once before it knew it: "$0").
		_v = target
		queue_redraw()
	if absf(target - _v) > 0.01:
		_dir = 1 if target > _v else -1
		_v = move_toward(_v, target, maxf(4.0, absf(target - _v) * 3.5) * delta)
		_flash = 0.8
		queue_redraw()
	elif _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			queue_redraw()


## A coin landed.
func light() -> void:
	_flash = 0.8


func _draw() -> void:
	draw_style_box(T.box("field", Color8(0, 0, 0), Vector4.ZERO), Rect2(Vector2.ZERO, size))
	var base := floorf(size.y * 0.5) + 5.0
	draw_string(T.FONT, Vector2(6, base), LANG.f("Day %d", day), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, DIM)
	# In Czech the wheels count crowns (lang.gd CROWNS_PER_DOLLAR).
	var czech := LANG.is_czech()
	var v: float = maxf(0.0, _v) * (float(LANG.CROWNS_PER_DOLLAR) if czech else 1.0)
	var whole := int(floor(v))
	var frac := v - float(whole)
	var col := GREEN
	if _flash > 0.0:
		col = Color8(170, 255, 140) if _dir >= 0 else Color8(255, 96, 80)
	var text := LANG.group_thousands(whole) + " Kč" if czech else "$" + grouped(whole)
	var x := size.x - 6.0
	var h := 14.0
	var place := 0
	for i in range(text.length() - 1, -1, -1):
		var ch := text[i]
		x -= DIGIT_W if ch.is_valid_int() else T.FONT_BOLD.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x + 1.0
		if not ch.is_valid_int():
			draw_string(T.FONT_BOLD, Vector2(x, base), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, col)
			continue
		var d := int(ch)
		# A wheel turns while every wheel under it stands on 9 (and the last one always).
		var p10 := int(pow(10, place))
		var turn := frac if place == 0 or whole % p10 == p10 - 1 else 0.0
		turn = floorf(turn * 4.0) / 4.0
		draw_string(T.FONT_BOLD, Vector2(x, base - turn * h), str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, col)
		if turn > 0.0:
			draw_string(T.FONT_BOLD, Vector2(x, base + (1.0 - turn) * h), str((d + 1) % 10), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, col)
		place += 1


static func grouped(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
