extends "res://scripts/corn/corn_station.gd"

## The counter of the corn stand (DESIGN.md §7b "The corn stand"), worked on the stand's
## counter out in the camp: the pot of boiling water on its gas ring at the left, the board,
## the butter and its brush, the salt, the napkins, the cash box. All of it models since
## 23. 12. (tools/blender/props_stand.py; before that pictures laid on the bare top): what
## stands there is put once (station3d.model), the cobs are handled as sprites with a body
## (station_bodies.gd).
##   the bowl    (at the husking's end, beside the pot) carry a husked cob into the pot, or
##               a click on the bowl or the pot; it boils pale, then bright yellow (done),
##               then grey and soft
##   a cob       with the tongs out of the pot onto the board, however done it is; a click too
##   the butter  take the brush and rub it along the cob, or hold the button on the cob: the
##               butter goes on where the brush passes (the warmer, gear: all in one stroke)
##   the salt    take the shaker and shake it over the cob, a shake a flick (a click: one),
##               as many as they asked (none for NO SALT)
##   napkins     carry one onto the cob (a click wraps it)
##   over the counter carry the wrapped cob to them (or a click on it, the front of the counter,
##               SERVE: Space, Enter): to the picked slip, else
##               the oldest; the cob flies over to them; they judge it (corn_rules.judge):
##               hard, soft, no butter, the salt off and they hand it back
##   BIN         (the frame's button) the cob on the board in the bin
##   aside       (playtest 25. 10.: "more cobs on the counter, always one on the board
##               and the rest aside; buy a tray for three more") a cob taken out while
##               the board is busy lies aside on the counter's far edge (two, five with
##               the tray), as done as it came out; the board free, the oldest goes on it
## The books are the frame's button (the cash box took a click meant for the board: the user
## 9. 11., "the ledger kept opening"). The next step is lit (`next_hint`):
## the husking when the bowl is empty, a cob in, a done one out, the butter, the salt,
## the napkin, SERVE.

## On the counter (design px, stand_layout.SURFACES: 2 mm a px).
const POT := Rect2(25, 108, 140, 128)
## The water in it, this far over the counter (the pot model's rim is 0.22 up).
const WATER := 0.186
## The bigger pot (gear) is this much wider.
const POT_BIG := 1.15
## The cobs in the water: [where, how far under it, turned (radians)]. Three one behind the
## other, half out of it; in the bigger pot three more under them, across.
const POT_SLOTS := [[Vector2(95, 145), 0.008, 0.05], [Vector2(95, 173), 0.004, -0.06], [Vector2(95, 201), 0.009, 0.03],
	[Vector2(69, 172), 0.05, 1.5], [Vector2(96, 172), 0.052, 1.62], [Vector2(123, 172), 0.05, 1.55]]
const BOARD := Rect2(205, 130, 170, 105)
const BOARD_AT := Vector2(290, 182)
## What lies on it: its top and half a cob.
const ON_BOARD := 0.052
const BUTTER := Rect2(388, 142, 60, 86)
const SALT := Rect2(456, 124, 34, 56)
const NAPKINS := Rect2(448, 178, 72, 72)
const CASH := Rect2(522, 118, 96, 124)
const HAND := Rect2(170, 0, 300, 96)
## The cobs aside [where, how high]: on the counter's far edge over the board, then on the
## tray at its side, two and one on them.
const SIDE_AT := [[Vector2(236, 100), 0.03], [Vector2(342, 100), 0.03], [Vector2(472, 80), 0.036], [Vector2(472, 108), 0.036], [Vector2(472, 94), 0.082]]
const SIDE_BASE := 2
const TRAY_AT := Vector2(472, 94)
const COB_M := 0.2
const DRAG_FAR := 6.0
## The bowl the husking fills, as this surface counts (its picture goes on left of this one's).
const BOWL_HERE := Rect2(-152, 30, 115, 110)
## Over the cob: where the brush and the salt do anything.
const OVER_COB := Rect2(BOARD_AT.x - 104.0, BOARD_AT.y - 62.0, 208.0, 124.0)
## How far the shaker goes between two flicks (design px).
const SHAKE_PX := 13.0
const SHAKE_GAP_MS := 110

