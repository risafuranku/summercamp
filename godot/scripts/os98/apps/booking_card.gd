extends Control

## CampMail's booking form (Richard 24. 11. and 22. 12., docs/DESIGN.md §4): the paper on
## which a party is let in or turned away. Who comes and when, their nights as leaves of the
## calendar, the beds they would take out of the free ones, what the kind likes with a tick or
## a cross for whether the camp has it, NIGHT RISK in the status bar's own lamps (lit now,
## framed what the party adds), the money. Answered, it is stamped.
##
## It only draws what mail_app.gd hands it (show_booking) and says when a stamp has dried.

signal stamped(kind: String)

const T = preload("res://scripts/os98/os_theme.gd")
const LANG = preload("res://scripts/lang.gd")
const SEASON = preload("res://core/systems/season.gd")
const F_STAMP: FontFile = preload("res://assets/fonts/jersey10.fnt")

const PAPER := Color8(255, 253, 236)
const PRINT := Color8(150, 40, 32)
const RULE := Color8(214, 196, 168)
const INK := Color8(24, 24, 40)
const FAINT := Color8(116, 110, 100)
const GOLD := Color8(160, 90, 0)
const YES := Color8(0, 128, 40)
const NO := Color8(192, 24, 16)
const STAMP_INK := {"in": Color(0.10, 0.45, 0.20, 0.9), "out": Color(0.72, 0.09, 0.08, 0.9)}
const STAMP_WORD := {"in": "BOOKED", "out": "DECLINED"}

const FIGURE_H := 42
const FIGURES_MAX := 4
const LEAF := Vector2(25, 27)
const LEAVES_MAX := 4
const BED := Vector2(13, 9)
const BEDS_ROW := 6
const BEDS_MAX := 12
const WANT_H := 30
const LAMP := Vector2(15, 11)
## The stamp comes down in this long and rests this long before the next letter.
const PRESS_SEC := 0.09
const DRY_SEC := 0.85

static var _small: Dictionary = {}

var _b: Dictionary = {}
var _stamp := ""
var _stamp_t := -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	set_process(false)


## `b`: name, kind, figure (path), group (its picture is the whole party), party, nights,
## day, arrives ("11:45"), by_bus, free, wants [[path, has it, name]], lamps [now, then],
## lamp_colors [5], lamp_word, same [now, then], pay (a night), tempting, answered ("", "in").
func show_booking(b: Dictionary) -> void:
	_b = b
	_stamp = str(b.get("answered", ""))
	_stamp_t = -1.0
	set_process(false)
	queue_redraw()


func press_stamp(kind: String) -> void:
	_stamp = kind
	_stamp_t = 0.0
	set_process(true)
	queue_redraw()


## A stamp is coming down or drying.
func busy() -> bool:
	return _stamp_t >= 0.0


func _process(delta: float) -> void:
	var before := _stamp_t
	_stamp_t += delta
	if before < PRESS_SEC + 0.12:
		queue_redraw()
	if _stamp_t >= DRY_SEC:
		_stamp_t = -1.0
		set_process(false)
		queue_redraw()
		stamped.emit(_stamp)


func _get_tooltip(at: Vector2) -> String:
	var wants: Array = _b.get("wants", [])
	for i in wants.size():
		if _want_rect(i).has_point(at):
			return tr(str(wants[i][2]))
	return ""


# ── drawing ──────────────────────────────────────────────────────────────────

func _text(at: Vector2, s: String, col := INK, bold := false, k := 1, w := -1.0) -> float:
	var font := T.FONT_BOLD if bold else T.FONT
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, w, T.FONT_SIZE * k, col)
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE * k).x


