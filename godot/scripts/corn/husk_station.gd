extends "res://scripts/corn/corn_station.gd"

## The husking at the corn stand (DESIGN.md §7b "The corn stand"), worked on the stand's
## counter beside the pot: the crate of cobs in their husks at the left (as many in it as the
## stand has), the table, the bowl the husked ones go in and the tub for the husks at the
## right. Models since 23. 12. (tools/blender/props_stand.py).
##   the crate   carry a cob in its husk to the table (one off the books' cobs); a click too
##   the cob     hold the button on it and pull away: the leaf peels back from the tip after
##               your fist, the cob gives with it, and it tears off and flies into the bucket
##               (four leaves; two with the husking table, gear); then the silk at its tip:
##               rub it off, or a click a tuft (three)
##   clean       carry it to the bowl, or straight into the pot beyond it; a click: the bowl

## On the counter (design px, stand_layout.SURFACES: 2 mm a px).
const CRATE := Rect2(10, 15, 165, 265)
const TABLE_AT := Vector2(320, 196)
const BOWL := Rect2(488, 30, 115, 110)
## The cobs in it [from its middle, how high, turned]: one along its bottom, one either side,
## the rest heaped on them.
const BOWL_SPOTS := [[Vector2(0, 2), 0.044, 0.1], [Vector2(-2, -20), 0.058, -0.12], [Vector2(3, 24), 0.058, 0.16],
	[Vector2(-5, -9), 0.092, 0.5], [Vector2(6, 13), 0.094, 0.3], [Vector2(0, 2), 0.128, -0.45]]
const BUCKET := Rect2(482, 155, 155, 160)
## The cob on the table (a quarter bigger than the crate's from 2. 11., S25: "it is tiny,
## mostly you look at the corn"); the husked ones in the bowl stay as they were.
const COB_M := 0.26
const BOWL_COB_M := 0.16
## A pull this long (design px) takes a leaf off.
const PULL := 46.0
## The leaf being peeled, bent in this many pieces from the stem to the tip.
const PEEL := 4
## Where a cob from the crate may be let go; the pot from here (the counter's picture goes
## on from this one's edge); how far a rub goes for a tuft.
const TABLE_ZONE := Rect2(170, 40, 310, 300)
const POT_HERE := Rect2(665, 108, 140, 128)
const RUB := 18.0

## The cob on the table: {leaves, silk} ({} none). Yours alone (taken off the books).
var _cob: Dictionary = {}
var _cob_spr: Sprite3D
## The leaves still on it, each round its own quarter of it; how far the cob is turned about
## its length (the next leaf comes up under the hand).
var _leaf_spr: Array = []
var _roll := 0.0
var _roll_t := 0.0
var _silk_spr: Array = []
var _bowl_spr: Array = []
var _flying: Array = []          # {sprite, from, to: Vector3, t, turn, spin}
var _pull_from := Vector2(-1, -1)
var _peel_spr: Array = []
## The cob pushed about on the table by the work (metres), dying away.
var _nudge := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
## Opens the books (set by the stand's view).
var open_books: Callable
## In the hand: "" nothing, "new" a cob from the crate, "clean" the husked one off the table.
var _carry := ""
var _hand_cob: Sprite3D
var _rub_from := Vector2(-1, -1)


## The husking table once bought, under the cob being husked.
var _gear_table: Node3D
## What stands on this end of the counter; the crate's cobs, the first out first.
var bowl_model: Node3D
var _crate: Node3D
var _tub: Node3D
var _crate_cobs: Array = []


