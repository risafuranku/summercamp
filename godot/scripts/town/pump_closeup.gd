extends "res://scripts/closeup/closeup_view.gd"

## The side job at the Benzina in Lesna, close up: the pump's face (Grok picture) with its
## rolling counter, three nozzles and the car at the side. The driver says what they
## want: a fuel and an amount (dollars, litres, or full). Take the right nozzle (green
## Natural, yellow Special, black diesel), hold the left button to pump (it starts slow,
## then runs), let go to stop; the drums roll in steps. Hang the nozzle back up when you
## are done and they pay: Lojza's two dollars a car, and a tip if you stopped right on it.
## Over, and they will not pay for the extra; the wrong fuel, and Lojza takes ten off you.
##
## pump_job.gd opens it with an order and hears `served` with what came of it.

signal served(result: Dictionary)

const LOOP_PLAYER := preload("res://scripts/audio/loop_player.gd")
const PIC := "res://assets/textury/town/closeup_pump.png"
const HAND := "res://assets/textury/hands/nozzle.png"
const SFX := "res://assets/sfx/town/"
const PUMP_RUN := preload("res://assets/sfx/town/pump_run.mp3")
const SFX_COINS := "res://assets/sfx/pub/coins_bar.mp3"
const DRUMS := Rect2(90, 33, 110, 41)
const ROW_Y := [33.0, 57.0]
const DRUM_H := 17.0
const NOZZLES := {"natural": Rect2(95, 98, 22, 40), "special": Rect2(128, 98, 26, 40), "diesel": Rect2(163, 98, 26, 40)}
const CAP := Vector2(262, 100)
const PRICE := {"natural": 0.8, "special": 0.75, "diesel": 0.7}
const NAMES := {"natural": "Natural", "special": "Special", "diesel": "diesel"}
## Litres a second at full flow, and how long it takes to get there.
const LANG = preload("res://scripts/lang.gd")
const FILL := Rect2(218, 198, 95, 20)
const DONE := Rect2(82, 198, 120, 20)
const FLOW := 3.2
const RAMP := 0.7

var order: Dictionary = {}       # {fuel, kind: "money"|"litres"|"full", amount, tank, who}
var _held := ""                  # the nozzle in hand, or ""
var _litres := 0.0
var _pumping := false
var _trigger := false
var _settled_fuel := ""
var _result: Dictionary = {}
var _pump_t := 0.0
var _hand: Texture2D
var _loop: AudioStreamPlayer
var _full := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super._ready()
	picture = load(PIC) if ResourceLoader.exists(PIC) else null
	_hand = load(HAND) if ResourceLoader.exists(HAND) else null
	_loop = AudioStreamPlayer.new()
	add_child(_loop)
	_rng.randomize()


## Litres stay in this tank even if you leave to serve another pump.
## Never restore a pressed trigger.
func progress() -> Dictionary:
	return {"held": _held, "litres": _litres, "full": _full}


func start(o: Dictionary, previous: Dictionary = {}) -> void:
	order = o
	_trigger = false
	_settled_fuel = ""
	_result = {}
	_held = str(previous.get("held", ""))
	_litres = float(previous.get("litres", 0.0))
	_full = bool(previous.get("full", false))
	_pump_t = 0.0
	_pumping = false
	open_view()
	say(str(o.get("who", "Driver")), _order_text())


func _order_text() -> String:
	var fuel := str(NAMES[order["fuel"]])
	match str(order["kind"]):
		"money":
			return "%s. %d dollars' worth, please." % [fuel.capitalize(), int(order["amount"])]
		"litres":
			return "%s, %d litres. Not a drop more, I measure it at home." % [fuel.capitalize(), int(order["amount"])]
	return "Fill her up. %s." % fuel.capitalize()


## While held the trigger can still run past the order. Once released
## there is no reason to prompt for more on an overfill or a wrong grade.
func _done_filling() -> bool:
	return _full or (_litres >= 0.05 and (_held != order.fuel or _litres >= _target() - _margin()))


