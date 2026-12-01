extends CanvasLayer

## Developer mode's panel (dev_mode.gd; docs/devmode.md „Panel na klávesu“, made clearer after
## Richard 1. 12.: „je to hrozně nepřehledný to menu F1“): a plate over the game on the left, its
## tabs a column down its left side, the open tab's sections on the right, each under its own
## heading, its buttons in columns of the same width; the switches a row each with ON or OFF. The
## game runs on behind it, the mouse is free while it is open. Every button is an action of
## dev_mode.act (dev_actions.gd for the camp's, run where the camp is simulated); what it shows
## is read from the camp's books, so a co-op client's panel shows the host's camp.
##   Guests    a party called to the barrier (kind, size, nights); the guests, a page at a time,
##             each to send away
##   Staff     more people asking for work (the boss's hiring, the staffroom, the places)
##   Bag       anything that goes in a warden's bag, one a click (yours)
##   Events    the day's events, the tour's and a sponsor's letters
##   Night     each night enemy (by day the clock goes on to the night first), the log, the director
##   Time      the clock on, the clock's pace
##   World     the weather, the warden (to the gate, hurt me)
##   Tools     Builder 98 (F2), the magnifier (F3), freelook (F4), a record (F12), the labels,
##             the frame time
##   Switches  the camp's rules: bookings, nights, weather, day events, wear, money, unhurt,
##             everything in Builder 98

const INSTANCE = preload("res://scripts/instance/instance.gd")
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const LANG = preload("res://scripts/lang.gd")
const BIZ_RULES = preload("res://core/systems/business_rules.gd")
const INVENTORY = preload("res://scripts/ui/inventory.gd")
## (Words whose Czech is the panel's: "Staff" is the PC's "Lidé", "Time" the settings' "Přesný čas".)
const TABS := [["guests", "Guests"], ["staff", "Hire"], ["bag", "Bag"], ["events", "Events"], ["night", "Night"],
	["time", "Clock"], ["world", "World"], ["tools", "Tools"], ["switches", "Switches"]]
const KIND_WORDS := {"quiet_guy": "Quiet Guy", "drunk": "Drunk", "cheap_chick": "Cheap Chick", "tramp": "Tramps", "family": "Family", "picker": "Mushroom Pickers"}
const EVENT_WORDS := {"litter": "Litter", "raccoons": "Raccoons", "delivery": "Delivery van", "lost_kid": "Lost boy", "noise": "Noise", "tree": "Branch down"}
const ENEMY_WORDS := {"silent_man": "Silent Man", "tourist": "Photographer", "girl": "Girl", "whistler": "Whistler", "child": "The Boy", "basket": "The Granny", "stalker": "Antlered Man"}
## (weather_system order; "Clear skies": "Clear" alone is the clearing of a field in Czech.)
const WEATHER := ["Clear skies", "Windy", "Fog", "Light rain", "Rain", "Storm"]
const SWITCH_WORDS := [["bookings", "Bookings"], ["threats", "Nights"], ["weather", "Weather"], ["events", "Day events"], ["wear", "Wear"],
	["dev_money", "Money without end"], ["dev_unhurt", "Unhurt"], ["dev_unlock", "Everything in Builder 98"]]
const ITEM_WORDS := {"torch": "Torch", "key_shed": "Shed key", "cigs": "Cigarettes", "beer": "Beer", "card": "Scratch card",
	"ticket": "Bus ticket", "ticket_used": "Used ticket", "megaphone": "Megaphone", "walkie": "Walkie-talkie", "key_motel": "Motel key",
	"matches": "Matches", "candle": "Candle", "bread": "Bread", "kofola": "Kofola", "newspaper": "Newspaper"}
const HOURS := [[7.0, "Morning"], [12.0, "Noon"], [18.0, "Evening"], [21.0, "Night"]]
const PACES := [1.0, 4.0, 16.0]
const GUESTS_PAGE := 6
## The plate's size in UI pixels (times the scale): the tabs' column, the sections' width.
const TAB_W := 62
const BODY_W := 276

var dev
var _open := false
var _scale := 2
var _tab := "guests"
var _kind := "quiet_guy"
var _size := 4
var _nights := 2
var _page := 0
var _panel: PanelContainer
var _status: Label
var _tabs: VBoxContainer
var _body: VBoxContainer
var _seen := ""
var _tick := 0.0
var _prev_mouse := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	layer = 120
	_panel = PanelContainer.new()
	_panel.visible = false
	add_child(_panel)
	get_viewport().size_changed.connect(_build)
	_build()


