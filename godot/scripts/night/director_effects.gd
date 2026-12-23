extends Node

## What the night director (night_director.gd) decides, done with the camp's own things:
## the office's sounds, its window, its phone, its lights and curtain (building_interior),
## the lamps (building_manager), the omens (omens.gd), the radio (radio_dread). Everything
## here is temporary and is taken back: figures go, sounds stop, a lamp comes back on, a
## changed room is the player's to put right; at dawn `clear()` removes what is left.
##
## Debug builds only: F10 shows the director's state, tension, budget, archetypes, what
## it did and why (never in a release build).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const DIR := "res://assets/sfx/director/"
## A person, dark: one of us, standing where nobody should (not the hunters' own shapes).
const FIGURE_TEX := "res://assets/textury/npc/host1.png"
const NIGHTMARE_FX := preload("res://scripts/night/nightmare_fx.gd")
const FOOTPRINTS := "res://assets/textury/mess/dirt_footprints.png"
const STEP_SOUNDS := preload("res://scripts/audio/step_sounds.gd")
## Theirs is a little longer than yours: they are never quite in step.
const STEP_BEHIND := 1.98

var main: Node
var director
var _live: Array = []            # {node, until, kind, ...}
var _steps: Dictionary = {}      # the footsteps behind you
var _figure: Dictionary = {}     # the one in the window
var _debug: Label
## A sudden silence of the insects (hush_drop): main takes the louder of this and the rest.
var extra_hush := 0.0
## The guest seen outside tonight (guest_out): {id, name}; at dawn they say they slept.
var guest_seen: Dictionary = {}
var _hush_left := 0.0
var _t := 0.0


func setup(main_node: Node, dir) -> void:
	main = main_node
	director = dir
	if OS.is_debug_build():
		var layer := CanvasLayer.new()
		layer.layer = 230
		add_child(layer)
		_debug = Label.new()
		_debug.position = Vector2(8, 120)
		_debug.add_theme_font_size_override("font_size", 13)
		_debug.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))
		_debug.add_theme_color_override("font_outline_color", Color.BLACK)
		_debug.add_theme_constant_override("outline_size", 4)
		_debug.visible = false
		layer.add_child(_debug)


## The director's state on screen (the debug menu's O; it was F10).
func toggle_debug() -> void:
	if _debug != null:
		_debug.visible = not _debug.visible


