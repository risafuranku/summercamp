extends "res://scripts/bistro/bistro_station.gd"

## The pass (DESIGN.md §7b): the counter's top is a Build texture (st_pass: the goulash
## pot in its water bath, the tartar and the onion, the bell by the hatch), the things on
## it sprites in the room: what the stove and the board made ready on the heat shelf
## (fried cheese, chips, dumpling slices), the stack of clean plates, the plate you build.
## The plate is built Papa's way:
##   the ticket   the oldest is picked for you (click another on the rail to take that
##                one); it hangs big in the frame and ticks off what is on the plate;
##   the plate    a plate off the stack, then each thing for it (the ladle, a slice of
##                dumpling a click, the cheese, the chips, the tartar, the onion; the
##                grill's sausage off its shelf, a spoon of mustard, a slice of bread); a
##                click on the plate takes the last thing off again; SCRAPE bins it;
##   the bell     (or SERVE: Space, Enter) up through the hatch onto the floor's counter
##                for whoever the ticket is (the brief of 21. 10.: the kitchen plates, the
##                floor serves): the dish and its counts checked now (somebody else's dish
##                comes back), the wait and the money when the floor takes it out.
## The next step is lit (`next_hint`): a plate, then each thing the ticket still wants (or
## the station that makes it), then the bell; the floor when plates wait on the hatch.

const SHELF_CHEESE := Rect2(236, 70, 64, 50)
const SHELF_FRIES := Rect2(304, 70, 64, 50)
const SHELF_DUMPLING := Rect2(372, 70, 70, 50)
const POT := Rect2(20, 40, 200, 230)
const STACK := Rect2(232, 160, 70, 70)
const PLATE_AT := Vector2(372, 250)
const TARTAR := Rect2(450, 110, 85, 82)
const ONION := Rect2(520, 175, 105, 100)
const BELL := Rect2(548, 6, 70, 60)
## The grilled sausages off the grill, the mustard jar, the bread basket.
const SHELF_SAUSAGE := Rect2(446, 44, 98, 60)
const MUSTARD := Rect2(556, 72, 72, 96)
const BREAD := Rect2(440, 198, 78, 76)
## Where each thing lies on the plate (offset from its centre, design px).
const ON_PLATE := {
	"goulash": Vector2(-14, -6), "dumpling": Vector2(20, -4), "onion": Vector2(-16, -12),
	"cheese": Vector2(-12, -2), "fries": Vector2(18, 2), "tartar": Vector2(4, 20),
	"sausage": Vector2(-6, -2), "mustard": Vector2(14, -12), "bread": Vector2(20, 14),
}
const PLATE_LIFT := 0.016
## Where a plate, or anything for it, is carried.
const DROP_SEC := 0.13
## What flies as a thing lands on the plate.
const LAND_BITS := {"goulash": "goulash", "fries": "crumb", "cheese": "crumb", "bread": "crumb", "onion": "leaf"}
const PLATE_ZONE := Rect2(272, 170, 200, 170)
## The food on the plate a quarter bigger than drawn (to be told apart at a glance).
const FOOD_K := 1.25

var _plate: Array = []
## How good each thing on the plate was (the stove's slice, the chips, the goulash).
var _plate_q: Array = []
var _has_plate := false
var _out_t := -1.0
var _out_from := Vector3.ZERO
var _drop: Dictionary = {}
var _plate_spr: Sprite3D
var _food: Array = []
var _stack: Array = []
var _shelf: Dictionary = {}
var _stars: Array = []
var _stars_t := -1.0
var _star_n := 0


