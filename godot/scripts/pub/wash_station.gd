extends "res://scripts/pub/pub_station.gd"

## The washer at the bar's end (DESIGN.md §7b "the pub"), worked in the room: a steel sink
## let into the right end of the bar top, the dirty mugs come back from the tables onto the
## bar in front of it by themselves (taproom.gd, when they are drunk), the clean ones go on
## the board by the tap (its sprites are the tap's: tap_station.BOARD). Things are sprites
## at the room's pixel.
##   take a dirty mug into the water (drag it, or a click); hold the button on it and rub,
##   up and down, the rings coming off stroke by stroke; clean, onto the rack (drag it,
##   or a click). The glass washer (gear) washes the lot by itself.

## On the bar top (design px, pub_layout.SURFACES: 2.5 mm a px): the empties on the
## guests' side, the sink on the barman's, the tap's board of clean mugs at its right.
const PILE := Rect2(196, 24, 168, 90)
const PILE_SPOTS := [Vector2(226, 52), Vector2(278, 52), Vector2(330, 52), Vector2(240, 96), Vector2(292, 96), Vector2(344, 96)]
const WATER_AT := Vector2(280, 262)
const WATER := Rect2(200, 168, 160, 112)
const RACK := Rect2(356, 146, 168, 92)
const K_SURF := preload("res://scripts/interior_kit.gd")
const STROKES := 700.0
const MUG_M := 0.16
const DRAG_FAR := 8.0
## The glass brush in the sink (the user 4. 11.: "model the brush the mugs are pushed onto
## and washed on better"): the tall bristle brush on its post in its bowl, standing in the
## water (pub/glass_brush, Grok); a dirty mug goes onto it upside down and is scrubbed up and
## down along it. Its height; how high its mug's rim sits (over the bristles) and how far a
## stroke pushes it down.
## (Smaller and nearer you: it stood right between your eye and the dirty mugs, the user
## 7. 11.: "the dirty mugs can hardly be seen through the brush".)
const BRUSH_M := 0.26
const ON_BRUSH := 0.09
const STROKE_DOWN := 0.035
var _brush: Sprite3D

var _in_water := false
var _dirt := 1.0
var _scrubbing := false
var _last := Vector2(-1, -1)
var _hand_what := ""
var _press_at := Vector2(-1, -1)
var _far := false
var _pile: Array = []
var _mug: Sprite3D
var _mug_dirt: Sprite3D
var _bubbles: Array = []
var _drip_t := 0.0
var _bubble_spr: Array = []
var _shine: Sprite3D


func _build() -> void:
	super._build()
	_build_sink()
	_brush = psprite("glass_brush", BRUSH_M)
	for i in PILE_SPOTS.size():
		_pile.append(psprite("mug_dirty", MUG_M))
	_mug = psprite("mug_clean", MUG_M)
	_mug_dirt = psprite("mug_dirty", MUG_M)
	# (Its dirt comes off in steps: a hard edge had it all there, or all gone.)
	_mug_dirt.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_mug_dirt.render_priority = 2
	for i in 8:
		var b := sprite("res://assets/textury/bistro/bubbles.png", 0.05, true)
		b.visible = false
		_bubble_spr.append(b)
	_shine = meter(5, 18)
	_shine.pixel_size *= 0.62
	_shine.position = local_at(WATER_AT + Vector2(-46, 0), ON_BRUSH + 0.03)


## The sink: a steel rim let into the bar top (camp/galvanized.png), the water in it with
## the suds round its edge (pub/sink_water.png, tools/artgen/sink_water.py).
func _build_sink() -> void:
	var c := local_at(WATER.get_center(), 0.0)
	var w := metres_x(WATER.size.x)
	var d := WATER.size.y / DESIGN.y * surf_size.y
	var rim := MeshInstance3D.new()
	rim.name = "SinkRim"
	var b := BoxMesh.new()
	b.size = Vector3(w + 0.04, 0.016, d + 0.04)
	rim.mesh = b
	rim.material_override = K_SURF.surface("galvanized", 0.3, Color(0.85, 0.87, 0.9))
	rim.position = c + Vector3(0, 0.008, 0)
	add_child(rim)
	var top := psprite("sink_water", w, true)
	if top.texture != null:
		top.pixel_size = w / float(top.texture.get_width())
	put(top, WATER.get_center(), 0.024)


