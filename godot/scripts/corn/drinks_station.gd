extends "res://scripts/corn/corn_station.gd"

## The drinks at the corn stand (the brief of 20. 10.: "a small cheap drink: lemonade in
## a bag with a straw, or iced tea from the barrel into a cup"), worked on the little table
## at the stand's end (scripts/corn/stand_layout.gd "drinks"): the stack of cups, the barrel
## of iced tea on its block with the tap over the drip grate, the big bottle of raspberry
## lemonade, the straws in their tin and the tray of bags. Models since 23. 12.
## (tools/blender/props_stand.py; what fills is cut to how full it is: station_bodies.gd).
##   the cups    carry one to the grate under the barrel's tap (a click too)
##   the tap     hold: the tea runs into the cup (its column: the green window is right;
##               over the top it runs onto the grate)
##   the bags    carry an empty one onto the table (a click too)
##   the bottle  hold: it tips and the lemonade runs into the bag, to the line
##   the straws  the filled bag carried to them, or a click on them: tied round a straw
##   the drink   carried over the counter to the picked drink slip (else the oldest; a click
##               too); the wrong drink, half a cup or an open bag and they hand it back
##   BIN         (the frame) what is on the table into the bin

const DRINK_TEX := "res://assets/textury/corn/"
## On the table (design px across it, stand_layout.SURFACES "drinks": 1.25 mm a px).
const CUPS := Rect2(10, 76, 72, 92)
const GRATE_AT := Vector2(178, 238)
## (The barrel's tap comes out 0.128 toward you, its mouth 0.114 up: over the grate.)
const BARREL_AT := Vector2(178, 136)
const TAP_MOUTH := 0.114
const ON_GRATE := 0.01
const BAG_AT := Vector2(352, 240)
const BOTTLE_AT := Vector2(322, 100)
const STRAWS := Rect2(372, 44, 76, 84)
const BAGS := Rect2(462, 20, 160, 220)
const HAND := Rect2(120, 0, 400, 40)
const CUP_M := 0.1
const BAG_M := 0.16
## Where a new cup or bag may be let go; past this line of the table it is over the counter.
const CUP_ZONE := Rect2(94, 160, 168, 170)
const BAG_ZONE := Rect2(270, 160, 164, 170)
const OVER_COUNTER_Y := 70.0
## The bottle tipped over the bag: how far round, how high its foot is, and how long it takes
## there and back; its mouth is this far from its foot.
const TIP := deg_to_rad(112.0)
const TIP_UP := 0.31
const TIP_SEC := 0.24
const BOTTLE_LONG := 0.258

## What is on the table: {kind: tea|limo, fill, tied, spilt} ({} none).
var _drink: Dictionary = {}
var _pouring := false
var _barrel: Node3D
var _bottle: Node3D
var _cups: Node3D
var _bags: Node3D
var _straws: Node3D
## 0 the bottle stands, 1 it is tipped over the bag.
var _tip := 0.0
var _tip_t := 0.0
var _cup_empty: Sprite3D
var _cup_full: Sprite3D
var _bag_empty: Sprite3D
var _bag_full: Sprite3D
## What runs: kind -> its model.
var _streams: Dictionary = {}
var _fill: Sprite3D
var _rng := RandomNumberGenerator.new()
## In the hand: "" nothing, "cup" / "bag" a new one off its pile, "drink" the one on the table.
var _carry := ""
var _hand_spr: Sprite3D
var _spit_t := 0.0
## Opens the books (set by the stand's view).
var open_books: Callable


func _build() -> void:
	super._build()
	_rng.randomize()
	for n in ["tea", "limo"]:
		var p := MARKS + "mark_%s.png" % n
		_icons[n] = load(p) if ResourceLoader.exists(p) else null
	model("drip_grate", GRATE_AT)
	_barrel = model("tea_barrel", BARREL_AT)
	_bottle = model("limo_bottle", BOTTLE_AT)
	_cups = model("cup_stack", CUPS.get_center())
	_bags = model("bag_tray", BAGS.get_center())
	_straws = model("straw_jar", STRAWS.get_center())
	for kind in ["tea", "limo"]:
		_streams[kind] = KIT.prop(self, "pour_" + kind, Vector3.ZERO, 0.0, 1.0, false)
		(_streams[kind] as Node3D).visible = false
	_cup_empty = _stand("cup_empty", CUP_M)
	_cup_full = _stand("cup_tea", CUP_M)
	_cup_full.region_enabled = true
	_bag_empty = _stand("bag_empty", BAG_M)
	_bag_full = _stand("bag_limo", BAG_M)
	_bag_full.region_enabled = true
	_fill = meter(5, 18)
	_hand_spr = _stand("cup_empty", CUP_M)
	for s in [_cup_empty, _cup_full, _bag_empty, _bag_full, _fill, _hand_spr]:
		(s as Node3D).visible = false


