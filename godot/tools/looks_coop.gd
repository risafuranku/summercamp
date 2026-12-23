extends "res://tools/coop_check.gd"

## What the wardens have on, seen by each other (scripts/coop/warden_looks.gd, coop.gd
## _hello, remote_player.gd): a host and two joining copies on this machine, the second of
## them later (run by tools/looks_coop.py).
##   - the host and the first joining warden each in a mix of four wardens' clothes;
##   - with both in the camp the host puts other trousers and another colour on;
##   - the third warden joins only then: they see the two as they are now, and both of them
##     see the third.
## Each writes what it has on itself and what it draws the others in: the look's number and
## colour, and a sum of every pixel of their figure from all sides in every pose.
##
##   godot --path godot res://tools/looks_coop.tscn -- --role=host|c1|c2 --out=DIR

const LOOKS := preload("res://scripts/coop/warden_looks.gd")
const LOOK := preload("res://scripts/coop/looks/warden_look.gd")
## Its own port: another co-op check may be running beside it.
const PORT_LOOKS := 24996
## Head, top, trousers, boots; the jacket's colour.
const WORN := {"host": [3, 2, 1, 0, 5], "c1": [1, 0, 3, 2, 3], "c2": [2, 3, 0, 1, 8]}
const CHANGED := [3, 2, 0, 0, 4]


func _ready() -> void:
	super._ready()
	if _role == "host":
		_steps = [["wait_menu"], ["coop_port"], ["looks_wear", WORN["host"]], ["call", "_on_menu_coop_host", []], ["wait_gameplay"], ["wait", 2.0],
			["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["clear", 10, 11, 7, 9], ["coop_place", 12, 13, 1.0], ["coop_signal", "host_up"],
			["looks_wait", 1], ["looks_write", "host_two"], ["coop_wait_file", "c1_two"],
			["looks_wear", CHANGED], ["wait", 1.0], ["coop_signal", "host_changed"], ["coop_wait_file", "c1_changed"],
			["looks_wait", 2], ["looks_write", "host_three"],
			["coop_wait_file", "c1_three"], ["coop_wait_file", "c2_three"], ["wait", 1.0]]
	elif _role == "c1":
		_steps = [["wait_menu"], ["coop_port"], ["looks_wear", WORN["c1"]], ["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0],
			["coop_place", 13, 13, 1.0],
			["looks_wait", 1], ["looks_write", "c1_two"], ["coop_wait_file", "host_changed"], ["wait", 1.0],
			["looks_wait", 1], ["looks_write", "c1_changed"],
			["looks_wait", 2], ["looks_write", "c1_three"],
			["coop_wait_file", "host_three"], ["coop_wait_file", "c2_three"], ["coop_leave"], ["wait", 1.0]]
	else:
		_steps = [["wait_menu"], ["coop_port"], ["looks_wear", WORN["c2"]], ["coop_wait_file", "c1_changed"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0],
			["coop_place", 12, 14, 1.0],
			["looks_wait", 2], ["coop_face_partner"], ["wait", 0.5], ["shot", "k_c2_three"], ["looks_write", "c2_three"],
			["coop_wait_file", "host_three"], ["coop_wait_file", "c1_three"], ["coop_leave"], ["wait", 1.0]]


func _condition_met(what: String) -> bool:
	if not what.begins_with("dressed"):
		return super._condition_met(what)
	if Time.get_ticks_msec() > _coop_wait_deadline:
		print("LOOKS COOP %s: gave up waiting for %s %s" % [_role, what, _seen()])
		get_tree().quit(1)
		return false
	var there := 0
	for id in Coop.others():
		var f: Node3D = Coop.figure_of(id)
		if f != null and f.visible and not bool(f.get("_look_due")) and f.get("_doom") != null:
			there += 1
	return there >= int(what.trim_prefix("dressed"))


func _run_step(step: Array) -> void:
	match str(step[0]):
		"coop_port":
			Coop.port = PORT_LOOKS
		"coop_join":
			_main.call("_on_menu_coop_join", "%s:%d" % [str(step[1]), PORT_LOOKS])
		"looks_wear":
			var w: Array = step[1]
			Coop.set_my_look(LOOK.of(int(w[0]), int(w[1]), int(w[2]), int(w[3])), int(w[4]))
		"looks_wait":
			_waiting_for = "dressed%d" % int(step[1])
			_coop_wait_deadline = Time.get_ticks_msec() + WAIT_MS * 3
		"looks_write":
			var mine := Coop.my_look()
			var f := FileAccess.open(_out_dir.path_join("%s.tmp" % step[1]), FileAccess.WRITE)
			f.store_string(JSON.stringify({"me": _drawn(int(mine["m"]), int(mine["c"])), "others": _seen()}))
			f.close()
			DirAccess.rename_absolute(_out_dir.path_join("%s.tmp" % step[1]), _out_dir.path_join(str(step[1])))
		_:
			super._run_step(step)


## The others as they are drawn here: from the figure itself, not from the look sent.
func _seen() -> Array:
	var out: Array = []
	for id in Coop.others():
		var f: Node3D = Coop.figure_of(id)
		if f == null or not f.visible:
			continue
		var row := _drawn(int(f.get("model")), int(f.get("color")))
		row["sent"] = [int(Coop.look_of(id)["m"]), int(Coop.look_of(id)["c"])]
		var doom = f.get("_doom")
		var on: Texture2D = doom.tex if doom != null else null
		row["on"] = hash(on.get_image().get_data()) if on != null else 0
		out.append(row)
	return out


## A look's number and colour with a sum of its pixels: the sheet of every side, and each
## pose's front.
func _drawn(model: int, color: int) -> Dictionary:
	var sheet: Texture2D = LOOKS.figure_set(model, color)["tex"]
	var poses := {}
	for p in ["stand", "row", "sit", "bed", "saw", "climb", "sweep"]:
		poses[p] = hash(LOOKS.texture(model, color, p).get_image().get_data())
	return {"look": [model, color], "sheet": hash(sheet.get_image().get_data()), "poses": poses}