func _build() -> void:
	super._build()
	for i in 2:
		_stack.append(bstand("plates_stack", 1.1))
	_shelf = {"cheese": [], "fries": [], "dumpling": []}
	for i in 6:
		(_shelf["cheese"] as Array).append(bsprite("slice_golden_small"))
		(_shelf["fries"] as Array).append(bsprite("chips_rack"))
	for i in 12:
		(_shelf["dumpling"] as Array).append(bsprite("dumpling_slice", true, 1.4))
	_shelf["sausage"] = []
	for i in 4:
		var ss := sprite(TEX + "sausage_done.png", 0.12, true)
		(_shelf["sausage"] as Array).append(ss)
	put(sprite(TEX + "mustard_jar.png", 0.1, false), MUSTARD.get_center() + Vector2(0, 14), 0.0)
	put(sprite(TEX + "bread_basket.png", 0.16, true), BREAD.get_center(), 0.01)
	_plate_spr = bsprite("plate_top")
	_plate_spr.visible = false
	for i in 14:
		var f := bsprite("food_cheese")
		f.visible = false
		_food.append(f)
	for i in 3:
		var st := bsprite("star", false, 1.6)
		st.visible = false
		st.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		st.shaded = false
		_stars.append(st)


func where() -> String:
	return "pass"


func _opened() -> void:
	_auto_pick()


func _auto_pick() -> void:
	var tix := tickets()
	for t in tix:
		if str(t["id"]) == picked:
			return
	picked = str(tix[0]["id"]) if not tix.is_empty() else ""


func _picked_ticket() -> Dictionary:
	for t in tickets():
		if str(t["id"]) == picked:
			return t
	return {}


func _counts() -> Dictionary:
	var out := {}
	for p in _plate:
		out[p] = int(out.get(p, 0)) + 1
	return out


func plate_counts() -> Dictionary:
	return _counts()


func building_plate() -> bool:
	return _has_plate


func big_ticket() -> Dictionary:
	var t := _picked_ticket()
	return _with_patience(t) if not t.is_empty() else t


func serve_ready() -> bool:
	if not _has_plate or _plate.is_empty() or _out_t >= 0.0:
		return false
	var t := _picked_ticket()
	return not t.is_empty() and _counts() == t["parts"]


func serve_now() -> void:
	if serve_ready():
		_press("bell")


## What is best to do at the pass now: a plate; each thing the ticket still wants, in
## order, from its shelf (or the station that makes it when the shelf is bare); a thing
## too many off again; the bell. The floor when plates wait on the hatch and nothing is
## to be plated.
func next_hint() -> Dictionary:
	if kitchen == null or building_key == "" or _out_t >= 0.0:
		return {}
	var t := _picked_ticket()
	if t.is_empty():
		if not kitchen.hatch(building_key).is_empty() or not kitchen.tickets(building_key, "floor").is_empty():
			return {"tab": "floor"}
		if not kitchen.tickets(building_key, "bufet").is_empty():
			return {"tab": "bufet"}
		return {}
	if not _has_plate:
		if int(kitchen.plates(building_key)["clean"]) <= 0:
			return {"tab": "sink"}
		return {"rect": STACK, "gesture": "click"}
	var want: Dictionary = t["parts"]
	var have := _counts()
	for p in have:
		if int(have[p]) > int(want.get(p, 0)):
			return {"node": _plate_spr, "gesture": "click"}
	for p in RULES.PARTS:
		if int(have.get(p, 0)) >= int(want.get(p, 0)):
			continue
		match str(p):
			"goulash":
				var pot: Dictionary = kitchen.site(building_key)["pot"]
				return {"rect": POT, "gesture": "click"} if int(pot["level"]) > 0 and float(pot["heat"]) >= 0.6 else {"tab": "pot"}
			"cheese", "fries":
				return {"rect": SHELF_CHEESE if p == "cheese" else SHELF_FRIES, "gesture": "click"} if kitchen.prep(building_key, str(p)) > 0 else {"tab": "stove"}
			"dumpling":
				return {"rect": SHELF_DUMPLING, "gesture": "click"} if kitchen.prep(building_key, "dumpling") > 0 else {"tab": "pot"}
			"sausage":
				return {"rect": SHELF_SAUSAGE, "gesture": "click"} if kitchen.prep(building_key, "sausage") > 0 else {"tab": "grill"}
			"tartar":
				return {"rect": TARTAR, "gesture": "click"}
			"onion":
				return {"rect": ONION, "gesture": "click"}
			"mustard":
				return {"rect": MUSTARD, "gesture": "click"}
			"bread":
				if BUSINESS.stock_of(building_key, "bread") <= int(have.get("bread", 0)):
					return {"ui": "books", "verb": "Order bread"}
				return {"rect": BREAD, "gesture": "click"}
	return {"ui": "serve"}