## Plays `id` now. ctx as the director's. Returns where it happened (or INF).
func run(id: String, ctx: Dictionary) -> Vector3:
	var bi = _office()
	match id:
		"window_tap":
			_room_sound(bi, "window_tap.mp3", Vector3(-0.4, 1.6, -2.45), -4.0)
		"knock":
			_room_sound(bi, "knock.mp3", Vector3(1.72, 1.3, -2.5), -2.0)
			return _leave_prints_at_door(bi)
		"knock_wrong":
			_room_sound(bi, "knock_wrong.mp3", Vector3(1.72, 1.3, -2.5), -2.0)
			return _leave_prints_at_door(bi)
		"handle":
			_room_sound(bi, "handle.mp3", Vector3(1.6, 1.05, -2.5), -1.0)
		"wall_brush":
			_room_sound(bi, "wall_brush.mp3", Vector3(-4.1, 1.2, -0.15), -3.0)
		"phone_night":
			if bi != null and bi.has_method("ring_phone"):
				var call := {"who": "", "number": "", "lines": [
					{"who": "", "text": "...", "voice": "breath"},
					{"who": "", "text": "(Breathing. Close to the mouthpiece. Then the line goes dead.)"},
				]}
				bi.ring_phone(call, 6)
		"radio_bleed":
			if bi != null and bi.has_method("nudge_radio_dread"):
				bi.nudge_radio_dread(0.55, 24.0)
		"room_changed":
			if bi != null and bi.has_method("disturb_office"):
				bi.disturb_office()
		"figure_window":
			return _figure_in_window(bi)
		"lamp_out":
			var bm = main.get("building_manager")
			if bm != null and bm.has_method("darken_lamp_near"):
				var at: Vector3 = bm.darken_lamp_near(ctx.get("pos", Vector3.ZERO), 20.0, randf_range(7.0, 12.0))
				if at != Vector3.INF:
					_world_sound("lamp_fizz.mp3", at + Vector3(0, 3.2, 0), -2.0, 30.0)
					return at
		"steps_behind":
			_start_steps()
		"call_far":
			var p := _dark_spot(ctx.get("pos", Vector3.ZERO), 38.0, 50.0)
			if p != Vector3.INF:
				_world_sound("call_far.mp3", p + Vector3(0, 1.6, 0), 2.0, 90.0, 18.0)
				return p
		"hell_far":
			var hp := _dark_spot(ctx.get("pos", Vector3.ZERO), 30.0, 48.0)
			if hp != Vector3.INF:
				_world_sound("res://assets/sfx/night/illusion_%d.ogg" % randi_range(1, 6), hp + Vector3(0, 1.6, 0), 4.0, 95.0, 16.0)
				return hp
		"silhouette":
			return _silhouette(ctx.get("pos", Vector3.ZERO))
		"far_light":
			return _far_light(ctx.get("pos", Vector3.ZERO))
		"guest_out":
			return _guest_out(ctx.get("pos", Vector3.ZERO), ctx.get("sleepers", []))
		"twig_snap":
			var tp := _dark_spot(ctx.get("pos", Vector3.ZERO), 10.0, 18.0)
			if tp != Vector3.INF:
				_world_sound("res://assets/sfx/npc/twig_snap.mp3", tp + Vector3(0, 0.3, 0), 0.0, 40.0, 7.0)
				return tp
		"hush_drop":
			extra_hush = 0.95
			_hush_left = randf_range(6.0, 9.0)
		"door_bang":
			var dp := _far_lodging(ctx.get("pos", Vector3.ZERO), 18.0, 60.0)
			if dp != Vector3.INF:
				_world_sound("res://assets/sfx/dverezavrit.mp3", dp + Vector3(0, 1.0, 0), 2.0, 70.0, 10.0)
				return dp
		"backroom_steps":
			_room_sound(bi, "wet_steps.mp3", Vector3(-4.1, 0.3, 1.2), -2.0)
		"room_sounds":
			var de = main.get("_day_events")
			if de != null:
				var at2: Vector3 = de.haunted_near(ctx.get("pos", Vector3.ZERO), 14.0)
				if at2 != Vector3.INF:
					_world_sound("wet_steps.mp3" if randf() < 0.5 else "wall_brush.mp3", at2 + Vector3(0, 1.0, 0), -4.0, 22.0)
					return at2
		"omen":
			var om = main.get("_omens")
			if om != null and om.has_method("play_now"):
				om.play_now(ctx.get("pos", Vector3.ZERO), main.call("_omen_context") if main.has_method("_omen_context") else {})
		"face_flash":
			_face_flash()
		"lights_stutter":
			if bi != null and bi.has_method("flicker_lights"):
				bi.flicker_lights()
		"breaker_trip":
			# The camp's own breaker, as a night's job (the machine that runs the camp).
			var nj = main.get("_night_jobs")
			if nj != null and nj.has_method("trip_breaker_now") and INSTANCE.coop(self).sim_here():
				nj.trip_breaker_now()
	return Vector3.INF


## A moment with your head not your own (it was a face for two frames: the user 5. 11.).
func _face_flash() -> void:
	var fx: Node = NIGHTMARE_FX.get_for(main) if main != null else null
	if fx != null and fx.has_method("fever_pulse"):
		fx.fever_pulse(0.6, 2.2)


const WALKER = preload("res://scripts/figures/doom_figure.gd")


