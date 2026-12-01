extends CanvasLayer

## Developer mode's panel (dev_mode.gd; docs/devmode.md „Panel na klávesu“): over the game on the
## left, tabs along its top, the game running on behind it, the mouse free while it is open. The
## old debug menu's letters are buttons here (Time, World, Night). Every button is an action of
## dev_mode.act (dev_actions.gd for the camp's); what it shows is read from the camp's books, so
## a co-op client's panel shows the host's camp.
##   Guests    a kind, a party's size and nights, called to the barrier; the guests a page at a
##             time, each to send away
##   Events    the day's events, the week's tour letter
##   Night     each night enemy (by day the clock goes on to the night first), the night's log
##             and director
##   World     the weather, to the gate, hurt me, the frame time
##   Time      on an hour, on to the morning, noon, evening, night; the clock's pace
##   Switches  the camp's rules: bookings, nights, weather, day events, wear, money, unhurt

const INSTANCE = preload("res://scripts/instance/instance.gd")
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const LANG = preload("res://scripts/lang.gd")
const TABS := [["guests", "Guests"], ["events", "Events"], ["night", "Night"], ["world", "World"], ["time", "Time"], ["switches", "Switches"]]
const KIND_WORDS := {"quiet_guy": "Quiet Guy", "drunk": "Drunk", "cheap_chick": "Cheap Chick", "tramp": "Tramps", "family": "Family", "picker": "Mushroom Pickers"}
const EVENT_WORDS := {"litter": "Litter", "raccoons": "Raccoons", "delivery": "Delivery van", "lost_kid": "Lost boy", "noise": "Noise", "tree": "Branch down"}
const ENEMY_WORDS := {"silent_man": "Silent Man", "tourist": "Photographer", "girl": "Girl", "whistler": "Whistler", "child": "The Boy", "basket": "The Granny", "stalker": "Antlered Man"}
## (weather_system order; "Clear skies": "Clear" alone is the clearing of a field in Czech.)
const WEATHER := ["Clear skies", "Windy", "Fog", "Light rain", "Rain", "Storm"]
const SWITCH_WORDS := [["bookings", "Bookings"], ["threats", "Nights"], ["weather", "Weather"], ["events", "Day events"], ["wear", "Wear"],
	["dev_money", "Money without end"], ["dev_unhurt", "Unhurt"]]
const HOURS := [[7.0, "Morning"], [12.0, "Noon"], [18.0, "Evening"], [21.0, "Night"]]
const PACES := [1.0, 4.0, 16.0]
const GUESTS_PAGE := 7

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
var _tabs: HBoxContainer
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
	_panel.position = Vector2(_scale * 6, _scale * 48)
	for c in _panel.get_children():
		_panel.remove_child(c)
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", _scale * 3)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", _scale * 6)
	box.add_child(head)
	head.add_child(RETRO_UI.label("DEV", RETRO_UI.FONT_BIG, RETRO_UI.SIZE_BIG, RETRO_UI.C_AMBER, _scale))
	_status = RETRO_UI.label("", RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, RETRO_UI.C_BONE_DIM, _scale)
	head.add_child(_status)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", _scale * 2)
	box.add_child(_tabs)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", _scale * 2)
	box.add_child(_body)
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
	# The guests and the switches as the camp's books have them (the host's for a client).
	var seen := _seen_key()
	if seen != _seen:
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
		"switches":
			return "s" + str(main.get("_camp_rules"))
		"time":
			var ts = main.get("time_system")
			return "t%.2f" % (float(ts.get("game_hours_per_real_second")) if ts != null else 0.0)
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
		_tabs.add_child(_button(str(t[1]), func(): _show(id), id == _tab))
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match _tab:
		"guests":
			_fill_guests()
		"events":
			_row(EVENT_WORDS.keys().map(func(k): return [EVENT_WORDS[k], func(): dev.act("event", [k])]))
			_row([["Tour letter", func(): dev.act("tour")]])
		"night":
			var ids: Array = ENEMY_WORDS.keys()
			_row(ids.slice(0, 4).map(func(k): return [ENEMY_WORDS[k], func(): dev.act("enemy", [k])]))
			_row(ids.slice(4).map(func(k): return [ENEMY_WORDS[k], func(): dev.act("enemy", [k])]))
			_row([["To morning", func(): dev.act("to_hour", [7.0])], ["Night log", func(): dev.act("night_log")], ["Night director", func(): dev.act("director")]])
		"world":
			var row: Array = []
			for i in WEATHER.size():
				var n := i
				row.append([WEATHER[i], func(): dev.act("weather", [n])])
			_row(row.slice(0, 3))
			_row(row.slice(3))
			_row([["To the camp gate", func(): dev.act("gate")], ["Hurt me", func(): dev.act("hurt")], ["Frame time", func(): dev.act("perf"), dev.perf_on],
				["Labels", func(): dev.act("labels"); _fill(), dev.labels.is_on()]])
		"time":
			var hours: Array = [["+1 hour", func(): dev.act("hours", [1.0])], ["Night / morning", func(): dev.act("night_or_day")]]
			for hh in HOURS:
				var at := float(hh[0])
				hours.append([str(hh[1]), func(): dev.act("to_hour", [at])])
			_row(hours)
			var paces: Array = []
			for k in PACES:
				var kk := float(k)
				paces.append(["x%d" % int(kk), func(): dev.act("speed", [kk])])
			_row(paces)
		"switches":
			var rules: Dictionary = dev.main.get("_camp_rules")
			for i in range(0, SWITCH_WORDS.size(), 3):
				var row2: Array = []
				for sw in SWITCH_WORDS.slice(i, i + 3):
					var rule := str(sw[0])
					var on := bool(rules.get(rule, true))
					row2.append([str(sw[1]), func(): dev.act("switch", [rule, not on]), on])
				_row(row2)


