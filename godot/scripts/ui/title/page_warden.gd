extends RefCounted

## The warden on the counter (a title_desk.gd page; main_menu.gd's WARDEN, and the first
## thing a new player sees). In the middle a photograph of the whole warden, twice their
## pixels, in the reception: the head, the top, the trousers and the boots each change by
## the two tapes at their height (or by a click on that part of them or on its name beside
## them; on the keys left and right), the jacket's colours lie under the top's name.
## The warden has it on at once; left alone for a moment they walk one turn round, so it is
## seen from every side, and then stand still (nothing moves at rest).
##
## On the left their ID card: the photograph, the name (typed into it), the language's flag
## (a click changes the whole title), how many camps they keep. Under it the other wardens'
## cards in a fan: a click on one plays as them. Tapes: a new warden (a blank card to fill
## in: written and its tape pressed, it is theirs), throw this one away (asked twice), back.
## No warden yet: the blank card, no way back.

const PROFILES = preload("res://scripts/profiles.gd")
const WARDEN_LOOKS = preload("res://scripts/coop/warden_looks.gd")
const LOOK = preload("res://scripts/coop/looks/warden_look.gd")
const WARDROBE = preload("res://scripts/coop/looks/warden_wardrobe.gd")
const LANG = preload("res://scripts/lang.gd")
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const CARD := "res://assets/textury/desk/id_card.png"
const ROOM := "res://assets/textury/desk/desk_view.png"
const SFX_CARD := "res://assets/sfx/desk/card_drop.mp3"
const SFX_PEN := "res://assets/sfx/desk/pen.mp3"
const SFX_PICK := "res://assets/sfx/desk/paper_pick.mp3"
const SFX_TEAR := "res://assets/sfx/desk/label_peel.mp3"
const CARD_AT := Vector2(4, 6)
const CARD_K := 2
## On the card (its own px, times CARD_K): the photograph's frame, the lines.
const PHOTO := Vector2(10, 16)
const LINE_X := 53.0
const LINES := [27.0, 34.0, 41.0]
## The big photograph: what of the room is behind them (at FIGURE_K like them), where their
## feet are.
const SHOT := Rect2(222, 4, 172, 262)
const SHOT_ROOM := Vector2(297, 75)
const SHOT_LIGHT := Color(0.8, 0.8, 0.84)
const FEET := Vector2(308, 263)
const FIGURE_K := 2.0
## The parts, down the photograph: name, the height of its tapes and label, what of the
## photograph is that part.
const PARTS := [
	["HEAD", 32.0, Rect2(266, 5, 84, 53)],
	["TOP", 84.0, Rect2(254, 58, 108, 80)],
	["TROUSERS", 178.0, Rect2(260, 138, 96, 84)],
	["BOOTS", 244.0, Rect2(260, 222, 96, 44)],
]
const PREV_X := 232.0
const NEXT_X := 384.0
const LABEL_X := 438.0
## A part's name in the menu's big hand has this much room (tools/looks_check.gd).
const NAME_W := 67.0
## The jacket's colours under the top's label.
const CLOTH_AT := Vector2(402, 106)
const CLOTH_PITCH := 15.0
const CLOTH_ROW := 5
const CLOTH := 12
const COLOR_Y := 144.0
## The other wardens' cards.
const FAN_AT := Vector2(4, 152)
const FAN_W := 216.0
const FAN_PITCH := 54.0
const FAN_MAX := 5
const TAPE_X := 4.0
const TAPE_Y := [237.0, 255.0]
const TAPE_GAP := 5.0
const GREEN := Color8(30, 78, 44)
const RED_TAPE := Color8(150, 26, 22)
const BLACK_TAPE := Color8(24, 24, 26)
## Once round: the sides as they come (doom_figure.gd's views, below 0 mirrored), how long
## after the last change it starts and how long it takes, the steps a second.
const ROUND := [0, 1, 2, 3, 4, -3, -2, -1]
const ROUND_AFTER := 0.9
const ROUND_TIME := 2.8
const STEPS := 6.0

var menu
var desk
## A card being filled in (a new warden, not yet one).
var _blank := false
var _model := 0
var _color := 0
var _new_lang := "en"
var _name: LineEdit
var _delete_armed := false
## The look changed: told to the other wardens on the line when the page closes.
var _dressed := false
## Every warden there is (read once, not at every move of the pointer).
var _all: Array[Dictionary] = []
## When the turn round starts (s), below 0: standing still.
var _round_at := -1.0


