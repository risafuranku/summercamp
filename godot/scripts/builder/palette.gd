extends Panel

## Builder 98's palette, down the right side of its window as the strategy games of the time
## had theirs: the cash, the camp in miniature, the view's tools, the hand's tools, and under
## its tabs the catalogue, everything of a tab on it at once; at its foot what the pointer is
## on. It is always there and nothing of it lies over the map (until 22. 12. 2026 a row of
## fourteen pictures along the top, a catalogue that opened over the camp and a minimap in
## its corner). It shows and says what was clicked; builder_module.gd knows and does.

signal tool_picked(type: String)
signal action(id: String)

const INSTANCE = preload("res://scripts/instance/instance.gd")
const T = preload("res://scripts/os98/os_theme.gd")
const LANG = preload("res://scripts/lang.gd")
const CATALOGUE = preload("res://scripts/builder/catalogue.gd")
const ODOMETER = preload("res://scripts/builder/odometer.gd")
const MINIMAP = preload("res://scripts/builder/minimap.gd")
const SMALL = preload("res://scripts/os98/small_picture.gd")

## How wide it stands beside the map.
const W := 176
const PAD := 3.0
const GAP := 2.0
const CASH_H := 18.0
const MINI_H := 88.0
const ROW_H := 27.0
const TAB_H := 28.0
const HEAD_H := 15.0
const INFO_H := 34.0
const COLS := 2
const ROWS := 4
const CARD_MAX_H := 57.0
const STATS := Color8(60, 60, 110)
const UNLOCK_SEC := 0.9
const AMBER := Color8(150, 100, 0)
const NO_MONEY := Color8(170, 0, 0)
const PADLOCK_TEX := "res://assets/textury/os98/icons/padlock_16.png"

var cash: Control
var mini: Control
var active := ""
## The module: prices, locks, what is new, the map's pictures of things.
var _host
var _view_row: HBoxContainer
var _tool_row: HBoxContainer
var _tabs: HBoxContainer
var _head: Control
var _cards: Control
var _info: Control
var _tools: Dictionary = {}
var _overlay: Button
var _turn: Button
var _undo: Button
var _selected := ""
var _hover := ""
var _page := 0
var _pages := 1
var _night := false
var _beds := Vector2i(-1, -1)
var _filled: Array = []
var _cols := 1
var _card_h := 50
var _money := -1
var _unlock_from: Dictionary = {}     # type -> when its padlock starts to drop (ms), or -1 pending
var _warm: Array = []                 # [type, side, how many on its tab] whose small picture is still to make
var _padlock: Texture2D = load(PADLOCK_TEX) if ResourceLoader.exists(PADLOCK_TEX) else null


func setup(host) -> void:
	_host = host
	add_theme_stylebox_override("panel", T.box("thin_raised", T.FACE, Vector4.ZERO))
	mouse_filter = Control.MOUSE_FILTER_STOP
	cash = ODOMETER.new()
	add_child(cash)
	mini = MINIMAP.new()
	add_child(mini)
	_build_view_row()
	_build_tool_row()
	_build_tabs()
	_head = Control.new()
	_head.draw.connect(_draw_head)
	_head.gui_input.connect(_on_head_input)
	add_child(_head)
	_cards = Control.new()
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cards)
	_info = Control.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.clip_contents = true
	_info.draw.connect(_draw_info)
	add_child(_info)
	resized.connect(_arrange)
	for side in [3, 2, 1, 0]:
		for cat in CATALOGUE.CATEGORIES:
			for t in cat["items"]:
				_warm.append([str(t), side, (cat["items"] as Array).size()])
	open(str(CATALOGUE.CATEGORIES[0]["id"]))


func _arrange() -> void:
	var w := size.x - PAD * 2.0
	var y := PAD
	for part in [[cash, CASH_H], [mini, MINI_H], [_view_row, ROW_H], [_tool_row, ROW_H], [_tabs, TAB_H], [_head, HEAD_H]]:
		var c: Control = part[0]
		c.position = Vector2(PAD, y)
		c.size = Vector2(w, float(part[1]))
		# The tabs stand on their heading.
		y += float(part[1]) + (0.0 if c == _tabs else GAP)
	_cards.position = Vector2(PAD, y)
	_cards.size = Vector2(w, size.y - y - PAD - INFO_H - GAP)
	_info.position = Vector2(PAD, size.y - PAD - INFO_H)
	_info.size = Vector2(w, INFO_H)
	_place_cards()