## A thing standing on the table on its foot.
func _stand(name: String, metres: float) -> Sprite3D:
	var s := sprite(DRINK_TEX + name + ".png", metres, false)
	on_foot(s)
	return s


func serves() -> String:
	return "drink"


# ── the frame: SERVE, the checklist, the next step, the tab ─────────────────

func _drink_done() -> bool:
	if _drink.is_empty():
		return false
	if str(_drink["kind"]) == "limo":
		return bool(_drink["tied"])
	return float(_drink["fill"]) >= 0.5 and not _pouring


func serve_ready() -> bool:
	return _drink_done() and not current_ticket().is_empty()


func serve_now() -> void:
	_hand_over()


## A drink slip's checklist: the drink they want (red when it is the other one), to the
## line (red when over the top), the bag tied round a straw.
func checklist(t: Dictionary) -> Array:
	var kind := str(t.get("kind", "tea"))
	var on := not _drink.is_empty()
	var mine := on and str(_drink["kind"]) == kind
	var out: Array = [{"text": "ICED TEA" if kind == "tea" else "LEMONADE", "state": "done" if mine else ("bad" if on else "todo"), "icon": pic(DRINK_TEX + ("cup_tea.png" if kind == "tea" else "bag_limo.png"))}]
	var fill := float(_drink.get("fill", 0.0)) if mine else 0.0
	out.append({"text": "TO THE LINE", "state": "done" if mine and fill >= CORN.FILL_OK.x and fill <= CORN.FILL_OK.y else ("bad" if mine and fill > CORN.FILL_OK.y else "todo"), "icon": pic(MARKS + "tk_line.png")})
	if kind == "limo":
		out.append({"text": "STRAW, TIED", "state": "done" if mine and bool(_drink["tied"]) else "todo", "icon": pic(MARKS + "tk_straw.png")})
	return out


## What is best to do here now: the cup or the bag for the drink slip picked (or the
## oldest), hold to fill it to the line, tie the bag, SERVE; the counter when only cobs
## wait.
func next_hint() -> Dictionary:
	var t := current_ticket()
	if not _drink.is_empty():
		var kind := str(_drink["kind"])
		var fill := float(_drink["fill"])
		if not t.is_empty() and kind != str(t.get("kind", "")):
			# The other drink on the table: it waits for whoever wants it (or BIN).
			return {}
		if kind == "tea":
			if fill < CORN.FILL_OK.x:
				return {"node": _barrel, "gesture": "hold"}
		elif not bool(_drink["tied"]):
			if fill < CORN.FILL_OK.x:
				return {"node": _bottle, "gesture": "hold"}
			return {"node": _bag_empty, "gesture": "drag", "to": STRAWS.get_center()}
		return {"node": (_cup_empty if kind == "tea" else _bag_full), "gesture": "drag", "to": HAND.get_center()} if not t.is_empty() else {}
	if not t.is_empty():
		if str(t.get("kind", "")) == "tea":
			return {"rect": CUPS, "gesture": "drag", "to": GRATE_AT}
		return {"rect": BAGS, "gesture": "drag", "to": BAG_AT}
	if not cob_tickets().is_empty():
		return {"tab": "counter"}
	return {}


## A drink slip waiting: amber.
func alert() -> int:
	return 1 if not drink_tickets().is_empty() else 0


# ── what the state looks like ────────────────────────────────────────────────