func _hotspots() -> Array:
	var out: Array = []
	if order.is_empty():
		return out
	for k in NOZZLES:
		var r: Rect2 = NOZZLES[k]
		if _held == k or _litres < 0.05:
			out.append({"id": "hang" if _held == k else "take:" + str(k), "rect": Rect2(r.get_center().x - 16, 94, 32, 63)})
	if _held != "":
		out.append({"id": "hang", "rect": DONE})
		if _done_filling() and not _trigger:
			out.append({"id": "hang", "rect": FILL})
		else:
			out.append({"id": "car", "rect": Rect2(214, 20, 106, 201)})
	return out


func _input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse = (event.position - _view.position) / float(_k)
		if not Rect2(0, 0, W, H).has_point(_mouse):
			_mouse = Vector2(-1, -1)
		_hover = _hotspot_at(_mouse)
		_trigger = false
		if not event.pressed and _pumping:
			_stop_flow()
	super._input(event)


func _clicked(id: String) -> void:
	if order.is_empty():
		return
	if id == "car":
		_trigger = true
		return
	if id.begins_with("take:") and _litres < 0.05:
		_litres = 0.0
		_held = id.trim_prefix("take:")
		play(SFX + "nozzle_out.mp3", -6.0)
		return
	if id == "hang":
		_finish()


func _tick(delta: float) -> void:
	# Picking a nozzle, even by a long press, cannot dispense a drop.
	_trigger = _trigger and hovered() == "car" and INSTANCE.input(self).is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var want := _trigger and _held != "" and not _full and not order.is_empty()
	if want and not _pumping:
		_pumping = true
		_pump_t = 0.0
		LOOP_PLAYER.play(_loop, PUMP_RUN.resource_path, -8.0)
	elif not want and _pumping:
		_stop_flow()
	if _pumping:
		_pump_t += delta
		_dispense(delta)


func _stop_flow() -> void:
	_pumping = false
	_loop.stop()
	play(SFX + "pump_click.mp3", -6.0)


func _dispense(delta: float) -> void:
	var flow := FLOW * clampf(_pump_t / RAMP, 0.08, 1.0)
	# Ease down through the last litre. Still possible to overfill. A
	# stalled frame cannot cost the player a whole litre in one tick.
	var left := _target() - _litres
	if order.kind != "full":
		flow = minf(flow, clampf(left * 3.0, 0.18, FLOW))
	_litres += flow * minf(delta, 0.1)
	# A full tank clicks the nozzle off by itself.
	if _litres >= float(order.get("tank", 40.0)):
		_litres = float(order.get("tank", 40.0))
		_full = true
		_trigger = false
		_pumping = false
		_loop.stop()
		play(SFX + "pump_click.mp3", -2.0)


func _money() -> float:
	var kind := _held if _held != "" else _settled_fuel
	return _litres * float(PRICE.get(kind, 0.8))


func _target() -> float:
	if order.kind == "money":
		return float(order.amount) / float(PRICE[order.fuel])
	if order.kind == "litres":
		return float(order.amount)
	return float(order.tank)


func _margin() -> float:
	if order.kind == "money":
		return 0.05 / float(PRICE[order.fuel])
	return 0.01 if order.kind == "full" else 0.05


func _finish() -> void:
	play(SFX + "pump_click.mp3", -8.0)
	_loop.stop()
	_pumping = false
	var result := {"fee": 0, "tip": 0, "fine": 0, "line": ""}
	_trigger = false
	if _litres < 0.05:
		_litres = 0.0
		_held = ""
		return
	if _held != str(order["fuel"]):
		result["fine"] = 10
		result["line"] = "%s? In my car? You wait till Lojza hears about this." % str(NAMES[_held]).capitalize()
	else:
		var want := 0.0
		var got := 0.0
		match str(order["kind"]):
			"money":
				want = float(order["amount"])
				got = _money()
			"litres":
				want = float(order["amount"])
				got = _litres
			_:
				want = float(order.get("tank", 40.0))
				got = _litres
		var off := got - want
		var tol := 0.05 if str(order["kind"]) != "full" else 0.01
		result["fee"] = 2
		if absf(off) <= tol or (str(order["kind"]) == "full" and _full):
			result["tip"] = 3 + _rng.randi_range(0, 2)
			result["line"] = "Right on it. Here, for you." if str(order["kind"]) != "full" else "Full to the neck. Good lad."
		elif off < 0.0 and off > -0.6:
			result["tip"] = 1
			result["line"] = "Near enough."
		elif off < 0.0:
			result["line"] = "That's not what I asked for. Here, take it, I'm late."
		else:
			result["fee"] = 1
			result["line"] = "I said %s. I'm not paying for your extra." % (("%d dollars" % int(order["amount"])) if str(order["kind"]) == "money" else ("%d litres" % int(order["amount"])))
	_settled_fuel = _held
	_held = ""
	if int(result["fee"]) + int(result["tip"]) > 0:
		play(SFX_COINS, -4.0)
	say(str(order.get("who", "Driver")), str(result["line"]))
	_result = result
	order = {}
	served.emit(result)
	get_tree().create_timer(1.6).timeout.connect(func():
		if visible and is_same(_result, result) and order.is_empty():
			close_view()
	)