var _cobs: Dictionary = {}          # cob id -> Sprite3D in the pot
var _board: Dictionary = {}         # {cook, butter: PackedByteArray, salt, napkin}
var _board_spr: Sprite3D
var _butter_spr: Sprite3D
var _napkin_spr: Sprite3D
var _salt_spr: Array = []
var _side: Array = []               # [{cook}], the oldest first
var _side_spr: Array = []
var _brushing := false
## What stands on the counter: the pot and its water, the butter in its dish, and what the hand
## takes from there (away while it is in it: the brush, the shaker), the tray (gear).
var _pot: Node3D
var _water: Node3D
var _dish: Node3D
var _butter: Node3D
var _brush: Node3D
var _shaker: Node3D
var _napkins: Node3D
var _tray: Node3D
## The bubbles on the water (corn/boil_0..2: Grok frames, in steps).
var _boil: Sprite3D
var _drip_t := 0.0
var _hand_t := 0.0
var _last := Vector2(-1, -1)
## In the hand: "" nothing, "bowl", "cob:<id>", "napkin", "wrapped"; its picture.
var _hand := ""
var _hand_spr: Sprite3D
var _shake_y := 0.0
var _shake_dir := 0
var _shake_ms := 0
var _shook := 0
var _rng := RandomNumberGenerator.new()
var _bob := 0.0
## Opens the books (set by the stand's view).
var open_books: Callable


func _build() -> void:
	super._build()
	_rng.randomize()
	_pot = model("stand_pot", POT.get_center())
	_water = KIT.prop(self, "stand_water", local_at(POT.get_center(), WATER), 0.0, 1.0, false)
	_boil = sprite(CORN_TEX + "boil_0.png", 0.25, true)
	put(_boil, POT.get_center(), WATER + 0.002)
	model("stand_board", BOARD_AT)
	_dish = model("stand_dish", BUTTER.get_center())
	_butter = KIT.prop(_dish, "stand_butter", Vector3(0, 0.009, 0), 0.0, 1.0, false)
	_brush = KIT.prop(_dish, "stand_brush", Vector3(0.028, 0.04, 0.012), 6.0, 1.0, false)
	_brush.rotation_degrees.x = 5.0
	_shaker = model("stand_salt", SALT.get_center())
	_napkins = model("stand_napkins", NAPKINS.get_center())
	model("stand_cash", CASH.get_center(), -4.0)
	_tray = model("stand_tray", TRAY_AT)
	_tray.visible = false
	_board_spr = lying("cob_boiled", COB_M)
	_board_spr.visible = false
	_butter_spr = lying("cob_buttered", COB_M)
	_butter_spr.region_enabled = true
	_butter_spr.visible = false
	_napkin_spr = lying("cob_napkin", COB_M + 0.02)
	_napkin_spr.visible = false
	_hand_spr = lying("cob_raw", COB_M)
	_hand_spr.visible = false
	for i in SIDE_AT.size():
		var c := lying("cob_boiled", COB_M, 0.05 * float(i % 2 * 2 - 1))
		c.visible = false
		_side_spr.append(c)
	var salt := "res://assets/textury/closeup/parts/salt.png"
	for i in 6:
		var s := sprite(salt, 0.014, true)
		s.visible = false
		_salt_spr.append(s)


# ── what the state looks like ────────────────────────────────────────────────