func _show() -> void:
	if taproom == null or building_key == "":
		return
	var m: Dictionary = taproom.mugs(building_key)
	var dirty := int(m["dirty"]) - (1 if _in_water or _hand_what == "pile" else 0)
	for i in _pile.size():
		var s: Sprite3D = _pile[i]
		s.visible = i < dirty
		put(s, PILE_SPOTS[i], 0.0)
	var in_hand := _hand_what != ""
	# In the hand it is over everything, the brush too.
	_mug.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if in_hand else SpriteBase3D.ALPHA_CUT_DISCARD
	_mug.no_depth_test = in_hand
	_mug.render_priority = 5 if in_hand else 0
	_mug_dirt.no_depth_test = in_hand
	_mug_dirt.render_priority = 6 if in_hand else 2
	_mug.visible = _in_water or in_hand
	_mug_dirt.visible = (_in_water and _dirt > 0.0) or _hand_what == "pile"
	if in_hand:
		hold(_mug, 0.06, 1.3)
		GRIP.along(_mug_dirt, _mug, Vector3(0, 0, 0.003))
	else:
		# On the brush upside down, up and down along it with your hand, and turned on it.
		var by := (_last - WATER_AT) if _scrubbing and _last.y >= 0.0 else Vector2.ZERO
		put(_mug, WATER_AT, ON_BRUSH - clampf(0.5 + by.y / 50.0, 0.0, 1.0) * STROKE_DOWN)
		_mug.position.z += 0.02
		_mug.rotation.z = clampf(by.x / 60.0, -1.0, 1.0) * 0.14
		GRIP.along(_mug_dirt, _mug, Vector3(0, 0, 0.003))
	_mug.flip_v = _in_water and not in_hand
	_mug_dirt.flip_v = _mug.flip_v
	put(_brush, WATER_AT, -0.04)
	_mug_dirt.modulate.a = 1.0 if _hand_what == "pile" else ceilf(_dirt * 4.0) / 4.0
	for i in _bubble_spr.size():
		var spr: Sprite3D = _bubble_spr[i]
		spr.visible = i < _bubbles.size()
		if spr.visible:
			var b: Dictionary = _bubbles[i]
			put(spr, b["at"], 0.04 + float(b["t"]) / 0.7 * 0.08)
	_shine.visible = _in_water and not in_hand and is_open()
	if _shine.visible:
		set_meter(_shine, 1.0 - _dirt, Vector2(-1, -1), RETRO_UI.C_GREEN)


func _spots() -> Array:
	var out: Array = []
	if taproom == null:
		return out
	var dirty := int(taproom.mugs(building_key)["dirty"]) - (1 if _in_water else 0)
	if not _in_water and dirty > 0:
		out.append({"id": "pile", "rect": PILE, "on": _pile, "verb": "A dirty mug into the water (%d)" % dirty})
	if _in_water:
		out.append({"id": "mug", "node": _mug, "verb": "Scrub it: hold and rub" if _dirt > 0.0 else "Clean: onto the rack"})
	return out


func _press(id: String) -> void:
	_press_at = _mouse
	_far = false
	match id:
		"pile":
			_hand_what = "pile"
			sfx("glass_down", -14.0, 1.2)
		"mug":
			if _dirt <= 0.0:
				_hand_what = "clean"
				return
			_scrubbing = true
			_last = _mouse_free


func _drag(at: Vector2) -> void:
	if at.x < -500.0:
		return
	if _press_at.x >= 0.0 and at.distance_to(_press_at) > DRAG_FAR:
		_far = true
	if _hand_what == "pile":
		mark_target(WATER if _far and WATER.grow(20.0).has_point(at) else Rect2())
	elif _hand_what == "clean":
		mark_target(RACK if _far and RACK.grow(30.0).has_point(at) else Rect2())
	if not _scrubbing or _dirt <= 0.0:
		return
	var d := (at - _last).length()
	_last = at
	if d <= 0.5:
		return
	_dirt = maxf(0.0, _dirt - d / STROKES)
	if randf() < d / 40.0 and _bubbles.size() < _bubble_spr.size():
		_bubbles.append({"at": at + Vector2(randf_range(-14, 14), randf_range(-8, 8)), "t": 0.0})
	if randf() < d / 120.0:
		sfx("scrub", -14.0, randf_range(0.9, 1.15))
		burst("suds", WATER_AT + Vector2(randf_range(-16, 16), 6), 0.05, Vector3(0, 0.1, 0), 0.6)
	if _dirt <= 0.0:
		pop("CLEAN", WATER_AT + Vector2(0, -50), RETRO_UI.C_GREEN_LIGHT)
		sfx("tick", -10.0, 1.4)
		_scrubbing = false


