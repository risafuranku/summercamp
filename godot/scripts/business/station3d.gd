extends Node3D

## A station of a business, worked where it stands in its room (DESIGN.md §7b; decided
## with the user 20. 10.: "the stations in the 3D room, no flat screens"). The bistro's,
## the pub's, the corn stand's and the Jednota's stations all extend this.
##
## The station is a node in its room, put where its counter is (the room's layout says
## where: `surf_*`). Its work surface is the counter's top (or the wall it stands
## against), a Build texture; the things on it are Duke 3D sprites at the room's pixel
## (91 px to a metre): a slice lying in the pan, the basket hanging on its hook. They are
## drawn from the business's live state (kitchen.gd, taproom.gd...) twelve times a second
## whoever is at the station, so everybody in the room sees the slices brown.
##
## Stepping up to it (a click on it in the room, a tab, a number key) the room's camera
## glides to a fixed pose over the surface (`cam_pose`; smooth since the brief of 21. 10.:
## "no 12 fps steps": the camera and the things you move go at the full frame rate, only
## your gloved hand stays Duke 3D, frame by frame). The pointer is cast through the
## camera onto the surface; what can be used glints under it and the gloved finger points;
## a press, a hold, a drag and a release go to the station. Over it hangs the order rail
## (ticket_rail.gd, in the room's pixel, in front of the camera), and under the room the
## frame (station_hud.gd): the sentence of what a click would do, the bar with BACK and the
## room's other stations, the ticket you picked, big.
##
## Coordinates on the surface are "design pixels", 640 x 360 across it whatever its size
## in metres (the stations were first laid out on their 16:9 Build pictures). On a counter
## design y runs from the back edge (0) to the cook (360); on a wall from the top down.
##
## Subclasses override:
##   _build()              make the things once (sprites, meters), in the room
##   _show()               put them where the state says (twelve a second, always)
##   _spots() -> Array     what can be used now: {id, rect: Rect2 (design px)} or
##                         {id, node: a sprite}, and "verb": what a click would do; "carry":
##                         {tex + m + flat or copy (a sprite), to: Rect2 and / or over: a y
##                         (let go past it: over the counter), lit, hide}: taking it up
##                         carries a picture of it to where it goes, and let go there (or
##                         pressed and let go on the spot) it is _press + _release
##   _press(id) / _release(id) / _drag(at)   the pointer on a spot (at: design px)
##   _key(event)           a key while at it
##   _tick(delta)          every frame while somebody is at it here
##   _opened() / _closing()
##   big_ticket() -> Dictionary   the ticket shown big in the frame ({} none)
##   bar_text() -> String  the counts at the right end of the bar (words)
##   bar_counts() -> Array  the same as pictures: [{icon, n, warn}] (first, if any)
##   rail_tickets() -> Array      the tickets on the rail ([] none: no rail): {id, name,
##                         left (patience 0..1), band (0 green, 1 amber, 2 red), sig}
##   hand_tool() -> String the tool in your gloved hand now (station_hands.gd TOOLS)
## The Papa's frame, the same in all four places (the brief of 21. 10.):
##   ticket_items(t) -> Array     what an order is: [{icon: Texture2D, word}] (the ticket on
##                         the rail and the big one draw it, with the guest's face)
##   checklist(t) -> Array the big ticket's lines: [{text, state: "done"|"todo"|"bad"}]
##   serve_ready() -> bool / serve_now()   the frame's SERVE (Space, Enter, the button)
##   next_hint() -> Dictionary    what is best to do now: {rect: Rect2 (design px) | node:
##                         Node3D | tab: station id | ui: "serve"|"books", gesture: "click"|
##                         "drag"|"hold"|"rub"|"shake", to: Vector2 (a drag's end)}
##   alert() -> int        for the tab: 0 nothing, 1 something waits here, 2 it burns
##   guest_point(t) -> Vector3    where the guest of ticket t is (global; INF unknown): the
##                         stars and the tip fly up over them

const INSTANCE = preload("res://scripts/instance/instance.gd")
signal closed
## Another station of this room was asked for (the bar's tab, a number key, Tab).
signal switch_to(station: String)

const RETRO_UI := preload("res://scripts/ui/retro_ui.gd")
const RULES_BIZ := preload("res://core/systems/business_rules.gd")
const HOVER_GLINT := preload("res://scripts/ui/hover_glint.gd")
const SPRITE_GLINT := preload("res://scripts/business/sprite_glint.gdshader")
const GRIP := preload("res://scripts/business/station_grip.gd")
const BITS := preload("res://scripts/business/station_bits.gd")
const GLINT_TEX := "res://assets/textury/ui/hover_glint.png"
## The rooms' pixel (AGENTS.md "One pixel throughout"): 128 px to a 1.4 m tile.
const PX_PER_M := 128.0 / 1.4
const DESIGN := Vector2(640.0, 360.0)
const STEP := 1.0 / 12.0
## The camera's way to the station and back (smooth, eased).
const CAM_SEC := 0.34
const FACES := preload("res://scripts/business/guest_face.gd")
const LOOK := preload("res://scripts/interior_look.gd")
## Looking about from the station (the user, 21. 10.: "look round with the mouse as in the
## rooms, not a locked camera: from the corn stand round the camp, say"): the pointer past a
## wide dead middle (it is a stick, interior_look; the work is under it) or W A S D and the
## arrows turn the head, up to LOOK_YAW either way; not while something is held. No sway
## and no breath here: the work stays still under the pointer. Where you look stays where
## you put it (Richard 24. 11., the corn stand: „něco mi pak tahá pohled dolu. nech pohled
## volný!“: its peek, up while W was held and back down to the work after, went).
const LOOK_YAW := 170.0
## The stick's dead middle at a station: the work fills the picture.
const LOOK_DEAD := 0.5
## How much of the screen's height the frame's bar takes (station_hud BAR_H of its H).
const BAR_SHARE := 24.0 / 360.0

## Who and where (set by the room before it is added).
var building_key := ""
var station := ""
var room := ""
var label := ""
## The work surface in the room's space: its centre, its size in metres (across, then
## deep on a counter or high on a wall), the way its back edge faces (yaw: 0 the back
## wall, 90 the left wall, -90 the right wall) and whether it lies flat.
var surf_at := Vector3.ZERO
var surf_size := Vector2(1.6, 0.9)
var surf_yaw := 0.0
var surf_flat := true
## How much finer than the room's pixel this station's things are drawn (the brief of
## 21. 10.: "the 91 px a metre rule does not hold for food and goods: I cannot tell chips
## from fried cheese"): their size stays, their pictures keep more of their own pixels.
var fine := 1.0
## The camera over it: how far back towards the cook and how high over the surface (a
## counter), or how far out from the wall (a wall). 0: worked out from the size.
var cam_back := 0.0
var cam_up := 0.0
## How far over the surface the camera looks (a tall thing on it, the tap's tower).
var cam_aim := 0.0
## How far to the side (the surface's own x) the camera stands and looks: something
## beside the counter in the picture too (the Jednota's trolley by its packing table).
var cam_side := 0.0
## The business's live state (kitchen.gd, taproom.gd...), set by the room.
var state: Node
## The room's camera (set while you are at it: the pointer is cast through it).
var camera: Camera3D
## The frame under the room (station_hud.gd), set by the room.
var hud: Node

var _open := false
var _closing_now := false
var _t := 0.0
var _acc := 0.0
## The pointer: on the surface (design px, -1 off it), and the surface point without the
## edges (for dragging past them).
var _mouse := Vector2(-1, -1)
var _mouse_free := Vector2(-1, -1)
var _vp_mouse := Vector2(-1, -1)
var _entry_mouse := Vector2.INF
var _can_turn := false
var _look = LOOK.new(LOOK_YAW, 20.0, 30.0)
var _open_t := 0.0
## How long the room's camera takes to come over it (open_station): the look after that.
var _settle := CAM_SEC
## The pointer's ray in this node's space (for things held up off the surface).
var _ray_o := Vector3.ZERO
var _ray_d := Vector3.ZERO
var _hover := ""
var _hover_verb := ""
var _held := ""
var _msg_line := ""
var _glint = HOVER_GLINT.new()
var _glint_on = null
var _hot: MeshInstance3D
## How a carried thing moves and lands, and the drops, grains and shreds that fly.
var _grip: GRIP
var _bits: BITS
var _audio: Array = []
var _audio_i := 0
## Sounds played so far (sfx): a press that played none of its own gets the hand's own
## sound (12. 11., the day's polish: "the response to a click and the sounds"; a click on
## a thing that answered with silence felt dead). Taking a thing up, its lift; anything
## else, a tap of the finger on it. The stations' own sounds always come first.
var _sfx_n := 0
const HAND_PICK := "res://assets/sfx/inventory/pick.mp3"
const HAND_TAP := "res://assets/sfx/bistro/tick.mp3"
static var _silent_seen: Dictionary = {}
var _pops: Array = []
var _rail: Node3D
## The tickets on the rail last time (a new one clips on with a ding).
var _rail_seen: Dictionary = {}
## Your gloved hand with the station's tool in it (station_hands.gd), while you are at it.
var _hands_ui: CanvasLayer

static var _room_tex: Dictionary = {}
## The station you were at last in each place (building key -> station id): you come back
## to it (the brief of 21. 10.; the first time, the first station of the chain).
static var last_station: Dictionary = {}
## The shot drivers' pointer (screen px; x < 0: the real one): a warped mouse does not
## always reach the window in a test run.
static var debug_mouse := Vector2(-1, -1)


## The pointer on the screen (the shot drivers' when they set one).
static func mouse_of(vp: Viewport) -> Vector2:
	return debug_mouse if debug_mouse.x >= 0.0 else vp.get_mouse_position()
static var _sprite_glint_mats: Dictionary = {}


func _ready() -> void:
	position = surf_at
	rotation_degrees.y = surf_yaw
	for i in 4:
		var a := AudioStreamPlayer.new()
		a.volume_db = -8.0
		add_child(a)
		_audio.append(a)
	_hot = MeshInstance3D.new()
	_hot.name = "HotSpot"
	_hot.visible = false
	_hot.set_meta("retro_skip", true)
	add_child(_hot)
	_grip = GRIP.new(self)
	_bits = BITS.new()
	add_child(_bits)
	_bits.face(atan2(cam_up, cam_back) if cam_back > 0.0 else (0.9 if surf_flat else 0.0))
	# The others' stations find it by its place and name (coop_take_view).
	add_to_group("stations3d")
	_build()
	_show()


# ── co-op: what the warden at a station sees, the others see ─────────────────