func _init(main_menu, title_desk) -> void:
	menu = main_menu
	desk = title_desk


func opened() -> void:
	_delete_armed = false
	_dressed = false
	if not PROFILES.has_profile():
		_start_blank()
	else:
		_blank = false
	_read()
	_make_field()


func closed() -> void:
	_commit_name()
	if _dressed and PROFILES.has_profile():
		if Coop != null:
			Coop.announce_look()
		menu.warden_changed()
	_dressed = false


func start() -> String:
	return "part:0"


func _start_blank() -> void:
	_blank = true
	_model = PROFILES.list_profiles().size() % WARDEN_LOOKS.count()
	_color = 0
	_new_lang = LANG.current if PROFILES.has_profile() else LANG.system_default()
	LANG.apply(_new_lang)
	LANG.set_figure(_model)


## Who is on the page, and the others.
func _read() -> void:
	_all = PROFILES.list_profiles()
	if not _blank:
		var look: Dictionary = PROFILES.profile_look()
		if int(look["m"]) < 0 and Coop != null:
			look = Coop.my_look()
		_model = WARDEN_LOOKS.valid(maxi(0, int(look["m"])))
		_color = posmod(int(look["c"]), WARDEN_LOOKS.color_count())
	WARDEN_LOOKS.warm(_model, _color)
	_round_at = _now() + ROUND_AFTER * 0.5


func _make_field() -> void:
	desk.clear_fields()
	var at := _card_px(Vector2(LINE_X, LINES[0])) + Vector2(0, -14)
	_name = desk.field(Rect2(at, Vector2(CARD_AT.x + 108 * CARD_K - 6 - at.x, 15)), tr("Your name"), RETRO_UI.FONT_BIG)
	_name.max_length = 24
	_name.text = "" if _blank else PROFILES.profile_name()
	_name.text_submitted.connect(func(_t: String) -> void:
		if _blank:
			click("done")
		else:
			_commit_name()
			_name.release_focus())
	_name.focus_exited.connect(_commit_name)
	if _blank:
		_name.grab_focus()


## The name written on a card that is someone's kept (an empty line keeps the old one).
func _commit_name() -> void:
	if _blank or _name == null or not is_instance_valid(_name) or not PROFILES.has_profile():
		return
	var t := _name.text.strip_edges()
	if t == "" or t == PROFILES.profile_name():
		return
	PROFILES.rename_profile(PROFILES.profile_id, t)
	menu.warden_changed()


func _card_px(p: Vector2) -> Vector2:
	return CARD_AT + p * float(CARD_K)


func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func _dress(m: int, c: int) -> void:
	_model = m
	_color = posmod(c, WARDEN_LOOKS.color_count())
	if _blank:
		LANG.set_figure(m)
	else:
		PROFILES.set_profile_look(PROFILES.profile_id, _model, _color)
		_dressed = true
	_round_at = _now() + ROUND_AFTER
	desk.kick("hop", 1.0, 0.0, 30.0)
	desk.play(SFX_PICK, -8.0)


func _step(which: int, by: int) -> void:
	_dress(LOOK.with(_model, which, posmod(LOOK.part(_model, which) + by, WARDROBE.count(which))), _color)


func _lang() -> String:
	return _new_lang if _blank else PROFILES.profile_lang()


func _set_lang(code: String) -> void:
	if code == _lang():
		return
	if _blank:
		_new_lang = code
		LANG.apply(code)
	else:
		PROFILES.set_profile_lang(PROFILES.profile_id, code)
	desk.play(SFX_PEN, -10.0)
	# The card's own lines in the new language (the field's empty line says what goes on it).
	if _name != null and is_instance_valid(_name):
		_name.placeholder_text = tr("Your name")


func _others() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _all:
		if _blank or str(p["id"]) != PROFILES.profile_id:
			out.append(p)
	return out.slice(0, FAN_MAX)


# ── where things lie ─────────────────────────────────────────────────────────

func _flag_rect(i: int) -> Rect2:
	return Rect2(_card_px(Vector2(LINE_X, LINES[1])) + Vector2(float(i) * 30.0, -5), Vector2(24, 16))


func _cloth_rect(i: int) -> Rect2:
	return Rect2(CLOTH_AT + Vector2(i % CLOTH_ROW, i / CLOTH_ROW) * CLOTH_PITCH, Vector2(CLOTH, CLOTH))


func _name_at(i: int) -> Vector2:
	return Vector2(LABEL_X, float(PARTS[i][1]) + 6)


