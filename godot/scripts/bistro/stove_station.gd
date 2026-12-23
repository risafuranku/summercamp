extends "res://scripts/bistro/bistro_station.gd"

## The stove (DESIGN.md §7b): its top is a Build texture (st_stove: the tray at the left,
## the big pan, the deep fryer, the warming rack at the right), the things on it sprites
## in the room.
##   fried cheese  take a breaded slice off the tray and lay it in the pan (drag it to a
##                 place, or a click puts it in the first free one). The column over it
##                 is the side in the oil: golden in the green, black past it. Click the
##                 slice to turn it; golden both sides, drag it to the rack (or click);
##                 black, a click bins it.
##   chips         the bucket fills the basket; a click lowers it into the oil, a click
##                 lifts it: golden onto the rack, pale back in, black in the bin.
## The pan and the fryer go on without you (kitchen.gd); the room's marks say so.

## The places in the pan (the fourth with the heavy pan).
const SLOTS := [Vector2(172, 122), Vector2(240, 124), Vector2(206, 175), Vector2(146, 176)]
const TRAY := Rect2(0, 48, 64, 172)
const BUCKET := Rect2(0, 228, 76, 60)
const FRYER := Rect2(344, 56, 192, 192)
const BASKET_AT := Vector2(440, 140)
const RACK := Rect2(584, 60, 56, 210)
## How high the basket hangs over the oil on its hook, and how deep it sits in it.
const BASKET_UP := 0.2
const BASKET_DOWN := 0.012
const DRAG_FAR := 8.0

var _tray: Array = []
var _bucket: Sprite3D
var _slices: Array = []
var _slice_meters: Array = []
var _spits: Array = []
var _basket: Sprite3D
var _basket2: Sprite3D
var _basket_meter: Sprite3D
var _bubbles: Array = []
var _rack_cheese: Array = []
var _rack_fries: Array = []
var _hand: Sprite3D
var _hand_what := ""
var _press_at := Vector2(-1, -1)
var _far := false
var _sunk := 0.0
var _sunk_v := 0.0
var _swing := 0.0
var _swing_v := 0.0
var _basket_t := 0.0
var _was_down := false
var _drip_t := 0.0
var _sizzle: AudioStreamPlayer


func _build() -> void:
	super._build()
	for i in 8:
		_tray.append(bsprite("cheese_breaded", true, 0.55))
	_bucket = bsprite("chips_bucket")
	put(_bucket, BUCKET.get_center(), 0.02)
	for i in SLOTS.size():
		var s := bsprite("slice_raw")
		put(s, SLOTS[i], 0.012)
		_slices.append(s)
		var m := meter()
		m.position = local_at(SLOTS[i] + Vector2(0, -26), 0.03)
		_slice_meters.append(m)
		var spits: Array = []
		for j in 3:
			spits.append(bsprite("oil_spit"))
		_spits.append(spits)
	_basket = bsprite("basket_empty")
	# The second basket (gear), beside the first, doing what it does.
	_basket2 = bsprite("basket_empty")
	_basket2.visible = false
	_basket_meter = meter(4, 18)
	_basket_meter.position = local_at(Vector2(FRYER.end.x + 12, FRYER.position.y + 40), 0.03)
	for j in 6:
		_bubbles.append(bsprite("oil_spit"))
	for i in 6:
		var c := bsprite("slice_golden_small")
		rest_at(c, RACK.position + Vector2(28, 22 + i * 14), 0.015)
		_rack_cheese.append(c)
		var f := bsprite("chips_rack")
		rest_at(f, RACK.position + Vector2(28, 120 + i * 14), 0.015)
		_rack_fries.append(f)
	_hand = bsprite("slice_raw")
	_hand.visible = false
	_sizzle = AudioStreamPlayer.new()
	var path := "res://assets/sfx/bistro/fryer.mp3"
	if ResourceLoader.exists(path):
		var st = (load(path) as AudioStreamMP3).duplicate()
		st.loop = true
		_sizzle.stream = st
	_sizzle.volume_db = -60.0
	add_child(_sizzle)


func _ks() -> Dictionary:
	return kitchen.site(building_key)


# ── what the state looks like ────────────────────────────────────────────────

