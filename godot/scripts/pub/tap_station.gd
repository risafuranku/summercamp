extends "res://scripts/pub/pub_station.gd"

## The tap (DESIGN.md §7b "the pub"), worked on the bar in the room: the chrome tower seen
## from the side, its faucet's spout over the drip tray, the black handle on top of it,
## the clean mugs on the board at the left (the washer puts them there), the foam knife
## at the right. Things are sprites at the room's pixel (the pub's Grok sheets).
##   a mug   carry one off the board to under the spout, or a click on the board (no clean
##           mugs, nothing to pour into: the washer)
##   pour    take the handle and draw it towards you: beer, with a little head; push it
##           away: foam only. Let go and it springs back. The head settles back to beer
##           while you wait; over the rim it runs onto the tray.
##   knife   drawn across the top of the mug, or a click: it takes the top off the head
##   serve   carry the mug over the bar and let go, or click it: to the mat you picked, or to
##           whoever's order it matches best (pub_rules.judge_pour); the wrong pour they send
##           back: a mark in pencil on their mat, the money when they go.
##   the bill on the bar's right (scripts/pub/bill_spot.gd): the mat of whoever wants to
##           pay with their marks; a click on it (or on BILL on the rail) settles it.
## SERVE (Space, Enter) sends the mug over; the next step is lit (`next_hint`): a mug,
## the handle towards you to the line, SERVE; the washer when the board is bare, the
## cellar when the keg will not pour.
## The three pours: hladinka (beer to the line, a collar of foam to the rim), snyt (half
## and half), mliko (all foam, a finger of beer). The keg in the cellar decides how it
## comes: the gas low, slow and flat; high, all foam; the keg spent, it coughs; flat when
## it has been on the line too long.

const BUSINESS := preload("res://scripts/business/business_runtime.gd")
## On the bar (design px across the surface, pub_layout.SURFACES: 2.5 mm a px): the
## tower, the mug's place under its spout (the faucet reaches left of the column: the
## tower's picture, pub/tap_tower.png, 0.38 m tall: its spout 14 of its 64 px left of
## the middle, 35 px up; the handle's socket 6 px left, at the top), the board of clean
## mugs (two rows of three: more than that is in the count), the knife.
const TOWER_AT := Vector2(320, 180)
const TOWER_M := 0.38
const MUG_FOOT := Vector2(287, 188)
const HANDLE_AT := Vector2(305, 184)
const BOARD := Rect2(56, 146, 168, 92)
const BOARD_SPOTS := [Vector2(186, 168), Vector2(136, 168), Vector2(86, 168), Vector2(176, 214), Vector2(126, 214), Vector2(76, 214)]
const KNIFE_AT := Vector2(404, 206)
## The second tap (gear, camp/gear_tap2.png) right of the tower, once bought.
const TAP2_AT := Vector2(356, 182)
const TAP2_M := 0.3
## The spout's tip over the bar top, and the handle's pivot on the faucet (metres).
const SPOUT_UP := 0.208
const HANDLE_UP := 0.375
## The mug: its height on the bar, and the inside of its picture (shares): its body between
## the bottom and the rim.
const MUG_M := 0.18
const IN_BOTTOM := 0.94
const IN_RIM := 0.08
## The head's width of its picture, and how far left the glass is of the mug's middle (its
## handle is on the right).
const FOAM_WIDE := 0.8
const FOAM_X := -0.018
## The hands (station3d): where a mug off the board may be let go, the line past which one is
## over the bar to the guests and the strip that lights up for it, the top of the mug and how
## far along it the knife goes for a cut.
const UNDER_TAP := Rect2(217, 126, 140, 110)
const GUESTS_Y := 104.0
const GUESTS := Rect2(150, 18, 340, 70)
const OVER_MUG := Rect2(235, 130, 110, 90)
const CUT_PX := 26.0
const SLIDE_SEC := 0.62
const KNIFE_SEC := 0.3
## The knife in the hand: its handle over to the right, clear of the mug.
const KNIFE_TURN := PI + 1.1

