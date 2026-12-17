extends Node3D

## A visit to each floor. The motel is a real Room with its own walker,
## curtains, radio, and four furnished rooms. Keep only weak references.
const ROOM := preload("res://scripts/town/town_room.gd")
const BLOCK := preload("res://scripts/town/motel_block.gd")

var _retired: Dictionary = {}


func _ready() -> void:
	var room := ROOM.new()
	add_child(room)
	room.set_process(false)
	var block := BLOCK.new()
	for i in [0, -1, 4, 2, 9, 11, 4]:
		room.motel_block = block if i == 0 else null
		room.motel_n = i
		var place := "motel" if i == 0 else ("motel_hall" if i < 0 else "motel_room")
		# As in the walk up to the door, without starting the arrival timers.
		room._make_up(place, 18.5)
		room._open = true
		_note(room._view, "%d%s" % [i, " again" if _retired.has(str(i)) else ""])
		room.close()
		await get_tree().process_frame
	block.free()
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
	print("MOTEL VISIT CHECK: %s (%d tracked, left %s)" % ["PASS" if leaks.is_empty() else "FAIL", _retired.size(), leaks])
	get_tree().quit(0 if leaks.is_empty() else 1)


func _note(view, tag: String) -> void:
	_retired[tag] = weakref(view)
	for key in ["radio", "quirk", "_walker", "_crew"]:
		if view.get(key) != null:
			_retired[tag + key] = weakref(view.get(key))