func _show() -> void:
	if kitchen == null or building_key == "":
		return
	var s := _ks()
	var st := int(_t * 12.0)
	# The tray: the breaded slices waiting, in two rows (the badly breaded ones last).
	var good := kitchen.prep(building_key, "cheese_raw")
	var bad := kitchen.prep(building_key, "cheese_bad")
	if _hand_what == "tray":
		if good > 0:
			good -= 1
		else:
			bad -= 1
	for i in _tray.size():
		var spr: Sprite3D = _tray[i]
		spr.visible = i < good + bad
		if spr.visible:
			bretex(spr, "cheese_patchy" if i >= good else "cheese_breaded", 0.55)
			put(spr, TRAY.position + Vector2(18 + (i % 2) * 28, 30 + (i / 2) * 26), 0.012 + (i % 2) * 0.002)
	_bucket.visible = kitchen.prep(building_key, "chips_raw") > 0
	# The pan: each slice, the side up as it is, the side down on its column.
	var pans: Array = s["pan"]
	for i in SLOTS.size():
		if i >= pans.size():
			(_slices[i] as Sprite3D).visible = false
			(_slice_meters[i] as Sprite3D).visible = false
			for sp in _spits[i]:
				(sp as Sprite3D).visible = false
			turning("pan:%d" % i, -1)
			continue
		var slot: Dictionary = pans[i]
		var spr: Sprite3D = _slices[i]
		var m: Sprite3D = _slice_meters[i]
		var empty := slot.is_empty() or _hand_what == "slot:%d" % i
		spr.visible = not empty
		m.visible = not slot.is_empty()
		for sp in _spits[i]:
			(sp as Sprite3D).visible = false
		if slot.is_empty():
			turning("pan:%d" % i, -1)
			continue
		if is_new("pan:%d" % i):
			hop(spr)
		var over := turning("pan:%d" % i, int(slot["down"]))
		var bad_s := bool(slot.get("bad", false))
		var up_t := float(slot["t"][1 - int(slot["down"])])
		var down_t := float(slot["t"][int(slot["down"])])
		var burnt := RULES.CHEESE_BURNT_BAD if bad_s else RULES.CHEESE_BURNT
		# Going over, it is its old side that is up for the first half.
		bretex(spr, _slice_tex(up_t if over >= 0.5 else down_t, bad_s))
		put(spr, SLOTS[i], 0.012)
		roll(spr, over, 0.09)
		var down_state := RULES.cheese_side(down_t, bad_s)
		set_meter(m, down_t / (burnt + 2.0), Vector2(RULES.CHEESE_GOLD / (burnt + 2.0), burnt / (burnt + 2.0)), [RETRO_UI.C_BONE, RETRO_UI.C_GREEN, RETRO_UI.C_RED][down_state], down_state == 2)
		if not empty:
			var spits: Array = _spits[i]
			for j in spits.size():
				var sp: Sprite3D = spits[j]
				var k := (st + j * 5 + i * 3) % 8
				sp.visible = k < 5
				put(sp, SLOTS[i] + Vector2(-24 + (k % 4) * 16, -12 + (k / 4) * 26), 0.016)
	# The basket: up on its hook or down in the oil.
	var b: Dictionary = s["basket"]
	var down := str(b["st"]) == "down"
	var bt := float(b["t"])
	var key := "basket_empty"
	if int(b["n"]) > 0:
		key = "basket_gold" if bt >= RULES.FRIES_GOLD else "basket_raw"
	bretex(_basket, key, 2.0)
	_basket.modulate = Color(0.45, 0.35, 0.28) if bt > RULES.FRIES_BURNT else (Color(0.8, 0.7, 0.55) if down else Color(1, 1, 1))
	# On its spring: it drops into the oil, comes up out of it dripping and swings.
	_sink_basket(down)
	put(_basket, BASKET_AT, lerpf(BASKET_UP, BASKET_DOWN, _sunk))
	_basket.rotation.z = _swing
	_basket2.visible = KITCHEN.gear(building_key, "basket2")
	if _basket2.visible:
		bretex(_basket2, key, 2.0)
		_basket2.modulate = _basket.modulate
		put(_basket2, BASKET_AT + Vector2(-62, 0), lerpf(BASKET_UP, BASKET_DOWN, _sunk))
		_basket2.rotation.z = -_swing
	for j in _bubbles.size():
		var bub: Sprite3D = _bubbles[j]
		bub.visible = down
		if down:
			put(bub, Vector2(FRYER.position.x + 14 + fmod(j * 29.0 + st * 4.0, FRYER.size.x - 28), FRYER.position.y + 16 + fmod(j * 17.0 + st * 3.0, FRYER.size.y - 40)), 0.02)
	_basket_meter.visible = int(b["n"]) > 0 and (down or bt > 0.0)
	if _basket_meter.visible:
		var fs := RULES.fries_state(bt)
		set_meter(_basket_meter, bt / (RULES.FRIES_BURNT + 3.0), Vector2(RULES.FRIES_GOLD / (RULES.FRIES_BURNT + 3.0), RULES.FRIES_BURNT / (RULES.FRIES_BURNT + 3.0)), [RETRO_UI.C_BONE, RETRO_UI.C_GREEN, RETRO_UI.C_RED][fs], fs == 2)
	# The rack: what is ready for the pass.
	var cheese := kitchen.prep(building_key, "cheese")
	var fries := kitchen.prep(building_key, "fries")
	show_row("cheese", _rack_cheese, cheese)
	show_row("fries", _rack_fries, fries)