var _tap2: Sprite3D
var _mug := false
var _beer := 0.0
var _foam := 0.0
var _spilled := 0.0
var _puddle := 0.0
var _lever := 0.0
var _grab_y := -1.0
# Holding still follows the chosen recipe, but the player judges the rim.
# A deliberate lever movement always takes direct control.
var _guided := false
var _hold_time := 0.0
var _lip_time := 0.0
var _slide := -1.0
var _knife_t := -1.0
## In the hand: "" nothing, "new" a clean mug off the board, "full" the mug from the tap.
var _carry := ""
var _hand_mug: Sprite3D
## Where the mug under the tap stands now: it goes with the hand, and back when let go.
var _foot := MUG_FOOT
var _cut_x := -9999.0
var _cough := 0.0
## The next splash over the rim, and the drops the spout still lets go.
var _over_t := 0.0
var _drips := 0
var _drip_t := 0.0
var _rng := RandomNumberGenerator.new()
var _pour_loop: AudioStreamPlayer

var _mug_spr: Sprite3D
var _beer_spr: Sprite3D
var _foam_spr: Sprite3D
var _stream: Sprite3D
var _puddle_spr: Sprite3D
var _knife: Sprite3D
## The knife as the fist has it: the blade up, over the rim.
var _knife_up: Sprite3D
var _board_mugs: Array = []
var _handle: Sprite3D
var _handle_pivot: Node3D
var _level_meter: Sprite3D
## The bill on the bar's right (bill_spot.gd).
var _bill: Node3D


func _build() -> void:
	super._build()
	_rng.randomize()
	_build_tower()
	for i in BOARD_SPOTS.size():
		_board_mugs.append(psprite("mug_clean", MUG_M))
	_puddle_spr = psprite("puddle", 0.22, true)
	_puddle_spr.visible = false
	put(_puddle_spr, MUG_FOOT, 0.005)
	_mug_spr = psprite("mug_clean", MUG_M)
	_beer_spr = psprite("mug_beer", MUG_M)
	_beer_spr.region_enabled = true
	_foam_spr = psprite("foam", 0.12)
	_stream = psprite("stream_beer", 0.3)
	_stream.region_enabled = true
	_hand_mug = psprite("mug_clean", MUG_M)
	_hand_mug.visible = false
	_knife = psprite("knife", 0.16, true)
	put(_knife, KNIFE_AT, 0.006)
	_knife_up = psprite("knife", 0.16)
	_knife_up.rotation.z = KNIFE_TURN
	_knife_up.visible = false
	_level_meter = meter(7, 22)
	_level_meter.pixel_size *= 0.62
	_level_meter.position = local_at(MUG_FOOT + Vector2(-40, 0), 0.008)
	_pour_loop = AudioStreamPlayer.new()
	var path := "res://assets/sfx/pub/tap_pour.mp3"
	if ResourceLoader.exists(path):
		var st = (load(path) as AudioStream).duplicate()
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = true
		_pour_loop.stream = st
	_pour_loop.volume_db = -60.0
	add_child(_pour_loop)
	_bill = load("res://scripts/pub/bill_spot.gd").new()
	_bill.name = "Bill"
	add_child(_bill)
	_bill.call("setup", self)


## The tower (a sprite standing on the bar, its foot at TOWER_AT), the drip tray under the
## spout, the handle on its pivot on top of the faucet: it tips left as it is drawn
## towards you (beer), right as it is pushed away (foam).
func _build_tower() -> void:
	put(psprite("tap_tower", TOWER_M), TOWER_AT, 0.0)
	_tap2 = sprite("res://assets/textury/camp/gear_tap2.png", TAP2_M, false)
	if _tap2.texture != null:
		_tap2.offset = Vector2(0, float(_tap2.texture.get_height()) * 0.5)
	put(_tap2, TAP2_AT, 0.0)
	_tap2.visible = false
	put(psprite("drip_tray", 0.22, true), MUG_FOOT, 0.003)
	_handle_pivot = Node3D.new()
	_handle_pivot.position = local_at(HANDLE_AT, HANDLE_UP)
	add_child(_handle_pivot)
	_handle = psprite("tap_handle", 0.15)
	remove_child(_handle)
	_handle_pivot.add_child(_handle)
	_handle.position = Vector3.ZERO


# ── what the state looks like ────────────────────────────────────────────────

## The bill being worked here: the picked one if it is a bill, else the oldest.
func serves_kind() -> String:
	return "tap"


func serve_ready() -> bool:
	return _mug and _held != "handle" and _slide < 0.0 and _beer + _foam >= 0.88 and absf(_lever) <= 0.5 and not orders_here("tap").is_empty()


func serve_now() -> void:
	_serve()