## Richard 25. 11.: „nevidím jak COOP hráči připravují kukuřici… jak se jím tam hýbe pod rukama
## (vše co vidí jeden hráč musí vidět i ostatní)“, for every business. While you work a
## station its view goes to the others ten times a second when it changes (coop_view: what
## you carry, and the station's own work that is not in the place's shared state); a station
## another warden works takes theirs (coop_take_view) and is drawn as they have it.
## Whoever worked a station last keeps sending its view once a second (COOP_KEEP_SEC), at it
## or not: a warden who comes into the place later, or whose station was not built yet when
## the change went, sees it too; taking another's view hands that over to them.
## A station names that work: _coop_vars() its member variables (plain data: the corn stand's
## board, the cobs aside, what is in the hand), _coop_sprites() its sprites whose look and
## place go with them (the thing in the hand, drawn where the worker's pointer is): a member
## variable, or one of a set as "<variable>:<index or key>" (the pub's bottle in the hand).
const COOP_VIEW_SEC := 0.1
const COOP_KEEP_SEC := 1.0
var _coop_t := 0.0
var _coop_sent := 0
## This machine's warden worked it last (the one who keeps sending it), and how many views of
## the others' it took (the tests read it).
var _coop_mine := false
var _coop_keep := 0.0
var coop_views_taken := 0
## The last view taken here: its sprites are put back after every _show (which would put
## them where this machine's state has them), and what they carry as a ghost.
var _coop_seen: Dictionary = {}
var _coop_ghost: Sprite3D


func _coop_vars() -> Array:
	return []


func _coop_sprites() -> Array:
	return []


func coop_view() -> Dictionary:
	var v := {}
	for n in _coop_vars():
		v[n] = get(str(n))
	var sp := {}
	for n in _coop_sprites():
		var s := _coop_sprite(str(n))
		if s != null:
			sp[n] = _coop_look(s)
	v["#sp"] = sp
	if not _carried.is_empty() and _carry_spr != null and is_instance_valid(_carry_spr):
		v["#carry"] = _coop_look(_carry_spr)
		v["#carry"]["v"] = true
	return v


## A sprite _coop_sprites() names (null: none such now).
func _coop_sprite(n: String) -> Sprite3D:
	var at := n.find(":")
	var s = get(n)
	if at > 0:
		var set_of = get(n.left(at))
		var k := n.substr(at + 1)
		s = null
		if set_of is Array and k.is_valid_int() and int(k) >= 0 and int(k) < (set_of as Array).size():
			s = set_of[int(k)]
		elif set_of is Dictionary:
			s = (set_of as Dictionary).get(k)
	return s if s is Sprite3D and is_instance_valid(s) else null


static func _coop_look(s: Sprite3D) -> Dictionary:
	var d := {"v": s.visible, "p": s.position, "r": s.rotation, "px": s.pixel_size, "k": str(s.get_meta("tex_key", "")),
		"o": s.offset, "b": int(s.billboard), "ax": int(s.axis)}
	if s.region_enabled:
		d["rg"] = s.region_rect
	return d


## Sends this station's view when it changed (while you are at it), or at once (`now`: on
## stepping away, so the others see it put down).
func _coop_send(now := false) -> void:
	var coop = INSTANCE.coop(self)
	if not coop.is_active() or building_key == "" or station == "":
		return
	var v := coop_view()
	var h := hash(var_to_bytes(v))
	if h == _coop_sent and not now:
		return
	_coop_sent = h
	coop.send_sync("sview", [building_key, station, v])


## Another warden's view of this station (scripts/coop/coop_camp.gd "sview"). Not while you
## are at it yourself (one warden a station).
func coop_take_view(v: Dictionary) -> void:
	if _open:
		return
	_coop_mine = false
	coop_views_taken += 1
	for n in _coop_vars():
		if v.has(n):
			set(str(n), v[n])
	_coop_seen = v
	_show()
	_coop_put_back()


## The view's sprites as they have them, and the ghost of what they carry.
func _coop_put_back() -> void:
	if _coop_seen.is_empty():
		return
	var sp: Dictionary = _coop_seen.get("#sp", {})
	for n in sp:
		var s := _coop_sprite(str(n))
		if s != null:
			_coop_dress(s, sp[n])
	var c: Dictionary = _coop_seen.get("#carry", {})
	if c.is_empty():
		if _coop_ghost != null and is_instance_valid(_coop_ghost):
			_coop_ghost.queue_free()
		_coop_ghost = null
		return
	if _coop_ghost == null or not is_instance_valid(_coop_ghost):
		_coop_ghost = Sprite3D.new()
		_coop_ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_coop_ghost.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_coop_ghost.double_sided = true
		_coop_ghost.shaded = true
		add_child(_coop_ghost)
	_coop_dress(_coop_ghost, c)


func _coop_dress(s: Sprite3D, d: Dictionary) -> void:
	var k := str(d.get("k", ""))
	if k != "" and k != str(s.get_meta("tex_key", "")):
		_coop_retex(s, k)
	s.visible = bool(d.get("v", true))
	s.position = d.get("p", s.position)
	s.rotation = d.get("r", s.rotation)
	s.pixel_size = float(d.get("px", s.pixel_size))
	s.offset = d.get("o", s.offset)
	s.billboard = int(d.get("b", s.billboard)) as BaseMaterial3D.BillboardMode
	s.axis = int(d.get("ax", s.axis)) as Vector3.Axis
	s.region_enabled = d.has("rg")
	if d.has("rg"):
		s.region_rect = d["rg"]


## A sprite's picture by its key ("path|metres", sprite()'s meta); a station with pictures of
## its own makes (the counter's napkin off its picture) answers its own keys.
func _coop_retex(s: Sprite3D, key: String) -> void:
	var at := key.rfind("|")
	if at <= 0:
		return
	retex(s, key.left(at), float(key.substr(at + 1)))


# ── the surface ──────────────────────────────────────────────────────────────

## A point of the surface (design px) in this node's space, `lift` metres off it.
func local_at(px: Vector2, lift := 0.0) -> Vector3:
	var u := px.x / DESIGN.x - 0.5
	var v := px.y / DESIGN.y - 0.5
	if surf_flat:
		return Vector3(u * surf_size.x, lift, v * surf_size.y)
	return Vector3(u * surf_size.x, -v * surf_size.y, lift)


## A length in design px across the surface, in metres.
func metres_x(px: float) -> float:
	return px / DESIGN.x * surf_size.x


## Where the pointer's ray crosses the height `lift` over the surface (this node's space):
## a thing held in the hand is drawn there, right under the finger, not over the point
## of the surface below it.
## Every place is worked with the hands (the user 9. 11.: "somebody who does not know the
## controls has no idea where to click; he wanted to drag everything, the cob into the pot, out
## of it, shake the salt"): a thing goes where you carry it and is let go there; press and let
## go on the spot and it is a click, the thing does the obvious, as it always did (however
## slowly the button goes down and up: a press held still a long while is a change of mind).
const CLICK_MS := 900
const CLICK_PX := 9.0
## How high over the surface a thing goes in the hand.
const CARRY_LIFT := 0.1
var _down_ms := 0
var _down_at := Vector2.ZERO
var _went := 0.0


## A press has begun (press(), a harness's debug_click).
func down_begin() -> void:
	_down_ms = Time.get_ticks_msec()
	_down_at = _mouse_free
	_went = 0.0


func down_note(at: Vector2) -> void:
	_went = maxf(_went, at.distance_to(_down_at))


func was_click() -> bool:
	return _went < CLICK_PX and Time.get_ticks_msec() - _down_ms < CLICK_MS


## What a spot's "carry" has taken up ({} nothing), and its picture in the hand.
var _carried: Dictionary = {}
var _carry_spr: Sprite3D


func _carry_of(id: String) -> Dictionary:
	for s in _spots():
		if str(s.get("id", "")) == id and s.has("carry"):
			return s["carry"]
	return {}


## `s` in the hand now, `lift` over the surface (station_grip.gd: on its way up from where it
## lay, then after the pointer). `weight`: 1 a cob, 2 a full mug.
func hold(s: Node3D, lift := CARRY_LIFT, weight := 1.0) -> void:
	_grip.follow(s, held_at(lift), _held_from(), weight)


## Where the thing the button went down on lies.
func _held_from() -> Vector3:
	if _held != "":
		for s in _spots():
			if str(s.get("id", "")) == _held and s.has("node"):
				var n = s["node"]
				if n is Node3D and is_instance_valid(n):
					return to_local((n as Node3D).global_position)
	return held_at(0.01)


func _carry_begin(c: Dictionary) -> void:
	_carried = c
	var from = c.get("copy", null)
	if from is Sprite3D and is_instance_valid(from) and (from as Sprite3D).texture != null:
		_carry_spr = (from as Sprite3D).duplicate(0) as Sprite3D
		_carry_spr.material_overlay = null
		add_child(_carry_spr)
	elif str(c.get("tex", "")) != "":
		var flat := bool(c.get("flat", true))
		_carry_spr = sprite(str(c["tex"]), float(c.get("m", 0.12)), flat)
		if not flat and _carry_spr.texture != null:
			_carry_spr.offset = Vector2(0, float(_carry_spr.texture.get_height()) * 0.5)
			_carry_spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	# What the hand's own picture shows (a full ladle) only the others need to see.
	if _carry_spr != null and bool(c.get("in_tool", false)):
		_carry_spr.visible = false
	if c.has("to"):
		mark_target(c["to"])
	elif c.has("lit"):
		mark_target(c["lit"])
	_carry_follow()


func _carry_follow() -> void:
	if _carried.is_empty():
		return
	if _carry_spr != null and is_instance_valid(_carry_spr):
		hold(_carry_spr, float(_carried.get("lift", CARRY_LIFT)), float(_carried.get("weight", 1.0)))
	var gone = _carried.get("hide", null)
	if gone is Node3D and is_instance_valid(gone):
		(gone as Node3D).visible = false


## The hand has let go; the picture is gone, what it stood for shown again (whatever is to
## become of it, _show() says next).
func _carry_end() -> void:
	var gone = _carried.get("hide", null)
	if gone is Node3D and is_instance_valid(gone):
		(gone as Node3D).visible = true
	_carried = {}
	if _carry_spr != null and is_instance_valid(_carry_spr):
		_carry_spr.queue_free()
	_carry_spr = null
	mark_target(Rect2())


func _carry_landed(c: Dictionary) -> bool:
	var at := held_px(float(c.get("lift", CARRY_LIFT)))
	if c.has("over") and at.y < float(c["over"]):
		return true
	return c.has("to") and (c["to"] as Rect2).grow(24.0).has_point(at)


## The point of the surface right under a thing held `lift` metres over it (where you see it
## go): the pointer's own ray meets the surface further off, past what the thing is over.
func held_px(lift := CARRY_LIFT) -> Vector2:
	return design_of(held_at(lift))


