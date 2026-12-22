extends Node3D

## The weather on the ground round you, outdoors (the camp, the road, Lesna):
##   - rain: puddles gather where you are (they grow the longer it rains and dry up after,
##     slowly), rings spread on them as the drops hit, in steps;
##   - after the rain, while it is still wet: drops fall off the eaves of the buildings near
##     you and the branches of the trees, a crown where each lands (Grok world/water_drop.png,
##     world/rain_splash.png), fewer as it dries (world_sounds.gd has their sound);
##   - night, the morning and fog: low mist lies along the ground and creeps with the wind,
##     thicker in the small hours, the most at first light (in the hollows, over the lake),
##     gone by half past eight, and in the fog all day: banks of it (Grok world/mist_bank.png,
##     see-through in four steps like Blood's smoke) in the fog's colour for the hour;
## The puddle and the rings on it are Grok pictures (world/puddle_still.png: the Grok
## puddle calmed, tools/artgen/puddle_still.py; world/rain_ring.png). Each lies on the
## ground under it, found by a ray at its middle and round its rim (on a path, on the
## path's top), tipped with it, never on a slope (playtest 25. 10.: they cut into the
## ground and the paths and looked like oil). Not while you are in a room. Made by
## InteriorManager.setup() in the camp's world, like sky_life.gd and wind_life.gd.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const FPS := 12.0
const PUDDLES := 26
## The ground's cells for puddles (m): each has its own place for one, the same every time.
const PUDDLE_CELL := 8.0
const MIST := 18
const RADIUS := 22.0
const MIST_TEX := "res://assets/textury/world/mist_bank.png"
## The picture's rows: a bank stands on its thin last ones. Sunk to its thick middle the
## ground cut it off in a hard line, plain to see by night.
const MIST_ROWS := 26.0
## A raindrop's ripple, four frames of 16 px side by side (tools/artgen/light_sprites.py).
const RING_TEX := "res://assets/textury/world/rain_ring.png"
const DROP_TEX := "res://assets/textury/world/water_drop.png"
const SPLASH_TEX := "res://assets/textury/world/rain_splash.png"
const DRIPS := 24
## Above the highest ground under a puddle (m), and pulled toward the eye a little more
## (retro_materials: a share of its distance) for the bumps between the rays.
const PUDDLE_LIFT := 0.018
const PUDDLE_PULL := 0.006
## Steeper than this between its rim's rays (m) and no puddle forms there.
const PUDDLE_SLOPE := 0.16
## The path's top over its cell (building_manager.PATH_MESH_Y_OFFSET), the grass's over
## the ground's collision (world_generator: the grass overlay).
const PATH_TOP := 0.06
const GRASS_TOP := 0.032

var player_getter: Callable
var indoors: Callable
var weather_getter: Callable
## Callable() -> float: the hour.
var hour_getter: Callable

var _rng := RandomNumberGenerator.new()
var _puddles: Array = []         # {mesh, mat, size, rings: [Sprite3D]}
var _wet := 0.0                  # 0 dry .. 1 soaked
## Ice on the puddles: once the snow lies, and on the cold nights and mornings of the last
## third of the autumn. Pale, the sky's light in it, no splash when you step on it.
var _frozen := false
const ICE := Color(0.84, 0.9, 0.97)
var _mist: Array = []            # {sprite, off: Vector3, drift}
var _mist_amount := 0.0
var _mist_centre := Vector3.INF
var _ring_frames: Array = []     # the ripple's frames: regions of RING_TEX
var _ring_tex: Texture2D
var _acc := 0.0
var _t := 0.0
var _anchor := Vector3.INF
var _rain := 0.0
var _drips: Array = []           # {drop: Sprite3D, crown: Sprite3D, v, t (crown frames left)}
var _drip_t := 1.0               # the next drop off a tree
var _drip_eaves: Dictionary = {} # building id -> {pts: [Vector3], t: [float]}: the eaves near you
var _drip_scan := 0.0