func is_open() -> bool:
	return _open


func set_open(on: bool) -> void:
	if on == _open:
		return
	_open = on
	_panel.visible = on
	var input = INSTANCE.input(self)
	if on:
		_prev_mouse = input.get_mouse_mode()
		input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_fill()
	else:
		input.set_mouse_mode(_prev_mouse)


func _build() -> void:
	var vp := get_viewport().get_visible_rect().size
	_scale = RETRO_UI.ui_scale(vp.y, vp.x)
	_panel.add_theme_stylebox_override("panel", RETRO_UI.flat_box(RETRO_UI.C_PANEL, RETRO_UI.C_AMBER_DIM, _scale, 1, 4))
	# (Under the HUD's messages at the top left.)
	_panel.position = Vector2(_scale * 6, _scale * 44)
	for c in _panel.get_children():
		_panel.remove_child(c)
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", _scale * 4)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", _scale * 6)
	box.add_child(head)
	head.add_child(RETRO_UI.label(tr("Developer").to_upper(), RETRO_UI.FONT_BIG, RETRO_UI.SIZE_BIG, RETRO_UI.C_AMBER, _scale))
	_status = RETRO_UI.label("", RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, RETRO_UI.C_BONE_DIM, _scale)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", _scale * 6)
	box.add_child(split)
	_tabs = VBoxContainer.new()
	_tabs.add_theme_constant_override("separation", _scale * 2)
	_tabs.custom_minimum_size = Vector2(TAB_W * _scale, 0)
	split.add_child(_tabs)
	var line := ColorRect.new()
	line.color = RETRO_UI.C_AMBER_DIM
	line.custom_minimum_size = Vector2(_scale, 0)
	split.add_child(line)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", _scale * 3)
	_body.custom_minimum_size = Vector2(BODY_W * _scale, 0)
	split.add_child(_body)
	if _open:
		_fill()


func _process(delta: float) -> void:
	if not _open:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	_refresh_status()
	# The guests, the switches, the pace as the camp's books have them (the host's for a client).
	if _seen_key() != _seen:
		_fill()


func _seen_key() -> String:
	var main = dev.main
	match _tab:
		"guests":
			var st = INSTANCE.core(self).get_state()
			var ids: Array = []
			if st != null:
				for g in st.guests:
					if g is Dictionary:
						ids.append("%d%s" % [int(g.get("id", 0)), str(g.get("status", ""))])
			return "g" + ",".join(ids)
		"staff":
			var st2 = INSTANCE.core(self).get_state()
			return "s%d" % BIZ_RULES.asking(st2.biz if st2 != null and st2.biz is Dictionary else {})
		"switches":
			return "w" + str(main.get("_camp_rules"))
		"time":
			var ts = main.get("time_system")
			return "t%.3f" % (float(ts.get("game_hours_per_real_second")) if ts != null else 0.0)
		"tools":
			return "o%s%s" % [dev.labels.is_on(), dev.perf_on]
	return _tab


func _refresh_status() -> void:
	var main = dev.main
	var h := float(main.get("_time_of_day_hours")) if main.get("_time_of_day_hours") != null else 0.0
	var w := clampi(int(main.get("_weather_state")) if main.get("_weather_state") != null else 0, 0, WEATHER.size() - 1)
	var line := "%s  %02d:%02d  %s  %s" % [LANG.f("Day %d", int(INSTANCE.core(self).get_day())), int(h) % 24, int(fposmod(h, 1.0) * 60.0),
		tr(str(WEATHER[w])).to_upper(), LANG.money("$%d" % int(INSTANCE.core(self).get_money()))]
	if dev.perf_on and main.has_method("debug_perf"):
		var p: Array = main.call("debug_perf")
		line += "  %d FPS %.1f MS" % [int(p[0]), float(p[1])]
	_status.text = line


# ── the tabs ─────────────────────────────────────────────────────────────────