## Plates to make: amber.
func alert() -> int:
	return 1 if kitchen != null and building_key != "" and not tickets().is_empty() else 0


# ── what the state looks like ────────────────────────────────────────────────

func _show() -> void:
	if kitchen == null or building_key == "":
		return
	# The clean plates in stacks of five or so, standing by the pot.
	var clean := int(kitchen.plates(building_key)["clean"]) - (1 if _has_plate else 0)
	var n_stack := mini(_stack.size(), ceili(maxi(0, clean) / 5.0))
	for i in _stack.size():
		var p: Sprite3D = _stack[i]
		p.visible = i < n_stack
		put(p, STACK.get_center() + Vector2(-16 + i * 30, 10), 0.0)
	var shelf_rects := {"cheese": SHELF_CHEESE, "fries": SHELF_FRIES, "dumpling": SHELF_DUMPLING, "sausage": SHELF_SAUSAGE}
	for part in _shelf:
		var have := kitchen.prep(building_key, str(part))
		var list: Array = _shelf[part]
		var r: Rect2 = shelf_rects[part]
		for i in list.size():
			var spr: Sprite3D = list[i]
			spr.visible = i < have
			if part == "dumpling":
				put(spr, r.position + Vector2(10 + (i % 4) * 15, 12 + (i / 4) * 12), 0.014)
			elif part == "sausage":
				put(spr, r.position + Vector2(48, 10 + i * 12), 0.014 + i * 0.002)
			else:
				put(spr, r.position + Vector2(18 + (i % 2) * 26, 12 + (i / 2) * 14), 0.014 + (i / 2) * 0.004)
	# The plate on the counter (or on its way up through the hatch) and what is on it.
	_plate_spr.visible = _has_plate
	for f in _food:
		(f as Sprite3D).visible = false
	if _has_plate:
		var base := local_at(PLATE_AT, PLATE_LIFT)
		if _out_t >= 0.0:
			var k := clampf(_out_t / 0.5, 0.0, 1.0)
			base = base.lerp(_out_from, 1.0 - pow(1.0 - k, 2.0))
		_plate_spr.position = base
		var placed := {}
		for i in mini(_plate.size(), _food.size()):
			var part := str(_plate[i])
			var n := int(placed.get(part, 0))
			placed[part] = n + 1
			var off: Vector2 = ON_PLATE.get(part, Vector2.ZERO) * FOOD_K
			if part == "dumpling":
				off += Vector2((n % 3) * 11 - 11, (n / 3) * 10 - 5)
			elif n > 0:
				off += Vector2(n * 7, n * 5)
			var spr: Sprite3D = _food[i]
			var key := "food_" + part
			if part == "dumpling":
				key = "dumpling_slice"
			bretex(spr, key, (1.4 if part == "dumpling" else 1.0) * FOOD_K)
			spr.visible = true
			# It falls the last bit onto the plate and gives as it lands.
			var dt := float(_drop.get(i, 1.0))
			var dk := clampf(dt / DROP_SEC, 0.0, 1.0)
			var lift := 0.006 + i * 0.002 + (1.0 - dk * dk) * 0.07
			var give := maxf(0.0, 1.0 - (dt - DROP_SEC) / 0.16) if dt >= DROP_SEC else 0.0
			spr.scale = Vector3.ONE * (1.0 + give * give * 0.16)
			spr.position = base + local_at(PLATE_AT + off, 0.0) - local_at(PLATE_AT, 0.0) + Vector3(0, lift, 0)
	for i in _stars.size():
		var st: Sprite3D = _stars[i]
		st.visible = _stars_t >= 0.0
		if st.visible:
			bretex(st, "star" if i < _star_n else "star_dim", 1.6)
			var sk := clampf((_stars_t - i * 0.09) / 0.22, 0.0, 1.0)
			put(st, PLATE_AT + Vector2(-30 + i * 30, -60), 0.16 + (1.0 - (1.0 - sk) * (1.0 - sk)) * 0.036)
			st.scale = Vector3.ONE * maxf(0.01, sk * (1.0 + sin(sk * PI) * 0.35))