## next_hint() as the hand would do it: a click on something that is carried is the carrying.
func next_hint_by_hand() -> Dictionary:
	var h := next_hint().duplicate()
	if h.is_empty() or h.has("tab") or h.has("ui"):
		return h
	for s in _spots():
		if not ((h.has("node") and s.get("node") == h["node"]) or (h.has("rect") and s.get("rect") == h["rect"])):
			continue
		h["id"] = s["id"]
		if not h.has("verb"):
			h["verb"] = s.get("verb", "")
		# A carried item takes a click too. Retain the trajectory for players
		# who prefer dragging and for the idle demonstration.
		if s.has("carry") and h.get("gesture") == "click":
			var c: Dictionary = s["carry"]
			h["gesture"] = "drag"
			h["tap"] = true
			if c.has("to"):
				h["to"] = (c["to"] as Rect2).get_center()
			elif c.has("lit"):
				h["to"] = (c["lit"] as Rect2).get_center()
		break
	return h


## Optional small timers projected onto a portion of the worktop.
func portion_timers() -> Array:
	return []


func held_at(lift: float) -> Vector3:
	if _ray_d == Vector3.ZERO:
		return local_at(_mouse_free, lift)
	if surf_flat and absf(_ray_d.y) > 0.0001:
		var t := (lift - _ray_o.y) / _ray_d.y
		if t > 0.0:
			return _ray_o + _ray_d * t
	elif not surf_flat and absf(_ray_d.z) > 0.0001:
		var t2 := (lift - _ray_o.z) / _ray_d.z
		if t2 > 0.0:
			return _ray_o + _ray_d * t2
	return local_at(_mouse_free, lift)


## A place of the surface lit as where a held thing would go (a free place in the pan);
## Rect2() takes it off.
func mark_target(r: Rect2) -> void:
	if r.size == Vector2.ZERO:
		if _glint_on is String:
			_glint_off()
		return
	_glint_rect(r)


## The surface point (design px) under a point of this node's space.
func design_of(local: Vector3) -> Vector2:
	if surf_flat:
		return Vector2((local.x / surf_size.x + 0.5) * DESIGN.x, (local.z / surf_size.y + 0.5) * DESIGN.y)
	return Vector2((local.x / surf_size.x + 0.5) * DESIGN.x, (0.5 - local.y / surf_size.y) * DESIGN.y)


## Where the camera stands over the station (global): over the counter towards the cook,
## looking down at it at a steep angle, the top of the view left for the rail; level in
## front of a wall.
func cam_pose() -> Transform3D:
	var c := global_transform
	var toward_cook := c.basis.z.normalized()
	if surf_flat:
		var k := surf_size.x / 1.6
		var back := cam_back if cam_back > 0.0 else 0.66 * k
		var up := cam_up if cam_up > 0.0 else 1.02 * k
		var side := c.basis.x.normalized() * cam_side
		var eye := c.origin + toward_cook * back + Vector3(0, up, 0) + side
		var look := c.origin - toward_cook * (0.1 * k) + Vector3(0, cam_aim, 0) + side
		return Transform3D(Basis(), eye).looking_at(look, Vector3.UP)
	var out := cam_back if cam_back > 0.0 else surf_size.x * 0.62
	var eye2 := c.origin + toward_cook * out + Vector3(0, 0.12, 0)
	return Transform3D(Basis(), eye2).looking_at(c.origin + Vector3(0, 0.05, 0), Vector3.UP)


## The camera from where it is to `to`: one smooth, eased glide at the full frame rate
## (it went in steps, twelve a second, until the brief of 21. 10.: "choppy"). The name is
## kept for its callers.
static func step_camera(host: Node, cam: Camera3D, to: Transform3D, seconds := CAM_SEC, smooth := false) -> Tween:
	var from := cam.global_transform
	var tw := host.create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(cam):
			return
		var e: float = Tween.interpolate_value(0.0, 1.0, k, 1.0, Tween.TRANS_SINE, Tween.EASE_IN_OUT) if smooth \
				else Tween.interpolate_value(0.0, 1.0, k, 1.0, Tween.TRANS_CUBIC, Tween.EASE_OUT)
		cam.global_transform = from.interpolate_with(to, e), 0.0, 1.0, seconds)
	load("res://scripts/ui/cam_move.gd").hold(host, tw)
	return tw


## A room steps up to station `st` from `was` (the station it leaves, null none): the look
## you had there kept (Richard 24. 11.: „při přechodu mezi stanicemi mi zachovej můj úhel“),
## the camera on its way to it at that look, `seconds` long (`smooth`: eased in and out, a
## longer way). The tween back.
static func step_to(host: Node, cam: Camera3D, st: Node, was: Node, seconds := CAM_SEC, smooth := false) -> Tween:
	var keep: Array = was.call("look_angles") if was != null and is_instance_valid(was) else []
	st.call("open_station", cam, keep, seconds)
	return step_camera(host, cam, st.call("eye"), seconds, smooth)


# ── sprites at the room's pixel ──────────────────────────────────────────────

## `path` shrunk to the room's pixel: its longer side `metres` long, 91 px to the metre
## (a picture made finer is box-shrunk, never shown small at its own size; one made
## coarser keeps its pixels). The edge is hard, as Build's sprites were. Made once.
static func room_tex(path: String, metres: float) -> Texture2D:
	var long_px := maxi(1, roundi(metres * PX_PER_M))
	var key := "%s|%d" % [path, long_px]
	if _room_tex.has(key):
		return _room_tex[key]
	if not ResourceLoader.exists(path):
		_room_tex[key] = null
		return null
	var src: Texture2D = load(path)
	if src == null or DisplayServer.get_name() == "headless":
		_room_tex[key] = src
		return src
	var pixels := src.get_image()
	if pixels == null or pixels.is_empty():
		return src
	var img := pixels.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var longest := maxi(img.get_width(), img.get_height())
	if longest > long_px:
		var k := float(long_px) / float(longest)
		var w := maxi(1, roundi(img.get_width() * k))
		var h := maxi(1, roundi(img.get_height() * k))
		# Premultiplied, so the clear pixels round the edge do not darken it (the engine's own:
		# a loop of get_pixel over the whole picture here was most of a business's first
		# visit, 130-300 ms for its stations' pictures, 12. 11.; what is left runs over the
		# small one only).
		img.premultiply_alpha()
		img.resize(w, h, Image.INTERPOLATE_TRILINEAR)
		for y in h:
			for x in w:
				var c := img.get_pixel(x, y)
				if c.a < 0.45:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
				else:
					img.set_pixel(x, y, Color(minf(1.0, c.r / c.a), minf(1.0, c.g / c.a), minf(1.0, c.b / c.a), 1.0))
	var t := ImageTexture.create_from_image(img)
	_room_tex[key] = t
	return t


## The metres a picture is at the room's pixel when left at its own size.
static func own_metres(path: String) -> float:
	if not ResourceLoader.exists(path):
		return 0.1
	var t: Texture2D = load(path)
	return float(maxi(t.get_width(), t.get_height())) / PX_PER_M


## A Duke 3D sprite of `path` on the station, its longer side `metres` long: lying flat
## on the surface (`flat`) or standing up off it facing the cook. Lit by the room.
func sprite(path: String, metres: float, flat := true, parent: Node3D = null) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.double_sided = true
	s.shaded = true
	s.pixel_size = 1.0 / PX_PER_M
	if flat and surf_flat:
		s.axis = Vector3.AXIS_Y
	var tex := room_tex(path, metres * fine)
	s.texture = tex
	if tex != null:
		# Coarser than the room's pixel: keep its pixels at the size asked for.
		s.pixel_size = metres / float(maxi(tex.get_width(), tex.get_height()))
	s.set_meta("tex_key", "%s|%s" % [path, metres])
	(parent if parent != null else self).add_child(s)
	return s


## Swaps a sprite's picture (the slice going golden), at the same size.
func retex(s: Sprite3D, path: String, metres: float) -> void:
	var key := "%s|%s" % [path, metres]
	if s == null or str(s.get_meta("tex_key", "")) == key:
		return
	var tex := room_tex(path, metres * fine)
	if tex == null:
		return
	s.texture = tex
	s.pixel_size = metres / float(maxi(tex.get_width(), tex.get_height()))
	s.set_meta("tex_key", key)


## A sprite put at a surface point (one just set down is on its way there: `hop`).
func put(s: Node3D, px: Vector2, lift := 0.0) -> void:
	if s != null:
		s.position = _grip.settle(s, local_at(px, lift))


## A thing just put here: it comes from the hand that let it go, or drops from just over its
## place, and gives as it lands (station_grip.gd). `bits`: what flies as it does.
func hop(s: Node3D, bits := "") -> void:
	if s == null:
		return
	if bits == "":
		_grip.set_down(s)
		return
	_grip.set_down(s, func() -> void:
		if is_instance_valid(s):
			_burst_at(bits, s.position, Vector3.ZERO, 1.0))


## The same out of a place of its own (the glass from under the tap; this node's space).
func hop_from(s: Node3D, from: Vector3, bits := "") -> void:
	hop(s, bits)
	if s != null and from != Vector3.INF:
		(s.get_meta("hop") as Dictionary)["from"] = from


## A heavy thing on its way `k` of the way from `a` to `b` (a carton off the shelf): it starts
## slowly, goes over an arc `height` high and slows down before it is set down.
static func arc(a: Vector3, b: Vector3, k: float, height: float) -> Vector3:
	var e := k * k * (3.0 - 2.0 * k)
	return a.lerp(b, e) + Vector3(0, sin(e * PI) * height, 0)


## How a thing gives, `t` seconds after it was set down (its scale).
static func gives(t: float) -> Vector3:
	var u := t / 0.26
	if u < 0.0 or u >= 1.0:
		return Vector3.ONE
	var q := 0.12 * (1.0 - u) * (1.0 - u) * cos(u * PI * 1.6)
	return Vector3(1.0 + q * 0.6, 1.0 - q, 1.0 + q * 0.6)


# ── what lies in a row, what is turned over ─────────────────────────────────

var _rows: Dictionary = {}    # row -> how many of it lay there at the last look
var _turns: Dictionary = {}   # thing -> {side, t}
## A slice or a sausage turned over: this long in the air.
const TURN_SEC := 0.3


## A sprite's own place in its row (show_row).
func rest_at(s: Sprite3D, px: Vector2, lift: float) -> void:
	s.position = local_at(px, lift)
	s.set_meta("rest", s.position)


## `n` of a row shown at their places; a new one comes down onto its own, from the hand that
## let it go or from just over it (or out of `from`, this node's space).
func show_row(row_id: String, row: Array, n: int, from := Vector3.INF) -> void:
	var was := int(_rows.get(row_id, n))
	_rows[row_id] = n
	for i in row.size():
		var s: Sprite3D = row[i]
		s.visible = i < n
		if i >= was and i < n:
			hop_from(s, from)
		if s.visible:
			s.position = _grip.settle(s, s.get_meta("rest"))


## How far a thing on the heat is over onto its other side (0 just turned, 1 it lies). `side`:
## the one down now (-1: nothing there).
func turning(thing: String, side: int) -> float:
	var d: Dictionary = _turns.get(thing, {})
	if side < 0:
		_turns.erase(thing)
		return 1.0
	if d.is_empty():
		_turns[thing] = {"side": side, "t": -10.0}
		return 1.0
	if int(d["side"]) != side:
		d["side"] = side
		d["t"] = _t
	return clampf((_t - float(d["t"])) / TURN_SEC, 0.0, 1.0)