func _fill() -> void:
	_seen = _seen_key()
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for t in TABS:
		var id := str(t[0])
		var b := _button(str(t[1]), func(): _show(id), id == _tab)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_tabs.add_child(b)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match _tab:
		"guests":
			_fill_guests()
		"staff":
			var st = INSTANCE.core(self).get_state()
			var n := BIZ_RULES.asking(st.biz if st != null and st.biz is Dictionary else {})
			_heading("Applicants")
			_note(LANG.f("%d asking for work today", [n]))
			_grid([["+3 applicants", func(): dev.act("applicants", [3])], ["+10 applicants", func(): dev.act("applicants", [10])]], 2)
		"bag":
			_heading("Into your bag")
			var items: Array = []
			for id in INVENTORY.KINDS:
				var iid := str(id)
				items.append([str(ITEM_WORDS.get(iid, iid)), func(): dev.act("item", [iid]), false, true, INVENTORY.TEX + str(INVENTORY.KINDS[iid]["tex"])])
			_grid(items, 3)
		"events":
			_heading("Day events")
			_grid(EVENT_WORDS.keys().map(func(k): return [EVENT_WORDS[k], func(): dev.act("event", [k])]), 3)
			_heading("Letters")
			_grid([["Tour letter", func(): dev.act("tour")], ["Sponsor letter", func(): dev.act("sponsor")]], 2)
		"night":
			_heading("Night enemies")
			_grid(ENEMY_WORDS.keys().map(func(k): return [ENEMY_WORDS[k], func(): dev.act("enemy", [k])]), 3)
			_heading("The night")
			_grid([["To morning", func(): dev.act("to_hour", [7.0])], ["Night log", func(): dev.act("night_log")], ["Night director", func(): dev.act("director")]], 3)
		"time":
			_heading("Move the clock")
			var hours: Array = [["+1 hour", func(): dev.act("hours", [1.0])], ["Night / morning", func(): dev.act("night_or_day")]]
			for hh in HOURS:
				var at := float(hh[0])
				hours.append([str(hh[1]), func(): dev.act("to_hour", [at])])
			_grid(hours, 3)
			_heading("Pace")
			var ts = dev.main.get("time_system")
			var base := float(ts.get_meta("dev_pace")) if ts != null and ts.has_meta("dev_pace") else -1.0
			var now := float(ts.get("game_hours_per_real_second")) if ts != null else 0.0
			var paces: Array = []
			for k in PACES:
				var kk := float(k)
				var lit := (base < 0.0 and kk == 1.0) or (base > 0.0 and is_equal_approx(now, base * kk))
				paces.append(["x%d" % int(kk), func(): dev.act("speed", [kk]), lit])
			_grid(paces, 3)
		"world":
			_heading("Weather")
			var row: Array = []
			for i in WEATHER.size():
				var n := i
				row.append([WEATHER[i], func(): dev.act("weather", [n])])
			_grid(row, 3)
			_heading("Warden")
			_grid([["To the camp gate", func(): dev.act("gate")], ["Hurt me", func(): dev.act("hurt")]], 2)
		"tools":
			_heading("Developer tools")
			_grid([["Builder 98  F2", func(): dev.act("builder")], ["Magnifier  F3", func(): dev.act("lens")],
				["Freelook  F4", func(): dev.act("freelook")], ["Record  F12", func(): dev.act("record")]], 2)
			_heading("On the screen")
			_grid([["Labels", func(): dev.act("labels"); _fill(), dev.labels.is_on()], ["Frame time", func(): dev.act("perf"); _fill(), dev.perf_on]], 2)
		"switches":
			_heading("The camp's switches")
			var rules: Dictionary = dev.main.get("_camp_rules")
			for sw in SWITCH_WORDS:
				var rule := str(sw[0])
				var on := bool(rules.get(rule, true))
				_switch(str(sw[1]), on, func(): dev.act("switch", [rule, not on]))


func _show(tab: String) -> void:
	_tab = tab
	_page = 0
	_fill()