# ── what can be used ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	if kitchen == null or _out_t >= 0.0:
		return out
	var pl: Dictionary = kitchen.plates(building_key)
	if not _has_plate and int(pl["clean"]) > 0:
		out.append({"id": "stack", "rect": STACK, "verb": "Take a clean plate (%d)" % int(pl["clean"]), "carry": {"tex": TEX + "plate_top.png", "m": dm("plate_top"), "to": PLATE_ZONE}})
	if _has_plate:
		var pot: Dictionary = kitchen.site(building_key)["pot"]
		if int(pot["level"]) > 0:
			out.append({"id": "goulash", "rect": POT, "verb": "Ladle goulash onto the plate" if float(pot["heat"]) >= 0.6 else "The goulash is not hot yet", "carry": _food_carry("goulash")})
		for part in ["cheese", "fries", "dumpling", "sausage"]:
			var have := kitchen.prep(building_key, part)
			if have > 0:
				var r: Rect2 = {"cheese": SHELF_CHEESE, "fries": SHELF_FRIES, "dumpling": SHELF_DUMPLING, "sausage": SHELF_SAUSAGE}[part]
				out.append({"id": part, "rect": r, "verb": "Put %s on the plate (%d)" % [_label(part), have], "carry": _food_carry(part)})
		# The tartar and the onion only with what they go on (24. 11.: a bistro of sausages
		# had a bowl of tartar nothing on its menu wanted).
		if on_menu("fries") or on_menu("smazak"):
			out.append({"id": "tartar", "rect": TARTAR, "verb": "Put tartar on the plate", "carry": _food_carry("tartar")})
		if on_menu("goulash"):
			out.append({"id": "onion", "rect": ONION, "verb": "Put onion on the plate", "carry": _food_carry("onion")})
		out.append({"id": "mustard", "rect": MUSTARD, "verb": "A spoon of mustard on the plate", "carry": _food_carry("mustard")})
		if BUSINESS.stock_of(building_key, "bread") != 0:
			out.append({"id": "bread", "rect": BREAD, "verb": "A slice of bread on the plate", "carry": _food_carry("bread")})
		if not _plate.is_empty():
			out.append({"id": "plate", "node": _plate_spr, "verb": "Take the %s off again" % _label(str(_plate[-1]))})
			var t := _picked_ticket()
			if not t.is_empty():
				out.append({"id": "bell", "rect": BELL, "verb": "Ring: out to %s" % ORDERS_first(str(t["name"]))})
	return out


## A thing for the plate, on its way to it in the hand.
func _food_carry(part: String) -> Dictionary:
	if part == "sausage":
		return {"tex": TEX + "sausage_done.png", "m": 0.12, "to": PLATE_ZONE}
	if part == "goulash":
		return {"tex": TEX + "food_goulash.png", "m": dm("food_goulash") * FOOD_K, "to": PLATE_ZONE, "in_tool": true}
	return {"tex": TEX + "food_%s.png" % part, "m": dm("food_" + part) * FOOD_K, "to": PLATE_ZONE}


## The tongs for the sausages, the ladle in the goulash, the bare glove for the rest.
func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	match id:
		"sausage", "cheese":
			return "tongs_bare"
		"goulash":
			return "ladle_full"
		"bell":
			return "press"
	return "open"


func _label(part: String) -> String:
	return {"goulash": "goulash", "dumpling": "a slice of dumpling", "onion": "onion", "cheese": "the fried cheese", "fries": "chips", "tartar": "tartar",
		"sausage": "the sausage", "mustard": "mustard", "bread": "a slice of bread"}.get(part, part)


func bar_buttons() -> Array:
	return [{"id": "scrape", "label": "SCRAPE"}] if _has_plate and _out_t < 0.0 else []


