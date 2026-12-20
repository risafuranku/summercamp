extends Node3D

## A visit to each floor. The motel is a real Room with its own walker,
## curtains, radio, and four furnished rooms. Keep only weak references.
const ROOM := preload("res://scripts/town/town_room.gd")
const PLAN = preload("res://scripts/town/motel_plan.gd")
const BLOCK := preload("res://scripts/town/motel_block.gd")

var _retired: Dictionary = {}
var _out := ""
var _errors: Array[String] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.trim_prefix("--out=")
	var room := ROOM.new()
	add_child(room)
	room.set_process(false)
	var count := room.find_children("*", "AudioStreamPlayer", false, false).size()
	var block := BLOCK.new()
	for i in [0, -1, 4, 2, 9, 11, 4]:
		room.motel_block = block if i == 0 else null
		room.motel_n = i
		var place := "motel" if i == 0 else ("motel_hall" if i < 0 else "motel_room")
		# As in the walk up to the door, without starting the arrival timers.
		room._make_up(place, 18.5)
		room._open = true
		_note(room._view, "%d%s" % [i, " again" if _retired.has(str(i)) else ""])
		if i == 4 and not _retired.has("4 again"):
			await _stay(room)
			await _room_moves(room)
		elif i == 4:
			await _basin(room)
		room.close()
		await get_tree().process_frame
	await _facing_street(room, block)
	block.free()
	var voices := room.find_children("*", "AudioStreamPlayer", false, false).size() - count
	if voices != 0:
		_errors.append("%d players left after seven visits" % voices)
	# Also leave directly to the menu in the middle of a visit.
	room.motel_block = null
	room.motel_n = 4
	room._make_up("motel_room", 20.0)
	room._open = true
	_note(room._view, "exit")
	room.queue_free()
	for i in 4:
		await get_tree().process_frame
	var leaks: Array[String] = []
	for key in _retired:
		if _retired[key].get_ref() != null:
			leaks.append(key)
	var ok := leaks.is_empty() and _errors.is_empty()
	print("MOTEL VISIT CHECK: %s (%d tracked, left %s, errors %s)" % ["PASS" if ok else "FAIL", _retired.size(), leaks, _errors])
	# The four loops started in the final room have only just left the
	# tree. Give the audio thread time to release the pending mix.
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit(0 if ok else 1)