## The basket on its way between its hook and the oil: `_sunk` 0 up, 1 down, on a spring.
func _sink_basket(down: bool) -> void:
	var dt := clampf(_t - _basket_t, 0.0, 0.1)
	_basket_t = _t
	var want := 1.0 if down else 0.0
	if down != _was_down:
		_was_down = down
		if _open_t > 0.2 or not is_open():
			_swing_v += 1.6
	while dt > 0.0:
		var h := minf(dt, 1.0 / 120.0)
		dt -= h
		var was := _sunk
		_sunk_v += ((want - _sunk) * 420.0 - _sunk_v * 30.0) * h
		_sunk = clampf(_sunk + _sunk_v * h, 0.0, 1.04)
		if was < 0.85 and _sunk >= 0.85:
			_bits.burst("fat", local_at(BASKET_AT, 0.02), Vector3.ZERO, 2.4)
		_swing_v += (-_swing * 160.0 - _swing_v * 5.0) * h
		_swing += _swing_v * h
	if not down and _sunk < 0.5 and absf(_swing) > 0.02 and _t - _drip_t > 0.09:
		_drip_t = _t
		_bits.burst("fat", local_at(BASKET_AT + Vector2(randf_range(-20, 20), randf_range(-20, 20)), BASKET_UP), Vector3(0, -0.6, 0), 0.2)


## The side you see: raw, browning, golden, going black.
func _slice_tex(t: float, bad: bool) -> String:
	var burnt := RULES.CHEESE_BURNT_BAD if bad else RULES.CHEESE_BURNT
	if t < RULES.CHEESE_GOLD:
		return "slice_bad" if bad and t < RULES.CHEESE_GOLD * 0.5 else "slice_raw"
	if t < burnt:
		return "slice_golden"
	return "slice_burnt"


# ── what can be used ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	if kitchen == null:
		return out
	var s := _ks()
	var raw := kitchen.prep(building_key, "cheese_raw") + kitchen.prep(building_key, "cheese_bad")
	if raw > 0:
		out.append({"id": "tray", "rect": TRAY, "verb": "Take a breaded slice (%d)" % raw})
	var b: Dictionary = s["basket"]
	var chips := kitchen.prep(building_key, "chips_raw")
	if str(b["st"]) == "up" and int(b["n"]) == 0 and chips > 0:
		out.append({"id": "bucket", "rect": BUCKET, "verb": "Fill the basket with raw chips (%d)" % chips, "carry": {"tex": TEX + "chips_heap.png", "m": dm("chips_heap"), "to": FRYER}})
	if int(b["n"]) > 0:
		out.append({"id": "basket", "node": _basket, "verb": _basket_verb(b)})
	for i in mini(SLOTS.size(), (s["pan"] as Array).size()):
		var slot: Dictionary = s["pan"][i]
		if not slot.is_empty():
			out.append({"id": "slot:%d" % i, "node": _slices[i], "verb": _slot_verb(slot)})
	return out


