extends Control

## The day's line over GuestRack's arrivals: the hours guests turn up in, now, and everybody
## who is coming standing at their hour (at the barrier already: at now, in red). It only draws
## what guestrack_app.gd hands it (show_day).

const T = preload("res://scripts/os98/os_theme.gd")
const SEASON = preload("res://core/systems/season.gd")
const CARD = preload("res://scripts/os98/apps/booking_card.gd")

const FROM_H := 7
const TO_H := 20
const DAY_W := 44.0
const FIGURE_H := 38
const LINE_Y := 50.0
const RED := Color8(170, 0, 0)
const PAST := Color8(228, 228, 222)

## [{id, name, party, figure, abs, at_gate}], the minute now (from day 1), the one picked.
var _rows: Array = []
var _now := 0
var _picked := -1


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true


func show_day(rows: Array, now_abs: int, picked: int) -> void:
	if rows == _rows and now_abs == _now and picked == _picked:
		return
	_rows = rows
	_now = now_abs
	_picked = picked
	queue_redraw()


## Today, or the first day somebody comes when today brings nobody more.
func _day() -> int:
	var today := _now / 1440
	var first := -1
	for r in _rows:
		if bool(r["at_gate"]) or int(r["abs"]) / 1440 == today:
			return today
		first = int(r["abs"]) / 1440 if first < 0 else mini(first, int(r["abs"]) / 1440)
	return today if first < 0 else first


func _x(minute: float) -> float:
	return DAY_W + 10.0 + clampf((minute / 60.0 - FROM_H) / (TO_H - FROM_H), 0.0, 1.0) * (size.x - DAY_W - 24.0)


func _draw() -> void:
	draw_style_box(T.box("field", T.WHITE, Vector4.ZERO), Rect2(Vector2.ZERO, size))
	var day := _day()
	var now := float(_now - day * 1440)
	# The leaf of the calendar.
	draw_rect(Rect2(6, 8, DAY_W - 10, 14), RED)
	draw_rect(Rect2(6, 8, DAY_W - 10, 42), T.TEXT, false, 1.0)
	_centred(SEASON.weekday_short(day + 1), 6 + (DAY_W - 10) * 0.5, 19, T.WHITE, false, 1)
	_centred(str(int((SEASON.date_of(day + 1) as Dictionary)["d"])), 6 + (DAY_W - 10) * 0.5, 43, T.TEXT, true, 2)
	if now > FROM_H * 60:
		draw_rect(Rect2(_x(0), 3, _x(now) - _x(0), LINE_Y - 3), PAST)
	draw_rect(Rect2(_x(0), LINE_Y, _x(24 * 60) - _x(0), 2), T.TEXT)
	for h in range(FROM_H, TO_H + 1):
		var x := floorf(_x(h * 60))
		draw_rect(Rect2(x, LINE_Y, 1, 6 if h % 2 == 0 else 4), T.TEXT)
		if h % 2 == 0:
			_centred(str(h), x, LINE_Y + 16, T.SHADOW, false, 1)
	if now >= 0.0:
		draw_rect(Rect2(floorf(_x(now)) - 1, 3, 2, LINE_Y + 2), RED)
	# In the order they come, side by side when their hours are close.
	var order := _rows.duplicate()
	order.sort_custom(func(a, b) -> bool: return int(a["abs"]) < int(b["abs"]))
	var free := DAY_W + 2.0
	for r in order:
		if not bool(r["at_gate"]) and int(r["abs"]) / 1440 != day:
			continue
		var x := floorf(_x(now if bool(r["at_gate"]) else float(int(r["abs"]) - day * 1440)))
		var tex: Texture2D = CARD.small(str(r["figure"]), FIGURE_H)
		if tex == null:
			continue
		var at := Vector2(clampf(x - floorf(tex.get_width() * 0.5), free, maxf(free, size.x - tex.get_width() - 4)), LINE_Y - FIGURE_H)
		free = at.x + tex.get_width() + (14.0 if int(r["party"]) > 1 else 2.0)
		draw_rect(Rect2(x - 1, LINE_Y, 3, 5), RED if bool(r["at_gate"]) else T.TEXT)
		if int(r["id"]) == _picked:
			for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)]:
				draw_texture(tex, at + o, Color(0, 0, 0.5))
		draw_texture(tex, at)
		if int(r["party"]) > 1:
			var n := "x%d" % int(r["party"])
			var w := T.FONT_BOLD.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x
			draw_rect(Rect2(at + Vector2(tex.get_width() - 4, FIGURE_H - 12), Vector2(w + 3, 11)), T.WHITE)
			draw_string(T.FONT_BOLD, at + Vector2(tex.get_width() - 2, FIGURE_H - 3), n, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, RED if bool(r["at_gate"]) else T.TEXT)


func _centred(s: String, x: float, y: float, col: Color, bold: bool, k: int) -> void:
	var f := T.FONT_BOLD if bold else T.FONT
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE * k).x
	draw_string(f, Vector2(floorf(x - w * 0.5), y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE * k, col)