## A beer's checklist: a clean mug, the pour they want (beer to the line, half and half,
## all foam), up to the rim, nothing over it.
func checklist(t: Dictionary) -> Array:
	if str(t.get("kind", "")) == "bill" or PUB.kind(str(t.get("drink", ""))) != "tap":
		return super.checklist(t)
	var drink := str(t["drink"])
	var want := float(PUB.DRINKS[drink]["beer"])
	var top := _beer + _foam
	var pour_word: String = {"hladinka": "BEER TO THE LINE", "snyt": "HALF BEER, HALF FOAM", "mliko": "ALL FOAM"}.get(drink, "BEER")
	var near := absf(_beer - want) <= 0.065
	var pour_pic: String = {"snyt": "mark_foam", "mliko": "mark_foam"}.get(drink, "tk_line")
	return [
		{"text": "A CLEAN MUG", "state": "done" if _mug else "todo", "icon": pic(MARKS + "mark_mug.png")},
		{"text": pour_word, "state": ("done" if near else ("bad" if _beer > want + 0.065 else "todo")) if _mug and top > 0.05 else "todo", "icon": pic(MARKS + pour_pic + ".png")},
		{"text": "UP TO THE RIM", "state": "done" if _mug and top >= 0.92 else "todo", "icon": pic(MARKS + "mark_tap.png")},
		{"text": "NOTHING SPILT", "state": "bad" if _spilled > 0.05 else ("done" if _mug and top >= 0.92 else "todo"), "icon": pic(MARKS + "tk_spill.png"), "neg": true},
	]


## What is best to do at the tap now: settle a bill (a click on its mat), a mug for the
## beer ordered, the handle towards you to the line (away for an all-foam mliko), SERVE;
## the washer when no clean mug is left, the cellar when the keg will not pour, the
## bottles when only shots and kofolas wait.
func next_hint() -> Dictionary:
	if taproom == null or building_key == "":
		return {}
	var orders := orders_here("tap")
	if not orders.is_empty():
		var trouble: String = taproom.tap_trouble(building_key)
		if trouble != "" and trouble != "flat":
			return {"tab": "keg"}
		if not _mug:
			if int(taproom.mugs(building_key)["clean"]) <= 0:
				return {"tab": "wash"}
			return {"rect": BOARD, "gesture": "drag", "tap": true, "to": MUG_FOOT, "verb": "Take a mug"}
		if _guided and _held == "handle" and _beer + _foam >= 0.94:
			return {"node": _handle, "gesture": "release", "verb": "Let go!"}
		if _beer + _foam < 0.92 or (_held == "handle" and _guided):
			return {"node": _handle, "gesture": "hold", "verb": "Pour to the rim"}
		return {"ui": "serve"}
	if not current_bill().is_empty():
		return {"rect": _bill.MAT, "gesture": "click"}
	if not orders_here("bar").is_empty():
		return {"tab": "back"}
	if int(taproom.mugs(building_key)["clean"]) <= 1 and int(taproom.mugs(building_key)["dirty"]) > 0:
		return {"tab": "wash"}
	return {}


func current_bill() -> Dictionary:
	var all := bills()
	for b in all:
		if str(b["id"]) == picked:
			return b
	return all[0] if not all.is_empty() else {}