func _ready() -> void:
	name = "GroundLife"
	_rng.randomize()
	var puddle_tex := _puddle_texture()
	_ring_tex = load(RING_TEX) if ResourceLoader.exists(RING_TEX) else null
	for i in 4:
		_ring_frames.append(Rect2(i * 16, 0, 16, 16))
	for i in PUDDLES:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.orientation = PlaneMesh.FACE_Y
		var s := _rng.randf_range(0.7, 2.2)
		q.size = Vector2(s, s * _rng.randf_range(0.5, 0.8))
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_texture = puddle_tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.roughness = 0.45
		m.metallic_specular = 0.25
		# The sky in it: the water shows the light of the sky over it (lit only by the rain's
		# dull light it was as dark as the wet grass and did not read), set every step.
		m.emission_enabled = true
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_texture = puddle_tex
		m.emission_energy_multiplier = 0.0
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("retro_pull", PUDDLE_PULL)
		mi.visible = false
		add_child(mi)
		var rings: Array = []
		for k in 2:
			var r := Sprite3D.new()
			r.axis = Vector3.AXIS_Y
			r.texture = _ring_tex
			r.region_enabled = true
			r.region_rect = _ring_frames[0]
			r.pixel_size = 0.03
			r.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			r.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			r.shaded = true
			r.visible = false
			add_child(r)
			rings.append({"sprite": r, "t": _rng.randf() * 0.6})
		_puddles.append({"mesh": mi, "size": s, "rings": rings, "spot": Vector3.ZERO, "yaw": _rng.randf() * TAU, "basis": Basis(), "ok": false})
	var drop_tex: Texture2D = load(DROP_TEX) if ResourceLoader.exists(DROP_TEX) else null
	var crown_tex: Texture2D = load(SPLASH_TEX) if ResourceLoader.exists(SPLASH_TEX) else null
	for i in DRIPS:
		var dr := Sprite3D.new()
		dr.texture = drop_tex
		dr.pixel_size = 0.0075
		dr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		dr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		dr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		# (Lit as the world is: they shone in the dark, the user 4. 11.)
		dr.shaded = true
		dr.visible = false
		add_child(dr)
		var cr := Sprite3D.new()
		cr.texture = crown_tex
		cr.pixel_size = 0.014
		cr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		cr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		cr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		cr.shaded = true
		cr.offset = Vector2(0, 5)
		cr.visible = false
		add_child(cr)
		_drips.append({"drop": dr, "crown": cr, "v": 0.0, "t": 0, "live": false})
	# Boot prints in the snow (scripts/ambient/snow_prints.gd).
	var prints = load("res://scripts/ambient/snow_prints.gd").new()
	prints.player_getter = player_getter
	add_child(prints)
	var mist_tex := _mist_texture()
	for i in MIST:
		var sp := Sprite3D.new()
		sp.texture = mist_tex
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.transparent = true
		sp.shaded = false
		sp.pixel_size = _rng.randf_range(0.11, 0.16)
		sp.visible = false
		sp.scale.y = 0.45
		sp.modulate = Color(0.75, 0.78, 0.82, 0.0)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sp)
		var ang := _rng.randf() * TAU
		var d := _rng.randf_range(12.0, 36.0)
		_mist.append({"sprite": sp, "off": Vector3(cos(ang) * d, 0, sin(ang) * d), "drift": _rng.randf_range(0.2, 0.6)})


# ── pixel art ────────────────────────────────────────────────────────────────

