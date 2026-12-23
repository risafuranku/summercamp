extends "res://scripts/pub/pub_station.gd"

## The bottles (DESIGN.md §7b "the pub"), worked at the left end of the bar top in the
## room: the rum, the zelena, the slivovice and the kofola standing in a row, the glass in
## front of them on the barman's side. Things are sprites at the room's pixel.
##   carry a bottle to the glass (or a click on it): it comes over the glass, and the glass
##   is the one for it (a shot glass, the tall glass for the kofola); hold the button on it:
##   it tips and pours, the glass fills; to the line, not over it (the column by the glass,
##   its green window). Then the glass, carried over the bar (or a click): to whoever
##   ordered it.

const BUSINESS := preload("res://scripts/business/business_runtime.gd")
const BOTTLES := ["rum", "zelena", "slivovice", "kofola"]
## On the bar top (design px, pub_layout.SURFACES: 2.5 mm a px): the bottles in a row on
## the guests' side of the barman's half, the glass in front of them.
const FOOT_Y := 168.0
const BOTTLE_X := [244.0, 292.0, 340.0, 388.0]
const GLASS_AT := Vector2(196, 204)
const LIFT := 0.0
const BOTTLE_M := 0.3
## The hands (station3d): where a bottle may be let go; the line past which a glass is over
## the bar, the strip lit for it.
const AT_GLASS := Rect2(106, 134, 180, 150)
const GUESTS_Y := 104.0
const GUESTS := Rect2(90, 18, 340, 70)
const SLIDE_SEC := 0.62

var _bottle := ""
var _fill := 0.0
var _spill := 0.0
var _pouring := false
var _tip := 0.0
var _slide := -1.0
var _over_t := 0.0
## In the hand: "" nothing, a bottle's name, "glass" the poured glass.
var _carry := ""
var _foot := GLASS_AT
var _rng := RandomNumberGenerator.new()
var _bottles: Dictionary = {}
var _glass: Sprite3D
var _glass_fill: Sprite3D
var _stream: Sprite3D
var _line: Sprite3D


func _build() -> void:
	super._build()
	_rng.randomize()
	for i in BOTTLES.size():
		var b: String = BOTTLES[i]
		var s := psprite("bottle_" + b, BOTTLE_M * (0.86 if b == "kofola" else 1.0))
		put(s, Vector2(BOTTLE_X[i], FOOT_Y), LIFT)
		_bottles[b] = s
	_glass = psprite("shot_empty", 0.08)
	_glass_fill = psprite("shot_full", 0.08)
	_glass_fill.region_enabled = true
	_stream = psprite("stream_beer", 0.2)
	_stream.region_enabled = true
	_line = meter(5, 18)
	_line.position = local_at(GLASS_AT + Vector2(-34, 0), 0.1)


func serves_kind() -> String:
	return "bar"


func serve_ready() -> bool:
	return _bottle != "" and _fill >= 0.5 and _slide < 0.0 and not _pouring and not _orders_for(_bottle).is_empty()


func serve_now() -> void:
	_serve()


func _line_of(drink: String) -> float:
	return PUB.LINE_TALL if bool(PUB.DRINKS.get(drink, {}).get("tall", false)) else PUB.LINE_SHOT


## A shot's or a kofola's checklist: the right bottle, poured to the line, nothing over.
func checklist(t: Dictionary) -> Array:
	if str(t.get("kind", "")) == "bill" or PUB.kind(str(t.get("drink", ""))) != "bar":
		return super.checklist(t)
	var drink := str(t["drink"])
	var line := _line_of(drink)
	var mine := _bottle == drink
	return [
		{"text": PUB.label(drink), "state": "done" if mine else ("bad" if _bottle != "" else "todo"), "icon": _icons.get(str(DRINK_ICONS.get(drink, "mark_shot"))), "tint": SPIRIT_TINT.get(drink, Color.WHITE)},
		{"text": "TO THE LINE", "state": "done" if mine and _fill >= line - 0.08 else "todo", "icon": pic(MARKS + "tk_line.png")},
		{"text": "NOTHING SPILT", "state": "bad" if _spill > 0.03 else ("done" if mine and _fill >= line - 0.08 else "todo"), "icon": pic(MARKS + "tk_spill.png"), "neg": true},
	]