func _slot_verb(slot: Dictionary) -> String:
	var bad := bool(slot.get("bad", false))
	var down := RULES.cheese_side(float(slot["t"][int(slot["down"])]), bad)
	var up := RULES.cheese_side(float(slot["t"][1 - int(slot["down"])]), bad)
	if down == 2 or up == 2:
		return "Bin the burnt slice"
	if down == 1 and up == 1:
		return "Golden both sides: onto the rack"
	return "Turn the slice"


func _basket_verb(b: Dictionary) -> String:
	if str(b["st"]) == "up":
		return "Lower the basket into the oil"
	match RULES.fries_state(float(b["t"])):
		0:
			return "Lift the basket (still pale)"
		1:
			return "Lift the basket: golden"
	return "Lift the basket: burnt"


# ── the hand ─────────────────────────────────────────────────────────────────

func _press(id: String) -> void:
	_press_at = _mouse
	_far = false
	var s := _ks()
	if id == "tray":
		var bad := kitchen.prep(building_key, "cheese_raw") <= 0
		_hand_what = "tray"
		bretex(_hand, "slice_bad" if bad else "slice_raw")
		_hand.visible = true
		_drag(_mouse_free)
		sfx("tick", -16.0, 1.4)
		return
	if id.begins_with("slot:"):
		var i := int(id.get_slice(":", 1))
		var slot: Dictionary = s["pan"][i]
		if slot.is_empty():
			return
		var bad := bool(slot.get("bad", false))
		var down := RULES.cheese_side(float(slot["t"][int(slot["down"])]), bad)
		var up := RULES.cheese_side(float(slot["t"][1 - int(slot["down"])]), bad)
		if down == 1 and up == 1:
			# Golden: picked up, to the rack.
			_hand_what = id
			bretex(_hand, "slice_golden")
			_hand.visible = true
			_drag(_mouse_free)
		return
	if id == "bucket":
		_fill_basket()
		return
	if id == "basket":
		_basket_click()


func _drag(at: Vector2) -> void:
	if _hand_what == "" or at.x < -500.0:
		return
	if _press_at.x >= 0.0 and at.distance_to(_press_at) > DRAG_FAR:
		_far = true
	# Where it would go lights up: the free place in the pan, the rack.
	if not _far:
		mark_target(Rect2())
	elif _hand_what == "tray":
		var slot := _slot_near(at)
		mark_target(Rect2(SLOTS[slot] - Vector2(32, 20), Vector2(64, 40)) if slot >= 0 else Rect2())
	else:
		mark_target(RACK if RACK.grow(30.0).has_point(at) else Rect2())


func _release(id: String) -> void:
	var what := _hand_what
	_hand_what = ""
	_hand.visible = false
	mark_target(Rect2())
	var at := _mouse_free
	if what == "tray":
		var slot := _slot_near(at) if _far else _first_free()
		if slot < 0:
			if _far:
				return
			say("", "The pan is full.")
			return
		_lay_slice(slot)
		return
	if what.begins_with("slot:"):
		if _far and not RACK.grow(30.0).has_point(at):
			return
		_to_rack(int(what.get_slice(":", 1)))
		return
	if id.begins_with("slot:") and what == "":
		_slot_click(int(id.get_slice(":", 1)))


## The free place in the pan nearest a point (-1 none near).
func _slot_near(at: Vector2) -> int:
	var best := -1
	var best_d := 64.0
	for i in mini(SLOTS.size(), (_ks()["pan"] as Array).size()):
		if not (_ks()["pan"][i] as Dictionary).is_empty():
			continue
		var d := at.distance_to(SLOTS[i])
		if d < best_d:
			best_d = d
			best = i
	return best


func _first_free() -> int:
	for i in mini(SLOTS.size(), (_ks()["pan"] as Array).size()):
		if (_ks()["pan"][i] as Dictionary).is_empty():
			return i
	return -1


func _lay_slice(slot: int) -> void:
	var bad := false
	if not kitchen.take(building_key, "cheese_raw"):
		if not kitchen.take(building_key, "cheese_bad"):
			sfx("tick", -14.0, 0.7)
			return
		bad = true
	kitchen.act(building_key, "pan", [slot, {"bad": bad, "down": 0, "t": [0.0, 0.0]}])
	burst("fat", SLOTS[slot], 0.015, Vector3.ZERO, 1.6)
	sfx("sizzle_in", -6.0, randf_range(0.95, 1.05))