func _build() -> void:
	super._build()
	_rng.randomize()
	_gear_table = model("husk_board", TABLE_AT)
	_gear_table.visible = false
	_crate = model("stand_crate", CRATE.get_center())
	_fill_crate()
	bowl_model = model("stand_bowl", BOWL.get_center())
	_tub = model("stand_bucket", BUCKET.get_center())
	_fill_tub()
	_cob_spr = across("cob_raw", COB_M)
	_cob_spr.visible = false
	_hand_cob = across("cob_husk", COB_M)
	_hand_cob.visible = false
	for i in CORN.LEAVES:
		var l := across("husk_shell", COB_M)
		l.visible = false
		_leaf_spr.append(l)
	for i in PEEL:
		var piece := across("husk_leaf", COB_M * 0.95)
		piece.visible = false
		piece.region_enabled = true
		if piece.texture != null:
			var h := float(piece.texture.get_height())
			var y0 := roundf(h * float(PEEL - 1 - i) / PEEL)
			piece.region_rect = Rect2(0, y0, piece.texture.get_width(), roundf(h * float(PEEL - i) / PEEL) - y0)
		_peel_spr.append(piece)
	for i in CORN.SILK:
		# (Hanging off the tip, its root at the cob.)
		var s := across("silk", 0.055, 0.35 * float(i - 1))
		on_foot(s)
		s.visible = false
		_silk_spr.append(s)
	for i in BOWL_SPOTS.size():
		var b := lying("cob_raw", BOWL_COB_M, float(BOWL_SPOTS[i][2]))
		b.visible = false
		_bowl_spr.append(b)


## The cobs in the crate, three layers of them lying across it, each a little its own way
## (the same on every machine).
func _fill_crate() -> void:
	var jit := RandomNumberGenerator.new()
	jit.seed = 98
	for layer in 3:
		var n := 7 - layer
		for i in n:
			var c := KIT.prop(_crate, "cob_husk", Vector3(jit.randf_range(-0.03, 0.03), 0.048 + 0.05 * float(layer), (float(i) - float(n - 1) * 0.5) * 0.066), 0.0, 0.93, false)
			var tip := 1.0 if jit.randf() < 0.5 else -1.0
			c.basis = Basis(Vector3.UP, jit.randf_range(-0.13, 0.13)) * Basis(Vector3.BACK, PI * 0.5 * tip) * Basis(Vector3.UP, jit.randf_range(0.0, TAU)) * Basis().scaled(Vector3.ONE * 0.93)
			c.position.x += 0.1 * tip
			_crate_cobs.push_front(c)


## The husks already in the tub.
func _fill_tub() -> void:
	var jit := RandomNumberGenerator.new()
	jit.seed = 12
	for i in 9:
		var l := KIT.prop(_tub, "husk_leaf", Vector3.ZERO, 0.0, 0.9, false)
		var yaw := TAU * float(i) / 9.0 + jit.randf_range(-0.3, 0.3)
		l.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5 - jit.randf_range(0.0, 0.3)) * Basis().scaled(Vector3.ONE * 0.9)
		l.position = Basis(Vector3.UP, yaw) * Vector3(jit.randf_range(-0.05, 0.05), 0.03 + 0.007 * float(i), -0.1)


# ── what the state looks like ────────────────────────────────────────────────