## What is best to do at the bottles now: the bottle the order wants, hold it over the
## glass to the line, SERVE; the tap when only beer waits.
func next_hint() -> Dictionary:
	var orders := orders_here("bar")
	if orders.is_empty():
		return {"tab": "tap"} if not orders_here("tap").is_empty() or not bills().is_empty() else {}
	var t: Dictionary = orders[0]
	var drink := str(t["drink"])
	if _bottle == "":
		var b = _bottles.get(drink, null)
		return {"node": b, "gesture": "drag", "to": GLASS_AT} if b != null else {}
	if _bottle != drink:
		return {}
	if _fill < _line_of(drink) - 0.05:
		return {"node": _bottles[drink], "gesture": "hold"}
	return {"node": _glass, "gesture": "drag", "to": GLASS_AT + Vector2(0, -130)}


func _tall() -> bool:
	return _bottle != "" and bool(PUB.DRINKS[_bottle].get("tall", false))


func _glass_m() -> float:
	return 0.17 if _tall() else 0.08


# ── what the state looks like ────────────────────────────────────────────────

func _show() -> void:
	if taproom == null:
		return
	for i in BOTTLES.size():
		var b: String = BOTTLES[i]
		var s: Sprite3D = _bottles[b]
		var stock := BUSINESS.stock_of(building_key, str(PUB.DRINKS[b]["good"]))
		s.modulate = Color(1, 1, 1) if stock != 0 else Color(0.5, 0.5, 0.5)
		if b == _carry:
			hold(s, 0.08, 1.5)
		elif b == _bottle and _slide < 0.0:
			# Up in the hand beside the glass, tipping over it as it pours: its mouth just
			# over the rim, the bottle turning about its foot.
			var a := smoothstep(0.0, 1.0, _tip) * 1.75
			var l := BOTTLE_M * (0.86 if b == "kofola" else 1.0) * 0.94
			var mouth_up := _glass_m() + 0.035
			s.rotation.z = a
			# At rest it stands by the glass; up from there as it is taken to pour.
			var over := GLASS_AT.x + 6.0 + l * sin(a) / metres_x(1.0)
			var k := smoothstep(0.0, 0.5, _tip)
			put(s, Vector2(lerpf(GLASS_AT.x + 44.0, over, k), GLASS_AT.y - 8.0 * (1.0 - k)), lerpf(LIFT, maxf(0.1, mouth_up - l * cos(a)), k))
		else:
			s.rotation.z = 0.0
			put(s, Vector2(BOTTLE_X[i], FOOT_Y), LIFT)
	var has_glass := _bottle != ""
	_glass.visible = has_glass
	_glass_fill.visible = has_glass and _fill > 0.01
	_line.visible = has_glass and _slide < 0.0 and is_open() and _carry != "glass"
	_stream.visible = has_glass and _tip > 0.7 and _slide < 0.0
	if not has_glass:
		return
	var foot := _foot
	var up := LIFT
	if _slide >= 0.0:
		# Along the bar to them, slower and slower, and up in their hand at its end.
		var ks := clampf(_slide / SLIDE_SEC, 0.0, 1.0)
		foot = foot.lerp(Vector2(foot.x, 26.0), 1.0 - pow(1.0 - minf(1.0, ks / 0.72), 3.0))
		up += pow(maxf(0.0, ks - 0.72) / 0.28, 2.0) * 0.16
	pretex(_glass, "glass_tall" if _tall() else "shot_empty", _glass_m())
	if _carry == "glass":
		hold(_glass, 0.05, 1.0)
	else:
		put(_glass, foot, up)
	pretex(_glass_fill, "glass_kofola" if _tall() else "shot_full", _glass_m())
	var tex := _glass_fill.texture
	if tex != null:
		var H := float(tex.get_height())
		var h := maxf(1.0, floorf(H * clampf(_fill, 0.0, 1.0) * 0.9))
		_glass_fill.region_rect = Rect2(0, H - h, tex.get_width(), h)
		_glass_fill.offset = Vector2(0, h * 0.5)
		GRIP.along(_glass_fill, _glass, Vector3(0, 0, 0.003))
		_glass_fill.scale = _glass.scale
		var line := PUB.LINE_TALL if _tall() else PUB.LINE_SHOT
		set_meter(_line, _fill, Vector2(line - 0.06, line + 0.06), RETRO_UI.C_AMBER if _fill < line + 0.06 else RETRO_UI.C_RED)
	if _stream.visible:
		pretex(_stream, "stream_beer", 0.2)
		var t2 := _stream.texture
		if t2 != null:
			# From the bottle's mouth over the rim down to what is in the glass.
			var len_px := floorf(maxf(0.02, _glass_m() + 0.035 - _glass_m() * _fill * 0.9) / _stream.pixel_size)
			var high := float(t2.get_height())
			len_px = minf(len_px, high)
			_stream.region_rect = Rect2(0, high - len_px - fposmod(_t * 60.0, maxf(1.0, high - len_px + 1.0)), t2.get_width(), len_px)
			_stream.offset = Vector2(0, len_px * 0.5)
			_stream.modulate = Color(0.3, 0.18, 0.1) if _bottle == "kofola" else SPIRIT_TINT.get(_bottle, Color(1, 1, 1))
			put(_stream, foot + Vector2(4, 0), LIFT + 0.01)
			_stream.position.y += _glass_m() * _fill * 0.9


