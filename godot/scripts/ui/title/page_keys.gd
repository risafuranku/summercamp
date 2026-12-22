extends RefCounted

## The camps as keys on the reception's key board (a title_desk.gd page; main_menu.gd's
## CAMPS, and the camps to host for two): a key on a hook a camp, its name punched on tape
## over it, eight to the board (the arrows under it turn to the next eight). A key swings when
## it is touched and hangs out a little when it is the one picked; its card lies beside the
## board (title_desk.camp_card). What can be done with it is printed on strips of tape stuck
## on the counter under the card: open it (its last save), its older saves (page_saves.gd), a
## copy, throw it away (asked twice), back. In co-op only sandbox camps hang there: a story
## camp is one warden's.

const PROFILES = preload("res://scripts/profiles.gd")
const BOARD := "res://assets/textury/title/board.png"
const FOB := "res://assets/textury/title/fob.png"
const SFX_KEYS := "res://assets/sfx/desk/keys.mp3"
const SFX_HANG := "res://assets/sfx/desk/key_hang.mp3"
const SFX_PEEL := "res://assets/sfx/desk/label_peel.mp3"
const SFX_PAGE := "res://assets/sfx/desk/paper_slide.mp3"
## The board and its hooks, four by two, from its corner.
const BOARD_AT := Vector2(6, 26)
const COLS := 4
const ROWS := 2
const HOOK0 := Vector2(59, 50)
const CELL := Vector2(79, 78)
## A key's ring in its picture: what it hangs and swings by.
const RING := Vector2(14, 4)
const SWING := 9.0
const DAMP := 0.17
## The card beside it and the tapes under the card.
const CARD_AT := Vector2(368, 22)
const TAPE_X := 415.0
const TAPE_Y0 := 163.0
const TAPE_PITCH := 18.0
const GREEN := Color8(30, 78, 44)
const RED_TAPE := Color8(150, 26, 22)
const BLACK_TAPE := Color8(24, 24, 26)

var menu
var desk
## The warden's camps as PROFILES.list_camps gives them (the one played last first).
var camps: Array[Dictionary] = []
var sel := 0
var _first := 0
var _delete_armed := false
var _touched := ""


func _init(main_menu, title_desk) -> void:
	menu = main_menu
	desk = title_desk


func opened() -> void:
	refresh()
	_first = (sel / (COLS * ROWS)) * COLS * ROWS
	_delete_armed = false
	_touched = ""
	# The board set down: every key on it swings a little.
	for i in range(_first, mini(_first + COLS * ROWS, camps.size())):
		_swing(i, 1.1 + 0.35 * float((i * 5) % 4))


func refresh() -> void:
	camps = PROFILES.list_camps()
	if menu.for_coop:
		var sandbox: Array[Dictionary] = []
		for c in camps:
			if bool(c.get("sandbox", false)):
				sandbox.append(c)
		camps = sandbox
	sel = clampi(sel, 0, maxi(0, camps.size() - 1))


func picked() -> Dictionary:
	return camps[sel] if sel >= 0 and sel < camps.size() else {}


func start() -> String:
	return "key:%d" % sel if not camps.is_empty() else "back"


## The arrows came to it: a key they stand at is the one picked.
func reached(id: String) -> void:
	if id.begins_with("key:") and int(id.trim_prefix("key:")) != sel:
		sel = int(id.trim_prefix("key:"))
		_delete_armed = false


func _swing(i: int, push: float) -> void:
	desk.kick("swing:%d" % i, desk.springs.value("swing:%d" % i), push if i % 2 == 0 else -push, SWING, DAMP)


func _hook(i: int) -> Vector2:
	var j := i - _first
	return BOARD_AT + HOOK0 + Vector2(float(j % COLS) * CELL.x, float(j / COLS) * CELL.y)


func hotspots() -> Array:
	var out: Array = []
	for i in range(_first, mini(_first + COLS * ROWS, camps.size())):
		var h := _hook(i)
		out.append({"id": "key:%d" % i, "rect": Rect2(h + Vector2(-37, -19), Vector2(74, 66))})
	for t in _turns():
		out.append({"id": t[0], "rect": desk.tape_rect(t[2], t[1])})
	var y := TAPE_Y0
	for t in _tapes():
		out.append({"id": str(t[0]), "rect": desk.tape_rect(Vector2(TAPE_X, y), tr(str(t[1])))})
		y += TAPE_PITCH
	return out


## The arrows to the next eight, on the board's foot: [id, text, where].
func _turns() -> Array:
	var out: Array = []
	if _first > 0:
		out.append(["prev", "<", BOARD_AT + Vector2(160, 191)])
	if _first + COLS * ROWS < camps.size():
		out.append(["next", ">", BOARD_AT + Vector2(196, 191)])
	return out