func _show() -> void:
	if stand == null or building_key == "":
		return
	_gear_table.visible = BUSINESS.has_gear(building_key, "table")
	var stock := BUSINESS.stock_of(building_key, "cobs")
	for i in _crate_cobs.size():
		(_crate_cobs[i] as Node3D).visible = stock < 0 or _crate_cobs.size() - i <= stock
	var n := int(stand.bowl(building_key))
	for i in _bowl_spr.size():
		var b: Sprite3D = _bowl_spr[i]
		b.visible = i < n
		put(b, BOWL.get_center() + (BOWL_SPOTS[i][0] as Vector2), float(BOWL_SPOTS[i][1]))
	var on := not _cob.is_empty()
	_cob_spr.visible = on
	if on:
		var leaves := int(_cob["leaves"])
		_turn_cob(leaves)
		if _carry != "clean":
			put(_cob_spr, TABLE_AT, 0.06 if _gear_table.visible else 0.043)
			_cob_spr.position += _nudge
		# What is on it goes with it (down from the hand, and as it is pulled about).
		var at := _cob_spr.position
		for i in _leaf_spr.size():
			var l: Sprite3D = _leaf_spr[i]
			l.visible = i < leaves and not (_peeling() and i == leaves - 1)
			l.position = at
			l.scale = _cob_spr.scale
		var silk := int(_cob["silk"])
		for i in _silk_spr.size():
			var s: Sprite3D = _silk_spr[i]
			s.visible = leaves == 0 and i < silk
			# At the cob's tip (it lies across, its tip at the left).
			s.position = at + Vector3(COB_M * 0.47, 0.004 * float(i), 0.004 + 0.002 * float(i))
	else:
		for l in _leaf_spr:
			(l as Sprite3D).visible = false
		for s in _silk_spr:
			(s as Sprite3D).visible = false
	_show_peel()
	# What was torn off, turning over on its way into the bucket.
	for f in _flying:
		var k := clampf(float(f["t"]) / FLY_SEC, 0.0, 1.0)
		var s: Sprite3D = f["sprite"]
		var from: Vector3 = f["from"]
		var to: Vector3 = f["to"]
		s.position = from.lerp(to, 1.0 - pow(1.0 - k, 1.6)) + Vector3(0, sin(k * PI) * 0.16, 0)
		s.rotation.z = float(f["turn"]) + float(f["spin"]) * k


const FLY_SEC := 0.46


## The cob turned about its length so that the next leaf to pull (the last of `leaves`) lies
## open to the eye over the counter; the leaves go round with it.
func _turn_cob(leaves: int) -> void:
	var up := -atan2(cam_up, cam_back)
	var all := maxi(1, int(stand.leaves(building_key)))
	var apart := TAU / float(all)
	if leaves > 0:
		var goal := up - apart * float(leaves - 1)
		var past := clampf(_t - _roll_t, 0.0, 0.2)
		_roll = lerp_angle(_roll, goal, 1.0 - exp(-13.0 * past)) if _cob_spr.visible and past < 0.2 else goal
	_roll_t = _t
	_roll_body(_cob_spr, _roll)
	for i in _leaf_spr.size():
		_roll_body(_leaf_spr[i], _roll + apart * float(i))


static func _roll_body(s: Sprite3D, by: float) -> void:
	var body := BODIES.of(s)
	if body != null:
		body.rotation.y = by


func _peeling() -> bool:
	return _pull_from.x >= 0.0 and not _cob.is_empty() and int(_cob["leaves"]) > 0 and _open


## A thing lying on the table the way the cob does: its stem at the left, its tip at the
## right (the hand comes in from the right: the leaf it peels lies open to the eye).
func across(name: String, metres: float, yaw := 0.0) -> Sprite3D:
	return lying(name, metres, yaw, true)


## How far the leaf in the fist is pulled, 0..1 (1: it comes off).
func _pulled() -> float:
	return clampf(_mouse_free.distance_to(_pull_from) / PULL, 0.0, 1.0) if _peeling() else 0.0


