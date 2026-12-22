extends RefCounted

## The configuration as printouts on the counter (a title_desk.gd page; main_menu.gd's
## CONFIGURATION): a sheet a tab of settings_rows.TABS (video, audio, controls, game: Richard
## 24. 11., „pořádný settings, rozdělený audio video etc“), typed out on the striped computer
## paper, each value between the two arrows that step it, a scale filled in in pencil boxes;
## the other sheets are the keys (out in the camp, indoors: the keys that can be changed are
## changed there, a click and the new key) and the credits, their names punched on the tapes
## beside the paper. The rows and what they do: scripts/ui/settings_rows.gd (the pause menu's
## plate does the same with them).

const ROWS = preload("res://scripts/ui/settings_rows.gd")
const PROMPT = preload("res://scripts/input/prompt.gd")
const SETTINGS_PANEL = preload("res://scripts/settings_panel.gd")
const RETRO_MENU = preload("res://scripts/ui/retro_menu.gd")
const SFX_STEP := "res://assets/sfx/desk/pen.mp3"
const SFX_SHEET := "res://assets/sfx/desk/paper_slide.mp3"
## The sheet's corner and width; how long it is goes by what is on it (_long).
const SHEET_AT := Vector2(8, 6)
const SHEET_W := 352.0
const LONG_KEYS := 258.0
## On the sheet: the names' column, the scale's, the value between its arrows.
const X := 34.0
const BAR_X := 168.0
const LEFT_ARROW := 246.0
const RIGHT_ARROW := 338.0
const Y_TITLE := 32.0
const Y0 := 58.0
const PITCH := 19.0
const KEYS_X := 340.0
const CONTROL_PITCH := 13.0
const TAPE_X := 420.0
const TAPE_Y0 := 26.0
const TAPE_PITCH := 18.0
const SHEETS := [["video", "Video"], ["audio", "Audio"], ["controls", "Controls"], ["keys", "Keys"], ["game", "Game"], ["credits", "Credits"]]
const RED_TAPE := Color8(150, 26, 22)
const BLACK_TAPE := Color8(24, 24, 26)

var menu
var desk
## A tab's (settings_rows.TABS), "keys" or "credits".
var sheet := "video"
## The controls sheet's part: 0 out in the camp, 1 indoors, 2 the debug keys.
var _part := 0
var _sel := 0
## A key being changed (GameSettings.REBINDABLE), "" none; what it said after.
var _waiting := ""
var _note := ""
## The sheet last painted: another one is laid on it, _under is the one drawn away then.
var _shown := ""
var _under := ""


func _init(main_menu, title_desk) -> void:
	menu = main_menu
	desk = title_desk


func opened() -> void:
	_sel = 0
	_waiting = ""
	_note = ""
	_shown = sheet
	if GameSettings != null and not GameSettings.settings_changed.is_connected(_on_settings):
		GameSettings.settings_changed.connect(_on_settings)


func closed() -> void:
	if GameSettings != null and GameSettings.settings_changed.is_connected(_on_settings):
		GameSettings.settings_changed.disconnect(_on_settings)


func _on_settings(_snap: Dictionary) -> void:
	desk.redraw()


func _rows() -> Array:
	return ROWS.rows_of(sheet)


## A sheet of settings (a tab), not the keys' or the credits'.
func _is_rows() -> bool:
	return sheet != "keys" and sheet != "credits"


func _row_y(i: int) -> float:
	return Y0 + PITCH * float(i)


## How long this sheet is.
func _long() -> float:
	match sheet:
		"keys":
			return LONG_KEYS
		"credits":
			return 60.0 + 16.0 * float(RETRO_MENU.CreditsPage.LINES.size())
	return Y0 + PITCH * float(_rows().size()) - SHEET_AT.y


func start() -> String:
	return "row:" + str(_rows()[_sel]["id"]) if _is_rows() else "tape:" + sheet


func reached(id: String) -> void:
	if id.begins_with("row:"):
		_sel = _index_of(id.trim_prefix("row:"))