func _text_r(right: float, y: float, s: String, col := INK, bold := false, k := 1) -> float:
	var font := T.FONT_BOLD if bold else T.FONT
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE * k).x
	draw_string(font, Vector2(right - w, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE * k, col)
	return w


func _rule(y: float) -> void:
	var x := 6.0
	while x < size.x - 6.0:
		draw_rect(Rect2(x, y, 3, 1), RULE)
		x += 5.0


func _draw() -> void:
	draw_style_box(T.box("field", PAPER, Vector4.ZERO), Rect2(Vector2.ZERO, size))
	if _b.is_empty():
		return
	var jolt := 1.0 if _stamp_t >= PRESS_SEC and _stamp_t < PRESS_SEC + 0.05 else 0.0
	draw_set_transform(Vector2(0, jolt))
	_draw_who()
	_rule(58)
	_draw_stay()
	_rule(94)
	for i in (_b.get("wants", []) as Array).size():
		_draw_want(i)
	_rule(134)
	_draw_risk()
	_rule(166)
	_draw_money()
	if _stamp != "":
		_draw_stamp()
	draw_set_transform(Vector2.ZERO)


func _draw_who() -> void:
	var tex := small(str(_b.get("figure", "")), FIGURE_H)
	var party := int(_b.get("party", 1))
	var x := 8.0
	if tex != null:
		var each := party <= FIGURES_MAX and not bool(_b.get("group", false))
		for i in (party if each else 1):
			draw_texture(tex, Vector2(x, 8 + FIGURE_H - tex.get_height()))
			x += tex.get_width() - (4.0 if each and i < party - 1 else 0.0)
		if not each:
			x += 3.0 + _text(Vector2(x + 3, 46), "x%d" % party, INK, true)
	x = maxf(x + 8.0, 52.0)
	var room := size.x - x - 8.0
	_text(Vector2(x, 19), str(_b.get("name", "")), INK, true, 1, room)
	_text(Vector2(x, 33), tr(str(_b.get("kind", ""))), FAINT, false, 1, room)
	var bus := bool(_b.get("by_bus", false))
	_hour_icon(Vector2(x, 39), bus)
	_text(Vector2(x + (22 if bus else 15), 48), str(_b.get("arrives", "")), INK, true)


## The 380 for the ones who come on it, else a clock.
func _hour_icon(at: Vector2, bus: bool) -> void:
	if bus:
		draw_rect(Rect2(at, Vector2(17, 8)), NO)
		for i in 4:
			draw_rect(Rect2(at + Vector2(1 + i * 4, 1), Vector2(3, 3)), Color8(214, 232, 240))
		for x in [3, 11]:
			draw_rect(Rect2(at + Vector2(x, 7), Vector2(3, 3)), INK)
		return
	draw_rect(Rect2(at + Vector2(2, 0), Vector2(7, 11)), INK)
	draw_rect(Rect2(at + Vector2(0, 2), Vector2(11, 7)), INK)
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(9, 9)), INK)
	draw_rect(Rect2(at + Vector2(2, 2), Vector2(7, 7)), T.WHITE)
	draw_rect(Rect2(at + Vector2(5, 2), Vector2(1, 4)), PRINT)
	draw_rect(Rect2(at + Vector2(5, 5), Vector2(3, 1)), PRINT)