func _process(delta: float) -> void:
	_t += delta
	if _hush_left > 0.0:
		_hush_left -= delta
		if _hush_left <= 0.0:
			extra_hush = 0.0
	_update_steps(delta)
	_update_figure(delta)
	var keep: Array = []
	var pl = main.get("_player") as Node3D
	for l in _live:
		# Things that go away when you come close.
		if l.has("vanish_at") and pl != null and pl.global_position.distance_to(l["vanish_at"]) < float(l["vanish_m"]):
			l["until"] = _t
		if _t >= float(l["until"]) or not is_instance_valid(l["node"]):
			if is_instance_valid(l["node"]):
				(l["node"] as Node).queue_free()
		else:
			keep.append(l)
			if l.has("legs"):
				_run_figure(l, pl)
	_live = keep
	if _debug != null and _debug.visible and director != null:
		var s: Dictionary = director.snapshot()
		var lines := ["NIGHT DIRECTOR  %s  tension %.2f  budget %.1f  t %ds" % [s["state"], s["tension"], s["budget"], int(s["night_t"])]]
		var a: Array = s["arch"]
		lines.append("arch  OBS %.2f  MIM %.2f  DIS %.2f  HUN %.2f" % [a[0], a[1], a[2], a[3]])
		lines.append("ignored %d  investigated %d" % [s["ignored"], s["investigated"]])
		lines.append("why: %s" % s["why"])
		for r in s["recent"]:
			lines.append("  %4ds %s (%s)" % [int(r["t"]), r["id"], r["place"]])
		lines.append("cooldowns: %s" % str(s["cooldowns"]))
		_debug.text = "\n".join(lines)


## Dawn, a new game, the menu: everything the night left goes.
func clear() -> void:
	# The guest who stood outside in the night slept, they say, the whole night through.
	if not guest_seen.is_empty():
		INSTANCE.guests(self).apply_guest_event(int(guest_seen.get("id", -1)), -3.0, "Slept right through. Never got up once. Why do you ask?")
		guest_seen = {}
	var bi = _office()
	if bi != null and bi.has_method("undo_disturbances"):
		bi.undo_disturbances()
	for l in _live:
		if is_instance_valid(l["node"]):
			(l["node"] as Node).queue_free()
	_live.clear()
	_stop_steps()
	_end_figure()


# ── the office ───────────────────────────────────────────────────────────────

func _office():
	var im = main.get("_interior_manager")
	return im.get("_building_interior") if im != null else null


func _room_sound(bi, file: String, room_pos: Vector3, db: float) -> void:
	if bi != null and bi.has_method("play_room_sound"):
		bi.play_room_sound(DIR + file, room_pos, db)


## Wet bare footprints on the step outside the office door (stay till dawn): something
## was there. You find them if you go out to look.
func _leave_prints_at_door(bi) -> Vector3:
	if bi == null or not bi.get("_portal_ok"):
		return Vector3.INF
	var xf: Transform3D = bi.get("_portal_xform")
	var at: Vector3 = xf * Vector3(1.72, 0.03, -3.3)
	var d := _decal(FOOTPRINTS, 0.9, at, randf() * TAU, Color(0.35, 0.4, 0.42, 0.85))
	if d != null:
		_live.append({"node": d, "until": _t + 600.0})
	return at


## Somebody stands outside the office window, 8 m out, facing it: only the window shows
## them (the room is its own world). Look straight at them a moment, draw the curtain or
## go out, and they are gone; outside, wet prints where they stood.
func _figure_in_window(bi) -> Vector3:
	if bi == null or not bi.get("_portal_ok") or not _figure.is_empty():
		return Vector3.INF
	var xf: Transform3D = bi.get("_portal_xform")
	var at: Vector3 = xf * Vector3(-0.6 + randf_range(-1.2, 1.2), 0.0, -2.51 - randf_range(7.0, 10.0))
	at = _ground(at)
	var fig := _figure_sprite(at)
	if fig == null:
		return Vector3.INF
	_figure = {"node": fig, "at": at, "seen": 0.0, "until": _t + 45.0}
	return at