func _slot_click(i: int) -> void:
	var slot: Dictionary = (_ks()["pan"][i] as Dictionary).duplicate(true)
	if slot.is_empty():
		return
	var bad := bool(slot.get("bad", false))
	var down := RULES.cheese_side(float(slot["t"][int(slot["down"])]), bad)
	var up := RULES.cheese_side(float(slot["t"][1 - int(slot["down"])]), bad)
	if down == 2 or up == 2:
		kitchen.act(building_key, "pan", [i, {}])
		pop("BURNT", SLOTS[i] - Vector2(0, 20), RETRO_UI.C_RED_LIGHT)
		sfx("scrape", -8.0)
		return
	slot["down"] = 1 - int(slot["down"])
	kitchen.act(building_key, "pan", [i, slot])
	burst("fat", SLOTS[i], 0.015, Vector3.ZERO, 1.2)
	sfx("flip", -8.0, randf_range(0.9, 1.1))


func _to_rack(i: int) -> void:
	if not kitchen.room_for(building_key, "cheese"):
		say("", "The rack is full.")
		return
	var q: float = KITCHEN.slice_quality(_ks()["pan"][i])
	kitchen.act(building_key, "pan", [i, {}])
	kitchen.act(building_key, "prep", ["cheese", 1, [q]])
	pop("+1", RACK.get_center() + Vector2(0, -60), RETRO_UI.C_GREEN_LIGHT)
	sfx("plate_down", -10.0, 1.2)


func _fill_basket() -> void:
	var n := mini(KITCHEN.basket_portions(building_key), kitchen.prep(building_key, "chips_raw"))
	if n <= 0:
		return
	kitchen.act(building_key, "prep", ["chips_raw", -n])
	kitchen.act(building_key, "basket", [{"st": "up", "t": 0.0, "n": n}])
	sfx("chips_load", -8.0)


func _basket_click() -> void:
	var b: Dictionary = (_ks()["basket"] as Dictionary).duplicate()
	if int(b["n"]) == 0:
		return
	if str(b["st"]) == "up":
		b["st"] = "down"
		kitchen.act(building_key, "basket", [b])
		sfx("basket_drop", -4.0)
		return
	var st := RULES.fries_state(float(b["t"]))
	if st == 2:
		kitchen.act(building_key, "basket", [{"st": "up", "t": 0.0, "n": 0}])
		pop("BURNT", BASKET_AT, RETRO_UI.C_RED_LIGHT)
		sfx("scrape", -8.0)
	elif st == 0:
		b["st"] = "up"
		kitchen.act(building_key, "basket", [b])
		say("", "Pale and limp. Back in with them.")
		sfx("basket_lift", -8.0)
	else:
		var room_left := mini(int(b["n"]), int(RULES.PREP_CAP["fries"]) - kitchen.prep(building_key, "fries"))
		if room_left <= 0:
			say("", "The rack is full.")
			b["st"] = "up"
			kitchen.act(building_key, "basket", [b])
			return
		var fq: float = KITCHEN.fries_quality(float(b["t"]))
		var qs: Array = []
		for k in room_left:
			qs.append(fq)
		kitchen.act(building_key, "basket", [{"st": "up", "t": 0.0, "n": 0}])
		kitchen.act(building_key, "prep", ["fries", room_left, qs])
		pop("+%d" % room_left, RACK.get_center() + Vector2(0, 40), RETRO_UI.C_GREEN_LIGHT)
		sfx("basket_lift", -6.0)


func _tick(delta: float) -> void:
	if _hand_what != "" and _hand.visible and _mouse_free.x > -500.0:
		hold(_hand, 0.07)
	if kitchen == null:
		return
	var st: Dictionary = kitchen.stove_state(building_key)
	var want := -30.0
	if bool(st["cooking"]):
		want = -9.0
	if str(_ks()["basket"]["st"]) == "down":
		want = -4.0
	_sizzle.volume_db = move_toward(_sizzle.volume_db, want, delta * 40.0)


func _opened() -> void:
	if _sizzle.stream != null:
		_sizzle.play()


func _closing() -> void:
	_sizzle.stop()
	_hand_what = ""
	_hand.visible = false


