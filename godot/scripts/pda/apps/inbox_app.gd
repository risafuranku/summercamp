extends "res://scripts/pda/apps/pda_app.gd"

## Two views of the same shift. The live board shrinks when work is done.
## Radio messages keep their timestamp and a link only while the job exists.
const KEEP := 40
var messages: Array = []
var _serial := 0
var _page := 0
var _history := false
var _count := 1
var _seek_unread := false
var _seek_id := ""


func add(text: String, kind: int, group: String, at: String, link := "") -> void:
	_serial += 1
	var m := {"text": text, "kind": kind, "group": group, "at": at, "read": false, "link": link, "id": "log%d" % _serial}
	if group != "" and not messages.is_empty() and messages[0].group == group and messages[0].link == link and not messages[0].read:
		messages.pop_front()
	messages.push_front(m)
	if messages.size() > KEEP:
		messages.pop_back()


func unread() -> int:
	var n := 0
	for m in os.guide.live.values():
		if not m.read:
			n += 1
	for m in messages:
		# Only an unread live row already counts this message. A new
		# call can arrive after the warden has seen the row on the map.
		if not m.read and os.guide.live_entry(m.link).get("read", true):
			n += 1
	return n


## Back from the map: find this call even if another warden has cleared
## other rows and the page numbers have changed in the meantime.
func show_call(id: String) -> void:
	os.open_app("inbox")
	if id.begins_with("log") and messages.any(func(m): return m.id == id):
		_history = true
		_seek_unread = false
		_seek_id = id
	elif id != "" and os.guide.live.has(id):
		_history = false
		_seek_unread = false
		_seek_id = id


func opened() -> void:
	_seek_id = ""
	_seek_unread = true
	_page = 0
	_history = os.guide.live.is_empty()
	if not _history:
		for m in os.guide.live.values():
			if not m.read:
				return
		_history = messages.any(func(m): return not m.read)


func _tab(box: Rect2, label: String, chosen: bool, key: String, items: Array) -> void:
	var n := items.filter(func(m): return not m.read).size()
	if n > 0:
		label += " %d" % n
	if chosen:
		os.fill(box)
		os.text_c(box, os.clip(label, box.size.x - 3), os.glass())
	else:
		os.button(box, os.clip(label, box.size.x - 3), key)


func draw(r: Rect2) -> void:
	var live: Array = os.guide.live.values()
	var half := floorf(r.size.x * 0.5)
	_tab(Rect2(1, r.position.y + 2, half - 2, 13), os.tr("Active"), not _history, "live", live)
	_tab(Rect2(half, r.position.y + 2, half - 1, 13), os.tr("Journal"), _history, "log", messages)
	var pages: Array = [[]]
	var budget := r.size.y - 36.0
	var left := budget
	for item in (messages if _history else live):
		var entry: Dictionary = os.guide.resolve(item.link) if _history else item
		var label := ">" if not entry.is_empty() and entry.pos.is_finite() else ""
		var tracked: bool = entry.get("id", "") != "" and entry.get("id") == os.guide.target.get("id", "")
		if label != "" and (tracked or (_history and item.id == os.guide.target.get("message", ""))):
			label = os.tr("Tracked")
		var title: String = item.text if _history else item.title
		var lines: Array = os.wrap(title, r.size.x - 10)
		var note: Array = [] if _history or item.detail == "" else os.wrap(str(item.detail), r.size.x - 10)
		var h := 16 + 9 * (lines.size() + note.size())
		if h > left and not pages[-1].is_empty():
			pages.append([])
			left = budget
		if item.id == _seek_id or (_seek_unread and not item.read):
			_page = pages.size() - 1
			_seek_unread = false
		pages[-1].append([item, lines, note, h, label])
		left -= h
	_seek_id = ""
	_seek_unread = false
	_count = pages.size()
	_page = clampi(_page, 0, _count - 1)
	var y := r.position.y + 18
	if pages[_page].is_empty():
		os.text_c(Rect2(0, y + 22, r.size.x, 10), os.tr("No messages." if _history else "All clear."), os.mid())
	for data in pages[_page]:
		var item: Dictionary = data[0]
		var box := Rect2(1, y, r.size.x - 2, data[3] - 1)
		var shown := str(data[4])
		var selected := shown != "" and shown != ">"
		var id := "show:" + str(item.id)
		var hovered: bool = shown != "" and os._hover == id
		if shown != "":
			os.hit(id, box)
		if hovered or selected:
			os.frame(box)
		var mark := Rect2(4, y + 3, 4, 4)
		if item.read:
			os.frame(mark, os.mid())
		else:
			os.fill(mark)
		os.text(11, y + 1, str(item.at), os.mid())
		if item.get("kind", 0) == 2:
			os.text(36, y + 1, "!")
		if shown != "":
			var action: String = shown if selected else os.tr("Map") + " >"
			var right := r.end.x - 4
			if not _history:
				var eye: Vector3 = os.main._player.global_position
				var distance: Vector3 = item.pos - eye
				var metres := "%d m" % roundi(Vector2(distance.x, distance.z).length())
				if 35 + os.text_w(metres) + 3 + os.text_w(action) <= right:
					os.text_r(right - os.text_w(action) - 3, y + 1, metres, os.mid())
			os.text_r(right, y + 1, action)
		var line_y := y + 10
		for line in data[1]:
			os.text(4, line_y, line)
			line_y += 9
		for line in data[2]:
			os.text(4, line_y, line, os.mid())
			line_y += 9
		y += float(data[3])
		os.hline(3, r.end.x - 3, y - 3, os.mid())
		if item.get("left", -1.0) >= 0.0:
			os.fill(Rect2(3, y - 4, roundf((r.size.x - 6) * item.left), 2))
		if _history:
			item.read = true
			var live_item: Dictionary = os.guide.live_entry(item.link)
			if not live_item.is_empty():
				live_item.read = true
		else:
			mark_read(item)
	y = r.end.y - 15
	os.button(Rect2(1, y, 22, 14), "<", "prev", _page > 0)
	os.button(Rect2(r.end.x - 23, y, 22, 14), ">", "next", _page < _count - 1)
	os.text_c(Rect2(24, y, r.size.x - 48, 14), "%d / %d" % [_page + 1, _count], os.mid())


## Both the map and the active board acknowledge this caller. The
## journal itself only marks the messages that fit on its current page.
func mark_read(entry: Dictionary) -> void:
	entry.read = true
	if entry.get("id", "") == "":
		return
	for m in messages:
		if not m.read and os.guide.live_entry(m.link).get("id", "") == entry.id:
			m.read = true


func wheel(direction: int, _at: Vector2) -> void:
	_page = clampi(_page + direction, 0, _count - 1)


func press(id: String) -> void:
	if id in ["log", "live"]:
		_seek_id = ""
		_history = id == "log"
		_seek_unread = true
		_page = 0
	elif id in ["prev", "next"]:
		wheel(1 if id == "next" else -1, Vector2.ZERO)
	elif id.begins_with("show:"):
		var key := id.substr(5)
		if _history:
			for item in messages:
				if item.id == key:
					key = item.link
					break
		var entry: Dictionary = os.guide.resolve(key)
		if not entry.is_empty() and entry.pos.is_finite():
			os.guide.pin(entry, id.substr(5) if _history else "")
			os.open_app("map")