func _update_figure(delta: float) -> void:
	if _figure.is_empty():
		return
	var bi = _office()
	var gone: bool = _t > float(_figure["until"]) or bi == null or not bi.visible
	if not gone:
		if bi.has_method("is_looking_at_window") and bi.is_looking_at_window():
			_figure["seen"] = float(_figure["seen"]) + delta
		if float(_figure["seen"]) > 1.6:
			gone = true
		var c = bi.get("_office_curtain")
		if c != null and float(c.get("open")) < 0.3:
			gone = true
	if gone:
		var at: Vector3 = _figure["at"]
		_end_figure()
		var d := _decal(FOOTPRINTS, 0.8, at + Vector3(0, 0.03, 0), randf() * TAU, Color(0.35, 0.4, 0.42, 0.85))
		if d != null:
			_live.append({"node": d, "until": _t + 600.0})


func _end_figure() -> void:
	if not _figure.is_empty() and is_instance_valid(_figure["node"]):
		(_figure["node"] as Node).queue_free()
	_figure = {}


# ── outdoors ─────────────────────────────────────────────────────────────────

## Steps on the grass a few metres behind you while you walk; they stop when you stop,
## and when you turn round there is nobody.
func _start_steps() -> void:
	var p = main.get("_player")
	if p == null:
		return
	_stop_steps()
	var s := AudioStreamPlayer3D.new()
	s.unit_size = 4.0
	s.volume_db = -1.0
	s.pitch_scale = 0.88
	main.get("_world_3d").add_child(s)
	_steps = {"node": s, "until": _t + randf_range(4.0, 7.0), "set": STEP_SOUNDS.new(), "went": 0.0}


func _update_steps(delta: float) -> void:
	if _steps.is_empty():
		return
	var p = main.get("_player") as Node3D
	var s := _steps["node"] as AudioStreamPlayer3D
	if p == null or not is_instance_valid(s):
		_stop_steps()
		return
	var cam := p.get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam.global_transform.basis.z if cam != null else -p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	s.global_position = p.global_position - fwd * 5.5 + Vector3(0, 0.2, 0)
	var vel: Vector3 = p.get("velocity") if p.get("velocity") != null else Vector3.ZERO
	var speed := Vector2(vel.x, vel.z).length()
	if speed > 0.8:
		_steps["went"] = float(_steps["went"]) + speed * delta
		if float(_steps["went"]) >= STEP_BEHIND:
			_steps["went"] = 0.0
			var set: STEP_SOUNDS = _steps["set"]
			s.stream = set.take(set.surface_at(main, s.get_world_3d(), s.global_position))
			s.play()
	if _t > float(_steps["until"]):
		_stop_steps()


func _stop_steps() -> void:
	if not _steps.is_empty() and is_instance_valid(_steps["node"]):
		(_steps["node"] as Node).queue_free()
	_steps = {}


## A light out in the trees beyond the camp, 45-60 m, where no lamp is: a lantern's warm
## glow that breathes slowly. It goes out when you are halfway there; nothing at the spot.
func _far_light(from: Vector3) -> Vector3:
	# Where you are looking (it wants to be seen), in the dark.
	var p := _dark_spot(from, 45.0, 60.0, 0.75)
	if p == Vector3.INF:
		return Vector3.INF
	p = _ground(p) + Vector3(0, 1.1, 0)
	var root := Node3D.new()
	root.name = "DirectorFarLight"
	main.get("_world_3d").add_child(root)
	root.global_position = p
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.45)
	light.light_energy = 1.6
	light.omni_range = 5.0
	root.add_child(light)
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.25, 0.32)
	glow.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.55)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.material_override = m
	root.add_child(glow)
	var tw := root.create_tween().set_loops()
	tw.tween_property(light, "light_energy", 0.7, 1.6)
	tw.tween_property(light, "light_energy", 1.6, 1.6)
	_live.append({"node": root, "until": _t + 40.0, "vanish_at": p, "vanish_m": maxf(18.0, from.distance_to(p) * 0.5)})
	return p