# ── what can be used ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	for b in BOTTLES:
		var stock := BUSINESS.stock_of(building_key, str(PUB.DRINKS[b]["good"]))
		if b == _bottle:
			if _slide < 0.0 and stock != 0:
				out.append({"id": "pour", "node": _bottles[b], "verb": "Hold to pour the %s" % PUB.label(b).to_lower()})
			continue
		if stock != 0:
			out.append({"id": "bottle:" + b, "node": _bottles[b], "verb": "Take the %s" % PUB.label(b).to_lower()})
	if _bottle != "" and _slide < 0.0 and _fill > 0.05:
		out.append({"id": "glass", "node": _glass, "verb": _glass_verb()})
	return out


func _glass_verb() -> String:
	var orders := _orders_for(_bottle)
	if orders.is_empty():
		return "Nobody ordered %s" % PUB.label(_bottle).to_lower()
	return "Over the bar to %s" % ORDERS_first(str(orders[0]["name"]))


func _orders_for(drink: String) -> Array:
	var out: Array = []
	for t in orders_here("bar"):
		if str(t["drink"]) == drink or str(t["id"]) == picked:
			out.append(t)
	return out


func _press(id: String) -> void:
	if id.begins_with("bottle:"):
		if _fill > 0.02:
			say("", "There is a glass half poured already.")
			return
		_carry = id.substr(7)
		sfx("glass_down", -20.0, 1.5)
		mark_target(AT_GLASS)
		return
	match id:
		"pour":
			_pouring = true
			sfx("tap_pour", -12.0, 1.4 if not _tall() else 1.0)
		"glass":
			_carry = "glass"
			mark_target(GUESTS)


func _release(id: String) -> void:
	if id == "pour":
		_pouring = false
	var had := _carry
	_carry = ""
	mark_target(Rect2())
	if had == "glass":
		if was_click() or _mouse_free.y < GUESTS_Y:
			_serve()
		else:
			sfx("glass_down", -18.0, 1.2)
			hop(_glass)
			_foot = GLASS_AT
	elif had != "" and (was_click() or AT_GLASS.grow(24.0).has_point(held_px(0.08))):
		_bottle = had
		_fill = 0.0
		_spill = 0.0
		_foot = GLASS_AT
		sfx("glass_down", -12.0, 1.2)
		hop(_glass)


