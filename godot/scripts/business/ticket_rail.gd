extends Node3D

## The order rail over a station (Papa's), in the room itself: a steel rail hung in front
## of the room's camera across the top of the view while you are at a station
## (scripts/business/station3d.gd makes it), the tickets clipped on it, oldest at the
## left. In the room's own pixel: one pixel of a ticket is one line of the room's
## picture. Each ticket is a little picture of its own (a SubViewport the station draws:
## station3d.draw_ticket), redrawn when it changes. A new ticket swings on with its clip,
## the picked one hangs lower, one that has gone red shakes on the rail. It moves smoothly
## (the brief of 21. 10.); each ticket carries the guest's face and their patience
## (station3d.draw_ticket), redrawn as it changes.

const DIST := 0.9
const TW := 32
const TH := 34
const TALL_H := 44
const GAP := 3
const SLOTS := 10
const NEXT := "#next_page"
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const STEP := 1.0 / 12.0
const SWING_SEC := 0.34
const RAIL_TEX := "res://assets/textury/camp/steel_brushed.png"

## -> [{id, band (0 green, 1 amber, 2 red), sig (what makes it look different), ...}]
var tickets_of: Callable
## (c: Control, ticket: Dictionary, size: Vector2) -> void
var draw_ticket: Callable
## -> the picked ticket's id ("" none)
var picked_of: Callable


## The same mark at the grill, at the pass, and on another warden's
## counter. Two digits for the party, a letter per plate or drink. Keep
## the id on a pub tab across rounds. Guest ids above 99 use A0 through ZZ.
static func mark(t: Dictionary) -> String:
	if t.has("lane") and not t.has("visit"):
		return "%02d" % (int(t.lane) + 1)
	var visit := str(t.get("visit", "")).get_slice("@", 0)
	if not t.has("guest_id") and not visit.is_valid_int():
		return ""
	var n := posmod(int(t.get("guest_id", int(visit))), 1036)
	const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	const DIGITS := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	var party := "%02d" % n if n < 100 else LETTERS[(n - 100) / 36] + DIGITS[(n - 100) % 36]
	if t.has("member") and not t.has("bill"):
		var offset := 13 if str(t.id).ends_with(":d") else 0
		party += LETTERS[int(t.member) % 13 + offset]
	return party


var _cards: Dictionary = {}
var _active := ""
var _hot := ""
var _page := 0
var _pages := 1
var _browsing := false
var _last_hit := -2
var _pitch := 0.0
var _frame_size := Vector2.ZERO
var _lens := 0.0
var _bar: MeshInstance3D
var _acc := 0.0
var _t := 0.0
var _texel := 0.004
var _top := 0.0
var _left := 0.0


func _ready() -> void:
	set_meta("retro_skip", true)
	_bar = MeshInstance3D.new()
	_bar.set_meta("retro_skip", true)
	var b := BoxMesh.new()
	_bar.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.no_depth_test = true
	m.render_priority = 18
	m.albedo_color = Color(0.62, 0.62, 0.64)
	if ResourceLoader.exists(RAIL_TEX):
		m.albedo_texture = load(RAIL_TEX)
		m.uv1_scale = Vector3(6.0, 0.05, 1.0)
	_bar.material_override = m
	add_child(_bar)
	_layout()
	_refresh()
	_place(0.0)


## One pixel of a ticket to one line of the room's picture, the rail near the top.
func _layout() -> void:
	var cam := get_parent() as Camera3D
	if cam == null:
		return
	var vp := cam.get_viewport()
	var dims := vp.get_visible_rect().size
	if _frame_size == dims and is_equal_approx(_lens, cam.fov):
		return
	_frame_size = dims
	_lens = cam.fov
	var h := DIST * tan(deg_to_rad(_lens * 0.5))
	var width := 2.0 * h * dims.x / maxf(dims.y, 1.0)
	_texel = 2.0 * h / clampf(dims.y, 120.0, 240.0)
	_top = h - _texel * 6.0
	_left = -width * 0.5 + _texel * 6.0
	# Leave the paper at the right and a gap. On a narrow view fit all
	# ten on the rail instead of losing the last order behind it.
	_pitch = clampf((width * 0.84 - 6.0 * _texel) / (SLOTS * (TW + GAP)), _texel * 0.25, _texel)
	if _bar != null:
		_bar.position = Vector3(0, _top + _texel * 1.5, -DIST)
		(_bar.mesh as BoxMesh).size = Vector3(width, _texel * 3, _texel * 2)
	for card in _cards.values():
		var spr: Sprite3D = card.spr
		spr.pixel_size = _pitch
		spr.position.y = -float(card.vp.size.y) * 0.5 * _pitch
		card.erase("at")