## One of your guests, asleep in their bed, stands 22-32 m off at the edge of the light,
## in view, still, facing you. Gone when you are within 13 m or after half a minute.
## Their own sprite, lit by a lamp's edge if there is one, else faint in the dark.
func _guest_out(from: Vector3, sleepers: Array) -> Vector3:
	if sleepers.is_empty():
		return Vector3.INF
	var pl = main.get("_player") as Node3D
	var cam := pl.get_viewport().get_camera_3d() if pl != null else null
	if cam == null:
		return Vector3.INF
	var who: Dictionary = sleepers[randi() % sleepers.size()]
	var tex_path := str(who.get("sprite_path", ""))
	if not ResourceLoader.exists(tex_path):
		return Vector3.INF
	var f := -cam.global_transform.basis.z
	var base := atan2(f.z, f.x)
	var bm = main.get("building_manager")
	var at := Vector3.INF
	var lit := false
	for i in 14:
		var ang := base + randf_range(-0.45, 0.45)
		var p := _ground(from + Vector3(cos(ang), 0, sin(ang)) * randf_range(22.0, 32.0))
		if not _open_ground(cam.global_position, p + Vector3(0, 1.2, 0)):
			continue
		var l := float(bm.get_light_level_at(p)) if bm != null and bm.has_method("get_light_level_at") else 0.0
		if l > 0.4:
			continue
		at = p
		lit = l > 0.08
		if lit:
			break
	if at == Vector3.INF:
		return Vector3.INF
	var s := Sprite3D.new()
	s.name = "DirectorGuestOut"
	s.texture = load(tex_path)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = lit
	s.modulate = Color(1, 1, 1) if lit else Color(0.24, 0.25, 0.3)
	s.pixel_size = 1.75 / float(maxi(1, s.texture.get_height()))
	s.offset = Vector2(0, s.texture.get_height() * 0.5)
	main.get("_world_3d").add_child(s)
	s.global_position = at
	_live.append({"node": s, "until": _t + 30.0, "vanish_at": at, "vanish_m": 13.0})
	guest_seen = {"id": int(who.get("id", -1)), "name": str(who.get("name", ""))}
	return at


## Someone crosses open ground 25-35 m off, in the dark, in a second and a half: gone by
## the time you get there, prints where they went.
func _silhouette(from: Vector3) -> Vector3:
	var p = main.get("_player") as Node3D
	if p == null:
		return Vector3.INF
	var cam := p.get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.INF
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	for attempt in 6:
		var dist := randf_range(25.0, 34.0)
		var mid := from + fwd.rotated(Vector3.UP, randf_range(-0.35, 0.35)) * dist
		mid = _ground(mid)
		if not _open_ground(cam.global_position, mid + Vector3(0, 1.2, 0)):
			continue
		var bm = main.get("building_manager")
		if bm != null and bm.has_method("get_light_level_at") and float(bm.get_light_level_at(mid)) > 0.35:
			continue
		var a := mid - side * 3.5
		var b := mid + side * 3.5
		var fig := _figure_sprite(a)
		if fig == null:
			return Vector3.INF
		var legs = WALKER.new(fig, WALKER.set_of("host1"), 1.85)
		legs.face(b - a)
		legs.set_anim("run")
		_live.append({"node": fig, "until": _t + 1.55, "legs": legs, "from": a, "to": b, "t0": _t, "sec": 1.5})
		var d := _decal(FOOTPRINTS, 0.8, b + Vector3(0, 0.03, 0), randf() * TAU, Color(0.3, 0.32, 0.3, 0.8))
		if d != null:
			_live.append({"node": d, "until": _t + 600.0})
		return b
	return Vector3.INF


