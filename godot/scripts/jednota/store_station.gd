extends "res://scripts/jednota/jednota_station.gd"

## The storeroom (DESIGN.md §7b "The Jednota"): the packing table (the Build picture
## st_store: the knife, the tape, the labels, the price gun), behind it on the back wall
## the shelf of cartons off the van (the books' stock not yet on the rack or the trolley,
## jednota.backroom: what the rack will run out of first on the lower board), the cage
## trolley right of the table. A carton clicked comes onto the table; drag across its tape to cut
## it open (the pallet truck, gear: they come open); hold on it and the price gun prices
## the goods in it; priced, it goes onto the trolley (jednota.make_box) for the shelves.

const STATION_SIZE := Vector2(1.6, 0.525)
## On the table (design px over st_store): where a carton is worked.
const BOX_AT := Vector2(395, 262)
const BOX_M := 0.34
## On the floor round the table (this node's space, metres: the table top is 0).
const FLOOR := -0.855
## The cartons' shelf (jednota_layout.CARTON_SHELF_Y, its boards at 0.62 and 1.22 m, 0.82 m
## behind the table's middle), the trolley beside the table's right end (the camera stands
## a little to that side: jednota_layout SURFACES "cam_side").
const SHELF_LOCAL := [-0.285, 0.315]
const SHELF_Z := -0.82
const TROLLEY_AT := Vector3(1.22, FLOOR, 0.0)
const TROLLEY_M := 1.3
const CARTON_M := 0.27
const CARTONS := 6
const TROLLEY_PLACES := 8
## The price gun: cut out of the table's picture (tools/artgen/counter_parts.py), where it
## lies, its handle off its middle; the bare table under it.
const GUN_AT := Vector2(297, 231)
const GUN_M := 0.22
const GUN_GRIP := Vector3(0.05, 0.0, 0.07)
const PATCH_AT := Vector2(296, 230)
## A carton's way off the shelf, and off the table onto the trolley.
const CARRY_SEC := 0.42
## Seconds of the price gun a carton (a clack for every thing in it).
const PRICE_SEC := 0.75

## Set by the room: opens the books (BOOKS on the bar).
var open_books: Callable
## The good of the last carton put on the trolley here.
var last_good := ""

var _cartons: Array = []
var _trolley: Sprite3D
var _boxes: Array = []
var _box: Sprite3D
var _box_icon: Sprite3D
var _meter: Sprite3D
## The carton on the table: {good, open (bool), cut (0..1), priced (0..1), from (Vector3),
## t (when it came)}; {} none. Its goods are still the storeroom's till it is on the trolley.
var _work: Dictionary = {}
var _cut_from := -1.0
var _pricing := false
var _clack_t := 0.0
## The carton going onto the trolley: {s, icon, from, to, t}.
var _away: Dictionary = {}
var _landed := true
var _opened_t := -9.0
var _gun: Sprite3D
var _gun_up := false
var _jab_t := -9.0
## The good on each place of the shelf ("" none), and of each box on the trolley: what is
## there keeps its place while you work.
var _places: Array = []
var _on_trolley: Array = []


func _build() -> void:
	super._build()
	for i in CARTONS:
		var b := jsprite("box_closed", CARTON_M)
		var ic := jsprite("goods_bread", 0.1)
		b.visible = false
		ic.visible = false
		_cartons.append({"box": b, "icon": ic, "good": ""})
	_trolley = jsprite("trolley", TROLLEY_M)
	_trolley.position = TROLLEY_AT
	for i in TROLLEY_PLACES:
		var b := jsprite("box_closed", CARTON_M)
		var ic := jsprite("goods_bread", 0.1)
		b.visible = false
		ic.visible = false
		_boxes.append({"box": b, "icon": ic})
	_box = jsprite("box_closed", BOX_M)
	_box.visible = false
	_box_icon = jsprite("goods_bread", 0.12)
	_box_icon.visible = false
	_meter = meter(5, 18)
	_meter.visible = false
	var bare := jsprite("table_patch", 0.26, true)
	bare.set_meta("backdrop", true)
	put(bare, PATCH_AT, 0.012)
	_gun = jsprite("price_gun", GUN_M, true)
	_gun.set_meta("backdrop", true)
	put(_gun, GUN_AT, 0.016)


## The goods with cartons in the storeroom, what the rack will run out of first in front.
func carton_goods() -> Array:
	var out: Array = []
	if shop == null or building_key == "":
		return out
	for g in RULES.all_goods():
		if shop.backroom(building_key, g) > 0:
			out.append(g)
	var sh: Dictionary = shop.shelf(building_key)
	var tr: Dictionary = shop.trolley(building_key)
	out.sort_custom(func(a: String, b: String) -> bool:
		return int(sh.get(a, 0)) + int(tr.get(a, 0)) < int(sh.get(b, 0)) + int(tr.get(b, 0)))
	return out