# ── the tools ────────────────────────────────────────────────────────────────

func _build_view_row() -> void:
	_view_row = _row()
	_view_row.add_child(_button(_art("view"), "Turn the view (T)", "turn_view"))
	_view_row.add_child(_button(_art("zoom_out"), "Zoom out (-)", "zoom_out"))
	_view_row.add_child(_button(_art("zoom_in"), "Zoom in (+)", "zoom_in"))
	_overlay = _button(_art("map"), "Show on the map: wear, power, rooms, light at night (O)", "overlay")
	_overlay.toggle_mode = true
	_view_row.add_child(_overlay)
	_view_row.add_child(_button(_art("graphs"), "Graphs  (G)", "graphs"))


func _build_tool_row() -> void:
	_tool_row = _row()
	for id in CATALOGUE.TOOLS:
		var b := _button(_art(id), "%s  (%s)" % [tr(CATALOGUE.SHORT_NAMES[id]), CATALOGUE.TOOL_KEYS[id]], "")
		b.toggle_mode = true
		var tool: String = id
		b.pressed.connect(func(): tool_picked.emit("" if _selected == tool else tool))
		_hovers(b, tool)
		_tools[id] = b
		_tool_row.add_child(b)
	_turn = _button(_art("rotate"), "Turn the building (R)", "rotate")
	_undo = _button(_art("undo"), "Take back the last thing you built today (Ctrl+Z), money back", "undo")
	for b in [_turn, _undo]:
		b.disabled = true
		_tool_row.add_child(b)


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	add_child(row)
	return row


func _art(id: String) -> Texture2D:
	return SMALL.from(CATALOGUE.tool_art(id), 21, 25)