## A dark spot rmin-rmax m away; `ahead` > 0: within that many radians of where the
## camera looks.
func _dark_spot(from: Vector3, rmin: float, rmax: float, ahead := 0.0) -> Vector3:
	var bm = main.get("building_manager")
	var base_ang := 0.0
	if ahead > 0.0:
		var pl = main.get("_player") as Node3D
		var cam := pl.get_viewport().get_camera_3d() if pl != null else null
		if cam != null:
			var f := -cam.global_transform.basis.z
			base_ang = atan2(f.z, f.x)
	for i in 10:
		var ang := (base_ang + randf_range(-ahead, ahead)) if ahead > 0.0 else randf() * TAU
		var p := from + Vector3(cos(ang), 0, sin(ang)) * randf_range(rmin, rmax)
		if bm == null or not bm.has_method("get_light_level_at") or float(bm.get_light_level_at(p)) < 0.08:
			return p
	return Vector3.INF


# ── helpers ──────────────────────────────────────────────────────────────────

## Across the dark on its feet, the frames going by the ground it covers.
func _run_figure(l: Dictionary, pl: Node3D) -> void:
	var fig := l["node"] as Node3D
	var at: Vector3 = (l["from"] as Vector3).lerp(l["to"], clampf((_t - float(l["t0"])) / float(l["sec"]), 0.0, 1.0))
	l["legs"].advance(at.distance_to(fig.global_position))
	fig.global_position = at
	if pl != null:
		l["legs"].show(pl.global_position)


func _figure_sprite(at: Vector3) -> Sprite3D:
	if not ResourceLoader.exists(FIGURE_TEX):
		return null
	var s := Sprite3D.new()
	s.texture = load(FIGURE_TEX)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.modulate = Color(0.07, 0.07, 0.08)
	s.pixel_size = 1.85 / float(maxi(1, s.texture.get_height()))
	s.offset = Vector2(0, s.texture.get_height() * 0.5)
	main.get("_world_3d").add_child(s)
	s.global_position = at
	return s


func _decal(path: String, width: float, at: Vector3, yaw: float, tint: Color) -> MeshInstance3D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width, width * float(tex.get_height()) / float(tex.get_width()))
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.2
	mi.material_override = m
	main.get("_world_3d").add_child(mi)
	mi.global_position = at
	mi.rotation.y = yaw
	return mi


## A guest lodging (tent, cabin, caravan) rmin-rmax m away, or INF.
func _far_lodging(from: Vector3, rmin: float, rmax: float) -> Vector3:
	var bm = main.get("building_manager")
	var root: Node = bm.get_node_or_null("Structures") if bm != null else null
	if root == null:
		return Vector3.INF
	var picks: Array = []
	for c in root.get_children():
		var t := str(c.get_meta("building_type", ""))
		if (t.begins_with("tent") or t.begins_with("cabin") or t.begins_with("caravan")) and c is Node3D:
			var d := (c as Node3D).global_position.distance_to(from)
			if d >= rmin and d <= rmax:
				picks.append((c as Node3D).global_position)
	return picks[randi() % picks.size()] if not picks.is_empty() else Vector3.INF


func _world_sound(file: String, at: Vector3, db: float, max_d: float, unit := 6.0) -> void:
	var path := file if file.begins_with("res://") else DIR + file
	if not ResourceLoader.exists(path):
		return
	var s := AudioStreamPlayer3D.new()
	s.stream = load(path)
	s.volume_db = db
	s.max_distance = max_d
	s.unit_size = unit
	main.get("_world_3d").add_child(s)
	s.global_position = at
	s.finished.connect(s.queue_free)
	s.play()


func _ground(p: Vector3) -> Vector3:
	var w = main.get("_world_3d") as Node3D
	if w == null or w.get_world_3d() == null:
		return p
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 20, 0), p + Vector3(0, -20, 0))
	var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or float(hit["position"].y) > p.y + 1.5:
		return Vector3(p.x, 0.0, p.z)
	return hit["position"]


func _open_ground(eye: Vector3, at: Vector3) -> bool:
	var w = main.get("_world_3d") as Node3D
	if w == null or w.get_world_3d() == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(eye, at)
	var p = main.get("_player")
	if p is CollisionObject3D:
		q.exclude = [(p as CollisionObject3D).get_rid()]
	return w.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
