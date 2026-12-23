extends "res://scripts/jednota/jednota_station.gd"

## The till (DESIGN.md §7b "The Jednota"): the counter top by the door, worked from behind
## it (the Build picture st_till: the basket's place on the left, the scale, the rubber
## mat, the till with its drawer on the right). The first in the queue has put their
## basket down: every thing in it is clicked through the till (it beeps, the till's
## display adds it up, it goes into their bag; the cabbage over the scale first). Then
## they put their money on the mat, mostly a note too big for it; a click takes it into
## the drawer. The change is counted out of the drawer's four places (1, 2, 5, 10) onto
## the mat, a piece back off it with a click; GIVE hands it over: short and they say so,
## too much and they keep it (jednota_rules.judge). Papa's score from how long they stood
## and how right the change was (jednota.serve). What is rung up and what is on the mat
## is the shop's state (jednota.gd ring, mat): everybody in the shop sees it.
## The brief of 20. 10.: a parcel from the deli counter is in their basket like the rest
## (priced by its weight); cigarettes they ask for, and you take them off the wall behind
## you (the packs at the till's end) before they can be rung up.

## Design pixels on the counter (640 x 360 over st_till).
## The basket's goods lie in it (the basket is in the picture), a little askew.
const ITEM_SPOTS := [Vector2(61, 58), Vector2(130, 64), Vector2(60, 140), Vector2(131, 146), Vector2(60, 222), Vector2(131, 226)]
const ITEM_TURN := [-14.0, 18.0, 8.0, -20.0, 22.0, -6.0]
const SCALE_AT := Vector2(207, 104)
const MAT_AT := Vector2(320, 161)
const MAT_R := Vector2(36, 56)
const BAG_AT := Vector2(262, 34)
const DISPLAY_AT := Vector2(523, 70)
const DRAWER := [[1, Rect2(422, 247, 30, 83)], [2, Rect2(455, 247, 30, 83)], [5, Rect2(487, 247, 30, 83)], [10, Rect2(520, 247, 47, 83)]]
const PIECE_TEX := {1: "coin1", 2: "coin2", 5: "note5", 10: "note10", 20: "note20", 50: "note50"}
## The money a little bigger than life, so a coin is more than a speck on the mat.
const PIECE_M := {1: 0.048, 2: 0.051, 5: 0.096, 10: 0.096, 20: 0.11, 50: 0.11}
## The goods' size in the basket (the longer side, metres).
const GOOD_M := {"bread": 0.19, "roll": 0.16, "salami": 0.2, "milk": 0.17, "pickles": 0.12, "beer": 0.19,
	"icecream": 0.12, "sweets": 0.12, "veg": 0.16, "soap": 0.09, "cards": 0.09, "magazine": 0.2, "rum": 0.22, "cigs": 0.08, "parcel": 0.16}
## The cigarettes on the wall behind you, at the till's end: a click takes their pack.
const CIGS := Rect2(560, 286, 76, 70)
const LINES := {"short": "That's short.", "over": "Thank you very much!", "slow": "Finally.", "good": "Thank you.", "great": "Thank you, dear."}

var _items: Array = []
var _bag: Sprite3D
var _paid: Array = []
var _change: Array = []
var _display: Label3D
var _display_box: MeshInstance3D
## Things flying off the counter into the bag: [{s, from, mid, to, t, dur}].
var _fly: Array = []
## When the last thing came down into the bag.
var _bag_t := -9.0
var _hold_t := 0.0
var _last_first := ""
## The packs of cigarettes taken off the wall for the one at the till (visit -> count).
var _fetched: Dictionary = {}
var _cig_packs: Array = []