func _show() -> void:
	var on := not _drink.is_empty()
	var tea := on and str(_drink["kind"]) == "tea"
	var limo := on and str(_drink["kind"]) == "limo"
	var fill := clampf(float(_drink.get("fill", 0.0)), 0.0, 1.0)
	var tied := limo and bool(_drink["tied"])
	_cup_empty.visible = tea
	_cup_full.visible = tea and fill > 0.02
	_bag_empty.visible = limo and not tied
	_bag_full.visible = limo and (tied or fill > 0.02)
	if tea:
		put(_cup_empty, GRATE_AT, ON_GRATE)
		_fill_to(_cup_full, fill)
		put(_cup_full, GRATE_AT, ON_GRATE + IN_CUP)
	if limo:
		put(_bag_empty, BAG_AT, 0.0)
		_fill_to(_bag_full, 1.0 if tied else fill, tied)
		put(_bag_full, BAG_AT, 0.0 if tied else IN_CUP)
	if _carry == "drink" and on and _open:
		var main: Sprite3D = _cup_empty if tea else (_bag_full if tied else _bag_empty)
		hold(main, CARRY_LIFT, 1.3)
		if not tied:
			GRIP.along(_cup_full if tea else _bag_full, main, Vector3(0.0, IN_CUP, 0.0))
	_tip_bottle(_pouring and limo)
	# The tea or the lemonade running while the tap is held or the bottle tipped: from the
	# mouth down to what is in there already.
	for kind in _streams:
		var run: Node3D = _streams[kind]
		run.visible = _running() and str(_drink["kind"]) == kind
		if run.visible:
			var foot := (ON_GRATE + IN_CUP + 0.0905 * fill) if tea else (IN_CUP + 0.13 * fill)
			var from := TAP_MOUTH if tea else _mouth().y
			run.position = local_at(GRATE_AT, foot) if tea else Vector3(_mouth().x, foot, _mouth().z)
			run.scale = Vector3(1.0, maxf(0.01, from - foot) / 0.1, 1.0)
	_fill.visible = on and not bool(_drink.get("tied", false)) and _carry != "drink"
	if _fill.visible:
		var at := (GRATE_AT if tea else BAG_AT) + Vector2(46, 0)
		put(_fill, at, 0.0)
		var col: Color = RETRO_UI.C_RED if fill > CORN.FILL_OK.y else RETRO_UI.C_AMBER
		set_meter(_fill, fill, CORN.FILL_OK, col, fill > 1.0 - 0.001)


## What is poured sits this far up in its cup (its bag).
const IN_CUP := 0.004


## What is in the cup (the bag) up to `fill`; `whole`: the tied bag, all of it.
func _fill_to(s: Sprite3D, fill: float, whole := false) -> void:
	var tex := s.texture
	if tex == null:
		return
	var h := float(tex.get_height())
	var shown := maxf(0.4, h * fill)
	s.region_enabled = not whole
	s.region_rect = Rect2(0, h - shown, tex.get_width(), shown)
	s.offset = Vector2(0, (h if whole else shown) * 0.5)
	BODIES.follow(s)


## The bottle taken over to the bag and tipped into it, or set back.
func _tip_bottle(over: bool) -> void:
	_tip = move_toward(_tip, 1.0 if over else 0.0, clampf(_t - _tip_t, 0.0, 0.2) / TIP_SEC)
	_tip_t = _t
	var k := smoothstep(0.0, 1.0, _tip)
	var round_to := -TIP * smoothstep(0.3, 1.0, _tip)
	var tipped := local_at(BAG_AT, TIP_UP) - Vector3(sin(TIP) * BOTTLE_LONG, 0.0, 0.0)
	_bottle.position = local_at(BOTTLE_AT).lerp(tipped, k) + Vector3(0.0, sin(k * PI) * 0.05, 0.0)
	_bottle.rotation = Vector3(0.0, 0.0, round_to)
	KIT.shade_of(_bottle, _tip <= 0.0)


## Where the bottle's mouth is.
func _mouth() -> Vector3:
	return _bottle.transform * Vector3(0.0, BOTTLE_LONG, 0.0)


## It runs: the tap held, the bottle far enough over.
func _running() -> bool:
	return _pouring and not _drink.is_empty() and (str(_drink["kind"]) == "tea" or _tip > 0.9)


# ── what can be used ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	if _drink.is_empty():
		var tea := maxi(0, BUSINESS.stock_of(building_key, "tea"))
		var limo := maxi(0, BUSINESS.stock_of(building_key, "limo"))
		out.append({"id": "cups", "rect": CUPS, "on": [_cups], "verb": "A cup under the tap (%d of tea)" % tea if tea > 0 else "The barrel is dry: order iced tea in the books"})
		out.append({"id": "bags", "rect": BAGS, "on": [_bags], "verb": "A bag for lemonade (%d)" % limo if limo > 0 else "No lemonade: order it in the books"})
	else:
		var kind := str(_drink["kind"])
		var fill := float(_drink["fill"])
		if kind == "tea":
			out.append({"id": "tap", "node": _barrel, "verb": "Hold to run the tea in" if fill < CORN.FILL_OK.x else "Full to the line"})
		else:
			if not bool(_drink["tied"]):
				out.append({"id": "bottle", "node": _bottle, "verb": "Hold to pour the lemonade in" if fill < CORN.FILL_OK.x else "Full to the line"})
				if fill >= 0.5:
					out.append({"id": "straws", "rect": STRAWS, "on": [_straws], "verb": "Tie it round a straw"})
		var t := current_ticket()
		var verb := "Over the counter"
		if not t.is_empty():
			verb = "Over the counter to %s" % first_name(str(t["name"]))
		var node: Sprite3D = _cup_empty if kind == "tea" else (_bag_full if bool(_drink["tied"]) else _bag_empty)
		out.append({"id": "drink", "node": node, "verb": verb})
		out.append({"id": "hand", "rect": HAND, "verb": verb})
	return out