## The facade remains visible in the same world as the full room. Its
## inside faces must stop before the wallpaper, including the end bays.
func _facing_street(room, block) -> void:
	add_child(block)
	block.position = Vector3(876.0, 3.0, -577.0)
	block.rotation.y = -PI * 0.5
	block._plaster = block._triplanar(BLOCK.TEX_TOWN + "motel_plaster.png", 2.4, Color(0.97, 0.94, 0.88))
	block._walls()
	var side := 10.0
	for part in block.get_children():
		if part is MeshInstance3D and part.material_override == block._plaster and part.mesh.size.x < PLAN.WALL + 0.01:
			var face: float = absf(part.position.x) - part.mesh.size.x * 0.5
			side = minf(side, face - (PLAN.room_origin(12).x + PLAN.ROOM_W * 0.5))
	var first: int = block.get_child_count()
	block._front()
	var front := 10.0
	for index in range(first, block.get_child_count()):
		var part = block.get_child(index)
		if part is MeshInstance3D and part.material_override == block._plaster:
			var back: float = part.position.z + part.mesh.size.z * 0.5
			front = minf(front, PLAN.lobby_origin().z - PLAN.ROOM_D * 0.5 - back)
	print("WALL street %.3f ends %.3f" % [front, side])
	if PLAN.END_SKIN + PLAN.WINDOW_RETURN <= PLAN.WALL:
		_errors.append("gap in the corridor window reveal")
	if front < 0.008 or side < 0.008 or front > 0.09 or side > 0.065:
		_errors.append("outside plaster meets the paper")
	# A room inside the village has a different camera and lamp mask
	# from the same room in its own world. Check the periodic refresh too.
	room.motel_block = block
	room.motel_n = 4
	room._make_up("motel_room", 19.25)
	room._open = true
	await _basin(room, "village_")
	var v = room._view
	room._tick_world(1.2)
	var lamp: Light3D = v.parts.bath_light
	var glass: MeshInstance3D = v.parts.mirror
	if not room._one or (lamp.light_cull_mask & glass.layers) == 0:
		_errors.append("bathroom light misses the west wall")
	if v._mir_me != null:
		if (lamp.light_cull_mask & v._mir_me.layers) == 0:
			_errors.append("reflection in darkness")
		if (room._cam.cull_mask & v._mir_me.layers) != 0:
			_errors.append("reflection visible outside glass")
	if (lamp.light_cull_mask & 1) != 0:
		_errors.append("bathroom light leaking into street")
	room.close()
	await get_tree().process_frame
	if _out == "":
		return
	for number in [4, 12, 0]:
		room.motel_n = number
		room._make_up("motel" if number == 0 else "motel_room", 21.75)
		room._open = true
		room.visible = true
		room._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var point := Vector3(0.44, 1.65, 1.35)
		if number == 0:
			point = Vector3(-0.15, 1.65, -0.5)
		room._cam.position = point
		for i in 3:
			room._cam.rotation = Vector3(-0.068, [0.016, 0.075, -0.04][i] - (1.1 if number == 12 else 0.0), 0.0)
			room._view.windows[0].set_curtain(i != 1, true)
			room._view.tick(0.1)
			for j in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out.path_join("wall_%d_%d.png" % [number, i]))
		room.close()
		await get_tree().process_frame


func _stay(room) -> void:
	var v = room._view
	var window = v.windows[0]
	if _out != "":
		room.visible = true
		room._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		room._cam.position = v._walker.at_pos("bedfoot")
		room._cam.rotation = Vector3(-0.46, -2.57, 0)
	var first: int = v.lights.ceiling.get_instance_id()
	var energies: Array[float] = []
	for trial in [["light", 18.5, true], ["last", 19.25, true], ["night", 21.75, true],
			["shut", 21.75, false], ["dawn", 6.25, true], ["day", 7.5, true], ["shade", 7.5, false]]:
		room.hour = float(trial[1])
		window.set_curtain(bool(trial[2]), true)
		v.tick(0.15)
		var sun: Light3D = v.lights.day0
		energies.append(sun.light_energy)
		print("WINDOW %s %0.3f ambient %0.3f light %0.3f" % [trial[0], window.curtain_open(), room._env.ambient_light_energy, sun.light_energy])
		if _out != "":
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out.path_join(str(trial[0]) + ".png"))
	if not (energies[0] > energies[1] and energies[1] > energies[2] and energies[4] > energies[2] and energies[5] > energies[4]):
		_errors.append("the room stays on the hour of arrival")
	if energies[3] >= energies[2] or energies[6] >= energies[5]:
		_errors.append("curtains let the light through")
	if v.lights.ceiling.visible or v.lights.lamp_a.visible:
		_errors.append("a switch moved on its own")
	# The darkening is gradual. A save or a packet while the curtain
	# moves must remember the desired end, including a quick reversal.
	v.take_state({"u": [true]}, false)
	if not bool(v._state().u[0]):
		_errors.append("curtain sent the previous position")
	var voice: AudioStreamPlayer = window.curtain._sfx
	var once := voice.get_stream_playback()
	v.take_state({"u": [true]}, false)
	if voice.get_stream_playback() != once or room._audio.playing:
		_errors.append("curtain played twice")
	v.take_state({"u": [false]}, false)
	if window.curtain.is_open():
		_errors.append("cannot change direction while sliding")
	room.morning_now(7.5)
	if v.lights.ceiling.get_instance_id() != first:
		_errors.append("waking up replaced the light")


