extends RefCounted

## How a thing at a station moves in the hand and comes to rest (Richard 22. 12.: every
## minigame "na next level"; before it a carried thing jumped to the pointer and lay down
## with no more than a tick). One for every place, held by business/station3d.gd:
##   follow()  the thing on its way to the hand from where it lay, then after the hand on a
##             spring: it lags a hair and leans back from the way it goes; its shadow on the
##             surface under it says how high it is
##   set_down()  marks a thing just put somewhere (station3d.hop): it goes there from the hand
##             that let it go (or drops from just over it), and gives as it lands
##   settle()  where it is meanwhile (station3d.put asks it for every thing it puts)
## Everything is in the station's own space, metres and seconds of its clock (`_t`).

## The spring: how fast it answers (Hz), how it dies away (1: no overshoot).
const HZ := 8.0
const ZETA := 0.78
## A lean a metre a second (radians), and the most of it.
const LEAN := 0.22
const LEAN_MAX := 0.3
## A thing let go this long ago still starts from the hand.
const FRESH := 0.14
const SQUASH_SEC := 0.17
const SQUASH := 0.24
const DROP := 0.045

var _st: Node3D
## instance id -> {pos, vel, t, turn (its own rotation), lean}
var _held: Dictionary = {}
var _last_at := Vector3.ZERO
var _last_t := -10.0
var _shadow: MeshInstance3D
var _shadow_t := -10.0


func _init(station: Node3D) -> void:
	_st = station


func _now() -> float:
	return float(_st.get("_t"))


## `s` after the hand at `to`; `weight` 1 a cob, 2 a full mug. `from`: where it lay.
func follow(s: Node3D, to: Vector3, from: Vector3, weight := 1.0) -> void:
	if s == null or not is_instance_valid(s):
		return
	var now := _now()
	var id := s.get_instance_id()
	var h: Dictionary = _held.get(id, {})
	if h.is_empty() or now - float(h["t"]) > 0.1:
		h = {"pos": from, "vel": Vector3.ZERO, "t": now, "turn": s.get_meta("grip_turn", s.rotation), "lean": Vector2.ZERO}
		s.set_meta("grip_turn", h["turn"])
		s.remove_meta("hop")
		s.scale = Vector3.ONE
		_held[id] = h
	var left := minf(now - float(h["t"]), 0.1)
	h["t"] = now
	var w := TAU * HZ / maxf(0.2, weight)
	var pos: Vector3 = h["pos"]
	var vel: Vector3 = h["vel"]
	# In short steps: the same at thirty frames a second as at a hundred and forty.
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		left -= dt
		vel += ((to - pos) * w * w - vel * 2.0 * ZETA * w) * dt
		pos += vel * dt
		var lean: Vector2 = h["lean"]
		h["lean"] = lean.lerp(Vector2(vel.x, vel.z) * LEAN * weight, 1.0 - exp(-18.0 * dt))
	h["pos"] = pos
	h["vel"] = vel
	s.position = pos
	s.rotation = (h["turn"] as Vector3) + _lean_of(s, h["lean"])
	_last_at = pos
	_last_t = now
	_put_shadow(s, pos)


## A second picture of the same thing (what a cup is filled with) right on the first.
static func along(s: Node3D, with: Node3D, off := Vector3.ZERO) -> void:
	if not s.has_meta("grip_turn"):
		s.set_meta("grip_turn", s.rotation)
	s.position = with.position + off
	s.rotation = with.rotation


func _lean_of(s: Node3D, lean: Vector2) -> Vector3:
	var x := clampf(lean.x, -LEAN_MAX, LEAN_MAX)
	var sp := s as Sprite3D
	if sp == null:
		return Vector3(0, 0, -x)
	if sp.axis == Vector3.AXIS_Y:
		return Vector3(clampf(lean.y, -LEAN_MAX, LEAN_MAX), 0, -x)
	# Held by its foot its head stays behind; held by the middle, what hangs under the hand.
	return Vector3(0, 0, x if sp.offset.y > 0.0 else -x)


## `s` is put somewhere now. `on_land`: called once as it touches down.
func set_down(s: Node3D, on_land := Callable()) -> void:
	var now := _now()
	var d := {"t": now, "from": Vector3.INF, "land": on_land}
	if now - _last_t < FRESH:
		d["from"] = _last_at
	s.set_meta("hop", d)


## Where the hand let the last thing go, if it was just now; else `rest`.
func last_from(rest: Vector3) -> Vector3:
	return _last_at if _now() - _last_t < FRESH else rest