func _show(tab: String) -> void:
	_tab = tab
	_page = 0
	_fill()


func _fill_guests() -> void:
	var kinds: Array = []
	for k in KIND_WORDS.keys():
		var kind := str(k)
		kinds.append([KIND_WORDS[k], func(): _kind = kind; _fill(), kind == _kind])
	_row(kinds.slice(0, 3))
	_row(kinds.slice(3))
	var count := HBoxContainer.new()
	count.add_theme_constant_override("separation", _scale * 2)
	_body.add_child(count)
	_stepper(count, "Party", _size, func(d: int): _size = clampi(_size + d, 1, 15); _fill())
	_stepper(count, "Nights", _nights, func(d: int): _nights = clampi(_nights + d, 1, 7); _fill())
	count.add_child(_button("Call to the barrier", func(): dev.act("call", [_kind, _size, _nights])))
	var st = INSTANCE.core(self).get_state()
	var guests: Array = []
	if st != null:
		for g in st.guests:
			if g is Dictionary:
				guests.append(g)
	var pages := maxi(1, int(ceil(float(guests.size()) / float(GUESTS_PAGE))))
	_page = clampi(_page, 0, pages - 1)
	for g in guests.slice(_page * GUESTS_PAGE, (_page + 1) * GUESTS_PAGE):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", _scale * 4)
		_body.add_child(line)
		var id := int(g.get("id", -1))
		line.add_child(_button("Send away", func(): dev.act("send_away", [id])))
		var words := "%s  %s x%d  %s" % [str(g.get("name", "")), tr(str(KIND_WORDS.get(str(g.get("archetype", "")), ""))).to_upper(),
			int(g.get("party_size", 1)), tr(str(g.get("status", "")).capitalize()).to_upper()]
		line.add_child(RETRO_UI.label(words, RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, RETRO_UI.C_BONE, _scale))
	if pages > 1:
		_row([["<<", func(): _page -= 1; _fill(), false, _page > 0], ["%d / %d" % [_page + 1, pages], func(): pass],
			[">>", func(): _page += 1; _fill(), false, _page < pages - 1]])


# ── pieces ───────────────────────────────────────────────────────────────────

## A row of buttons: [words, what it does, (lit), (enabled)] each.
func _row(items: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _scale * 2)
	_body.add_child(row)
	for it in items:
		var b := _button(str(it[0]), it[1], it.size() > 2 and bool(it[2]))
		if it.size() > 3:
			b.disabled = not bool(it[3])
		row.add_child(b)


func _button(words: String, on_press: Callable, lit := false) -> Button:
	var b := Button.new()
	b.text = words.to_upper()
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