## The leaf in the fist, bent from the stem it still hangs on to the hand: the pieces of a
## chain laid from the one to the other in the plane the cobs lie in.
func _show_peel() -> void:
	var on := _peeling()
	for s in _peel_spr:
		(s as Sprite3D).visible = on
	if not on:
		return
	var lean := atan2(cam_up, cam_back)
	var up := Vector3(0, cos(lean), -sin(lean))
	var out := Vector3(0, sin(lean), cos(lean))
	var stem := _cob_spr.position - Vector3(COB_M * 0.47, 0, 0)
	var length := COB_M * 0.95
	var bit := length / float(PEEL)
	var hand := held_at(0.05) - stem
	var k := _pulled()
	# (The fist closes on the leaf where it is: the tip comes to it as you pull.)
	var goal := Vector2(length, 0.0).lerp(Vector2(hand.x, hand.dot(up)), smoothstep(0.0, 0.35, k))
	if goal.length() > length * 1.04:
		goal = goal.normalized() * length * 1.04
	var pts: Array[Vector2] = []
	for i in PEEL + 1:
		# (Bellied out, so that what is slack hangs in a bow.)
		pts.append(Vector2(bit * float(i), sin(float(i) / PEEL * PI) * 0.05 * k))
	for pass_i in 6:
		pts[PEEL] = goal
		for i in range(PEEL - 1, 0, -1):
			pts[i] = pts[i + 1] + (pts[i] - pts[i + 1]).normalized() * bit
		pts[0] = Vector2.ZERO
		for i in range(1, PEEL + 1):
			pts[i] = pts[i - 1] + (pts[i] - pts[i - 1]).normalized() * bit
	for i in PEEL:
		var s: Sprite3D = _peel_spr[i]
		var a := pts[i]
		var b := pts[i + 1]
		var mid := (a + b) * 0.5
		s.position = stem + Vector3(mid.x, 0, 0) + up * mid.y + out * (0.042 + 0.002 * float(i))
		s.rotation = Vector3(-lean, 0.0, -PI * 0.5 + atan2(b.y - a.y, b.x - a.x))


# ── what can be used ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	if stand == null:
		return out
	if _cob.is_empty():
		var n := maxi(0, BUSINESS.stock_of(building_key, "cobs"))
		out.append({"id": "crate", "rect": CRATE, "on": [_crate], "verb": "A cob from the crate (%d)" % n if n > 0 else "The crate is empty: order corn in the books"})
	else:
		var verb := "Into the bowl"
		if int(_cob["leaves"]) > 0:
			verb = "Hold and pull a leaf off (%d)" % int(_cob["leaves"])
		elif int(_cob["silk"]) > 0:
			verb = "Pick the silk off (%d)" % int(_cob["silk"])
		out.append({"id": "cob", "node": _cob_spr, "verb": verb})
		if int(_cob["leaves"]) == 0 and int(_cob["silk"]) == 0:
			out.append({"id": "bowl", "rect": BOWL, "on": [bowl_model], "verb": "Into the bowl (%d in it)" % int(stand.bowl(building_key))})
	return out


## The bare glove, a fist on what it holds: the leaf in it is the cob's own.
func hand_tool() -> String:
	return "open"


func _press(id: String) -> void:
	match id:
		"crate":
			if BUSINESS.stock_of(building_key, "cobs") == 0:
				_take()
				return
			_carry = "new"
			_hand_cob.visible = true
			hold(_hand_cob)
			mark_target(Rect2(TABLE_AT - Vector2(88.0, 58.0), Vector2(176.0, 116.0)))
		"cob":
			if int(_cob["leaves"]) > 0:
				sfx("husk_grab", -12.0, _rng.randf_range(0.95, 1.1))
				_pull_from = _mouse_free
			elif int(_cob["silk"]) > 0:
				_pick_silk()
				_rub_from = _mouse_free
			else:
				_carry = "clean"
				mark_target(BOWL)
		"bowl":
			if not _cob.is_empty() and int(_cob["leaves"]) == 0 and int(_cob["silk"]) == 0:
				_into_bowl()


func _pick_silk() -> void:
	var tuft: Sprite3D = _silk_spr[clampi(int(_cob["silk"]) - 1, 0, _silk_spr.size() - 1)]
	_cob["silk"] = int(_cob["silk"]) - 1
	sfx("husk_grab", -18.0, _rng.randf_range(1.5, 1.8))
	_burst_at("silk", tuft.position + Vector3(0.02, 0.01, 0.0))
	_throw(across("silk", 0.055, 0.2), tuft.position)
	_nudge += Vector3(0.006, 0, 0)
	if int(_cob["silk"]) == 0:
		# Clean: ready to go.
		sfx("tick", -12.0, 1.5)