func _closing() -> void:
	_trigger = false
	_loop.stop()
	_pumping = false


# ── drawing ──────────────────────────────────────────────────────────────────

func _paint(c: Control) -> void:
	if picture == null:
		c.draw_rect(Rect2(0, 0, W, PIC_H), Color(0.3, 0.3, 0.32))
		c.draw_rect(Rect2(80, 10, 140, 210), Color(0.75, 0.2, 0.15))
		c.draw_rect(DRUMS, Color(0.9, 0.9, 0.86))
	# The counter: litres on top, dollars below, each drum rolling to the next digit.
	var money := _money()
	var display_money := money * LANG.CROWNS_PER_DOLLAR if LANG.current == "cs" else money
	# Stopped drums settle on whole digits. Keep the unrounded bill for scoring.
	_drums(c, ROW_Y[0], _litres * 100.0 if _pumping else roundf(_litres * 100.0), 2)
	_drums(c, ROW_Y[1], display_money * 100.0 if _pumping else roundf(display_money * 100.0), 2)
	# The nozzles: the one in your hand is gone from its holster.
	if _held != "":
		var r: Rect2 = NOZZLES[_held]
		# The hose stays attached below a recessed, empty metal cradle.
		var socket := Rect2(r.position + Vector2(-1, -1), r.size + Vector2(2, 6))
		c.draw_rect(socket, Color("783927"))
		c.draw_rect(socket.grow(-1), Color("432b22"))
		c.draw_rect(socket.grow(-2), Color("696056"), false, 1)
		c.draw_rect(socket.grow(-3), Color("161411"))
		c.draw_rect(socket.grow(-5), Color("211f1a"))
		c.draw_rect(Rect2(socket.position + Vector2(5, 6), Vector2(socket.size.x - 10, 3)), Color("12100e"))
		if _hand != null:
			var k := 0.55
			var size := Vector2(_hand.get_width(), _hand.get_height()) * k
			var shake := Vector2(0, 1 if _pumping and int(floorf(_pump_t * 12.0)) % 2 == 0 else 0)
			c.draw_texture_rect(_hand, Rect2((CAP + Vector2(-8, -18) + shake).floor(), size), false)
	_tag(c, Rect2(202, 35, 18, 12), "l", Color("201b16"), Color("ede3be"))
	_tag(c, Rect2(202, 60, 18, 12), "Kč" if LANG.current == "cs" else "$", Color("201b16"), Color("ede3be"))
	if not order.is_empty():
		_docket(c)
	elif not _result.is_empty():
		_settlement(c)


## A fuel order's white docket stays up until the nozzle goes back. Labels
## and the two readouts use the same units as the hand-written amount.
func _tag(c: Control, r: Rect2, s: String, paper: Color, ink: Color, bold := false) -> void:
	c.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Color(0.06, 0.045, 0.025, 0.8))
	c.draw_rect(r, paper)
	c.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), paper.lightened(0.18))
	c.draw_string(RETRO_UI.FONT_LABEL if bold else RETRO_UI.FONT_TEXT, r.position + Vector2(0, floorf(r.size.y / 2) + 3), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 8, ink)