func _parts() -> Array:
	var out: Array = ["Outdoors", "Indoors"]
	if OS.is_debug_build():
		out.append("Debug")
	return out


## The controls sheet's lines: [what, keys] and for a key that can be changed its action.
func _control_lines() -> Array:
	return SETTINGS_PANEL.control_lines(_part, _waiting, PROMPT.pad())


func _tapes() -> Array:
	var out: Array = []
	for s in SHEETS:
		out.append([str(s[0]), str(s[1]), RED_TAPE if s[0] == sheet else BLACK_TAPE])
	out.append(["", "", null])
	if _is_rows():
		out.append(["reset", "Reset defaults", BLACK_TAPE])
	out.append(["back", "Back", BLACK_TAPE])
	return out


func hotspots() -> Array:
	var out: Array = []
	if _is_rows():
		var rows := _rows()
		for i in rows.size():
			var id := str(rows[i]["id"])
			var y := _row_y(i)
			out.append({"id": "dec:" + id, "rect": Rect2(LEFT_ARROW - 9, y - 14, 24, PITCH)})
			out.append({"id": "inc:" + id, "rect": Rect2(RIGHT_ARROW - 15, y - 14, 24, PITCH)})
			out.append({"id": "row:" + id, "rect": Rect2(X - 14, y - 14, RIGHT_ARROW - X + 22, PITCH)})
	elif sheet == "keys":
		var parts := _parts()
		var x := X
		for i in parts.size():
			var w: float = desk.big_w(tr(str(parts[i])))
			out.append({"id": "part:%d" % i, "rect": Rect2(x - 7, SHEET_AT.y + 32, w + 14, 17)})
			x += w + 22.0
		var lines := _control_lines()
		for i in lines.size():
			if (lines[i] as Array).size() > 2:
				out.append({"id": "rebind:" + str(lines[i][2]), "rect": Rect2(X - 8, _control_y(i) - 9, KEYS_X - X + 12, 12)})
	var y := TAPE_Y0
	for t in _tapes():
		if str(t[0]) != "":
			out.append({"id": "tape:" + str(t[0]), "rect": desk.tape_rect(Vector2(TAPE_X, y), tr(str(t[1])))})
		y += TAPE_PITCH
	return out


func _control_y(i: int) -> float:
	return SHEET_AT.y + 65.0 + CONTROL_PITCH * float(i)


func click(id: String) -> void:
	_waiting = "" if not id.begins_with("rebind:") else _waiting
	if id.begins_with("dec:") or id.begins_with("inc:") or id.begins_with("row:"):
		var rid := id.substr(4)
		_sel = _index_of(rid)
		_step(rid, -1 if id.begins_with("dec:") else 1)
		return
	if id.begins_with("part:"):
		_part = int(id.trim_prefix("part:"))
		_note = ""
		desk.play(SFX_SHEET, -10.0)
		return
	if id.begins_with("rebind:"):
		_waiting = id.trim_prefix("rebind:")
		_note = ""
		return
	match id.trim_prefix("tape:"):
		"video", "audio", "controls", "keys", "game", "credits":
			var to := id.trim_prefix("tape:")
			if to != sheet:
				sheet = to
				_sel = 0
				_note = ""
				desk.play(SFX_SHEET, -8.0)
		"reset":
			ROWS.reset()
			desk.play(SFX_STEP, -10.0)
		"back":
			menu.show_page("main")


func _index_of(rid: String) -> int:
	var rows := _rows()
	for i in rows.size():
		if str(rows[i]["id"]) == rid:
			return i
	return 0


func _step(rid: String, dir: int) -> void:
	if ROWS.change(rid, dir):
		desk.kick("step:" + rid, float(dir), 0.0, 24.0)
		desk.play(SFX_STEP, -14.0)