func _show() -> void:
	if taproom == null or building_key == "":
		return
	_bill.call("pick", current_bill())
	_bill.call("show_state")
	_tap2.visible = BUSINESS.has_gear(building_key, "tap2")
	var clean := int(taproom.mugs(building_key)["clean"]) - (1 if _mug or _carry == "new" else 0)
	for i in _board_mugs.size():
		var s: Sprite3D = _board_mugs[i]
		s.visible = i < clean
		put(s, BOARD_SPOTS[i], 0.0)
	_puddle_spr.visible = _puddle > 0.05
	_mug_spr.visible = _mug
	_beer_spr.visible = _mug and _beer > 0.01
	_foam_spr.visible = _mug and _foam > 0.01
	# The bar's stations stand side by side: a column only at the one you are at.
	_level_meter.visible = _mug and is_open() and _carry != "full" and _slide < 0.0
	var foot := _foot
	var up := 0.004
	if _slide >= 0.0:
		# Along the bar to the guest, slower and slower, and up in their hand at its end.
		var ks := clampf(_slide / SLIDE_SEC, 0.0, 1.0)
		foot = foot.lerp(Vector2(clampf(foot.x, 190.0, 268.0), 26.0), 1.0 - pow(1.0 - minf(1.0, ks / 0.72), 3.0))
		up += pow(maxf(0.0, ks - 0.72) / 0.28, 2.0) * 0.16
	if _mug:
		if _carry == "full":
			hold(_mug_spr, 0.05, 1.8)
		else:
			put(_mug_spr, foot, up)
		var tex := _beer_spr.texture
		if tex != null:
			var H := float(tex.get_height())
			var W := float(tex.get_width())
			var inside := IN_BOTTOM - IN_RIM
			var h := maxf(1.0, floorf(H * ((1.0 - IN_BOTTOM) + inside * clampf(_beer, 0.0, 1.0))))
			_beer_spr.region_rect = Rect2(0, H - h, W, h)
			_beer_spr.offset = Vector2(0, h * 0.5)
			# Over the empty mug's picture, a hair nearer the eye (no flicker between them).
			GRIP.along(_beer_spr, _mug_spr, Vector3(0, 0, 0.003))
			_beer_spr.scale = _mug_spr.scale
			# The head on the beer, as thick as the foam is.
			var level_m := MUG_M * ((1.0 - IN_BOTTOM) + inside * clampf(_beer, 0.0, 1.0))
			var foam_m := MUG_M * inside * clampf(_foam, 0.0, 1.0 - _beer)
			_foam_spr.scale = Vector3(FOAM_WIDE, maxf(0.15, foam_m / 0.05), 1.0)
			GRIP.along(_foam_spr, _mug_spr, Vector3(0, 0, 0.005) + Vector3(FOAM_X, level_m * _mug_spr.scale.y, 0).rotated(Vector3(0, 0, 1), _mug_spr.rotation.z))
		_pour_meter(_level_meter, _beer, _foam, _want_now())
	# The stream from the spout down into the mug while it runs.
	var running: bool = _mug and absf(_lever) > 0.5 and _slide < 0.0 and taproom.tap_trouble(building_key) == ""
	_stream.visible = running
	if running:
		pretex(_stream, "stream_beer" if _lever > 0.0 else "stream_foam", 0.3)
		var top := SPOUT_UP
		var level := MUG_M * ((1.0 - IN_BOTTOM) + (IN_BOTTOM - IN_RIM) * clampf(_beer + _foam, 0.0, 1.0))
		var len := maxf(0.02, top - level)
		var tex2 := _stream.texture
		if tex2 != null:
			var px := maxf(1.0, floorf(len / _stream.pixel_size))
			var high := float(tex2.get_height())
			px = minf(px, high)
			# It runs: the picture goes down the stream.
			_stream.region_rect = Rect2(0, high - px - fposmod(_t * 60.0, maxf(1.0, high - px + 1.0)), tex2.get_width(), px)
			_stream.offset = Vector2(0, px * 0.5)
			_stream.position = local_at(MUG_FOOT, 0.004) + Vector3(0, level, 0.002)
	# The handle drawn towards you or pushed away, a hair to the side.
	_handle_pivot.rotation = Vector3(_lever * 0.62, 0.0, _lever * 0.16)
	var in_hand := _held == "knife" and _went >= CLICK_PX
	_knife.visible = not in_hand and _knife_t < 0.0
	_knife_up.visible = not _knife.visible
	put(_knife, KNIFE_AT, 0.006)
	if in_hand:
		hold(_knife_up, 0.19, 0.8)
	elif _knife_t >= 0.0:
		put(_knife_up, MUG_FOOT + Vector2(-34 + _knife_t / KNIFE_SEC * 70.0, -4), MUG_M + 0.01)


# ── what can be used ─────────────────────────────────────────────────────────

func _spots() -> Array:
	var out: Array = []
	if taproom == null:
		return out
	var clean := int(taproom.mugs(building_key)["clean"])
	if not _mug and _slide < 0.0 and clean > 0:
		out.append({"id": "board", "rect": BOARD, "on": _board_mugs, "verb": "A clean mug under the tap (%d)" % clean})
	out.append({"id": "handle", "node": _handle, "verb": _handle_verb()})
	if _mug and _slide < 0.0 and _beer + _foam > 0.02:
		out.append({"id": "mug", "node": _mug_spr, "verb": _mug_verb()})
	if _mug and _foam > 0.04 and _slide < 0.0:
		out.append({"id": "knife", "node": _knife, "verb": "Cut the top off the head"})
	out.append_array(_bill.call("spots"))
	return out