func _draw_stay() -> void:
	# The nights, a leaf of the calendar each; a long stay ends with how many more.
	var nights := int(_b.get("nights", 1))
	var shown := nights if nights <= LEAVES_MAX else LEAVES_MAX - 1
	var x := 8.0
	for i in shown:
		var r := Rect2(Vector2(x, 63), LEAF)
		var day := int(_b.get("day", 1)) + i
		draw_rect(r, T.WHITE)
		draw_rect(Rect2(r.position, Vector2(LEAF.x, 11)), PRINT)
		draw_rect(r, INK, false, 1.0)
		var wd: String = SEASON.weekday_short(day)
		var w := T.FONT.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x
		_text(Vector2(x + floorf((LEAF.x - w) * 0.5), 72), wd, T.WHITE)
		var num := str(int((SEASON.date_of(day) as Dictionary)["d"]))
		w = T.FONT_BOLD.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x
		_text(Vector2(x + floorf((LEAF.x - w) * 0.5) + 1, 86), num, INK, true)
		x += LEAF.x + 3
	if nights > shown:
		_text(Vector2(x + 2, 80), "+%d" % (nights - shown), INK, true)
	# The beds: theirs filled, the rest of the free ones empty; what is missing, red.
	var party := int(_b.get("party", 1))
	var free := int(_b.get("free", 0))
	var answered := str(_b.get("answered", "")) != ""
	var right := size.x - 8.0
	if answered:
		free = party
	var all := maxi(party, free)
	if all > BEDS_MAX:
		_bed(Vector2(right - BED.x, 72), YES if party <= free else NO, true)
		_text_r(right - BED.x - 5, 81, "%d / %d" % [party, free], INK if party <= free else NO, true)
		return
	var rows := ceili(float(all) / BEDS_ROW)
	var cols := mini(all, BEDS_ROW)
	var at := Vector2(right - cols * (BED.x + 2) + 2, 77 - floorf(rows * (BED.y + 3) * 0.5) + 1)
	for i in all:
		var p := at + Vector2((i % BEDS_ROW) * (BED.x + 2), (i / BEDS_ROW) * (BED.y + 3))
		_bed(p, NO if i < party and i >= free else (YES if i < party else FAINT), i < party)


func _bed(at: Vector2, col: Color, taken: bool) -> void:
	draw_rect(Rect2(at, Vector2(2, BED.y)), col)
	draw_rect(Rect2(at + Vector2(BED.x - 2, 3), Vector2(2, BED.y - 3)), col)
	draw_rect(Rect2(at + Vector2(2, 5), Vector2(BED.x - 4, 2)), col)
	if taken:
		draw_rect(Rect2(at + Vector2(2, 2), Vector2(3, 3)), col)
		draw_rect(Rect2(at + Vector2(5, 3), Vector2(BED.x - 7, 2)), col)


func _want_rect(i: int) -> Rect2:
	var n := maxi(1, (_b.get("wants", []) as Array).size())
	var w := floorf((size.x - 16.0) / maxi(n, 4))
	return Rect2(8 + i * w, 98, w, 34)


func _draw_want(i: int) -> void:
	var want: Array = _b["wants"][i]
	var r := _want_rect(i)
	var tex := small(str(want[0]), WANT_H, int(r.size.x) - 8)
	if tex == null:
		return
	var has := bool(want[1])
	draw_texture(tex, r.position + Vector2(0, floorf((r.size.y - tex.get_height()) * 0.5)), Color.WHITE if has else Color(1, 1, 1, 0.62))
	_mark(r.position + Vector2(tex.get_width() - 5, r.size.y - 12), has)


## A tick or a cross, two pixels thick on a white edge.
func _mark(at: Vector2, yes: bool) -> void:
	var pts := [[0, 5], [1, 6], [2, 7], [3, 8], [4, 7], [5, 6], [6, 5], [7, 4], [8, 3], [9, 2]] if yes else [
		[0, 0], [1, 1], [2, 2], [3, 3], [4, 4], [5, 5], [6, 6], [7, 7], [7, 0], [6, 1], [5, 2], [2, 5], [1, 6], [0, 7], [4, 3], [3, 4]]
	for p in pts:
		draw_rect(Rect2(at + Vector2(p[0] - 1, p[1] - 1), Vector2(4, 4)), PAPER)
	for p in pts:
		draw_rect(Rect2(at + Vector2(p[0], p[1]), Vector2(2, 2)), YES if yes else NO)