func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	# The cup itself stands under the tap (its picture fills): the thumb on the tap, the
	# hand empty; the cup in the hand only as it goes over the counter (_hand_over).
	match id:
		"tap":
			return "press"
	return "open"


func _press(id: String) -> void:
	match id:
		"cups":
			_pick_up("tea", "cup", "cup_empty", CUP_M, CUP_ZONE)
		"bags":
			_pick_up("limo", "bag", "bag_empty", BAG_M, BAG_ZONE)
		"tap", "bottle":
			_pouring = true
			sfx("tea_pour" if id == "tap" else "pour", -10.0, _rng.randf_range(0.95, 1.05))
		"straws":
			if not _drink.is_empty() and float(_drink["fill"]) >= 0.5:
				_drink["tied"] = true
				sfx("bag_tie", -8.0)
				hop(_bag_full)
		"drink":
			_carry = "drink"
			sfx("plate_down", -18.0, 1.6)
			mark_target(HAND)
		"hand":
			_hand_over()


## A new cup or bag off its pile, in the hand (a dry barrel says so instead).
func _pick_up(kind: String, what: String, tex: String, metres: float, zone: Rect2) -> void:
	if BUSINESS.stock_of(building_key, kind) == 0:
		_new(kind)
		return
	_carry = what
	retex(_hand_spr, DRINK_TEX + tex + ".png", metres)
	on_foot(_hand_spr)
	hold(_hand_spr)
	_hand_spr.visible = true
	mark_target(zone)


func _release(_id: String) -> void:
	_pouring = false
	var had := _carry
	_carry = ""
	_hand_spr.visible = false
	mark_target(Rect2())
	var at := held_px()
	match had:
		"cup":
			if was_click() or CUP_ZONE.grow(20.0).has_point(at):
				_new("tea")
		"bag":
			if was_click() or BAG_ZONE.grow(20.0).has_point(at):
				_new("limo")
		"drink":
			if was_click() or at.y < OVER_COUNTER_Y:
				_hand_over()
			elif str(_drink.get("kind", "")) == "limo" and not bool(_drink["tied"]) and float(_drink["fill"]) >= 0.5 and STRAWS.grow(24.0).has_point(at):
				_drink["tied"] = true
				sfx("bag_tie", -8.0)
				hop(_bag_full)


func _new(kind: String) -> void:
	if BUSINESS.stock_of(building_key, kind) == 0:
		say("", "The barrel is dry." if kind == "tea" else "No lemonade left.")
		sfx("tick", -14.0, 0.7)
		return
	_drink = {"kind": kind, "fill": 0.0, "tied": false}
	sfx("plate_down", -14.0, 1.5)
	hop(_cup_empty if kind == "tea" else _bag_empty)


## Co-op: the cup or the bag being filled and what is carried go to the others (station3d).
func _coop_vars() -> Array:
	return ["_drink", "_pouring", "_carry"]


func _coop_sprites() -> Array:
	return ["_hand_spr"] + (["_cup_empty", "_cup_full", "_bag_empty", "_bag_full"] if _carry == "drink" else [])


func _tick(delta: float) -> void:
	if _hand_spr.visible:
		hold(_hand_spr)
	if not _running():
		return
	var rate := float(CORN.DRINKS[str(_drink["kind"])]["rate"])
	var was := float(_drink["fill"])
	_drink["fill"] = minf(1.08, was + rate * delta)
	# It spits where the stream goes in, and runs down the side when it is over the top.
	_spit_t -= delta
	if _spit_t <= 0.0:
		var over := float(_drink["fill"]) > 1.0
		_spit_t = 0.06 if over else 0.13
		var tea := str(_drink["kind"]) == "tea"
		burst(str(_drink["kind"]), (GRATE_AT if tea else BAG_AT), (0.02 + 0.09 * minf(1.0, was)) if tea else (0.01 + 0.13 * minf(1.0, was)), Vector3.ZERO, 1.4 if over else 0.5)
	if was <= 1.0 and float(_drink["fill"]) > 1.0:
		say("", "It runs over the top.")


