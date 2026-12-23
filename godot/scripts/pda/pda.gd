extends CanvasLayer

## The warden's palmtop (Richard 24. 11., docs/player.md "PDA se stylusem"; instead of the TAB
## site plan and the belt pager): held up in the left hand while TAB is (with the bag: it
## comes and goes with it, scripts/ui/inventory.gd sets `force_open`), its stylus the mouse,
## you walk slower, the camp goes on. Its system and apps are scripts/pda/pda_os.gd and
## scripts/pda/apps/. A message (hud_manager.push_pager -> `notify`) with the PDA away stands
## in the corner until you look (pocket_mark.gd); one that wants something of you also hums
## once in your pocket. Taking it out has no sound of its own, the bag it comes with brushes
## (Richard 23. 12.: the rattling buzz and the snap of its cover were annoying). At night its
## backlight is on.
##
## The hand is a picture (tools/artgen/pda_art.py; since 22. 12. the short device, Richard:
## "zvedly pda hrozne velky"), drawn at the HUD's whole pixel scale; the screen in it is SCREEN.
## It is held low in the left corner: the status bar stays readable over the wrist, the middle
## of the view stays free. The bag opens on the right of the screen with it (inventory._origin).

const INSTANCE = preload("res://scripts/instance/instance.gd")
## hud_manager.gd's STATUS_WARN: from here on a message wants something of you.
const WARN := 2
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const OS_SCRIPT = preload("res://scripts/pda/pda_os.gd")
const HAND_TEX := "res://assets/textury/hands/pda.png"
const MARK := preload("res://scripts/pda/pocket_mark.gd")
const HANDS = preload("res://scripts/ui/hands.gd")
## The glass in the hand's picture and the device's top edge (tools/artgen/pda_art.py prints both).
const SCREEN := Rect2(151, 86, 84, 108)
const DEVICE_TOP := 69.0
## The backlight on the plastic and the fingers (Richard 22. 12.: at night only the glowing
## screen and the hand faintly in its light, more of it under a lamp): the colour right at the
## glass, and how many of the picture's pixels it reaches.
const GLOW := Color(0.17, 0.33, 0.15)
const GLOW_REACH := 74.0
## The place's light (hands.gd) under which the backlight comes on by day too, and goes off again.
const DARK_UNDER := 0.38
const DARK_OVER := 0.5
## The glass without its backlight takes the place's light, never below this.
const GLASS_MIN := 0.82
## What of the device stays over the status bar under the glass: its buttons.
const BUTTONS_H := 21.0
## The middle of the glass across the view.
const AT_X := 0.24
## Never smaller than this: under it the glass is too narrow to read (a 720p window's client
## area is 681 high, where the HUD itself goes down to 2).
const MIN_SCALE := 3
## Up and down: seconds, eased out (nothing springs back at the end).
const SLIDE_SEC := 0.18
## How fast you walk with it up.
const WALK_K := 0.6
## (ElevenLabs, tools/audiogen/prompts_pda.tsv; docs/audio.md has how loud each may be.)
const SOUNDS := {
	"buzz": ["res://assets/sfx/pda/buzz.mp3", -8.0],
	"tap": ["res://assets/sfx/pda/tap.mp3", -12.0],
	"beep": ["res://assets/sfx/pda/beep.mp3", -14.0],
}
## Never two hums closer than this: the corner shows the rest.
const BUZZ_GAP_MS := 20000

var main: Node
## Held up: the bag's TAB (inventory._set_forced), tools.
var force_open := false

var _k := 0.0
var _scale := 3
var _built_for := Vector3.ZERO
var _root: Control
var _hand: TextureRect
var _os: Control
var _mark: Control
var _hands: Node
var _in_dark := false
var _streams := {}
var _player_sfx: AudioStreamPlayer
var _was_up := false
var _last_buzz_ms := -BUZZ_GAP_MS
## What is unread, counted four times a second while the PDA is in the pocket.
var _news := 0
var _news_left := 0.0


func setup(main_node: Node) -> void:
	main = main_node
	if _os != null:
		_os.main = main


func _ready() -> void:
	layer = 97
	_root = Control.new()
	_root.name = "PdaRoot"
	_root.clip_contents = true
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_hand = TextureRect.new()
	_hand.name = "Hand"
	_hand.texture = load(HAND_TEX) if ResourceLoader.exists(HAND_TEX) else null
	_hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hand.stretch_mode = TextureRect.STRETCH_SCALE
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hand)
	_os = OS_SCRIPT.new()
	_os.name = "OknaCE"
	_os.main = main
	_os.set_sounds(play)
	_hand.add_child(_os)
	_mark = MARK.new()
	_mark.name = "Buzzed"
	_mark.visible = false
	add_child(_mark)
	_player_sfx = AudioStreamPlayer.new()
	_player_sfx.bus = "Sfx" if AudioServer.get_bus_index("Sfx") >= 0 else "Master"
	add_child(_player_sfx)
	for k in SOUNDS:
		var path := str(SOUNDS[k][0])
		if ResourceLoader.exists(path):
			_streams[k] = load(path)
	_root.visible = false


