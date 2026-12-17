extends Node3D

## A visit to each floor. The motel is a real Room with its own walker,
## curtains, radio, and four furnished rooms. Keep only weak references.
const ROOM := preload("res://scripts/town/town_room.gd")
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
		room.close()
		await get_tree().process_frame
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


func _note(view, tag: String) -> void:
	_retired[tag] = weakref(view)
	for key in ["radio", "quirk", "_walker", "_crew"]:
		if view.get(key) != null:
			_retired[tag + key] = weakref(view.get(key))