## Exercise the same room and animations as play. The view and its walker
## are freed on this visit too, including a door interrupted during its swing.
func _room_moves(room) -> void:
	var v = room._view
	var walker = v._walker
	room.hour = 12.0
	room._look.reset()
	walker.put("bedfoot")
	var from: float = room._base_rot.y
	v.lie_down(room.hour)
	var target: Vector3 = v.parts.get("lie", {"rot": Vector3(deg_to_rad(6.0), deg_to_rad(-25.0), 0.0)}).rot
	var limit := absf(rad_to_deg(angle_difference(from, target.y)))
	var arc := await _travel(room, 1.15)
	print("MOTEL lie %.1f shortest %.1f" % [arc, limit])
	if absf(arc - limit) > 1.0:
		_errors.append("long turn onto bed")
	room._look.yaw_deg = 17.0
	from = room._base_rot.y + deg_to_rad(17.0)
	v.get_up()
	limit = absf(rad_to_deg(angle_difference(from, walker.at_rot("bedfoot").y)))
	arc = await _travel(room, 1.15)
	print("MOTEL rise %.1f shortest %.1f" % [arc, limit])
	if absf(arc - limit) > 1.0 or absf(room._look.yaw_deg) > 0.01 or walker.busy:
		_errors.append("rise lost facing")
	# Cancel a closer look with a click on empty space, before it settles.
	var lens: float = room._cam.fov
	var yaw: float = room._base_rot.y
	v._look_at("print")
	await _travel(room, 0.2)
	if v._looking != "print" or is_equal_approx(room._cam.fov, lens):
		_errors.append("zoom did not start")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(2, 2)
	room._input(press)
	await _travel(room, 1.1)
	if v._looking != "" or not is_equal_approx(room._cam.fov, lens) or absf(angle_difference(yaw, room._base_rot.y)) > 0.01:
		_errors.append("cancelled zoom kept turning")
	room._look.reset()
	walker.put("bathdoor")
	v.bath_open = false
	room._clicked("bathdoor")
	var timeout := 1.5
	while timeout > 0.0 and not v.bath_open:
		await get_tree().process_frame
		timeout -= get_process_delta_time()
	if not v.bath_open or not walker.busy:
		_errors.append("control gap while door swings")
	room._clicked("stand:window")
	if room._queued != "stand:window" or walker.here != "bathdoor":
		_errors.append("next click stole the doorway")
	room._queued = ""


func _travel(room, seconds: float) -> float:
	var travel := 0.0
	var last: float = room._base_rot.y
	while seconds > 0.0:
		await get_tree().process_frame
		travel += absf(rad_to_deg(angle_difference(last, room._base_rot.y)))
		last = room._base_rot.y
		seconds -= get_process_delta_time()
	return travel


func _basin(room, prefix := "") -> void:
	var v = room._view
	var eye: Camera3D = room._cam
	v._walker.put("bath")
	eye.rotation = room._base_rot
	room.hour = 19.25
	v.bath_open = true
	if _out != "":
		room.visible = true
		room._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for on in [false, true]:
		v.bath_on = on
		v._apply_bath()
		v.tick(0.15)
		if _out != "":
			for frame in 5:
				await get_tree().process_frame
				v.tick(0.1)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out.path_join(prefix + ("basin_on.png" if on else "basin_off.png")))
	if v._mir_vp == null:
		_errors.append("mirror absent at basin")
		return
	var glass: SubViewport = v._mir_vp
	if glass.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_errors.append("reflection frozen at basin")
	eye.rotate_y(PI)
	v._tick_mirror()
	if glass.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_errors.append("mirror still rendering behind us")
	eye.rotation = room._base_rot
	v._tick_mirror()
	if v._mir_vp != glass or glass.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_errors.append("reflection not reused on turning back")


func _note(view, tag: String) -> void:
	_retired[tag] = weakref(view)
	for key in ["radio", "quirk", "_walker", "_crew"]:
		if view.get(key) != null:
			_retired[tag + key] = weakref(view.get(key))