func _carton_place(i: int) -> Vector3:
	var col := i % 3
	var row := i / 3
	return Vector3((float(col) - 1.0) * 0.5, float(SHELF_LOCAL[row]), SHELF_Z)


func _trolley_place(i: int) -> Vector3:
	return TROLLEY_AT + Vector3(-0.15 + float(i % 2) * 0.3, 0.12 + float(i / 2) * 0.27, 0.05)


# ── what the state says ──────────────────────────────────────────────────────

func _show() -> void:
	if shop == null or building_key == "":
		return
	_fill_places(carton_goods())
	for i in _cartons.size():
		var e: Dictionary = _cartons[i]
		var b: Sprite3D = e["box"]
		var ic: Sprite3D = e["icon"]
		var good := str(_places[i])
		var on := good != "" and good != str(_work.get("good", ""))
		var here := _carton_place(i)
		if on and (not b.visible or str(e["good"]) != good) and _t > 0.5:
			# The next one pulled up from behind.
			hop_from(b, here + Vector3(0, 0.02, -0.22))
		b.visible = on
		ic.visible = on
		e["good"] = good if on else ""
		if on:
			jretex(ic, "goods_" + good, 0.1)
			b.position = _grip.settle(b, here)
			ic.position = b.position + Vector3(0, 0.08, 0.02)
	_on_trolley = keep_order(_on_trolley, trolley_boxes())
	for k in _boxes.size():
		var e2: Dictionary = _boxes[k]
		var on2 := k < _on_trolley.size() and not (not _away.is_empty() and k == int(_away["k"]))
		(e2["box"] as Sprite3D).visible = on2
		(e2["icon"] as Sprite3D).visible = on2
		if on2:
			jretex(e2["icon"], "goods_" + str(_on_trolley[k]), 0.1)
			(e2["box"] as Sprite3D).position = _trolley_place(k)
			(e2["box"] as Sprite3D).scale = gives(_t - float(e2.get("down", -9.0)))
			(e2["icon"] as Sprite3D).position = _trolley_place(k) + Vector3(0, 0.08, 0.02)
	_show_gun()
	_show_work()


## What stands on the shelf keeps its place; a free one takes the next good (a carton on the
## table leaves its place empty till it is done).
func _fill_places(goods: Array) -> void:
	_places.resize(CARTONS)
	for i in CARTONS:
		if _places[i] == null or not goods.has(_places[i]):
			_places[i] = ""
	var next := goods.filter(func(g) -> bool: return not _places.has(g))
	for i in CARTONS:
		if str(_places[i]) == "" and not next.is_empty():
			_places[i] = next.pop_front()


## Whether the hand has the price gun now: the carton open under it.
func _with_gun() -> bool:
	return not _work.is_empty() and bool(_work["open"]) and (_pricing or (_held if _held != "" else _hover) == "box")


## The price gun up in the hand while there is something to price, a jab at every clack.
func _show_gun() -> void:
	if not _open:
		if _coop_mine or not _gun_up:
			put(_gun, GUN_AT, 0.016)
		return
	var up := _with_gun()
	# (In the hand it is over all there is on the table.)
	_gun.no_depth_test = up
	_gun.render_priority = 6 if up else 0
	if up:
		var jab := exp(-(_t - _jab_t) * 16.0) if _t >= _jab_t else 0.0
		_grip.follow(_gun, held_at(0.2 - 0.07 * jab) - GUN_GRIP, local_at(GUN_AT, 0.02), 1.2)
	else:
		if _gun_up:
			hop(_gun)
		put(_gun, GUN_AT, 0.016)
	_gun_up = up


func hand_anchor() -> Vector3:
	return _gun.position + GUN_GRIP if _gun_up else super.hand_anchor()