func _button(icon: Texture2D, tip: String, act: String) -> Button:
	var b := Button.new()
	b.icon = icon
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.3))
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", T.box("thin_raised", T.FACE, Vector4(1, 1, 1, 1)))
	b.add_theme_stylebox_override("hover", T.box("thin_raised", T.LIGHT, Vector4(1, 1, 1, 1)))
	b.add_theme_stylebox_override("disabled", T.box("thin_raised", T.FACE, Vector4(1, 1, 1, 1)))
	b.add_theme_stylebox_override("pressed", T.box("well", Color8(214, 214, 214), Vector4(2, 2, 0, 0)))
	b.add_theme_stylebox_override("hover_pressed", T.box("well", Color8(214, 214, 214), Vector4(2, 2, 0, 0)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if act != "":
		b.pressed.connect(func(): action.emit(act))
	return b


## The land tool only while the camp has land to buy.
func show_plot(has: bool) -> void:
	(_tools["plot"] as Button).visible = has


func show_overlay(on: bool, tip: String) -> void:
	_overlay.set_pressed_no_signal(on)
	_overlay.tooltip_text = tip


func show_selected(tool: String, turns: bool) -> void:
	_selected = tool
	_turn.disabled = not turns
	for k in _tools:
		(_tools[k] as Button).set_pressed_no_signal(k == tool)
	redraw()


## At night it is only looked at.
func set_night(n: bool) -> void:
	_night = n
	for k in _tools:
		(_tools[k] as Button).disabled = n
	_cards.modulate = Color(0.55, 0.56, 0.62) if n else Color.WHITE


# ── the tabs ─────────────────────────────────────────────────────────────────

func _build_tabs() -> void:
	_tabs = _row()
	_tabs.add_theme_constant_override("separation", 0)
	for i in CATALOGUE.CATEGORIES.size():
		var cat: Dictionary = CATALOGUE.CATEGORIES[i]
		var cid: String = cat["id"]
		var tab := Control.new()
		tab.name = cid
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.tooltip_text = "%s  (F%d)" % [tr(str(cat["label"])), i + 1]
		tab.set_meta("icon", SMALL.of(str(cat["icon"]), 22, 26))
		tab.draw.connect(_draw_tab.bind(tab, cid))
		tab.mouse_entered.connect(func():
			tab.set_meta("hover", true)
			tab.queue_redraw())
		tab.mouse_exited.connect(func():
			tab.set_meta("hover", false)
			tab.queue_redraw())
		tab.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				open(cid))
		_tabs.add_child(tab)


func _draw_tab(tab: Control, cid: String) -> void:
	var on := cid == active
	var r := Rect2(Vector2(0, 0 if on else 3), Vector2(tab.size.x, tab.size.y + (3 if on else -3)))
	tab.draw_style_box(T.box("raised", T.TITLE_B if on else (T.LIGHT if tab.get_meta("hover", false) else T.FACE), Vector4.ZERO), r)
	var icon: Texture2D = tab.get_meta("icon")
	if icon != null:
		tab.draw_texture(icon, (r.position + (Vector2(r.size.x, tab.size.y - r.position.y) - icon.get_size()) * 0.5).floor())
	# Something in it that opened and nobody has picked yet.
	for cat in CATALOGUE.CATEGORIES:
		if cat["id"] == cid and (cat["items"] as Array).any(func(t): return _host.is_new(str(t))):
			tab.draw_rect(Rect2(tab.size.x - 10, r.position.y + 3, 6, 6), Color8(200, 24, 24))
			tab.draw_rect(Rect2(tab.size.x - 10, r.position.y + 3, 6, 1), Color8(255, 120, 110))


func _draw_head() -> void:
	var s := _head.size
	_head.draw_rect(Rect2(Vector2.ZERO, s), T.TITLE_B)
	for i in 8:
		_head.draw_rect(Rect2(floorf(s.x * i / 8.0), 0, ceilf(s.x / 8.0), s.y), T.TITLE_B.lerp(T.TITLE_A, float(i) / 7.0))
	for cat in CATALOGUE.CATEGORIES:
		if cat["id"] == active:
			_head.draw_string(T.FONT_BOLD, Vector2(5, 11), tr(str(cat["label"])), HORIZONTAL_ALIGNMENT_LEFT, s.x - 60, T.FONT_SIZE, T.WHITE)
	if _pages > 1:
		_head.draw_string(T.FONT_BOLD, Vector2(s.x - 54, 11), "<", HORIZONTAL_ALIGNMENT_CENTER, 14, T.FONT_SIZE, T.WHITE if _page > 0 else T.SHADOW)
		_head.draw_string(T.FONT, Vector2(s.x - 40, 11), "%d/%d" % [_page + 1, _pages], HORIZONTAL_ALIGNMENT_CENTER, 24, T.FONT_SIZE, T.WHITE)
		_head.draw_string(T.FONT_BOLD, Vector2(s.x - 16, 11), ">", HORIZONTAL_ALIGNMENT_CENTER, 14, T.FONT_SIZE, T.WHITE if _page < _pages - 1 else T.SHADOW)


## The tab a thing is on, turned to its page.
func show_type(type: String) -> void:
	for cat in CATALOGUE.CATEGORIES:
		if (cat["items"] as Array).has(type):
			open(str(cat["id"]))
			var at := _on_offer().find(type)
			if at >= 0 and at / (COLS * ROWS) != _page:
				_page = at / (COLS * ROWS)
				_fill()


## A tab with more in it than the palette takes has pages; its heading turns them.
func _on_head_input(e: InputEvent) -> void:
	if _pages < 2 or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var x: float = e.position.x
	if x >= _head.size.x - 58:
		_turn_page(-1 if x < _head.size.x - 28 else 1)


func _turn_page(step: int) -> void:
	if _page + step < 0 or _page + step >= _pages:
		return
	_page += step
	_host.ui_sound("card")
	_fill()


func open(cid: String) -> void:
	if cid == active or not CATALOGUE.CATEGORIES.any(func(c): return c["id"] == cid):
		return
	if active != "":
		_host.ui_sound("card")
	active = cid
	_page = 0
	_fill()


# ── the catalogue ────────────────────────────────────────────────────────────

func cards() -> Array:
	return _cards.get_children().filter(func(c): return not c.is_queued_for_deletion())


## What the open tab sells today.
func _on_offer() -> Array:
	for cat in CATALOGUE.CATEGORIES:
		if cat["id"] == active:
			return (cat["items"] as Array).filter(func(t): return _host.offered(str(t)))
	return []


func _fill() -> void:
	for c in _cards.get_children():
		c.queue_free()
	_hover = ""
	var items := _on_offer()
	_filled = items
	var per := COLS * ROWS
	_pages = maxi(1, ceili(float(items.size()) / per))
	_page = clampi(_page, 0, _pages - 1)
	for t in items.slice(_page * per, (_page + 1) * per):
		_cards.add_child(_make_card(str(t)))
	_place_cards()
	for tab in _tabs.get_children():
		tab.queue_redraw()
	_head.queue_redraw()
	_info.queue_redraw()


## How a tab of `n` things is laid out: columns and the cards' height.
func _shape(n: int) -> Vector2i:
	var cols := 1 if n <= ROWS else COLS
	var rows := clampi(ceili(float(n) / cols), 3, ROWS)
	return Vector2i(cols, int(minf(CARD_MAX_H, floorf((_cards.size.y - GAP * (rows - 1)) / rows))))


## The room a card has for its picture.
func _pic_box(shape := Vector2i(_cols, _card_h)) -> Vector2i:
	return Vector2i(58, shape.y - 8) if shape.x == 1 else Vector2i(42, shape.y - 19)


func _place_cards() -> void:
	var all := cards()
	var shape := _shape(_filled.size())
	_cols = shape.x
	_card_h = shape.y
	var w := floorf((_cards.size.x - GAP * (_cols - 1)) / _cols)
	for i in all.size():
		all[i].position = Vector2((i % _cols) * (w + GAP), (i / _cols) * (_card_h + GAP))
		all[i].size = Vector2(w, _card_h)
		all[i].queue_redraw()


func _make_card(type: String) -> Control:
	var c := Control.new()
	c.name = type
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.tooltip_text = str(CATALOGUE.BLURBS.get(type, ""))
	_hovers(c, type)
	c.draw.connect(_draw_card.bind(c, type))
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			tool_picked.emit("" if _selected == type else type))
	return c