## The tap's handle in the fist, the bare glove for the mugs, the money for the bill.
func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	if _held == "handle":
		return "tap"
	if id.begins_with("bill:"):
		return "coin" if bool(_bill.get("taken")) else "open"
	return "open"


## The fist on the handle goes where the handle goes.
func hand_anchor() -> Vector3:
	if _held == "knife" and _went >= CLICK_PX:
		return _knife_up.position + Vector3(0, 0.15, 0.01).rotated(Vector3(0, 0, 1), _knife_up.rotation.z)
	if _held != "handle":
		return super.hand_anchor()
	return _handle_pivot.position + _handle_pivot.basis * Vector3(0, 0.1, 0.01)


func _handle_verb() -> String:
	match taproom.tap_trouble(building_key):
		"dry":
			return "The tap: no beer in the cellar"
		"empty":
			return "The tap: the keg is spent"
		"off":
			return "The tap: the head is off the keg"
		"flat":
			return "The tap: the keg has gone flat"
	if _lever > 0.5:
		return "Drawing beer"
	if _lever < -0.5:
		return "Pushed: foam"
	return "Draw a beer: towards you for beer, away for foam"


func _mug_verb() -> String:
	var orders := orders_here("tap")
	if orders.is_empty():
		return "Nobody asked for this one"
	return "Over the bar to %s (%s)" % [ORDERS_first(str(orders[0]["name"])), PUB.label(str(orders[0]["drink"]))]


func _press(id: String) -> void:
	if bool(_bill.call("press", id)):
		return
	match id:
		"board":
			_carry = "new"
			hold(_hand_mug)
			_hand_mug.visible = true
			sfx("glass_down", -18.0, 1.3)
			mark_target(UNDER_TAP)
		"handle":
			# The handle always goes with the hand (no mug under it: nothing comes out). It
			# is pulled by how far the pointer moves on the screen: the handle stands high on
			# the tower, where the pointer's ray may not even meet the bar's top.
			_grab_y = _vp_mouse.y
			_put_mug()
			_guided = _mug and not orders_here("tap").is_empty()
			_hold_time = 0.0
			_lip_time = 0.0
		"mug":
			_carry = "full"
			mark_target(GUESTS)
		"knife":
			_cut_x = -9999.0


func _cut_head(way := 1.0) -> void:
	burst("foam", MUG_FOOT + Vector2(way * 14.0, 0), MUG_M * 0.97, Vector3(way * 0.55, 0.15, 0.1), 1.3 if _foam > 0.04 else 0.3)
	_foam = maxf(0.0, _foam - 0.12)
	sfx("scrape", -14.0, 1.4)


func _drag(at: Vector2) -> void:
	if _held == "knife" and _mug and _foam > 0.0 and OVER_MUG.has_point(at):
		if _cut_x < -9000.0:
			_cut_x = at.x
		elif absf(at.x - _cut_x) >= CUT_PX:
			var way := signf(at.x - _cut_x)
			_cut_x = at.x
			_cut_head(way)
	if _held != "handle" or _grab_y < 0.0 or _vp_mouse.y < 0.0:
		return
	# Towards you (down the screen) draws the beer, away pushes the foam: a tenth of the
	# picture's height is the whole way.
	var was := _lever
	var full := 36.0
	if camera != null and is_instance_valid(camera):
		full = maxf(12.0, float(camera.get_viewport().size.y) * 0.1)
	var travel := (_vp_mouse.y - _grab_y) / full
	if _guided and absf(travel) < 0.32:
		return
	_guided = false
	_lever = clampf(travel, -1.0, 1.0)
	if absf(_lever) > 0.5 and absf(was) <= 0.5:
		_start(_lever > 0.0)
	elif absf(_lever) <= 0.5 and absf(was) > 0.5:
		sfx("tap_close", -8.0)


func _release(id: String) -> void:
	if id == "handle":
		if absf(_lever) > 0.5:
			sfx("tap_close", -6.0)
			_drips = 3
			_drip_t = 0.1
		_grab_y = -1.0
		if _guided:
			_lever = 0.0
			_guided = false
	if id == "knife" and was_click():
		_cut_head()
		_knife_t = 0.0
	var had := _carry
	_carry = ""
	_hand_mug.visible = false
	mark_target(Rect2())
	if had == "new":
		if was_click() or UNDER_TAP.grow(24.0).has_point(held_px()):
			_put_mug()
	elif had == "full":
		if was_click() or _mouse_free.y < GUESTS_Y:
			_serve()
		else:
			sfx("glass_down", -16.0)
			hop(_mug_spr)
			_foot = MUG_FOOT


