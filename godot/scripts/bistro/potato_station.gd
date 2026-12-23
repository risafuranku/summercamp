extends "res://scripts/bistro/bistro_station.gd"

## The potato corner of the cellar (DESIGN.md §7b): the wall there is a Build texture
## (st_potatoes: the sack, the old enamel peeler drum on its stand, the chip cutter on
## its table, the bucket), the potatoes and the chips sprites in front of it in the room.
##   peel     the sack: four potatoes into the drum (off the books' shelf as each is cut);
##            the switch: it rumbles. Stop it when they are peeled (the column in the
##            green): too soon and they keep their skins (run it again), too long and one
##            is worn down to a marble (gone).
##   cut      a peeled potato into the cutter; pull the lever down (drag it down, or a
##            click): chips into the bucket. The bucket is the stove's (kitchen.gd prep
##            "chips_raw").

const SACK := Rect2(10, 200, 85, 125)
const DRUM := Rect2(105, 60, 150, 110)
const DRUM_C := Vector2(172, 100)
const SWITCH := Rect2(208, 120, 40, 40)
const CHUTE_AT := Vector2(258, 176)
const CUTTER := Rect2(380, 60, 190, 120)
const LEVER := Rect2(396, 18, 150, 124)
const GRID_AT := Vector2(470, 150)
const BUCKET := Rect2(262, 240, 82, 92)
## The moving parts of the picture (tools/artgen/bistro_parts.py): the drum's middle, the
## cutter's lever by its pivot, its knob off it, how far round it comes down.
const DRUM_AT := Vector2(172, 104)
const DRUM_TOP := 66.0
const PIVOT := Vector2(485, 81)
const KNOB := Vector2(-76, -53)
const LEVER_TURN := deg_to_rad(62.0)

var _drum := 0
var _run := -1.0
var _peel_t := 0.0
var _peeled := 0
var _in_cutter := false
var _lever := 0.0
var _pulling := false
var _drum_snd: AudioStreamPlayer
var _drum_spr: Array = []
var _chute_spr: Array = []
var _cut_spr: Sprite3D
var _heap: Array = []
var _peel_meter: Sprite3D
var _drum_front: Sprite3D
var _lever_spr: Sprite3D
var _show_t := 0.0
var _peel_bits := 0.0
## The machine's shake, run up and down with the drum.
var _shake := 0.0


func _build() -> void:
	super._build()
	for i in RULES.PEEL_BATCH:
		_drum_spr.append(bsprite("potato_raw", true, 1.4))
	_drum_front = bsprite("peeler_drum")
	put(_drum_front, DRUM_AT, 0.014)
	backdrop("cutter_wall", PIVOT, 0.004)
	_lever_spr = bsprite("cutter_lever")
	put(_lever_spr, PIVOT, 0.012)
	for i in 8:
		var pe := bsprite("potato_peeled", true, 1.4)
		rest_at(pe, CHUTE_AT + Vector2(-24 + (i % 4) * 16, -4 + (i / 4) * 10), 0.06)
		_chute_spr.append(pe)
	_cut_spr = bsprite("potato_peeled", true, 1.6)
	for i in 6:
		var h := bsprite("chips_heap", true, 1.4)
		rest_at(h, BUCKET.get_center() + Vector2(-16 + (i % 3) * 16, -30 - (i / 3) * 8), 0.05)
		_heap.append(h)
	_peel_meter = meter(5, 20)
	_peel_meter.position = local_at(Vector2(DRUM.end.x + 4, DRUM.end.y - 10), 0.08)
	_drum_snd = AudioStreamPlayer.new()
	var path := "res://assets/sfx/bistro/peeler.mp3"
	if ResourceLoader.exists(path):
		var st = (load(path) as AudioStream).duplicate()
		if st is AudioStreamMP3:
			st.loop = true
		_drum_snd.stream = st
	_drum_snd.volume_db = -8.0
	add_child(_drum_snd)