## `s` torn off at `from`, into the bucket.
func _throw(s: Sprite3D, from: Vector3) -> void:
	var into := BUCKET.get_center() + Vector2(_rng.randf_range(-26, 26), _rng.randf_range(-20, 20))
	_flying.append({"sprite": s, "from": from, "to": local_at(into, 0.03), "t": 0.0, "turn": s.rotation.z, "spin": _rng.randf_range(2.6, 4.4) * (1.0 if _rng.randf() < 0.5 else -1.0)})


func _drag(at: Vector2) -> void:
	if _rub_from.x > -9000.0 and _rub_from != Vector2(-1, -1) and not _cob.is_empty() and int(_cob["silk"]) > 0 and at.distance_to(_rub_from) >= RUB:
		_pick_silk()
		_rub_from = at
	if _pull_from.x < 0.0 or at.x < -500.0 or _cob.is_empty():
		return
	if at.distance_to(_pull_from) >= PULL and int(_cob["leaves"]) > 0:
		var way := local_at(at) - local_at(_pull_from)
		_cob["leaves"] = int(_cob["leaves"]) - 1
		_pull_from = Vector2(-1, -1)
		var last := _peel_spr[PEEL - 1] as Sprite3D
		var l := lying("husk_leaf", COB_M * 0.95)
		l.rotation = last.rotation if last.visible else Vector3(0.0, 0.0, PI * 0.5 + 0.4)
		_throw(l, held_at(0.05))
		sfx("leaf_tear", -10.0, _rng.randf_range(0.9, 1.1))
		_burst_at("leaf", _cob_spr.position + Vector3(-COB_M * 0.4, 0.01, 0.01), way.normalized() * 0.35)
		# It lets go: the cob springs back, the fist goes on.
		_nudge = -way.normalized() * 0.012
		if _hands_ui != null and is_instance_valid(_hands_ui):
			_hands_ui.call("jolt", Vector2(way.x, way.z).normalized() * 12.0)


func _release(_id: String) -> void:
	_pull_from = Vector2(-1, -1)
	_rub_from = Vector2(-1, -1)
	var had := _carry
	_carry = ""
	_hand_cob.visible = false
	mark_target(Rect2())
	var at := held_px()
	if had == "new" and (was_click() or TABLE_ZONE.has_point(at)):
		_take()
	elif had == "clean" and not _cob.is_empty():
		if was_click() or BOWL.grow(30.0).has_point(at):
			_into_bowl()
		elif POT_HERE.grow(20.0).has_point(at) and stand.free_slot(building_key) >= 0:
			_into_pot()


## Straight into the pot beyond the bowl (it stands right there, past the table's end).
func _into_pot() -> void:
	_cob = {}
	stand.act(building_key, "husked", [1])
	stand.act(building_key, "in", [stand.new_id(), stand.free_slot(building_key)])
	burst("splash", held_px(), 0.05)
	sfx("cob_in", -8.0, _rng.randf_range(0.95, 1.05))
	sfx("splash", -16.0, _rng.randf_range(1.1, 1.3))


func _take() -> void:
	if BUSINESS.stock_of(building_key, "cobs") == 0:
		say("", "The crate is empty.")
		sfx("tick", -14.0, 0.7)
		return
	if CoreRoot != null and INSTANCE.core(self).actions != null and BUSINESS.stock_of(building_key, "cobs") > 0:
		if not INSTANCE.core(self).actions.biz_take(building_key, {"cobs": 1}):
			return
	_cob = {"leaves": int(stand.leaves(building_key)), "silk": CORN.SILK}
	sfx("plate_down", -12.0, 0.8)
	hop(_cob_spr)


func _into_bowl() -> void:
	_cob = {}
	stand.act(building_key, "husked", [1])
	sfx("plate_down", -10.0, 1.1)
	var n := int(stand.bowl(building_key))
	if n > 0 and n <= _bowl_spr.size():
		hop(_bowl_spr[n - 1])