func _put_mug() -> bool:
	if _mug:
		return true
	if int(taproom.mugs(building_key)["clean"]) <= 0:
		var dirty := int(taproom.mugs(building_key)["dirty"])
		say("", "No clean mugs on the board. %d in the washer." % dirty if dirty > 0 else "No mugs at all.")
		sfx("tick", -14.0, 0.7)
		return false
	_mug = true
	_foot = MUG_FOOT
	_beer = 0.0
	_foam = 0.0
	_spilled = 0.0
	sfx("glass_down", -10.0, randf_range(0.95, 1.05))
	hop(_mug_spr)
	_drips = 0
	return true


func _start(pull: bool) -> void:
	var trouble: String = taproom.tap_trouble(building_key)
	if trouble != "" and trouble != "flat":
		sfx("tap_open", -6.0, 0.8)
		_cough = 0.5
		say("", {"dry": "The tap coughs air.", "empty": "The tap spits foam and air.", "off": "Nothing comes."}.get(trouble, ""))
		return
	sfx("tap_open", -6.0)
	_pour_loop.pitch_scale = 1.0 if pull else 1.3
	if not _pour_loop.playing:
		_pour_loop.play()


# ── time ─────────────────────────────────────────────────────────────────────

func _tick(delta: float) -> void:
	if _hand_mug.visible:
		hold(_hand_mug)
	# The mug goes with the hand along the bar; let go short of the guests, back under the tap.
	if _carry == "full":
		var under := design_of(_mug_spr.position)
		_foot = Vector2(clampf(under.x, 30.0, 610.0), clampf(under.y, 24.0, 300.0))
	elif _carry != "full" and _slide < 0.0:
		_foot = _foot.lerp(MUG_FOOT, 1.0 - exp(-18.0 * delta))
	if _held != "handle":
		# Let go: it springs back up, in steps.
		_lever = move_toward(_lever, 0.0, delta * 8.0)
	elif _guided:
		_hold_time += delta
		if _hold_time >= 0.12:
			var dir := guided_lever(_beer, _foam, _want_now(), _lip_time)
			if _lever != dir and dir != 0.0:
				_start(dir > 0.0)
			_lever = dir
			if _beer + _foam >= 0.94 or _lip_time > 0.0:
				_lip_time += delta
	var pouring := absf(_lever) > 0.5 and _mug and _slide < 0.0
	var trouble: String = taproom.tap_trouble(building_key)
	if trouble != "" and trouble != "flat":
		pouring = false
	_pour_loop.volume_db = move_toward(_pour_loop.volume_db, (-7.0 if _lever > 0.0 else -13.0) if pouring else -60.0, delta * 120.0)
	if _pour_loop.volume_db <= -59.0 and _pour_loop.playing:
		_pour_loop.stop()
	if pouring:
		# The note climbs as the mug fills.
		_pour_loop.pitch_scale = (1.0 if _lever > 0.0 else 1.3) * (0.92 + 0.3 * clampf(_beer + _foam, 0.0, 1.0))
	elif _drips > 0:
		_drip_t -= delta
		if _drip_t <= 0.0:
			_drips -= 1
			_drip_t = 0.22 + 0.2 * float(3 - _drips)
			burst("beer", MUG_FOOT, SPOUT_UP, Vector3(0, -0.5, 0), 0.25)
	if _cough > 0.0:
		var was := _cough
		_cough = maxf(0.0, _cough - delta)
		if floorf(was * 8.0) != floorf(_cough * 8.0):
			burst("foam", MUG_FOOT, SPOUT_UP, Vector3(0, -0.5, 0.2), 0.8)
	_puddle = maxf(0.0, _puddle - delta * 0.004)
	if _knife_t >= 0.0:
		_knife_t += delta
		if _knife_t > KNIFE_SEC:
			_knife_t = -1.0
	if _slide >= 0.0:
		_slide += delta
		if _slide > SLIDE_SEC:
			_slide = -1.0
			_mug = false
			_beer = 0.0
			_foam = 0.0
			_spilled = 0.0
	elif _mug:
		_pour(delta, pouring, trouble == "flat")


## Leave a little room for the beer in the head. Give the player a beat
## to let go, then keep pouring normally (including spills and the score).
static func guided_lever(beer: float, foam: float, want: float, at_rim: float) -> float:
	if (beer + foam >= 0.94 or at_rim > 0.0) and at_rim < 0.32:
		return 0.0
	var head := maxf(0.0, 0.96 - want - foam)
	return 1.0 if beer < want - head * 0.07 else -1.0