func _build() -> void:
	super._build()
	for i in ITEM_SPOTS.size():
		var s := jsprite("goods_bread", 0.18, true)
		s.visible = false
		put(s, ITEM_SPOTS[i], 0.01 + 0.004 * float(i))
		s.rotation_degrees.y = float(ITEM_TURN[i])
		_items.append(s)
	for i in 3:
		var cp := jsprite("goods_cigs", float(GOOD_M["cigs"]), true)
		put(cp, CIGS.get_center() + Vector2(-16 + i * 16, 0), 0.012 + i * 0.004)
		_cig_packs.append(cp)
	_bag = jsprite("bag", 0.24)
	put(_bag, BAG_AT)
	_bag.visible = false
	for i in 4:
		var p := jsprite("note20", 0.085, true)
		p.visible = false
		_paid.append(p)
	for i in 12:
		var c := jsprite("coin1", 0.04, true)
		c.visible = false
		_change.append(c)
	# What is in the drawer's places, lying there.
	for d in DRAWER:
		var v := int(d[0])
		var r: Rect2 = d[1]
		for k in 3:
			var s := jsprite(str(PIECE_TEX[v]), float(PIECE_M[v]), true)
			if v >= 5:
				s.rotation_degrees.y = 90.0
			put(s, r.get_center() + Vector2(0, -22 + k * 22), 0.014 + 0.002 * k)
	# The till's display: green figures in a black box standing on it, to the cashier.
	_display_box = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.21, 0.093)
	_display_box.mesh = q
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.03, 0.05, 0.03)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_display_box.material_override = dm
	_display_box.position = local_at(DISPLAY_AT, 0.16)
	add_child(_display_box)
	_display = Label3D.new()
	_display.font = RETRO_UI.FONT_BIG
	_display.font_size = 10
	_display.pixel_size = 0.6 / PX_PER_M
	_display.shaded = false
	_display.double_sided = true
	_display.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_display.modulate = Color(0.55, 1.0, 0.45)
	_display.outline_size = 0
	_display.position = _display_box.position + Vector3(0, 0, 0.003)
	add_child(_display)


## Drawer labels in the room's pixel grid. Their centres stay over the
## four compartments as the warden looks round, outside the glove.
func draw_counter(canvas: Control, px: Vector2, offset: Vector2) -> void:
	if not _open or camera == null or _open_t < _settle or not money_taken(first()):
		return
	var f: Font = RETRO_UI.FONT_TEXT
	var active := _held if _held != "" else _hover
	for d in DRAWER:
		var v := int(d[0])
		var at: Vector2 = (d[1] as Rect2).get_center()
		at.y = 251
		if camera.is_position_behind(global_transform * local_at(at)):
			continue
		var point := (view_point(at) * px - offset).round()
		var value := digits(v)
		var w := f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var hot := active == "c:%d" % v
		var r := Rect2(point.x - floorf(w / 2.0) - 2, point.y - 4, w + 4, 10)
		canvas.draw_rect(r.grow(1), Color8(25, 16, 11))
		canvas.draw_rect(r, Color8(255, 216, 112) if hot else Color8(229, 213, 176))
		canvas.draw_string(f, r.position + Vector2(2, 8), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color8(35, 20, 9))


func has_rail() -> bool:
	return true


# ── what the state says ──────────────────────────────────────────────────────

static func rung_items(t: Dictionary) -> int:
	var n := 0
	for i in (t.get("rung", []) as Array):
		if int(i) >= 0:
			n += 1
	return n


static func all_rung(t: Dictionary) -> bool:
	return not t.is_empty() and rung_items(t) >= (t["items"] as Array).size()


static func money_taken(t: Dictionary) -> bool:
	return (t.get("rung", []) as Array).has(-1)


## What they put on the mat: the note (or for the right money, the coins and notes of it).
static func paid_pieces(t: Dictionary) -> Array:
	if int(t["paid"]) > 0:
		return [int(t["paid"])]
	var left := int(t["total"])
	var out: Array = []
	for v in [50, 20, 10, 5, 2, 1]:
		while left >= v and out.size() < 4:
			out.append(v)
			left -= v
	return out


static func running_total(t: Dictionary) -> int:
	var n := 0
	var items: Array = t["items"]
	for i in (t.get("rung", []) as Array):
		if int(i) >= 0 and int(i) < items.size():
			n += RULES.item_price(str(items[int(i)]))
	return n


## The picture of a thing in a basket (a deli parcel's is the wrapped paper).
static func item_tex(item: String) -> String:
	return "parcel" if RULES.is_parcel(item) else item


## A thing's name for the line under the room.
static func item_label(item: String) -> String:
	if RULES.is_parcel(item):
		var p := item.split(":")
		return "parcel of %s (%d g)" % [str(RULES.DELI.get(p[1], {}).get("label", p[1])).to_lower(), int(p[2])] if p.size() >= 3 else "parcel"
	return str(RULES.goods().get(item, {}).get("label", item)).to_lower()


## Whether thing `i` of the basket is on the counter yet (cigarettes only once fetched).
func _on_counter(t: Dictionary, i: int) -> bool:
	var items: Array = t["items"]
	if i >= items.size() or not (str(items[i]) in RULES.BEHIND):
		return true
	var n := 0
	for j in i + 1:
		if str(items[j]) in RULES.BEHIND:
			n += 1
	return n <= _fetched_count(t) or (t.get("rung", []) as Array).has(i)