## Is there something at `thing` that was not at the last look (ask before turning())?
func is_new(thing: String) -> bool:
	return not _turns.has(thing)


## `s` as it goes over, `k` of the way (turning()), over an axis along its picture's height.
func roll(s: Sprite3D, k: float, height: float) -> void:
	if k >= 1.0:
		s.rotation.z = 0.0
		return
	var e := k * k * (3.0 - 2.0 * k)
	s.rotation.z = (1.0 - e) * PI
	s.position.y += sin(k * PI) * height


## Drops, grains or shreds (station_bits.gd KINDS) off a point of the surface, thrown along
## `dir` (metres a second); the other wardens see them too.
func burst(kind: String, px: Vector2, lift := 0.02, dir := Vector3.ZERO, share := 1.0) -> void:
	_burst_at(kind, local_at(px, lift), dir, share)


func _burst_at(kind: String, at: Vector3, dir := Vector3.ZERO, share := 1.0) -> void:
	_bits.burst(kind, at, dir, share)
	if not _open:
		return
	var coop = INSTANCE.coop(self)
	if coop.is_active() and building_key != "" and station != "":
		coop.send_sync("sbit", [building_key, station, kind, at, dir, share])


## The same from another warden's work here (scripts/coop/coop_camp.gd "sbit").
func coop_bits(kind: String, at: Vector3, dir: Vector3, share: float) -> void:
	if not _open and is_visible_in_tree():
		_bits.burst(kind, at, dir, clampf(share, 0.0, 3.0))


## A meter standing over something (a pixel column: frame, a green window, the fill),
## unshaded so it reads under a dim bulb. `set_meter` fills it.
func meter(w := 5, h := 16) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = 1.0 / PX_PER_M
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	s.texture = ImageTexture.create_from_image(img)
	s.set_meta("meter_img", img)
	s.set_meta("meter_sig", "")
	s.offset = Vector2(0, h * 0.5)
	add_child(s)
	return s


## A meter's fill (0..1 from the bottom), its window (zone.x..zone.y; -1 none) and colour.
func set_meter(s: Sprite3D, fill: float, zone := Vector2(-1, -1), col := RETRO_UI.C_AMBER, blink := false) -> void:
	if s == null:
		return
	var img: Image = s.get_meta("meter_img")
	var w := img.get_width()
	var h := img.get_height()
	var on := not blink or int(_t * 4.0) % 2 == 0
	# The HUD's LED segments (RETRO_UI.draw_segments): two pixels each and a gap, the
	# window to aim at lit dim green, lit ones with their one-pixel highlight.
	var segs := maxi(1, (h - 1) / 3)
	var lit := int(ceil(clampf(fill, 0.0, 1.0) * float(segs) - 0.001)) if on else 0
	var sig := "%d|%.2f|%.2f|%s" % [lit, zone.x, zone.y, col.to_html()]
	if sig == str(s.get_meta("meter_sig")):
		return
	s.set_meta("meter_sig", sig)
	img.fill(Color(0.03, 0.025, 0.02, 1.0))
	for i in segs:
		var y0 := h - 1 - (i + 1) * 3 + 1
		var mid := (float(i) + 0.5) / float(segs)
		var c := col if i < lit else (Color(0.16, 0.26, 0.12, 1.0) if zone.x >= 0.0 and mid >= zone.x and mid <= zone.y else Color(0.12, 0.11, 0.10, 1.0))
		img.fill_rect(Rect2i(1, y0, w - 2, 2), c)
		if i < lit:
			img.fill_rect(Rect2i(1, y0, w - 2, 1), col.lightened(0.35))
	(s.texture as ImageTexture).update(img)


# ── what is under the pointer ────────────────────────────────────────────────

## The pointer (in the room's viewport pixels, the camera's), each frame while open.
func point(vp_mouse: Vector2) -> void:
	_vp_mouse = vp_mouse
	_mouse = Vector2(-1, -1)
	_mouse_free = Vector2(-1, -1)
	if camera == null or not is_instance_valid(camera) or vp_mouse.x < 0.0:
		_set_hover("", "")
		_point_hand()
		return
	var inv := global_transform.affine_inverse()
	var o: Vector3 = inv * camera.project_ray_origin(vp_mouse)
	var d: Vector3 = inv.basis * camera.project_ray_normal(vp_mouse)
	_ray_o = o
	_ray_d = d
	var hit := Vector3.INF
	if surf_flat and absf(d.y) > 0.0001:
		var t := -o.y / d.y
		if t > 0.0:
			hit = o + d * t
	elif not surf_flat and absf(d.z) > 0.0001:
		var t2 := -o.z / d.z
		if t2 > 0.0:
			hit = o + d * t2
	if hit != Vector3.INF:
		_mouse_free = design_of(hit)
		if Rect2(Vector2.ZERO, DESIGN).grow(24.0).has_point(_mouse_free):
			_mouse = _mouse_free
	_find_hover()
	if _held != "":
		down_note(_mouse_free)
		_drag(_mouse_free)
	_point_hand()


## The hand after the pointer, with the tool for what is under it.
func _point_hand() -> void:
	if _hands_ui == null or not is_instance_valid(_hands_ui):
		return
	_hands_ui.set("tool", hand_tool())
	_hands_ui.set("left", hand_left())
	_hands_ui.set("on_work", _held != "" or _hover != "" or _mouse.x >= 0.0)
	var on := hand_anchor()
	var at := Vector2(-1, -1)
	if on != Vector3.INF and camera != null and is_instance_valid(camera):
		at = camera.unproject_position(to_global(on)) * _hands_ui.get_viewport().get_visible_rect().size / camera.get_viewport().get_visible_rect().size
	_hands_ui.set("anchor", at)


## Whether the left hand does it (the right one's arm would lie over what you watch).
func hand_left() -> bool:
	return false


## Where the hand is while the work has it (this node's space): on a lever it draws, round a
## bottle that pours. Vector3.INF: with the pointer.
func hand_anchor() -> Vector3:
	return Vector3.INF


func _find_hover() -> void:
	if _held != "":
		return
	var spots := _spots()
	var near := {}
	var gap := 6.0
	var central := {}
	var centre_distance := INF
	# Compute each projected box just once, keeping the nearest miss until
	# after all the exact hits on sprites, boards and surfaces.
	for i in range(spots.size() - 1, -1, -1):
		var s: Dictionary = spots[i]
		var n = s.get("node", null)
		if not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree():
			continue
		var rect := _screen_rect(n as Node3D)
		# A sprite behind the camera projects to an empty rectangle.
		# Growing that rectangle would give it a hit in the top left.
		if not rect.has_area():
			continue
		if rect.grow(2.0).has_point(_vp_mouse):
			# Equal priority goods can overlap in projection. Only the
			# stations opting in use proximity instead of stack order.
			if s.get("by_centre", false):
				var distance := rect.get_center().distance_squared_to(_vp_mouse)
				if distance < centre_distance:
					centre_distance = distance
					central = s
				continue
			if not central.is_empty():
				break
			_set_hover(str(s["id"]), str(s.get("verb", "")), n)
			return
		if _vp_mouse.x >= 0.0:
			var d := _vp_mouse.distance_to(_vp_mouse.clamp(rect.position, rect.end))
			if d < gap:
				gap = d
				near = s
	if not central.is_empty():
		_set_hover(central["id"], central.get("verb", ""), central["node"])
		return
	# A place with things standing on it (the clean mugs on their board, the dirty pile):
	# pointing at one of them is pointing at the place (playtest 1. 11.: "the mugs take no
	# click, only below them": the place is on the surface, under their feet).
	for i in range(spots.size() - 1, -1, -1):
		var s: Dictionary = spots[i]
		var on: Array = s.get("on", [])
		for k in range(on.size() - 1, -1, -1):
			var sp = on[k]
			if sp == null or not is_instance_valid(sp) or not (sp as Node3D).is_visible_in_tree():
				continue
			var area := _screen_rect(sp as Node3D)
			if area.has_area() and area.grow(2.0).has_point(_vp_mouse):
				_set_hover(str(s["id"]), str(s.get("verb", "")), sp)
				return
	if _mouse.x >= 0.0 or _vp_mouse.x >= 0.0:
		for i in range(spots.size() - 1, -1, -1):
			var s: Dictionary = spots[i]
			# ("free": a place out past this surface's picture, the next station's end of the counter.)
			if s.has("rect") and (s["rect"] as Rect2).has_point(_mouse_free if bool(s.get("free", false)) else _mouse):
				_set_hover(str(s["id"]), str(s.get("verb", "")), s["rect"])
				return
	if not near.is_empty():
		_set_hover(near["id"], near.get("verb", ""), near["node"])
		return
	_set_hover("", "")


## A node's box on the camera's picture (viewport pixels).
func _screen_rect(n: Node3D) -> Rect2:
	var box: AABB
	if n is VisualInstance3D:
		box = (n as VisualInstance3D).get_aabb()
	else:
		box = AABB(Vector3(-0.05, -0.05, -0.05), Vector3(0.1, 0.1, 0.1))
	var r := Rect2()
	var first := true
	for i in 8:
		var p: Vector3 = n.global_transform * box.get_endpoint(i)
		if camera.is_position_behind(p):
			continue
		var sp := camera.unproject_position(p)
		if first:
			r = Rect2(sp, Vector2.ZERO)
			first = false
		else:
			r = r.expand(sp)
	return r


## What was lit can go from under the pointer (a cup served, a guest gone): an `is` on it
## stops the script (84 times in one sitting at the corn stand, the log of 6. 11.).
func _forget_gone() -> void:
	if typeof(_glint_on) == TYPE_OBJECT and not is_instance_valid(_glint_on):
		_glint_on = null
	if typeof(_hint_on) == TYPE_OBJECT and not is_instance_valid(_hint_on):
		_hint_on = null


func _set_hover(id: String, verb: String, what = null) -> void:
	_forget_gone()
	_hover = id
	_hover_verb = verb
	if what == null or id == "":
		_glint_off()
		return
	if what is Sprite3D:
		_glint_sprite(what as Sprite3D)
	elif what is MeshInstance3D:
		# _glint_on may be a rect's key (a String): compare like with like.
		if not (_glint_on is MeshInstance3D and _glint_on == what):
			_glint_off()
			_glint.show_on([what])
			_glint_on = what
	elif what is Rect2:
		_glint_rect(what as Rect2)
	else:
		_glint_off()


# ── the next step, lit in its own shape (station_hud: the hint) ─────────────
# The thing to do next breathes warm, softly, in the shape of its picture (a sprite) or
# of its place on the surface (a rect); the pointer over it gives it the hover's glint.
var _hint_on = null          # the Sprite3D lit, or the rect's key
var _hint_hot: MeshInstance3D
static var _hint_mats: Dictionary = {}