func _process(delta: float) -> void:
	_t += delta
	_layout()
	if _hot != "" and Engine.get_process_frames() > _last_hit + 1:
		_hot = ""
	_acc += delta
	if _acc >= STEP:
		_acc = fposmod(_acc, STEP)
		_refresh()
	_place(delta)


## A tab stays on the rail for several rounds. The next drink has its own
## id, a bill belongs to several tabs, and the first tab carries its number.
static func index_orders(tix: Array) -> Dictionary:
	var by_id := {}
	for t in tix:
		var id := str(t.id)
		by_id[id] = id
		if t.get("kind") == "tab":
			if t.has("want"):
				by_id[t.want.id] = id
			if t.has("bill") and not by_id.has(t.bill.id):
				by_id[t.bill.id] = id
	return by_id


func press(id: String) -> bool:
	_browsing = id == NEXT
	if _browsing:
		_page = (_page + 1) % _pages
	# React on this frame even if the order list isn't due to change.
	_acc = STEP
	return _browsing


func _refresh() -> void:
	var tix: Array = tickets_of.call() if tickets_of.is_valid() else []
	var picked := str(picked_of.call()) if picked_of.is_valid() else ""
	var previous := _active
	_active = index_orders(tix).get(picked, "")
	var live := {}
	# One clip for the page tab only in a rush. The big slip automatically
	# opens its page, but don't fight the player reading a different page.
	var per := SLOTS - 1 if tix.size() > SLOTS else SLOTS
	_pages = maxi(1, ceili(float(tix.size()) / per))
	_page = mini(_page, _pages - 1)
	if _pages == 1 or _active != previous:
		_browsing = false
	if _pages > 1 and not _browsing and _active != "":
		for i in tix.size():
			if tix[i].id == _active:
				_page = i / per
				break
	var urgent := false
	for i in tix.size():
		var ticket: Dictionary = tix[i]
		if i / per == _page:
			live[str(ticket.id)] = ticket
		elif ticket.has("bill") or int(ticket.get("band", 0)) == 2:
			urgent = true
	if _pages > 1:
		live[NEXT] = {"id": NEXT, "page": _page + 1, "pages": _pages, "urgent": urgent,
			"sig": "%d|%d|%s" % [_page, _pages, urgent]}
	# A page turn reuses the same pictures and render targets.
	var spare: Array = []
	for id in _cards.keys():
		if not live.has(id):
			if id == NEXT:
				(_cards[id].pivot as Node).queue_free()
			else:
				spare.append(_cards[id])
			_cards.erase(id)
	var slot := 0
	for id in live:
		var t: Dictionary = live[id]
		var card: Dictionary = _cards.get(id, {})
		if card.is_empty():
			if id != NEXT and not spare.is_empty():
				card = spare.pop_front()
				card.erase("at")
				card.sig = ""
				card.born = _t - SWING_SEC
			else:
				card = _make_card(TALL_H if t.get("kind") in ["tab", "deli"] else TH)
				card.born = _t
			_cards[id] = card
		card.slot = SLOTS - 1 if id == NEXT else slot
		slot += 1
		var sig := "%s|%d|%d" % [t.get("sig", ""), int(t.get("band", 0)),
			int(float(t.get("left", 1.0)) * 24.0)]
		if sig != card.sig:
			card.sig = sig
			card.t = t.duplicate()
			card.ink = -1
	for unused in spare:
		(unused.pivot as Node).queue_free()