func key(event: InputEvent) -> bool:
	# Waiting for the new key: that key (Esc leaves it as it was).
	if _waiting != "":
		var k := event as InputEventKey
		if k != null and k.pressed and not k.echo:
			if k.keycode != KEY_ESCAPE:
				var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
				var clash := GameSettings.key_clash(_waiting, code)
				GameSettings.set_key(_waiting, code)
				_note = (tr("%s is also: %s") % [OS.get_keycode_string(code), clash]) if clash != "" else ""
			_waiting = ""
			return true
		return event is InputEventKey
	# The arrows at a tape are the counter's (title_desk.gd).
	var at: String = desk.hovered() if desk.by_keys() else ""
	if at.begins_with("tape:") and not event.is_action_pressed("ui_focus_next"):
		return false
	if _is_rows():
		var rows := _rows()
		var step := int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true))
		if step != 0:
			# Past the last row to the tape that puts them all back.
			var to := _sel + (step if at != "" else 0)
			desk.focus("tape:reset" if to >= rows.size() else "row:" + str(rows[maxi(0, to)]["id"]))
			return true
		if event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_accept"):
			_step(str(rows[_sel]["id"]), 1)
			return true
		if event.is_action_pressed("ui_left", true):
			_step(str(rows[_sel]["id"]), -1)
			return true
	elif sheet == "keys" and at == "":
		if event.is_action_pressed("ui_right"):
			_part = posmod(_part + 1, _parts().size())
			return true
		if event.is_action_pressed("ui_left"):
			_part = posmod(_part - 1, _parts().size())
			return true
	if event.is_action_pressed("ui_focus_next"):
		var i := 0
		for k in SHEETS.size():
			if SHEETS[k][0] == sheet:
				i = k
		click("tape:" + str(SHEETS[(i + 1) % SHEETS.size()][0]))
		return true
	return false


func paint(d, c: Control) -> void:
	# Another sheet is laid down from above as the one before is drawn away to the side.
	if _shown != sheet:
		_under = _shown
		_shown = sheet
		d.kick("laid", 1.0, 0.0, 17.0)
	var laid: float = d.glide("laid", 0.0, 17.0)
	if laid > 0.01 and _under != "":
		sheet = _under
		_paint_sheet(d, c, Vector2(-roundf((1.0 - laid) * (SHEET_W + 100.0)), 0))
		sheet = _shown
	_paint_sheet(d, c, Vector2(0, -roundf(laid * (_long() + 60.0))))
	var y := TAPE_Y0
	for t in _tapes():
		if str(t[0]) != "":
			d.tape(c, Vector2(TAPE_X, y), tr(str(t[1])), "tape:" + str(t[0]), t[2])
		y += TAPE_PITCH


func _paint_sheet(d, c: Control, off: Vector2) -> void:
	c.draw_set_transform(off)
	var band := PITCH if _is_rows() else (CONTROL_PITCH if sheet == "keys" else 0.0)
	d.paper(c, Rect2(SHEET_AT, Vector2(SHEET_W, _long())), band, (Y0 - 14.0 if _is_rows() else _control_y(0) - 9.0) - SHEET_AT.y)
	for s in SHEETS:
		if s[0] == sheet:
			d.big(c, Vector2(X, Y_TITLE), tr(str(s[1])), d.RED)
	match sheet:
		"keys":
			_paint_controls(d, c)
		"credits":
			_paint_credits(d, c)
		_:
			_paint_rows(d, c)
	c.draw_set_transform(Vector2.ZERO)