func _worn(i: int) -> String:
	return tr(WARDROBE.part_name(i, LOOK.part(_model, i)))


func _fan_at(j: int, n: int) -> Vector2:
	var pitch := minf(FAN_PITCH, (FAN_W - 108.0) / maxf(1.0, float(n - 1)))
	return FAN_AT + Vector2(roundf(pitch * float(j)), 0)


## [id, text, colour, the middle of it]
func _tapes() -> Array:
	var rows: Array = [[], []]
	if _blank:
		rows[0].append(["done", tr("Done"), GREEN])
		if PROFILES.has_profile():
			rows[0].append(["back", tr("Back"), BLACK_TAPE])
	else:
		rows[0].append(["new", tr("New warden"), GREEN])
		rows[0].append(["back", tr("Back"), BLACK_TAPE])
		rows[1].append(["delete", tr("Really delete?") if _delete_armed else tr("Delete warden"), RED_TAPE])
	var out: Array = []
	for r in rows.size():
		var x := TAPE_X
		for t in rows[r]:
			var w: float = desk.tape_rect(Vector2.ZERO, t[1]).size.x - 4.0
			out.append([t[0], t[1], t[2], Vector2(x + ceilf(w * 0.5), TAPE_Y[r])])
			x += w + TAPE_GAP
	return out


func hotspots() -> Array:
	var out: Array = []
	for i in PARTS.size():
		var y: float = PARTS[i][1]
		out.append({"id": "prev:%d" % i, "rect": desk.tape_rect(Vector2(PREV_X, y), "<").grow(2)})
		out.append({"id": "next:%d" % i, "rect": desk.tape_rect(Vector2(NEXT_X, y), ">").grow(2)})
	for i in WARDEN_LOOKS.color_count():
		out.append({"id": "cloth:%d" % i, "rect": _cloth_rect(i).grow(1)})
	for i in PARTS.size():
		out.append({"id": "part:%d" % i, "rect": desk.tape_rect(_name_at(i), _worn(i))})
		out.append({"id": "part:%d" % i, "rect": PARTS[i][2]})
	out.append({"id": "round", "rect": SHOT})
	for i in LANG.LANGS.size():
		out.append({"id": "lang:%s" % LANG.LANGS[i], "rect": _flag_rect(i)})
	var others := _others()
	# The fan: the top card (drawn last) answers first.
	for j in range(others.size() - 1, -1, -1):
		out.append({"id": "card:%s" % str(others[j]["id"]), "rect": Rect2(_fan_at(j, others.size()), Vector2(108, 70))})
	for t in _tapes():
		out.append({"id": str(t[0]), "rect": desk.tape_rect(t[3], t[1])})
	return out


# ── input ────────────────────────────────────────────────────────────────────

func click(id: String) -> void:
	if id != "delete":
		_delete_armed = false
	var what := id.get_slice(":", 0)
	var which := id.get_slice(":", 1)
	match what:
		"part", "next":
			_step(int(which), 1)
		"prev":
			_step(int(which), -1)
		"cloth":
			_dress(_model, int(which))
		"round":
			_round_at = _now()
		"lang":
			_set_lang(which)
		"card":
			_commit_name()
			closed()
			PROFILES.select_profile(which)
			_blank = false
			desk.play(SFX_CARD, -6.0)
			menu.warden_changed()
			_read()
			_make_field()
		"done":
			var t := _name.text.strip_edges() if _name != null else ""
			if t == "":
				_name.grab_focus()
				desk.play("res://assets/sfx/desk/wrong.mp3", -10.0)
				return
			PROFILES.create_profile(t, _model, _color, _new_lang)
			_blank = false
			desk.play(SFX_CARD, -6.0)
			menu.warden_changed()
			menu.show_page("main")
		"new":
			_commit_name()
			closed()
			_start_blank()
			desk.play(SFX_CARD, -6.0)
			_read()
			_make_field()
		"delete":
			if not _delete_armed:
				_delete_armed = true
				return
			_delete_armed = false
			desk.play(SFX_TEAR, -8.0)
			PROFILES.delete_profile(PROFILES.profile_id)
			menu.warden_changed()
			if not PROFILES.has_profile():
				_start_blank()
			_read()
			_make_field()
		"back":
			if _blank and PROFILES.has_profile():
				# A blank card put away: back to the warden playing, as they are.
				_blank = false
				LANG.apply(PROFILES.profile_lang())
				LANG.set_figure(int(PROFILES.profile_look()["m"]))
				_read()
				_make_field()
				return
			menu.show_page("main")