func _show() -> void:
	if stand == null or building_key == "":
		return
	var pot: Array = stand.pot(building_key)
	# The water rolls, a picture after another, twelve a second in pairs.
	var wide := POT_BIG if BUSINESS.has_gear(building_key, "pot") else 1.0
	_pot.scale = Vector3(wide, 1.0, wide)
	_water.scale = Vector3(wide, 1.0, wide)
	if _boil.texture != null:
		retex(_boil, CORN_TEX + "boil_%d.png" % (int(_t * 6.0) % 3), 0.25 * wide)
	var live := {}
	for c in pot:
		var id := str(c["id"])
		live[id] = true
		var s: Sprite3D = _cobs.get(id, null)
		var slot := clampi(int(c["slot"]), 0, POT_SLOTS.size() - 1)
		var place: Array = POT_SLOTS[slot]
		if s == null or not is_instance_valid(s):
			s = lying("cob_raw", COB_M, float(place[2]))
			_cobs[id] = s
			# Down into the water, a splash as it goes under.
			hop(s, "splash" if _open else "")
		var stage := CORN.stage(float(c["t"]))
		cretex(s, ["cob_raw", "cob_boiled", "cob_mushy"][stage] if CORN.cook_of(float(c["t"])) >= 0.4 or stage > 0 else "cob_raw", COB_M)
		# Bobbing in the boil, in steps.
		var bob := floorf(fmod(_t * 2.0 + float(slot) * 0.7, 2.0)) * 0.006
		put(s, place[0], WATER - float(place[1]) + bob)
		s.visible = _hand != "cob:" + id
	_shaker.visible = not (_open and _held == "salt")
	_brush.visible = not (_open and hand_tool() == "brush")
	# (The butter goes down as it is used.)
	var butter := BUSINESS.stock_of(building_key, "butter")
	_butter.visible = butter != 0
	_butter.scale.y = 1.0 if butter < 0 else clampf(float(butter) / 16.0, 0.4, 1.0)
	for id in _cobs.keys():
		if not live.has(id):
			if is_instance_valid(_cobs[id]):
				(_cobs[id] as Node).queue_free()
			_cobs.erase(id)
	if _board.is_empty() and not _side.is_empty():
		_board_from_side()
	_tray.visible = BUSINESS.has_gear(building_key, "tray")
	for i in _side_spr.size():
		var sp: Sprite3D = _side_spr[i]
		sp.visible = i < _side.size()
		if sp.visible:
			var ck := float(_side[i]["cook"])
			cretex(sp, _cook_tex(ck), COB_M)
			put(sp, SIDE_AT[i][0], float(SIDE_AT[i][1]))
	var on := not _board.is_empty()
	_board_spr.visible = on and not bool(_board.get("napkin", false))
	_napkin_spr.visible = on and bool(_board.get("napkin", false)) and _hand != "wrapped"
	_butter_spr.visible = _board_spr.visible and _butter_share() > 0.0
	if on:
		cretex(_board_spr, _cook_tex(float(_board["cook"])), COB_M)
		put(_board_spr, BOARD_AT, ON_BOARD)
		put(_napkin_spr, BOARD_AT, ON_BOARD + 0.006)
		# The butter shines over the stretch the brush has passed (the cob's length is the
		# picture's height: it lies across).
		var tex := _butter_spr.texture
		if tex != null and _butter_spr.visible:
			var span := _butter_span()
			var H := float(tex.get_height())
			var y0 := floorf(span.x * H)
			var y1 := ceilf(span.y * H)
			_butter_spr.region_rect = Rect2(0, y0, tex.get_width(), maxf(1.0, y1 - y0))
			# (The region's middle over its place along the cob.)
			_butter_spr.offset = Vector2(0, -((y0 + y1) * 0.5 - H * 0.5))
			BODIES.follow(_butter_spr)
			put(_butter_spr, BOARD_AT, ON_BOARD)
		var shakes := mini(int(_board.get("salt", 0)) * 2, _salt_spr.size())
		for i in _salt_spr.size():
			var sp: Sprite3D = _salt_spr[i]
			sp.visible = i < shakes and not bool(_board.get("napkin", false))
			if sp.visible:
				# On the cob's round top.
				var off := (float((i * 7) % 5) - 1.0) * 0.005
				put(sp, BOARD_AT + Vector2(-34 + fmod(float(i) * 23.7, 68.0), 0), ON_BOARD + sqrt(0.031 * 0.031 - off * off))
				sp.position.z += off
	else:
		for sp in _salt_spr:
			(sp as Sprite3D).visible = false


## Co-op: the board, the cobs aside and what is in the hand go to the others (station3d).
func _coop_vars() -> Array:
	return ["_board", "_side", "_hand"]


