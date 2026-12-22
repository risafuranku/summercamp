extends RefCounted

## A new camp as a form on the counter (a title_desk.gd page; main_menu.gd's NEW CAMP and
## the co-op page's new camp): the district's application printed on the striped computer
## paper of the day, the camp's name and its seed written into it, STORY or SANDBOX circled
## in red. A sandbox camp's sheet is longer: the rest of it is drawn out from under the
## first part, its rules ticked in pencil boxes on the left, its goals on the right. The
## rubber stamp beside it makes the camp: it comes down on the form, APPROVED in red, and
## the camp is made (main_menu.new_camp_requested). For co-op either: a story camp's mails
## and checklist are the host's, everyone sees them.

const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const STAMP := "res://assets/textury/title/stamp.png"
const SFX_STAMP := "res://assets/sfx/desk/stamp.mp3"
const SFX_PEN := "res://assets/sfx/desk/pen.mp3"
const SFX_SHEET := "res://assets/sfx/desk/paper_slide.mp3"
## The sheet's corner and width, and how long it is for a story and for a sandbox camp.
const FORM_AT := Vector2(16, 10)
const FORM_W := 314.0
const LONG_STORY := 104.0
const LONG_SANDBOX := 250.0
## On the form (native px of the counter): the lines' left edge, the left column's right one,
## the right column, where the name and the seed are written, the baselines.
const X := 38.0
const X_LEFT_END := 164.0
const X_RIGHT := 180.0
const X_END := 310.0
const FIELD_X := 122.0
const Y_TITLE := 34.0
const Y_NAME := 58.0
const Y_SEED := 76.0
const Y_MODE := 97.0
const Y_RULES := 142.0
const PITCH := 18.0
## The stamp, what it is called under it, the way back; where it comes down.
const STAMP_AT := Vector2(362, 66)
const STAMP_TAPE := Vector2(404, 158)
const BACK_TAPE := Vector2(404, 240)
const STAMPED := Rect2(206, 20, 100, 24)
const GREEN := Color8(30, 78, 44)
## How long the stamp is on its way down (s).
const FALL := 0.13
const RULES := ["threats", "weather", "events", "wear", "money", "plot"]
const RULE_TEXT := {"threats": "Nights", "weather": "Weather", "events": "Day events", "wear": "Breakdowns", "money": "Money", "plot": "Land"}
## The land the camp starts on, stepped by a click (25. 11.: plot_rules.SIZES; the rest bought
## in Builder 98).
const PLOT_WORD := ["Small plot", "Middle plot", "Whole camp"]
## The goals are ticked beside the rules (25. 11. „Vybereš si je při založení“: one to three of
## goal_rules.GOALS). A co-op camp's rules end with its developer mode tick (docs/devmode.md
## 1. 12.: the host ticks it, it holds for every warden; scripts/dev/dev_mode.gd RULES).
const GOAL_RULES = preload("res://core/systems/goal_rules.gd")
const LANG = preload("res://scripts/lang.gd")
## The nights' row, stepped by a click (25. 11. „Tři stupně“): off, then quiet, usual, bad
## (rules "threats" off, or on with "nights" 0..2: night_swell.SEVERITY_*).
const NIGHT_WORD := ["Nights off", "Quiet nights", "Usual nights", "Bad nights"]
## The sandbox's starting till, stepped by a click (0: the game's own).
const MONEY := [0, 2500, 5000, 10000, 50000]

const PROFILES = preload("res://scripts/profiles.gd")
const CAMP_TEXT = preload("res://scripts/ui/title/camp_text.gd")
const BALANCE_CONFIG = preload("res://core/balance/balance_config.gd")

var menu
var desk
var sandbox := false
var rules: Dictionary = {}
var _name: LineEdit
var _seed: LineEdit
var _stamped := -1.0
var _falling := false


func _init(main_menu, title_desk) -> void:
	menu = main_menu
	desk = title_desk