## A message for the warden (hud_manager.push_pager): among the messages; with the PDA away
## what it is about stands in the corner. Only what wants something of you is heard.
func notify(text: String, kind: int, group := "", link := "") -> void:
	var inbox = _os.app_node("inbox")
	if inbox == null:
		return
	if group == "mail" and link.is_empty():
		link = "desk"
	var about: Dictionary = _os.guide.live_entry(link)
	# (A group may say which one of its kind: "room:17:4".)
	var icon := str(about.get("icon", group.get_slice(":", 0) if group != "" else "inbox"))
	inbox.add(text, kind, group, _os.clock_text(), link, icon)
	_signal_notice(icon, kind >= WARN or not about.is_empty())


func reset_notices() -> void:
	_os.go_home()
	_os.guide.live.clear()
	_os.guide.clear()
	_os.app_node("inbox").messages.clear()
	_mark.visible = false


func sync_notices(rows: Array, arrivals: Array, post: Dictionary, van: Dictionary) -> void:
	if _os.guide.sync(main, rows, arrivals, post, van, _os.clock_text()):
		var first: Dictionary = _os.guide.news[0]
		_signal_notice(str(first.icon), first.group == "now")
	elif _root.visible:
		_os.queue_redraw()


func _signal_notice(icon: String, pressing: bool) -> void:
	if _root.visible and _k > 0.5:
		_os.queue_redraw()
	else:
		_news_left = 0.0
		_mark.ring(icon, pressing)
	var now := Time.get_ticks_msec()
	if pressing and now - _last_buzz_ms >= BUZZ_GAP_MS:
		_last_buzz_ms = now
		play("buzz")


func play(sound: String) -> void:
	if not _streams.has(sound) or _player_sfx == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = _streams[sound]
	p.volume_db = float(SOUNDS[sound][1])
	p.bus = _player_sfx.bus
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func is_up() -> bool:
	return _k > 0.0


func _process(delta: float) -> void:
	var want := force_open and _allowed()
	var was := _k
	_k = move_toward(_k, 1.0 if want else 0.0, delta / SLIDE_SEC)
	_root.visible = _k > 0.0
	if want and not _was_up:
		# Last in the screen: the first asked about the mouse and the keys (_input).
		get_parent().move_child(self, -1)
		_os.raised()
	elif _was_up and not want:
		_os.lowered()
	_was_up = want
	_tick_mark(delta)
	_walk_slow()
	if not _root.visible:
		return
	_layout()
	var e := 1.0 - pow(1.0 - _k, 3.0)
	var full_y := float(_hand.get_meta("up_y", 0.0))
	_hand.position.y = roundf(lerpf(_root.size.y - DEVICE_TOP * float(_scale), full_y, e))
	_light_up()
	if was != _k and _k >= 1.0:
		_os.queue_redraw()
	if _k >= 1.0:
		_os.tick(delta)
		# The glass's backlight: on at night and in the dark (eased, it is a lamp).
		var lit_to := 1.0 if _is_dark() else 0.0
		if not is_equal_approx(_os.lit, lit_to):
			_os.lit = move_toward(_os.lit, lit_to, delta * 2.0)
			_os.queue_redraw()
		var mp := _os.get_local_mouse_position()
		if Rect2(Vector2.ZERO, Vector2(_os.lcd)).has_point(mp):
			HandCursor.want(HandCursor.STYLUS, self)


## Placed for the window: the HUD's pixel scale, the glass in whole pixels of its own (two to
## one at 720p, three at 1080p: the same size of writing), the buttons under it on the status
## bar's edge, the wrist behind the bar.
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var bar := _bar_height()
	if Vector3(vp.x, vp.y, bar) == _built_for or _hand.texture == null:
		return
	_built_for = Vector3(vp.x, vp.y, bar)
	_scale = maxi(MIN_SCALE, RETRO_UI.ui_scale(vp.y, vp.x))
	var k := float(_scale)
	_root.position = Vector2.ZERO
	_root.size = Vector2(vp.x, vp.y - bar)
	_hand.size = _hand.texture.get_size() * k
	_hand.position.x = roundf(vp.x * AT_X - SCREEN.get_center().x * k)
	var up_y := _root.size.y - (SCREEN.end.y + BUTTONS_H) * k
	_hand.set_meta("up_y", roundf(maxf(up_y, 8.0 - DEVICE_TOP * k)))
	var lcd_px := maxi(2, roundi(k * 2.0 / 3.0))
	var glass := SCREEN.size * k
	_os.lcd = Vector2i(int(glass.x) / lcd_px, int(glass.y) / lcd_px)
	_os.position = SCREEN.position * k + ((glass - Vector2(_os.lcd * lcd_px)) * 0.5).floor()
	_os.size = Vector2(_os.lcd)
	_os.scale = Vector2(lcd_px, lcd_px)
	_os.queue_redraw()
	var px := float(RETRO_UI.ui_scale(vp.y, vp.x))
	_mark.place(Vector2(4.0 * px, vp.y - bar - 4.0 * px), px)


