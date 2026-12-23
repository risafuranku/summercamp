extends Control

## "Okna CE" (Richard 24. 11., docs/player.md "PDA se stylusem"): the palmtop's own little
## system on its grey-green STN screen, in the spirit of the office's Okna 98: a title bar with
## the time, the bar at the bottom with the window logo (the home screen, Grok's 1-bit pictures,
## tools/artgen/pda_art.py) and since 22. 12. a key for each app, one tap from any of them to
## any other, how much is new at its corner. One app at a time; each draws itself with the
## helpers here (scripts/pda/apps/*.gd).
##
## Drawn in the screen's own pixels (`lcd`: 126 x 162 at 720p, 112 x 144 at 1080p:
## scripts/pda/pda.gd scales the node by whole pixels); the stylus is the mouse. At night the
## backlight is on (`lit` 0..1). Nothing animates while nothing changes: the node redraws on a
## change, a blink or an app's own clock (`wants_tick`).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const SHAPES = preload("res://scripts/ui/retro_ui_shapes.gd")
const ICONS := "res://assets/textury/pda/icons.png"
const ICON := 32
const LOGO := "res://assets/textury/pda/logo.png"
const GLYPHS := preload("res://scripts/pda/glyphs.gd")
const FONT: FontFile = preload("res://assets/fonts/tiny5.fnt")
const FONT_SIZE := 8
const LINE := 9
## The STN glass, unlit and backlit, and its ink (a 1998 palmtop: dark grey-green letters).
const GLASS := Color8(150, 163, 116)
const GLASS_LIT := Color8(128, 196, 118)
const INK := Color8(30, 38, 22)
const INK_LIT := Color8(16, 44, 20)
const BAR_H := 11
const TASK_H := 15
const BLINK_SEC := 0.5

## The apps in the order of their icons on the sheet.
const APPS := [
	["map", "Site plan", "res://scripts/pda/apps/map_app.gd"],
	["inbox", "Messages", "res://scripts/pda/apps/inbox_app.gd"],
	["tasks", "Tasks", "res://scripts/pda/apps/tasks_app.gd"],
	["clock", "Clock", "res://scripts/pda/apps/clock_app.gd"],
	["snake", "Snake", "res://scripts/pda/apps/snake_app.gd"],
]
## And of their keys in the bar: what is asked for most first.
const KEYS := ["tasks", "map", "inbox", "clock", "snake"]

var main: Node
var guide := preload("res://scripts/pda/field_guide.gd").new()
## The screen's size in its own pixels.
var lcd := Vector2i(126, 162)
## 0 the glass as it is, 1 the backlight full on.
var lit := 0.0
## The app on the screen ("" the home screen).
var app := ""
## The app it was opened from.
var from := ""
var _apps: Dictionary = {}
var _icons: Texture2D
var _glyphs: Texture2D
var _logo: Texture2D
var _hits: Array = []
var _down := ""
var _hover := ""
var _blink_t := 0.0
var _map_t := 0.0
var _blink_on := true
var _sounds: Callable = Callable()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	if ResourceLoader.exists(ICONS):
		_icons = load(ICONS)
	if ResourceLoader.exists(LOGO):
		_logo = load(LOGO)
	if ResourceLoader.exists(GLYPHS.SHEET):
		_glyphs = load(GLYPHS.SHEET)
	for a in APPS:
		var inst = load(str(a[2])).new()
		inst.os = self
		_apps[str(a[0])] = inst


## `play(name)`: the device's clicks and beeps (pda.gd).
func set_sounds(play: Callable) -> void:
	_sounds = play


func play(sound: String) -> void:
	if _sounds.is_valid():
		_sounds.call(sound)


func app_node(id: String):
	return _apps.get(id, null)


func open_app(id: String) -> void:
	if app != "" and app != id and _apps.has(app):
		_apps[app].closed()
	from = app
	app = id if _apps.has(id) else ""
	if app != "":
		_apps[app].opened()
	queue_redraw()


func go_home() -> void:
	if app != "" and _apps.has(app):
		_apps[app].closed()
	app = ""
	queue_redraw()


## Up in the hand (pda.gd): on what is new, else where it was left; the jobs the first time.
func raised() -> void:
	if _apps["tasks"].unread() > 0:
		open_app("tasks")
	elif _apps["inbox"].unread() > 0:
		open_app("inbox")
	elif app in ["", "tasks", "inbox"]:
		open_app("tasks" if app == "" else app)


## Back in the pocket.
func lowered() -> void:
	if app != "":
		_apps[app].closed()