func opened() -> void:
	sandbox = false
	rules = {"threats": true, "weather": true, "events": true, "wear": true, "money": 0, "nights": 1, "plot": 2, "goals": ["guests"], "dev": false}
	_stamped = -1.0
	_falling = false
	_name = desk.field(Rect2(FIELD_X, Y_NAME - 14, X_END - FIELD_X, 15), "", RETRO_UI.FONT_BIG)
	_name.text = PROFILES.default_camp_name()
	_name.max_length = 24
	_seed = desk.field(Rect2(FIELD_X, Y_SEED - 14, X_END - FIELD_X, 15), tr("Random"), RETRO_UI.FONT_BIG)
	_seed.max_length = 20
	_name.text_submitted.connect(func(_t: String) -> void: _seed.grab_focus())
	_seed.text_submitted.connect(func(_t: String) -> void: click("stamp"))
	_name.grab_focus()
	_name.select_all()


func _flip(id: String) -> void:
	if id == "money":
		var i := MONEY.find(int(rules.get("money", 0)))
		rules["money"] = MONEY[(i + 1) % MONEY.size()]
	elif id == "plot":
		rules["plot"] = (int(rules.get("plot", 2)) + 1) % PLOT_WORD.size()
	elif id == "threats":
		var step := (_night_step() + 1) % NIGHT_WORD.size()
		rules["threats"] = step > 0
		rules["nights"] = maxi(0, step - 1)
	else:
		rules[id] = not bool(rules.get(id, true))


## The camp made: its name (the warden's next if left empty), its seed (a number is the
## seed itself, words make one: the same words, the same camp), its mode and rules.
func _make() -> void:
	var name := _name.text.strip_edges()
	if name == "":
		name = PROFILES.default_camp_name()
	var seed_txt := _seed.text.strip_edges()
	var seed := 0
	if seed_txt != "":
		seed = int(seed_txt) if seed_txt.is_valid_int() else absi(seed_txt.hash())
		seed = (seed & 0x7fffffff) | 1
	_name.release_focus()
	_seed.release_focus()
	var sb: bool = sandbox
	menu.new_camp_requested.emit(name, seed, menu.for_coop, sb, rules.duplicate() if sb else {})


## The rules on the sheet in their order.
func _rules() -> Array:
	return RULES + ["dev"] if menu.for_coop else RULES


func _rule_y(i: int) -> float:
	return Y_RULES + PITCH * float(i)


func start() -> String:
	return "stamp"


func hotspots() -> Array:
	var out: Array = []
	out.append({"id": "story", "rect": _word_rect(FIELD_X, "Story")})
	out.append({"id": "sandbox", "rect": _word_rect(_sandbox_x(), "Sandbox")})
	if sandbox:
		var rows := _rules()
		for i in rows.size():
			out.append({"id": "rule:" + str(rows[i]), "rect": Rect2(X - 6, _rule_y(i) - 13, X_LEFT_END - X + 10, PITCH)})
		for i in GOAL_RULES.GOALS.size():
			out.append({"id": "goal:" + str(GOAL_RULES.GOALS[i][0]), "rect": Rect2(X_RIGHT - 6, _rule_y(i) - 13, X_END - X_RIGHT + 8, PITCH)})
	out.append({"id": "stamp", "rect": Rect2(STAMP_AT, Vector2(84, 76)).merge(desk.tape_rect(STAMP_TAPE, tr("Open the camp")))})
	out.append({"id": "back", "rect": desk.tape_rect(BACK_TAPE, tr("Back"))})
	return out


func _sandbox_x() -> float:
	return FIELD_X + desk.big_w(tr("Story")) + 22.0


func _word_rect(x: float, word: String) -> Rect2:
	return Rect2(x - 7, Y_MODE - 14, desk.big_w(tr(word)) + 13, 19)


func click(id: String) -> void:
	if id.begins_with("goal:"):
		# Ticked or not; a fourth does not go on (three at most), the last does not come off.
		var gid := id.trim_prefix("goal:")
		var on: Array = (rules.get("goals", []) as Array).duplicate()
		if on.has(gid):
			if on.size() > 1:
				on.erase(gid)
		elif on.size() < GOAL_RULES.MAX_CHOSEN:
			on.append(gid)
		rules["goals"] = on
		desk.play(SFX_PEN, -10.0)
		return
	if id.begins_with("rule:"):
		_flip(id.trim_prefix("rule:"))
		desk.play(SFX_PEN, -10.0)
		return
	match id:
		"story", "sandbox":
			if sandbox == (id == "sandbox"):
				return
			sandbox = id == "sandbox"
			desk.play(SFX_SHEET, -10.0)
		"stamp":
			if _falling or _stamped >= 0.0:
				return
			_falling = true
			desk.redraw()
			# Over the form and down on it, then the red APPROVED seen a moment as the stamp
			# goes back, then the camp is made.
			desk.get_tree().create_timer(FALL).timeout.connect(func() -> void:
				if desk.page == self:
					_falling = false
					_stamped = 0.0
					desk.play(SFX_STAMP, -4.0)
					desk.redraw())
			desk.get_tree().create_timer(FALL + 0.45).timeout.connect(func() -> void:
				if desk.page == self:
					_make())
		"back":
			menu.show_page("coop" if menu.for_coop else "main")