func show_hint(h: Dictionary) -> void:
	_forget_gone()
	if _held != "":
		# In the hand already: its own colours, the place it goes to is lit instead.
		_hint_off()
		return
	var n = h.get("node", null)
	if n is Sprite3D and is_instance_valid(n) and (n as Sprite3D).texture != null:
		if _hint_on is Sprite3D and _hint_on == n:
			return
		_hint_off()
		if not (_glint_on is Sprite3D and _glint_on == n):
			(n as Sprite3D).material_overlay = _hint_mat((n as Sprite3D).texture)
		_hint_on = n
		return
	if h.has("rect") and not h.has("node"):
		var r: Rect2 = h["rect"]
		var key := "%s" % r
		if _hint_on is String and str(_hint_on) == key:
			return
		_hint_off()
		if _hint_hot == null:
			_hint_hot = MeshInstance3D.new()
			_hint_hot.name = "HintGlow"
			_hint_hot.set_meta("retro_skip", true)
			add_child(_hint_hot)
		var q := PlaneMesh.new() if surf_flat else QuadMesh.new()
		var size := Vector2(metres_x(r.size.x), r.size.y / DESIGN.y * surf_size.y)
		if q is PlaneMesh:
			(q as PlaneMesh).size = size
		else:
			(q as QuadMesh).size = size
		_hint_hot.mesh = q
		_hint_hot.position = local_at(r.get_center(), 0.005)
		_hint_hot.material_override = _frame_mat(size, true)
		_hint_hot.visible = true
		_hint_on = key
		return
	_hint_off()


func _hint_off() -> void:
	_forget_gone()
	if _hint_on is Sprite3D and is_instance_valid(_hint_on) and not (_glint_on is Sprite3D and _glint_on == _hint_on):
		(_hint_on as Sprite3D).material_overlay = null
	_hint_on = null
	if _hint_hot != null and is_instance_valid(_hint_hot):
		_hint_hot.visible = false


## The breathing light: the hover glint's shader, warm and soft, sparkling a little.
func _hint_mat(mask: Texture2D) -> ShaderMaterial:
	var id := "%d" % [mask.get_instance_id() if mask != null else 0]
	var m: ShaderMaterial = _hint_mats.get(id, null)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SPRITE_GLINT
		if mask == null:
			var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			img.fill(Color.WHITE)
			mask = ImageTexture.create_from_image(img)
		m.set_shader_parameter("mask", mask)
		if ResourceLoader.exists(GLINT_TEX):
			m.set_shader_parameter("glint", load(GLINT_TEX))
			m.set_shader_parameter("has_glint", true)
		m.set_shader_parameter("tint", Color(1.0, 0.72, 0.3, 1.0))
		m.set_shader_parameter("wash", 0.34)
		m.set_shader_parameter("sparkle", 0.35)
		_hint_mats[id] = m
	return m


## The things of a place lit in their own shapes (_glint_rect).
var _glint_place: Array = []


func _glint_off() -> void:
	_forget_gone()
	for sp in _glint_place:
		if is_instance_valid(sp) and _sprite_glint_mats.values().has((sp as Sprite3D).material_overlay):
			(sp as Sprite3D).material_overlay = null
	_glint_place.clear()
	if _glint_on is Sprite3D and is_instance_valid(_glint_on):
		# The pointer gone off the next step: it goes back to breathing.
		(_glint_on as Sprite3D).material_overlay = _hint_mat((_glint_on as Sprite3D).texture) if _hint_on is Sprite3D and _glint_on == _hint_on else null
	_glint_on = null
	_glint.clear()
	_hot.visible = false


func _glint_sprite(s: Sprite3D) -> void:
	if _glint_on is Sprite3D and _glint_on == s:
		return
	_glint_off()
	if s.texture == null:
		return
	s.material_overlay = _sprite_glint_mat(s.texture, 0.2)
	_glint_on = s


## The glint in the shape of a sprite's picture (one material per picture and wash: a
## station's things pointed at from across the room glow warmer, to be seen at all).
static func _sprite_glint_mat(tex: Texture2D, wash := 0.2) -> ShaderMaterial:
	var key := "%d|%.2f" % [tex.get_instance_id(), wash]
	var m: ShaderMaterial = _sprite_glint_mats.get(key, null)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SPRITE_GLINT
		m.set_shader_parameter("mask", tex)
		m.set_shader_parameter("wash", wash)
		if ResourceLoader.exists(GLINT_TEX):
			m.set_shader_parameter("glint", load(GLINT_TEX))
			m.set_shader_parameter("has_glint", true)
		_sprite_glint_mats[key] = m
	return m


## The station pointed at from across the room (service_interior._hover_things): what it
## has on show glints, so you see it takes a click (playtest 1. 11.: "clicking the bar,
## nothing lights up yellow": the tap, the bottles and the washer are sprites, and the
## room's glint only lit meshes).
var _room_glint: Array = []
const ROOM_GLINT_WASH := 0.45


func room_glint(on: bool) -> void:
	for s in _room_glint:
		if is_instance_valid(s) and (s as Sprite3D).material_overlay != null and _sprite_glint_mats.values().has((s as Sprite3D).material_overlay):
			(s as Sprite3D).material_overlay = null
	_room_glint.clear()
	if not on or _open:
		return
	for c in find_children("*", "Sprite3D", true, false):
		var s := c as Sprite3D
		if s.is_visible_in_tree() and s.texture != null and s.material_overlay == null and not s.has_meta("backdrop"):
			s.material_overlay = _sprite_glint_mat(s.texture, ROOM_GLINT_WASH)
			_room_glint.append(s)


## A place of the surface itself (a bowl, the sack): what stands there glints in its own
## shape (a rectangle round it crossed the things beside it at the corn stand: "the hovers
## clip badly", the user 4. 11.); an empty place, a quad over it. A sprite that is a part of
## the surface's own picture (water, the goulash) has the meta "backdrop" and is not lit.
func _glint_rect(r: Rect2) -> void:
	var key := "%s" % r
	if _glint_on is String and str(_glint_on) == key:
		return
	_glint_off()
	var inside: Array = []
	for c in find_children("*", "Sprite3D", true, false):
		var sp := c as Sprite3D
		if sp.is_visible_in_tree() and sp.texture != null and sp.material_overlay == null and not sp.has_meta("backdrop") and r.grow(4.0).has_point(design_of(to_local(sp.global_position))):
			inside.append(sp)
	if not inside.is_empty():
		for sp2 in inside:
			(sp2 as Sprite3D).material_overlay = _sprite_glint_mat((sp2 as Sprite3D).texture, 0.2)
		_glint_place = inside
		_glint_on = key
		return
	var q := PlaneMesh.new() if surf_flat else QuadMesh.new()
	var size := Vector2(metres_x(r.size.x), r.size.y / DESIGN.y * surf_size.y)
	if q is PlaneMesh:
		(q as PlaneMesh).size = size
	else:
		(q as QuadMesh).size = size
	_hot.mesh = q
	_hot.position = local_at(r.get_center(), 0.006)
	_hot.material_override = _frame_mat(size, false)
	_hot.visible = true
	_glint_on = key


## The light round the edge of a place that has nothing standing on it (a crate or a grate in
## the counter's own picture): a line of the room's pixels in its shape. A whole sheet of
## light over it hid what lies there.
static var _frame_mats: Dictionary = {}


