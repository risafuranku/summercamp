extends CanvasLayer

## The other side of the reception counter. This layer stays above both the book
## (120) and the close-ups (121), including while the game draws its first views.
const UI = preload("res://scripts/ui/retro_ui.gd")
const BOOT = preload("res://scripts/ui/boot_screen.gd")
const EVENING = preload("res://assets/textury/desk/desk_view_evening.png")
const MORNING = preload("res://assets/textury/desk/desk_view_morning.png")
const NIGHT = preload("res://assets/textury/desk/desk_view_night.png")
const BOARD = preload("res://assets/textury/desk/key_board.png")
const BELL = preload("res://assets/textury/desk/bell.png")
const MUG = preload("res://assets/textury/camp/desk_mug.png")
const KEY = preload("res://assets/textury/desk/key_fob.png")
const MOTH = preload("res://assets/textury/world/sky_moth.png")
const COUNTER = preload("res://assets/textury/desk/desk_top.png")
const SIGN := Vector2(248, 64)
const BAR := Vector2(181, 8)

enum Visit { NEW, RETURN, CALL }

var message := ""
var destination := ""
var _room: Texture2D
var _canvas := Control.new()
var _bar := BOOT.StepBar.new()
var _moth := Sprite2D.new()
var _lamp := Vector2.ZERO
var _time := 0.0
var _k := 1
var _room_scale := 1


func _init() -> void:
	name = "Arrival"
	layer = 200
	finish()


func _ready() -> void:
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_paint)
	_bar.segments = 30
	_canvas.add_child(_bar)
	_moth.texture = MOTH
	_canvas.add_child(_moth)
	_canvas.resized.connect(_layout)


func begin(text: String, camp: String, visit: Visit) -> void:
	set_camp(camp)
	_room = [EVENING, MORNING, NIGHT][visit]
	_time = 0.0
	_bar.restart()
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	_layout()
	advance(text, 0.0 if visit == Visit.NEW else -1.0)


func set_camp(camp: String) -> void:
	destination = camp.strip_edges().to_upper()
	_canvas.queue_redraw()


func advance(text: String, progress: float) -> void:
	if not visible:
		return
	if text != message:
		message = text
		_canvas.queue_redraw()
	# Until a file is read or a host answers there is no measurable fraction.
	_bar.sweep = progress < 0.0
	_bar.set_value(progress)


func finish() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	message = ""
	destination = ""


func _layout() -> void:
	if not visible:
		return
	var vp := _canvas.size
	_k = maxi(1, floori(minf(vp.y / 240.0, vp.x / 400.0)))
	# Cover the room from ceiling to counter, including taller windows.
	_room_scale = maxi(_k, ceili((vp.y - 40 * _k) / 270.0))
	var left := floorf((vp.x - 480 * _room_scale) * 0.5)
	_lamp = Vector2(left, 0) + (Vector2(247, 12) if _room == NIGHT else Vector2(294, 18)) * _room_scale
	_moth.visible = _room != MORNING
	_moth.scale = Vector2.ONE * _k
	_bar.ui_scale = _k
	_bar.position = Vector2(floorf((vp.x - BAR.x * _k) * 0.5), vp.y - 42 * _k)
	_bar.size = BAR * _k
	_flutter()
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not _moth.visible:
		return
	var old := int(_time * BOOT.FPS)
	_time += delta
	if old != int(_time * BOOT.FPS):
		_flutter()


func _flutter() -> void:
	var a := _time * 3.2
	var p := Vector2(21 * sin(a) + 7 * sin(2.6 * a), 9 + 6 * cos(1.7 * a) + 3 * sin(a * 3.6))
	_moth.position = _lamp + p.round() * _k
	_moth.flip_h = cos(a) < 0.0
	_moth.modulate = Color(1.0, 0.85, 0.58) * (0.62 if int(_time * BOOT.FPS) % 2 else 1.0)


## Paint in the artwork's own pixels. The room crops at the sides in 720p,
## the sign stays anchored to the counter and fits even a copied camp's name.
func _paint() -> void:
	if not visible:
		return
	var c := _canvas
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color.BLACK)
	var centre := floorf(c.size.x * 0.5)
	c.draw_set_transform(Vector2(centre, 0), 0.0, Vector2.ONE * _room_scale)
	c.draw_texture(_room, Vector2(-240, 0))
	c.draw_set_transform(Vector2(centre, c.size.y), 0.0, Vector2.ONE * _k)
	c.draw_texture_rect_region(COUNTER, Rect2(-240, -40, 480, 40), Rect2(0, 230, 480, 40))
	var sign := Rect2(Vector2(-SIGN.x * 0.5, -77), SIGN)
	c.draw_texture_rect(BOARD, Rect2(sign.position + Vector2(2, 4), SIGN), false, Color(0, 0, 0, 0.64))
	c.draw_texture_rect(BOARD, sign, false)
	var light := Color(0.97, 0.83, 0.63)
	if _room == MORNING:
		light = Color(0.85, 0.87, 0.88)
	elif _room == NIGHT:
		light = Color(0.68, 0.52, 0.32)
	_on_counter(BELL, Rect2(137, -70, 57, 50), light)
	_on_counter(MUG, Rect2(-188, -66, 42, 40), light)
	_on_counter(KEY, Rect2(-157, -31, 32, 27), light)
	_line(destination if destination != "" else "CURSED CAMP", -50, UI.FONT_BIG, 20, UI.C_AMBER_LIGHT)
	_line(tr(message).trim_suffix("...").to_upper(), -22, UI.FONT_LABEL, 8, UI.C_BONE)


func _on_counter(texture: Texture2D, r: Rect2, light: Color) -> void:
	var shadow := Rect2(r.position + Vector2(2, 2), r.size)
	_canvas.draw_texture_rect(texture, shadow, false, Color(0, 0, 0, 0.65))
	_canvas.draw_texture_rect(texture, r, false, light)


func _line(text: String, baseline: int, font: Font, px: int, ink: Color) -> void:
	var limit := SIGN.x - 24
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > limit:
		px = UI.SIZE_BIG
		font = UI.FONT_BIG
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > limit:
		px = UI.SIZE_TEXT
		font = UI.FONT_TEXT
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var pos := Vector2(-floorf(minf(width, limit) * 0.5), baseline)
	_canvas.draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, limit, px, Color.BLACK)
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, limit, px, ink)