func _tick(delta: float) -> void:
	# The glass goes with the hand along the bar; let go short of them, back to its place.
	if _carry == "glass":
		var under := design_of(_glass.position)
		_foot = Vector2(clampf(under.x, 30.0, 610.0), clampf(under.y, 24.0, 300.0))
	elif _carry != "glass" and _slide < 0.0:
		_foot = _foot.lerp(GLASS_AT, 1.0 - exp(-18.0 * delta))
	_tip = move_toward(_tip, 1.0 if _pouring else 0.0, delta * 6.0)
	if _pouring and _tip > 0.7:
		_fill += (PUB.RATE_TALL if _tall() else PUB.RATE_SHOT) * delta
		if _fill > 1.0:
			_spill += _fill - 1.0
			_fill = 1.0
			_over_t -= delta
			if _over_t <= 0.0:
				_over_t = 0.12
				burst("tea" if _bottle in ["rum", "kofola"] else "splash", GLASS_AT + Vector2(0, 5), _glass_m() * 0.95, Vector3(0, -0.2, 0.12), 0.7 if _bottle in ["rum", "kofola"] else 0.2)
	if _slide >= 0.0:
		_slide += delta
		if _slide > SLIDE_SEC:
			_slide = -1.0
			_bottle = ""
			_fill = 0.0
			_spill = 0.0


func _serve() -> void:
	var orders := _orders_for(_bottle)
	if orders.is_empty():
		say("", "Nobody ordered it. You knock it back yourself.")
		_slide = 0.0
		return
	var t: Dictionary = orders[0]
	var who := ORDERS_first(str(t["name"]))
	if str(t["drink"]) != _bottle:
		say(who, "That's not %s. That's %s." % [PUB.label(str(t["drink"])).to_lower(), PUB.label(_bottle).to_lower()])
		_slide = 0.0
		return
	var v := PUB.judge_glass(_bottle, _fill, _spill, int(t["age"]))
	if not bool(v["ok"]):
		say(who, ["Fill it up, you miser.", "Half a shot? Come on."][_rng.randi() % 2])
		sfx("glass_down", -12.0, 0.8)
		return
	var verdict: Dictionary = taproom.serve(building_key, t, v)
	if not bool(verdict.get("ok", false)):
		say("", "The bottle is empty.")
		return
	picked = ""
	_slide = 0.0
	sfx("coins_bar", -8.0)
	pop("+$%d" % int(verdict["amount"]), GLASS_AT + Vector2(0, -120), RETRO_UI.C_AMBER_LIGHT if int(verdict["tip"]) > 0 else RETRO_UI.C_BONE, true)
	score_card(verdict, PUB.label(_bottle), _with_patience(t))
	say(who, ["Na zdravi.", "Cheers.", "Another in a bit."][_rng.randi() % 3] if int(verdict["stars"]) >= 2 else "Hm.")


func _closing() -> void:
	_pouring = false
	_carry = ""
	_foot = GLASS_AT
	_tip = 0.0
	if _slide >= 0.0:
		_slide = -1.0
		_bottle = ""
		_fill = 0.0
		_spill = 0.0


## The bare glove, gripping as it pours: the bottle is the one on the bar (playtest
## 25. 10.: "no bottle in the hand, ever, anywhere: it stays on the bar"; the hand's own
## bottle made two of it).
func hand_tool() -> String:
	return "open"


## Round the bottle while it pours: the fist turns over with it.
func hand_anchor() -> Vector3:
	var s: Sprite3D = _bottles.get(_bottle)
	if _held != "pour" or s == null:
		return super.hand_anchor()
	return s.position + Vector3(0, BOTTLE_M * 0.16, 0.02).rotated(Vector3(0, 0, 1), s.rotation.z)


# ── debug (tools/pub_check.gd, tools/pub_shots.gd) ───────────────────────────

func debug_pour(bottle: String, fill: float) -> void:
	_bottle = bottle
	_fill = fill
	_spill = 0.0


func debug_click(id: String) -> void:
	down_begin()
	_press(id)
	_release(id)


## The others see the glass, the bottle tipping over it, the pour and the bottle or glass in
## your hand (station3d coop_view).
func _coop_vars() -> Array:
	return ["_bottle", "_fill", "_spill", "_tip", "_slide", "_carry", "_foot"]


func _coop_sprites() -> Array:
	if _carry == "glass":
		return ["_glass", "_glass_fill"]
	return ["_bottles:" + _carry] if _bottles.has(_carry) else []