## The things in the order the arrows go up and down through them; left and right change
## what is worn, or go along the row.
func _rows() -> Array:
	var rows: Array = [["field:0"], [], ["part:0"], ["part:1"], [], ["part:2"], ["part:3"], [], [], []]
	for code in LANG.LANGS:
		rows[1].append("lang:" + str(code))
	for i in WARDEN_LOOKS.color_count():
		rows[4].append("cloth:%d" % i)
	for p in _others():
		rows[7].append("card:" + str(p["id"]))
	for t in _tapes():
		rows[8 if t[3].y == TAPE_Y[0] else 9].append(str(t[0]))
	return rows.filter(func(r: Array) -> bool: return not r.is_empty())


func key(event: InputEvent) -> bool:
	var way := Vector2i.ZERO
	for w in [["ui_down", Vector2i.DOWN], ["ui_up", Vector2i.UP], ["ui_right", Vector2i.RIGHT], ["ui_left", Vector2i.LEFT]]:
		if event.is_action_pressed(w[0], true):
			way = w[1]
	if way == Vector2i.ZERO:
		return false
	var here: String = desk.hovered().replace("prev:", "part:").replace("next:", "part:")
	var rows := _rows()
	var at := -1
	for i in rows.size():
		if (rows[i] as Array).has(here):
			at = i
	if at < 0:
		desk.focus(start())
		return true
	if way.y != 0:
		at = clampi(at + way.y, 0, rows.size() - 1)
		var to := str(rows[at][0])
		if to.begins_with("cloth:"):
			to = "cloth:%d" % _color
		elif to.begins_with("lang:"):
			to = "lang:" + _lang()
		desk.focus(to)
	elif here.begins_with("part:"):
		_step(int(here.get_slice(":", 1)), way.x)
		desk.focus(here)
	elif here.begins_with("cloth:"):
		_dress(_model, _color + way.x)
		desk.focus("cloth:%d" % _color)
	else:
		var row: Array = rows[at]
		desk.focus(str(row[clampi(row.find(here) + way.x, 0, row.size() - 1)]))
	return true


# ── the picture ──────────────────────────────────────────────────────────────

func paint(d, c: Control) -> void:
	_paint_card(d, c)
	_paint_photograph(d, c)
	_paint_parts(d, c)
	_paint_fan(d, c)
	for t in _tapes():
		d.tape(c, t[3], t[1], str(t[0]), t[2])


func _paint_card(d, c: Control) -> void:
	var card: Texture2D = d.tex(CARD)
	if card != null:
		var r := Rect2(CARD_AT, card.get_size() * CARD_K)
		c.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.35))
		c.draw_texture_rect(card, r, false)
	d.text(c, CARD_AT + Vector2(20, 22), tr("WARDEN"), d.RED)
	d.face(c, _card_px(PHOTO), _model, _color, CARD_K, false)
	for i in LANG.LANGS.size():
		var code: String = LANG.LANGS[i]
		var fr := _flag_rect(i)
		var flag: Texture2D = d.tex(LANG.FLAGS[code])
		var mine := code == _lang()
		if flag != null:
			c.draw_texture_rect(flag, fr, false, Color.WHITE if mine else Color(0.55, 0.52, 0.5, 0.8))
		if mine:
			c.draw_rect(fr.grow(2), d.RED, false, 1.0)
		if d.hovered() == "lang:" + code:
			c.draw_rect(Rect2(fr.position.x, fr.end.y + 3, fr.size.x, 1), d.RED)
	if not _blank:
		for p in _all:
			if str(p["id"]) == PROFILES.profile_id:
				d.text(c, _card_px(Vector2(LINE_X, LINES[2])) + Vector2(0, 12), LANG.t_n(int(p["camps"]), "%d camp", "%d camps").to_upper(), d.PENCIL)