func _coop_sprites() -> Array:
	return ["_hand_spr"]


## A cob's picture by how done it came out.
func _cook_tex(cook: float) -> String:
	if cook < 0.4:
		return "cob_raw"
	return ["cob_raw", "cob_boiled", "cob_mushy"][0 if cook < 1.0 else (1 if cook < 1.25 else 2)]


## How many lie aside (more on the tray).
func _side_room() -> int:
	return SIDE_BASE + (3 if BUSINESS.has_gear(building_key, "tray") else 0)


## The board free: the oldest aside onto it.
func _board_from_side() -> void:
	var c: Dictionary = _side.pop_front()
	_board = _fresh_board(float(c["cook"]))
	sfx("plate_down", -12.0, 1.1)
	hop(_board_spr)


func _fresh_board(cook: float) -> Dictionary:
	var mask := PackedByteArray()
	mask.resize(CORN.BUTTER_SLOTS)
	return {"cook": cook, "butter": mask, "salt": 0, "napkin": false}


func _butter_share() -> float:
	if _board.is_empty():
		return 0.0
	var mask: PackedByteArray = _board["butter"]
	var n := 0
	for v in mask:
		n += v
	return float(n) / float(mask.size())


## The buttered stretch as shares of the cob's length (from its first buttered slot to
## its last).
func _butter_span() -> Vector2:
	var mask: PackedByteArray = _board["butter"]
	var a := -1
	var b := -1
	for i in mask.size():
		if mask[i] == 1:
			if a < 0:
				a = i
			b = i
	if a < 0:
		return Vector2.ZERO
	return Vector2(float(a) / mask.size(), float(b + 1) / mask.size())


## What is on the cob, for the big slip.
func cob_counts() -> Dictionary:
	if _board.is_empty():
		return {}
	return {"cook": float(_board["cook"]), "butter": _butter_share(), "salt": int(_board["salt"]), "napkin": bool(_board["napkin"])}


# ── the frame: SERVE, the next step, the tab ─────────────────────────────────

func serve_ready() -> bool:
	return not _board.is_empty() and bool(_board["napkin"]) and not current_ticket().is_empty()


func serve_now() -> void:
	_hand_over()


## What is best to do here now: dress the cob on the board in order, then SERVE; a done
## cob out; a cob in for whoever has none cooking; the husking when the bowl is empty;
## the drinks when only drinks wait.
func next_hint() -> Dictionary:
	if stand == null or building_key == "":
		return {}
	var t := current_ticket()
	if not _board.is_empty() and _side.size() < _side_room():
		# A done one going soft in the pot: out aside before the board's dressing.
		for c in stand.pot(building_key):
			if CORN.cook_of(float(c["t"])) >= 1.05 and cob_tickets().size() > 1 + _side.size():
				var sp: Sprite3D = _cobs.get(str(c["id"]), null)
				if sp != null:
					return {"node": sp, "gesture": "click"}
	if not _board.is_empty():
		if bool(_board["napkin"]):
			return {"ui": "serve"} if not t.is_empty() else {}
		if _butter_share() < 0.85 and BUSINESS.stock_of(building_key, "butter") != 0:
			return {"rect": BUTTER, "gesture": "drag", "tap": true, "verb": "Spread butter", "to": BOARD_AT}
		if not t.is_empty() and int(_board["salt"]) < int(t.get("salt", 0)):
			return {"rect": SALT, "gesture": "drag", "tap": true, "verb": "Add salt", "to": BOARD_AT}
		if not bool(_board["napkin"]):
			return {"rect": NAPKINS, "gesture": "drag", "tap": true, "verb": "Wrap the cob", "to": BOARD_AT}
		return {"ui": "serve"} if not t.is_empty() else {}
	var wanted := cob_tickets().size()
	var pot: Array = stand.pot(building_key)
	for c in pot:
		if CORN.stage(float(c["t"])) >= 1 and wanted > 0:
			var s: Sprite3D = _cobs.get(str(c["id"]), null)
			if s != null:
				return {"node": s, "gesture": "drag", "tap": true, "verb": "Lift", "to": BOARD_AT}
	if wanted > pot.size():
		if int(stand.bowl(building_key)) > 0 and stand.free_slot(building_key) >= 0:
			var from := {"gesture": "drag", "tap": true, "verb": "Into the pot", "to": POT.get_center()}
			from["node" if _bowl() != null else "rect"] = _bowl() if _bowl() != null else BOWL_HERE
			return from
		if int(stand.bowl(building_key)) <= 0:
			return {"tab": "husk"}
	if wanted == 0 and not drink_tickets().is_empty() and drinks_on():
		return {"tab": "drinks"}
	return {}


