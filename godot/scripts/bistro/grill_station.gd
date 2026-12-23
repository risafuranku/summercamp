extends "res://scripts/bistro/bistro_station.gd"

## The grill on the kitchen island (the brief of 20. 10.: "a sausage off the grill with
## mustard and bread: turn it, don't burn it"). Its top is a Build texture (st_grill: the
## tray at the left, the grate over the gas in the middle, the resting rack at the right),
## the sausages sprites in the room (bistro/sausage_*.png).
##   the tray     a click: a sausage out of the box onto a free place on the grate (one of
##                the books' sausages)
##   a sausage    a click with the tongs turns it over; brown on both sides a click puts
##                it on the rack (for the pass: a sausage on a plate, mustard, bread);
##                black, a click bins it
## A gauge beside each piece shows the current side and when to turn or lift it. The
## grill goes on without you (kitchen.gd): a sausage left on it burns.

## Where the Build picture (bistro/st_grill.png) has them: the steel box, the grate, the
## rack.
const STEAM := preload("res://scripts/business/station_steam.gd")
const TRAY := Rect2(36, 118, 92, 172)
const SLOTS := [Vector2(250, 150), Vector2(380, 150), Vector2(250, 262), Vector2(380, 262)]
const RACK := Rect2(476, 100, 132, 222)
const SAUSAGE_M := 0.12
const GRATE := Rect2(186, 92, 260, 230)

var _tray: Array = []
var _sausages: Array = []
var _ready_mask := 0
var _rack: Array = []
var _smoke: Array = []
var _sizzle: AudioStreamPlayer


func _build() -> void:
	super._build()
	for i in 4:
		var t := sprite(TEX + "sausage_raw.png", SAUSAGE_M, true)
		# Lying lengthways in the box, two by two.
		put(t, TRAY.position + Vector2(24 + (i % 2) * 44, 42 + (i / 2) * 90), 0.012 + 0.001 * i)
		_tray.append(t)
	for i in SLOTS.size():
		var s := sprite(TEX + "sausage_raw.png", SAUSAGE_M, true)
		put(s, SLOTS[i], 0.016)
		_sausages.append(s)
		var puff := STEAM.make(self, local_at(SLOTS[i] + Vector2(0, -10), 0.03), Vector2(0.14, 0.3), float(i))
		puff.set("target", 0.0)
		puff.set("smoke", true)
		_smoke.append(puff)
	for i in 6:
		var r := sprite(TEX + "sausage_done.png", SAUSAGE_M, true)
		rest_at(r, RACK.position + Vector2(22 + (i % 3) * 44, 58 + (i / 3) * 104), 0.014)
		_rack.append(r)
	_sizzle = AudioStreamPlayer.new()
	var path := "res://assets/sfx/bistro/fryer.mp3"
	if ResourceLoader.exists(path):
		var st = (load(path) as AudioStreamMP3).duplicate()
		st.loop = true
		_sizzle.stream = st
	_sizzle.volume_db = -60.0
	add_child(_sizzle)


## What the side facing up looks like, from the two sides' states.
static func look_of(slot: Dictionary) -> String:
	var d := RULES.sausage_side(float(slot["t"][int(slot["down"])]))
	var u := RULES.sausage_side(float(slot["t"][1 - int(slot["down"])]))
	if d == 2 or u == 2:
		return "sausage_burnt"
	if u == 1 and d == 1:
		return "sausage_done"
	if u == 1:
		return "sausage_half"
	return "sausage_raw"