func _docket(c: Control) -> void:
	var black := Color("201b16")
	var bone := Color("ede3be")
	var red := Color("ad3b23")
	var green := Color("316540")
	var hot := RETRO_UI.C_AMBER
	var amount: String = tr("Full tank")
	var goal := _target()
	var over := _litres - goal
	var tol := _margin()
	var close := absf(over) <= tol
	var full := str(order.kind) == "full"
	var good: bool = _held == "" or _held == order.fuel
	var grade := tr(str(NAMES[order.fuel])).to_upper()
	if not full:
		amount = LANG.money("$%d" % int(order.amount)) if order.kind == "money" else "%d l" % int(order.amount)
	_tag(c, Rect2(7, 9, 64, 13), tr("FUEL ORDER"), red, bone, true)
	_tag(c, Rect2(7, 22, 64, 15), grade, bone, black, true)
	_tag(c, Rect2(7, 37, 64, 15), amount, bone, black, true)
	var rate := float(PRICE[order.fuel])
	var price := "$%.2f/l" % rate
	if LANG.current == "cs":
		price = ("%.2f Kč/l" % (rate * LANG.CROWNS_PER_DOLLAR)).replace(".", ",")
	_tag(c, Rect2(7, 52, 64, 13), price, Color("cdbf9d"), black)
	for key in NOZZLES:
		var r: Rect2 = NOZZLES[key]
		var marked: bool = _held == key or hovered() == "take:" + str(key)
		var color := hot if marked else bone
		if _held == key and not good:
			color = Color("ff9470")
		var box := Rect2(r.get_center().x - 16, 144, 32, 12)
		_tag(c, box, tr(str(NAMES[key])).capitalize(), color, black)
		if marked or (_held == "" and key == order.fuel):
			c.draw_rect(r.grow(2), hot if marked else bone, false, 1)
	var remaining := "%0.2f l" % absf(over)
	if order.kind == "money":
		remaining = "%.1f Kč" % (absf(_money() - float(order.amount)) * LANG.CROWNS_PER_DOLLAR) if LANG.current == "cs" else "$%.2f" % absf(_money() - float(order.amount))
	if LANG.current == "cs":
		remaining = remaining.replace(".", ",")
	var state := tr("Choose a nozzle")
	if _held != "":
		if not good:
			state = tr("Wrong fuel")
		elif close:
			var matched := roundi(_litres * 100) == roundi(goal * 100)
			if order.kind == "money":
				var units := 100.0 * (LANG.CROWNS_PER_DOLLAR if LANG.current == "cs" else 1)
				matched = roundi(_money() * units) == roundi(float(order.amount) * units)
			state = tr("On target") if matched else tr("Within tolerance")
		elif over > tol:
			state = tr("Over") + "  " + remaining
		elif full:
			state = tr("Full tank")
		else:
			state = tr("Left to fill") + "  " + remaining
	var paint := red if not good or over > tol else green if close else black
	_tag(c, Rect2(82, 171, 120, 15), state, paint, bone)
	_gauge(c, goal, tol, full, good)
	if _held == "":
		return
	var prompt := tr("Hold to fill") if not _pumping else tr("Let go to stop")
	if _pumping and (not good or over >= -tol):
		prompt = tr("Stop!")
	elif _done_filling():
		prompt = tr("Return nozzle")
	elif not good:
		prompt = tr("Wrong fuel")
	var highlight := hovered() == "car" or _pumping or (_done_filling() and hovered() == "hang")
	_tag(c, FILL, prompt, hot if highlight else bone, black)
	var button := tr("Finish") if _litres >= 0.05 else tr("Put back")
	_tag(c, DONE, button, hot if hovered() == "hang" else paint, black if hovered() == "hang" else bone, true)


