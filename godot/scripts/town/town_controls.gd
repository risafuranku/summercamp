extends Control

## Local interaction hints. Shortcuts issue exactly the same intents as a
## click in the room. Keep all walking, locks, purchases and co-op in the room.
const UI = preload("res://scripts/ui/retro_ui.gd")
const PLAN = preload("res://scripts/town/motel_plan.gd")
const LANG = preload("res://scripts/lang.gd")
const HINTS := {
	"him": "Talk to Mr Simek", "desk": "Reception", "machine": "Drink", "book": "Guest book",
	"bell": "Ring the bell", "hall": "Corridor", "lobby": "Reception", "housephone": "Telephone",
	"door": "Leave", "bed": "Lie down", "tv": "Television", "bathdoor": "Bathroom",
	"switch": "Ceiling light", "lamps": "Bedside lamp", "wardrobe": "Wardrobe",
	"bathswitch": "Bathroom light", "toilet": "Toilet", "mirror": "Mirror", "tap": "Tap",
	"shower": "Shower curtain", "clock": "Alarm clock", "lock": "Turn key", "chain": "Door chain",
	"peephole": "Look through", "radiator": "Radiator", "phone": "Telephone", "wall": "Knock",
	"her": "Talk", "till": "Pay", "print": "Look closer", "stain": "Look closer",
}
const WOOD := Color(0.083, 0.063, 0.048, 0.94)
const BRASS := Color("bd9554")

var room
var _links: Array = []
var _over := ""
var _caption := ""
var _cursor := Vector2.ZERO
var _s := 2.0
var _options: Array = []
var _last_size := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func reset() -> void:
	_links.clear()
	_options.clear()
	_caption = ""
	_over = ""
	visible = false


func hit(at: Vector2) -> String:
	if visible:
		for link in _links:
			if link[0].has_point(at):
				return link[1]
	return ""


func offers(id: String) -> bool:
	for link in _destinations():
		if link[0] == id:
			return true
	return false


func _destinations() -> Array:
	var view = room._view
	if room.walker == null or view == null or not room.place.begins_with("motel"):
		return []
	var trip = room.get_parent()
	if not trip.has_method("may_enter") or view._busy_door:
		return []
	var list: Array = []
	var here := str(room.walker.here)
	if room.place == "motel":
		if trip._has_motel_key():
			var n: int = trip._key_room()
			list.append(["stay", tr("Room %d") % n])
		elif here == "desk" and trip._party_room == 0:
			for n in PLAN.LETS:
				var name := "%d  %s" % [int(n), LANG.money("$%d" % int(PLAN.LETS[n]))]
				if view._picked == n:
					name = tr("Rent") + " " + name
				list.append(["key%d" % int(n), name])
		else:
			list.append(["desk", tr("Room keys") if trip._party_room == 0 else tr("Spare key")])
		list.append(["hall", tr("Corridor")])
		list.append(["door", tr("Outside")])
	elif room.place == "motel_hall":
		var upper: bool = room._cam.position.y > PLAN.UPPER_Y
		var n: int = trip._key_room() if trip._has_motel_key() else trip._party_room
		if n > 0 and trip.may_enter(n):
			list.append(["door%d" % n, tr("Room %d") % n])
		list.append(["lobby", tr("Reception")])
		list.append(["walk:junction" if upper else "walk:top", tr("Downstairs") if upper else tr("Upstairs")])
		list.append(["walk:up_east" if upper else "walk:west", tr("End of corridor")])
	elif room.place == "motel_room" and not view.asleep and not view._peeping and view._looking == "":
		if view.lying:
			list.append(["rise", tr("Get up")])
		elif here in ["bath", "bathin"]:
			list.append(["bathdoor", tr("Back to room")])
		else:
			list.append(["stand:room", tr("Room %d") % int(view.n)])
			if room.walker.spots.has("window"):
				list.append(["stand:window", tr("Window")])
			list.append(["bathdoor", tr("Bathroom")])
			list.append(["stand:door", tr("Door")])
		list.append(["door", tr("Corridor")])
	return list


func _hint(id: String) -> String:
	if id == "":
		return ""
	if room.place in ["jednota", "kiosk"] and room._counter != null:
		var goods: String = room._counter.hint(id)
		if goods != "":
			return goods
	elif room.place.begins_with("motel"):
		if id.begins_with("key"):
			var n := int(id.substr(3))
			var label := tr("Room %d") % n
			if room._view._picked == n:
				label = tr("Rent") + " " + label
			return label + "   " + LANG.money("$%d" % int(PLAN.LETS.get(n, 0)))
		if id.begins_with("door") and id != "door":
			return tr("Room %d") % int(id.substr(4))
		if id.begins_with("curtain"):
			return tr("Curtains")
		if room.place == "motel_room":
			if room._view._peeping or room._view._looking != "":
				return tr("Back")
			if id == "door":
				return tr("Corridor")
			if id == "bathdoor" and room.walker.here in ["bath", "bathin"]:
				return tr("Back to room")
			if id == "bed" and room._view.lying:
				return tr("Sleep")
	else:
		return ""
	return tr(HINTS[id]) if HINTS.has(id) else ""


func update_hint(mouse: Vector2, id: String) -> void:
	var choices := _destinations()
	var over := hit(mouse)
	var caption := _hint(id) if over == "" else ""
	if choices == _options and _last_size == size and over == _over and caption == _caption and (caption == "" or mouse == _cursor):
		return
	_options = choices
	_over = over
	_caption = caption
	_cursor = mouse
	_last_size = size
	visible = not choices.is_empty() or caption != ""
	queue_redraw()


func _plate(r: Rect2, label: String, selected: bool) -> void:
	var fg: Color = WOOD if selected else UI.C_BONE
	draw_rect(Rect2(r.position + Vector2.ONE, r.size), Color(0, 0, 0, 0.6))
	draw_rect(r, UI.C_AMBER if selected else WOOD)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), UI.C_BONE if selected else BRASS)
	draw_string(UI.FONT_TEXT, r.position + Vector2(0, 11), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 8, fg)


func _draw() -> void:
	_links.clear()
	_s = maxf(1, floorf(size.y / 360.0))
	var screen := size / _s
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _s)
	var total := 0.0
	var widths: Array = []
	for choice in _options:
		var w := UI.FONT_TEXT.get_string_size(str(choice[1]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 16
		widths.append(w)
		total += w + 2
	var x := floorf((screen.x - total) * 0.5)
	for i in _options.size():
		var box := Rect2(x, 6, widths[i], 16)
		_plate(box, str(_options[i][1]).to_upper(), _over == _options[i][0])
		_links.append([Rect2(box.position * _s, box.size * _s), _options[i][0]])
		x += widths[i] + 2
	if _caption != "":
		var w := UI.FONT_TEXT.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 12
		var p := (_cursor / _s + Vector2(9, 12)).floor()
		if p.x + w > screen.x - 3:
			p.x -= w + 16
		p.y = minf(p.y, screen.y - 22)
		_plate(Rect2(p, Vector2(w, 16)), _caption, false)
