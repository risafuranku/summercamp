extends RefCounted

## One camp's saves as a printout on the counter (a title_desk.gd page; the key board's
## "Saves"): the camp's card, beside it the list of its saves typed out on the striped
## computer paper, the newest first, a band of it to a save (its name and when; its day, hour
## and till). A click on one opens it (hosts it, for two); the tapes: open the one marked,
## throw it away (asked twice), back to the keys. More than a sheet holds turn over with the
## arrows at its foot.

const PROFILES = preload("res://scripts/profiles.gd")
const CAMP_TEXT = preload("res://scripts/ui/title/camp_text.gd")
const SFX_PAGE := "res://assets/sfx/desk/paper_slide.mp3"
const SFX_TEAR := "res://assets/sfx/desk/label_peel.mp3"
const SFX_PICK := "res://assets/sfx/desk/paper_pick.mp3"
const CARD_AT := Vector2(8, 20)
const SHEET := Rect2(114, 6, 238, 258)
## On the sheet: the lines' left edge and right edge, the first save's baseline, one save
## every PITCH.
const X := 138.0
const X_END := 332.0
const Y0 := 54.0
const PITCH := 25.0
const PER_SHEET := 8
const TAPE_X := 416.0
const TAPE_Y0 := 194.0
const TAPE_PITCH := 18.0
const GREEN := Color8(30, 78, 44)
const RED_TAPE := Color8(150, 26, 22)

var menu
var desk
var camp_id := ""
var _camp: Dictionary = {}
var _saves: Array[Dictionary] = []
var _sel := 0
var _first := 0
var _delete_armed := false


func _init(main_menu, title_desk) -> void:
	menu = main_menu
	desk = title_desk


func opened() -> void:
	_sel = 0
	_first = 0
	_delete_armed = false
	refresh()


func refresh() -> void:
	_camp = PROFILES.camp_info(camp_id) if camp_id != "" else {}
	_saves.assign(SaveManager.list_saves(PROFILES.camp_dir(camp_id).path_join("saves")) if camp_id != "" else [])
	_sel = clampi(_sel, 0, maxi(0, _saves.size() - 1))
	_first = clampi(_first, 0, maxi(0, _saves.size() - 1))


func _row_y(i: int) -> float:
	return Y0 + PITCH * float(i - _first)


func _tapes() -> Array:
	var out: Array = []
	if not _saves.is_empty():
		out.append(["open", "Host" if menu.for_coop else "Open", GREEN])
		out.append(["delete", "Really delete?" if _delete_armed else "Delete save", RED_TAPE])
	out.append(["back", "Back", Color8(24, 24, 26)])
	return out


## The arrows to the older and the newer sheet: [id, text, where].
func _turns() -> Array:
	var out: Array = []
	if _first > 0:
		out.append(["prev", "<", Vector2(TAPE_X - 18, TAPE_Y0 - 28)])
	if _first + PER_SHEET < _saves.size():
		out.append(["next", ">", Vector2(TAPE_X + 18, TAPE_Y0 - 28)])
	return out


func start() -> String:
	return "save:%d" % _sel if not _saves.is_empty() else "back"


## The arrows came to it: a save they stand at is the one marked.
func reached(id: String) -> void:
	if id.begins_with("save:"):
		_select(int(id.trim_prefix("save:")))


func hotspots() -> Array:
	var out: Array = []
	for i in range(_first, mini(_first + PER_SHEET, _saves.size())):
		var y := _row_y(i)
		out.append({"id": "save:%d" % i, "rect": Rect2(X - 12, y - 12, X_END - X + 16, PITCH)})
	for t in _turns():
		out.append({"id": t[0], "rect": desk.tape_rect(t[2], t[1])})
	var y := TAPE_Y0
	for t in _tapes():
		out.append({"id": str(t[0]), "rect": desk.tape_rect(Vector2(TAPE_X, y), tr(str(t[1])))})
		y += TAPE_PITCH
	return out