static func _frame_mat(metres: Vector2, hint: bool) -> ShaderMaterial:
	var px := Vector2i(maxi(4, roundi(metres.x * PX_PER_M)), maxi(4, roundi(metres.y * PX_PER_M)))
	var key := "%s|%s" % [px, hint]
	var m: ShaderMaterial = _frame_mats.get(key, null)
	if m == null:
		var img := Image.create(px.x, px.y, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		img.fill_rect(Rect2i(Vector2i.ONE, px - Vector2i(2, 2)), Color(0, 0, 0, 0))
		m = ShaderMaterial.new()
		m.shader = SPRITE_GLINT
		m.set_shader_parameter("mask", ImageTexture.create_from_image(img))
		m.set_shader_parameter("wash", 0.6 if hint else 0.8)
		m.set_shader_parameter("sparkle", 0.0)
		m.set_shader_parameter("tint", Color(1.0, 0.72, 0.3) if hint else Color(1.0, 0.8, 0.42))
		_frame_mats[key] = m
	return m


func hovered() -> String:
	return _hover


func hover_verb() -> String:
	return _hover_verb


func holding() -> String:
	return _held


## The pointer pressed (left button) at the station: on what is under it.
func press() -> void:
	if _hover == "" or _closing_now:
		return
	_held = _hover
	_glint_off()
	_hint_off()
	_point_hand()
	if _hands_ui != null and is_instance_valid(_hands_ui):
		_hands_ui.call("act", true)
	down_begin()
	var n0 := _sfx_n
	var c := _carry_of(_held)
	if not c.is_empty():
		_carry_begin(c)
		if _sfx_n == n0:
			sfx(HAND_PICK, -14.0, randf_range(0.95, 1.08))
		return
	_press(_held)
	if _sfx_n == n0:
		_silent(_held)
		sfx(HAND_TAP, -17.0, randf_range(0.92, 1.05))


func release() -> void:
	if _held == "":
		return
	var was := _held
	_held = ""
	if _hands_ui != null and is_instance_valid(_hands_ui):
		_hands_ui.call("act", false)
	if not _carried.is_empty():
		var c := _carried
		var done := was_click() or _carry_landed(c)
		_carry_end()
		if done:
			_press(was)
			_release(was)
		else:
			# Let go somewhere it does not go: back where it was.
			sfx("res://assets/sfx/bistro/tick.mp3", -20.0, 0.75)
		return
	_release(was)


# ── open, closed ─────────────────────────────────────────────────────────────

func is_open() -> bool:
	return _open


## You stepped up to it (the room moves the camera over it, `settle` seconds: step_to), the
## look `keep` ([yaw, pitch] degrees: the station you came from) or straight at the work.
func open_station(cam: Camera3D, keep: Array = [], settle := CAM_SEC) -> void:
	camera = cam
	_entry_mouse = Vector2.INF
	_can_turn = false
	_open = true
	_coop_mine = true
	_look.reset()
	if keep.size() >= 2:
		_look.yaw_deg = float(keep[0])
		_look.pitch_deg = float(keep[1])
	_settle = settle
	_open_t = 0.0
	if building_key != "":
		last_station[building_key] = station
	_closing_now = false
	_held = ""
	_rail_seen.clear()
	for t in rail_tickets():
		_rail_seen[str(t.get("id", ""))] = true
	_make_rail()
	if _hands_ui == null or not is_instance_valid(_hands_ui):
		_hands_ui = load("res://scripts/business/station_hands.gd").new()
		_hands_ui.name = "StationHand"
		INSTANCE.screen_of(self).add_child(_hands_ui)
	_grip.prewarm()
	_bits.prewarm()
	_opened()


func _tick_look(delta: float) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var vs := camera.get_viewport().get_visible_rect().size
	var cur := Vector2(-1, -1)
	if _vp_mouse.x >= 0.0 and vs.x > 0.0 and vs.y > 0.0:
		var c := _vp_mouse / vs
		# The frame's bar lies over the room's bottom (the pointer there is the bar's): the
		# room's own bottom is the bar's top (playtest 25. 10.: "I can look up but not down").
		if hud != null:
			c.y = minf(1.0, c.y / (1.0 - BAR_SHARE))
		# An edge click can bring up a new station. Keep the tool in
		# front until the pointer moves. Keys work at once.
		if not _can_turn:
			if _entry_mouse == Vector2.INF:
				_entry_mouse = _vp_mouse
			_can_turn = _vp_mouse.distance_squared_to(_entry_mouse) >= 1.0
		# (Reaching for what lies at the picture's edge does not turn you away from it.)
		if _can_turn and holding() == "" and (_hover == "" or _look.turning()):
			cur = c
	# W A S D and the arrows turn and tip the head.
	_look.dead = LOOK_DEAD
	_look.update(delta, cur, LOOK.turn_axis(self), self)
	camera.global_transform = eye()


## The camera over the work turned by the look now (step_to goes there, the look keeps it).
func eye() -> Transform3D:
	var base := cam_pose()
	# Turned away from the work the eyes come up off the counter to the horizon (a little
	# under it), so the camp is what you see, not the grass at your feet.
	var down := asin(clampf(-base.basis.z.normalized().y, -1.0, 1.0))
	var away := smoothstep(15.0, 70.0, absf(_look.yaw_deg))
	var pitch := deg_to_rad(_look.pitch_deg) - (down + deg_to_rad(6.0)) * away
	var b := base.basis.rotated(base.basis.x.normalized(), pitch).rotated(Vector3.UP, deg_to_rad(_look.yaw_deg))
	return Transform3D(b, base.origin)


## Where the look is turned ([yaw, pitch] degrees): the next station takes it (step_to).
func look_angles() -> Array:
	return [_look.yaw_deg, _look.pitch_deg]


## You stepped away (or the room closed under you).
func close_station() -> void:
	if not _open:
		return
	release()
	_closing()
	_open = false
	# The others see what you left as you left it.
	_coop_send(true)
	_glint_off()
	_hint_off()
	_hover = ""
	_hover_verb = ""
	if _rail != null and is_instance_valid(_rail):
		_rail.queue_free()
	_rail = null
	if _hands_ui != null and is_instance_valid(_hands_ui):
		_hands_ui.queue_free()
	_hands_ui = null
	closed.emit()


func _make_rail() -> void:
	if _rail != null and is_instance_valid(_rail):
		_rail.queue_free()
	_rail = null
	if camera == null or not has_rail():
		return
	_rail = TICKET_RAIL.new()
	_rail.name = "TicketRail"
	_rail.set("tickets_of", func() -> Array: return rail_tickets())
	_rail.set("draw_ticket", Callable(self, "draw_ticket"))
	_rail.set("picked_of", func() -> String:
		var order := big_ticket()
		return str(order.id) if order.has("id") else picked_ticket())
	camera.add_child(_rail)


## The ticket on the rail under the pointer ("" none).
func rail_ticket_at(vp_mouse: Vector2) -> String:
	if _rail == null or not is_instance_valid(_rail):
		return ""
	return str(_rail.call("ticket_at", vp_mouse))


# ── saying things ────────────────────────────────────────────────────────────

func say(who: String, text: String) -> void:
	if hud != null and is_instance_valid(hud):
		hud.call("say", who, text)


## Papa's slip for an order just served, in the frame (station_hud.serve_card), and what
## flies up over the guest (`t`, their ticket): the stars, the score, the tip, the run of
## good ones (Papa's combo: from three in a row a little on top of the tip, paid here).
func score_card(v: Dictionary, what := "", t := {}) -> void:
	var ok := bool(v.get("ok", true))
	var stars := int(v.get("stars", 0))
	var run: int = load("res://scripts/business/business_runtime.gd").note_order(building_key, stars, ok)
	var v2 := v.duplicate()
	v2["combo"] = run
	if ok:
		var price := maxi(1, int(v.get("amount", 0)) - int(v.get("tip", 0)))
		var bonus := RULES_BIZ.combo_bonus(run, price)
		if bonus > 0:
			v2["bonus"] = bonus
			if CoreRoot != null and INSTANCE.core(self).actions != null:
				INSTANCE.core(self).actions.add_money(bonus)
	if hud != null and is_instance_valid(hud) and hud.has_method("serve_card"):
		hud.call("serve_card", v2, what)
	if hud != null and is_instance_valid(hud) and hud.has_method("serve_pop"):
		var g := guest_point(t) if not t.is_empty() else Vector3.INF
		var at := Vector2(-1, -1)
		if g != Vector3.INF and camera != null and is_instance_valid(camera) and not camera.is_position_behind(g + Vector3(0, 0.3, 0)):
			at = camera.unproject_position(g + Vector3(0, 0.3, 0))
		hud.call("serve_pop", v2, at, str(t.get("id", "")))


func sfx(path_or_name: String, db := -8.0, pitch := 1.0) -> void:
	var path := path_or_name
	if not path.begins_with("res://"):
		path = sfx_dir() + path_or_name + ".mp3"
	if not ResourceLoader.exists(path):
		path = path.get_basename() + ".wav"
		if not ResourceLoader.exists(path):
			return
	_sfx_n += 1
	var a: AudioStreamPlayer = _audio[_audio_i]
	_audio_i = (_audio_i + 1) % _audio.size()
	a.stream = load(path)
	a.volume_db = db
	a.pitch_scale = pitch
	a.play()
	if _open:
		_coop_sound(path, db, pitch)


## The others in the room hear your work at it too (Richard 24. 11.: what one warden sees or
## hears, the others do): the sound goes as sync "ssfx" and plays from the station there
## (coop_hear). A sound every machine makes by itself (the slot's reels off the shared spin,
## played while nobody works it) is not sent.
func _coop_sound(path: String, db: float, pitch: float) -> void:
	var coop = INSTANCE.coop(self)
	if coop.is_active() and building_key != "" and station != "":
		coop.send_sync("ssfx", [building_key, station, path, db, pitch])


## Another warden's sound at this station: from the station in the room, as loud as theirs at
## a step from it. Not while you work it (one warden a station), nor when you are not there.
var _coop_ear: Array = []
var coop_sounds_heard := 0


func coop_hear(path: String, db: float, pitch: float) -> void:
	if _open or not is_visible_in_tree() or not path.begins_with("res://") or not ResourceLoader.exists(path):
		return
	var a: AudioStreamPlayer3D = null
	for e in _coop_ear:
		if not (e as AudioStreamPlayer3D).playing:
			a = e
			break
	if a == null:
		if _coop_ear.size() >= 4:
			a = _coop_ear[0]
			_coop_ear.push_back(_coop_ear.pop_front())
		else:
			a = AudioStreamPlayer3D.new()
			a.unit_size = 2.0
			a.max_distance = 24.0
			add_child(a)
			_coop_ear.append(a)
	a.position = local_at(DESIGN * 0.5, 0.1)
	a.stream = load(path)
	a.volume_db = db
	a.pitch_scale = pitch
	a.play()
	coop_sounds_heard += 1


## A station's running sound the others in the room hear from it (the peeler's drum, the gas
## at the keg's valve, the fryer): {stream, db} now, from this machine's state and the view
## taken ({} none). The worker hears the station's own close-up loop instead.
func _room_loop() -> Dictionary:
	return {}


var _room_loop_p: AudioStreamPlayer3D


func _room_loop_play() -> void:
	var l: Dictionary = _room_loop() if is_visible_in_tree() and not _open else {}
	if l.is_empty() or l.get("stream") == null:
		if _room_loop_p != null and _room_loop_p.playing:
			_room_loop_p.stop()
		return
	if _room_loop_p == null:
		_room_loop_p = AudioStreamPlayer3D.new()
		_room_loop_p.unit_size = 2.0
		_room_loop_p.max_distance = 24.0
		add_child(_room_loop_p)
		_room_loop_p.position = local_at(DESIGN * 0.5, 0.1)
	if _room_loop_p.stream != l["stream"]:
		_room_loop_p.stream = l["stream"]
		_room_loop_p.stop()
	_room_loop_p.volume_db = float(l.get("db", -10.0))
	if not _room_loop_p.playing:
		_room_loop_p.play()


## A press with no sound of its own, once a station and spot in a run of a debug build
## (the harnesses' logs: "STATION silent press"), so the stations can be given their own.
func _silent(id: String) -> void:
	var key := "%s:%s" % [station, id]
	if OS.is_debug_build() and not _silent_seen.has(key):
		_silent_seen[key] = true
		print("STATION silent press %s" % key)


## A word or a number floating up off the surface and fading (+$9, BURNT), in the room's
## pixel, in steps.
func pop(text: String, px: Vector2, col: Color = RETRO_UI.C_AMBER_LIGHT, big := false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = RETRO_UI.FONT_BIG if big else RETRO_UI.FONT_LABEL
	l.font_size = 10 if big else 8
	l.pixel_size = 1.0 / PX_PER_M * (1.5 if big else 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	l.double_sided = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.modulate = col
	l.outline_size = 0
	l.render_priority = 10
	l.position = local_at(px, 0.12)
	add_child(l)
	_pops.append({"node": l, "t": 0.0, "from": l.position})


# ── time ─────────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_t += delta
	if _open and not get_tree().paused:
		_tick(delta)
		_open_t += delta
		# Once the room's camera has come over the station.
		if _open_t > _settle + 0.05:
			_tick_look(delta)
		if int(_t * 2.0) != int((_t - delta) * 2.0):
			_check_rail()
	for p in _pops:
		p["t"] = float(p["t"]) + delta
		var pl: Label3D = p["node"]
		if is_instance_valid(pl):
			var pk := float(p["t"]) / 1.3
			pl.position = (p["from"] as Vector3) + Vector3(0, (1.0 - pow(1.0 - minf(pk, 1.0), 2.0)) * 0.22, 0)
			pl.modulate.a = 1.0 - pk * pk
	_tick_flights(delta)
	_grip.tick()
	# At the station: the things where the state says every frame (what you hold follows
	# the pointer smoothly); for the others in the room twelve a second.
	if _open and is_visible_in_tree():
		_show()
		_carry_follow()
	# Your work to the others (co-op), ten times a second when it changed.
	if _open:
		_coop_t -= delta
		if _coop_t <= 0.0:
			_coop_t = COOP_VIEW_SEC
			_coop_send()
	if _coop_mine:
		_coop_keep -= delta
		if _coop_keep <= 0.0:
			_coop_keep = COOP_KEEP_SEC
			_coop_send(true)
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	if is_visible_in_tree() and not _open:
		_show()
		_coop_put_back()
	_room_loop_play()
	var keep: Array = []
	for p in _pops:
		var l: Label3D = p["node"]
		var k := float(p["t"]) / 1.3
		if k >= 1.0 or not is_instance_valid(l):
			if is_instance_valid(l):
				l.queue_free()
			continue
		keep.append(p)
	_pops = keep


## Twice a second at the station: a new ticket on the rail dings.
func _check_rail() -> void:
	var now := {}
	var fresh := false
	for t in rail_tickets():
		var id := str(t.get("id", ""))
		now[id] = true
		fresh = fresh or not _rail_seen.has(id)
	if fresh:
		sfx(ding_sound(), -12.0)
	_rail_seen = now


# ── for subclasses ───────────────────────────────────────────────────────────

func sfx_dir() -> String:
	return "res://assets/sfx/"


func ding_sound() -> String:
	return "order_in"


func has_rail() -> bool:
	return true


func rail_tickets() -> Array:
	return []


## The tool in your hand for what the pointer is over (or holds): station_hands.gd TOOLS.
func hand_tool() -> String:
	return "press" if _hover != "" else "open"


## The rail's picked ticket's id ("" none).
func picked_ticket() -> String:
	return ""


func press_ticket(vp_mouse: Vector2) -> bool:
	var id := rail_ticket_at(vp_mouse)
	if id.is_empty():
		return false
	if not _rail.call("press", id):
		rail_clicked(id)
	else:
		sfx("tick", -16.0, 1.12)
	return true


## A ticket on the rail was clicked.
func rail_clicked(_id: String) -> void:
	pass


const TICKET_RAIL := preload("res://scripts/business/ticket_rail.gd")
const SLIP_INK := Color8(123, 38, 21)
const SLIP_TAB := Color8(117, 48, 16)
const SLIP_GOLD := Color8(255, 213, 106)


static func _face_of(t: Dictionary) -> String:
	var member := int(t.get("member", 0))
	var who := str(t.get("name", ""))
	return who if member == 0 else who + "#%d" % member


func _mark_ticket(c: Control, t: Dictionary, pos: Vector2, big := false) -> void:
	var code := TICKET_RAIL.mark(t)
	if code.is_empty():
		if not big:
			c.draw_string(RETRO_UI.FONT_TEXT, pos + Vector2(0, 8), first_word(str(t.get("name", ""))).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 18, 8, SLIP_INK)
		return
	var selected := big or bool(t.get("picked", false))
	var hot := bool(t.get("hot", false))
	var rect := Rect2(pos, Vector2(18, 10))
	if selected or hot:
		c.draw_rect(rect, SLIP_TAB if selected else SLIP_GOLD)
	c.draw_string(RETRO_UI.FONT_TEXT, pos + Vector2(0, 8), code, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 8, SLIP_GOLD if selected else SLIP_INK)


func _edge_ticket(c: Control, t: Dictionary, size: Vector2) -> void:
	if bool(t.get("picked", false)) or bool(t.get("hot", false)):
		var col := SLIP_GOLD if bool(t.get("hot", false)) else SLIP_TAB
		c.draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), col, false, 1)


## Draws ticket `t` onto `c` (the ticket's own little picture on the rail, `size` px),
## the same in every place: the guest's face as their patience goes (FACES), their mark,
## what they want (its picture and its word: `ticket_items`), the patience bar going from
## green to red.
func draw_ticket(c: Control, t: Dictionary, size: Vector2) -> void:
	if t.is_empty():
		return
	var paper := _paper_tex()
	if paper != null:
		c.draw_texture_rect(paper, Rect2(Vector2.ZERO, size), false)
	else:
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.92, 0.88, 0.76))
	var left := clampf(float(t.get("left", 1.0)), 0.0, 1.0)
	if left < 0.2:
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.1, 0.05, 0.18))
	FACES.draw(c, Vector2(2, 2), 1, left, _face_of(t), _t)
	var f: Font = RETRO_UI.FONT_TEXT
	_mark_ticket(c, t, Vector2(13, 1))
	var items := ticket_items(t)
	if items.size() == 1:
		_ticket_pic(c, items[0], Rect2(Vector2(floorf((size.x - TICKET_PIC) * 0.5), 12.0), Vector2(TICKET_PIC, TICKET_PIC)))
	else:
		for i in mini(items.size(), 2):
			_ticket_pic(c, items[i], Rect2(Vector2(1.0 + i * 15.0, 14.0), Vector2(14, 14)))
		if items.size() > 2:
			c.draw_string(f, Vector2(size.x - 6, 29), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.2, 0.18, 0.2))
	var band := int(t.get("band", 0))
	var col: Color = [RETRO_UI.C_GREEN, RETRO_UI.C_AMBER, RETRO_UI.C_RED][clampi(band, 0, 2)]
	var bar := Rect2(3, size.y - 4, size.x - 6, 3)
	RETRO_UI.draw_segments(c, bar, left if band < 2 or int(_t * 4.0) % 2 == 0 else 0.0, 6, col)
	_edge_ticket(c, t, size)