func _paint_rows(d, c: Control) -> void:
	var rows := _rows()
	var hover: String = d.hovered()
	var lit_id := hover.substr(4) if hover.length() > 4 and hover.substr(3, 1) == ":" else ""
	for i in rows.size():
		var row: Dictionary = rows[i]
		var id := str(row["id"])
		var y := _row_y(i)
		var name := tr(str(row["name"]))
		var lit := id == lit_id or (lit_id == "" and i == _sel and not hover.begins_with("tape:"))
		var on: float = d.glide("row:" + id, 1.0 if lit else 0.0, 30.0)
		var x := X + roundf(3.0 * on)
		d.big(c, Vector2(x, y), name, d.INK)
		if lit:
			d.mark(c, Vector2(x, y), d.big_w(name), maxf(on, 0.2), 7)
		var v: Dictionary = ROWS.value(id)
		if row.has("bar"):
			_paint_scale(d, c, Vector2(BAR_X, y - 9), int(row["bar"]), float(v["bar"]))
		# The value steps the way it was turned.
		var text := tr(str(v["text"]))
		var room := RIGHT_ARROW - LEFT_ARROW - 20.0
		var mid := (LEFT_ARROW + RIGHT_ARROW) * 0.5 + roundf(4.0 * d.glide("step:" + id, 0.0, 24.0))
		if d.big_w(text) <= room:
			d.big(c, Vector2(floorf(mid - d.big_w(text) * 0.5), y), text, d.INK)
		else:
			text = d.clip(text, room)
			d.text(c, Vector2(floorf(mid - d.text_w(text) * 0.5), y - 1), text, d.INK)
		_arrow(d, c, Vector2(LEFT_ARROW, y), -1, hover == "dec:" + id, lit)
		_arrow(d, c, Vector2(RIGHT_ARROW, y), 1, hover == "inc:" + id, lit)


## One of the two arrows round a value, its point at `at`'s height: pencil, red when it is
## the one that would be turned.
func _arrow(d, c: Control, at: Vector2, way: int, hot: bool, lit: bool) -> void:
	var col: Color = d.RED if hot else (d.INK if lit else Color(d.PENCIL, 0.55))
	for i in 4:
		c.draw_rect(Rect2(at.x + float(way) * float(3 - i), at.y - 5 - i, 1, 1 + i * 2), col)


## A scale of `steps` boxes, as many filled in pencil as `value` (0..1) says.
func _paint_scale(d, c: Control, at: Vector2, steps: int, value: float) -> void:
	var full := int(round(value * float(steps)))
	for s in steps:
		var r := Rect2(at + Vector2(float(s) * 5.0, 0), Vector2(4, 9))
		if s < full:
			c.draw_rect(r, Color(d.INK, 0.85))
		else:
			c.draw_rect(Rect2(r.position + Vector2(0, 8), Vector2(4, 1)), Color(d.PENCIL, 0.6))


func _paint_controls(d, c: Control) -> void:
	var parts := _parts()
	var hover: String = d.hovered()
	var x := X
	for i in parts.size():
		var s := tr(str(parts[i]))
		var w: float = d.big_w(s)
		var at := Vector2(x, SHEET_AT.y + 45)
		d.big(c, at, s, d.INK if i == _part else d.PENCIL)
		if i == _part:
			c.draw_rect(Rect2(at.x - 1, at.y + 2, w + 2, 2), d.RED)
		else:
			d.mark_for(c, "part:%d" % i, at, w, 7)
		x += w + 22.0
	var lines := _control_lines()
	for i in lines.size():
		var e: Array = lines[i]
		var y := _control_y(i)
		var what := tr(str(e[0]))
		# Looked up as written, then upper-cased: "SHIFT" is a work shift in the catalogue.
		var keys := tr(str(e[1])).to_upper()
		var kw: float = d.text_w(keys)
		d.text(c, Vector2(X, y), what, d.INK)
		var changeable := e.size() > 2
		d.text(c, Vector2(KEYS_X - kw, y), keys, d.RED if changeable and _waiting == str(e[2]) else d.PENCIL)
		if changeable and (hover == "rebind:" + str(e[2])):
			d.mark(c, Vector2(X, y), d.text_w(what))
			c.draw_rect(Rect2(KEYS_X - kw - 1, y + 2, kw + 2, 1), d.RED)
	if _note != "":
		d.text(c, Vector2(X, _control_y(lines.size()) + 4), _note.to_upper(), d.RED)


func _paint_credits(d, c: Control) -> void:
	var y := SHEET_AT.y + 54.0
	for entry in RETRO_MENU.CreditsPage.LINES:
		var what := str(entry[0])
		var who := str(entry[1])
		if what != "":
			d.big(c, Vector2(X, y), tr(what), d.INK)
		if who != "":
			d.text(c, Vector2(KEYS_X - d.text_w(who.to_upper()), y - 1), who.to_upper(), d.PENCIL)
		y += 16.0