func _show() -> void:
	if kitchen == null or building_key == "":
		return
	var dt := clampf(_t - _show_t, 0.0, 0.1)
	_show_t = _t
	var runs := _run >= 0.0
	_shake = move_toward(_shake, 1.0 if runs else 0.0, dt * (5.0 if runs else 2.5))
	put(_drum_front, DRUM_AT + Vector2(sin(_t * 61.0), cos(_t * 47.0)) * 1.6 * _shake, 0.014)
	# The potatoes are in the drum: over its rim you see the ones on top, thrown about as it
	# runs, the skins flying.
	for i in _drum_spr.size():
		var spr: Sprite3D = _drum_spr[i]
		spr.visible = i < _drum
		if spr.visible:
			bretex(spr, "potato_peeled" if RULES.peel_state(_peel_t) >= 1 else "potato_raw", 1.4)
			var up := absf(sin(_t * (6.1 + i * 0.9) + i * 1.9)) * 24.0 * _shake
			put(spr, Vector2(DRUM_AT.x - 34.0 + i * 68.0 / maxf(1.0, _drum_spr.size() - 1.0), DRUM_TOP + 1.0 - up), 0.008)
			spr.rotation.z = i * 1.3 + _shake * sin(_t * (4.0 + i * 0.7)) * 1.4
	if runs and _drum > 0 and _t > _peel_bits:
		_peel_bits = _t + randf_range(0.1, 0.22)
		_bits.burst("peel" if RULES.peel_state(_peel_t) == 0 else "splash", local_at(Vector2(DRUM_AT.x + randf_range(-34, 34), DRUM_TOP), 0.01), Vector3(0, 0.3, 0), 0.4)
	_peel_meter.visible = _drum > 0
	if _drum > 0:
		var ps := RULES.peel_state(_peel_t)
		set_meter(_peel_meter, _peel_t / 9.0, Vector2(RULES.PEEL_DONE / 9.0, RULES.PEEL_OVER / 9.0), [RETRO_UI.C_BONE, RETRO_UI.C_GREEN, RETRO_UI.C_RED][ps], ps == 2)
	show_row("chute", _chute_spr, mini(_peeled, _chute_spr.size()))
	_lever_spr.rotation.z = _lever * LEVER_TURN
	_cut_spr.visible = _in_cutter
	if _in_cutter:
		# The press comes down on it over the last half of the pull.
		var squash := smoothstep(0.45, 1.0, _lever)
		_cut_spr.scale = Vector3(1.0 + squash * 0.3, 1.0 - squash * 0.6, 1.0)
		put(_cut_spr, GRID_AT + Vector2(0, -8.0 + squash * 10.0), 0.05)
	var chips := kitchen.prep(building_key, "chips_raw")
	show_row("heap", _heap, mini(chips, _heap.size()))


func _spots() -> Array:
	var out: Array = []
	if kitchen == null:
		return out
	var stock: int = maxi(0, BUSINESS.stock_of(building_key, "potatoes"))
	if _drum == 0 and _run < 0.0 and stock > 0:
		out.append({"id": "sack", "rect": SACK, "verb": "Tip potatoes into the peeler (%d in the sack)" % stock, "carry": {"tex": TEX + "potato_raw.png", "m": dm("potato_raw"), "to": DRUM}})
	if _drum > 0:
		out.append({"id": "switch", "rect": SWITCH, "verb": "Stop the peeler" if _run >= 0.0 else "Start the peeler"})
	if _peeled > 0 and not _in_cutter:
		out.append({"id": "peeled", "rect": Rect2(CHUTE_AT - Vector2(40, 22), Vector2(80, 40)), "verb": "A peeled potato into the cutter (%d)" % _peeled, "carry": {"tex": TEX + "potato_peeled.png", "m": dm("potato_peeled"), "to": CUTTER}})
	if _in_cutter:
		out.append({"id": "lever", "rect": LEVER, "verb": "Pull the lever down"})
	return out


func _press(id: String) -> void:
	match id:
		"sack":
			var stock: int = maxi(0, BUSINESS.stock_of(building_key, "potatoes"))
			var room_left := int(RULES.PREP_CAP["chips_raw"]) - kitchen.prep(building_key, "chips_raw") - _peeled
			var n := mini(mini(RULES.PEEL_BATCH, stock), room_left)
			if n <= 0:
				say("", "The bucket upstairs is full.")
				sfx("tick", -14.0, 0.7)
				return
			# Off the shelf as each one is cut (or lost in the drum), not now.
			_drum = n
			_peel_t = 0.0
			for s in _drum_spr:
				hop(s)
			burst("dust", Vector2(DRUM_AT.x, DRUM_TOP), 0.01, Vector3.ZERO, 1.5)
			sfx("potatoes_tip", -6.0)
		"switch":
			if _run < 0.0:
				_run = 0.0
				if _drum_snd.stream != null:
					_drum_snd.play()
				sfx("switch", -8.0)
			else:
				_stop()
		"peeled":
			_peeled -= 1
			_in_cutter = true
			_lever = 0.0
			hop(_cut_spr)
			sfx("plate_down", -10.0, 0.7)
		"lever":
			_pulling = true


func _stop() -> void:
	_run = -1.0
	_drum_snd.stop()
	sfx("switch", -8.0, 0.8)
	match RULES.peel_state(_peel_t):
		0:
			say("", "Still in their skins.")
		1:
			_peeled += _drum
			_drum = 0
		_:
			# Worn down to marbles: one of them is gone.
			var lost := 1 if _drum > 0 else 0
			if lost > 0 and CoreRoot != null and INSTANCE.core(self).actions != null:
				INSTANCE.core(self).actions.biz_take(building_key, {"potatoes": 1})
			_peeled += _drum - lost
			_drum = 0
			pop("-%d" % lost, DRUM.get_center(), RETRO_UI.C_RED_LIGHT)
			say("", "Ran too long. One is a marble.")