## A rail ticket's picture of an item in `box`: its icon (`tint`), struck through in red for
## a thing not wanted (`neg`), its variant as a number in the corner (`n`: the salt, the
## dumplings, the lane, the shoe sizes): the order's word used to be a row of its own.
const TICKET_PIC := 18.0


func _ticket_pic(c: Control, item: Dictionary, box: Rect2) -> void:
	var ic: Texture2D = item.get("icon", null)
	if ic != null:
		var sc := minf(1.0, box.size.y / maxf(ic.get_width(), ic.get_height()))
		var isz := (ic.get_size() * sc).floor()
		c.draw_texture_rect(ic, Rect2(box.position + ((box.size - isz) * 0.5).floor(), isz), false, item.get("tint", Color.WHITE))
	if bool(item.get("neg", false)):
		for k in int(box.size.x) - 2:
			c.draw_rect(Rect2(box.position + Vector2(1 + k, box.size.y - 2 - k * box.size.y / box.size.x), Vector2(1, 1)), Color(0.75, 0.08, 0.05))
	var n := str(item.get("n", ""))
	if n != "":
		var f: Font = RETRO_UI.FONT_TEXT
		var w := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var nb := Rect2(Vector2(minf(box.end.x - w + 3.0, 31.0 - w - 1.0), box.end.y - 7.0), Vector2(w + 2.0, 8.0))
		c.draw_rect(nb, Color(0.16, 0.12, 0.1, 0.85))
		c.draw_string(f, Vector2(nb.position.x + 1.0, nb.end.y - 1.0), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.98, 0.94, 0.8))


## The big ticket in the frame's corner: a checklist of the order (Papa's): the guest's
## face and name, their patience, each thing wanted with a tick when it is done, a box
## while it is not, a cross in red when it is wrong (`checklist`).
func draw_big_ticket(c: Control, r: Rect2, t: Dictionary) -> void:
	var paper := _paper_tex()
	if paper != null:
		c.draw_texture_rect(paper, r, false)
	else:
		c.draw_rect(r, Color(0.92, 0.88, 0.76))
	var left := clampf(float(t.get("left", 1.0)), 0.0, 1.0)
	FACES.draw(c, r.position + Vector2(5, 6), 2, left, _face_of(t), _t)
	var nm := first_word(str(t.get("name", ""))).to_upper()
	var name_width := r.size.x - (30 if TICKET_RAIL.mark(t).is_empty() else 51)
	var fnt: Font = RETRO_UI.FONT_LABEL
	if fnt.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > name_width:
		fnt = RETRO_UI.FONT_TEXT
	c.draw_string(fnt, r.position + Vector2(27, 15), nm, HORIZONTAL_ALIGNMENT_LEFT, name_width, 8, SLIP_INK)
	_mark_ticket(c, t, Vector2(r.end.x - 22, r.position.y + 6), true)
	var items := ticket_items(t)
	if not items.is_empty():
		var ic: Texture2D = items[0].get("icon", null)
		if ic != null:
			var sc := minf(2.0, 22.0 / maxf(ic.get_width(), ic.get_height()))
			var isz := (ic.get_size() * sc).floor()
			c.draw_texture_rect(ic, Rect2(Vector2(r.end.x - isz.x - 4, r.position.y + 18), isz), false)
	var band := int(t.get("band", 0))
	var bar := Rect2(r.position.x + 27, r.position.y + 19, r.size.x - 58, 4)
	RETRO_UI.draw_segments(c, bar, left if band < 2 or int(_t * 4.0) % 2 == 0 else 0.0, 8, [RETRO_UI.C_GREEN, RETRO_UI.C_AMBER, RETRO_UI.C_RED][clampi(band, 0, 2)])
	var lines := checklist(t)
	if _pictured(lines):
		# A compact stamp in the unused strip of paper. The order and
		# picture stay readable when more than one item has the same icon.
		var complete := 0
		var fix := false
		for row in lines:
			complete += int(row.get("state") == "done")
			fix = fix or row.get("state") == "bad"
		var stamp_ink := Color8(148, 38, 19) if fix else (Color8(25, 100, 38) if complete == lines.size() else Color8(89, 61, 43))
		var stamp := Rect2(r.position + Vector2(6, 28), Vector2(25, 11))
		c.draw_rect(stamp, stamp_ink, false, 1)
		c.draw_string(RETRO_UI.FONT_TEXT, stamp.position + Vector2(0, 9), "%d/%d" % [complete, lines.size()], HORIZONTAL_ALIGNMENT_CENTER, stamp.size.x, 8, stamp_ink)
		for j in 7:
			c.draw_rect(Rect2(stamp.end.x + 3 + j * 4, stamp.position.y + 5, 2, 1), stamp_ink)
		_draw_checklist_pictures(c, Rect2(r.position.x + 4, r.position.y + CHECK_TOP, r.size.x - 8, r.end.y - r.position.y - CHECK_TOP - 2), lines)
		return
	var ink := Color(0.16, 0.12, 0.1)
	var ok := Color(0.1, 0.45, 0.12)
	var bad := Color(0.62, 0.08, 0.05)
	var y := r.position.y + 44
	var f: Font = RETRO_UI.FONT_TEXT
	for line in lines:
		if y > r.end.y - 6:
			break
		var st := str(line.get("state", "todo"))
		var box := Rect2(r.position.x + 6, y - 7, 7, 7)
		var col := ok if st == "done" else (bad if st == "bad" else ink)
		c.draw_rect(box, Color(1, 1, 1, 0.35))
		c.draw_rect(box, col, false, 1.0)
		if st == "done":
			# The tick, in pixels.
			for pxy in [Vector2(1, 3), Vector2(2, 4), Vector2(3, 5), Vector2(4, 4), Vector2(5, 3), Vector2(5, 2), Vector2(6, 1)]:
				c.draw_rect(Rect2(box.position + pxy, Vector2.ONE), ok)
		elif st == "bad":
			for i in 5:
				c.draw_rect(Rect2(box.position + Vector2(1 + i, 1 + i), Vector2.ONE), bad)
				c.draw_rect(Rect2(box.position + Vector2(5 - i, 1 + i), Vector2.ONE), bad)
		c.draw_string(f, Vector2(r.position.x + 17, y), tr(str(line.get("text", ""))).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 8, col)
		y += 12