## The nights' row as it stands: 0 off, 1 quiet, 2 usual, 3 bad.
func _night_step() -> int:
	return 0 if not bool(rules.get("threats", true)) else 1 + clampi(int(rules.get("nights", 1)), 0, 2)


func paint(d, c: Control) -> void:
	# The sheet, as much of it as is drawn out.
	var out: float = d.glide("long", 1.0 if sandbox else 0.0, 17.0)
	var long := roundf(lerpf(LONG_STORY, LONG_SANDBOX, out))
	d.paper(c, Rect2(FORM_AT, Vector2(FORM_W, long)), PITCH, Y_RULES - 13.0 - FORM_AT.y + PITCH if long > LONG_STORY + 20.0 else long)
	d.big(c, Vector2(X, Y_TITLE), _title(), d.RED)
	d.text(c, Vector2(X, Y_NAME - 1), tr("CAMP NAME"), d.PENCIL)
	d.text(c, Vector2(X, Y_SEED - 1), tr("Seed").to_upper(), d.PENCIL)
	# The lines to write on: the one being written on in red.
	for i in 2:
		var at: bool = d.hovered() == "field:%d" % i
		c.draw_rect(Rect2(FIELD_X, (Y_NAME if i == 0 else Y_SEED) + 3, X_END - FIELD_X, 1), d.RED if at else Color(d.PENCIL, 0.5))
	d.text(c, Vector2(X, Y_MODE - 1), tr("Mode").to_upper(), d.PENCIL)
	_choice(d, c, FIELD_X, "Story", "story", not sandbox)
	_choice(d, c, _sandbox_x(), "Sandbox", "sandbox", sandbox)
	var foot := FORM_AT.y + long - 6.0
	var rows := _rules()
	if foot > Y_RULES - 16.0:
		d.text(c, Vector2(X_RIGHT, Y_RULES - 17), tr("Goals").to_upper(), d.PENCIL)
	for i in rows.size():
		if _rule_y(i) < foot:
			_paint_rule(d, c, str(rows[i]), _rule_y(i))
	var chosen: Array = rules.get("goals", [])
	for i in GOAL_RULES.GOALS.size():
		if _rule_y(i) < foot:
			var gid := str(GOAL_RULES.GOALS[i][0])
			_tick(d, c, Vector2(X_RIGHT, _rule_y(i)), LANG.money(tr(str(GOAL_RULES.GOALS[i][1]))).to_upper(), chosen.has(gid), "goal:" + gid, false)
	_paint_stamp(d, c)
	d.tape(c, BACK_TAPE, tr("Back"), "back")


func _title() -> String:
	var s := tr("APPLICATION FOR A CAMP")
	return s.left(1) + s.substr(1).to_lower()


## A rule's row: ticked or not, or a word at its end that a click steps on.
func _paint_rule(d, c: Control, id: String, y: float) -> void:
	var word := ""
	var faint := false
	match id:
		"dev":
			_tick(d, c, Vector2(X, y), tr("Developer mode"), bool(rules.get("dev", false)), "rule:dev")
			return
		"money":
			var m := int(rules.get("money", 0))
			word = LANG.money("$" + CAMP_TEXT.money(m if m > 0 else BALANCE_CONFIG.STARTING_MONEY))
		"plot":
			word = tr(str(PLOT_WORD[clampi(int(rules.get("plot", 2)), 0, 2)]))
		"threats":
			word = tr(str(NIGHT_WORD[_night_step()]))
			faint = _night_step() == 0
		_:
			_tick(d, c, Vector2(X, y), tr(str(RULE_TEXT[id])), bool(rules.get(id, true)), "rule:" + id)
			return
	var name := tr(str(RULE_TEXT[id]))
	d.big(c, Vector2(X + 12, y), name, d.INK)
	var ink: Color = d.PENCIL if faint else d.INK
	# (The longer of the two languages' words go in the small hand.)
	if d.big_w(name) + d.big_w(word) + 20.0 <= X_LEFT_END - X:
		d.big(c, Vector2(X_LEFT_END - d.big_w(word), y), word, ink)
	else:
		d.text(c, Vector2(X_LEFT_END - d.text_w(word.to_upper()), y - 1), word.to_upper(), ink)
	d.mark_for(c, "rule:" + id, Vector2(X + 12, y), X_LEFT_END - X - 12, 7)