func bar_button(id: String) -> void:
	if id == "scrape":
		_scrape()


func _press(id: String) -> void:
	if _out_t >= 0.0:
		return
	match id:
		"stack":
			if _has_plate or int(kitchen.plates(building_key)["clean"]) <= 0:
				sfx("tick", -14.0, 0.7)
				return
			kitchen.act(building_key, "plates", [-1, 0])
			_has_plate = true
			_plate = []
			_plate_q = []
			_drop.clear()
			_auto_pick()
			sfx("plate_down", -8.0)
			hop(_plate_spr)
		"bell":
			if serve_ready():
				sfx("bell_ding", -4.0)
				_ring()
		"plate":
			if _plate.is_empty():
				return
			var q := float(_plate_q.pop_back()) if not _plate_q.is_empty() else -1.0
			_give_back(str(_plate.pop_back()), q)
			sfx("ladle_plate", -14.0, 1.3)
		_:
			_add(id)


func _add(part: String) -> void:
	if not _has_plate:
		return
	var counts := _counts()
	var q := -1.0
	match part:
		"goulash":
			var pot: Dictionary = (kitchen.site(building_key)["pot"] as Dictionary).duplicate()
			if int(pot["level"]) <= 0:
				return
			if float(pot["heat"]) < 0.6:
				say("", "Not hot yet.")
				return
			if int(counts.get("goulash", 0)) >= 2:
				return
			q = KITCHEN.goulash_quality(pot)
			pot["level"] = int(pot["level"]) - 1
			kitchen.act(building_key, "pot", [pot])
			sfx("ladle_plate", -6.0)
			if _hands_ui != null and is_instance_valid(_hands_ui):
				_hands_ui.call("flash", "ladle", 4)
		"cheese", "fries", "dumpling", "sausage":
			var got: Array = kitchen.take_q(building_key, part)
			if got.is_empty():
				sfx("tick", -14.0, 0.7)
				return
			if part != "dumpling":
				q = float(got[0])
			sfx("plate_down", -12.0, 1.3 if part == "dumpling" else 1.0)
		"bread":
			if int(counts.get("bread", 0)) >= 2:
				return
			# Bread is still on the cutting board until the bell. Switching to
			# another station or undoing a slice must not eat through the stock.
			if BUSINESS.stock_of(building_key, "bread") <= int(counts.get("bread", 0)):
				say("", "Order bread")
				return
			sfx("plate_down", -14.0, 1.4)
		"tartar", "onion", "mustard":
			if int(counts.get(part, 0)) >= 2:
				return
			sfx("ladle_plate", -12.0, 1.5)
		_:
			return
	_plate_q.append(q)
	_plate.append(part)
	_drop[_plate.size() - 1] = 0.0


## Back where it came from (the shelf, the pot); tartar and onion are just wiped off.
func _give_back(part: String, quality: float) -> void:
	match part:
		"goulash":
			var pot: Dictionary = (kitchen.site(building_key)["pot"] as Dictionary).duplicate()
			pot["level"] = int(pot["level"]) + 1
			kitchen.act(building_key, "pot", [pot])
		"cheese", "fries", "dumpling", "sausage":
			kitchen.act(building_key, "prep", [part, 1, [quality if quality >= 0.0 else 1.0]])


func _scrape() -> void:
	if not _has_plate:
		return
	_has_plate = false
	_plate = []
	kitchen.act(building_key, "plates", [0, 1])
	sfx("scrape", -8.0)
	say("", "In the bin.")