func _fill_guests() -> void:
	_heading("Call a party to the barrier")
	var kinds: Array = []
	for k in KIND_WORDS.keys():
		var kind := str(k)
		kinds.append([KIND_WORDS[k], func(): _kind = kind; _fill(), kind == _kind])
	_grid(kinds, 3)
	var count := HBoxContainer.new()
	count.add_theme_constant_override("separation", _scale * 2)
	_body.add_child(count)
	_stepper(count, "Party", _size, func(d: int): _size = clampi(_size + d, 1, 15); _fill())
	_stepper(count, "Nights", _nights, func(d: int): _nights = clampi(_nights + d, 1, 7); _fill())
	var go := _button("Call to the barrier", func(): dev.act("call", [_kind, _size, _nights]), true)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.add_child(go)
	var st = INSTANCE.core(self).get_state()
	var guests: Array = []
	if st != null:
		for g in st.guests:
			if g is Dictionary:
				guests.append(g)
	_heading(LANG.f("Guests in the camp: %d", [guests.size()]))
	var pages := maxi(1, int(ceil(float(guests.size()) / float(GUESTS_PAGE))))
	_page = clampi(_page, 0, pages - 1)
	for g in guests.slice(_page * GUESTS_PAGE, (_page + 1) * GUESTS_PAGE):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", _scale * 4)
		_body.add_child(line)
		var words := "%s  %s x%d  %s" % [str(g.get("name", "")), tr(str(KIND_WORDS.get(str(g.get("archetype", "")), ""))),
			int(g.get("party_size", 1)), tr(str(g.get("status", "")).capitalize())]
		var who := RETRO_UI.label(words, RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, RETRO_UI.C_BONE, _scale)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.clip_text = true
		line.add_child(who)
		var id := int(g.get("id", -1))
		line.add_child(_button("Send away", func(): dev.act("send_away", [id])))
	if pages > 1:
		_grid([["<<", func(): _page -= 1; _fill(), false, _page > 0], ["%d / %d" % [_page + 1, pages], func(): pass, false, false],
			[">>", func(): _page += 1; _fill(), false, _page < pages - 1]], 3)


# ── pieces ───────────────────────────────────────────────────────────────────

## A section's name over its buttons.
func _heading(words: String) -> void:
	var l := RETRO_UI.label(tr(words).to_upper(), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_AMBER_DIM, _scale)
	_body.add_child(l)


func _note(words: String) -> void:
	_body.add_child(RETRO_UI.label(words, RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, RETRO_UI.C_BONE, _scale))


## Buttons in `cols` columns of the same width: [words, what it does, (lit), (enabled), (icon)].
func _grid(items: Array, cols: int) -> void:
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", _scale * 2)
	grid.add_theme_constant_override("v_separation", _scale * 2)
	_body.add_child(grid)
	var w := int((BODY_W * _scale - (cols - 1) * _scale * 2) / cols)
	for it in items:
		var b := _button(str(it[0]), it[1], it.size() > 2 and bool(it[2]))
		if it.size() > 3:
			b.disabled = not bool(it[3])
		if it.size() > 4 and ResourceLoader.exists(str(it[4])):
			b.icon = load(str(it[4]))
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 10 * _scale)
			b.add_theme_constant_override("h_separation", _scale)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(w, 0)
		b.clip_text = true
		grid.add_child(b)


## A switch: ON or OFF, then its name, the whole row a button.
func _switch(words: String, on: bool, flip: Callable) -> void:
	var b := _button("", flip, on)
	b.custom_minimum_size = Vector2(BODY_W * _scale, (RETRO_UI.SIZE_LABEL + 8) * _scale)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", _scale * 4)
	b.add_child(row)
	var state := RETRO_UI.label(tr("ON") if on else tr("OFF"), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_GREEN if on else RETRO_UI.C_BONE_DIM, _scale)
	state.custom_minimum_size = Vector2(26 * _scale, 0)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(state)
	var name := RETRO_UI.label(tr(words).to_upper(), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_BONE if on else RETRO_UI.C_BONE_DIM, _scale)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name)
	_body.add_child(b)


func _button(words: String, on_press: Callable, lit := false) -> Button:
	var b := Button.new()
	# Translated before the capitals, never after (an upper-case "BAG" is the bus ride's
	# "ZAVAZADLO" in cs.po, 1. 12.).
	b.text = tr(words).to_upper()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.focus_mode = Control.FOCUS_NONE
	RETRO_UI.style_button(b, RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, _scale)
	if lit:
		b.add_theme_color_override("font_color", RETRO_UI.C_AMBER)
		b.add_theme_stylebox_override("normal", RETRO_UI.bevel_box(Color(0.22, 0.14, 0.06, 0.96), RETRO_UI.C_AMBER_DIM, RETRO_UI.C_BLACK, _scale))
	b.pressed.connect(on_press)
	return b


## "- N +" with its name before it.
func _stepper(parent: Control, words: String, value: int, step: Callable) -> void:
	parent.add_child(RETRO_UI.label(tr(words).to_upper(), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_BONE_DIM, _scale))
	parent.add_child(_button("-", func(): step.call(-1)))
	parent.add_child(RETRO_UI.label(str(value), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_AMBER_LIGHT, _scale))
	parent.add_child(_button("+", func(): step.call(1)))