## The tongs over the pan and the basket, the bare glove for the tray and the bucket.
func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	if id.begins_with("slot:") or id == "basket":
		return "tongs_bare"
	return "open"

# ── debug (tools/bistro_shots.gd, tools/bistro_coop.gd) ──────────────────────

## As a player would: a slice from the tray into the first free place.
func debug_lay() -> void:
	var i := _first_free()
	if i >= 0:
		_lay_slice(i)


func debug_click(id: String) -> void:
	if id.begins_with("slot:"):
		var i := int(id.get_slice(":", 1))
		var slot: Dictionary = _ks()["pan"][i]
		if slot.is_empty():
			return
		var bad := bool(slot.get("bad", false))
		if RULES.cheese_side(float(slot["t"][0]), bad) == 1 and RULES.cheese_side(float(slot["t"][1]), bad) == 1:
			_to_rack(i)
		else:
			_slot_click(i)
	elif id == "bucket":
		_fill_basket()
	elif id == "basket":
		_basket_click()


# ── the frame: the next step, the tab ────────────────────────────────────────

## What is best to do at the stove now: a burnt slice out, a golden side turned or both
## onto the rack, the golden chips up; a breaded slice into the pan while fried cheese is
## wanted, the basket filled and lowered while chips are; the cellar when its trays are
## bare; the pass when it all waits there.
func next_hint() -> Dictionary:
	if kitchen == null or building_key == "":
		return {}
	var s := _ks()
	for i in mini(SLOTS.size(), (s["pan"] as Array).size()):
		var slot: Dictionary = s["pan"][i]
		if slot.is_empty():
			continue
		var bad := bool(slot.get("bad", false))
		var down := RULES.cheese_side(float(slot["t"][int(slot["down"])]), bad)
		var up := RULES.cheese_side(float(slot["t"][1 - int(slot["down"])]), bad)
		if down >= 1 or up == 2:
			return {"node": _slices[i], "gesture": "click"}
	var b: Dictionary = s["basket"]
	if str(b["st"]) == "down" and RULES.fries_state(float(b["t"])) >= 1:
		return {"node": _basket, "gesture": "click"}
	if str(b["st"]) == "up" and int(b["n"]) > 0:
		return {"node": _basket, "gesture": "click"}
	var in_pan := 0
	var free := -1
	for i in mini(SLOTS.size(), (s["pan"] as Array).size()):
		if (s["pan"][i] as Dictionary).is_empty():
			if free < 0:
				free = i
		else:
			in_pan += 1
	if wanted("cheese") > in_pan and free >= 0:
		if kitchen.prep(building_key, "cheese_raw") + kitchen.prep(building_key, "cheese_bad") > 0:
			return {"rect": TRAY, "gesture": "drag", "to": SLOTS[free]}
		return {"tab": "breading"}
	if wanted("fries") > int(b["n"]) and str(b["st"]) == "up" and int(b["n"]) == 0:
		if kitchen.prep(building_key, "chips_raw") > 0:
			return {"rect": BUCKET, "gesture": "click"}
		return {"tab": "potatoes"}
	if not kitchen.tickets(building_key, "pass").is_empty():
		return {"tab": "pass"}
	return {}


## Something going black: red; something golden waiting to come out: amber.
func alert() -> int:
	if kitchen == null or building_key == "":
		return 0
	var st: Dictionary = kitchen.stove_state(building_key)
	if bool(st["burning"]):
		return 2
	if bool(st["ready"]) or wanted("cheese") > 0 or wanted("fries") > 0:
		return 1
	return 0


## The others see the slice or the basket in your hand and the slices you turn (station3d
## coop_view).
func _coop_vars() -> Array:
	return ["_hand_what"]


func _coop_sprites() -> Array:
	return ["_hand"]

## The others in the kitchen hear the fryer while the pan cooks or the basket is down
## (station3d _room_loop; the cook at the stove hears its own _sizzle).
func _room_loop() -> Dictionary:
	if kitchen == null:
		return {}
	if str(_ks()["basket"]["st"]) == "down":
		return {"stream": _sizzle.stream, "db": -4.0}
	if bool(kitchen.stove_state(building_key)["cooking"]):
		return {"stream": _sizzle.stream, "db": -9.0}
	return {}