## A cob going soft in the pot burns the tab red; a done one waiting, amber.
func alert() -> int:
	if stand == null or building_key == "":
		return 0
	var lit := 0
	for c in stand.pot(building_key):
		var cook := CORN.cook_of(float(c["t"]))
		if cook >= 1.12:
			return 2
		if cook >= 1.0:
			lit = 1
	return lit


# ── what can be used ─────────────────────────────────────────────────────────

## The bowl the husking fills, on its end of the counter (its station's own model).
func _bowl() -> Node3D:
	var next := get_parent().get_node_or_null("Station3D_husk") if get_parent() != null else null
	return next.get("bowl_model") as Node3D if next != null else null


func _spots() -> Array:
	var out: Array = []
	if stand == null:
		return out
	for c in stand.pot(building_key):
		var s: Sprite3D = _cobs.get(str(c["id"]), null)
		if s != null:
			var stage := CORN.stage(float(c["t"]))
			var verb: String = ["Pale yet: take it out anyway", "Done: onto the board", "Gone soft: out with it"][stage]
			out.append({"id": "cob:" + str(c["id"]), "node": s, "verb": verb, "by_centre": true})
	if stand.free_slot(building_key) >= 0:
		var n := int(stand.bowl(building_key))
		var verb: String = "A husked cob into the pot (%d in the bowl)" % n if n > 0 else "The bowl is empty: husk some"
		out.append({"id": "pot", "rect": POT, "on": [_pot], "verb": verb})
		out.append({"id": "bowl", "rect": BOWL_HERE, "on": [_bowl()], "free": true, "verb": verb})
	if not _board.is_empty():
		if not bool(_board["napkin"]):
			out.append({"id": "board", "node": _board_spr, "verb": "Hold and brush it with butter" if _butter_share() < 0.85 else "Buttered"})
			out.append({"id": "butter", "rect": BUTTER, "on": [_dish], "verb": "The brush"})
			out.append({"id": "salt", "rect": SALT.grow(9.0), "on": [_shaker], "verb": "A shake of salt (%d on it)" % int(_board["salt"])})
			out.append({"id": "napkin", "rect": NAPKINS, "on": [_napkins], "verb": "Wrap it in a napkin"})
		var t := current_ticket()
		if not t.is_empty():
			out.append({"id": "hand", "rect": HAND, "verb": "Over the counter to %s" % first_name(str(t["name"]))})
			if bool(_board["napkin"]):
				out.append({"id": "wrapped", "node": _napkin_spr, "verb": "Over the counter to %s" % first_name(str(t["name"]))})
	return out


## The tongs for the pot and the cobs in it, the brush on the board, the shaker over the
## salt, the bare glove for the napkin and the counter.
func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	if id.begins_with("cob:"):
		# (Bare: the cob in them is the pot's own, as done as it is.)
		return "tongs_bare"
	match id:
		"board", "butter":
			return "brush"
		"salt":
			return "salt"
	return "open"