func _hovers(c: Control, type: String) -> void:
	c.mouse_entered.connect(func():
		_hover = type
		c.queue_redraw()
		_info.queue_redraw())
	c.mouse_exited.connect(func():
		if _hover == type:
			_hover = ""
		c.queue_redraw()
		_info.queue_redraw())


## A tab of up to four has wide cards, one under another: the picture, and beside it the
## name, the price and what it gives. A fuller one has them two to a row: the name on top,
## the picture under it, the price at its right. One that is still locked says how many
## guests it waits for instead.
func _draw_card(c: Control, type: String) -> void:
	var on := _selected == type
	var s := c.size
	c.draw_style_box(T.box("pressed" if on else "raised", Color8(255, 244, 196) if on else (T.LIGHT if _hover == type else T.FACE), Vector4.ZERO), Rect2(Vector2.ZERO, s))
	var o := Vector2.ONE if on else Vector2.ZERO
	var lock: Dictionary = _host.locked(type)
	var shut := not lock.is_empty()
	var opening := 1.0 if shut else _opening(type)
	var wide := _cols == 1
	var box := _pic_box()
	var pic_w := box.x
	if not wide and not shut:
		# The price stands beside the picture, not over it.
		pic_w = mini(pic_w, int(s.x - 11 - T.FONT.get_string_size(LANG.money("$%d" % _host.cost(type)), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x))
	var pic := SMALL.from(_host.item_icon(type), box.y, pic_w)
	if pic != null:
		var at := Vector2(4 + (box.x - pic.get_width()) * 0.5, (s.y - pic.get_height()) * 0.5) if wide else Vector2(4, s.y - 4 - pic.get_height())
		c.draw_texture(pic, (at + o).floor(), Color(1, 1, 1, 0.4 if shut else 0.4 + 0.6 * opening))
	var name_ink := T.TEXT_DISABLED if shut else T.TEXT
	var cost: int = _host.cost(type)
	var word := ""
	var ink := AMBER
	if lock.has("registered"):
		word = tr("Registered")
	elif shut:
		word = LANG.f("%d guests", int(lock["guests"]))
	else:
		word = LANG.money("$%d" % cost)
		ink = T.TEXT if _money >= cost else NO_MONEY
	var tag_at := Vector2(s.x - 5, s.y - 18)
	if wide:
		var x := 10.0 + box.x
		var step := floorf((s.y - 4.0) / 3.0)
		c.draw_string(T.FONT_BOLD, Vector2(x, step) + o, _name(type, s.x - x - 4), HORIZONTAL_ALIGNMENT_LEFT, s.x - x - 4, T.FONT_SIZE, name_ink)
		c.draw_string(T.FONT_BOLD if shut else T.FONT, Vector2(x, step * 2.0) + o, word, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, ink)
		var under := tr("copies only") if lock.has("registered") else (tr("in the camp") if shut else stat_line(type, s.x - x - 4))
		c.draw_string(T.FONT, Vector2(x, step * 3.0) + o, under, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.TEXT_DISABLED if shut else STATS)
		tag_at.y = 17
	else:
		c.draw_string(T.FONT_BOLD, Vector2(5, 13) + o, _name(type, s.x - 9), HORIZONTAL_ALIGNMENT_LEFT, s.x - 9, T.FONT_SIZE, name_ink)
		_right(c, T.FONT_BOLD if shut else T.FONT, word, s.y - 6, ink, o)
	if (shut or opening < 1.0) and _padlock != null:
		# It springs and drops out of the card when the camp has grown to it.
		var drop := 0.0 if shut or opening < 0.25 else pow((opening - 0.25) / 0.75, 2.0) * 50.0
		var hop := 0.0 if shut else -4.0 * sin(clampf(opening / 0.25, 0.0, 1.0) * PI)
		c.draw_texture(_padlock, (Vector2(s.x - 21, 5) if wide else Vector2(9, s.y - 22)).floor() + Vector2(0, floorf(hop + drop)), Color(1, 1, 1, 1.0 if shut else 1.0 - maxf(0.0, opening - 0.7) / 0.3))
	elif not shut and _host.is_new(type):
		# NEW, as the tycoons of the time put it on a new ride's button, till it is picked.
		var tag := tr("NEW")
		var tw := T.FONT_BOLD.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x
		var r := Rect2(tag_at - Vector2(tw + 6, 13), Vector2(tw + 6, 13))
		c.draw_rect(r, Color8(200, 24, 24))
		c.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color8(255, 120, 110))
		c.draw_string(T.FONT_BOLD, r.position + Vector2(3, 11), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.WHITE)