## The partner may already have fetched and billed a pack here.
func _fetched_count(t: Dictionary) -> int:
	var scanned := 0
	var items: Array = t.get("items", [])
	for i in t.get("rung", []):
		if int(i) >= 0 and int(i) < items.size() and str(items[int(i)]) in RULES.BEHIND:
			scanned += 1
	return maxi(scanned, int(_fetched.get(str(t.get("visit", "")), 0)))


## Packs still to fetch for the one at the till.
func _to_fetch(t: Dictionary) -> int:
	var n := 0
	for g in (t.get("items", []) as Array):
		if str(g) in RULES.BEHIND:
			n += 1
	return n - _fetched_count(t)


func _show() -> void:
	var t := first()
	if str(t.get("id", "")) != _last_first:
		if _last_first != "":
			_fetched.erase(_last_first)
		_last_first = str(t.get("id", ""))
		for f in _fly:
			f.s.queue_free()
		_fly.clear()
	var items: Array = t.get("items", [])
	var rung: Array = t.get("rung", [])
	for i in _items.size():
		var s: Sprite3D = _items[i]
		var on := i < items.size() and not rung.has(i) and not _flying(i) and _on_counter(t, i)
		s.visible = on
		if i < items.size():
			var g := item_tex(str(items[i]))
			retex(s, JTEX + "goods_" + g + ".png", float(GOOD_M.get(g, 0.18)))
	_bag.visible = not t.is_empty() and rung_items(t) - _fly.size() > 0
	if _bag.visible:
		_bag.scale = gives(_t - _bag_t)
	# The money on the mat: theirs till it is taken, then the change counted out.
	var show_paid := all_rung(t) and not money_taken(t)
	var pp: Array = paid_pieces(t) if show_paid else []
	for i in _paid.size():
		var s: Sprite3D = _paid[i]
		if i < pp.size() and not s.visible:
			# Put down in front of you from their side.
			hop_from(s, local_at(MAT_AT + Vector2(-10 + i * 14, -120), 0.14))
		s.visible = i < pp.size()
		if s.visible:
			var v := int(pp[i])
			retex(s, JTEX + str(PIECE_TEX.get(v, "note20")) + ".png", float(PIECE_M.get(v, 0.085)))
			put(s, MAT_AT + Vector2(-8 + i * 7, -14 + i * 9), 0.014 + 0.003 * i)
			s.rotation_degrees.y = 15.0 * float(i)
	var mat: Array = t.get("mat", [])
	var notes := 0
	var coins := 0
	for i in _change.size():
		var c: Sprite3D = _change[i]
		var lies := money_taken(t) and i < mat.size()
		if lies and not c.visible:
			hop(c)
		c.visible = lies
		if c.visible:
			var v := int(mat[i])
			retex(c, JTEX + str(PIECE_TEX.get(v, "coin1")) + ".png", float(PIECE_M.get(v, 0.04)))
			c.rotation_degrees.y = 90.0 if v >= 5 else 0.0
			put(c, _mat_place(notes if v >= 5 else coins, v), 0.012 + 0.002 * i)
			if v >= 5:
				notes += 1
			else:
				coins += 1
	if t.is_empty():
		_display.text = ""
	elif money_taken(t):
		_display.text = digits(int(t["due"]) - sum_of(mat))
	else:
		_display.text = digits(running_total(t))
	_step_fly()


## Where the change lies on the mat: the `i`th note fanned along the top, the `i`th coin
## in rows below.
func _mat_place(i: int, v: int) -> Vector2:
	if v >= 5:
		return MAT_AT + Vector2(-24 + (i % 5) * 13, -22 + i * 2)
	return MAT_AT + Vector2(-29 + (i % 4) * 20, 25 + (i / 4) * 26)


func _flying(i: int) -> bool:
	for f in _fly:
		if int(f["i"]) == i:
			return true
	return false


func _step_fly() -> void:
	var keep: Array = []
	for f in _fly:
		var s: Sprite3D = f["s"]
		var k := clampf((_t - float(f["t"])) / float(f["dur"]), 0.0, 1.0)
		var from: Vector3 = f["at"]
		var bag := local_at(f["to"], 0.05)
		if f["over"] != null:
			# The cabbage: onto the scale, a moment there, then on.
			var on := local_at(f["over"], 0.03)
			if k < 0.4:
				s.position = arc(from, on, k / 0.4, 0.07)
			elif k < 0.6:
				s.position = on
				s.scale = gives((k - 0.4) * float(f["dur"]))
			else:
				s.position = arc(on, bag, (k - 0.6) / 0.4, 0.1)
		else:
			s.position = arc(from, bag, k, 0.1)
		if k >= 1.0:
			s.queue_free()
			_bag_t = _t
			continue
		keep.append(f)
	_fly = keep