func _press(id: String) -> void:
	if id.begins_with("cob:"):
		sfx("cob_lift", -10.0, _rng.randf_range(0.95, 1.08))
		var cook := 0.0
		for c in stand.pot(building_key):
			if str(c["id"]) == id.substr(4):
				cook = CORN.cook_of(float(c["t"]))
				burst("splash", POT_SLOTS[clampi(int(c["slot"]), 0, POT_SLOTS.size() - 1)][0], WATER, Vector3.ZERO, 0.6)
		_take_in_hand(id, _cook_tex(cook), BOARD)
		return
	match id:
		"bowl":
			if int(stand.bowl(building_key)) > 0 and stand.free_slot(building_key) >= 0:
				_take_in_hand("bowl", "cob_raw", POT)
			else:
				_put_in()
		"board", "butter":
			sfx("brush_dab", -12.0, _rng.randf_range(0.95, 1.08))
			_brushing = true
			_last = _mouse_free
			if BUSINESS.has_gear(building_key, "butter") and BUSINESS.stock_of(building_key, "butter") != 0:
				_butter_all()
		"salt":
			_shake_y = _mouse_free.y
			_shake_dir = 0
			_shake_ms = 0
			_shook = 0
			mark_target(OVER_COB)
		"napkin":
			_take_in_hand("napkin", "", OVER_COB)
		"wrapped":
			_take_in_hand("wrapped", "cob_napkin", HAND)


## Something off the counter into the hand, where it may go lit.
func _take_in_hand(what: String, tex: String, target: Rect2) -> void:
	_hand = what
	# (No picture named: a napkin off the pile.)
	cretex(_hand_spr, tex if tex != "" else "prop_napkins", COB_M if tex != "" else 0.13)
	_hand_t = 0.0
	hold(_hand_spr)
	_hand_spr.visible = true
	mark_target(target)


func _salt_once() -> void:
	_board["salt"] = int(_board["salt"]) + 1
	sfx("salt_shake", -10.0, _rng.randf_range(0.95, 1.15))
	# The grains out of the shaker, or down from over the cob on a click.
	var over := held_px(0.09)
	burst("salt", Vector2(clampf(over.x, BOARD_AT.x - 42.0, BOARD_AT.x + 42.0), BOARD_AT.y - 4.0), 0.13)
	if _hands_ui != null and is_instance_valid(_hands_ui):
		_hands_ui.call("jolt", Vector2(0, 7))
	if int(_board["salt"]) == int(current_ticket().get("salt", -1)):
		sfx("tick", -12.0, 1.5)


func _wrap() -> void:
	_board["napkin"] = true
	sfx("res://assets/sfx/jednota/paper_wrap.mp3", -14.0, 1.25)
	sfx("tick", -12.0, 1.5)
	hop(_napkin_spr)


func _release(id: String) -> void:
	# Two short dabs or a sweep. The upgraded brush still covers it in one.
	if _brushing and was_click() and not _board.is_empty() and _butter_share() < 0.85:
		if BUSINESS.stock_of(building_key, "butter") != 0:
			dab(_board["butter"])
			sfx("butter", -13.0, 1.0 + _butter_share() * 0.2)
			burst("butter", BOARD_AT, 0.06, Vector3.ZERO, 1.6)
		else:
			say("", "No butter.")
	_brushing = false
	mark_target(Rect2())
	var had := _hand
	_hand = ""
	_hand_spr.visible = false
	var at := held_px()
	var click := was_click()
	if id == "pot":
		if click:
			_put_in()
		return
	if id == "hand":
		if click:
			_hand_over()
		return
	if id == "salt":
		if click and _shook == 0 and not _board.is_empty():
			_salt_once()
		return
	if had.begins_with("cob:"):
		# Back in the water it goes on boiling; anywhere else it comes out.
		if click or not POT.grow(14.0).has_point(at):
			_take_out(had.substr(4))
	elif had == "bowl":
		if click or POT.grow(24.0).has_point(at):
			_put_in()
	elif had == "napkin":
		if (click or OVER_COB.has_point(at)) and not _board.is_empty():
			_wrap()
	elif had == "wrapped":
		if click or at.y < HAND.end.y + 18.0:
			_hand_over()


