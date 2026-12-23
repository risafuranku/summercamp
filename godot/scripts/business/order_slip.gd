extends RefCounted

## An order on a slip of the pad, the same in every place (the corn stand, the pub, the
## bistro, the Jednota, the alley): small on the rail over the view (ticket_rail.gd), big at
## the rail's end when it is the one being made (station_hud.gd). The paper is a picture cut
## into nine (assets/textury/ui/slip.png, made by tools/artgen/order_slip.py), so a slip of
## any size has the same edge and the same grain, a pixel of it a pixel of the frame.
## A station says what is on it (station3d: ticket_items, checklist) and may draw a slip of
## its own out of these pieces (the pub's tabs, the deli's weights, the till's receipt):
## paper, head, patience, picture, checks.

const RETRO_UI := preload("res://scripts/ui/retro_ui.gd")
const FACES := preload("res://scripts/business/guest_face.gd")
const PAPER := preload("res://assets/textury/ui/slip.png")

const INK := Color8(52, 37, 30)
const PALE := Color8(158, 143, 122)
const PRINT := Color8(140, 44, 26)
const GREEN := Color8(38, 118, 46)
const RED := Color8(186, 34, 20)
## The patience's colours on paper: fine, getting late, at the last moment.
const BANDS := [Color8(88, 152, 62), Color8(224, 142, 24), Color8(206, 42, 24)]
## Where the pictures of a big slip start: under the face and the name.
const CHECK_TOP := 34.0
const CHECK_CELL := 19.0
const CHECK_GAP := 2.0
const PIC := 18.0

static var _box: StyleBoxTexture


# ── the pieces ───────────────────────────────────────────────────────────────

## A slip of paper over `r`, its shade a pixel out on what is behind it.
static func paper(c: Control, r: Rect2, tint := Color.WHITE, shade := true) -> void:
	if _box == null:
		_box = StyleBoxTexture.new()
		_box.texture = PAPER
		_box.set_texture_margin_all(5.0)
		_box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	if shade:
		c.draw_rect(Rect2(r.position + Vector2(1, 2), r.size - Vector2(0, 3)), Color(0.04, 0.02, 0.02, 0.42))
	_box.modulate_color = tint
	c.draw_style_box(_box, r)


## The paper's tint for a wait: it reddens at the last moment.
static func mood_tint(left: float) -> Color:
	return Color(1.0, 0.82, 0.76) if left < 0.2 else Color.WHITE


## Whose slip it is, for their face: the guests of one party differ by their number.
static func who(t: Dictionary) -> String:
	var member := int(t.get("member", 0))
	var full := str(t.get("name", ""))
	return full if member == 0 else full + "#%d" % member


## What is left of their patience: a line drawn along the paper, blinking at the end.
static func patience(c: Control, r: Rect2, left: float, band: int, time: float) -> void:
	c.draw_rect(r, Color(INK, 0.2))
	if band < 2 or int(time * 4.0) % 2 == 0:
		var w := maxf(1.0, roundf(r.size.x * clampf(left, 0.0, 1.0)))
		c.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), BANDS[clampi(band, 0, 2)])