## The order's checklist as pictures (12. 11.: "A CLEAN MUG / BEER TO THE LINE / UP TO
## THE RIM" was a set of instructions on the paper; the room's card went to pictures the same
## day): a picture a thing wanted, four a row; done, it greys and gets the tick; wrong, a red
## cross over it; a count in its corner (n); a thing that must not be (neg: nothing spilt)
## struck through in red, its cell red when it happened.
const CHECK_CELL := 19.0
const CHECK_GAP := 2.0
## Under the face, the patience and the order's own picture at the top right.
const CHECK_TOP := 44.0


static func _pictured(lines: Array) -> bool:
	return not lines.is_empty() and lines.all(func(l) -> bool: return l.get("icon", null) is Texture2D)


## How tall the big ticket wants to be (`width` wide, `full` its height with lines of
## words): pictured, as tall as its rows (the paper hung half empty over the view).
func big_ticket_height(t: Dictionary, width: float, full: float) -> float:
	var lines := checklist(t) if not t.is_empty() else []
	if not _pictured(lines):
		return full
	var per_row := maxi(1, int((width - 8.0 + CHECK_GAP) / (CHECK_CELL + CHECK_GAP)))
	var rows := int(ceil(float(lines.size()) / float(per_row)))
	return minf(full, CHECK_TOP + rows * (CHECK_CELL + CHECK_GAP) + 2.0)
const TICK_PX := [Vector2(0, 3), Vector2(1, 4), Vector2(2, 5), Vector2(3, 4), Vector2(4, 3), Vector2(5, 2), Vector2(6, 1), Vector2(7, 0)]


func _draw_checklist_pictures(c: Control, area: Rect2, lines: Array) -> void:
	var ok := Color(0.1, 0.5, 0.12)
	var bad := Color(0.7, 0.08, 0.05)
	var per_row := maxi(1, int((area.size.x + CHECK_GAP) / (CHECK_CELL + CHECK_GAP)))
	var row_w := per_row * CHECK_CELL + (per_row - 1) * CHECK_GAP
	for i in lines.size():
		var line: Dictionary = lines[i]
		var at := area.position + Vector2(floorf((area.size.x - row_w) * 0.5) + (i % per_row) * (CHECK_CELL + CHECK_GAP), (i / per_row) * (CHECK_CELL + CHECK_GAP))
		if at.y + CHECK_CELL > area.end.y:
			break
		var cell := Rect2(at, Vector2(CHECK_CELL, CHECK_CELL))
		var st := str(line.get("state", "todo"))
		c.draw_rect(cell, Color(0.7, 0.1, 0.05, 0.25) if st == "bad" else Color(0, 0, 0, 0.07))
		var ic: Texture2D = line["icon"]
		var sc := minf(1.0, (CHECK_CELL - 2.0) / maxf(ic.get_width(), ic.get_height()))
		var isz := (ic.get_size() * sc).floor()
		var tint: Color = line.get("tint", Color.WHITE)
		c.draw_texture_rect(ic, Rect2(at + ((cell.size - isz) * 0.5).floor(), isz), false, tint * (Color(0.45, 0.45, 0.45) if st == "done" else Color.WHITE))
		if bool(line.get("neg", false)):
			for k in int(CHECK_CELL) - 4:
				c.draw_rect(Rect2(at + Vector2(2 + k, CHECK_CELL - 3 - k), Vector2(2, 1)), bad)
		var n := str(line.get("n", ""))
		if n != "":
			var f: Font = RETRO_UI.FONT_TEXT
			var w := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var nb := Rect2(cell.end - Vector2(w + 2, 8), Vector2(w + 2, 8))
			c.draw_rect(nb, Color(0.94, 0.9, 0.78, 0.9))
			c.draw_string(f, Vector2(nb.position.x + 1, nb.end.y - 1), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, bad if st == "bad" else Color(0.16, 0.12, 0.1))
		if st == "done":
			# (Over the number in the corner it hid it: then at the top.)
			var tick_at := Vector2(CHECK_CELL - 10, 1) if n != "" else Vector2(CHECK_CELL - 10, CHECK_CELL - 8)
			for p in TICK_PX:
				c.draw_rect(Rect2(at + tick_at + p, Vector2(2, 2)), ok)
		elif st == "bad" and not bool(line.get("neg", false)):
			for k in int(CHECK_CELL) - 6:
				c.draw_rect(Rect2(at + Vector2(3 + k, 3 + k), Vector2(2, 2)), bad)
				c.draw_rect(Rect2(at + Vector2(CHECK_CELL - 5 - k, 3 + k), Vector2(2, 2)), bad)


## A picture for a checklist (or anything a station draws on the paper), read once.
static var _pics: Dictionary = {}


static func pic(path: String) -> Texture2D:
	if not _pics.has(path):
		_pics[path] = load(path) if ResourceLoader.exists(path) else null
	return _pics[path]


func _paper_tex() -> Texture2D:
	if not _room_tex.has("#paper"):
		var p := "res://assets/textury/bistro/ticket.png"
		_room_tex["#paper"] = load(p) if ResourceLoader.exists(p) else null
	return _room_tex["#paper"]


static func first_word(full: String) -> String:
	var p := full.split(" ")
	return p[0] if p.size() > 0 else full


## The patience of a ticket as the frame wants it: `age` of `gone` game minutes, the
## band's edges at `ok` and `late` -> {left, band}.
static func patience(age: float, gone: float, ok: float, late: float) -> Dictionary:
	var band := 0 if age < ok else (1 if age < late else 2)
	return {"left": 1.0 - clampf(age / maxf(1.0, gone), 0.0, 1.0), "band": band}


## What an order is, for its ticket: [{icon, n (its variant, a number on the picture),
## tint, neg}].
func ticket_items(_t: Dictionary) -> Array:
	return []


## The big ticket's lines: [{text, state}] (+ icon: a Texture2D, n: a count, neg: a thing
## that must not be, tint: the icon's colour): with an icon on every line it is drawn as
## pictures.
func checklist(_t: Dictionary) -> Array:
	return []


## SERVE lit: something made and ready to hand over.
func serve_ready() -> bool:
	return false


## SERVE pressed (Space, Enter, the button).
func serve_now() -> void:
	pass


## What is best to do here now ({} nothing).
func next_hint() -> Dictionary:
	return {}


## Something waits at this station (1) or burns (2), for its tab.
func alert() -> int:
	return 0


## Where the guest of ticket `t` is (global), INF when not known.
func guest_point(_t: Dictionary) -> Vector3:
	return Vector3.INF


## A hint's place on the camera's picture (the room's viewport px), Rect2() none.
func hint_view_rect(h: Dictionary) -> Rect2:
	if camera == null or not is_instance_valid(camera):
		return Rect2()
	var n = h.get("node", null)
	if n is Node3D and is_instance_valid(n) and (n as Node3D).is_visible_in_tree():
		return _screen_rect(n as Node3D)
	if h.has("rect"):
		var rr: Rect2 = h["rect"]
		var out := Rect2()
		var first := true
		for corner in [rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)]:
			var g: Vector3 = global_transform * local_at(corner, 0.01)
			if camera.is_position_behind(g):
				continue
			var sp := camera.unproject_position(g)
			if first:
				out = Rect2(sp, Vector2.ZERO)
				first = false
			else:
				out = out.expand(sp)
		return out
	return Rect2()


## A point of the surface on the camera's picture (viewport px).
func view_point(px: Vector2, lift := 0.0) -> Vector2:
	if camera == null or not is_instance_valid(camera):
		return Vector2(-1, -1)
	return camera.unproject_position(global_transform * local_at(px, lift))


# ── things flying (a cob over the counter, a coin to the till) ──────────────

var _flights: Array = []


## A copy of `path`'s picture flies from `from` (this node's space) to `to` (global) along
## an arc, smoothly, and is gone (the brief: "trays and coins fly in an arc").
func fly(path: String, metres: float, from: Vector3, to: Vector3, seconds := 0.45, arc := 0.25) -> void:
	if to == Vector3.INF:
		return
	var s := sprite(path, metres, false)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.render_priority = 6
	s.position = from
	_flights.append({"node": s, "from": global_transform * from, "to": to, "t": 0.0, "sec": seconds, "arc": arc})


func _tick_flights(delta: float) -> void:
	if _flights.is_empty():
		return
	var keep: Array = []
	for f in _flights:
		var n: Sprite3D = f["node"]
		if not is_instance_valid(n):
			continue
		f["t"] = float(f["t"]) + delta
		var k := clampf(float(f["t"]) / float(f["sec"]), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 2.0)
		var p: Vector3 = (f["from"] as Vector3).lerp(f["to"] as Vector3, e) + Vector3(0, sin(k * PI) * float(f["arc"]), 0)
		n.global_position = p
		if k >= 1.0:
			n.queue_free()
		else:
			keep.append(f)
	_flights = keep


func big_ticket() -> Dictionary:
	return {}



## The counts under SERVE as pictures with their numbers (12. 11.: "CRATE 18  BOWL 0
## BUTTER 29" was a line of words): [{icon: Texture2D, n: a number or "a/b", warn: red}].
## Empty: bar_text's words (a game's score, nothing to count).
func bar_counts() -> Array:
	return []


func bar_text() -> String:
	return ""


func _build() -> void:
	pass


func _show() -> void:
	pass


func _spots() -> Array:
	return []


func _press(_id: String) -> void:
	pass


func _release(_id: String) -> void:
	pass


func _drag(_at: Vector2) -> void:
	pass


func _key(_e: InputEventKey) -> void:
	pass


func key(e: InputEventKey) -> void:
	_key(e)


func _tick(_delta: float) -> void:
	pass


func _opened() -> void:
	pass


func _closing() -> void:
	pass


# ── debug (the shot drivers) ─────────────────────────────────────────────────

## The mouse onto a point of the surface (design px), `lift` metres over it: the hand
## and the glint follow it as they would the player's.
func debug_mouse_to(px: Vector2, lift := 0.0) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var g: Vector3 = global_transform * local_at(px, lift)
	var sp := camera.unproject_position(g)
	var vsize := camera.get_viewport().get_visible_rect().size
	var win := get_tree().root.get_visible_rect().size
	debug_mouse = sp / vsize * win
	get_tree().root.warp_mouse(debug_mouse)


## The pointer at a share of the window (0..1 across and down): the look's bands, the peek.
func debug_mouse_at(share: Vector2) -> void:
	debug_mouse = share * get_tree().root.get_visible_rect().size
	get_tree().root.warp_mouse(debug_mouse)


## Back to the real pointer.
func debug_mouse_free() -> void:
	debug_mouse = Vector2(-1, -1)