## The status bar's, while there is one (indoors there is none).
func _bar_height() -> float:
	# At a station its own bar runs along the bottom, with BACK in this corner.
	for n in get_tree().get_nodes_in_group("station_frame"):
		if n is CanvasLayer and (n as CanvasLayer).visible and n.get_viewport() == get_viewport():
			return float(n.call("bar_px"))
	var hud = main.get("_hud_manager") if main != null else null
	if hud == null or not hud.has_method("get_bar_height_px") or hud.get("_world_visible") == false:
		return 0.0
	return float(hud.call("get_bar_height_px"))


## In the corner while anything is unread and the PDA is in the pocket.
func _tick_mark(delta: float) -> void:
	if _k > 0.0 or not _world_hud_up():
		_mark.visible = false
		_news_left = 0.0
		return
	_news_left -= delta
	if _news_left <= 0.0:
		_news_left = 0.25
		_news = _os.unread()
		_mark.set_count(_news)
	_mark.visible = _news > 0
	if _mark.visible:
		_layout()


func _world_hud_up() -> bool:
	return main != null and main.get("_gameplay_started") == true and main.get("_menu_mode") != true


func _walk_slow() -> void:
	var p = main.get("_player") if main != null else null
	if p != null and is_instance_valid(p) and "pda_speed_mult" in p:
		var want := lerpf(1.0, WALK_K, _k)
		if not is_equal_approx(float(p.get("pda_speed_mult")), want):
			p.set("pda_speed_mult", want)


func _allowed() -> bool:
	return main != null and main.get("_gameplay_started") == true and main.get("_menu_mode") != true and main.get("_game_over_active") != true


func _is_dark() -> bool:
	var minute: int = _os.minute_of_day()
	return _in_dark or minute >= 20 * 60 or minute < 6 * 60


## The hand and the device in the light of the place, as everything else in your hands
## (hands.gd: the sky, a lamp post, the room, your torch), and in the glass's own.
func _light_up() -> void:
	if _hands == null or not is_instance_valid(_hands):
		_hands = HANDS.of(self)
		if _hands == null:
			return
		var m: ShaderMaterial = _hands.material.duplicate()
		m.set_shader_parameter("glow_box", Vector4(SCREEN.position.x, SCREEN.position.y, SCREEN.end.x, SCREEN.end.y))
		m.set_shader_parameter("glow_reach", GLOW_REACH)
		_hand.material = m
	var mat := _hand.material as ShaderMaterial
	mat.set_shader_parameter("light", _hands.material.get_shader_parameter("light"))
	mat.set_shader_parameter("glow", Vector3(GLOW.r, GLOW.g, GLOW.b) * float(_os.lit))
	var place: Color = _hands.light_raw
	var bright := place.get_luminance()
	_in_dark = bright < (DARK_OVER if _in_dark else DARK_UNDER)
	var day := Color(maxf(place.r, GLASS_MIN), maxf(place.g, GLASS_MIN), maxf(place.b, GLASS_MIN))
	_os.modulate = day.lerp(Color.WHITE, float(_os.lit))


## What is in your hands has the mouse before anything behind it, in the camp and in a room
## alike (the rooms take their clicks in _input, a click on the glass never got here): on the
## glass the stylus, elsewhere the bag's. The keys likewise: the snake's arrows, the bag's Esc
## and E (W A S D keep walking you).
func _input(event: InputEvent) -> void:
	if not _root.visible or not force_open:
		return
	if _stylus(event as InputEventMouse) or _app_key(event as InputEventKey) or _bag_has(event) or event is InputEventMouse:
		get_viewport().set_input_as_handled()


func _stylus(event: InputEventMouse) -> bool:
	if event == null:
		return false
	var to_glass := _os.get_global_transform_with_canvas().affine_inverse()
	if not _os.is_pressed() and not Rect2(Vector2.ZERO, Vector2(_os.lcd)).has_point(to_glass * event.position):
		_os.pointer_left()
		return false
	_os.stylus(event.xformed_by(to_glass))
	return true


func _app_key(event: InputEventKey) -> bool:
	return event != null and _k >= 1.0 and event.pressed and not event.echo and _os.key(event)


func _bag_has(event: InputEvent) -> bool:
	var im = main.get("_interior_manager") if main != null else null
	var trip = im.town_trip() if im != null and im.has_method("town_trip") else null
	return trip != null and trip.inventory != null and trip.inventory.hands_input(event)
