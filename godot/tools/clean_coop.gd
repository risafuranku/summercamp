extends "res://tools/coop_check.gd"

## Cleaning a room for two (scripts/rooms/mess_wear.gd, interior_manager.coop_room "ws"): both
## in the old cabin, the host mops half of a mess and lets go, and the other's floor is mopped
## in the same places to the pixel; the other finishes that very job, and it is gone and done
## on both. Then out in the camp (scripts/camp/outdoor_work.gd): the host saws half of a fallen
## branch, the other hears the strokes and sees as much of it gone, finishes it, and it is off
## the path on both. Tagged "CLEAN_TAG [tag, ...]" for tools/clean_coop.py.
##   godot --path godot res://tools/clean_coop.tscn -- --role=host --out=DIR

var _job := ""
var _sway := 0.0
var _stop_at := 2.0
var _saw_to := 0.0

const GESTURE = preload("res://scripts/ui/gesture.gd")
const OUTDOOR = preload("res://scripts/camp/outdoor_work.gd")


func _ready() -> void:
	super._ready()
	var out := [["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0]]
	if _role == "host":
		_steps = [["wait_menu"], ["coop_port"], ["coop_look", 0, 0], ["call", "_on_menu_coop_host", []], ["wait_gameplay"], ["wait", 2.0]] + out + [
			["coop_old_cabin"], ["wait", 1.0], ["coop_signal", "host_up"], ["coop_wait_file", "client_in"],
			["open_room", ROOM.x, ROOM.y], ["wait", 2.0], ["coop_signal", "host_inside"], ["coop_wait_file", "client_inside"], ["wait", 1.0],
			["clean_pick"], ["clean_tag", "host_before"], ["clean_work", 0.5], ["wait", 1.5], ["clean_tag", "host_half"], ["shot", "cl1_host_half"],
			["coop_signal", "host_half"], ["coop_wait_file", "client_done"], ["wait", 1.5],
			["clean_tag", "host_after"], ["shot", "cl3_host_after"], ["coop_signal", "host_seen"], ["wait", 1.0],
			["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 1.0], ["eval", "_day_events.debug_start('tree')"], ["yard_go"], ["wait", 1.0],
			["coop_signal", "host_yard"], ["coop_wait_file", "client_yard"], ["yard_tag", "yard_host_before"], ["yard_work", 0.5], ["wait", 2.0],
			["yard_tag", "yard_host_half"], ["shot", "cl4_yard_half"], ["coop_signal", "yard_half"], ["coop_wait_file", "yard_done"], ["wait", 3.0],
			["yard_tag", "yard_host_after"], ["coop_signal", "yard_seen"], ["wait", 1.0], ["eval", "get_tree().quit()"],
		]
	else:
		_steps = [["wait_menu"], ["coop_port"], ["coop_look", CLIENT_LOOK[0], CLIENT_LOOK[1]],
			["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0]] + out + [
			["coop_signal", "client_in"], ["coop_wait_file", "host_inside"], ["open_room", ROOM.x, ROOM.y], ["wait", 2.0],
			["clean_pick"], ["clean_tag", "client_before"], ["coop_signal", "client_inside"], ["coop_wait_file", "host_half"], ["wait", 1.5],
			["clean_tag", "client_half"], ["shot", "cl2_client_half"],
			["clean_work", 1.0], ["wait", 1.5], ["clean_tag", "client_after"], ["coop_signal", "client_done"],
			["coop_wait_file", "host_seen"], ["wait", 0.5], ["eval", "_interior_manager._cabin_interior.close_cabin()"],
			["coop_wait_file", "host_yard"], ["wait", 4.0], ["yard_go"], ["wait", 1.0], ["yard_tag", "yard_client_before"], ["coop_signal", "client_yard"],
			["coop_wait_file", "yard_half"], ["wait", 2.0], ["yard_tag", "yard_client_half"], ["shot", "cl5_yard_client"],
			["yard_work", 1.0], ["wait", 2.0], ["yard_tag", "yard_client_after"], ["coop_signal", "yard_done"],
			["coop_wait_file", "yard_seen"], ["wait", 0.5], ["eval", "get_tree().quit()"],
		]


func _tasks():
	return _main._interior_manager._cabin_interior._prep.tasks


func _run_step(step: Array) -> void:
	match str(step[0]):
		"clean_pick":
			# The same on both: the first by name of the jobs with a picture to mop or sweep.
			var ids: Array = _tasks()._targets.keys()
			ids.sort()
			for id in ids:
				var t: Dictionary = _tasks()._targets[id]
				if str(t["verb"]) in ["Mopping", "Sweeping", "Scraping"] and not bool(t["done"]) and (t["body"] as Node3D).is_visible_in_tree():
					_job = str(id)
					break
		"clean_work":
			_stop_at = float(step[1])
			_sway = 0.001
			_tasks().debug_aim = _job
			_main.debug_press_mouse(true)
			_wait_left = 12.0
		"clean_tag":
			print("CLEAN_TAG %s" % JSON.stringify([str(step[1])] + _tag()))
		"yard_go":
			_main._day_events.debug_goto(2.2)
		"yard_work":
			_saw_to = float(step[1])
			GESTURE.auto = true
			Input.action_press("interact")
			_wait_left = 14.0
		"yard_tag":
			print("CLEAN_TAG %s" % JSON.stringify([str(step[1])] + _yard()))
		_:
			super._run_step(step)


## The hand to and fro over the job, as a player's, until as much of it is done.
func _process(delta: float) -> void:
	if _sway > 0.0:
		_sway += delta
		var tasks = _tasks()
		var t: Dictionary = tasks._targets.get(_job, {})
		if t.is_empty() or bool(t["done"]) or tasks.share_of(_job) >= _stop_at:
			_sway = 0.0
			_wait_left = 0.2
			_main.debug_press_mouse(false)
		else:
			var at: Vector2 = tasks._camera.unproject_position((t["body"] as Node3D).global_position)
			tasks.debug_pointer = at + Vector2(sin(_sway * 9.0) * 80.0, cos(_sway * 5.0) * 14.0)
	if _saw_to > 0.0:
		var branch := _branch()
		if branch.is_empty() or str(branch["state"]) != "open" or float(branch.get("work", 0.0)) >= _saw_to:
			_saw_to = 0.0
			_wait_left = 0.2
			GESTURE.auto = false
			Input.action_release("interact")
	super._process(delta)


func _branch() -> Dictionary:
	for ev in _main._day_events._events:
		if str(ev["kind"]) == "tree":
			return ev
	return {}


## The branch: how it stands, how much of it is done, how many of its pieces are left, and
## whether another warden's strokes were heard here.
func _yard() -> Array:
	var ev := _branch()
	if ev.is_empty():
		return ["none", 0.0, 0, false]
	var left := 0
	var root = _main._day_events._props.get(int(ev["id"]), null)
	if root != null and is_instance_valid(root):
		for n in (root as Node3D).find_children("*", "Node3D", true, false):
			if n.has_meta("piece") and (n as Node3D).visible:
				left += 1
	var work = OUTDOOR.of(_main._day_events._world())
	var theirs: bool = work != null and work._voices.keys().any(func(k): return not str(k) in ["", "done"])
	return [str(ev["state"]), snappedf(float(ev.get("work", 0.0)), 0.01), left, theirs]


## The job, how many steps of it are done, what its picture looks like now, is it done.
func _tag() -> Array:
	var tasks = _tasks()
	var t: Dictionary = tasks._targets.get(_job, {})
	if t.is_empty():
		return [_job, 0, "", true]
	var work = tasks._work_of(_job)
	var h := 0
	for l in work._layers:
		if l.has("img"):
			h = hash([h, hash((l["img"] as Image).get_data())])
	return [_job, work.steps.size(), str(h), bool(t["done"])]