func _release(_id: String) -> void:
	var what := _hand_what
	_hand_what = ""
	_scrubbing = false
	mark_target(Rect2())
	var at := _mouse_free
	if what == "pile":
		if _far and not WATER.grow(20.0).has_point(at):
			return
		_in_water = true
		_dirt = 1.0
		sfx("splash", -8.0)
		burst("splash", WATER_AT, 0.03, Vector3.ZERO, 0.9)
	elif what == "clean":
		if _far and not RACK.grow(30.0).has_point(at):
			return
		taproom.act(building_key, "mugs", [1, -1])
		_in_water = false
		pop("+1", RACK.get_center() + Vector2(0, -60), RETRO_UI.C_GREEN_LIGHT)
		sfx("glass_down", -8.0)
		burst("drip", RACK.get_center(), 0.03, Vector3(0, 0.3, 0), 4.0)


func _tick(delta: float) -> void:
	# Out of the water it drips on its way to the rack.
	if _hand_what == "clean":
		_drip_t -= delta
		if _drip_t <= 0.0:
			_drip_t = 0.16
			burst("drip", design_of(_mug.position), _mug.position.y)
	for b in _bubbles:
		b["t"] = float(b["t"]) + delta
	_bubbles = _bubbles.filter(func(b: Dictionary) -> bool: return float(b["t"]) < 0.7)


func _closing() -> void:
	_in_water = false
	_scrubbing = false
	_hand_what = ""


## What is best to do at the washer now: a dirty mug into the water, rub it clean (hold
## and rub), onto the rack; the tap when the board has mugs and beer waits.
func next_hint() -> Dictionary:
	if taproom == null or building_key == "":
		return {}
	if _in_water:
		if _dirt > 0.0:
			return {"node": _mug, "gesture": "rub"}
		return {"node": _mug, "gesture": "drag", "to": RACK.get_center()}
	var m: Dictionary = taproom.mugs(building_key)
	if int(m["dirty"]) > 0 and (int(m["clean"]) < 3 or orders_here("tap").is_empty()):
		return {"rect": PILE, "gesture": "drag", "to": WATER.get_center()}
	if not orders_here("tap").is_empty() and int(m["clean"]) > 0:
		return {"tab": "tap"}
	return {}


## No clean mugs left with beer ordered: red; dirty ones piling up: amber.
func alert() -> int:
	if taproom == null or building_key == "":
		return 0
	var m: Dictionary = taproom.mugs(building_key)
	if int(m["clean"]) <= 0 and int(m["dirty"]) > 0:
		return 2 if not orders_here("tap").is_empty() else 1
	return 1 if int(m["dirty"]) >= 4 else 0


## A mug in the hand at the brushes, the bare glove for the pile.
func hand_tool() -> String:
	# The bare hand: the mug is under your pointer already (one in the hand as well doubled
	# it, the user 4. 11.).
	return "open"

# ── debug (tools/pub_shots.gd) ───────────────────────────────────────────────

func debug_wash_one() -> void:
	if int(taproom.mugs(building_key)["dirty"]) > 0:
		taproom.act(building_key, "mugs", [1, -1])


func debug_into_water() -> void:
	if int(taproom.mugs(building_key)["dirty"]) > 0:
		_in_water = true
		_dirt = 0.6


## The others see the mug go into the water, the dirt come off as you scrub and the mug in
## your hand where your hand is (station3d coop_view).
func _coop_vars() -> Array:
	return ["_in_water", "_dirt", "_scrubbing", "_last", "_hand_what", "_bubbles"]


func _coop_sprites() -> Array:
	return ["_mug", "_mug_dirt"]