# ── what can be done ─────────────────────────────────────────────────────────

static func _slot(d: Array) -> Rect2:
	# The printed value is as clickable as the coins under it.
	return (d[1] as Rect2).grow_individual(1, 13, 1, 4)


func _spots() -> Array:
	var t := first()
	var out: Array = []
	if t.is_empty():
		return out
	var items: Array = t["items"]
	var rung: Array = t["rung"]
	if not all_rung(t):
		for i in mini(items.size(), _items.size()):
			if not rung.has(i) and (_items[i] as Sprite3D).visible:
				out.append({"id": "item:%d" % i, "node": _items[i], "by_centre": true, "verb": "Ring up the %s" % item_label(str(items[i])), "carry": {"copy": _items[i], "hide": _items[i], "to": Rect2(BAG_AT - Vector2(90, 34), Vector2(180, 100))}})
		if _to_fetch(t) > 0:
			out.append({"id": "cigs", "rect": CIGS, "verb": "A pack of Start off the wall for %s" % first_name(str(t["name"])), "carry": {"tex": JTEX + "goods_cigs.png", "m": float(GOOD_M.get("cigs", 0.08)), "to": Rect2(20, 20, 200, 130)}})
		return out
	if not money_taken(t):
		out.append({"id": "paid", "rect": Rect2(MAT_AT - MAT_R, MAT_R * 2.0), "verb": "Take the money", "carry": {"copy": _paid[0], "hide": _paid[0], "to": Rect2(418, 240, 180, 96)}})
		return out
	for d in DRAWER:
		out.append({"id": "c:%d" % int(d[0]), "rect": _slot(d), "verb": "Count out $%d" % int(d[0]), "carry": {"tex": JTEX + str(PIECE_TEX.get(int(d[0]), "coin1")) + ".png", "m": float(PIECE_M.get(int(d[0]), 0.04)), "to": Rect2(MAT_AT - MAT_R, MAT_R * 2.0)}})
	var mat: Array = t["mat"]
	for i in mini(mat.size(), _change.size()):
		out.append({"id": "back:%d" % i, "node": _change[i], "by_centre": true, "verb": "Take the $%d back" % int(mat[i])})
	return out


func _press(id: String) -> void:
	var t := first()
	if t.is_empty():
		return
	var visit := str(t["visit"])
	if _down_visit != "" and _down_visit != visit:
		return
	if id == "cigs":
		if _to_fetch(t) > 0:
			_fetched[visit] = _fetched_count(t) + 1
			sfx("box_down", -14.0, 1.6)
		return
	if id.begins_with("item:"):
		if all_rung(t):
			return
		var i := int(id.substr(5))
		var items: Array = t["items"]
		if i >= items.size() or (t["rung"] as Array).has(i):
			return
		var g := item_tex(str(items[i]))
		shop.act(building_key, "ring", [visit, i])
		# The thing itself off the counter into the bag (the cabbage over the scale).
		var s := jsprite("goods_" + g, float(GOOD_M.get(g, 0.18)), true)
		s.rotation_degrees.y = float(ITEM_TURN[i % ITEM_TURN.size()])
		# (Out of the hand that let it go over the bag, else off the counter.)
		_fly.append({"s": s, "i": i, "at": _grip.last_from(local_at(ITEM_SPOTS[i], 0.012)), "over": SCALE_AT if g == "veg" else null, "to": BAG_AT, "t": _t, "dur": 0.75 if g == "veg" else 0.28})
		sfx("beep", -10.0, 1.0 + 0.04 * float(i % 3))
		if all_rung(first()):
			sfx("till", -8.0)
		return
	if id == "paid":
		if not all_rung(t) or money_taken(t):
			return
		shop.act(building_key, "ring", [visit, -1])
		sfx("drawer", -8.0)
		if int(t["due"]) == 0:
			# The right money: nothing to count, they go.
			_give(first())
		return
	if not money_taken(t):
		return
	if id.begins_with("c:"):
		var mat: Array = (t["mat"] as Array).duplicate()
		if mat.size() >= _change.size():
			return
		var v := int(id.substr(2))
		if v <= 0 or v > int(t["due"]) - sum_of(mat):
			sfx("tick", -16.0, 0.7)
			return
		mat.append(v)
		shop.act(building_key, "mat", [visit, mat])
		sfx("coin" if v < 5 else "note", -10.0, 1.0 + 0.05 * float(mat.size() % 3))
		return
	if id.begins_with("back:"):
		var mat2: Array = (t["mat"] as Array).duplicate()
		var j := int(id.substr(5))
		if j < mat2.size():
			mat2.remove_at(j)
			shop.act(building_key, "mat", [visit, mat2])
			sfx("coin", -14.0, 0.8)