## Where `s` is, its place being `to`.
func settle(s: Node3D, to: Vector3) -> Vector3:
	if s.has_meta("grip_turn") and not _in_hand(s):
		s.rotation = s.get_meta("grip_turn")
		s.remove_meta("grip_turn")
	if not s.has_meta("hop"):
		return to
	var d: Dictionary = s.get_meta("hop")
	var from: Vector3 = d["from"]
	if from == Vector3.INF:
		from = to + Vector3(0, DROP, 0)
	var way := from.distance_to(to)
	var sec := clampf(0.06 + way * 0.3, 0.07, 0.22)
	var t := _now() - float(d["t"])
	if t < 0.0:
		s.remove_meta("hop")
		return to
	if t < sec:
		var k := t / sec
		var flat := from.lerp(to, 1.0 - (1.0 - k) * (1.0 - k))
		# Down like a thing that falls, over a low arc when it has a way to go.
		return Vector3(flat.x, lerpf(from.y, to.y, k * k) + sin(k * PI) * minf(0.09, way * 0.22), flat.z)
	if d.has("land"):
		var land: Callable = d["land"]
		d.erase("land")
		if land.is_valid():
			land.call()
	var u := (t - sec) / SQUASH_SEC
	if u >= 1.0:
		s.scale = Vector3.ONE
		s.remove_meta("hop")
		return to
	var q := SQUASH * (1.0 - u) * (1.0 - u) * cos(u * PI * 1.6)
	var lies := absf(sin(s.rotation.z)) > 0.7
	var sp := s as Sprite3D
	if sp != null and sp.axis == Vector3.AXIS_Y:
		s.scale = Vector3(1.0 + q * 0.35, 1.0, 1.0 + q * 0.35)
	else:
		s.scale = Vector3(1.0 - q, 1.0 + q * 0.5, 1.0) if lies else Vector3(1.0 + q * 0.5, 1.0 - q, 1.0)
	return to


func _in_hand(s: Node3D) -> bool:
	var h: Dictionary = _held.get(s.get_instance_id(), {})
	return not h.is_empty() and _now() - float(h["t"]) < 0.05


## Once a frame: what is no longer carried forgotten, the shadow gone with it.
func tick() -> void:
	var now := _now()
	for id in _held.keys():
		if now - float(_held[id]["t"]) > 0.3:
			_held.erase(id)
	if _shadow != null and _shadow.visible and now - _shadow_t > 0.02:
		_shadow.visible = false


## The shadow under a carried thing, on the work's surface (a counter's, not a wall's).
func _put_shadow(s: Node3D, at: Vector3) -> void:
	var sp := s as Sprite3D
	var size: Vector2 = _st.get("surf_size")
	if sp == null or sp.texture == null or not bool(_st.get("surf_flat")) or at.y < 0.012 \
			or absf(at.x) > size.x * 0.5 or absf(at.z) > size.y * 0.5:
		return
	if _shadow == null:
		_make_shadow()
	var px := sp.pixel_size
	var w := float(sp.texture.get_width()) * px
	var h := float(sp.texture.get_height()) * px
	if absf(sin(s.rotation.z)) > 0.7:
		var was := w
		w = h
		h = was
	var deep := h if sp.axis == Vector3.AXIS_Y else maxf(0.03, minf(w, h) * 0.8)
	_shadow.position = Vector3(at.x, 0.008, at.z)
	_shadow.scale = Vector3(w, 1.0, deep)
	_shadow.visible = true
	_shadow_t = _now()


func _make_shadow() -> void:
	_shadow = MeshInstance3D.new()
	_shadow.name = "GripShadow"
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	_shadow.mesh = q
	# A soft-edged oval in two of Build's see-through steps.
	var img := Image.create(16, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 16:
			var r := Vector2((x + 0.5) / 8.0 - 1.0, (y + 0.5) / 4.0 - 1.0).length()
			img.set_pixel(x, y, Color(0, 0, 0, 0.5 if r < 0.68 else (0.25 if r < 1.0 else 0.0)))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow.material_override = m
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.set_meta("retro_skip", true)
	_st.add_child(_shadow)


## Drawn once out of the way as a station opens, so the first thing picked up does not wait
## for it.
func prewarm() -> void:
	if _shadow == null and bool(_st.get("surf_flat")):
		_make_shadow()
		_shadow.scale = Vector3(0.001, 1.0, 0.001)
		_shadow_t = _now() + 0.1
