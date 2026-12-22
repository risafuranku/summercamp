extends "res://scripts/pda/apps/pda_app.gd"

## A page of rows, the same for the jobs and for the messages: a mark, what it is, one number at
## the right (how far, how soon, when), a quieter line under it, what is left of its time. A row
## not seen before has its mark on a dark square until the app is left; the one the compass
## points to is dark whole. Full pages, never half a row: the wheel or the arrows turn them.
##
## The app says what the rows are (`rows`), what a tap on one does (`choose`) and what to write
## with none (`empty`). A row: {id, icon, title, note, right, left, unread, goes, on, tall}, or
## {head, n} for a group's name.

const TEXT_X := 17
const HEAD_H := 11
const PAGER_H := 13
const GAUGE := Vector2(22, 5)

var _page := 0
var _count := 1
var _seek := ""
## Seen for the first time since the app came up.
var _fresh := {}


func rows() -> Array:
	return []


func choose(_id: String) -> void:
	pass


func seen(_row: Dictionary) -> void:
	pass


func empty() -> String:
	return ""


func opened() -> void:
	_page = 0
	_seek = ""


func closed() -> void:
	_fresh.clear()


## Turn to the page with this row on the next drawing.
func seek(id: String) -> void:
	_seek = id


func draw(r: Rect2) -> void:
	var all := rows()
	if all.is_empty():
		_count = 1
		_page = 0
		os.text_c(Rect2(r.position.x, r.position.y + 24, r.size.x, 10), empty(), os.dim())
		return
	var pages := _lay(all, r, r.size.y - 2)
	if pages.size() > 1:
		pages = _lay(all, r, r.size.y - 2 - PAGER_H)
	_count = pages.size()
	if _seek != "":
		for i in pages.size():
			if (pages[i] as Array).any(func(b): return str(b.row.get("id", "")) == _seek):
				_page = i
				break
		_seek = ""
	_page = clampi(_page, 0, _count - 1)
	var y := r.position.y + 2
	for block in pages[_page]:
		_draw_block(block, y, r)
		y += float(block.h)
	if _count > 1:
		os.pager(Rect2(r.position.x, r.end.y - PAGER_H + 1, r.size.x, 11), _page, _count)


## The rows measured and dealt out to pages of `room`; a group's name stays with its first row.
func _lay(all: Array, r: Rect2, room: float) -> Array:
	var pages: Array = [[]]
	var left := room
	for i in all.size():
		var block := _measure(all[i], r)
		var need: float = block.h
		if block.row.has("head") and i + 1 < all.size():
			need += float(_measure(all[i + 1], r).h)
		if need > left and not (pages[-1] as Array).is_empty():
			pages.append([])
			left = room
		(pages[-1] as Array).append(block)
		left -= float(block.h)
	return pages


func _measure(row: Dictionary, r: Rect2) -> Dictionary:
	if row.has("head"):
		return {"row": row, "h": HEAD_H, "title": [], "note": []}
	var wide := r.size.x - TEXT_X - 4
	var right := str(row.get("right", ""))
	var first: float = wide - (os.text_w(right) + 4 if right != "" else 0.0)
	var title: Array = os.lines(str(row.title), wide, int(row.get("tall", 2)), first)
	var note: Array = []
	# A short word goes on the same line: a full camp has a dozen beds to make.
	if title.size() == 1 and str(row.get("note", "")) != "" and float(row.get("left", -1.0)) < 0.0:
		var from: float = os.text_w(str(title[0])) + 6
		if from + os.text_w(str(row.note)) <= first:
			return {"row": row, "h": 14.0, "title": title, "note": [], "beside": from}
	if str(row.get("note", "")) != "":
		var beside: float = wide - (GAUGE.x + 4 if float(row.get("left", -1.0)) >= 0.0 else 0.0)
		note = os.lines(str(row.note), beside, 2)
	var text_h := 9.0 * (title.size() + maxi(note.size(), 1 if float(row.get("left", -1.0)) >= 0.0 else 0))
	return {"row": row, "h": maxf(14.0, text_h + 5.0), "title": title, "note": note}


func _draw_block(block: Dictionary, y: float, r: Rect2) -> void:
	var row: Dictionary = block.row
	var x := r.position.x
	if row.has("head"):
		os.text(x + 3, y + 1, os.clip(str(row.head), r.size.x - 20), os.dim())
		os.text_r(r.end.x - 4, y + 1, str(row.get("n", "")), os.dim())
		os.hline(x + 2, r.end.x - 2, y + 9, os.mid())
		return
	var id := str(row.id)
	var box := Rect2(x + 1, y, r.size.x - 2, float(block.h) - 1)
	var on := bool(row.get("on", false))
	var ink: Color = os.glass() if on else os.ink()
	var dim: Color = os.glass() if on else os.dim()
	if bool(row.get("unread", false)):
		_fresh[id] = true
		seen(row)
	if on:
		os.fill(box)
	elif bool(row.get("goes", false)) and os._hover == "show:" + id:
		os.frame(box)
	if bool(row.get("goes", false)):
		os.hit("show:" + id, box)
	if _fresh.has(id) and not on:
		os.fill(Rect2(x + 2, y + 1, 13, 13))
		os.glyph(str(row.icon), Vector2(x + 3, y + 2), os.glass())
	else:
		os.glyph(str(row.icon), Vector2(x + 3, y + 2), ink)
	os.text_r(r.end.x - 4, y + 2, str(row.get("right", "")), dim)
	var line_y := y + 2
	for line in block.title:
		os.text(x + TEXT_X, line_y, str(line), ink)
		line_y += 9
	if block.has("beside"):
		os.text(x + TEXT_X + float(block.beside), y + 2, str(row.note), dim)
	var left := float(row.get("left", -1.0))
	if left >= 0.0:
		var g := Rect2(Vector2(r.end.x - 4 - GAUGE.x, line_y + 2), GAUGE)
		os.frame(g, dim)
		os.fill(Rect2(g.position + Vector2.ONE, Vector2(roundf((g.size.x - 2) * clampf(left, 0.0, 1.0)), g.size.y - 2)), ink)
	for line in block.note:
		os.text(x + TEXT_X, line_y, str(line), dim)
		line_y += 9


func wheel(direction: int, _at: Vector2) -> void:
	_page = clampi(_page + direction, 0, _count - 1)


func press(id: String) -> void:
	if id == "prev" or id == "next":
		wheel(1 if id == "next" else -1, Vector2.ZERO)
	elif id.begins_with("show:"):
		choose(id.substr(5))