## The stamp beside the form: up under the pointer, over the form and down on it when it is
## used, and what it leaves there.
func _paint_stamp(d, c: Control) -> void:
	if _stamped >= 0.0:
		var red := Color(0.72, 0.1, 0.08, 0.88)
		c.draw_rect(STAMPED, red, false, 2.0)
		c.draw_rect(STAMPED.grow(-3), Color(red, 0.5), false, 1.0)
		var s := tr("APPROVED")
		d.big(c, STAMPED.position + Vector2(floorf((STAMPED.size.x - d.big_w(s)) * 0.5), 17), s, red)
	var stamp: Texture2D = d.tex(STAMP)
	var lit: bool = d.hovered() == "stamp"
	var lift: float = d.glide("lift:stamp", 1.0 if lit and not _falling else 0.0, 28.0)
	# 0 beside the form, 1 down on it.
	var over: float = d.glide("fall", 1.0 if _falling else 0.0, 44.0 if _falling else 20.0)
	var at := STAMP_AT.lerp(STAMPED.get_center() - Vector2(40, 58), over).round()
	if stamp != null:
		var high := roundf(5.0 * lift)
		c.draw_texture(stamp, at + Vector2(4 + high, 5 + high), Color(0, 0, 0, 0.34))
		c.draw_texture(stamp, at - Vector2(0, high), Color.WHITE.lerp(Color(1.16, 1.14, 1.1), lift))
	d.tape(c, STAMP_TAPE, tr("Open the camp"), "stamp", GREEN)


## A pencil box ticked or not and its words, marked in red under the pointer.
func _tick(d, c: Control, at: Vector2, words: String, on: bool, hot: String, large := true) -> void:
	var box := Rect2(at.x, at.y - 8, 8, 8)
	c.draw_rect(box, Color(d.PENCIL, 0.8), false, 1.0)
	if on:
		var green := Color8(26, 100, 36)
		for p in [[1, 4], [2, 5], [3, 6], [4, 4], [5, 2], [6, 0], [7, -2]]:
			c.draw_rect(Rect2(box.position + Vector2(p[0], p[1] - 1), Vector2(1, 2)), green)
	var ink: Color = d.INK if on else d.PENCIL
	if large:
		d.big(c, at + Vector2(12, 0), words, ink)
	else:
		d.text(c, at + Vector2(12, -1), words, ink)
	if d.hovered() == hot:
		var w: float = d.big_w(words) if large else d.text_w(words)
		c.draw_rect(Rect2(at.x + 11, at.y + 2, roundf((w + 2) * maxf(0.2, d.glide("mark:" + hot, 1.0, 30.0))), 1), d.RED)
	else:
		d.glide("mark:" + hot, 0.0, 30.0)


## One of the two words to circle: the chosen one in a red pencil's ring.
func _choice(d, c: Control, x: float, word: String, id: String, on: bool) -> void:
	var s := tr(word)
	var w: float = d.big_w(s)
	d.big(c, Vector2(x, Y_MODE), s, d.INK)
	if on:
		# (Its corners left open, as a hand draws it.)
		var r := Rect2(x - 6, Y_MODE - 13, w + 11, 17)
		c.draw_rect(Rect2(r.position.x + 2, r.position.y, r.size.x - 4, 1), d.RED)
		c.draw_rect(Rect2(r.position.x + 2, r.end.y - 1, r.size.x - 2, 1), d.RED)
		c.draw_rect(Rect2(r.position.x, r.position.y + 2, 1, r.size.y - 4), d.RED)
		c.draw_rect(Rect2(r.end.x - 1, r.position.y + 2, 1, r.size.y - 4), d.RED)
	else:
		d.mark_for(c, id, Vector2(x, Y_MODE), w, 7)