func _paint_photograph(d, c: Control) -> void:
	c.draw_rect(Rect2(SHOT.position + Vector2(1, 1), SHOT.size + Vector2(4, 4)), d.SHADOW)
	c.draw_rect(SHOT.grow(2), Color(0.94, 0.92, 0.86))
	var room: Texture2D = d.tex(ROOM)
	if room != null:
		c.draw_texture_rect_region(room, SHOT, Rect2(SHOT_ROOM, SHOT.size / FIGURE_K), SHOT_LIGHT)
	var view := 0
	var step := -1
	var left := _now() - _round_at
	if _round_at >= 0.0:
		if left > -ROUND_AFTER * 0.6:
			# (Not for every one of a row of quick changes.)
			WARDEN_LOOKS.warm(_model, _color)
		if left >= 0.0 and not WARDEN_LOOKS.ready(_model, _color):
			_round_at = _now()
		elif left >= ROUND_TIME:
			_round_at = -1.0
		elif left >= 0.0:
			view = ROUND[int(left / ROUND_TIME * ROUND.size())]
			step = int(left * STEPS)
		# Drawn again while they are on their way; at rest nothing is.
		d.kick("round", 1.0)
	var feet := FEET - Vector2(0, roundf(3.0 * maxf(0.0, d.springs.value("hop"))))
	if step < 0:
		var t := WARDEN_LOOKS.texture(_model, _color, "stand")
		if t != null:
			_put_figure(c, t, Rect2(Vector2.ZERO, t.get_size()), t.get_meta("feet"), feet, false)
		return
	var set := WARDEN_LOOKS.figure_set(_model, _color)
	var frames: Array = set["anims"]["walk"][absi(view)]
	var f: Array = frames[step % frames.size()]
	_put_figure(c, set["tex"], Rect2(f[0], f[1], f[2], f[3]), Vector2(f[4], f[5]), feet, view < 0)


## Them and their shadow on the floor behind: `src` of `t`, whose `stand` px is at `feet`.
func _put_figure(c: Control, t: Texture2D, src: Rect2, stand: Vector2, feet: Vector2, mirrored: bool) -> void:
	var side := -FIGURE_K if mirrored else FIGURE_K
	var on := Rect2(-stand.floor(), src.size)
	c.draw_set_transform_matrix(Transform2D(Vector2(side, 0), Vector2(-0.8, 0.3), FEET))
	c.draw_texture_rect_region(t, on, src, Color(0, 0, 0, 0.4))
	c.draw_set_transform(feet, 0.0, Vector2(side, FIGURE_K))
	c.draw_texture_rect_region(t, on, src)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _paint_parts(d, c: Control) -> void:
	for i in PARTS.size():
		var y: float = PARTS[i][1]
		d.tape(c, Vector2(PREV_X, y), "<", "prev:%d" % i)
		d.tape(c, Vector2(NEXT_X, y), ">", "next:%d" % i)
		d.dymo(c, Vector2(LABEL_X, y - 8), tr(str(PARTS[i][0])), RED_TAPE)
		d.tape(c, _name_at(i), _worn(i), "part:%d" % i)
	for i in WARDEN_LOOKS.color_count():
		var r := _cloth_rect(i)
		c.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Color(0, 0, 0, 0.45))
		c.draw_texture_rect(WARDEN_LOOKS.cloth(_model, i), r, false)
		if i == _color:
			c.draw_rect(r.grow(1), Color(0.94, 0.92, 0.86), false, 1.0)
		if d.hovered() == "cloth:%d" % i:
			c.draw_rect(Rect2(r.position.x, r.end.y + 1, r.size.x, 1), d.RED)
	d.dymo(c, Vector2(LABEL_X, COLOR_Y), tr(WARDEN_LOOKS.color_name(_color)), BLACK_TAPE)


func _paint_fan(d, c: Control) -> void:
	var others := _others()
	var top := -1
	for j in others.size():
		if d.hovered() == "card:" + str(others[j]["id"]):
			top = j
	for j in others.size():
		if j != top:
			_paint_other(d, c, others[j], _fan_at(j, others.size()), j == others.size() - 1)
	if top >= 0:
		_paint_other(d, c, others[top], _fan_at(top, others.size()), true)


## `whole`: no other card lies over its name.
func _paint_other(d, c: Control, p: Dictionary, at: Vector2, whole: bool) -> void:
	var id := "card:" + str(p["id"])
	var lift := roundf(4.0 * d.glide("lift:" + id, 1.0 if d.hovered() == id else 0.0, 30.0))
	var card: Texture2D = d.tex(CARD)
	if card != null:
		c.draw_rect(Rect2(at + Vector2(2, 3), card.get_size()), Color(0, 0, 0, 0.35))
		at.y -= lift
		c.draw_texture(card, at)
	var look: Dictionary = p.get_or_add("look", PROFILES.profile_look(str(p["id"])))
	d.face(c, at + PHOTO, maxi(0, int(look["m"])), int(look["c"]), 1, false)
	if whole:
		d.text(c, at + Vector2(LINE_X, LINES[0]), d.clip(str(p["name"]).to_upper(), 52.0), d.INK)
