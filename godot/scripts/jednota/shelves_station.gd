extends "res://scripts/jednota/jednota_station.gd"

## The shelves (DESIGN.md §7b "The Jednota"): the long green rack at the back of the shop
## and the cage trolley beside it, worked standing in front of them (a wall:
## jednota_layout.SURFACES "shelves", the rack's picture st_rack its own quad). Every good
## has its place on the rack (jednota_rules.PLANOGRAM), a little picture of it on the
## shelf's edge; what is on the rack stands there, one by one (the shop's state: the
## guests take from it). The boxes made up in the storeroom wait on the trolley: take one
## (press on it), carry it to its place and let go: its goods go up onto the shelf as far
## as there is room; anywhere else it goes back on the trolley.

const STATION_SIZE := Vector2(3.0, 1.6875)
## The rack in the station's design pixels (jednota_layout RACK_*): its shelves' tops
## (where the goods stand), how much room is over each, the shelves' inner ends.
const SHELF_Y := [126.5, 197.0, 262.4, 327.7]
const SHELF_ROOM := [38.0, 56.0, 49.0, 47.0]
const SHELF_X := Vector2(13.0, 456.0)
const TROLLEY_AT := Vector2(538, 360)
const TROLLEY_M := 1.3
const TROLLEY_OUT := 0.42
const BOX_M := 0.27
const GOOD_M := {"bread": 0.2, "roll": 0.19, "salami": 0.21, "milk": 0.2, "pickles": 0.15, "beer": 0.22,
	"icecream": 0.14, "sweets": 0.13, "veg": 0.17, "soap": 0.1, "cards": 0.09, "magazine": 0.18, "rum": 0.24}
const MAX_UNITS := 8
const TROLLEY_PLACES := 8

## good -> [Sprite3D, ...] standing on its place.
var _units: Dictionary = {}
## good -> how many stand there now on the screen (it catches up with the state in steps).
var _shown: Dictionary = {}
var _labels: Array = []
var _trolley: Sprite3D
## The boxes on the trolley: [{box: Sprite3D, icon: Sprite3D, good}].
var _boxes: Array = []
var _held_box: Dictionary = {}
## The good of the box in the hand ("" none): plain, so the others see it off the trolley.
var _held_good := ""
## When the next thing may go up onto its shelf.
var _step_at := 0.0
const STEP_UP_SEC := 0.09
## The good of each box on the trolley, in the order they stand; the one in the hand.
var _on_trolley: Array = []
var _held_i := -1
## The box held at its shelf while the goods go up out of it: {box, icon, good}.
var _emptying: Dictionary = {}
var _cap_shown := -1


func _build() -> void:
	super._build()
	for g in RULES.all_goods():
		var list: Array = []
		for i in MAX_UNITS:
			var s := jsprite("goods_" + g, float(GOOD_M.get(g, 0.18)))
			s.visible = false
			list.append(s)
		_units[g] = list
		_shown[g] = -1
		# The little picture on the shelf's edge: what goes there.
		var r := slot_rect(g)
		var lab := jsprite("goods_" + g, 0.05)
		put(lab, Vector2(r.position.x + 16.0, r.end.y + 1.0), 0.03)
		_labels.append(lab)
	_trolley = jsprite("trolley", TROLLEY_M)
	put(_trolley, TROLLEY_AT, TROLLEY_OUT)
	for i in TROLLEY_PLACES:
		var b := jsprite("box_closed", BOX_M)
		var ic := jsprite("goods_bread", 0.11)
		b.visible = false
		ic.visible = false
		_boxes.append({"box": b, "icon": ic, "good": ""})


## A good's place on the rack (design px): over its shelf, its share of the shelf's width.
static func slot_rect(good: String) -> Rect2:
	var at: Array = RULES.slot_of(good)
	if int(at[0]) < 0:
		return Rect2()
	var row: Array = RULES.PLANOGRAM[int(at[0])]
	var w := (SHELF_X.y - SHELF_X.x) / float(row.size())
	var x0 := SHELF_X.x + w * float(int(at[1]))
	var y := float(SHELF_Y[int(at[0])])
	var room := float(SHELF_ROOM[int(at[0])])
	return Rect2(x0, y - room, w, room + 12.0)


