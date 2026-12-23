extends Node

## The order rail over a station (Papa's): a steel strip along the top of the view while you
## are at a station (scripts/business/station3d.gd makes it, the frame draws it and asks it
## what is under the pointer: station_hud.gd), the slips clipped on it, oldest at the left,
## a pixel of a slip a pixel of the frame. The order being made hangs big at the right end
## and only there: every order is on the rail once (Richard 23. 12.: „lístky u vydávání
## kukuřice jsou nějak zdvojené?“).
## Each slip is a little picture of its own (a SubViewport the station draws:
## station3d.draw_ticket), redrawn when it changes. A new one drops onto its clip, one that
## has gone red shakes. (It hung in the room, in front of the camera, till then: in the
## room's coarse pixel it hid the guests, and steam and clouds went over it.)

const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const SLIP := preload("res://scripts/business/order_slip.gd")
const STEEL := preload("res://assets/textury/ui/rail.png")
const CLIP := preload("res://assets/textury/ui/rail_clip.png")

## A slip's size, a tall one's (a pub tab, a weight off the deli), the gap between two.
const TW := 32
const TH := 38
const TALL_H := 46
const GAP := 2
## Where the first hangs, and how far under the top of the view.
const LEFT := 6.0
const TOP := 3.0
const SLOTS := 12
const NEXT := "#next_page"
const STEP := 1.0 / 12.0
const DROP_SEC := 0.3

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
## The slip of the order being made: off the rail while it hangs big.
var _active := ""
var _hot := ""
var _page := 0
var _pages := 1
var _browsing := false
var _last_hit := -2
var _acc := 0.0
var _t := 0.0


func _ready() -> void:
	_refresh()
	_place(0.0)


func _process(delta: float) -> void:
	_t += delta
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
	var all: Array = tickets_of.call() if tickets_of.is_valid() else []
	var picked := str(picked_of.call()) if picked_of.is_valid() else ""
	_active = index_orders(all).get(picked, "")
	var tix: Array = all.filter(func(t) -> bool: return str(t.id) != _active)
	var live := {}
	# One clip for the page tab only in a rush.
	var per := SLOTS - 1 if tix.size() > SLOTS else SLOTS
	_pages = maxi(1, ceili(float(tix.size()) / per))
	_page = mini(_page, _pages - 1)
	if _pages == 1:
		_browsing = false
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
				(_cards[id].vp as Node).queue_free()
			else:
				spare.append(_cards[id])
			_cards.erase(id)
	var slot := 0
	for id in live:
		var t: Dictionary = live[id]
		var card: Dictionary = _cards.get(id, {})
		if card.is_empty():
			var tall := TALL_H if t.get("kind") in ["tab", "deli"] else TH
			var used := -1
			for i in spare.size():
				if id != NEXT and (spare[i].vp as SubViewport).size.y == tall:
					used = i
					break
			card = spare.pop_at(used) if used >= 0 else _make_card(tall)
			card.erase("x")
			card.sig = ""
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
		(unused.vp as Node).queue_free()


## Only the slips' movement needs the display rate. Reuse the little picture
## until the order, the pencil, its highlight or its patience changes.
func _place(delta: float) -> void:
	var slide := 1.0 - exp(-14.0 * delta)
	for id in _cards:
		var card: Dictionary = _cards[id]
		var t: Dictionary = card.t
		var red := int(t.get("band", 0)) == 2
		var ink := int(id == _hot)
		if red or t.has("bill") or float(t.get("left", 1.0)) < 0.4:
			ink += 2 * (int(_t * 4.0) % 4)
		if ink != card.get("ink", -1):
			card.ink = ink
			t.hot = id == _hot
			(card.ctl as Control).queue_redraw()
			(card.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
		var want := LEFT + float(card.slot) * (TW + GAP)
		card.x = lerpf(float(card.get("x", want)), want, slide)
		var size := Vector2((card.vp as SubViewport).size)
		var k := clampf((_t - float(card.born)) / DROP_SEC, 0.0, 1.0)
		var y := TOP - size.y * (1.0 - drop(k)) + (2.0 if id == _hot else 0.0)
		var shake := roundf(sin(_t * 40.0)) if red else 0.0
		card.rect = Rect2(Vector2(roundf(float(card.x)) + shake, roundf(y)), size)


## A slip coming down onto its clip (0..1): past it a little and back up.
static func drop(k: float) -> float:
	var u := k - 1.0
	return 1.0 + 2.2 * u * u * u + 1.2 * u * u


func _make_card(height: int) -> Dictionary:
	var vp := SubViewport.new()
	vp.size = Vector2i(TW, height)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var ctl := Control.new()
	ctl.size = Vector2(TW, height)
	ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(ctl)
	var card := {"vp": vp, "ctl": ctl, "sig": "", "t": {}, "rect": Rect2()}
	ctl.draw.connect(func() -> void:
		if card.t.get("id") == NEXT:
			_draw_page(ctl, card.t)
		elif draw_ticket.is_valid():
			draw_ticket.call(ctl, card["t"], Vector2(TW, height)))
	return card


## The rail with its slips onto the frame `c` (its own pixels), the steel from `x0` on.
func draw(c: Control, x0: float, width: float) -> void:
	c.draw_rect(Rect2(x0, 5, width, 2), Color(0.03, 0.02, 0.02, 0.35))
	c.draw_texture_rect(STEEL, Rect2(x0, 0, width, 5), true)
	for id in _cards:
		var card: Dictionary = _cards[id]
		c.draw_texture_rect((card.vp as SubViewport).get_texture(), card.rect, false)
		hang(c, card.rect)


## The clip over the top of a slip hung at `r`.
static func hang(c: Control, r: Rect2) -> void:
	c.draw_texture(CLIP, Vector2(floorf(r.get_center().x - CLIP.get_width() * 0.5), 0.0))


## A single brass tab stays put on the right, even on a short last page.
func _draw_page(c: Control, t: Dictionary) -> void:
	SLIP.paper(c, Rect2(0, 0, TW - 1, TH), Color8(255, 206, 112) if t.hot else Color8(214, 168, 96))
	var ink: Color = SLIP.RED if t.urgent else SLIP.INK
	c.draw_string(RETRO_UI.FONT_LABEL, Vector2(0, 18), "%d/%d" % [t.page, t.pages], HORIZONTAL_ALIGNMENT_CENTER, TW - 1, 8, ink)
	for i in 5:
		c.draw_rect(Rect2(12 + i, 22 + i, 2, 9 - i * 2), ink)


## Where the slip `id` hangs on the frame (Rect2() when it is not on the rail).
func card_rect(id: String) -> Rect2:
	return _cards[id].rect if _cards.has(id) else Rect2()


## The slip under a point of the frame ("" none).
func ticket_at(ui: Vector2) -> String:
	_last_hit = Engine.get_process_frames()
	_hot = ""
	for id in _cards:
		if (_cards[id].rect as Rect2).has_point(ui):
			_hot = str(id)
			return _hot
	return ""