## The puddle (Grok, assets/textury/world/puddle.png); the old pixel one if it is missing.
func _puddle_texture() -> Texture2D:
	for path in ["res://assets/textury/world/puddle_still.png", "res://assets/textury/world/puddle.png"]:
		if ResourceLoader.exists(path):
			return load(path)
	var w := 32
	var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var d := Vector2((x - w * 0.5 + 0.5) / (w * 0.5), (y - h * 0.5 + 0.5) / (h * 0.5))
			var wob := 0.86 + 0.14 * sin(atan2(d.y, d.x) * 3.0 + 1.3) * cos(atan2(d.y, d.x) * 2.0)
			if d.length() < wob:
				var edge := d.length() > wob - 0.16
				var c := Color(0.09, 0.1, 0.11) if not edge else Color(0.17, 0.15, 0.12)
				# The sky caught in it, in streaks.
				if not edge and (y % 5 == 1) and (x + y) % 7 < 3:
					c = Color(0.26, 0.29, 0.32)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## A long low bank of mist (Grok `spr_mist_bank`, tools/artgen/light_sprites.py: white,
## see-through in four steps as Blood's translucent sprites; it was drawn here in code).
func _mist_texture() -> Texture2D:
	return load(MIST_TEX) if ResourceLoader.exists(MIST_TEX) else null


## The puddles lie in the world: the cells round you each have theirs, a puddle that falls
## out of reach goes to a cell coming into reach at the far edge. (They formed anew round you
## every few steps, gone from behind you and up before your feet: the user 4. 11.)
func _keep_puddles(centre: Vector3) -> void:
	var here := Vector2i(floori(centre.x / PUDDLE_CELL), floori(centre.z / PUDDLE_CELL))
	var reach := int(ceil(RADIUS / PUDDLE_CELL))
	var want: Array = []
	var inside := {}
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var c := here + Vector2i(dx, dz)
			var d := Vector2((float(c.x) + 0.5) * PUDDLE_CELL - centre.x, (float(c.y) + 0.5) * PUDDLE_CELL - centre.z).length()
			if d <= RADIUS:
				want.append([d, c])
				inside[c] = true
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var free: Array = []
	var taken := {}
	for pd in _puddles:
		if pd.has("cell") and inside.has(pd["cell"]):
			taken[pd["cell"]] = true
		else:
			pd.erase("cell")
			pd["ok"] = false
			free.append(pd)
	for w in want:
		if free.is_empty():
			break
		if taken.has(w[1]):
			continue
		var pd: Dictionary = free.pop_back()
		pd["cell"] = w[1]
		_lay_puddle(pd, w[1], centre.y)


## The puddle of `cell`, lying on the ground there: a few tries (the same each time) for a
## place flat enough, else it has none.
func _lay_puddle(pd: Dictionary, cell: Vector2i, y0: float) -> void:
	pd["ok"] = false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell)
	pd["share"] = rng.randf()
	var space := get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() != null else null
	var me: Node3D = player_getter.call() if player_getter.is_valid() else null
	var r := float(pd["size"]) * 0.45
	var yaw := float(pd["yaw"])
	for attempt in 4:
		var at := Vector3((float(cell.x) + rng.randf_range(0.12, 0.88)) * PUDDLE_CELL, y0, (float(cell.y) + rng.randf_range(0.12, 0.88)) * PUDDLE_CELL)
		if space == null:
			pd["spot"] = Vector3(at.x, 0.045, at.z)
			pd["basis"] = Basis(Vector3.UP, yaw)
			pd["ok"] = true
			return
		var pts: Array = [Vector3.ZERO]
		for k in 4:
			var a := yaw + float(k) * PI * 0.5
			pts.append(Vector3(cos(a), 0.0, sin(a)) * r * (1.0 if k % 2 == 0 else 0.65))
		var ys: Array = []
		var top := -INF
		for o in pts:
			var y := _ground_y(space, at + (o as Vector3), me)
			if is_nan(y):
				break
			ys.append(y)
			top = maxf(top, y)
		if ys.size() < pts.size():
			continue
		var low: float = ys.min()
		if top - low > PUDDLE_SLOPE:
			continue
		# Tipped with the ground: its slope along the two rays across it.
		var dx := (float(ys[1]) - float(ys[3])) / (2.0 * r)
		var dz := (float(ys[2]) - float(ys[4])) / (2.0 * r * 0.65)
		var ax := Vector3(cos(yaw), 0.0, sin(yaw))
		var az := Vector3(cos(yaw + PI * 0.5), 0.0, sin(yaw + PI * 0.5))
		var up := (Vector3.UP - ax * dx - az * dz).normalized()
		var b := Basis(Vector3.UP, yaw)
		var tilt := Vector3.UP.cross(up)
		if tilt.length() > 0.0001:
			b = Basis(tilt.normalized(), Vector3.UP.angle_to(up)) * b
		pd["basis"] = b
		pd["spot"] = Vector3(at.x, float(ys[0]) + (top - float(ys[0])) * 0.5 + PUDDLE_LIFT, at.z)
		pd["ok"] = true
		return