## The shortest name where the short one is too long for the card.
func _name(type: String, w: float) -> String:
	var n := tr(str(CATALOGUE.SHORT_NAMES.get(type, type)))
	if CATALOGUE.TINY_NAMES.has(type) and T.FONT_BOLD.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x > w:
		n = tr(str(CATALOGUE.TINY_NAMES[type]), "tiny")
	return n


## Words set against the card's right edge, a rim of its face round them (a wide building's
## picture runs under the price).
func _right(c: Control, f: Font, text: String, y: float, ink: Color, o: Vector2) -> void:
	var at := Vector2(c.size.x - 5 - f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x, y) + o
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		c.draw_string(f, at + d, text, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.FACE)
	c.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, ink)


## These have just opened (the blueprints' window was put away): their padlocks drop.
func unlock(types: Array) -> void:
	for t in types:
		_unlock_from[str(t)] = -1
	redraw()


## How far a card's lock has come off, 0..1 in steps of a twelfth of a second.
func _opening(type: String) -> float:
	if not _unlock_from.has(type):
		return 1.0
	var now := Time.get_ticks_msec()
	if int(_unlock_from[type]) == -1:
		_unlock_from[type] = now
	var k := float(now - int(_unlock_from[type])) / (UNLOCK_SEC * 1000.0)
	if k >= 1.0:
		_unlock_from.erase(type)
		return 1.0
	return floorf(k * UNLOCK_SEC * 12.0) / (UNLOCK_SEC * 12.0)


# ── what it is ───────────────────────────────────────────────────────────────

