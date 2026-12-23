extends "res://scripts/jednota/jednota_station.gd"

## The deli counter (the brief of 20. 10.: "salami, cheese, bread: cut it, weigh it on the
## scale, wrap it in paper, the price by the weight"), the counter's far end by the till
## (jednota_layout SURFACES "deli", its Build picture st_deli: the board, the scale, the
## roll of paper). The order on the rail: who, what, how many deka (ten grams).
##   the board   with the piece of what they asked for on it: a click with the knife cuts a
##               slice onto the scale. Hold to slice up to the green mark.
##               Touch the scale to take one back.
##   the scale   its window says the weight in grams
##   the paper   when there's enough, wrap what is on the scale
##   the parcel  a click: over the counter; short and they want more, over and they take
##               it but it counts against you. It goes in their basket, paid at the till.

const LANG := preload("res://scripts/lang.gd")

## Where the Build picture (jednota/st_deli.png) has them: the board, the scale with its
## plate at the back and its dial in front, the roll of paper. Read grams on the dial,
## below the pile so even a loaf won't obscure the number.
const BOARD := Rect2(24, 117, 192, 215)
const BOARD_AT := Vector2(120, 224)
const SCALE := Rect2(234, 15, 170, 320)
const PLATE_AT := Vector2(318, 92)
const DISPLAY_AT := Vector2(318, 251)
const PAPER := Rect2(418, 100, 210, 196)
## What is left of a piece when its kilo is nearly gone (a share of its length); a slice's
## stroke of the knife.
const PIECE_END := 0.3
const SAW_SEC := 0.16
const PIECE_M := {"salami": 0.36, "cheese": 0.2, "bread": 0.26}
const SLICES_M := {"salami": 0.08, "cheese": 0.1, "bread": 0.16}
const PIECE_TEX := {"salami": "deli_salami", "cheese": "deli_cheese", "bread": "deli_bread"}
const SLICE_TEX := {"salami": "deli_salami_slices", "cheese": "deli_cheese_slices", "bread": "deli_bread_half"}

## The order picked on the rail (the parcel goes to them).
static var picked := ""

## What is on the scale: {good, grams: [each slice], wrapped} ({} nothing).
var _on: Dictionary = {}
var _piece: Sprite3D
var _pile: Array = []
var _parcel: Sprite3D
var _display: Label3D
var _rng := RandomNumberGenerator.new()
var _next_slice := 0.0
var _visit_check := 0.0
var _flying_to := 0.0
var _cut_t := -9.0
var _left := 1.0
var _piled := 0


func has_rail() -> bool:
	return true


func _build() -> void:
	super._build()
	_rng.randomize()
	_piece = jsprite("deli_salami", 0.36, true)
	put(_piece, BOARD_AT, 0.012)
	for i in 8:
		var s := jsprite("deli_salami_slices", 0.08, true)
		s.visible = false
		_pile.append(s)
	_parcel = jsprite("parcel", 0.16, true)
	_parcel.visible = false
	_display = Label3D.new()
	_display.font = RETRO_UI.FONT_BIG
	_display.font_size = 10
	_display.pixel_size = 0.43 / PX_PER_M
	_display.shaded = false
	_display.double_sided = true
	_display.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_display.modulate = Color(1.0, 0.6, 0.3)
	_display.outline_size = 0
	_display.rotation_degrees.x = -90.0
	_display.position = local_at(DISPLAY_AT, 0.032)
	_display.no_depth_test = true
	_display.render_priority = 6
	add_child(_display)


# ── the orders ───────────────────────────────────────────────────────────────

func tickets() -> Array:
	return shop.deli_tickets(building_key) if shop != null and building_key != "" else []


func _enough(t: Dictionary) -> bool:
	var weighed := grams() if str(_on.get("visit", "")) == str(t.visit) else 0.0
	return RULES.enough_for_parcel(weighed + shop.deli_available(building_key, t.good), t.want)