func _ring() -> void:
	var t := _picked_ticket()
	if t.is_empty():
		say("", "Nobody ordered that.")
		return
	var parts := _counts()
	if parts != t["parts"] or _out_t >= 0.0:
		return
	var bread := int(parts.get("bread", 0))
	if bread > 0 and not INSTANCE.core(self).actions.biz_take(building_key, {"bread": bread}):
		say("", "Order bread")
		return
	var verdict: Dictionary = kitchen.to_hatch(building_key, t, parts, _cook_q())
	var who := ORDERS_first(str(t["name"]))
	if not bool(verdict.get("ok", false)):
		say(who, ["That's not what I ordered.", "Whose is this?", "No. Look at the ticket."][randi() % 3])
		sfx("tick", -10.0, 0.6)
		return
	# Up and out through the hatch onto the floor's counter.
	_out_t = 0.0
	_out_from = local_at(PLATE_AT, PLATE_LIFT) + Vector3(0, 0.16, -0.66)
	sfx("plate_rack", -8.0)
	say("", "On the hatch: out to %s at the floor." % who)
	picked = ""


## The plate's cooking: what was cooked on it, on average (-1 nothing cooked).
func _cook_q() -> float:
	var total := 0.0
	var n := 0
	for q in _plate_q:
		if float(q) >= 0.0:
			total += float(q)
			n += 1
	return total / float(n) if n > 0 else -1.0


func _tick(delta: float) -> void:
	for k in _drop.keys():
		var was := float(_drop[k])
		_drop[k] = was + delta
		if was < DROP_SEC and was + delta >= DROP_SEC and int(k) < _plate.size():
			var part := str(_plate[int(k)])
			if LAND_BITS.has(part):
				burst(str(LAND_BITS[part]), PLATE_AT + ON_PLATE.get(part, Vector2.ZERO) * FOOD_K, PLATE_LIFT + 0.02, Vector3.ZERO, 0.6)
	if _stars_t >= 0.0:
		_stars_t += delta
		if _stars_t > 2.2:
			_stars_t = -1.0
	if _out_t >= 0.0:
		_out_t += delta
		if _out_t > 0.55:
			_out_t = -1.0
			_has_plate = false
			_plate = []
			_auto_pick()
	elif picked == "" or _picked_ticket().is_empty():
		_auto_pick()


## Prepared food belongs to the kitchen. What is currently on the plate
## is shared separately, without taking any ingredients a second time.
func _coop_vars() -> Array:
	return ["_has_plate", "_plate", "_plate_q", "_drop", "_out_t", "_out_from"]


func _closing() -> void:
	# A plate half built goes back on the stack (its food back where it came from).
	if _has_plate and _out_t < 0.0:
		for i in _plate.size():
			_give_back(str(_plate[i]), float(_plate_q[i]) if i < _plate_q.size() else -1.0)
		kitchen.act(building_key, "plates", [1, 0])
	_has_plate = false
	_plate = []
	_out_t = -1.0


const UI_MARKS := "res://assets/textury/ui/"
const LANG_S := preload("res://scripts/lang.gd")


func bar_text() -> String:
	var text := super.bar_text()
	if kitchen != null:
		var d: Dictionary = kitchen.today(building_key)
		if int(d["plates"]) > 0:
			text = "TODAY %d *%.1f $%d   " % [int(d["plates"]), float(d["stars"]), int(d["money"])] + text
	return text


## The day's plates, their stars, the money, then the plates on the bar.
func bar_counts() -> Array:
	var out: Array = []
	if kitchen != null:
		var d: Dictionary = kitchen.today(building_key)
		if int(d["plates"]) > 0:
			out.append({"icon": pic(TEX + "plate_top.png"), "n": "%d" % int(d["plates"])})
			out.append({"icon": pic(TEX + "star.png"), "n": "%.1f" % float(d["stars"])})
			out.append({"icon": pic(UI_MARKS + "mark_till.png"), "n": LANG_S.money("$%d" % int(d["money"]))})
	return out + super.bar_counts()


# ── debug (tools/bistro_coop.gd, tools/bistro_shots.gd) ──────────────────────

## A plate for the picked ticket, built from the trays as a player would.
func debug_build_picked() -> void:
	_auto_pick()
	var t := _picked_ticket()
	if t.is_empty():
		return
	if not _has_plate:
		_press("stack")
	var want: Dictionary = t["parts"]
	for p in RULES.PARTS:
		for i in int(want.get(p, 0)):
			_add(p)


func debug_click(id: String) -> void:
	_press(id)