## The thing under the pointer, else the one in hand, else the camp's beds.
func _draw_info() -> void:
	var s := _info.size
	_info.draw_style_box(T.box("well", T.FACE, Vector4.ZERO), Rect2(Vector2.ZERO, s))
	var type := _hover if _hover != "" else _selected
	if type == "":
		_line(tr("Beds taken"), "%d / %d" % [maxi(0, _beds.x), maxi(0, _beds.y)], T.TEXT)
		if _beds.y > 0:
			var bar := Rect2(6, 20, s.x - 12, 8)
			_info.draw_rect(bar, Color8(150, 150, 150))
			_info.draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * clampf(float(_beds.x) / _beds.y, 0.0, 1.0)), bar.size.y)), T.NAVY)
		return
	var cost: int = _host.cost(type)
	_line(tr(str(CATALOGUE.SHORT_NAMES.get(type, type))), LANG.money("$%d" % cost) if cost > 0 else "", Color8(0, 110, 0) if _money >= cost else NO_MONEY)
	var lock: Dictionary = _host.locked(type)
	var stands: int = _host.standing(type)
	var have := LANG.f("%d in the camp", stands) if stands > 0 else ""
	var have_w := T.FONT.get_string_size(have, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x
	var under := stat_line(type, s.x - 20.0 - have_w)
	if lock.has("guests"):
		under = LANG.f("%d guests", int(lock["guests"])) + " " + tr("in the camp")
	elif lock.has("registered"):
		under = tr("Registered") + " " + tr("copies only")
	elif type == "demolish":
		under = tr("Trees: free")
	_info.draw_string(T.FONT, Vector2(6, 27), under, HORIZONTAL_ALIGNMENT_LEFT, s.x - 12, T.FONT_SIZE, AMBER if not lock.is_empty() else STATS)
	if lock.is_empty():
		_info.draw_string(T.FONT, Vector2(s.x - have_w - 6, 27), have, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.TEXT)


func _line(left: String, right: String, ink: Color) -> void:
	var w := T.FONT_BOLD.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x
	_info.draw_string(T.FONT_BOLD, Vector2(6, 14), left, HORIZONTAL_ALIGNMENT_LEFT, _info.size.x - w - 18, T.FONT_SIZE, T.TEXT)
	_info.draw_string(T.FONT_BOLD, Vector2(_info.size.x - w - 6, 14), right, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, ink)


## What a thing gives and takes: what a business fills (the most first), beds, power, size.
func stat_line(type: String, w := W - 20.0) -> String:
	var def = INSTANCE.core(self).registry.get_def(StringName(type)) if INSTANCE.core(self).registry != null else null
	if def == null:
		return ""
	var bits: Array = []
	if BusinessRules.is_business(type):
		var fills: Array = []
		for need in def.guest_services:
			if float(def.guest_services[need]) >= 20.0:
				fills.append([float(def.guest_services[need]), {"hunger": "food", "thirst": "drink", "fun": "fun", "hygiene": "wash"}.get(str(need), str(need))])
		fills.sort_custom(func(a, b) -> bool: return float(a[0]) > float(b[0]))
		for f in fills:
			bits.append(tr(str(f[1])))
	if int(def.capacity) > 0:
		bits.append(LANG.f("%d bed%s", [int(def.capacity), "" if int(def.capacity) == 1 else "s"]))
	if int(def.power_use) > 0:
		bits.append(tr("power"))
	if def.footprint != Vector2i.ONE:
		bits.append("%dx%d" % [def.footprint.x, def.footprint.y])
	# The last ones dropped where they do not fit, never a word cut off.
	while bits.size() > 1 and T.FONT.get_string_size(", ".join(bits), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x > w:
		bits.pop_back()
	return ", ".join(bits)


func redraw() -> void:
	for c in cards():
		c.queue_redraw()
	for tab in _tabs.get_children():
		tab.queue_redraw()
	_info.queue_redraw()


## Twice a second and with every payment: what can be afforded, the beds.
func refresh(day: int, money: int, beds: Vector2i, undo: bool) -> void:
	cash.day = day
	_undo.disabled = not undo or _night
	if _on_offer() != _filled:
		_fill()
	if money == _money and beds == _beds:
		return
	_money = money
	_beds = beds
	redraw()


func tick(delta: float) -> void:
	cash.roll(delta, INSTANCE.core(self).get_money())
	if not _unlock_from.is_empty() and cards().any(func(c): return _unlock_from.has(str(c.name))):
		redraw()
	_warm_one()


## Every thing's picture from its four sides made small ahead, one a frame (a tab opened for
## the first time stood still while its pictures were scaled).
func _warm_one() -> void:
	if _warm.is_empty() or _cards.size.y <= 0.0:
		return
	var w: Array = _warm.pop_back()
	var box := _pic_box(_shape(int(w[2])))
	SMALL.from(_host.item_icon(w[0], w[1]), box.y, box.x)