## All that is new: the jobs and the messages, one that is both once.
func unread() -> int:
	return _apps["tasks"].unread() + _apps["inbox"].unread()


## Each frame while the device is up (pda.gd): the blink, the app's own clock.
func tick(delta: float) -> void:
	_blink_t += delta
	if _blink_t >= BLINK_SEC:
		_blink_t = 0.0
		_blink_on = not _blink_on
		queue_redraw()
	if app == "map":
		_map_t += delta
		if _map_t >= 2.0:
			_map_t = 0.0
			_apps[app]._survey()
	if app != "" and _apps[app].wants_tick():
		_apps[app].tick(delta)
		queue_redraw()


func blink() -> bool:
	return _blink_on


# ── colours ──────────────────────────────────────────────────────────────────

func glass() -> Color:
	return GLASS.lerp(GLASS_LIT, lit)


func ink() -> Color:
	return INK.lerp(INK_LIT, lit)


## The ink at half: what is greyed out, the grid of a page.
func mid() -> Color:
	return glass().lerp(ink(), 0.45)


## The quieter writing: still read at a glance, by day too.
func dim() -> Color:
	return glass().lerp(ink(), 0.68)


# ── drawing helpers (the apps draw with these) ───────────────────────────────

func text(x: float, y_top: float, s: String, col := Color(0, 0, 0, 0)) -> void:
	draw_string(FONT, Vector2(roundf(x), roundf(y_top) + 7.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, ink() if col.a <= 0.0 else col)


func text_w(s: String) -> float:
	return FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


## `s` in `r`, centred.
func text_c(r: Rect2, s: String, col := Color(0, 0, 0, 0)) -> void:
	text(r.position.x + floorf((r.size.x - text_w(s)) * 0.5), r.position.y + floorf((r.size.y - 8.0) * 0.5), s, col)


func text_r(x_right: float, y_top: float, s: String, col := Color(0, 0, 0, 0)) -> void:
	text(x_right - text_w(s), y_top, s, col)


## `s` cut to `width` with "..." when it does not fit.
func clip(s: String, width: float) -> String:
	if text_w(s) <= width:
		return s
	var out := s
	while out.length() > 1 and text_w(out + "..") > width:
		out = out.left(out.length() - 1)
	return out + ".."


## `s` in lines of at most `width` (words kept whole where they fit).
## Keep a price and its unit together on the narrow glass. Width is
## still measured with the PDA font, including normal thousands spaces.
func _words(para: String) -> PackedStringArray:
	var words := para.split(" ")
	if " Kč" not in para:
		return words
	var i := 1
	while i < words.size():
		if words[i].rstrip(".,!?)") == "Kč" and words[i - 1].is_valid_int():
			while i > 1 and words[i - 1].length() == 3 and words[i - 2].is_valid_int():
				words[i - 1] += " " + words[i]
				words.remove_at(i)
				i -= 1
			words[i - 1] += " " + words[i]
			words.remove_at(i)
		else:
			i += 1
	return words


## (`first`: the room on the first line, with a number standing at its end.)
func wrap(s: String, width: float, first := 0.0) -> Array:
	var lines: Array = []
	var top := first if first > 0.0 else width
	for para in s.split("\n"):
		var line := ""
		for word: String in _words(para):
			var cand := word if line == "" else line + " " + word
			if text_w(cand) <= (top if lines.is_empty() else width):
				line = cand
				continue
			if line != "":
				lines.append(line)
			line = word
			while text_w(line) > (top if lines.is_empty() else width) and line.length() > 1:
				var cut := line.length() - 1
				while cut > 1 and text_w(line.left(cut)) > (top if lines.is_empty() else width):
					cut -= 1
				lines.append(line.left(cut))
				line = line.substr(cut)
		lines.append(line)
	return lines


## `s` in at most `most` lines, the last cut short when there is more.
func lines(s: String, width: float, most: int, first := 0.0) -> Array:
	# (`self`: a bare wrap() is Godot's own, for numbers.)
	var out: Array = self.wrap(s, width, first)
	if out.size() <= most:
		return out
	var end := " ".join(PackedStringArray(out.slice(most - 1)))
	out.resize(most - 1)
	out.append(clip(end, first if most == 1 and first > 0.0 else width))
	return out


func frame(r: Rect2, col := Color(0, 0, 0, 0)) -> void:
	draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), ink() if col.a <= 0.0 else col, false, 1.0)


func fill(r: Rect2, col := Color(0, 0, 0, 0)) -> void:
	draw_rect(r, ink() if col.a <= 0.0 else col)