## Co-op: the cob being husked and what is carried go to the others (station3d).
func _coop_vars() -> Array:
	return ["_cob", "_carry"]


func _coop_sprites() -> Array:
	return ["_hand_cob", "_cob_spr"]


func _tick(delta: float) -> void:
	if _carry == "new":
		hold(_hand_cob)
	elif _carry == "clean":
		hold(_cob_spr)
	# The cob gives a little after the leaf in the fist and shivers before it tears.
	var pull := _pulled()
	var want := Vector3.ZERO
	if pull > 0.0:
		var way := local_at(_mouse_free) - local_at(_pull_from)
		want = way.normalized() * 0.014 * pull * pull
		if pull > 0.6:
			want += Vector3(0.0012 if int(_t * 24.0) % 2 == 0 else -0.0012, 0, 0)
	_nudge = _nudge.lerp(want, 1.0 - exp(-22.0 * delta))
	for f in _flying:
		f["t"] = float(f["t"]) + delta
	var keep: Array = []
	for f in _flying:
		if float(f["t"]) > FLY_SEC:
			_burst_at("leaf", (f["sprite"] as Node3D).position, Vector3.ZERO, 0.4)
			(f["sprite"] as Node).queue_free()
		else:
			keep.append(f)
	_flying = keep


func _closing() -> void:
	_pull_from = Vector2(-1, -1)
	_rub_from = Vector2(-1, -1)
	_carry = ""
	_nudge = Vector3.ZERO
	for f in _flying:
		(f["sprite"] as Node).queue_free()
	_flying.clear()
	if _hand_cob != null:
		_hand_cob.visible = false


func bar_buttons() -> Array:
	return []


func bar_button(id: String) -> void:
	if id == "books" and open_books.is_valid():
		open_books.call()


# ── the frame: the next step, the tab ────────────────────────────────────────

## What is best to do here now: pull the leaves (a drag up off the cob), pick the silk,
## into the bowl; a cob from the crate while the bowl and the pot have fewer than are
## wanted; the counter when there is enough.
func next_hint() -> Dictionary:
	if stand == null or building_key == "":
		return {}
	if not _cob.is_empty():
		if int(_cob["leaves"]) > 0:
			return {"node": _cob_spr, "gesture": "drag", "to": TABLE_AT + Vector2(0, -90)}
		if int(_cob["silk"]) > 0:
			return {"node": _cob_spr, "gesture": "rub"}
		return {"node": _cob_spr, "gesture": "drag", "to": BOWL.get_center()}
	var wanted := cob_tickets().size()
	var ready := int(stand.bowl(building_key)) + (stand.pot(building_key) as Array).size()
	if wanted > ready and BUSINESS.stock_of(building_key, "cobs") != 0:
		return {"rect": CRATE, "gesture": "drag", "to": TABLE_AT}
	if wanted > 0:
		return {"tab": "counter"}
	return {}


## The bowl empty and somebody waiting for a cob: amber.
func alert() -> int:
	if stand == null or building_key == "":
		return 0
	var wanted := cob_tickets().size()
	return 1 if wanted > int(stand.bowl(building_key)) + (stand.pot(building_key) as Array).size() else 0


# ── debug (tools/stand_check.gd, tools/stand_shots.gd) ───────────────────────

func debug_click(id: String) -> void:
	down_begin()
	_press(id)
	_release(id)


## The cob on the table husked clean at once (a leaf pull is a press and a drag).
func debug_husk() -> void:
	if _cob.is_empty():
		_take()
	if not _cob.is_empty():
		_cob["leaves"] = 0
		_cob["silk"] = 0


## Pulls one leaf (as a press and a drag would).
func debug_pull() -> void:
	if not _cob.is_empty() and int(_cob["leaves"]) > 0:
		_pull_from = TABLE_AT
		_drag(TABLE_AT + Vector2(0, -PULL - 2.0))
