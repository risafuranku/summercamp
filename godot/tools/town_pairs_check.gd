extends Node3D

## A room in a SubViewport does not necessarily stand at the world origin. A visible
## flag alone did not catch wardens standing hundreds of metres from the counter.
const ROOM := preload("res://scripts/town/town_room.gd")
const MATES := preload("res://scripts/town/room_mates.gd")
const FIGURE := preload("res://scripts/coop/remote_player.gd")
const TRIP := preload("res://scripts/town/town_trip.gd")
const IDS := [26, 34, 57]

var _errors := 0
var _checks := 0


func _want(ok: bool, why: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		if _errors < 10:
			push_error("TOWN PAIRS: " + why)


func _ready() -> void:
	var room := ROOM.new()
	add_child(room)
	room.set_process(false)
	var floor3 := Node3D.new()
	room._space.add_child(floor3)
	room._root = floor3
	room._open = true
	for yaw in [0.0, -1.72, 0.63]:
		floor3.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO if yaw == 0.0 else Vector3(-481.3, 42.6, 953.2))
		for view in [ROOM.JEDNOTA_VIEW, ROOM.PUB_VIEW, ROOM.KIOSK_VIEW, ROOM.CHAPEL_VIEW, ROOM.WC_VIEW, null]:
			room._view = view.new(room) if view != null else null
			room._cam.position = Vector3(0, 1.6, 1)
			room.coop_mates(IDS)
			var places: Array[Vector3] = []
			for id in IDS:
				var fig: Node3D = room._mates[id]
				var here := floor3.to_local(fig.global_position)
				var name3: String = view.resource_path.get_file() if view != null else "plain"
				_want(fig.is_visible_in_tree() and here.length() < 5.0 and absf(here.y) < 0.01, "%s at %s" % [name3, here])
				for other in places:
					_want(here.distance_to(other) > 0.42, "%s pair at %s" % [name3, here])
				places.append(here)
			room.coop_mates([])
			_want(room._mates.is_empty(), "empty after leaving")
		_walk(room, floor3)
		_shared_door(room, floor3)
	_bus(floor3)
	room._open = false
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("TOWN PAIRS CHECK: %s (%d errors in %d checks)" % ["PASS" if _errors == 0 else "FAIL", _errors, _checks])
	get_tree().quit(0 if _errors == 0 else 1)


func _walk(room, floor3: Node3D) -> void:
	var crew := MATES.new(room, {"door": {"at": Vector3(1, 1.6, 1)}, "desk": {"at": Vector3(2, 1.6, 1)}}, [["door", "desk"]], "door")
	var fig := FIGURE.new()
	fig.setup(1, 0, true)
	floor3.add_child(fig)
	crew.put(4, fig, "door")
	fig._process(0.1)
	_want(fig.is_visible_in_tree() and fig.position.distance_to(Vector3(1, 0, 1)) < 0.01, "motel arrival at %s" % fig.position)
	crew.walk(4, "desk")
	crew.tick(0.4)
	var sample: Dictionary = fig._buf.back().s
	var expected := floor3.to_global(Vector3(1.5, 0, 1))
	_want((sample.p + Vector3.UP * FIGURE.FEET_Y).distance_to(expected) < 0.01, "motel steps at %s" % sample.p)
	var facing := Basis(Vector3.UP, sample.y) * Vector3.FORWARD
	_want(facing.dot(floor3.global_basis.x) > 0.999, "motel walk faces along the corridor")
	crew.leave(4, [Vector3.ONE], func(): fig.queue_free())
	var back := FIGURE.new()
	back.setup(1, 0, true)
	floor3.add_child(back)
	crew.put(4, back, "door")
	crew.tick(0.1)
	_want(crew.mates.has(4) and crew.mates[4].fig == back and fig.is_queued_for_deletion(), "quick return through the door")
	back.queue_free()


func _shared_door(room, floor3: Node3D) -> void:
	var hall := ROOM.MOTEL_HALL
	var crew := MATES.new(room, hall.spots(), hall.ways(), "lobby")
	room._cam.position = crew.feet("junction") + Vector3.UP * 1.6
	var places: Array[Vector3] = [room._cam.position - Vector3.UP * 1.6]
	for id in IDS:
		var fig := FIGURE.new()
		fig.setup(1, 0, true)
		floor3.add_child(fig)
		crew.put(id, fig, "junction")
		fig._process(0.1)
		for p in places:
			_want(p.distance_to(fig.position) > 0.64, "four at the junction %s, %s" % [p, fig.position])
		places.append(fig.position)
		fig.queue_free()


func _bus(floor3: Node3D) -> void:
	var xf := floor3.global_transform
	for kerb in [xf.basis.z, -xf.basis.z, Vector3(1, 0.05, 0)]:
		var places: Array[Vector3] = []
		for player in 4:
			var p := TRIP.step_down(xf, player, kerb)
			_want(p.origin.y == xf.origin.y and p.basis == xf.basis, "step height and view")
			for other in places:
				_want(other.distance_to(p.origin) > 1.0, "room beside the bus for four")
			places.append(p.origin)
	for state in [{"in": true}, {"in": true, "at_stop": true}, {"in": false}]:
		var fig := FIGURE.new()
		fig.setup(1, 0)
		floor3.add_child(fig)
		state["p"] = xf.origin
		fig.push_state(state)
		fig._process(0.1)
		_want(fig.is_visible_in_tree() == (not state["in"] or state.has("at_stop")), "standing by the ticket machine")
		fig.queue_free()