func _show() -> void:
	if kitchen == null or building_key == "":
		return
	var stock := maxi(0, BUSINESS.stock_of(building_key, "sausage"))
	for i in _tray.size():
		(_tray[i] as Sprite3D).visible = i < stock
	var g: Array = kitchen.site(building_key)["grill"]
	var any := false
	var ready_mask := 0
	for i in SLOTS.size():
		var s: Sprite3D = _sausages[i]
		var slot: Dictionary = g[i] if i < g.size() else {}
		s.visible = not slot.is_empty()
		(_smoke[i] as Node3D).set("target", 0.0)
		if slot.is_empty():
			turning("grill:%d" % i, -1)
			continue
		any = true
		if is_new("grill:%d" % i):
			hop(s)
		var over := turning("grill:%d" % i, int(slot["down"]))
		var look := look_of(slot)
		retex(s, TEX + look + ".png", SAUSAGE_M)
		put(s, SLOTS[i], 0.016)
		roll(s, over, 0.05)
		var down := float(slot["t"][int(slot["down"])])
		var side := RULES.sausage_side(down)
		if side == 1:
			ready_mask |= 1 << i
		if look == "sausage_burnt":
			# Black smoke off it.
			(_smoke[i] as Node3D).set("target", 1.4)
	if is_open() and ready_mask & ~_ready_mask:
		sfx("tick", -13.0, 1.25)
	_ready_mask = ready_mask
	var ready := kitchen.prep(building_key, "sausage")
	show_row("rack", _rack, ready)
	_sizzle.volume_db = move_toward(_sizzle.volume_db, -14.0 if any and is_visible_in_tree() else -60.0, 6.0)
	if any and not _sizzle.playing and _sizzle.stream != null and is_visible_in_tree():
		_sizzle.play()
	elif not any and _sizzle.playing and _sizzle.volume_db <= -59.0:
		_sizzle.stop()


func portion_timers() -> Array:
	var out: Array = []
	if kitchen == null or building_key == "":
		return out
	var g: Array = kitchen.site(building_key)["grill"]
	for i in mini(g.size(), SLOTS.size()):
		var slot: Dictionary = g[i]
		if slot.is_empty():
			continue
		var time := float(slot["t"][int(slot["down"])])
		var other := RULES.sausage_side(float(slot["t"][1 - int(slot["down"])]))
		var stage := 2 if other == 2 else RULES.sausage_side(time)
		var word := "Side 1" if other == 0 else "Side 2"
		if stage == 1:
			word = "Lift" if other == 1 else "Turn"
		elif stage == 2:
			word = "Bin"
		out.append({"point": view_point(SLOTS[i] + Vector2(0, 42), 0.026), "stage": stage, "word": word, "fill": time / RULES.GRILL_BURNT, "zone": RULES.GRILL_GOLD / RULES.GRILL_BURNT})
	return out


func _spots() -> Array:
	var out: Array = []
	if kitchen == null:
		return out
	var g: Array = kitchen.site(building_key)["grill"]
	var free := false
	for i in g.size():
		var slot: Dictionary = g[i]
		if slot.is_empty():
			free = true
			continue
		var look := look_of(slot)
		var verb := "Turn it over"
		if look == "sausage_burnt":
			verb = "Black: into the bin"
		elif look == "sausage_done":
			verb = "Brown all over: onto the rack"
		var spot := {"id": "slot:%d" % i, "node": _sausages[i], "verb": verb,
			"rect": Rect2(SLOTS[i] - Vector2(40, 43), Vector2(80, 110))}
		if look == "sausage_done":
			spot["carry"] = {"copy": _sausages[i], "hide": _sausages[i], "to": RACK}
		out.append(spot)
	var stock := maxi(0, BUSINESS.stock_of(building_key, "sausage"))
	if free:
		var tray := {"id": "tray", "rect": TRAY, "verb": "A sausage onto the grill (%d in the box)" % stock if stock > 0 else "No sausages: order them in the books"}
		if stock > 0:
			tray["carry"] = {"tex": TEX + "sausage_raw.png", "m": SAUSAGE_M, "to": GRATE}
		out.append(tray)
	return out


func where() -> String:
	return "pass"


func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	return "tongs_bare" if id.begins_with("slot:") or id == "tray" else "open"


func _press(id: String) -> void:
	if id == "tray":
		_lay()
	elif id.begins_with("slot:"):
		_use(int(id.substr(5)))


func _lay() -> void:
	var g: Array = kitchen.site(building_key)["grill"]
	for i in g.size():
		if not (g[i] as Dictionary).is_empty():
			continue
		if BUSINESS.stock_of(building_key, "sausage") == 0:
			say("", "The box is empty.")
			return
		if CoreRoot != null and INSTANCE.core(self).actions != null and not INSTANCE.core(self).actions.biz_take(building_key, {"sausage": 1}):
			return
		kitchen.act(building_key, "grill", [i, {"down": 0, "t": [0.0, 0.0]}])
		burst("fat", SLOTS[i], 0.02, Vector3.ZERO, 0.8)
		sfx("sizzle_in", -8.0, randf_range(0.95, 1.08))
		return
	say("", "The grill is full.")