func rail_tickets() -> Array:
	var out: Array = []
	for t in tickets():
		var d: Dictionary = (t as Dictionary).duplicate()
		var age := int(t.get("age", 0))
		d["band"] = 0 if age < RULES.DELI_WAIT / 2 else (1 if age < RULES.DELI_WAIT - 5 else 2)
		d["left"] = 1.0 - clampf(float(age) / float(RULES.DELI_WAIT), 0.0, 1.0)
		d["shortage"] = not _enough(t)
		d["sig"] = str(int(float(d["left"]) * 12.0)) + ("!" if d.shortage else "")
		out.append(d)
	return out


func picked_ticket() -> String:
	return str(current().get("id", ""))


func rail_clicked(id: String) -> void:
	_next_slice = 0.0
	if not _on.is_empty() and id != str(_on.visit):
		say("", "Finish this parcel first.")
		sfx("tick", -16.0, 0.8)
		return
	picked = "" if picked == id and _on.is_empty() else id
	sfx("tick", -12.0, 1.2)


func current() -> Dictionary:
	var tix := tickets()
	var wanted := str(_on.get("visit", picked))
	var possible: Dictionary = {}
	for t in tix:
		if str(t.id) == wanted:
			return t
		if _on.is_empty() and possible.is_empty() and _enough(t):
			possible = t
	if not possible.is_empty():
		return possible
	return tix[0] if not tix.is_empty() and _on.is_empty() else {}


func big_ticket() -> Dictionary:
	return current()


func grams() -> float:
	var n := 0.0
	for g in (_on.get("grams", []) as Array):
		n += float(g)
	return n


## A deli order on the rail: the name, what (its picture), how many deka.
func draw_ticket(c: Control, t: Dictionary, size: Vector2) -> void:
	var paper: Texture2D = load("res://assets/textury/bistro/ticket.png") if ResourceLoader.exists("res://assets/textury/bistro/ticket.png") else null
	if paper != null:
		c.draw_texture_rect(paper, Rect2(Vector2.ZERO, size), false)
	else:
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.92, 0.88, 0.76))
	var f: Font = RETRO_UI.FONT_TEXT
	FACES.draw(c, Vector2(2, 2), 1, float(t.get("left", 1.0)), str(t.get("name", "")), _t)
	_mark_ticket(c, t, Vector2(13, 1))
	_edge_ticket(c, t, size)
	var ic := pic(JTEX + str(SLICE_TEX.get(str(t.get("good", "")), "")) + ".png")
	if ic != null:
		var sc := minf(1.0, 14.0 / maxf(ic.get_width(), ic.get_height()))
		c.draw_texture_rect(ic, Rect2(Vector2(floorf((size.x - ic.get_width() * sc) * 0.5), 13), (ic.get_size() * sc).floor()), false)
	var w := LANG.f("%d g", int(t.get("want", 0)))
	var ww := f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var ink := Color(0.65, 0.08, 0.03) if bool(t.get("shortage", false)) else Color(0.16, 0.12, 0.1)
	c.draw_string(f, Vector2(floorf((size.x - ww) * 0.5), size.y - 6), w, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
	var band := int(t.get("band", 0))
	var bar := Rect2(3, size.y - 3, size.x - 6, 2)
	c.draw_rect(bar, Color(0.1, 0.08, 0.06))
	c.draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * float(t.get("left", 1.0))), bar.size.y)), [RETRO_UI.C_GREEN, RETRO_UI.C_AMBER, RETRO_UI.C_RED][band])