func _drag(at: Vector2) -> void:
	if _held == "salt" and not _board.is_empty():
		_shaking(at)
		return
	if not _brushing or _board.is_empty() or at.x < -500.0:
		return
	# (The brush away from the cob, on its way to it, does nothing.)
	if not OVER_COB.has_point(at):
		_last = at
		return
	if BUSINESS.stock_of(building_key, "butter") == 0:
		say("", "No butter.")
		_brushing = false
		return
	var d := (at - _last).length()
	var from := _last
	_last = at
	if d <= 0.5:
		return
	# Along the cob (it lies across the board): where the brush is, over its length.
	var mask: PackedByteArray = _board["butter"]
	var half := metres_x(1.0)
	var len_px := COB_M / half
	var u := clampf((at.x - (BOARD_AT.x - len_px * 0.5)) / len_px, 0.0, 0.999)
	var k := int(u * mask.size())
	# All the way along what the brush has gone over since the last frame.
	var k0 := int(clampf((from.x - (BOARD_AT.x - len_px * 0.5)) / len_px, 0.0, 0.999) * mask.size())
	var was := _butter_share()
	for j in range(maxi(0, mini(k, k0) - 1), mini(mask.size(), maxi(k, k0) + 2)):
		mask[j] = 1
	if _rng.randf() < d / 60.0:
		sfx("butter", -14.0, _rng.randf_range(0.9, 1.1))
	if _rng.randf() < d / 26.0:
		burst("butter", Vector2(at.x, BOARD_AT.y), 0.06, Vector3(signf(at.x - from.x) * 0.22, 0, 0.05), 0.7)
	if was < 0.85 and _butter_share() >= 0.85:
		# The line ticked off on the big slip.
		sfx("tick", -12.0, 1.5)


## The shaker held over the cob: each flick up and down of the hand, a shake.
func _shaking(at: Vector2) -> void:
	var dy := at.y - _shake_y
	if absf(dy) < SHAKE_PX:
		return
	var dir := signi(int(dy))
	_shake_y = at.y
	var now := Time.get_ticks_msec()
	if dir != _shake_dir and _shake_dir != 0 and OVER_COB.has_point(at) and now - _shake_ms >= SHAKE_GAP_MS:
		_shake_ms = now
		_shook += 1
		_salt_once()
	_shake_dir = dir


static func dab(mask: PackedByteArray) -> void:
	var left := (mask.size() + 1) / 2
	for i in mask.size():
		if mask[i] == 0:
			mask[i] = 1
			left -= 1
			if left == 0:
				return


func _butter_all() -> void:
	var mask: PackedByteArray = _board["butter"]
	for j in mask.size():
		mask[j] = 1
	sfx("butter", -12.0, 1.0)
	burst("butter", BOARD_AT, 0.06, Vector3.ZERO, 2.0)


func _put_in() -> void:
	var slot: int = stand.free_slot(building_key)
	if slot < 0:
		say("", "The pot is full.")
		return
	if int(stand.bowl(building_key)) <= 0:
		say("", "The bowl is empty.")
		sfx("tick", -14.0, 0.7)
		return
	stand.act(building_key, "in", [stand.new_id(), slot])
	sfx("cob_in", -8.0, _rng.randf_range(0.95, 1.05))
	sfx("splash", -16.0, _rng.randf_range(1.1, 1.3))


## One timer for the oldest cob. Multiple plates here would cover the pot.
func portion_timers() -> Array:
	if stand == null or building_key == "":
		return []
	var t := -1.0
	for c in stand.pot(building_key):
		t = maxf(t, float(c["t"]))
	if t < 0.0:
		return []
	var stage := CORN.stage(t)
	var limit := CORN.OVER_AT + CORN.MUSH_SPAN * 0.25
	return [{"point": view_point(POT.get_center() + Vector2(0, 84), 0.02),
		"stage": stage, "word": ["Boil", "Lift", "Soft"][stage], "fill": t / limit, "zone": CORN.DONE_AT / limit}]


func _take_out(id: String) -> void:
	if not _board.is_empty() and _side.size() >= _side_room():
		say("", "No room on the counter.")
		return
	for c in stand.pot(building_key):
		if str(c["id"]) == id:
			var cook := CORN.cook_of(float(c["t"]))
			stand.act(building_key, "out", [id])
			sfx("plate_down", -8.0)
			if _board.is_empty():
				_board = _fresh_board(cook)
				hop(_board_spr)
			else:
				_side.append({"cook": cook})
				hop(_side_spr[_side.size() - 1])
			return