func _use(i: int) -> void:
	var slot: Dictionary = (kitchen.site(building_key)["grill"] as Array)[i]
	if slot.is_empty():
		return
	match look_of(slot):
		"sausage_burnt":
			kitchen.act(building_key, "grill", [i, {}])
			sfx("scrape", -10.0)
			say("", "In the bin.")
		"sausage_done":
			if not kitchen.room_for(building_key, "sausage"):
				say("", "The rack is full.")
				return
			kitchen.act(building_key, "grill", [i, {}])
			kitchen.act(building_key, "prep", ["sausage", 1, [KITCHEN.sausage_quality(slot)]])
			sfx("plate_down", -12.0, 1.2)
		_:
			# A double click must not flip a freshly turned sausage back.
			if float(slot["t"][int(slot["down"])]) < 0.6:
				return
			var turned := slot.duplicate(true)
			turned["down"] = 1 - int(slot["down"])
			kitchen.act(building_key, "grill", [i, turned])
			burst("fat", SLOTS[i], 0.02)
			sfx("grill_turn", -8.0, randf_range(0.95, 1.1))


func _closing() -> void:
	_sizzle.stop()


## The sausages on the grill and on the rack, for the frame's bar.
func bar_text() -> String:
	if kitchen == null or building_key == "":
		return ""
	return "BOX %d  RACK %d" % [maxi(0, BUSINESS.stock_of(building_key, "sausage")), kitchen.prep(building_key, "sausage")]


func bar_counts() -> Array:
	if kitchen == null or building_key == "":
		return []
	var box := maxi(0, BUSINESS.stock_of(building_key, "sausage"))
	return [{"icon": pic(TEX + "sausage_raw.png"), "n": "%d" % box, "warn": box == 0},
		{"icon": pic(TEX + "sausage_done.png"), "n": "%d" % kitchen.prep(building_key, "sausage")}]


# ── debug (tools/bistro_check.gd, tools/bistro_shots.gd) ─────────────────────

func debug_click(id: String) -> void:
	_press(id)


## Every sausage on the grill `t` seconds on its side down.
func debug_cook(t: float) -> void:
	var g: Array = kitchen.site(building_key)["grill"]
	for i in g.size():
		var slot: Dictionary = g[i]
		if slot.is_empty():
			continue
		var s2 := slot.duplicate(true)
		s2["t"][int(s2["down"])] = t
		kitchen.act(building_key, "grill", [i, s2])


# ── the frame: the next step, the tab ────────────────────────────────────────

## What is best to do at the grill: a black one out, a brown side turned or onto the
## rack, a sausage on while they are wanted.
func next_hint() -> Dictionary:
	if kitchen == null or building_key == "":
		return {}
	var g: Array = kitchen.site(building_key)["grill"]
	var on := g.size() - g.count({})
	var urgent := RULES.grill_next(g)
	if urgent >= 0:
		return {"node": _sausages[urgent], "gesture": "click"}
	var prep := kitchen.prep(building_key, "sausage")
	if prep > 0 and not kitchen.crew_places(building_key).values().has("pass"):
		for t in kitchen.tickets(building_key, "pass"):
			if int(t["parts"].get("sausage", 0)) > 0:
				return {"tab": "pass"}
	if wanted("sausage") > on and on < g.size():
		if BUSINESS.stock_of(building_key, "sausage") == 0:
			return {"ui": "books", "verb": "Order sausages"}
		return spot_hint("tray")
	if not kitchen.tickets(building_key, "pass").is_empty() and wanted("sausage") == 0:
		return {"tab": "pass"}
	if on > 0:
		return {"verb": "Wait for green", "gesture": "wait"}
	return {}


func alert() -> int:
	if kitchen == null or building_key == "":
		return 0
	var st: Dictionary = kitchen.grill_state(building_key)
	if bool(st["burning"]):
		return 2
	return 1 if bool(st["ready"]) or wanted("sausage") > 0 else 0