## The order big: who, what, how much, what is on the scale against it.
func draw_big_ticket(c: Control, r: Rect2, t: Dictionary) -> void:
	var paper: Texture2D = load("res://assets/textury/bistro/ticket.png") if ResourceLoader.exists("res://assets/textury/bistro/ticket.png") else null
	if paper != null:
		c.draw_texture_rect(paper, r, false)
	else:
		c.draw_rect(r, Color(0.92, 0.88, 0.76))
	var x := r.position.x + 7
	var y := r.position.y + 18
	var ink := Color(0.16, 0.12, 0.1)
	c.draw_string(RETRO_UI.FONT_LABEL, Vector2(x, y), first_name(str(t["name"])).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 34, 8, SLIP_INK)
	_mark_ticket(c, t, Vector2(r.end.x - 23, y - 8), true)
	var text: Font = RETRO_UI.FONT_TEXT
	var wanted := int(t.want)
	var g := roundi(grams())
	var d := RULES.deli_difference(g, wanted)
	var green := Color(0.06, 0.37, 0.12)
	var red := Color(0.58, 0.09, 0.03)
	var on_mark := absf(d) <= RULES.DELI_GREEN
	var col := green if on_mark else (red if d > 0 else ink)
	var good := str(t.good)
	var label := tr(str(RULES.DELI[good]["label"])).to_upper()
	c.draw_string(text, Vector2(x, y + 15), label, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12, 8, ink)
	var target := LANG.f("%d DEKA", int(wanted / 10))
	c.draw_string(text, Vector2(x, y + 27), target, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ink)
	c.draw_string(text, Vector2(x, y + 27), "%d g" % wanted, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14, 8, ink)
	c.draw_string(RETRO_UI.FONT_BIG, Vector2(x, y + 47), "%d g" % g, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 14, 10, col)
	var track := Rect2(x, y + 53, r.size.x - 14, 7)
	var goal := floorf(track.size.x / 1.25)
	c.draw_rect(track, Color(0.66, 0.58, 0.42))
	var cursor := clampf(roundf((1.0 + d) * goal), 0.0, track.size.x)
	c.draw_rect(Rect2(track.position, Vector2(cursor, 7)), Color8(182, 121, 51))
	var span := roundf(goal * RULES.DELI_GREEN)
	c.draw_rect(Rect2(track.position + Vector2(goal - span, 0), Vector2(2 * span + 1, 7)), green)
	c.draw_rect(Rect2(track.position + Vector2(cursor - 1, -2), Vector2(2, 11)), ink)
	c.draw_rect(Rect2(track.position + Vector2(cursor - 1, 1), Vector2(2, 5)), Color(1.0, 0.95, 0.84))
	var note := tr("WRAPPED") if bool(_on.get("wrapped", false)) else tr("WRAP IT")
	if not _enough(t):
		note = tr("SHORTAGE")
		col = red
	elif not on_mark:
		note = LANG.f("%d G SHORT" if d < 0 else "%d G OVER", absi(wanted - g))
	c.draw_string(text, Vector2(x, y + 76), note, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 14, 8, col)
	var band := 0 if int(t.get("age", 0)) < RULES.DELI_WAIT / 2 else (1 if int(t.get("age", 0)) < RULES.DELI_WAIT - 5 else 2)
	var bar := Rect2(r.position.x + 6, r.end.y - 8, r.size.x - 12, 4)
	c.draw_rect(bar, Color(0.1, 0.08, 0.06, 0.8))
	c.draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * (1.0 - clampf(float(t.get("age", 0)) / float(RULES.DELI_WAIT), 0.0, 1.0))), bar.size.y)), [RETRO_UI.C_GREEN, RETRO_UI.C_AMBER, RETRO_UI.C_RED][band])


# ── what it looks like ───────────────────────────────────────────────────────

func _show() -> void:
	var t := current()
	var good := str(_on.get("good", t.get("good", "salami")))
	_piece.visible = not t.is_empty() or not _on.is_empty()
	if _piece.visible:
		retex(_piece, JTEX + str(PIECE_TEX[good]) + ".png", float(PIECE_M[good]))
		put(_piece, BOARD_AT, 0.018)
		_show_piece_left(good)
	var n := (_on.get("grams", []) as Array).size()
	if _t < _flying_to:
		n -= 1
	var wrapped := bool(_on.get("wrapped", false))
	for i in _pile.size():
		var s: Sprite3D = _pile[i]
		s.visible = not wrapped and i < n
		if s.visible and i >= _piled:
			hop(s)
		if s.visible:
			retex(s, JTEX + str(SLICE_TEX[good]) + ".png", float(SLICES_M[good]))
			put(s, PLATE_AT + Vector2(-8 + (i % 3) * 8, -6 + (i / 3) * 6), 0.03 + 0.003 * i)
	_piled = 0 if wrapped else mini(n, _pile.size())
	if wrapped and not _parcel.visible:
		hop(_parcel)
	_parcel.visible = wrapped
	if wrapped:
		put(_parcel, PLATE_AT, 0.035)
	var g := grams()
	_display.visible = not wrapped
	_display.text = "%d g" % int(round(g))
	var diff := RULES.deli_difference(g, int(t.get("want", 0)))
	_display.modulate = RETRO_UI.C_GREEN if absf(diff) <= RULES.DELI_GREEN else (RETRO_UI.C_RED_LIGHT if diff > RULES.DELI_GREEN else RETRO_UI.C_AMBER_LIGHT)