func _hand_over() -> void:
	var t := current_ticket()
	if t.is_empty() or _board.is_empty():
		return
	var who := first_name(str(t["name"]))
	if not bool(_board["napkin"]):
		say(who, "In my hand? It's boiling. A napkin, please.")
		return
	t = _with_patience(t)
	var v: Dictionary = stand.serve(building_key, t, float(_board["cook"]), _butter_share(), int(_board["salt"]))
	if not bool(v.get("ok", false)):
		if str(v.get("why", "")) == "butter":
			say("", "No butter left.")
			return
		say(who, tr("%s Do another one.") % " ".join((v.get("notes", []) as Array).map(func(n) -> String: return tr(str(n)))))
		score_card(v, "Corn", t)
		_board = {}
		sfx("plate_down", -12.0, 0.7)
		return
	picked = ""
	_board = {}
	sfx("till", -8.0)
	# The cob flies over the counter into their hand.
	fly(CORN_TEX + "cob_napkin.png", COB_M + 0.02, local_at(BOARD_AT, 0.05), guest_point(t), 0.42, 0.22)
	pop("+$%d" % int(v["amount"]), CASH.get_center() + Vector2(0, -40), RETRO_UI.C_AMBER_LIGHT if int(v["tip"]) > 0 else RETRO_UI.C_BONE)
	score_card(v, "Corn", t)
	if int(v["stars"]) >= 3:
		say(who, ["Now that is a cob.", "Like at my gran's.", "Perfect. Keep the change."][_rng.randi() % 3])
	else:
		var notes: Array = v.get("notes", [])
		say(who, " ".join(notes.map(func(n) -> String: return tr(str(n)))) if not notes.is_empty() else "Cheers.")


func bar_buttons() -> Array:
	return [{"id": "bin", "label": "BIN"}] if not _board.is_empty() else []


func bar_button(id: String) -> void:
	match id:
		"bin":
			# Off the board and down behind the counter.
			fly(CORN_TEX + ("cob_napkin.png" if bool(_board.get("napkin", false)) else _cook_tex(float(_board.get("cook", 0.0))) + ".png"), COB_M,
				_board_spr.position, to_global(local_at(BOARD_AT + Vector2(60, 300), -0.35)), 0.4, 0.12)
			_board = {}
			sfx("scrape", -10.0)
		"books":
			if open_books.is_valid():
				open_books.call()


func _tick(delta: float) -> void:
	_bob += delta
	if _hand != "" and _hand_spr.visible:
		hold(_hand_spr)
		_hand_t += delta
		_drip_t -= delta
		if _hand.begins_with("cob:") and _drip_t <= 0.0 and _hand_t < 2.2:
			# Out of the boil it drips, less and less.
			_drip_t = 0.05 + _hand_t * 0.12
			_burst_at("drip", _hand_spr.position + Vector3(_rng.randf_range(-0.08, 0.08), -0.03, 0.0))


func _closing() -> void:
	_brushing = false
	_hand = ""
	if _hand_spr != null:
		_hand_spr.visible = false


# ── debug (tools/stand_check.gd, tools/stand_shots.gd) ───────────────────────

func debug_click(id: String) -> void:
	down_begin()
	_press(id)
	_release(id)


## The cob on the board dressed as the picked (or oldest) order wants.
func debug_dress_right() -> void:
	if _board.is_empty():
		return
	_butter_all()
	var t := current_ticket()
	_board["salt"] = int(t.get("salt", 0))
	_board["napkin"] = true


## A piece of gear bought for the stand.
func debug_buy(id: String) -> bool:
	return INSTANCE.core(self).actions.biz_buy_gear(building_key, id)


## Every cob in the pot out (the board, then aside).
func debug_take_all() -> void:
	for c in stand.pot(building_key).duplicate():
		_take_out(str(c["id"]))


## The first cob in the pot onto the board.
func debug_take_first() -> void:
	var pot: Array = stand.pot(building_key)
	if not pot.is_empty():
		_take_out(str(pot[0]["id"]))


## A cob straight onto the board, `cook` done.
func debug_board(cook: float) -> void:
	_board = _fresh_board(cook)