## The ground's height under `p` (NAN if there is none): the ray's hit, or a path's top
## (the path is a flat board over its cell, with nothing to hit).
func _ground_y(space: PhysicsDirectSpaceState3D, p: Vector3, me: Node3D) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 6.0)
	q.collision_mask = 1
	if me is CollisionObject3D:
		q.exclude = [(me as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return NAN
	var y := float((hit["position"] as Vector3).y) + GRASS_TOP
	var main_n := INSTANCE.main_of(self)
	var gm = main_n.get("grid_manager") if main_n != null else null
	if gm != null and gm.has_method("get_tile"):
		var tile = gm.get_tile(gm.world_to_grid(p))
		var occ = tile.occupant if tile != null else null
		if occ != null and is_instance_valid(occ) and (occ as Node).is_in_group("paths"):
			y = maxf(y, (occ as Node3D).global_position.y + PATH_TOP)
	return y


## Shot driver: how many of the puddles found a place.
func debug_puddles() -> String:
	var n := 0
	for pd in _puddles:
		n += 1 if bool(pd["ok"]) else 0
	return "%d/%d" % [n, _puddles.size()]


## Whether one of the puddles lies at `p` (your feet: player_controller.gd's footsteps).
func puddle_at(p: Vector3) -> bool:
	if _frozen:
		return false
	for pd in _puddles:
		var mi: MeshInstance3D = pd["mesh"]
		if mi.visible and Vector2(mi.global_position.x - p.x, mi.global_position.z - p.z).length() < float(pd["size"]) * 0.4 * mi.scale.x:
			return true
	return false


# ── every frame ──────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	var p: Node3D = player_getter.call() if player_getter.is_valid() else null
	var inside: bool = indoors.is_valid() and indoors.call()
	visible = p != null and not inside
	var wtr := int(weather_getter.call()) if weather_getter.is_valid() else 0
	var h := float(hour_getter.call()) if hour_getter.is_valid() else 12.0
	# 3 light rain, 4 rain, 5 storm.
	_rain = [0.0, 0.0, 0.0, 0.45, 0.8, 1.0, 0.0][clampi(wtr, 0, 6)]
	var main_n := INSTANCE.main_of(self)
	var day := int(main_n.get("_day_index")) if main_n != null and main_n.get("_day_index") != null else 1
	# Snow falling is no rain: no puddles growing under it, no rings on them.
	if _rain > 0.0 and Season.precip_is_snow(day, h):
		_rain = 0.0
	_frozen = Season.snow_cover(day, h) >= 0.2 or (Season.progress(day, h) >= 0.7 and (h < 8.0 or h >= 21.0))
	_wet = clampf(_wet + delta * (_rain * 0.012 if _rain > 0.0 else -0.004), 0.0, 1.0)
	# (The ground dries and soaks with you in a room too: you walked out to full puddles at a
	# dry noon.)
	if not visible:
		return
	_t += delta
	_acc += delta
	if _acc < 1.0 / FPS:
		return
	var dt := _acc
	_acc = 0.0
	var weather = main_n.get("_weather_visuals") if main_n != null else null
	# The thaw and the puddles follow the real clock. The mist lifts with
	# the sun, which rises later towards the end of the month.
	var sun_hour: float = weather._season_hour(h) if weather != null else h
	var want_mist := _low_mist(sun_hour, wtr)
	_mist_amount = move_toward(_mist_amount, want_mist, dt * 0.03)
	var centre := p.global_position
	if _anchor == Vector3.INF or Vector2(_anchor.x - centre.x, _anchor.z - centre.z).length() > PUDDLE_CELL * 0.5:
		_anchor = centre
		_keep_puddles(centre)
	for i in _puddles.size():
		var pd: Dictionary = _puddles[i]
		var mi: MeshInstance3D = pd["mesh"]
		# The wetter it is the more there are, the bigger.
		var share := float(pd.get("share", 1.0))
		var on := _wet > share * 0.9 + 0.05 and bool(pd["ok"])
		mi.visible = on
		var k := clampf((_wet - share * 0.9) * 3.0, 0.3, 1.0)
		mi.global_transform = Transform3D((pd["basis"] as Basis).scaled(Vector3(k, 1.0, k)), pd["spot"])
		for rg in pd["rings"]:
			var r: Sprite3D = rg["sprite"]
			r.visible = on and _rain > 0.0
			if not r.visible:
				continue
			rg["t"] = float(rg["t"]) + 1.0 / FPS * (0.8 + _rain)
			if rg["t"] > 0.6:
				rg["t"] = 0.0
				var spot: Vector3 = pd["spot"]
				var rr := float(pd["size"]) * 0.3 * k
				r.global_position = spot + Vector3(_rng.randf_range(-rr, rr), 0.01, _rng.randf_range(-rr, rr))
			r.region_rect = _ring_frames[mini(3, int(float(rg["t"]) / 0.15))]
	# The mist drifts round you, low, dimmer the further. It is the fog's own colour for
	# the hour (it stood out pale blue-grey in a dark red evening: playtest 18. 10.).
	var tint := Color(0.72, 0.76, 0.82)
	var env := get_world_3d().environment if get_world_3d() != null else null
	if env != null and env.fog_enabled:
		tint = env.fog_light_color
	# The puddles mirror the sky's light (the fog's colour for the hour is the sky's).
	var sky_k := 1.3 if env != null and env.fog_enabled else 0.0
	for pd2 in _puddles:
		var pm := (pd2["mesh"] as MeshInstance3D).material_override as StandardMaterial3D
		if pm != null:
			# Ice: its own pale light (through the water's dark picture it was a grey slab).
			pm.emission = tint.lerp(ICE, 0.65) if _frozen else tint
			pm.emission_texture = null if _frozen else pm.albedo_texture
			pm.emission_energy_multiplier = 0.55 if _frozen else sky_k
	if _mist_amount > 0.0 or _mist_centre != Vector3.INF:
		var wind: Vector2 = weather.wind_dir if weather != null else Vector2(0.94, 0.34)
		_step_mist(centre, wind, tint, dt)
	_step_drips(centre, tint)


static func _low_mist(h: float, weather: int) -> float:
	if weather == 2:
		return 1.0
	var amount := 0.0
	if h < 8.5:
		amount = 0.35 + 0.2 * smoothstep(0.5, 1.5, h) + 0.24 * smoothstep(4.5, 5.75, h)
		amount *= 1.0 - smoothstep(6.25, 8.5, h)
	elif h >= 21.0:
		amount = 0.35 * smoothstep(21.0, 22.0, h)
	if weather in [4, 5]:
		return amount * 0.4
	return amount * 0.55 if weather == 1 else amount


## Keep a bank in place when the player walks past. Offset coordinates
## keep the same pool on the far side of a bus journey. Recycle a bank
## at zero opacity at the far edge. A walk through its middle is fine.
func _step_mist(centre: Vector3, wind: Vector2, tint: Color, dt: float) -> void:
	if _mist_amount <= 0.0:
		for ms in _mist:
			ms.sprite.visible = false
		_mist_centre = Vector3.INF
		return
	var moved := Vector3.ZERO if _mist_centre == Vector3.INF else centre - _mist_centre
	moved.y = 0.0
	if moved.length_squared() > 38.0 * 38.0:
		moved = Vector3.ZERO
	_mist_centre = centre
	var drift := Vector3(wind.x, 0, wind.y) * dt
	for ms in _mist:
		var sp: Sprite3D = ms.sprite
		var off: Vector3 = ms.off + drift * float(ms.drift) - moved
		var d := off.length()
		if d > 38.0:
			off *= -37.5 / d
			d = 37.5
		ms.off = off
		var x := centre.x + off.x
		var half := MIST_ROWS * 0.5 * sp.pixel_size * sp.scale.y
		sp.global_position = Vector3(x, half - 0.08 + sin(_t * 0.2 + x) * 0.05, centre.z + off.z)
		var a := _mist_amount * smoothstep(5.0, 14.0, d) * (1.0 - smoothstep(29.0, 38.0, d))
		sp.modulate = Color(tint.r, tint.g, tint.b, a)
		sp.visible = a > 0.01


## The drops after the rain: off an eave near you or a tree's branch, falling, a crown where
## it lands; more often the wetter it still is. In steps, twelve a second.
func _step_drips(centre: Vector3, tint: Color) -> void:
	var dt := 1.0 / FPS
	var col := tint.lightened(0.45)
	for d in _drips:
		var cr: Sprite3D = d["crown"]
		if int(d["t"]) > 0:
			d["t"] = int(d["t"]) - 1
			cr.visible = int(d["t"]) > 0
		if not d["live"]:
			continue
		var dr: Sprite3D = d["drop"]
		d["v"] = float(d["v"]) + 9.8 * dt
		var p := dr.global_position - Vector3(0, float(d["v"]) * dt, 0)
		if p.y <= 0.06:
			d["live"] = false
			dr.visible = false
			cr.global_position = Vector3(p.x, 0.03, p.z)
			cr.modulate = col
			cr.visible = true
			d["t"] = 3
			continue
		dr.global_position = p
		dr.modulate = col
	if _rain > 0.0 or _wet < 0.15:
		return
	var wetness := clampf((_wet - 0.15) / 0.6, 0.0, 1.0)
	# The eaves of the buildings near you, looked up again every second: each spot where the
	# water gathers drips on its own beat, faster the wetter it still is.
	_drip_scan -= dt
	if _drip_scan <= 0.0:
		_drip_scan = 1.0
		_scan_eaves(centre)
	for id in _drip_eaves:
		var e: Dictionary = _drip_eaves[id]
		var pts: Array = e["pts"]
		var ts: Array = e["t"]
		for i in pts.size():
			ts[i] = float(ts[i]) - dt
			if float(ts[i]) <= 0.0:
				ts[i] = lerpf(3.2, 0.9, wetness) * _rng.randf_range(0.7, 1.3)
				_drop_from(pts[i], col)
	# Now and then off a tree near you.
	_drip_t -= dt
	if _drip_t > 0.0:
		return
	_drip_t = lerpf(1.6, 0.35, wetness) * _rng.randf_range(0.6, 1.4)
	var near: Array = []
	for t in get_tree().get_nodes_in_group("trees"):
		if t is Node3D:
			var tp := (t as Node3D).global_position
			if Vector2(tp.x - centre.x, tp.z - centre.z).length() < 10.0:
				near.append(tp)
	if not near.is_empty():
		var tp: Vector3 = near[_rng.randi() % near.size()]
		_drop_from(tp + Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(2.5, 4.5), _rng.randf_range(-1.6, 1.6)), col)


func _drop_from(from: Vector3, col: Color) -> void:
	for d in _drips:
		if not d["live"]:
			d["live"] = true
			d["v"] = 0.0
			var dr: Sprite3D = d["drop"]
			dr.global_position = from
			dr.modulate = col
			dr.visible = true
			return


## The buildings within reach, the four nearest; a building keeps its drips' beat while it
## stays near.
func _scan_eaves(centre: Vector3) -> void:
	var main := INSTANCE.main_of(self)
	var bm = main.get("building_manager") if main != null else null
	var structures: Node = bm.get_node_or_null("Structures") if bm != null else null
	var found: Array = []
	if structures != null:
		for c in structures.get_children():
			if not (c is Node3D) or str(c.get_meta("building_type", "")) == "":
				continue
			var cp := (c as Node3D).global_position
			var dd := Vector2(cp.x - centre.x, cp.z - centre.z).length()
			if dd < 16.0:
				found.append([dd, c])
	found.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var keep: Dictionary = {}
	for f in found:
		if keep.size() >= 4:
			break
		var s: Node3D = f[1]
		var id := s.get_instance_id()
		var pts := _eave_points(s)
		if pts.is_empty():
			continue
		if _drip_eaves.has(id) and (_drip_eaves[id]["pts"] as Array).size() == pts.size():
			keep[id] = _drip_eaves[id]
			keep[id]["pts"] = pts
			continue
		var ts: Array = []
		for i in pts.size():
			ts.append(_rng.randf_range(0.0, 2.0))
		keep[id] = {"pts": pts, "t": ts}
	_drip_eaves = keep


## Where the water gathers on a building's roof edge and drips off: a few spots along its
## eaves, just under them. A roof is whatever spans most of the building and starts high
## up; its eave is its lowest edge (a gable slab's outer edge, all four of a flat roof's).
## Kept on the building until it moves.
func _eave_points(s: Node3D) -> Array:
	if s.has_meta("drip_pts") and s.get_meta("drip_xf") == s.global_transform:
		return s.get_meta("drip_pts")
	var pts: Array = []
	var inv := s.global_transform.affine_inverse()
	var whole := AABB()
	var parts: Array = []
	for m in s.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf := inv * mi.global_transform
		var box: AABB = xf * mi.get_aabb()
		parts.append([mi, xf, box])
		whole = box if parts.size() == 1 else whole.merge(box)
	var edges: Array = []
	if whole.size.y >= 1.4 and whole.size.x >= 1.2 and whole.size.z >= 1.2:
		for pa in parts:
			var box: AABB = pa[2]
			if box.position.y < whole.position.y + whole.size.y * 0.4:
				continue
			if box.size.x < whole.size.x * 0.6 and box.size.z < whole.size.z * 0.6:
				continue
			# Flat sheets (a gable's end triangles) have no edge to drip from.
			var own: AABB = (pa[0] as MeshInstance3D).get_aabb()
			if minf(own.size.x, minf(own.size.y, own.size.z)) < 0.01:
				continue
			var low: Array = []
			var ymin := INF
			for k in 8:
				var c: Vector3 = (pa[1] as Transform3D) * own.get_endpoint(k)
				low.append(c)
				ymin = minf(ymin, c.y)
			low = low.filter(func(c): return c.y < ymin + 0.03)
			if low.size() == 2:
				edges.append([low[0], low[1]])
			elif low.size() == 4:
				var mid: Vector3 = (low[0] + low[1] + low[2] + low[3]) * 0.25
				low.sort_custom(func(a, b): return atan2(a.z - mid.z, a.x - mid.x) < atan2(b.z - mid.z, b.x - mid.x))
				for k in 4:
					edges.append([low[k], low[(k + 1) % 4]])
	for ed in edges:
		var a: Vector3 = ed[0] - Vector3(0, 0.03, 0)
		var b: Vector3 = ed[1] - Vector3(0, 0.03, 0)
		var n := maxi(1, int(a.distance_to(b) / 1.1))
		for i in n:
			if _rng.randf() < 0.35:
				pts.append(s.global_transform * a.lerp(b, (float(i) + _rng.randf_range(0.2, 0.8)) / float(n)))
	if pts.size() > 6:
		pts.shuffle()
		pts = pts.slice(0, 6)
	s.set_meta("drip_pts", pts)
	s.set_meta("drip_xf", s.global_transform)
	return pts