## The piece on the board as long as what is left of it: the knife eats it from its near
## end, a new one lies there whole.
func _show_piece_left(good: String) -> void:
	var left := clampf(float(shop.site(building_key)["cut"].get(good, 0.0)) / 1000.0, 0.0, 1.0)
	if left <= 0.0:
		left = 1.0
	_left = left
	var size := _piece.texture.get_size() if _piece.texture != null else Vector2.ONE
	var rows := maxf(2.0, roundf(size.y * (PIECE_END + (1.0 - PIECE_END) * left)))
	_piece.region_enabled = true
	_piece.region_rect = Rect2(0, 0, size.x, rows)
	_piece.offset = Vector2(0, (size.y - rows) * 0.5)


## The near end of the piece, where the knife goes (this node's space).
func _cut_at() -> Vector3:
	var size := _piece.texture.get_size() if _piece.texture != null else Vector2.ONE
	return local_at(BOARD_AT, 0.03) + Vector3(0, 0, size.y * _piece.pixel_size * (PIECE_END + (1.0 - PIECE_END) * _left - 0.5))


## The knife on the piece: across it, back and forth, with every slice.
func hand_anchor() -> Vector3:
	if _held != "cut" and _t - _cut_t > SAW_SEC:
		return super.hand_anchor()
	var k := clampf((_t - _cut_t) / SAW_SEC, 0.0, 1.0)
	return _cut_at() + Vector3(sin(k * TAU) * 0.035, 0.012 * absf(cos(k * PI)), 0.0)


# ── what can be done ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	var t := current()
	if t.is_empty():
		return out
	var good := str(_on.get("good", t.get("good", "salami")))
	var wrapped := bool(_on.get("wrapped", false))
	if not wrapped:
		out.append({"id": "cut", "rect": BOARD, "verb": LANG.f("Cut a slice of the %s onto the scale", tr(str(RULES.DELI[good]["label"])).to_lower())})
		if not _on.is_empty():
			out.append({"id": "off", "rect": SCALE, "verb": LANG.f("A slice back off the scale (%d g)", int(round(grams())))})
			out.append({"id": "wrap", "rect": PAPER, "verb": "Wrap it in paper", "carry": {"tex": JTEX + "parcel.png", "m": 0.14, "to": SCALE}})
	else:
		var who := first_name(str(t.get("name", ""))) if not t.is_empty() else ""
		out.append({"id": "give", "node": _parcel, "verb": LANG.f("Over the counter to %s (%d g)", [who, int(round(grams()))]) if who != "" else "Nobody asked for it", "carry": {"copy": _parcel, "hide": _parcel, "over": 90.0, "lit": Rect2(120, 6, 400, 74)}})
	return out


## The knife in the left: the scale is on the right of the board.
func hand_left() -> bool:
	return hand_tool() == "knife"


func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	match id:
		"cut":
			return "knife"
		"wrap":
			return "wrap"
	return "open"


func _press(id: String) -> void:
	var t := current()
	if t.is_empty():
		return
	match id:
		"cut":
			if _cut(t) and RULES.deli_difference(grams(), t.want) < -RULES.DELI_GREEN:
				_next_slice = 0.29
		"off":
			var pieces: Array = _on.get("grams", [])
			if not pieces.is_empty() and not bool(_on.wrapped):
				shop.put_back_slices(building_key, _on.good, float(pieces.pop_back()))
				_pass_slice(str(_on.good), false)
				_flying_to = 0.0
				sfx("box_down", -16.0, 1.8)
				if pieces.is_empty():
					_on = {}
		"wrap":
			if _on.is_empty():
				return
			if not RULES.enough_for_parcel(grams(), t.want):
				say("", LANG.f("Another %d g.", int(t.want) - roundi(grams())))
				sfx("tick", -12.0, 0.8)
				return
			_on["wrapped"] = true
			sfx("res://assets/sfx/jednota/paper_wrap.mp3", -8.0)
		"give":
			_give(t)