func _show_work() -> void:
	if _work.is_empty():
		_box.visible = false
		_box_icon.visible = false
		_meter.visible = false
	else:
		var g := str(_work["good"])
		var opened := bool(_work["open"])
		jretex(_box, "box_open" if opened else "box_closed", BOX_M)
		jretex(_box_icon, "goods_" + g, 0.12)
		# Onto the table off the shelf; it gives as it lands, and as its flaps come up.
		var since := _t - float(_work["t"])
		var k := clampf(since / CARRY_SEC, 0.0, 1.0)
		_box.position = arc(_work["from"], local_at(BOX_AT), k, 0.14)
		_box.scale = gives(since - CARRY_SEC) * gives(_t - _opened_t)
		_box.visible = true
		_box_icon.visible = true
		_box_icon.position = _box.position + (Vector3(0, BOX_M * 0.62, -0.03) if opened else Vector3(0, 0.1, 0.03))
		_meter.visible = k >= 1.0
		_meter.position = local_at(BOX_AT + Vector2(64, -10), 0.12)
		var fill := float(_work["priced"]) if opened else float(_work["cut"])
		set_meter(_meter, fill, Vector2(-1, -1), RETRO_UI.C_GREEN if opened else RETRO_UI.C_AMBER)
	if not _away.is_empty():
		var s: Sprite3D = _away["s"]
		var ic: Sprite3D = _away["icon"]
		var f := clampf((_t - float(_away["t"])) / CARRY_SEC, 0.0, 1.0)
		s.position = arc(_away["from"], _away["to"], f, 0.16)
		ic.position = s.position + Vector3(0, 0.08, 0.02)
		if f >= 1.0:
			s.queue_free()
			ic.queue_free()
			if int(_away["k"]) < _boxes.size():
				_boxes[int(_away["k"])]["down"] = _t
			_away = {}
			if _open:
				sfx("box_down", -8.0)


# ── what can be done ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	if _work.is_empty():
		for e in _cartons:
			if (e["box"] as Sprite3D).visible and str(e["good"]) != "":
				var g := str(e["good"])
				out.append({"id": "carton:" + g, "node": e["box"], "verb": "Take a carton of %s" % str(RULES.goods().get(g, {}).get("label", g)).to_lower(), "carry": {"copy": e["box"], "hide": e["box"], "to": Rect2(BOX_AT - Vector2(120, 86), Vector2(240, 180))}})
	elif _box.visible and _t - float(_work["t"]) >= CARRY_SEC:
		out.append({"id": "box", "node": _box, "verb": "Price the goods" if bool(_work["open"]) else "Cut the tape"})
	return out


func _press(id: String) -> void:
	if id.begins_with("carton:"):
		var g := id.substr(7)
		var from := Vector3.ZERO
		for e in _cartons:
			if str(e["good"]) == g:
				from = (e["box"] as Sprite3D).position
		_work = {"good": g, "open": BIZ.has_gear(building_key, "pallet"), "cut": 0.0, "priced": 0.0, "from": from, "t": _t}
		_landed = false
		sfx("box_lift", -8.0)
		return
	if id == "box" and not _work.is_empty():
		if bool(_work["open"]):
			_pricing = true
			_clack_t = 0.0
			pop("%d" % RULES.price(str(_work["good"])), BOX_AT + Vector2(0, -60), RETRO_UI.C_BONE)
		else:
			_cut_from = _mouse_free.x


## Dragging the knife across the tape: how much of the carton's width it has crossed.
func _drag(at: Vector2) -> void:
	if _work.is_empty() or bool(_work["open"]) or _cut_from < 0.0 or at.x < -900.0:
		return
	var w := BOX_M / STATION_SIZE.x * DESIGN.x
	var crossed := absf(at.x - _cut_from) / w
	if crossed > float(_work["cut"]):
		if int(crossed * 6.0) != int(float(_work["cut"]) * 6.0):
			sfx("tape_rip", -12.0, 0.9 + 0.2 * crossed)
			burst("paper", Vector2(at.x, BOX_AT.y), 0.2)
		_work["cut"] = minf(crossed, 1.0)
	if float(_work["cut"]) >= 0.85:
		_work["open"] = true
		_work["cut"] = 1.0
		_cut_from = -1.0
		_opened_t = _t
		burst("dust", BOX_AT, 0.18, Vector3.ZERO, 1.5)
		sfx("box_open", -8.0)


func _release(_id: String) -> void:
	_pricing = false
	_cut_from = -1.0


func _tick(delta: float) -> void:
	if not _landed and not _work.is_empty() and _t - float(_work["t"]) >= CARRY_SEC:
		_landed = true
		burst("dust", BOX_AT, 0.02, Vector3.ZERO, 1.5)
		sfx("box_down", -10.0)
	if not _pricing or _work.is_empty() or not bool(_work["open"]):
		return
	_clack_t -= delta
	if _clack_t <= 0.0:
		_clack_t = PRICE_SEC / float(RULES.BOX)
		sfx("price_gun", -10.0, 0.95 + randf() * 0.1)
		_jab_t = _t
		burst("paper", BOX_AT, 0.2)
	_work["priced"] = minf(1.0, float(_work["priced"]) + delta / PRICE_SEC)
	if float(_work["priced"]) >= 1.0:
		_done()


