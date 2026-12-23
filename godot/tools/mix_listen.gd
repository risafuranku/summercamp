extends "res://tools/shot_driver.gd"

## The game's mix, measured as it plays: the shot driver's steps and one more,
##   ["listen", name, seconds]
## which records every bus for that long (after its effects, at its own volume) and writes
## name.json: what each player played, how loud, and name_<bus>.f32 (mono, 44.1/48 kHz floats).
## tools/mix_listen.py runs it (headless, on the Dummy driver, which mixes in real time) and
## reads the files: the loudness of each bus by ear (A-weighted), the peaks, what is on top.

var _ears: Dictionary = {}       # bus -> AudioEffectCapture
var _heard: Dictionary = {}      # bus -> PackedFloat32Array
var _played: Dictionary = {}     # stream file -> {bus, n, db, near}
var _listening := ""
var _left := 0.0
var _was: Dictionary = {}        # player id -> its last position


func _run_step(step: Array) -> void:
	if str(step[0]) != "listen":
		super(step)
		return
	_listening = str(step[1])
	_left = float(step[2])
	_wait_left = _left + 0.3
	_heard.clear()
	_played.clear()
	_was.clear()
	for i in AudioServer.bus_count:
		var bus := AudioServer.get_bus_name(i)
		if not _ears.has(bus):
			var ear := AudioEffectCapture.new()
			ear.buffer_length = 2.0
			AudioServer.add_bus_effect(i, ear)
			_ears[bus] = ear
		(_ears[bus] as AudioEffectCapture).clear_buffer()
		_heard[bus] = PackedFloat32Array()


func _process(delta: float) -> void:
	super(delta)
	if _listening == "":
		return
	for bus in _heard:
		var ear: AudioEffectCapture = _ears[bus]
		var i := AudioServer.get_bus_index(bus)
		var vol := db_to_linear(AudioServer.get_bus_volume_db(i)) if i >= 0 and not AudioServer.is_bus_mute(i) else 0.0
		var got := ear.get_buffer(ear.get_frames_available())
		var out := PackedFloat32Array()
		out.resize(got.size())
		for k in got.size():
			out[k] = (got[k].x + got[k].y) * 0.5 * vol
		var all: PackedFloat32Array = _heard[bus]      # (a packed array is handed over as a copy)
		all.append_array(out)
		_heard[bus] = all
	_note_players(get_tree().root)
	_left -= delta
	if _left <= 0.0:
		_write()


## Every player that sounds, by its file: how many times it started, its loudest.
func _note_players(root: Node) -> void:
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for p in root.find_children("*", kind, true, false):
			if not p.playing or p.stream == null or p.get("volume_db") < -60.0:
				continue
			var file := _file_of(p.stream)
			var e: Dictionary = _played.get_or_add(file, {"bus": str(p.bus), "n": 0, "db": -99.0, "near": -1.0, "unit": 0.0})
			var at: float = p.get_playback_position()
			if not _was.has(p.get_instance_id()) or at < float(_was[p.get_instance_id()]) - 0.02:
				e["n"] += 1
			_was[p.get_instance_id()] = at
			e["db"] = maxf(e["db"], p.volume_db)
			if p is AudioStreamPlayer3D:
				var cam: Camera3D = p.get_viewport().get_camera_3d()
				if cam != null:
					var d := cam.global_position.distance_to(p.global_position)
					e["near"] = d if e["near"] < 0.0 else minf(e["near"], d)
					e["unit"] = p.unit_size
					e["max"] = p.max_distance


var _names: Dictionary = {}


## A stream's file; a copy of one (a loop made in code) has no path: "#" and the md5 of its
## bytes, which mix_listen.py finds among the assets.
func _file_of(stream: AudioStream) -> String:
	if stream.resource_path != "":
		return stream.resource_path.get_slice("::", 0).trim_prefix("res://")
	var id := stream.get_instance_id()
	if not _names.has(id):
		var name_of := "(%s)" % stream.get_class()
		if stream is AudioStreamMP3:
			var md5 := HashingContext.new()
			md5.start(HashingContext.HASH_MD5)
			md5.update((stream as AudioStreamMP3).data)
			name_of = "#" + md5.finish().hex_encode()
		_names[id] = name_of
	return _names[id]


func _write() -> void:
	var sends := {}
	for bus in _heard:
		var i := AudioServer.get_bus_index(bus)
		sends[bus] = str(AudioServer.get_bus_send(i)) if i > 0 else ""
		var f := FileAccess.open(_out_dir.path_join("%s_%s.f32" % [_listening, str(bus).validate_filename()]), FileAccess.WRITE)
		f.store_buffer((_heard[bus] as PackedFloat32Array).to_byte_array())
	var j := FileAccess.open(_out_dir.path_join(_listening + ".json"), FileAccess.WRITE)
	j.store_string(JSON.stringify({"rate": AudioServer.get_mix_rate(), "sends": sends, "played": _played, "clock": _main._time_of_day_string() if _main != null and _main.has_method("_time_of_day_string") else ""}, "\t"))
	print("MIX LISTEN ", _listening)
	_listening = ""