func _draw_risk() -> void:
	_text(Vector2(8, 146), tr("NIGHT RISK"), PRINT, true)
	var lamps: Array = _b.get("lamps", [0, 0])
	var cols: Array = _b.get("lamp_colors", [])
	var plate := Rect2(8, 149, 4 * (LAMP.x + 3) + 3, LAMP.y + 4)
	draw_rect(plate, Color8(22, 20, 18))
	for i in 4:
		var r := Rect2(plate.position + Vector2(3 + i * (LAMP.x + 3), 2), LAMP)
		var col: Color = cols[i + 1] if cols.size() > i + 1 else NO
		if i < int(lamps[0]) and i < int(lamps[1]):
			draw_rect(r, col)
		elif i < int(lamps[1]):
			# What this party adds.
			draw_rect(r, col)
			draw_rect(r.grow(1), T.WHITE, false, 1.0)
			draw_rect(Rect2(r.position + Vector2(6, 2), Vector2(3, 7)), INK)
			draw_rect(Rect2(r.position + Vector2(4, 4), Vector2(7, 3)), INK)
		else:
			draw_rect(r, Color8(44, 41, 38))
	var x := plate.end.x + 8.0
	_text(Vector2(x, 160), tr(str(_b.get("lamp_word", "")), "risk"), INK, true)
	var same: Array = _b.get("same", [0, 1])
	var tex := small(str(_b.get("figure", "")), 22)
	var w := _text_r(size.x - 8, 160, "%d > %d" % [int(same[0]), int(same[1])] if int(same[0]) != int(same[1]) else str(int(same[1])), INK, true)
	if tex != null:
		draw_texture(tex, Vector2(size.x - 14 - w - tex.get_width(), 141))


func _draw_money() -> void:
	var party := maxi(1, int(_b.get("party", 1)))
	var nights := maxi(1, int(_b.get("nights", 1)))
	var pay := int(_b.get("pay", 0))
	var gold := bool(_b.get("tempting", false))
	var y := size.y - 10.0 if size.y < 206.0 else 194.0
	_text_r(size.x - 8, y, LANG.f("$%d", pay * nights), GOLD if gold else INK, true, 2)
	_text(Vector2(8, y - 11), LANG.f("$%d", int(round(float(pay) / party))), GOLD if gold else FAINT, true)
	_text(Vector2(8, y + 1), tr("a night a guest"), FAINT)


func _draw_stamp() -> void:
	var k := 1.0
	if _stamp_t >= 0.0 and _stamp_t < PRESS_SEC:
		k = lerpf(1.7, 1.0, _stamp_t / PRESS_SEC)
	var col: Color = STAMP_INK[_stamp]
	var word := tr(str(STAMP_WORD[_stamp]))
	var px := 30
	var w := F_STAMP.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 20.0
	var h := 44.0
	draw_set_transform(Vector2(floorf(size.x * 0.5), 112), -0.14, Vector2.ONE * k)
	draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(PAPER, 0.55))
	draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), col, false, 3.0)
	draw_string(F_STAMP, Vector2(-w * 0.5 + 10, 14), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	# Where the rubber did not take.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(_b.get("name", "")))
	for i in 34:
		draw_rect(Rect2(Vector2(rng.randf_range(-w * 0.5, w * 0.5), rng.randf_range(-h * 0.5, h * 0.5)).floor(), Vector2(2, 1)), Color(PAPER, 0.85))


## A picture made small once and well: cut to what is drawn in it, `h` high (or `w_max` wide).
static func small(path: String, h: int, w_max := 0) -> Texture2D:
	var key := "%s|%d|%d" % [path, h, w_max]
	if _small.has(key):
		return _small[key]
	var out: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		var img: Image = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var used := img.get_used_rect()
		if used.has_area():
			img = img.get_region(used)
		var k := float(h) / img.get_height()
		if w_max > 0:
			k = minf(k, float(w_max) / img.get_width())
		img.clear_mipmaps()
		img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS if k < 1.0 else Image.INTERPOLATE_NEAREST)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c, 1.0) if c.a > 0.45 else Color(0, 0, 0, 0))
		out = ImageTexture.create_from_image(img)
	_small[key] = out
	return out