## Only the card movement needs the display rate. Reuse its little picture
## until the order, the pencil, its highlight or its patience changes.
func _place(delta: float) -> void:
	var slide := 1.0 - exp(-14.0 * delta)
	for id in _cards:
		var card: Dictionary = _cards[id]
		var t: Dictionary = card.t
		var red := int(t.get("band", 0)) == 2
		var ink := int(id == _active) + 2 * int(id == _hot)
		if red or t.has("bill") or float(t.get("left", 1.0)) < 0.4:
			ink += 4 * (int(_t * 4.0) % 4)
		if ink != card.get("ink", -1):
			card.ink = ink
			t.picked = id == _active
			t.hot = id == _hot
			(card.ctl as Control).queue_redraw()
			(card.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
		var pivot: Node3D = card.pivot
		var x := _left + (TW * 0.5 + float(card.slot) * (TW + GAP)) * _pitch
		var y := _top - (_texel * 5.0 if id == _active else 0.0)
		if red:
			x += _pitch * sin(_t * 40.0) * 0.8
		var want := Vector3(x, y, -DIST)
		var now: Vector3 = card.get("at", want)
		now = now.lerp(want, slide)
		card.at = now
		pivot.position = now
		var k := clampf((_t - float(card.born)) / SWING_SEC, 0.0, 1.0)
		pivot.rotation.x = -(1.0 - k) * (1.0 - k) * 1.1 + sin(k * PI * 2.0) * 0.12 * (1.0 - k)


func _make_card(height: int) -> Dictionary:
	var pivot := Node3D.new()
	pivot.set_meta("retro_skip", true)
	add_child(pivot)
	var vp := SubViewport.new()
	vp.size = Vector2i(TW, height)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	pivot.add_child(vp)
	var ctl := Control.new()
	ctl.size = Vector2(TW, height)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(ctl)
	var card := {"pivot": pivot, "vp": vp, "ctl": ctl, "sig": "", "t": {}}
	ctl.draw.connect(func() -> void:
		if card.t.get("id") == NEXT:
			_draw_page(ctl, card.t)
		elif draw_ticket.is_valid():
			draw_ticket.call(ctl, card["t"], Vector2(TW, height)))
	var spr := Sprite3D.new()
	spr.set_meta("retro_skip", true)
	spr.texture = vp.get_texture()
	spr.pixel_size = _pitch
	spr.shaded = false
	spr.double_sided = true
	spr.no_depth_test = true
	spr.render_priority = 20
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.position = Vector3(0, -float(height) * 0.5 * _pitch, 0)
	pivot.add_child(spr)
	card["spr"] = spr
	return card


## A single brass tab stays put on the right, even on a short last page.
func _draw_page(c: Control, t: Dictionary) -> void:
	var ink := Color8(53, 33, 22)
	var paper := Color8(255, 218, 112) if t.hot else Color8(208, 155, 74)
	var inner := Color8(119, 41, 22) if t.urgent else Color8(58, 45, 37)
	c.draw_rect(Rect2(0, 0, TW, TH), paper)
	c.draw_rect(Rect2(1, 1, TW - 2, 16), inner)
	c.draw_rect(Rect2(0, TH - 2, TW, 2), ink)
	var number := "%d/%d" % [t.page, t.pages]
	c.draw_string(RETRO_UI.FONT_LABEL, Vector2(0, 12), number, HORIZONTAL_ALIGNMENT_CENTER, TW, 8, Color8(255, 241, 179))
	var word := tr("Back").to_upper() if t.page == t.pages else tr("NEXT")
	c.draw_string(RETRO_UI.FONT_TEXT, Vector2(0, 28), word, HORIZONTAL_ALIGNMENT_CENTER, TW, 8, ink)


## The ticket under a point of the room's picture ("" none).
func ticket_at(vp_mouse: Vector2) -> String:
	_last_hit = Engine.get_process_frames()
	_hot = ""
	if vp_mouse.y > _frame_size.y * 0.32:
		return ""
	var cam := get_parent() as Camera3D
	if cam == null:
		return ""
	for id in _cards:
		var spr: Sprite3D = _cards[id]["spr"]
		var box := spr.get_aabb()
		var r := Rect2()
		var first := true
		for i in 8:
			var p := cam.unproject_position(spr.global_transform * box.get_endpoint(i))
			if first:
				r = Rect2(p, Vector2.ZERO)
				first = false
			else:
				r = r.expand(p)
		if r.has_point(vp_mouse):
			_hot = str(id)
			return _hot
	return ""