## Where a box sits on the trolley (design px of its foot, and how far out).
func _trolley_place(i: int) -> Vector2:
	var col := i % 2
	var row := i / 2
	return TROLLEY_AT + Vector2(-31.0 + col * 62.0, -30.0 - row * 60.0)


# ── what the state says ──────────────────────────────────────────────────────

func _show() -> void:
	if shop == null or building_key == "":
		return
	var shelf: Dictionary = shop.shelf(building_key)
	var cap: int = shop.cap(building_key)
	if cap != _cap_shown:
		_cap_shown = cap
		for g in RULES.all_goods():
			var r := slot_rect(g)
			var gap := r.size.x / float(maxi(cap, 1))
			for i in MAX_UNITS:
				rest_at(_units[g][i], Vector2(r.position.x + gap * (float(i) + 0.5), float(r.end.y) - 12.0), 0.02 + 0.004 * float(i % 2))
	var step := _t >= _step_at
	if step:
		_step_at = _t + STEP_UP_SEC
	for g in RULES.all_goods():
		var want := mini(int(shelf.get(g, 0)), MAX_UNITS)
		var shown := int(_shown[g])
		if shown < 0 or want < shown:
			shown = want
		elif want > shown and step:
			# Up onto the shelf one by one, out of the box held at it.
			shown += 1
			sfx("shelve", -16.0, 0.9 + 0.05 * float(shown % 4))
		_shown[g] = shown
		var out_of := Vector3.INF
		if str(_emptying.get("good", "")) == g:
			out_of = (_emptying["box"] as Sprite3D).position + Vector3(0, BOX_M * 0.6, 0)
		show_row(g, _units[g], shown, out_of)
	if not _emptying.is_empty() and int(_shown[_emptying["good"]]) >= mini(int(shelf.get(_emptying["good"], 0)), MAX_UNITS):
		_throw_box()
	# The boxes on the trolley, a box a six (BOX) of a good: each stays where it stands, those
	# over a gap come down into it.
	var now := keep_order(_on_trolley, trolley_boxes()) if _held_good == "" else _on_trolley
	if now.size() < _on_trolley.size():
		var gone := 0
		while gone < now.size() and str(now[gone]) == str(_on_trolley[gone]):
			gone += 1
		for i in range(gone, mini(now.size(), _boxes.size())):
			hop_from(_boxes[i]["box"], local_at(_trolley_place(i + 1), TROLLEY_OUT + 0.04))
	_on_trolley = now
	for i in _boxes.size():
		var e: Dictionary = _boxes[i]
		var on := i < _on_trolley.size() and not (_held_good != "" and i == _held_i)
		var b: Sprite3D = e["box"]
		var ic: Sprite3D = e["icon"]
		b.visible = on
		ic.visible = on
		e["good"] = str(_on_trolley[i]) if on else ""
		if on:
			jretex(ic, "goods_" + str(e["good"]), 0.11)
			put(b, _trolley_place(i), TROLLEY_OUT + 0.04)
			ic.position = b.position + (local_at(_trolley_place(i) + Vector2(0, -14), TROLLEY_OUT + 0.07) - local_at(_trolley_place(i), TROLLEY_OUT + 0.04))
	# The box in the hand, right under the pointer.
	if not _held_box.is_empty():
		var hb: Sprite3D = _held_box["box"]
		var hi: Sprite3D = _held_box["icon"]
		var under := held_at(0.3) - Vector3(0, BOX_M * 0.5, 0)
		_grip.follow(hb, under, under, 1.8)
		GRIP.along(hi, hb, Vector3(0, BOX_M * 0.45, 0.12))


# ── what can be done ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	for e in _boxes:
		var b: Sprite3D = e["box"]
		if b.visible and str(e["good"]) != "":
			var g := str(e["good"])
			out.append({"id": "box:" + g, "node": b, "verb": "Take the box of %s" % str(RULES.goods().get(g, {}).get("label", g)).to_lower()})
	return out


func _press(id: String) -> void:
	if id.begins_with("box:"):
		var g := id.substr(4)
		var b := jsprite("box_closed", BOX_M)
		var ic := jsprite("goods_" + g, 0.11)
		_held_box = {"good": g, "box": b, "icon": ic}
		_held_good = g
		_held_i = _on_trolley.rfind(g)
		mark_target(slot_rect(g))
		sfx("box_lift", -10.0)