func _release(id: String) -> void:
	if id == "lever":
		_pulling = false
		if _lever < 0.9:
			# Let go halfway: it springs back up. A click is a whole pull.
			if _lever < 0.1:
				_lever = 1.0
				_chop()
			else:
				_lever = 0.0


func _drag(at: Vector2) -> void:
	if not _pulling or at.x < -500.0:
		return
	_lever = clampf((at.y - LEVER.position.y) / LEVER.size.y, _lever, 1.0)
	if _lever >= 0.95:
		_pulling = false
		_chop()


func _chop() -> void:
	if not _in_cutter:
		return
	_in_cutter = false
	if CoreRoot != null and INSTANCE.core(self).actions != null and not INSTANCE.core(self).actions.biz_take(building_key, {"potatoes": 1}):
		say("", "That was the last of the sack.")
		return
	kitchen.act(building_key, "prep", ["chips_raw", 1])
	burst("chip", GRID_AT + Vector2(0, 4), 0.03, Vector3(-0.5, 0, 0), 1.6)
	pop("+1", BUCKET.get_center() + Vector2(0, -60), RETRO_UI.C_GREEN_LIGHT)
	sfx("chop", -4.0, randf_range(0.95, 1.05))


func _tick(delta: float) -> void:
	if _run >= 0.0:
		_run += delta
		_peel_t += delta
	if not _pulling and _lever > 0.0:
		_lever = maxf(0.0, _lever - delta * 4.0)


func _closing() -> void:
	# What is in the drum or by the chute was never taken off the shelf: back in the sack.
	if _run >= 0.0:
		_run = -1.0
		_drum_snd.stop()
	_drum = 0
	_peeled = 0
	_in_cutter = false


func bar_text() -> String:
	if kitchen == null:
		return ""
	return "RAW CHIPS %d  SACK %d" % [kitchen.prep(building_key, "chips_raw"), maxi(0, BUSINESS.stock_of(building_key, "potatoes"))]


func bar_counts() -> Array:
	if kitchen == null:
		return []
	var sack := maxi(0, BUSINESS.stock_of(building_key, "potatoes"))
	return [{"icon": pic(TEX + "chips_rack.png"), "n": "%d" % kitchen.prep(building_key, "chips_raw")},
		{"icon": pic(TEX + "potato_raw.png"), "n": "%d" % sack, "warn": sack == 0}]


## A finger on the peeler's switch, the bare glove on the cutter's lever and the rest.
func hand_tool() -> String:
	var id := _held if _held != "" else _hover
	return "press" if id == "switch" else "open"


## The hand on the lever's knob while it is pulled.
func hand_anchor() -> Vector3:
	return local_at(PIVOT + KNOB.rotated(-_lever * LEVER_TURN), 0.02) if _held == "lever" else Vector3.INF

# ── debug (tools/bistro_shots.gd) ────────────────────────────────────────────

func debug_click(id: String) -> void:
	if id == "lever":
		_lever = 1.0
		_chop()
	else:
		_press(id)


# ── the frame: the next step, the tab ────────────────────────────────────────

## What is best to do at the potatoes while the raw chips run low: potatoes into the
## peeler, start it, a peeled one into the cutter, pull the lever.
func next_hint() -> Dictionary:
	if kitchen == null or building_key == "" or kitchen.prep(building_key, "chips_raw") >= 6:
		return {}
	for id in ["lever", "peeled", "switch", "sack"]:
		var h := spot_hint(id, "drag" if id == "lever" else "click", LEVER.get_center() + Vector2(0, 60) if id == "lever" else Vector2(-1, -1))
		if not h.is_empty():
			if id == "switch" and _run >= 0.0:
				continue
			return h
	return {}


## The raw chips run out: amber, red when there are none.
func alert() -> int:
	if kitchen == null or building_key == "":
		return 0
	var n := kitchen.prep(building_key, "chips_raw")
	return 2 if n == 0 and wanted("fries") > 0 else (1 if n < 2 else 0)


## The others see the potatoes in the peeler as it runs, the peeled ones in the chute and the
## one under the cutter's lever (station3d coop_view).
func _coop_vars() -> Array:
	return ["_drum", "_run", "_peel_t", "_peeled", "_in_cutter", "_lever"]

## The others in the kitchen hear the peeler's drum while it runs (station3d _room_loop).
func _room_loop() -> Dictionary:
	return {"stream": _drum_snd.stream, "db": -8.0} if _run >= 0.0 else {}