## Hands the change over (`t` the one at the till, as it is now).
func _give(t: Dictionary) -> void:
	if t.is_empty() or not money_taken(t):
		return
	var given := sum_of(t["mat"])
	var who := first_name(str(t["name"]))
	var v: Dictionary = shop.serve(building_key, t, given)
	if not bool(v.get("ok", false)):
		say(who, LINES["short"])
		sfx("guest_grumble", -12.0)
		return
	var line: String = LINES["good"]
	if int(v.get("over", 0)) > 0:
		line = LINES["over"]
	elif float(v.get("speed", 1.0)) < 0.3:
		line = LINES["slow"]
	elif int(v.get("stars", 0)) >= 3:
		line = LINES["great"]
	say(who, line)
	# Their bag and the change over the counter to them.
	var them := guest_point(t)
	if them != Vector3.INF:
		them -= Vector3(0, 0.75, 0)
		fly(JTEX + "bag.png", 0.24, local_at(BAG_AT, 0.02), them, 0.45, 0.16)
		for i in mini((t["mat"] as Array).size(), _change.size()):
			var m := int(t["mat"][i])
			fly(JTEX + str(PIECE_TEX.get(m, "coin1")) + ".png", float(PIECE_M.get(m, 0.04)), (_change[i] as Sprite3D).position, them, 0.36 + 0.03 * i, 0.12)
	pop("+$%d" % int(v.get("amount", 0)), MAT_AT + Vector2(0, -40), RETRO_UI.C_GREEN if int(v.get("stars", 0)) >= 2 else RETRO_UI.C_AMBER)
	sfx("bag", -10.0)
	v["build"] = float(v.get("accuracy", 1.0))
	var age := int(t.get("age", 0))
	score_card(v, "Shopping", {"id": str(t.get("visit", "")), "name": str(t.get("name", "")), "left": 1.0 - clampf(float(age) / float(RULES.PATIENCE_GONE), 0.0, 1.0), "band": RULES.patience_band(age)})


func bar_buttons() -> Array:
	var t := first()
	if t.is_empty() or not money_taken(t) or (t["mat"] as Array).is_empty():
		return []
	return [{"id": "clear", "label": "TO DRAWER"}]


# ── the frame: SERVE (GIVE), the next step, the tab ─────────────────────────

## SERVE hands the change over (GIVE): lit once the money is in the drawer.
func serve_ready() -> bool:
	var t := first()
	return not t.is_empty() and money_taken(t) and int(t["due"]) == sum_of(t["mat"])


func serve_now() -> void:
	if serve_ready():
		_give(first())


## What is best to do at the till now: the next thing rung up (a pack of Start off the wall
## first when they asked for one), the money off the mat, the change counted out of the
## drawer the biggest piece that fits first, SERVE when it is right.
func next_hint() -> Dictionary:
	var t := first()
	if t.is_empty():
		return {}
	var items: Array = t["items"]
	var rung: Array = t["rung"]
	if not all_rung(t):
		if _to_fetch(t) > 0:
			return {"rect": CIGS, "gesture": "click"}
		for i in mini(items.size(), _items.size()):
			if not rung.has(i) and (_items[i] as Sprite3D).visible:
				return {"node": _items[i], "gesture": "click"}
		return {}
	if not money_taken(t):
		return {"rect": Rect2(MAT_AT - MAT_R, MAT_R * 2.0), "gesture": "click"}
	var left := int(t["due"]) - sum_of(t["mat"])
	var mat: Array = t["mat"]
	if left < 0 or (left > 0 and mat.size() >= _change.size()):
		# Free a place for a larger note.
		return {"node": _change[mat.find(mat.min())], "gesture": "click"}
	for d in [10, 5, 2, 1]:
		if left >= d:
			for dd in DRAWER:
				if int(dd[0]) == d:
					return {"rect": _slot(dd), "gesture": "click"}
	return {"ui": "serve"}