func click(id: String) -> void:
	if id.begins_with("save:"):
		var i := int(id.trim_prefix("save:"))
		_sel = i
		if _delete_armed:
			# (A click on the list while it asks: it asks no more.)
			_delete_armed = false
			return
		_open()
		return
	match id:
		"prev":
			_first = maxi(0, _first - PER_SHEET)
			desk.play(SFX_PAGE, -8.0)
		"next":
			_first += PER_SHEET
			desk.play(SFX_PAGE, -8.0)
		"open":
			_open()
		"delete":
			_delete()
		"back":
			menu.show_page("camps")


func _open() -> void:
	if _sel < 0 or _sel >= _saves.size():
		return
	desk.play(SFX_PICK, -6.0)
	menu.open_save(str(_saves[_sel].get("path", "")))


func _delete() -> void:
	if _saves.is_empty():
		return
	if not _delete_armed:
		_delete_armed = true
		return
	_delete_armed = false
	desk.play(SFX_TEAR, -8.0)
	SaveManager.delete_save(str(_saves[_sel].get("path", "")))
	menu.refresh_saves()
	refresh()


func _select(i: int) -> void:
	if _saves.is_empty():
		return
	var n := clampi(i, 0, _saves.size() - 1)
	if n != _sel:
		_delete_armed = false
	_sel = n
	if _sel < _first:
		_first = (_sel / PER_SHEET) * PER_SHEET
	elif _sel >= _first + PER_SHEET:
		_first = (_sel / PER_SHEET) * PER_SHEET


func key(event: InputEvent) -> bool:
	var at: String = desk.hovered()
	var listed: bool = at == "" or at.begins_with("save:")
	# Down off the sheet's last line to the next sheet, up off its first to the one before.
	if listed and event.is_action_pressed("ui_down", true) and _sel < _saves.size() - 1:
		_select(_sel + 1)
		desk.focus("save:%d" % _sel)
		return true
	if listed and event.is_action_pressed("ui_up", true) and _sel > 0:
		_select(_sel - 1)
		desk.focus("save:%d" % _sel)
		return true
	if listed and event.is_action_pressed("ui_accept"):
		_open()
		return true
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and (k.keycode == KEY_DELETE or k.keycode == KEY_X):
		_delete()
		return true
	return false


func paint(d, c: Control) -> void:
	d.camp_card(c, CARD_AT, _camp)
	d.paper(c, SHEET, PITCH, Y0 - 12.0 - SHEET.position.y)
	d.name_line(c, Vector2(X, SHEET.position.y + 27), str(_camp.get("name", tr("CAMP"))), X_END - X, d.RED)
	if _saves.is_empty():
		d.text(c, Vector2(X, Y0), tr("NO SAVES YET"), d.PENCIL)
	var hover: String = d.hovered()
	for i in range(_first, mini(_first + PER_SHEET, _saves.size())):
		var e: Dictionary = _saves[i]
		var y := _row_y(i)
		var ago := CAMP_TEXT.ago(int(e.get("updated_unix", 0)))
		var name: String = d.clip(tr(str(e.get("slot_name", "Save"))), X_END - X - d.text_w(ago) - 8.0, d.BIG_PX, d.RETRO_UI.FONT_BIG)
		var lit := hover == "save:%d" % i or (i == _sel and not hover.begins_with("save:"))
		var in_by := roundf(3.0 * d.glide("in:%d" % i, 1.0 if lit else 0.0, 30.0))
		d.big(c, Vector2(X + in_by, y), name, d.INK)
		d.text(c, Vector2(X_END - d.text_w(ago), y - 1), ago, d.PENCIL)
		var sub := CAMP_TEXT.summary(e)
		if i == _sel and _delete_armed:
			sub = tr("Really delete?").to_upper()
		d.text(c, Vector2(X, y + 10), sub, d.RED if i == _sel and _delete_armed else d.PENCIL)
		if lit:
			d.mark(c, Vector2(X + in_by, y), d.big_w(name), d.glide("in:%d" % i, 1.0, 30.0), 7)
	for t in _turns():
		d.tape(c, t[2], t[1], t[0])
	var y := TAPE_Y0
	for t in _tapes():
		d.tape(c, Vector2(TAPE_X, y), tr(str(t[1])), str(t[0]), t[2])
		y += TAPE_PITCH