func _release(_id: String) -> void:
	_next_slice = 0.0


func _tick(delta: float) -> void:
	if _on.is_empty():
		_next_slice = 0.0
		return
	_visit_check -= delta
	if _visit_check <= 0.0:
		_visit_check = 0.25
		if current().is_empty():
			_put_back()
			return
	if _next_slice <= 0.0:
		return
	if _held != "cut" or _hover != "cut" or bool(_on.wrapped):
		_next_slice = 0.0
		return
	_next_slice -= delta
	if _next_slice > 0.0:
		return
	var t := current()
	if t.is_empty() or not _cut(t, true):
		return
	if RULES.deli_difference(grams(), t.want) < -RULES.DELI_GREEN:
		_next_slice = 0.16


func _pass_slice(good: String, onto: bool) -> void:
	var a := _cut_at()
	var b := local_at(PLATE_AT, 0.045)
	fly(JTEX + str(SLICE_TEX[good]) + ".png", SLICES_M[good], a if onto else b, to_global(b if onto else a), 0.135, 0.06)


func _cut(t: Dictionary, repeat := false) -> bool:
	if t.is_empty() or bool(_on.get("wrapped", false)):
		return false
	if not _enough(t):
		say("", "SHORTAGE")
		return false
	var good := str(t.good)
	if repeat and shop.deli_available(building_key, good) == 0:
		return false
	var slice := roundf(float(RULES.DELI[good]["slice"]) * _rng.randf_range(0.75, 1.3))
	if repeat:
		slice = minf(slice, float(t.want) - grams())
	var got: float = shop.cut_slice(building_key, good, slice)
	if got <= 0.0:
		say("", "None left. Order it in the books.")
		return false
	if _on.is_empty():
		picked = str(t.id)
		_on = {"visit": picked, "good": good, "grams": [], "wrapped": false}
	(_on["grams"] as Array).append(got)
	_cut_t = _t
	if _open:
		burst("crumb", design_of(_cut_at()), 0.03, Vector3.ZERO, 0.6 if good != "bread" else 1.4)
		_pass_slice(good, true)
		_flying_to = _t + 0.12
	sfx("res://assets/sfx/jednota/knife_slice.mp3", -8.0, _rng.randf_range(0.95, 1.08))
	if not repeat or RULES.deli_difference(grams(), t.want) >= -RULES.DELI_GREEN:
		sfx("res://assets/sfx/jednota/scale.mp3", -14.0, _rng.randf_range(0.95, 1.05))
	return true


func _put_back() -> void:
	_next_slice = 0.0
	_flying_to = 0.0
	if not _on.is_empty() and is_instance_valid(shop) and building_key != "":
		shop.put_back_slices(building_key, _on.good, grams())
	_on = {}
	picked = ""


func _give(t: Dictionary) -> void:
	if t.is_empty() or _on.is_empty():
		return
	var who := first_name(str(t["name"]))
	if str(_on["good"]) != str(t["good"]):
		say(who, LANG.f("I asked for %s.", tr(str(RULES.DELI[str(t["good"])]["label"])).to_lower()))
		return
	var v: Dictionary = shop.deli_serve(building_key, t, grams(), bool(_on["wrapped"]))
	if not bool(v.get("ok", false)):
		_on["wrapped"] = false
		say(who, " ".join((v.get("notes", []) as Array).map(func(n): return tr(str(n)))))
		score_card(v, str(RULES.DELI[str(t["good"])]["label"]))
		return
	_on = {}
	picked = ""
	var them := guest_point(t)
	if them != Vector3.INF:
		fly(JTEX + "parcel.png", 0.16, _grip.last_from(local_at(PLATE_AT, 0.04)), them - Vector3(0, 0.7, 0), 0.4, 0.14)
	sfx("bag", -10.0)
	score_card(v, str(RULES.DELI[str(t["good"])]["label"]))
	var notes: Array = v.get("notes", [])
	say(who, " ".join(notes.map(func(n): return tr(str(n)))) if not notes.is_empty() else ["Lovely. Thank you.", "Just right.", "And some for tomorrow, then."][_rng.randi() % 3])