func _hand_over() -> void:
	if _drink.is_empty():
		return
	var t := current_ticket()
	if t.is_empty():
		say("", "Nobody asked for a drink.")
		return
	var who := first_name(str(t["name"]))
	t = _with_patience(t)
	if str(_drink["kind"]) == "tea" and _hands_ui != null and is_instance_valid(_hands_ui):
		_hands_ui.call("flash", "cup", 4)
	var v: Dictionary = stand.serve_drink(building_key, t, str(_drink["kind"]), float(_drink["fill"]), bool(_drink["tied"]))
	if not bool(v.get("ok", false)):
		if str(v.get("why", "")) == "empty":
			say("", "Nothing left to pour.")
			return
		say(who, " ".join((v.get("notes", []) as Array).map(func(n) -> String: return tr(str(n)))))
		score_card(v, str(CORN.DRINKS[str(_drink["kind"])]["label"]), t)
		# A wrong drink stays on the table for whoever wanted it; an open bag or a short
		# cup the guest hands back as it is.
		return
	picked = ""
	var made := str(_drink["kind"])
	_drink = {}
	sfx("till", -10.0, 1.2)
	fly(DRINK_TEX + ("cup_tea" if made == "tea" else "bag_limo") + ".png", CUP_M if made == "tea" else BAG_M, local_at(GRATE_AT if made == "tea" else BAG_AT, 0.06), guest_point(t), 0.42, 0.2)
	pop("+$%d" % int(v["amount"]), HAND.get_center() + Vector2(0, 40), RETRO_UI.C_AMBER_LIGHT if int(v["tip"]) > 0 else RETRO_UI.C_BONE)
	score_card(v, str(CORN.DRINKS[str(t["kind"])]["label"]), t)
	if not (v.get("notes", []) as Array).is_empty():
		say(who, " ".join((v["notes"] as Array).map(func(n) -> String: return tr(str(n)))))
	else:
		say(who, ["Lovely and cold.", "Cheers.", "That hits the spot."][_rng.randi() % 3])


func bar_buttons() -> Array:
	return [{"id": "bin", "label": "BIN"}] if not _drink.is_empty() else []


func bar_button(id: String) -> void:
	match id:
		"bin":
			_drink = {}
			_pouring = false
			sfx("scrape", -10.0)
		"books":
			if open_books.is_valid():
				open_books.call()


func _closing() -> void:
	_pouring = false
	_carry = ""
	if _hand_spr != null:
		_hand_spr.visible = false


## The barrel and the lemonade, for the frame's bar.
func bar_text() -> String:
	if building_key == "":
		return ""
	return "TEA %d  LEMONADE %d" % [maxi(0, BUSINESS.stock_of(building_key, "tea")), maxi(0, BUSINESS.stock_of(building_key, "limo"))]


func bar_counts() -> Array:
	if building_key == "":
		return []
	var tea := maxi(0, BUSINESS.stock_of(building_key, "tea"))
	var limo := maxi(0, BUSINESS.stock_of(building_key, "limo"))
	return [{"icon": pic(DRINK_TEX + "cup_tea.png"), "n": "%d" % tea, "warn": tea == 0},
		{"icon": pic(DRINK_TEX + "bag_limo.png"), "n": "%d" % limo, "warn": limo == 0}]


# ── debug (tools/stand_check.gd, tools/stand_shots.gd) ───────────────────────

func debug_click(id: String) -> void:
	down_begin()
	_press(id)
	_release(id)


## Pours for `seconds` as if the tap or the bottle were held.
func debug_pour(seconds: float) -> void:
	if _drink.is_empty():
		return
	_pouring = true
	_tip = 1.0
	var left := seconds
	while left > 0.0:
		_tick(minf(0.05, left))
		left -= 0.05
	_pouring = false


## Holds the pour on (for a picture of it running) or lets go.
func debug_hold(on: bool) -> void:
	_pouring = on


## The drink on the table made as the oldest drink slip wants.
func debug_make_right() -> void:
	var t := current_ticket()
	if t.is_empty():
		return
	_drink = {"kind": str(t["kind"]), "fill": 0.9, "tied": true}