func _pour(delta: float, pouring: bool, flat: bool) -> void:
	var gas: Dictionary = PUB.gas_pour(float(taproom.keg(building_key)["gas"]))
	# The second tap (gear): the line is wider, the beer comes faster.
	if BUSINESS.has_gear(building_key, "tap2"):
		delta *= 1.6
	if pouring and _lever > 0.0:
		_beer += PUB.POUR_RATE * float(gas["rate"]) * delta
		# A flat keg gives no head at all.
		_foam += PUB.PULL_FOAM * float(gas["foam"]) * delta * (0.1 if flat else 1.0)
	elif pouring:
		_beer += PUB.PUSH_BEER * delta
		_foam += PUB.PUSH_FOAM * delta * (0.25 if flat else 1.0)
	if _foam > 0.0:
		var s := minf(_foam, PUB.SETTLE * delta * (3.0 if flat else 1.0))
		_foam -= s
		_beer += s / 3.0
	var over := _beer + _foam - 1.0
	if over > 0.0:
		# Over the rim: the foam goes first, then the beer.
		var off_foam := minf(over, _foam)
		_foam -= off_foam
		_beer -= over - off_foam
		_spilled += over
		_puddle = minf(1.0, _puddle + over * 2.5)
		_over_t -= delta
		if _over_t <= 0.0:
			_over_t = 0.11
			burst("foam" if off_foam > over * 0.5 else "beer", MUG_FOOT + Vector2(_rng.randf_range(-20.0, 20.0), 6.0), MUG_M * 0.95, Vector3(0, -0.25, 0.12), 0.7)


## The mug's gauge beside it (the user 4. 11.: "when someone wants a snyt, show how the
## glass fills: a helper bar, up to where the beer, from where the foam"): the beer of the
## pour they asked for dim gold from the bottom, its head above it to the rim dim white, a
## notch at the line between; over them what is in the mug, the beer gold, the head white,
## red at the top when it runs over.
const GAUGE_BEER := Color(0.96, 0.68, 0.16)
const GAUGE_FOAM := Color(0.97, 0.94, 0.84)
const GAUGE_BEER_DIM := Color(0.32, 0.21, 0.06)
const GAUGE_FOAM_DIM := Color(0.27, 0.26, 0.23)
const GAUGE_NOTCH := Color(1.0, 0.96, 0.78)


func _pour_meter(s: Sprite3D, beer: float, foam: float, want: float) -> void:
	if s == null:
		return
	var img: Image = s.get_meta("meter_img")
	var w := img.get_width()
	var h := img.get_height()
	var n := h - 2
	var over := beer + foam > 1.0 or _spilled > 0.05
	var full := beer + foam >= 0.94
	var sig := "%d|%d|%d|%s|%s" % [int(beer * n), int((beer + foam) * n), int(want * n), str(over), str(full)]
	if sig == str(s.get_meta("meter_sig")):
		return
	s.set_meta("meter_sig", sig)
	img.fill(Color(0.03, 0.025, 0.02, 1.0))
	for i in n:
		var mid := (float(i) + 0.5) / float(n)
		var c := GAUGE_BEER_DIM if mid <= want else GAUGE_FOAM_DIM
		if mid <= beer:
			c = GAUGE_BEER
		elif mid <= beer + foam:
			c = GAUGE_FOAM
		img.fill_rect(Rect2i(1, h - 2 - i, w - 2, 1), c)
	# The notch: where the beer ends and its head begins, across the column's edges too.
	img.fill_rect(Rect2i(0, h - 2 - int(round(want * float(n))), w, 1), GAUGE_NOTCH)
	if over or full:
		img.fill_rect(Rect2i(0, 0, w, 2), RETRO_UI.C_RED if over else RETRO_UI.C_GREEN)
	(s.texture as ImageTexture).update(img)


## The pour the mug is for: the picked order's, else the oldest beer ordered (a hladinka's
## when nobody has asked).
func _want_now() -> float:
	var orders := orders_here("tap")
	var drink := str(orders[0]["drink"]) if not orders.is_empty() else "hladinka"
	return float((PUB.DRINKS.get(drink, {}) as Dictionary).get("beer", PUB.LINE))


