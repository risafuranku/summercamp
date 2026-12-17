extends Control

## A ruler on the top edge of the outdoor view. The heading and the PDA use
## the same north. Off-scale pins point towards the shorter turn.
const UI = preload("res://scripts/ui/retro_ui.gd")
const GUIDE = preload("res://scripts/pda/field_guide.gd")
const HALF := 84
const SPAN := 70.0
const GOLD := Color("ffbe51")
const PAPER := Color("efe6cb")
const DARK := Color(0.055, 0.045, 0.032, 0.76)

var hud
var _scale := 2.0
var _heading := 0.0
var _turn := 0.0
var _distance := -1
var _caption := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var camera: Camera3D = hud._active_camera()
	var pda = hud._pda()
	if camera == null or pda == null or not pda._allowed() or pda.is_up():
		if _scale > 0.0:
			_scale = 0.0
			queue_redraw()
		return
	var guide = pda._os.guide
	var face := rad_to_deg(GUIDE.bearing(-camera.global_basis.z))
	var caption := ""
	var distance := -1
	var turn := 0.0
	if not guide.target.is_empty():
		var eye := camera.global_position
		var goal: Vector3 = guide.target.pos
		distance = roundi(GUIDE.flat(eye).distance_to(GUIDE.flat(goal)))
		turn = wrapf(rad_to_deg(GUIDE.bearing(guide.aim(eye) - eye)) - face, -180.0, 180.0)
		caption = str(guide.target.title).to_upper()
	elif hud._waypoint_pos != Vector3.INF and not hud._objective.is_empty():
		# The old cabin may still be on Vera's list. Calls never steer the
		# compass on their own. They go in the PDA until we pick one.
		var offset: Vector3 = hud._waypoint_pos - camera.global_position
		distance = roundi(GUIDE.flat(offset).length())
		turn = wrapf(rad_to_deg(GUIDE.bearing(offset)) - face, -180.0, 180.0)
		caption = tr(hud._waypoint_label).to_upper()
	var s := float(maxi(1, floori(size.y / 360.0)))
	if s == _scale and distance == _distance and _caption == caption and absf(face - _heading) < 0.12 and absf(turn - _turn) < 0.12:
		return
	_scale = s
	_heading = face
	_distance = distance
	_caption = caption
	_turn = turn
	queue_redraw()


func _letter(x: float, y: float, text: String, color: Color, plate := false) -> void:
	var font: Font = UI.FONT_TEXT
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var p := Vector2(floorf(x - width * 0.5), y)
	if plate:
		draw_rect(Rect2(p - Vector2(3, 1), Vector2(width + 6, 10)), DARK)
	draw_string(font, p + Vector2(0, font.get_ascent(8)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)


func _draw() -> void:
	if _scale <= 0.0:
		return
	draw_set_transform(Vector2(floorf(size.x * 0.5), 3 * _scale), 0.0, Vector2.ONE * _scale)
	draw_rect(Rect2(-HALF - 1, 0, HALF * 2 + 2, 14), DARK)
	draw_rect(Rect2(-HALF, 12, HALF * 2, 1), Color(PAPER, 0.48))
	var letters := tr("N NE E SE S SW W NW").split(" ")
	var first := ceili((_heading - SPAN) / 5.0)
	for i in range(first, first + 29):
		var x := roundf((float(i) * 5.0 - _heading) * HALF / SPAN)
		if absf(x) > HALF:
			continue
		var major := i % 9 == 0
		var h := 4 if major else 3 if i % 3 == 0 else 1
		draw_rect(Rect2(x, 12 - h, 1, h), Color(PAPER, 0.9 if major else 0.55))
		if major and absf(x) < HALF - 5:
			_letter(x, 0, letters[posmod(int(i / 9), 8)], PAPER if i % 18 == 0 else Color(PAPER, 0.75))
	for i in 3:
		draw_rect(Rect2(-2 + i, 12 + i, 5 - 2 * i, 1), PAPER)
	if _distance < 0:
		return
	var x := roundf(clampf(_turn / SPAN, -1, 1) * (HALF - 3))
	if _distance <= 3:
		x = 0
	for bg in [true, false]:
		_pin(x, bg)

	var label := _caption.left(26) + "   " + ("%d m" % _distance if _distance > 3 else tr("HERE"))
	_letter(0, 18, label, GOLD, true)


func _pin(x: float, bg: bool) -> void:
	for i in range(-3, 4):
		var d := absi(i)
		var bar := Rect2(x - 3 + d, 12 + i, 7 - 2 * d, 1)
		if absf(_turn) > SPAN and _distance > 3:
			bar = Rect2(x - 2 if _turn > 0 else x - 1 + d, 12 + i, 5 - d, 1)
		draw_rect(bar.grow(1) if bg else bar, Color("261c11") if bg else GOLD)