## The slip's printed number, its right end at `right` (ticket_rail.gd `mark`).
static func number(c: Control, code: String, right: Vector2, col := PRINT) -> void:
	if code == "":
		return
	var f: Font = RETRO_UI.FONT_TEXT
	var w := f.get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	c.draw_string(f, Vector2(right.x - w, right.y), code, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


## A thing in `box`: its picture (`icon`, `tint`), struck through when it is not wanted
## (`neg`), its number in the corner (`n`: the salt, the dumplings, the shoe sizes).
static func picture(c: Control, item: Dictionary, box: Rect2) -> void:
	var ic: Texture2D = item.get("icon", null)
	if ic != null:
		var sc := minf(1.0, box.size.y / maxf(ic.get_width(), ic.get_height()))
		var isz := (ic.get_size() * sc).floor()
		c.draw_texture_rect(ic, Rect2(box.position + ((box.size - isz) * 0.5).floor(), isz), false, item.get("tint", Color.WHITE))
	if bool(item.get("neg", false)):
		_strike(c, box)
	_count(c, str(item.get("n", "")), box.end + Vector2(3, 1))


## A number written at the lower right corner `at`, on a scrap of clean paper.
static func _count(c: Control, n: String, at: Vector2, col := INK) -> void:
	if n == "":
		return
	var f: Font = RETRO_UI.FONT_LABEL if n.length() < 3 else RETRO_UI.FONT_TEXT
	var w := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var p := (at - Vector2(w, 0)).floor()
	for off in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1)]:
		c.draw_string(f, p + off, n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color8(246, 237, 216))
	c.draw_string(f, p, n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


static func _strike(c: Control, box: Rect2) -> void:
	for k in int(box.size.x) - 3:
		c.draw_rect(Rect2((box.position + Vector2(1.0 + k, box.size.y - 3.0 - k * (box.size.y - 4.0) / box.size.x)).floor(), Vector2(2, 1)), RED)


## A pen's tick, its lower left at `at`.
static func tick(c: Control, at: Vector2, col := GREEN) -> void:
	for p in [Vector2(0, -3), Vector2(1, -2), Vector2(2, -1), Vector2(3, -2), Vector2(4, -3), Vector2(5, -4), Vector2(6, -5), Vector2(7, -6)]:
		c.draw_rect(Rect2(at + p, Vector2(2, 2)), col)


static func cross(c: Control, box: Rect2) -> void:
	var n := int(minf(box.size.x, box.size.y)) - 6
	for k in n:
		c.draw_rect(Rect2(box.position + Vector2(3 + k, 3 + k), Vector2(2, 1)), RED)
		c.draw_rect(Rect2(box.position + Vector2(2 + n - k, 3 + k), Vector2(2, 1)), RED)


# ── the slip on the rail ─────────────────────────────────────────────────────

## Ticket `t` small, over the whole of `c`: the face with their mood, the slip's number, what
## they want, their patience along the foot.
static func small(c: Control, t: Dictionary, size: Vector2, code: String, items: Array, time: float) -> void:
	if t.is_empty():
		return
	var left := clampf(float(t.get("left", 1.0)), 0.0, 1.0)
	head_small(c, t, size, code, left, time)
	if items.size() == 1:
		picture(c, items[0], Rect2(Vector2(floorf((size.x - PIC) * 0.5), 14.0), Vector2(PIC, PIC)))
	else:
		for i in mini(items.size(), 2):
			picture(c, items[i], Rect2(Vector2(2.0 + i * 14.0, 16.0), Vector2(14, 14)))
	patience(c, Rect2(4, size.y - 5, size.x - 8, 2), left, int(t.get("band", 0)), time)


## The paper, the face and the number of a small slip (a station's own goes on from here).
static func head_small(c: Control, t: Dictionary, size: Vector2, code: String, left: float, time: float, tint := Color.WHITE) -> void:
	paper(c, Rect2(Vector2.ZERO, size - Vector2(1, 0)), mood_tint(left) * tint)
	if bool(t.get("hot", false)):
		c.draw_rect(Rect2(1.5, 1.5, size.x - 4, size.y - 5), RETRO_UI.C_AMBER, false, 1.0)
	FACES.draw(c, Vector2(3, 4), 1, left, who(t), time)
	number(c, code, Vector2(size.x - 4, 12))


# ── the slip being made ──────────────────────────────────────────────────────

## Ticket `t` big over `r`: the head, a line of perforation, what is wanted with a tick by
## what is done and a cross over what went wrong (`lines`: station3d.checklist).
static func big(c: Control, r: Rect2, t: Dictionary, code: String, lines: Array, time: float) -> void:
	head(c, r, t, code, time)
	if pictured(lines):
		checks(c, Rect2(r.position.x + 4, r.position.y + CHECK_TOP, r.size.x - 8, r.size.y - CHECK_TOP - 3), lines)
	else:
		words(c, Rect2(r.position.x + 7, r.position.y + CHECK_TOP, r.size.x - 12, r.size.y - CHECK_TOP - 4), lines)


## The top of a big slip: the paper, the face, the name, the number, their patience, and the
## perforation under them.
static func head(c: Control, r: Rect2, t: Dictionary, code: String, time: float) -> void:
	var left := clampf(float(t.get("left", 1.0)), 0.0, 1.0)
	paper(c, r, mood_tint(left))
	FACES.draw(c, r.position + Vector2(6, 9), 2, left, who(t), time)
	number(c, code, r.position + Vector2(r.size.x - 6, 15))
	var room := r.size.x - 29.0 - (22.0 if code != "" else 6.0)
	var nm := str(t.get("name", "")).get_slice(" ", 0).to_upper()
	var f: Font = RETRO_UI.FONT_LABEL
	if f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > room:
		f = RETRO_UI.FONT_TEXT
	c.draw_string(f, r.position + Vector2(29, 16), nm, HORIZONTAL_ALIGNMENT_LEFT, room, 8, INK)
	patience(c, Rect2(r.position.x + 29, r.position.y + 21, r.size.x - 36, 3), left, int(t.get("band", 0)), time)
	perforation(c, r.position + Vector2(4, 31), r.size.x - 8)


static func perforation(c: Control, at: Vector2, width: float) -> void:
	for i in int(width / 4.0):
		c.draw_rect(Rect2(at + Vector2(1 + i * 4, 0), Vector2(2, 1)), Color(INK, 0.32))


## Whether every line of a checklist has its picture.
static func pictured(lines: Array) -> bool:
	return not lines.is_empty() and lines.all(func(l) -> bool: return l.get("icon", null) is Texture2D)


static func _per_row(width: float) -> int:
	return maxi(1, int((width + CHECK_GAP) / (CHECK_CELL + CHECK_GAP)))


## How tall a big slip `width` wide wants to be for these lines; `full` with lines of words.
static func height(lines: Array, width: float, full: float) -> float:
	if not pictured(lines):
		return full
	var rows := ceilf(float(lines.size()) / float(_per_row(width - 8.0)))
	return minf(full, CHECK_TOP + rows * (CHECK_CELL + CHECK_GAP) + 5.0)


## What is wanted as pictures: done, it pales under its tick; wrong, a red cross over it; a
## count in its corner (`n`); a thing that must not be (`neg`: nothing spilt) struck through,
## a cross over it when it happened.
static func checks(c: Control, area: Rect2, lines: Array) -> void:
	var per_row := _per_row(area.size.x)
	var row_w := per_row * CHECK_CELL + (per_row - 1) * CHECK_GAP
	for i in lines.size():
		var line: Dictionary = lines[i]
		var at := area.position + Vector2(floorf((area.size.x - row_w) * 0.5) + (i % per_row) * (CHECK_CELL + CHECK_GAP), (i / per_row) * (CHECK_CELL + CHECK_GAP))
		if at.y + CHECK_CELL > area.end.y + 2.0:
			break
		var cell := Rect2(at, Vector2(CHECK_CELL, CHECK_CELL))
		var st := str(line.get("state", "todo"))
		var ic: Texture2D = line["icon"]
		var sc := minf(1.0, (CHECK_CELL - 2.0) / maxf(ic.get_width(), ic.get_height()))
		var isz := (ic.get_size() * sc).floor()
		var tint: Color = line.get("tint", Color.WHITE)
		if st == "done":
			tint.a *= 0.42
		c.draw_texture_rect(ic, Rect2(at + ((cell.size - isz) * 0.5).floor(), isz), false, tint)
		if bool(line.get("neg", false)):
			_strike(c, cell.grow(-1.0))
		if st == "bad":
			cross(c, cell)
		elif st == "done":
			tick(c, at + Vector2(CHECK_CELL - 10, CHECK_CELL - 3))
		if st != "done":
			_count(c, str(line.get("n", "")), cell.end, RED if st == "bad" else INK)


## A checklist without pictures: a line each, its box ticked or crossed.
static func words(c: Control, area: Rect2, lines: Array) -> void:
	var f: Font = RETRO_UI.FONT_TEXT
	var y := area.position.y + 9
	for line in lines:
		if y > area.end.y:
			break
		var st := str(line.get("state", "todo"))
		var col: Color = GREEN if st == "done" else (RED if st == "bad" else INK)
		c.draw_rect(Rect2(area.position.x + 0.5, y - 6.5, 6, 6), Color(INK, 0.6), false, 1.0)
		if st == "done":
			tick(c, Vector2(area.position.x + 1, y - 1))
		elif st == "bad":
			cross(c, Rect2(area.position.x - 2, y - 9, 12, 12))
		c.draw_string(f, Vector2(area.position.x + 11, y), TranslationServer.translate(str(line.get("text", ""))).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, area.size.x - 11, 8, col)
		y += 12