func hline(x0: float, x1: float, y: float, col := Color(0, 0, 0, 0)) -> void:
	fill(Rect2(x0, y, x1 - x0, 1), col)


## A button: framed, its label inverted while the stylus is down on it; greyed when it
## cannot be pressed.
func button(r: Rect2, label: String, id: String, enabled := true) -> void:
	var pressed := enabled and _down == id and _hover == id
	# (Their corners a pixel round, as every highlight's: Richard 24. 11.)
	if pressed:
		SHAPES.round1_fill(self, r, 1.0, ink())
		text_c(r, label, glass())
	else:
		SHAPES.round1_edge(self, r, 1.0, ink() if enabled else mid())
		text_c(r, label, ink() if enabled else mid())
	if enabled:
		hit(id, r)


## A square key with a mark on it, dark while it is the one chosen.
func key_button(r: Rect2, mark: String, id: String, on := false) -> void:
	var dark := on or (_down == id and _hover == id)
	if dark:
		SHAPES.round1_fill(self, r, 1.0, ink())
	else:
		SHAPES.round1_edge(self, r, 1.0, ink())
	glyph(mark, r.position + ((r.size - Vector2.ONE * GLYPHS.SIZE) * 0.5).floor(), glass() if dark else ink())
	hit(id, r)


## The arrows under a list with more than one page.
func pager(r: Rect2, page: int, count: int) -> void:
	button(Rect2(r.position.x + 2, r.position.y, 22, r.size.y), "<", "prev", page > 0)
	button(Rect2(r.end.x - 24, r.position.y, 22, r.size.y), ">", "next", page < count - 1)
	text_c(Rect2(r.position.x + 24, r.position.y, r.size.x - 48, r.size.y), "%d / %d" % [page + 1, count], dim())


func hit(id: String, r: Rect2) -> void:
	_hits.append([id, r])


## Icon `i` of the sheet at `at` (its top left), in the ink.
func icon(i: int, at: Vector2) -> void:
	if _icons == null:
		return
	draw_texture_rect_region(_icons, Rect2(at, Vector2(ICON, ICON)), Rect2(i * ICON, 0, ICON, ICON), ink())


## One of the little marks (glyphs.gd), its top left at `at`.
func glyph(kind: String, at: Vector2, col := Color(0, 0, 0, 0)) -> void:
	if _glyphs == null:
		return
	var n := GLYPHS.SIZE
	draw_texture_rect_region(_glyphs, Rect2(at, Vector2(n, n)), Rect2(GLYPHS.index(kind) * n, 0, n, n), ink() if col.a <= 0.0 else col)


## The work area between the title bar and the task bar.
func work() -> Rect2:
	return Rect2(0, BAR_H, lcd.x, lcd.y - BAR_H - TASK_H)


# ── the screen ───────────────────────────────────────────────────────────────

func _draw() -> void:
	_hits.clear()
	fill(Rect2(Vector2.ZERO, Vector2(lcd)), glass())
	if app == "":
		_draw_home(work())
	else:
		_apps[app].draw(work())
	# The bars over it: a map may run under them.
	var title := "Okna CE"
	if app != "":
		title = _apps[app].title()
		if title == "":
			title = tr(_app_name(app))
	fill(Rect2(0, 0, lcd.x, BAR_H))
	var t := clock_text()
	text(3, 2, clip(title, lcd.x - text_w(t) - 9), glass())
	text_r(lcd.x - 3, 2, t, glass())
	_draw_keys()


## Home and the apps, the open one dark, how much is new in the first two of the lists.
func _draw_keys() -> void:
	var y := lcd.y - TASK_H
	fill(Rect2(0, y, lcd.x, TASK_H), glass())
	hline(0, lcd.x, y)
	var step := float(lcd.x) / float(KEYS.size() + 1)
	for i in KEYS.size() + 1:
		var id := "home" if i == 0 else "app:" + str(KEYS[i - 1])
		var x := floorf(step * i)
		var r := Rect2(x, y + 1, floorf(step * (i + 1)) - x, TASK_H - 1)
		var on := app == ("" if i == 0 else str(KEYS[i - 1]))
		if on:
			fill(r)
		elif _down == id and _hover == id:
			fill(r, mid())
		var col := glass() if on else ink()
		var news: int = _apps[KEYS[i - 1]].unread() if i > 0 and _apps[KEYS[i - 1]].has_method("unread") else 0
		var at := r.position + ((r.size - Vector2.ONE * GLYPHS.SIZE) * 0.5).floor()
		if news > 0:
			at.x = r.position.x + 1
			text(at.x + GLYPHS.SIZE + 1, r.position.y, str(news) if news < 10 else "+", col)
		if i > 0:
			glyph(str(KEYS[i - 1]), at, col)
		elif _logo != null:
			draw_texture_rect(_logo, Rect2(r.position + ((r.size - Vector2(12, 9)) * 0.5).floor(), Vector2(12, 9)), false, col)
		hit(id, r)