## Priced: onto the trolley (the books' units move from the storeroom to it).
func _done() -> void:
	var g := str(_work["good"])
	_pricing = false
	var n: int = shop.make_box(building_key, g)
	if n > 0:
		last_good = g
		var s := jsprite("box_closed", CARTON_M)
		var ic := jsprite("goods_" + g, 0.1)
		_on_trolley = keep_order(_on_trolley, trolley_boxes())
		var at := mini(maxi(0, _on_trolley.size() - 1), TROLLEY_PLACES - 1)
		_away = {"s": s, "icon": ic, "from": _box.position, "to": _trolley_place(at), "t": _t, "k": at}
	_work = {}


func _closing() -> void:
	_pricing = false
	_cut_from = -1.0


## The others see the carton on the table as the warden at it has it: from the pallet, the
## tape cut, the goods priced (station3d coop_view). Whoever steps up after them goes on
## with the same carton.
func _coop_vars() -> Array:
	return ["_work", "_places", "_on_trolley", "_gun_up"]


func _coop_sprites() -> Array:
	return ["_gun"] if _gun_up else []


## Whoever steps up: what runs out first is in front again.
func _opened() -> void:
	super._opened()
	_places = []


func coop_take_view(v: Dictionary) -> void:
	var w: Dictionary = v.get("_work", {})
	if not w.is_empty():
		# Their clock is not this one: the carton comes off the pallet here when first seen.
		w = w.duplicate()
		w["t"] = float(_work["t"]) if not _work.is_empty() and str(_work.get("good", "")) == str(w.get("good", "")) else _t
		v = v.duplicate()
		v["_work"] = w
	super.coop_take_view(v)


func bar_buttons() -> Array:
	return [{"id": "books", "label": "BOOKS"}]


func bar_button(id: String) -> void:
	if id == "books" and open_books.is_valid():
		open_books.call()


func bar_text() -> String:
	if shop == null or building_key == "":
		return ""
	var boxes := 0
	var cartons := 0
	for g in RULES.all_goods():
		boxes += int(ceil(float(int(shop.trolley(building_key).get(g, 0))) / float(RULES.BOX)))
		cartons += int(ceil(float(shop.backroom(building_key, g)) / float(RULES.BOX)))
	return "CARTONS %d   TROLLEY %d" % [cartons, boxes]


func bar_counts() -> Array:
	if shop == null or building_key == "":
		return []
	var boxes := 0
	var cartons := 0
	for g in RULES.all_goods():
		boxes += int(ceil(float(int(shop.trolley(building_key).get(g, 0))) / float(RULES.BOX)))
		cartons += int(ceil(float(shop.backroom(building_key, g)) / float(RULES.BOX)))
	return [{"icon": pic(JTEX + "box_closed.png"), "n": "%d" % cartons}, {"icon": pic(JTEX + "trolley.png"), "n": "%d" % boxes}]


## The knife across a carton's tape, the price gun over an open one, the bare glove for the
## rest.
func hand_tool() -> String:
	if _with_gun():
		return "fist"
	var id := _held if _held != "" else _hover
	return "knife" if id == "box" and not _work.is_empty() else "open"

# ── debug (tools/jednota_check.gd, tools/jednota_shots.gd) ───────────────────

## A carton of `good` worked through as a warden would: onto the table, cut, priced, onto
## the trolley. The units moved to the trolley.
func debug_box(good: String) -> int:
	var before := int(shop.trolley(building_key).get(good, 0))
	_press("carton:" + good)
	if _work.is_empty():
		return 0
	_work["t"] = _t - 1.0
	if not bool(_work["open"]):
		_cut_from = 0.0
		_drag(Vector2(DESIGN.x, 0))
	_pricing = true
	_tick(PRICE_SEC + 0.1)
	return int(shop.trolley(building_key).get(good, 0)) - before


# ── the frame: the next step, the tab ────────────────────────────────────────

## What is best to do in the storeroom: a carton for an empty place, its tape cut (a drag
## across it), its goods priced (hold the gun), onto the trolley; the rack after.
func next_hint() -> Dictionary:
	if not _work.is_empty():
		if _box.visible:
			return {"node": _box, "gesture": "click" if bool(_work["open"]) else "drag", "to": Vector2(420, 180)}
		return {}
	var empty := empty_places()
	var on_trolley: Dictionary = shop.trolley(building_key) if shop != null else {}
	for e in _cartons:
		var g := str(e["good"])
		if (e["box"] as Sprite3D).visible and g in empty and int(on_trolley.get(g, 0)) <= 0:
			return {"node": e["box"], "gesture": "click"}
	for g in empty:
		if int(on_trolley.get(g, 0)) > 0:
			return {"tab": "shelves"}
	return {}


## The rack has empty places and the trolley nothing for them: amber.
func alert() -> int:
	if shop == null or building_key == "":
		return 0
	var on_trolley: Dictionary = shop.trolley(building_key)
	for g in empty_places():
		if int(on_trolley.get(g, 0)) <= 0:
			return 1
	return 0