## Keep the needle continuous. The last few drops have their own stretch
## of the scale. Its green strip is exactly the same interval as the tip.
func _gauge(c: Control, goal: float, tolerance: float, full: bool, good: bool) -> void:
	var start := Vector2(83, 188)
	var band := 8.0 * tolerance
	var x := 118.0 * _litres / goal
	if not full:
		if _litres < goal - band:
			x = 72.0 * _litres / (goal - band)
		else:
			x = 104.0 + 4.0 * (_litres - goal) / tolerance
	x = clampf(roundf(x), 0.0, 118.0)
	c.draw_rect(Rect2(start - Vector2.ONE, Vector2(120, 7)), Color("201b16"))
	c.draw_rect(Rect2(start, Vector2(x, 5)), RETRO_UI.C_AMBER if good else Color("ad3b23"))
	for tick in range(0, 118 if full else 72, 12):
		c.draw_rect(Rect2(start + Vector2(tick, 0), Vector2(1, 2)), Color("a28965"))
	if not full:
		c.draw_rect(Rect2(start + Vector2(100, 0), Vector2(9, 5)), Color("569559"))
		c.draw_rect(Rect2(start + Vector2(109, 0), Vector2(9, 5)), Color("ad3b23"))
		for tick in range(72, 100, 4):
			c.draw_rect(Rect2(start + Vector2(tick, 0), Vector2(1, 2)), Color("c9ac75"))
	c.draw_rect(Rect2(start + Vector2(x - 1, -2), Vector2(3, 9)), Color("201b16"))
	c.draw_rect(Rect2(start + Vector2(x, -2), Vector2(1, 9)), Color("fff3cd"))


func _settlement(c: Control) -> void:
	var bone := Color("ede3be")
	var ink_color := Color("201b16")
	var fine := int(_result.fine)
	var label := tr("Fine") if fine > 0 else tr("Service fee")
	_tag(c, Rect2(82, 171, 120, 15), label + "   " + LANG.money("$%d" % (fine if fine > 0 else _result.fee)), bone, ink_color)
	if fine == 0:
		_tag(c, Rect2(82, 186, 120, 15), tr("Tip") + "   " + LANG.money("$%d" % int(_result.tip)), bone, ink_color)
	var debit := int(_result.get("debit", fine))
	var amount := LANG.money("-$%d" % debit) if debit > 0 else LANG.money("$0")
	if fine == 0:
		amount = "+" + LANG.money("$%d" % int(_result.fee + _result.tip))
	_tag(c, Rect2(82, 201 if fine == 0 else 186, 120, 17), amount, Color("ad3b23") if fine > 0 else Color("316540"), bone, true)


## Six drums across the window; `value` in the last digit's units, `decimals` after the
## point (a painted dot). The last drum rolls smoothly in steps, the others turn over
## when the one to their right passes 9.
func _drums(c: Control, y: float, value: float, decimals: int) -> void:
	var f: Font = RETRO_UI.FONT_BIG
	var w := DRUMS.size.x / 6.0
	var v := maxf(0.0, value)
	# Each drum's digit; the last one turns all the time (in quarter steps), a drum only
	# turns over while the one to its right is going from 9 to 0.
	var whole := floori(v)
	var roll := floorf((v - whole) * 4.0) / 4.0
	for i in range(5, -1, -1):
		var digit := whole % 10
		whole = floori(whole * 0.1)
		var frac := roll
		if digit != 9:
			roll = 0.0
		var x := DRUMS.position.x + float(i) * w
		var cell := Rect2(x + 1, y, w - 2, DRUM_H)
		var decimal := i >= 6 - decimals
		c.draw_rect(cell, Color("f0dac3") if decimal else Color(0.93, 0.92, 0.86))
		var dy := frac * DRUM_H
		ink(c, f, Vector2(x + w * 0.5 - 3.0, y + DRUM_H - 3.0 - dy), str(digit), Color(0.1, 0.1, 0.12), Color(0, 0, 0, 0), 10)
		if frac > 0.0:
			ink(c, f, Vector2(x + w * 0.5 - 3.0, y + DRUM_H * 2.0 - 3.0 - dy), str((digit + 1) % 10), Color(0.1, 0.1, 0.12), Color(0, 0, 0, 0), 10)
		# Clip the roll to the drum: cover what spills over below.
		c.draw_rect(Rect2(x, y + DRUM_H, w, 7), Color(0.55, 0.56, 0.55))
		c.draw_rect(Rect2(x, y - 6, w, 6), Color(0.55, 0.56, 0.55))
		c.draw_rect(Rect2(cell.position.x, cell.position.y, cell.size.x, 2), Color(0, 0, 0, 0.25))
		if i == 5 - decimals:
			c.draw_rect(Rect2(x + w - 2, y + DRUM_H - 4, 3, 3), Color("832d1f"))
