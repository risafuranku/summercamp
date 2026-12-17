extends Node3D

## A visit to Lesna, a fire burning in room two, and back. No live input.
## With --listen sample only this game's effects bus on the Dummy driver.
const ROOM := preload("res://scripts/town/town_room.gd")
const MIXER := preload("res://scripts/audio/mixer.gd")


class Trip:
	extends "res://scripts/town/town_trip.gd"
	var in_town := false
	var raining := false

	func away() -> bool:
		return in_town

	func _raining_now() -> bool:
		return raining


var _errors: Array[String] = []
var _capture: AudioEffectCapture


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--listen"):
		_capture = AudioEffectCapture.new()
		_capture.buffer_length = 1.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(MIXER.SFX), _capture)
	var trip := Trip.new()
	trip.set_process(false)
	add_child(trip)
	trip.set_process(false)
	trip._update_village_sound(10.0)
	_want(trip._ambience == null or not trip._ambience.playing, "silent at camp")
	trip.in_town = true
	trip._update_village_sound(10.0)
	var p: AudioStreamPlayer = trip._ambience
	var day := p.stream
	var voice := p.get_stream_playback()
	var restarts := 0
	for i in 36:
		trip._update_village_sound(10.0)
		if voice != p.get_stream_playback():
			restarts += 1
		voice = p.get_stream_playback()
		if _capture != null:
			await get_tree().process_frame
	print("TOWN village restarts ", restarts, "/36, played ", p.get_playback_position(), ", bus ", p.bus)
	_want(p.bus == MIXER.SFX and p.playing and restarts == 0, "daylight does not restart")
	await _sample("day")
	trip.raining = true
	trip._update_village_sound(14.0)
	_want(voice == p.get_stream_playback() and p.volume_db < -20.0, "storm changes level in place")
	trip._update_village_sound(21.0)
	_want(day != p.stream and p.playing, "change at night")
	voice = p.get_stream_playback()
	trip._update_village_sound(22.0)
	_want(voice == p.get_stream_playback(), "night does not restart")
	trip.in_town = false
	trip._update_village_sound(22.0)
	_want(not p.playing, "no village after coming home")
	await _sample("home")
	trip.queue_free()
	await get_tree().process_frame

	var room := ROOM.new()
	add_child(room)
	room.set_process(false)
	room.motel_n = 2
	room._make_up("motel_room", 21.75)
	room._open = true
	await _room(room)
	room.close()
	room.queue_free()
	await get_tree().create_timer(0.35, true, false, true).timeout
	await _sample("out")
	if _capture != null:
		var bus := AudioServer.get_bus_index(MIXER.SFX)
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i) == _capture:
				AudioServer.remove_bus_effect(bus, i)
				break
	print("VILLAGE SOUND CHECK: %s (%s)" % ["PASS" if _errors.is_empty() else "FAIL", _errors])
	get_tree().quit(0 if _errors.is_empty() else 1)


func _room(room) -> void:
	var v = room._view
	var stove = v.quirk
	stove._tick_fire(0.016)
	var fire: AudioStreamPlayer = stove._crackle
	var voice := fire.get_stream_playback()
	var restarts := 0
	for i in 36:
		stove._tick_fire(0.016)
		if voice != fire.get_stream_playback():
			restarts += 1
		voice = fire.get_stream_playback()
		if _capture != null:
			await get_tree().process_frame
	print("TOWN fire restarts ", restarts, "/36, played ", fire.get_playback_position())
	_want(fire.playing and restarts == 0, "fire continues over volume changes")
	var tap: AudioStreamPlayer = v._tap_snd
	voice = tap.get_stream_playback()
	var shut := tap.volume_db
	v.take_state({"d": true, "b": true}, true)
	_want(tap.volume_db > shut and tap.get_stream_playback() == voice, "opening the door does not restart the drip")
	var fan: AudioStreamPlayer = v._fan_snd
	voice = fan.get_stream_playback()
	v.take_state({"d": true, "b": true, "p": true}, true)
	_want(fan.playing and fan.get_stream_playback() == voice, "fan continues through a packet")
	await _sample("room")
	v.take_state({"d": false, "b": false, "p": false}, true)
	_want(not fan.playing, "switch off fan")
	_want(v._wall_snd.playing and v._amb2.playing, "neighbour and sign after dark")
	room.morning_now(8.0)
	stove._tick_fire(0.016)
	_want(not fire.playing and not v._wall_snd.playing and not v._amb2.playing, "night voices stop in the morning")
	v.tv_on = true
	v.tv_channel = v.TV_DAY.size() - 1
	v._toggle_tv(8.0)
	_want(not v.tv_on and not v._amb2.playing, "turning off a daytime set should not light the sign")


func _sample(label: String) -> void:
	if _capture == null:
		return
	await get_tree().create_timer(0.15, true, false, true).timeout
	_capture.clear_buffer()
	await get_tree().create_timer(0.3, true, false, true).timeout
	var frames := _capture.get_buffer(_capture.get_frames_available())
	var peak := 0.0
	var energy := 0.0
	for frame in frames:
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
		energy += frame.length_squared() * 0.5
	_want(not frames.is_empty(), "mixer did not supply samples for " + label)
	if label == "home" or label == "out":
		_want(peak < 0.00001, "ambience still audible at " + label)
	else:
		_want(peak > 0.00001 and peak < 1.0, "missing or clipped " + label)
	print("TOWN mix ", label, " frames=", frames.size(), " peak=", peak, " rms=", sqrt(energy / maxi(1, frames.size())))


func _want(ok: bool, label: String) -> void:
	if not ok:
		_errors.append(label)