func _draw_home(r: Rect2) -> void:
	var cols := maxi(2, int(r.size.x / 37.0))
	var cw := floorf(r.size.x / float(cols))
	var ch := float(ICON + LINE + 6)
	var top := r.position.y + floorf((r.size.y - ch * ceilf(float(APPS.size()) / cols)) * 0.5) + 3
	for i in APPS.size():
		var id := str(APPS[i][0])
		var cell := Rect2(r.position.x + float(i % cols) * cw, top + float(i / cols) * ch, cw, ch)
		var at := Vector2(cell.position.x + floorf((cw - ICON) * 0.5), cell.position.y)
		var pressed := _down == "app:" + id and _hover == "app:" + id
		if pressed:
			fill(Rect2(at - Vector2(2, 2), Vector2(ICON + 4, ICON + 4)))
			if _icons != null:
				draw_texture_rect_region(_icons, Rect2(at, Vector2(ICON, ICON)), Rect2(i * ICON, 0, ICON, ICON), glass())
		else:
			icon(i, at)
		var label := clip(tr(str(APPS[i][1])), cw - 2)
		text_c(Rect2(cell.position.x, at.y + ICON + 1, cw, LINE), label)
		if _apps[id].has_method("unread"):
			var n: int = _apps[id].unread()
			if n > 0:
				var s := "%d" % n
				var b := Rect2(at.x + ICON - text_w(s) - 1, at.y - 2, text_w(s) + 4, LINE)
				fill(b)
				text(b.position.x + 2, b.position.y, s, glass())
		hit("app:" + id, Rect2(cell.position.x, cell.position.y - 2, cw, ch))


func _app_name(id: String) -> String:
	for a in APPS:
		if str(a[0]) == id:
			return str(a[1])
	return id


## The minute of the day, the one the camp and the status bar go by.
func minute_of_day() -> int:
	return posmod(int(float(main.get("_time_of_day_hours")) * 60.0), 1440) if main != null else 0


func day() -> int:
	return maxi(1, int(main.get("_day_index"))) if main != null else 1


## The camp's clock as the office's has it ("21:07").
func clock_text() -> String:
	return "%02d:%02d" % [minute_of_day() / 60, minute_of_day() % 60] if main != null else "--:--"


func metres_to(there: Vector3) -> int:
	var way: Vector3 = there - main._player.global_position
	return roundi(Vector2(way.x, way.z).length())


# ── the stylus ───────────────────────────────────────────────────────────────

## The stylus down on the glass.
func is_pressed() -> bool:
	return _down != ""


func pointer_left() -> void:
	if _hover != "":
		_hover = ""
		queue_redraw()


## The mouse over the glass, in the glass's own pixels (pda.gd).
func stylus(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if mm != null:
		var h := _hit_at(mm.position)
		if h != _hover:
			_hover = h
			queue_redraw()
		if app != "" and _apps[app].has_method("drag") and _down != "":
			_apps[app].drag(mm.position)
		return
	if mb == null:
		return
	if mb.pressed and app != "" and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if _apps[app].has_method("wheel"):
			_apps[app].wheel(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1, mb.position)
			queue_redraw()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_down = _hit_at(mb.position)
		_hover = _down
		if _down == "paper" and app == "map":
			_apps[app].start_drag(mb.position)
		play("tap")
		if _down == "" and app != "":
			_apps[app].tap(mb.position)
		queue_redraw()
		return
	var id := _hit_at(mb.position)
	var was := _down
	if was == "paper" and app == "map":
		# Fast drags may deliver no motion event between the two clicks.
		_apps[app].drag(mb.position)
	_down = ""
	queue_redraw()
	if id == "" or id != was:
		return
	if id == "home":
		go_home()
	elif id.begins_with("app:"):
		open_app(id.substr(4))
	elif app != "":
		_apps[app].press(id)


func _hit_at(p: Vector2) -> String:
	for i in range(_hits.size() - 1, -1, -1):
		if (_hits[i][1] as Rect2).has_point(p):
			return str(_hits[i][0])
	return ""


## Keys while the device is up (the snake's arrows): the app's, if it wants them.
func key(event: InputEventKey) -> bool:
	if app != "" and _apps[app].has_method("key"):
		return bool(_apps[app].key(event))
	return false