func guest_point(_t: Dictionary) -> Vector3:
	return _stands_at(preload("res://scripts/jednota/jednota_layout.gd").QUEUE[0][0])


## Somebody in the queue: amber; the first in the red: red.
func alert() -> int:
	var t := first()
	if t.is_empty():
		return 0
	return 2 if RULES.patience_band(int(t.get("age", 0))) == 2 else 1


func bar_button(id: String) -> void:
	var t := first()
	match id:
		"give":
			_give(t)
		"clear":
			if not t.is_empty():
				shop.act(building_key, "mat", [str(t["visit"]), []])
				sfx("coin", -12.0, 0.8)


func _key(e: InputEventKey) -> void:
	if e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_give(first())


func bar_text() -> String:
	var n := tickets().size()
	return "QUEUE %d" % n if n > 0 else ""


func bar_counts() -> Array:
	var n := tickets().size()
	return [{"icon": pic(JTEX + "basket.png"), "n": "%d" % n}] if n > 0 else []


func big_ticket() -> Dictionary:
	return first()


# ── the warden at the till: its hand stands aside ────────────────────────────

func _me() -> String:
	return str(multiplayer.get_unique_id()) if INSTANCE.coop(self).is_active() else "me"


func _opened() -> void:
	_hold_t = 0.0
	if shop != null:
		shop.act(building_key, "till", [_me(), true])


var _repeat_t := 0.0
var _down_visit := ""


func down_begin() -> void:
	super.down_begin()
	_down_visit = str(first().get("visit", ""))
	_repeat_t = 0.43


func release() -> void:
	super.release()
	_down_visit = ""


func _tick(delta: float) -> void:
	# A quick tap or a drag to the mat still uses release(). Once a
	# stationary press starts repeating, consume the copy in the hand
	# so that letting go never counts one more piece.
	if _held.begins_with("c:") and _went < CLICK_PX and _repeat_t > 0.0:
		_repeat_t -= delta
		if _repeat_t <= 0.0:
			if not _carried.is_empty():
				_carry_end()
			var t := first()
			if not t.is_empty() and str(t["visit"]) == _down_visit:
				var mat: Array = t["mat"]
				if mat.size() < _change.size() and int(_held.substr(2)) <= int(t["due"]) - sum_of(mat):
					_press(_held)
					_repeat_t = 0.19
	_hold_t += delta
	if _hold_t >= 4.0 and shop != null:
		_hold_t = 0.0
		shop.act(building_key, "till", [_me(), true])


## The others see the packs of cigarettes you took off the wall on the counter (the rest of
## the till is the shop's shared state: what is rung, the money on the mat).
func _coop_vars() -> Array:
	return ["_fetched"]


func _closing() -> void:
	_down_visit = ""
	if shop != null:
		shop.act(building_key, "till", [_me(), false])


# ── debug (tools/jednota_check.gd, tools/jednota_shots.gd) ───────────────────

## One more piece of the right change onto the mat (the biggest that still fits), as a
## warden counts it out; false when it is all there (tools/movie_driver.gd).
func debug_next_coin() -> bool:
	var t := first()
	if t.is_empty() or not money_taken(t):
		return false
	var left := int(t["due"]) - sum_of(t["mat"])
	for v in [10, 5, 2, 1]:
		if left >= v:
			_press("c:%d" % v)
			return true
	return false


## The first in the queue rung up, their money taken and the right change counted out:
## the verdict ({} nobody in the queue).
func debug_serve_right() -> Dictionary:
	var t := first()
	if t.is_empty():
		return {}
	var visit := str(t["visit"])
	for i in (t["items"] as Array).size():
		_press("item:%d" % i)
	_press("paid")
	t = _ticket_of(visit)
	if t.is_empty():
		return {"ok": true, "exact": true}
	var left := int(t["due"])
	var mat: Array = []
	for v in [10, 5, 2, 1]:
		while left >= v:
			mat.append(v)
			left -= v
	shop.act(building_key, "mat", [visit, mat])
	var v: Dictionary = shop.serve(building_key, _ticket_of(visit), sum_of(mat))
	return v


func _ticket_of(visit: String) -> Dictionary:
	for t in tickets():
		if str(t["visit"]) == visit:
			return t
	return {}


## A coin in the hand for the coins, the bare glove for the notes and the rest.
func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	if id.begins_with("c:"):
		return "coin" if int(id.substr(2)) < 5 else "open"
	if id.begins_with("item:"):
		return "press"
	return "open"