func guest_point(_t: Dictionary) -> Vector3:
	return _stands_at(preload("res://scripts/jednota/jednota_layout.gd").DELI_QUEUE[0][0])


func bar_buttons() -> Array:
	if bool(_on.get("wrapped", false)):
		return [{"id": "unwrap", "label": "UNWRAP"}]
	return [{"id": "bin", "label": "BIN"}] if not _on.is_empty() else []


func bar_button(id: String) -> void:
	if id == "unwrap" and not _on.is_empty():
		_on.wrapped = false
		sfx("res://assets/sfx/jednota/paper_wrap.mp3", -12.0, 1.18)
	elif id == "bin":
		_next_slice = 0.0
		_on = {}
		sfx("bin", -10.0)


static func _stock_label(available: int) -> String:
	return LANG.f("%d kg", available / 1000) if available > 0 and available % 1000 == 0 else LANG.f("%d g", available)


func bar_text() -> String:
	if building_key == "" or shop == null:
		return ""
	var parts: Array = []
	for g in RULES.DELI:
		parts.append("%s %s" % [tr(str(RULES.DELI[g]["label"])).to_upper(), _stock_label(shop.deli_available(building_key, g))])
	return "  ".join(parts)


func bar_counts() -> Array:
	if building_key == "" or shop == null:
		return []
	var out: Array = []
	var orders: Variant
	for g in RULES.DELI:
		var left: int = shop.deli_available(building_key, g)
		var warn := left == 0
		if not warn and left < int(RULES.DELI[g].asks.max()):
			if orders == null:
				orders = tickets()
			for order in orders:
				if order.good == g and not _enough(order):
					warn = true
					break
		out.append({"icon": pic(JTEX + str(SLICE_TEX[g]) + ".png"), "n": _stock_label(left), "warn": warn})
	return out


## The others in the shop see the slices on the scale, its reading and the parcel as the
## warden at the counter has them (station3d coop_view). Only that warden cuts and weighs.
func _coop_vars() -> Array:
	return ["_on"]


func _closing() -> void:
	_put_back()


# ── debug (tools/podniky_check.gd, tools/jednota_shots.gd) ───────────────────

func debug_click(id: String) -> void:
	_press(id)


## Cut till the scale says about what the order wants.
func debug_cut_to_want() -> void:
	var t := current()
	if t.is_empty():
		return
	var guard := 0
	while grams() < float(t["want"]) and guard < 60:
		if not _cut(t):
			break
		guard += 1


## What the counter shows (tools/jednota_coop.gd): slices on the scale, its reading, the
## parcel, the pile drawn.
func debug_scale() -> Dictionary:
	var drawn := 0
	for s in _pile:
		if (s as Sprite3D).visible:
			drawn += 1
	return {"slices": (_on.get("grams", []) as Array).size(), "grams": roundi(grams()), "wrapped": bool(_on.get("wrapped", false)),
		"parcel": _parcel.visible, "pile": drawn, "display": _display.text if _display.visible else ""}


# ── the frame: SERVE, the next step, the tab ─────────────────────────────────

func serve_ready() -> bool:
	return not _on.is_empty() and bool(_on.get("wrapped", false)) and not current().is_empty()


func serve_now() -> void:
	_give(current())


## What is best to do at the deli counter: slices onto the scale to the weight asked, one
## back when it is over, wrapped, SERVE.
func next_hint() -> Dictionary:
	var t := current()
	if t.is_empty() or not _enough(t):
		return {}
	if not _on.is_empty() and bool(_on.get("wrapped", false)):
		return {"ui": "serve"}
	var want := float(t.get("want", 0))
	var g := grams()
	var diff := RULES.deli_difference(g, int(want))
	if diff > RULES.DELI_GREEN and not _on.is_empty() and (_on.grams as Array).size() > 1:
		return {"rect": SCALE, "gesture": "click"}
	if diff >= -RULES.DELI_GREEN or shop.deli_available(building_key, t.good) == 0:
		return {"rect": PAPER, "gesture": "click"}
	return {"rect": BOARD, "gesture": "hold"}


## Somebody waiting for a parcel: amber.
func alert() -> int:
	return 1 if shop != null and building_key != "" and not tickets().is_empty() else 0