func _drag(_at: Vector2) -> void:
	if not _held_box.is_empty():
		mark_target(slot_rect(str(_held_box["good"])))


func _release(_id: String) -> void:
	if _held_box.is_empty():
		return
	var g := str(_held_box["good"])
	var r := slot_rect(g).grow(10.0)
	var moved := 0
	if r.has_point(_mouse_free):
		moved = shop.shelve(building_key, g)
		if moved <= 0:
			sfx("clunk", -8.0)
	else:
		sfx("box_down", -10.0)
	if moved > 0:
		# Held there open while the goods go up; then it is empty.
		if not _emptying.is_empty():
			_throw_box()
		_emptying = _held_box
		jretex(_emptying["box"], "box_open", BOX_M * 1.1)
		_step_at = _t + 0.05
	else:
		if _held_i >= 0 and _held_i < _boxes.size():
			hop(_boxes[_held_i]["box"])
		_free_box(_held_box)
	_held_box = {}
	_held_good = ""
	_held_i = -1
	mark_target(Rect2())


func _free_box(b: Dictionary) -> void:
	for k in ["box", "icon"]:
		var n = b.get(k, null)
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()


## The empty box down on the floor beside you.
func _throw_box() -> void:
	var at := (_emptying["box"] as Sprite3D).position
	fly(JTEX + "box_open.png", BOX_M * 1.1, at, to_global(at + Vector3(0.25, -1.1, 0.5)), 0.4, 0.12)
	_free_box(_emptying)
	_emptying = {}


func _closing() -> void:
	if not _held_box.is_empty():
		_release("")
	if not _emptying.is_empty():
		_throw_box()


## The others see the box leave the trolley and where it is carried (station3d coop_view:
## the box as what you carry).
func _coop_vars() -> Array:
	return ["_held_good", "_held_i", "_on_trolley"]


func coop_view() -> Dictionary:
	var v := super.coop_view()
	var b = _held_box.get("box", null)
	if b is Sprite3D and is_instance_valid(b):
		v["#carry"] = _coop_look(b)
	return v


func bar_text() -> String:
	if shop == null or building_key == "":
		return ""
	var boxes := 0
	for g in RULES.all_goods():
		boxes += int(ceil(float(int(shop.trolley(building_key).get(g, 0))) / float(RULES.BOX)))
	var empty := 0
	for g in RULES.all_goods():
		if int(shop.shelf(building_key).get(g, 0)) <= 0:
			empty += 1
	var text := "TROLLEY %d" % boxes
	if empty > 0:
		text += "   EMPTY %d" % empty
	return text


## The boxes on the trolley; the places on the rack gone empty (red).
func bar_counts() -> Array:
	if shop == null or building_key == "":
		return []
	var boxes := 0
	var empty := 0
	for g in RULES.all_goods():
		boxes += int(ceil(float(int(shop.trolley(building_key).get(g, 0))) / float(RULES.BOX)))
		if int(shop.shelf(building_key).get(g, 0)) <= 0:
			empty += 1
	var out: Array = [{"icon": pic(JTEX + "trolley.png"), "n": "%d" % boxes}]
	if empty > 0:
		out.append({"icon": pic(JTEX + "box_open.png"), "n": "%d" % empty, "warn": true})
	return out


# ── debug (tools/jednota_check.gd, tools/jednota_shots.gd) ───────────────────

## A box of `good` off the trolley onto its place, as a warden would: the units moved.
func debug_shelve(good: String) -> int:
	_press("box:" + good)
	_mouse_free = slot_rect(good).get_center()
	var before := int(shop.shelf(building_key).get(good, 0))
	_release("box:" + good)
	return int(shop.shelf(building_key).get(good, 0)) - before


# ── the frame: the next step, the tab ────────────────────────────────────────

## What is best to do at the rack: a box from the trolley for a place
## that is empty (carried to it); the storeroom when the trolley has none for it.
func next_hint() -> Dictionary:
	var empty := empty_places()
	for e in _boxes:
		var b: Sprite3D = e["box"]
		if b.visible and str(e["good"]) in empty:
			return {"node": b, "gesture": "click"}
	if not empty.is_empty():
		return {"tab": "store"}
	return {}


## Places empty on the rack (the guests go without): amber, red when three or more are.
func alert() -> int:
	var n := empty_places().size()
	return 2 if n >= 3 else (1 if n > 0 else 0)