## The strips under the card: [id, text, tape colour].
func _tapes() -> Array:
	var out: Array = []
	if not camps.is_empty():
		out.append(["open", "Host" if menu.for_coop else "Open", GREEN])
		out.append(["saves", "Saves", BLACK_TAPE])
		if not menu.for_coop:
			out.append(["copy", "Duplicate", BLACK_TAPE])
			out.append(["delete", "Really delete?" if _delete_armed else "Delete camp", RED_TAPE])
	out.append(["back", "Back", BLACK_TAPE])
	return out


func click(id: String) -> void:
	if id.begins_with("key:"):
		sel = int(id.trim_prefix("key:"))
		_delete_armed = false
		_swing(sel, 5.0)
		desk.play(SFX_KEYS, -10.0)
		return
	var camp := picked()
	match id:
		"prev":
			_first = maxi(0, _first - COLS * ROWS)
			desk.play(SFX_PAGE, -12.0)
		"next":
			_first += COLS * ROWS
			desk.play(SFX_PAGE, -12.0)
		"open":
			if camp.is_empty():
				return
			var saves: Array[Dictionary] = SaveManager.list_saves(PROFILES.camp_dir(str(camp["id"])).path_join("saves"))
			if saves.is_empty():
				menu.show_saves(str(camp["id"]))
				return
			desk.play(SFX_HANG, -6.0)
			menu.open_save(str(saves[0].get("path", "")))
		"saves":
			if not camp.is_empty():
				menu.show_saves(str(camp["id"]))
		"copy":
			if not camp.is_empty():
				desk.play(SFX_HANG, -8.0)
				PROFILES.duplicate_camp(str(camp["id"]))
				refresh()
				for i in range(_first, mini(_first + COLS * ROWS, camps.size())):
					_swing(i, 2.5)
		"delete":
			if camp.is_empty():
				return
			if not _delete_armed:
				_delete_armed = true
			else:
				desk.play(SFX_PEEL, -8.0)
				PROFILES.delete_camp(str(camp["id"]))
				_delete_armed = false
				menu.refresh_saves()
				refresh()
				_first = (sel / (COLS * ROWS)) * COLS * ROWS
		"back":
			menu.show_page("coop" if menu.for_coop else "main")


## Enter at a key opens its camp; the arrows are the counter's (title_desk.gd).
func key(event: InputEvent) -> bool:
	var at: String = desk.hovered()
	if event.is_action_pressed("ui_accept") and not camps.is_empty() and (at == "" or at.begins_with("key:")):
		click("open")
		return true
	return false


func paint(d, c: Control) -> void:
	var board: Texture2D = d.tex(BOARD)
	if board != null:
		c.draw_rect(Rect2(BOARD_AT + Vector2(3, 4), board.get_size()), d.SHADOW)
		c.draw_texture(board, BOARD_AT)
	var hover: String = d.hovered()
	if hover != _touched:
		_touched = hover
		if hover.begins_with("key:"):
			_swing(int(hover.trim_prefix("key:")), 2.6)
	var fob: Texture2D = d.tex(FOB)
	for j in COLS * ROWS:
		var i := _first + j
		var h := _hook(i)
		# The brass cup hook, screwed into the board.
		c.draw_rect(Rect2(h + Vector2(-2, -3), Vector2(4, 2)), Color8(96, 66, 24))
		c.draw_rect(Rect2(h + Vector2(-2, -1), Vector2(2, 5)), Color8(214, 176, 82))
		c.draw_rect(Rect2(h + Vector2(0, 3), Vector2(3, 2)), Color8(150, 112, 44))
		if i >= camps.size():
			continue
		var is_picked: bool = i == sel
		var out: float = d.glide("out:%d" % i, 1.0 if is_picked else 0.0, 24.0)
		var lit: float = d.glide("near:%d" % i, 1.0 if hover == "key:%d" % i else 0.0, 30.0)
		var name: String = d.clip(str(camps[i].get("name", "Camp")).to_upper(), 66.0)
		d.dymo(c, h + Vector2(0, -12), name, BLACK_TAPE.lerp(RED_TAPE, out).lightened(0.14 * lit))
		if fob != null:
			var angle: float = d.glide("swing:%d" % i, 0.0, SWING, DAMP) * 0.55
			var at := h + Vector2(0, -roundf(3.0 * out))
			c.draw_set_transform(h + Vector2(2, 2) + Vector2(2, 4) * out, angle)
			c.draw_texture(fob, -RING, Color(0, 0, 0, 0.3 + 0.1 * out))
			c.draw_set_transform(at, angle)
			c.draw_texture(fob, -RING, Color.WHITE.lerp(Color(1.22, 1.18, 1.08), lit))
			c.draw_set_transform(Vector2.ZERO)
	for t in _turns():
		d.tape(c, t[2], t[1], t[0], BLACK_TAPE)
	d.camp_card(c, CARD_AT, picked())
	var y := TAPE_Y0
	for t in _tapes():
		d.tape(c, Vector2(TAPE_X, y), tr(str(t[1])), str(t[0]), t[2])
		y += TAPE_PITCH