## Over the bar with it: the mat it goes to, judged; sent back if it is not what they
## asked for.
func _serve() -> void:
	var orders := orders_here("tap")
	if orders.is_empty():
		say("", "Nobody asked for that one. You drink it yourself.")
		_slide = 0.0
		return
	var best: Dictionary = orders[0]
	var best_v: Dictionary = PUB.judge_pour(str(best["drink"]), _beer, _foam, _spilled, int(best["age"]))
	if str(best["id"]) != picked:
		for t in orders:
			var v := PUB.judge_pour(str(t["drink"]), _beer, _foam, _spilled, int(t["age"]))
			if bool(v["ok"]) and (not bool(best_v["ok"]) or float(v["accuracy"]) > float(best_v["accuracy"]) + 0.001):
				best = t
				best_v = v
	var who := ORDERS_first(str(best["name"]))
	if not bool(best_v["ok"]):
		say(who, ["Is that a %s? Pour it again.", "That's no %s. Again."][_rng.randi() % 2] % PUB.label(str(best["drink"])).to_lower())
		sfx("glass_down", -12.0, 0.8)
		_slide = 0.0
		return
	if taproom.tap_trouble(building_key) == "flat":
		best_v["accuracy"] = float(best_v["accuracy"]) * 0.6
	var verdict: Dictionary = taproom.serve(building_key, best, best_v)
	if not bool(verdict.get("ok", false)):
		say("", "The keg ran dry under the glass.")
		return
	picked = ""
	_slide = 0.0
	sfx("glass_down", -8.0)
	sfx("pencil", -12.0)
	# A mark on their mat (the pencil in your hand a moment), the money when they go.
	if _hands_ui != null and is_instance_valid(_hands_ui):
		_hands_ui.call("flash", "pencil", 4)
	score_card(verdict, PUB.label(str(best["drink"])), _with_patience(best))
	if int(verdict["stars"]) >= 3:
		say(who, ["Now that's a beer.", "Like my grandad poured.", "Na zdravi!", "Ahh. Perfect.", "You've done this before."][_rng.randi() % 5])
	elif float(verdict["accuracy"]) >= 0.6:
		say(who, ["It'll do.", "Cheers.", "Bit off. Fine."][_rng.randi() % 3] + ("" if _spilled < 0.05 else " And mind the bar."))
	else:
		say(who, "Hm. Thanks.")


func bar_buttons() -> Array:
	if not (_bill.get("given") as Array).is_empty():
		return [{"id": "clear", "label": "CLEAR"}]
	return []


func bar_button(id: String) -> void:
	if id == "clear":
		_bill.call("clear")
		sfx("res://assets/sfx/jednota/coin.mp3", -12.0, 0.8)


## Only the hand working the tap measures the pour. Other wardens see the
## lever, levels, spills and the mug on its way to the guest.
func _coop_vars() -> Array:
	return ["_mug", "_foot", "_beer", "_foam", "_lever", "_spilled", "_puddle", "_slide", "_carry", "_knife_t"]


func _coop_sprites() -> Array:
	var out := ["_hand_mug"]
	if _carry == "full":
		out.append_array(["_mug_spr", "_beer_spr", "_foam_spr"])
	if _held == "knife":
		out.append_array(["_knife", "_knife_up"])
	return out


func _opened() -> void:
	_lever = 0.0


func _closing() -> void:
	_guided = false
	_lever = 0.0
	_grab_y = -1.0
	_carry = ""
	if _hand_mug != null:
		_hand_mug.visible = false
	_foot = MUG_FOOT
	_pour_loop.stop()
	# A mug on its way over the bar is gone when you turn away (time stops here).
	if _slide >= 0.0:
		_slide = -1.0
		_mug = false
		_beer = 0.0
		_foam = 0.0
		_spilled = 0.0


# ── debug (tools/pub_check.gd, tools/pub_shots.gd) ───────────────────────────

## A pour as a player would: `beer` and `foam` shares, then served.
func debug_pour(beer: float, foam: float) -> void:
	_put_mug()
	_beer = beer
	_foam = foam


## The pour the first beer ordered wants (its beer to the line, the head to the rim).
func debug_pour_right() -> void:
	var orders := orders_here("tap")
	var want := 0.78 if orders.is_empty() else float(PUB.DRINKS[str(orders[0]["drink"])]["beer"])
	debug_pour(want, 0.96 - want)


func debug_click(id: String) -> void:
	down_begin()
	_press(id)
	_release(id)
