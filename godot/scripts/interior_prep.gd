extends RefCounted

## Room preparation for one interior (tent, cabin, toilet / shower block): which props
## are the mess and which the tidy version of each task, the collision bodies the
## cursor finds them by, and the InteriorTasks overlay that does the hovering and holding.
##
## The bed is registered once with its messy and tidy props. Everything else is the
## mess of the day (core/systems/mess_rules.gd): the interior registers named spots
## (`add_spot`), and each time the room's list changes the props for that list are
## built at those spots (`build_mess`), so the bottles are somewhere else every time.
##
## InteriorManager feeds `set_room()` with GuestManager.get_room_state(key) and listens
## to `task_completed`.

signal task_completed(task_id: String)

const INTERIOR_TASKS = preload("res://scripts/interior_tasks.gd")
const ROOM_RULES = preload("res://core/systems/room_rules.gd")
const CAMP_TEX := "res://assets/textury/camp/"

var tasks
var _nodes: Dictionary = {}   # task id -> {body, mess: [Node3D], tidy: [Node3D]}
var _spots: Dictionary = {}   # spot id -> {parent, pos, yaw, vertical}
var _built: Array = []        # nodes built for the current mess
var _signature := ""
var _room_key := ""
var _was_tidy: Dictionary = {}   # task id -> tidy last time


## How things come and go in a room, all of it in steps: what you pick up rises off the floor
## to your hand (or to the other warden's), what was worked away leaves a breath of dust, a
## pillow drops on the bed, a blanket unrolls from the bed's foot.
const STEP_SEC := 0.075


## Gone where it was, dust in its place.
func _dust_out(n: Node3D) -> void:
	n.visible = false
	if tasks == null or not n.is_inside_tree():
		return
	var width := 0.4
	var meshes: Array = []
	_collect_meshes(n, meshes)
	if not meshes.is_empty():
		width = (meshes[0] as MeshInstance3D).get_aabb().size.x
	tasks.puff(n.global_position, width)


## Up off the floor, turning its face to you, to `to` (INF: only up), then hidden and put back
## where it lay for the next time.
func _lift_out(n: Node3D, to: Vector3) -> void:
	if not n.is_inside_tree():
		n.visible = false
		return
	var rest := n.transform
	var from := n.global_transform
	var goal := to if to != Vector3.INF else from.origin + Vector3(0.0, 0.7, 0.0)
	var face := (goal - from.origin).normalized() if goal.distance_to(from.origin) > 0.05 else Vector3.UP
	var turned := Quaternion(from.basis.y.normalized(), face.slerp(from.basis.y.normalized(), 0.25).normalized()) if absf(from.basis.y.normalized().dot(face)) < 0.999 else Quaternion.IDENTITY
	var tw := n.create_tween()
	for k: float in [0.04, 0.16, 0.38, 0.68, 0.94]:
		tw.tween_callback(func():
			var b := Basis(Quaternion.IDENTITY.slerp(turned, minf(1.0, k * 1.6))) * from.basis
			n.global_transform = Transform3D(b.scaled(Vector3.ONE * lerpf(1.0, 0.5, k)), from.origin.lerp(goal, k)))
		tw.tween_interval(STEP_SEC)
	tw.tween_callback(func():
		n.visible = false
		n.transform = rest)


## Dropped into its place from a hand's breadth above, flattened as it lands.
func _drop_in(n: Node3D) -> void:
	var rest := n.transform
	n.visible = true
	var tw := n.create_tween()
	for k in [[0.24, 1.0], [0.17, 1.0], [0.06, 1.0], [0.0, 0.7], [0.0, 1.12], [0.0, 1.0]]:
		tw.tween_callback(func():
			n.transform = Transform3D(rest.basis * Basis.from_scale(Vector3(1.0, float(k[1]), 1.0)), rest.origin + Vector3(0.0, float(k[0]), 0.0)))
		tw.tween_interval(STEP_SEC * 0.8)


## Unrolled along the bed from its foot (the thing's own +Z, `long` metres), a roll at its
## front that flattens as it lands.
func _unroll(n: Node3D, long: float) -> void:
	var rest := n.transform
	n.visible = true
	var tw := n.create_tween()
	for k in [[0.45, 2.6], [0.68, 2.2], [0.88, 1.7], [1.04, 0.8], [1.0, 1.0]]:
		tw.tween_callback(func():
			n.transform = Transform3D(rest.basis * Basis.from_scale(Vector3(1.0, float(k[1]), float(k[0]))), rest.origin + rest.basis.z.normalized() * long * 0.5 * (1.0 - float(k[0]))))
		tw.tween_interval(STEP_SEC)


## Everything this prep put in the room (the mess, its click bodies) and its overlay,
## gone at once: the interior is making a new one for the next visit. Taken out of the
## tree now, not at the end of the frame, so the new mess's bodies are the only ones the
## cursor can hit (stale bodies under the new ones were "I can't click the poop").
func dispose() -> void:
	for n in _built:
		if is_instance_valid(n):
			var parent := (n as Node).get_parent()
			if parent != null:
				parent.remove_child(n)
			(n as Node).queue_free()
	_built.clear()
	_nodes.clear()
	if tasks != null and is_instance_valid(tasks):
		tasks.queue_free()
	tasks = null


## A thing of the room's own to put right (its bed): what is seen of it before (`mess`) and
## after (`tidy`), and on the way there: `stages` [{at: how much is done, off: [nodes], on:
## [nodes]}]. A node's meta "unroll": it comes unrolled, that long (a blanket).
func register(task_id: String, body: StaticBody3D, mess: Array, tidy: Array, stages: Array = []) -> void:
	_nodes[task_id] = {"body": body, "mess": mess, "tidy": tidy, "stages": stages, "share": 0.0}
	for s in stages:
		for n in s["on"]:
			if n != null and is_instance_valid(n):
				n.visible = false


## Job `task_id`'s things as they stand now: tidy, or as far as its work is. `live`: seen to
## change (you or another warden did it a moment ago), else simply so.
func _look(task_id: String, tidy: bool, live: bool) -> void:
	var e: Dictionary = _nodes[task_id]
	var want := {}       # node -> seen
	for n in e["mess"]:
		want[n] = not tidy
	for s in e.get("stages", []):
		var past: bool = not tidy and float(e.get("share", 0.0)) >= float(s["at"])
		for n in s["off"]:
			if past:
				want[n] = false
		for n in s["on"]:
			want[n] = past or bool(want.get(n, false))
	for n in e["tidy"]:
		want[n] = tidy or bool(want.get(n, false))
	var verb := str(e.get("verb", ""))
	var mine: bool = tasks != null and tasks.was_mine(task_id)
	for n in want.keys():
		if n == null or not is_instance_valid(n) or bool(n.visible) == bool(want[n]):
			continue
		if not live:
			n.visible = want[n]
		elif not want[n]:
			if e.get("dynamic", false) and verb in INTERIOR_TASKS.CLICK_VERBS and tasks != null:
				_lift_out(n, tasks.taken_to(task_id))
			elif e.get("dynamic", false):
				_dust_out(n)
			else:
				n.visible = false
		elif n.has_meta("unroll"):
			_unroll(n, float(n.get_meta("unroll")))
		else:
			_drop_in(n)
	if live and tidy and not mine and tasks != null:
		tasks.done_by_other(task_id)


## The work on `task_id` has come to `share` of it (interior_tasks).
func _stage(share: float, task_id: String) -> void:
	if not _nodes.has(task_id):
		return
	_nodes[task_id]["share"] = share
	if not _was_tidy.get(task_id, false):
		_look(task_id, false, share > 0.0)


## A place the mess can be: on the floor (`vertical` false: props lie at `pos`) or on a
## wall facing `yaw` (stains, writing); `room_floor` the room's floor (where something on
## the wall drops its bits: a smashed window's glass).
func add_spot(spot_id: String, parent: Node3D, pos: Vector3, yaw: float = 0.0, vertical: bool = false, room_floor: float = 0.04) -> void:
	_spots[spot_id] = {"parent": parent, "pos": pos, "yaw": yaw, "vertical": vertical, "floor": room_floor}


## Creates the overlay on `host` (the interior's CanvasLayer). Targets follow the room.
func setup_tasks(host: Node, camera: Camera3D, viewport: SubViewport, _kind: String = "") -> void:
	tasks = INTERIOR_TASKS.new()
	host.add_child(tasks)
	tasks.setup(camera, viewport)
	tasks.task_completed.connect(func(id: String): task_completed.emit(id))


## Undone tasks show their mess; done ones (or a ready / occupied room) the tidy props.
## A task done just now (it was untidy a moment ago, same room) is seen done (_look).
func set_room(room: Dictionary) -> void:
	var key := str(room.get("key", ""))
	var same_room := key == _room_key
	_room_key = key
	_rebuild_if_changed(room.get("tasks", []))
	var done: Array = room.get("done", [])
	var tidy_all := str(room.get("status", "")) == ROOM_RULES.STATUS_READY or bool(room.get("occupied", false))
	for task_id in _nodes.keys():
		var tidy := tidy_all or done.has(task_id)
		var just_now: bool = same_room and tidy and _was_tidy.get(task_id, true) == false
		_was_tidy[task_id] = tidy
		_look(task_id, tidy, just_now)
	if tasks != null:
		tasks.set_room(room)


func _rebuild_if_changed(list: Array) -> void:
	var sig := ",".join(list.map(func(t): return "%s:%s" % [t.get("id", ""), t.get("mess", "")]))
	if sig == _signature and tasks != null and not list.is_empty():
		return
	_signature = sig
	for n in _built:
		if is_instance_valid(n):
			var parent := (n as Node).get_parent()
			if parent != null:
				parent.remove_child(n)
			(n as Node).queue_free()
	_built.clear()
	for id in _nodes.keys():
		if _nodes[id].get("dynamic", false):
			_nodes.erase(id)
	if tasks != null:
		tasks.clear_targets()
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = sig.hash()
	for t in list:
		var id := str(t.get("id", ""))
		if _nodes.has(id) and not _nodes[id].get("dynamic", false):
			if tasks != null:
				var meshes: Array = []
				for n in _nodes[id]["mess"]:
					_collect_meshes(n, meshes)
				tasks.add_target(t, _nodes[id]["body"], meshes, _stage.bind(id))
			continue
		var spot: Dictionary = _spots.get(str(t.get("spot", id)), {})
		if spot.is_empty():
			continue
		var built := build_mess(spot["parent"], spot["pos"], str(t.get("mess", "papers")), seed_rng, float(spot["yaw"]), bool(spot["vertical"]), float(spot.get("floor", 0.04)))
		var root: Node3D = built["root"]
		var b: StaticBody3D = built["body"]
		_built.append(root)
		_built.append(b)
		_nodes[id] = {"body": b, "mess": [root], "tidy": [], "dynamic": true, "verb": str(t.get("verb", ""))}
		if tasks != null:
			var meshes2: Array = []
			_collect_meshes(root, meshes2)
			tasks.add_target(t, b, meshes2)


## The toilet scrub close-up is open over the room (the room keeps its keys to itself).
func is_scrubbing() -> bool:
	return tasks != null and tasks.is_scrubbing()


func is_busy() -> bool:
	return tasks != null and tasks.is_busy()


func play_room_ready() -> void:
	if tasks != null:
		tasks.play_room_ready()


func _collect_meshes(n: Node, out: Array) -> void:
	if n == null:
		return
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)


# ── the mess, by kind ─────────────────────────────────────────────────────────

## Things written on toilet doors. Mostly what you would expect; some not.
const DOOR_WRITING := [
	"PEPA WAS HERE 94", "SPARTA PRAHA", "KAREL + JANA", "NO PAPER AGAIN",
	"DONT DRINK THE TAP", "COUNT THE KIDS", "HE WHISTLES AT NIGHT", "VERA KNOWS",
	"WHO LOCKED STALL 3", "TRAMP SE NEVZDAVA", "AHOJ", "STAND STILL WHEN IT PASSES",
]


## Builds the props for one mess `kind` at `pos` under `parent`, plus the body the
## cursor finds it by. {root: Node3D, body: StaticBody3D}
static func build_mess(parent: Node3D, pos: Vector3, kind: String, rng: RandomNumberGenerator, yaw := 0.0, vertical := false, room_floor := 0.04) -> Dictionary:
	var root := Node3D.new()
	root.name = "Mess_%s" % kind
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	# Flat on the floor: a low box (a 0.22 m one stood in front of the mess behind it).
	var size := Vector3(0.5, 0.1, 0.5)
	var body_pos := pos + Vector3(0, size.y * 0.5 - 0.02, 0)
	match kind:
		# All mess is a Build-style floor sprite from Grok (assets/textury/mess): no boxes,
		# no 3D bottles (playtest 17. 10.: "rubbish only as sprites, no 3D boxes").
		"bottles":
			decal(root, "litter_bottles", 0.56, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"cans":
			decal(root, "litter_cans", 0.46, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"papers":
			decal(root, "litter_wrappers", 0.48, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"butts":
			decal(root, "litter_butts", 0.42, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"food":
			decal(root, "litter_food", 0.42, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"clothes":
			decal(root, "litter_clothes", 0.56, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"mud":
			decal(root, "dirt_footprints", 0.78, Vector3(0, 0.004, 0), rng.randf() * TAU)
			size = Vector3(0.7, 0.12, 0.7)
			body_pos = pos + Vector3(0, 0.04, 0)
		"sand":
			decal(root, "litter_sand", 0.62, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"vomit":
			decal(root, "dirt_vomit", 0.56, Vector3(0, 0.005, 0), rng.randf() * TAU, false, true)
		"piss":
			decal(root, "dirt_piss", 0.62, Vector3(0, 0.004, 0), rng.randf() * TAU, false, true)
			size = Vector3(0.7, 0.12, 0.7)
		"poop":
			decal(root, "dirt_poop", 0.6, Vector3(0, 0.005, 0), rng.randf() * TAU)
			size = Vector3(0.6, 0.15, 0.6)
		"wads":
			decal(root, "litter_toiletpaper", 0.46, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"mushrooms":
			decal(root, "litter_mushrooms", 0.42, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"toys":
			decal(root, "litter_toys", 0.54, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"ash":
			decal(root, "litter_ash", 0.44, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"sawdust":
			decal(root, "litter_sawdust", 0.62, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"toilet_grime":
			# `pos` is the top of the bowl; the stain runs down its front onto the floor.
			decal(root, "dirt_grime", 0.34, Vector3(0, 0.012, 0), rng.randf() * TAU)
			decal(root, "dirt_grime", 0.18, Vector3(0.0, -0.16, 0.205), 0.0, true)
			decal(root, "dirt_piss", 0.5, Vector3(_j(rng, 0.08), -pos.y + 0.048, 0.36), rng.randf() * TAU, false, true)
			size = Vector3(0.6, 0.75, 0.7)
			body_pos = pos + Vector3(0, -0.2, 0.1)
		"bowl_dirty":
			# `pos` is the top of the bowl: filth inside it, a brown stain down its front,
			# a wet patch at its foot.
			decal(root, "dirt_grime", 0.3, Vector3(0, 0.006, 0), rng.randf() * TAU)
			decal(root, "dirt_poop", 0.2, Vector3(_j(rng, 0.03), 0.01, _j(rng, 0.03)), rng.randf() * TAU)
			decal(root, "dirt_grime", 0.16, Vector3(0.0, -0.18, 0.2), 0.0, true)
			decal(root, "dirt_piss", 0.44, Vector3(_j(rng, 0.06), -pos.y + 0.046, 0.32), rng.randf() * TAU, false, true)
			size = Vector3(0.5, 0.5, 0.6)
			body_pos = pos + Vector3(0, -0.12, 0.05)
		"sink_grime":
			decal(root, "dirt_grime", 0.3, Vector3(0, 0.012, 0), rng.randf() * TAU)
			decal(root, "litter_hair", 0.14, Vector3(_j(rng, 0.05), 0.014, _j(rng, 0.03)), rng.randf() * TAU)
			size = Vector3(0.5, 0.3, 0.4)
			body_pos = pos
		"hair":
			decal(root, "litter_hair", 0.36, Vector3(0, 0.004, 0), rng.randf() * TAU, false, true)
			size = Vector3(0.4, 0.15, 0.4)
		"puddle":
			decal(root, "dirt_puddle", 0.72, Vector3(0, 0.004, 0), rng.randf() * TAU, false, true)
			size = Vector3(0.7, 0.12, 0.7)
			body_pos = pos + Vector3(0, 0.04, 0)
		"paper_out":
			decal(root, "litter_toiletroll", 0.5, Vector3(0, 0.004, 0), rng.randf() * TAU)
		"shower_mould":
			# On a wall: `pos` is on the surface, the props face +Z of the root.
			decal(root, "dirt_mould", rng.randf_range(0.6, 0.8), Vector3(_j(rng, 0.15), rng.randf_range(0.2, 0.6), 0.012), 0.0, true)
			decal(root, "dirt_mould", rng.randf_range(0.3, 0.45), Vector3(_j(rng, 0.25), rng.randf_range(-0.05, 0.9), 0.014), 0.0, true)
			size = Vector3(0.8, 1.2, 0.2)
			body_pos = pos + Vector3(0, 0.4, 0)
		"cobwebs":
			# Across a corner high up (the spot faces out of it): `pos` is the middle of
			# the web, its top edge under the ceiling.
			decal(root, "cobweb_corner", 1.0, Vector3.ZERO, 0.0, true)
			size = Vector3(1.0, 0.95, 0.14)
			body_pos = pos
		# The night the mushroom granny was in (mess_rules `mess.carnage`): her leavings.
		"blood":
			decal(root, _mess_or("carnage_blood", "dirt_puddle"), 0.92, Vector3(0, 0.005, 0), rng.randf() * TAU, false, true)
			size = Vector3(0.85, 0.12, 0.85)
			body_pos = pos + Vector3(0, 0.04, 0)
		"remains":
			decal(root, _mess_or("carnage_remains", "litter_clothes"), 0.66, Vector3(0, 0.006, 0), rng.randf() * TAU, false, true)
			size = Vector3(0.65, 0.18, 0.65)
		"spawn":
			decal(root, _mess_or("carnage_spawn", "litter_mushrooms"), 0.58, Vector3(0, 0.006, 0), rng.randf() * TAU)
		"bedding":
			decal(root, _mess_or("carnage_bedding", "litter_binbag"), 0.82, Vector3(0, 0.006, 0), rng.randf() * TAU, false, true)
			size = Vector3(0.75, 0.15, 0.75)
		"slit":
			# A real hole in the canvas, the night out there through it (tent_interior
			# _tick_tear feeds it the camp; Richard 3. 11.: "fakt dirou videt ven").
			if ResourceLoader.exists(MESS_TEX + "carnage_tear.png"):
				# Torn wide open, floor to near the ridge (Richard 3. 11.: a bigger hole); its
				# top corners go on into the slopes.
				tear(root, 1.1, Vector3(0, -0.07, 0))
				size = Vector3(1.0, 1.1, 0.12)
			else:
				decal(root, _mess_or("carnage_slit", "decal_scratches"), 0.66, Vector3.ZERO, 0.0, true)
				size = Vector3(0.66, 0.8, 0.12)
			body_pos = pos
		"handprints":
			decal(root, "decal_handprint", 0.55, Vector3.ZERO, 0.0, true)
			size = Vector3(0.6, 0.6, 0.12)
			body_pos = pos
		"smashed":
			# A window she smashed (the spot: on the inside of its glass, facing the room).
			# The panes themselves the room breaks (cabin_interior _tick_smashed); here the
			# glass on the floor under it, and the window to click.
			decal(root, _mess_or("carnage_glass_floor", "carnage_blood"), 0.8, Vector3(0, room_floor + 0.004 - pos.y, 0.42), rng.randf() * TAU, false, true)
			size = Vector3(1.0, 0.8, 0.16)
			body_pos = pos
		"graffiti":
			var lbl := Label3D.new()
			lbl.text = str(DOOR_WRITING[rng.randi_range(0, DOOR_WRITING.size() - 1)])
			lbl.font_size = 22
			lbl.pixel_size = 0.004
			lbl.outline_size = 0
			lbl.modulate = Color(0.08, 0.06, 0.06, 0.92) if rng.randf() < 0.7 else Color(0.5, 0.06, 0.04, 0.9)
			lbl.position = Vector3(0, 0, 0.012)
			lbl.rotation.z = _j(rng, 0.15)
			lbl.width = 140
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
			root.add_child(lbl)
			# A scribble under it, so the highlight has something to light.
			box(root, Vector3(0, -0.12, 0.006), Vector3(0.36, 0.02, 0.004), flat(Color(0.12, 0.1, 0.1)), Vector3(0, 0, _j(rng, 0.3)))
			size = Vector3(0.6, 0.6, 0.1)
			body_pos = pos
		"blocked":
			# `pos` is the top of the bowl, like toilet_grime.
			box(root, Vector3(0, 0.0, 0), Vector3(0.38, 0.02, 0.4), _wet(Color(0.32, 0.26, 0.12, 0.85)))
			box(root, Vector3(0, -pos.y + 0.006, 0.36), Vector3(0.5, 0.006, 0.5), _wet(Color(0.32, 0.26, 0.12, 0.7)))
			decal(root, "dirt_grime", 0.3, Vector3(0, 0.014, 0), rng.randf() * TAU)
			# The plunger left for you.
			_cylinder(root, Vector3(0.36, -pos.y + 0.34, 0.3), 0.012, 0.012, 0.6, false, flat(Color(0.55, 0.4, 0.22)), 0.0)
			_cylinder(root, Vector3(0.36, -pos.y + 0.03, 0.3), 0.05, 0.07, 0.06, false, flat(Color(0.6, 0.12, 0.1)), 0.0)
			size = Vector3(0.7, 0.8, 0.8)
			body_pos = pos + Vector3(0, -0.2, 0.15)
		"slop":
			# `pos` is the rim of the bucket: the lid off on the floor beside it, and what
			# is inside, nearly to the top.
			# (The cabin floor is 0.05 up; the spot is the rim, 0.33 above the floor.)
			var floor_y := -0.33
			_cylinder(root, Vector3(0, -0.005, 0), 0.15, 0.15, 0.006, false, _wet(Color(0.28, 0.22, 0.08, 0.95)), 0.0)
			_cylinder(root, Vector3(0.28, floor_y + 0.012, 0.06), 0.17, 0.17, 0.02, false, flat(Color(0.86, 0.84, 0.78)), 0.0)
			box(root, Vector3(_j(rng, 0.1) - 0.05, floor_y + 0.004, 0.22), Vector3(0.3, 0.006, 0.22), _wet(Color(0.3, 0.26, 0.1, 0.7)), Vector3(0, _j(rng, 0.6), 0))
			size = Vector3(0.5, 0.45, 0.5)
			body_pos = pos + Vector3(0, -0.15, 0)
		"showerhead":
			_cylinder(root, Vector3(0.1, 0.03, 0.1), 0.05, 0.07, 0.05, true, flat(Color(0.7, 0.74, 0.8)), 0.6)
			box(root, Vector3(0, 0.004, 0), Vector3(0.5, 0.004, 0.44), _wet(Color(0.2, 0.26, 0.3, 0.6)))
			size = Vector3(0.7, 0.3, 0.7)
		_:
			paper(root, Vector3.ZERO, 0.0)
	var b := StaticBody3D.new()
	b.name = "MessBody_%s" % kind
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	b.add_child(shape)
	b.position = body_pos
	b.rotation.y = yaw
	parent.add_child(b)
	return {"root": root, "body": b}


const MESS_WEAR = preload("res://scripts/rooms/mess_wear.gd")
const MESS_TEX := "res://assets/textury/mess/"
static var _decal_mats: Dictionary = {}

## The picture that stands for a job on the room's card (interior_tasks): a kind of mess by its
## main sprite here (as `_spot` lays it), the bed and the fixings by theirs in
## assets/textury/hud (tools/artgen prompts_day.tsv hud_job_icons).
const MESS_ICON := {"bottles": "litter_bottles", "cans": "litter_cans", "papers": "litter_wrappers",
	"butts": "litter_butts", "food": "litter_food", "clothes": "litter_clothes", "mud": "dirt_footprints",
	"sand": "litter_sand", "vomit": "dirt_vomit", "piss": "dirt_piss", "poop": "dirt_poop",
	"wads": "litter_toiletpaper", "mushrooms": "litter_mushrooms", "toys": "litter_toys", "ash": "litter_ash",
	"sawdust": "litter_sawdust", "toilet_grime": "dirt_grime", "bowl_dirty": "dirt_grime", "sink_grime": "dirt_grime",
	"hair": "litter_hair", "puddle": "dirt_puddle", "paper_out": "litter_toiletroll", "shower_mould": "dirt_mould",
	"cobwebs": "cobweb_corner", "blood": "carnage_blood", "remains": "carnage_remains", "spawn": "litter_mushrooms",
	"graffiti": "decal_scratches", "handprints": "decal_handprint", "smashed": "carnage_glass", "slit": "carnage_tear",
	"blocked": "dirt_poop"}
const JOB_ICON := {"bed": "job_bed", "showerhead": "job_showerhead", "slop": "job_slop", "bedding": "job_bedding"}
const HUD_TEX := "res://assets/textury/hud/"


## The picture for a job (`kind`: the task's mess, or "bed"), null when there is none.
static func job_icon(kind: String) -> Texture2D:
	var path := ""
	if JOB_ICON.has(kind):
		path = HUD_TEX + str(JOB_ICON[kind]) + ".png"
	elif MESS_ICON.has(kind):
		path = MESS_TEX + str(MESS_ICON[kind]) + ".png"
	return load(path) if path != "" and ResourceLoader.exists(path) else null


## `file` in assets/textury/mess when it is drawn, else `fallback`.
static func _mess_or(file: String, fallback: String) -> String:
	return file if ResourceLoader.exists(MESS_TEX + file + ".png") else fallback


## A floor sprite of mess (Build-engine style flat sprite): `file` in assets/textury/mess,
## `width` metres across, lying on the floor (or on a wall facing +Z: `vertical`). Wet
## ones (sick, piss) catch a little light. Its hover look is the same picture glowing
## (meta "hl_material", swapped in by interior_tasks), not a box round it.
static func decal(parent: Node3D, file: String, width: float, pos: Vector3, yaw := 0.0, vertical := false, wet := false) -> MeshInstance3D:
	var path := MESS_TEX + file + ".png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	var mi := MeshInstance3D.new()
	mi.name = "Decal_" + file
	var q := QuadMesh.new()
	var aspect := float(tex.get_height()) / float(tex.get_width()) if tex != null else 1.0
	q.size = Vector2(width, width * aspect)
	if not vertical:
		q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var key := "%s|%s" % [file, wet]
	if not _decal_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.25 if wet else 1.0
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if wet else BaseMaterial3D.SPECULAR_DISABLED
		var hl := m.duplicate() as StandardMaterial3D
		hl.emission_enabled = true
		hl.emission = Color(1.0, 0.85, 0.5)
		hl.emission_energy_multiplier = 0.16
		hl.emission_texture = tex
		_decal_mats[key] = [m, hl]
		MESS_WEAR.picture_of(tex)
	mi.material_override = _decal_mats[key][0]
	mi.set_meta("hl_material", _decal_mats[key][1])
	mi.set_meta("base_material", _decal_mats[key][0])
	# Room floors sit at 0.05 with rugs just above; the spots are given at 0.04.
	mi.position = pos + (Vector3.ZERO if vertical else Vector3(0, 0.022, 0))
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


## A bed's bedding as the guests left it, kicked off into a heap (12. 11.: boxes in the
## blanket's check read as a crate): its picture seen from above, lying on what is at `pos`
## (its top), `width` metres across. `kind`: "blanket" (the camp's checked wool one) or
## "sleepingbag" (a tent's); Grok, tools/artgen/prompts_day.tsv bedding_heap_*.
static func bedding_heap(parent: Node3D, kind: String, width: float, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	var mi := decal(parent, "bedding_heap_" + kind, width, pos, yaw)
	# Its glow under the pointer softer than a small mess's: at a small one's, a heap this
	# big went all but white in a lit tent.
	if not _decal_mats.has("soft|" + kind):
		var hl := (mi.get_meta("hl_material") as StandardMaterial3D).duplicate() as StandardMaterial3D
		hl.emission_energy_multiplier = 0.1
		_decal_mats["soft|" + kind] = hl
	mi.set_meta("hl_material", _decal_mats["soft|" + kind])
	return mi


## The canvas torn open (materials/tent_tear.gdshader): `width` metres across on a wall
## facing +Z. Its two materials (as it is, and its hover look) are the mesh's meta
## "tear_mats": the room gives them the camp to show through it (tent_interior).
static func tear(parent: Node3D, width: float, pos: Vector3) -> MeshInstance3D:
	var tex: Texture2D = load(MESS_TEX + "carnage_tear.png")
	var mi := MeshInstance3D.new()
	mi.name = "TentTear"
	var q := QuadMesh.new()
	q.size = Vector2(width, width * float(tex.get_height()) / float(tex.get_width()))
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://materials/tent_tear.gdshader")
	m.set_shader_parameter("tear_tex", tex)
	m.set_shader_parameter("texels", float(tex.get_width()))
	var hl := m.duplicate() as ShaderMaterial
	hl.set_shader_parameter("hl", 1.0)
	mi.material_override = m
	mi.set_meta("hl_material", hl)
	mi.set_meta("base_material", m)
	mi.set_meta("tear_mats", [m, hl])
	mi.position = pos
	parent.add_child(mi)
	return mi


## A window she smashed (the mess "smashed"), or whole again: its pane's material `mat`
## (materials/window_into.gdshader: the camp through it) without the old glass's tint and
## sheen, and the shards left in the frame, a picture a finger's breadth into the room
## from the pane `quad` (made beside it the first time, its meta "smashed_shards").
## Cabins and caravans alike.
static func smashed_window(quad: MeshInstance3D, mat: ShaderMaterial, size: Vector2, on: bool) -> void:
	if quad == null or not is_instance_valid(quad):
		return
	if mat != null:
		mat.set_shader_parameter("tint", Vector3.ONE if on else Vector3(0.95, 0.97, 0.97))
		mat.set_shader_parameter("sheen", 0.0 if on else 0.6)
	# Kept on the pane, not looked up by name (a caravan's panes are all "WindowGlass": the
	# tree renames them, and a name lookup found none and made new shards every frame).
	var shards = quad.get_meta("smashed_shards") if quad.has_meta("smashed_shards") else null
	if shards != null and not is_instance_valid(shards):
		shards = null
	if shards == null and on and ResourceLoader.exists(MESS_TEX + "carnage_glass.png"):
		shards = MeshInstance3D.new()
		shards.name = "SmashedShards"
		var q := QuadMesh.new()
		q.size = size
		shards.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(MESS_TEX + "carnage_glass.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.3
		shards.material_override = m
		shards.transform = quad.transform.translated_local(Vector3(0, 0, 0.012))
		quad.get_parent().add_child(shards)
		quad.set_meta("smashed_shards", shards)
	if shards != null:
		(shards as MeshInstance3D).visible = on


static func _j(rng: RandomNumberGenerator, r: float) -> float:
	return rng.randf_range(-r, r)


static func _wet(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	return m


# ── prop helpers ──────────────────────────────────────────────────────────────

static func body(parent: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	b.position = pos
	b.add_child(shape)
	parent.add_child(b)
	return b


static func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.rotation = rot
	m.material_override = mat
	parent.add_child(m)
	return m


static func cloth(parent: Node3D, pos: Vector3, mesh: Mesh, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	m.material_override = mat
	parent.add_child(m)
	return m


static func can(parent: Node3D, pos: Vector3, lying: bool, color: Color, yaw := 0.0) -> MeshInstance3D:
	return _cylinder(parent, pos, 0.032, 0.032, 0.12, lying, flat(color), yaw)


static func bottle(parent: Node3D, pos: Vector3, lying: bool, yaw := 0.0) -> MeshInstance3D:
	return _cylinder(parent, pos, 0.018, 0.038, 0.26, lying, flat(Color(0.22, 0.34, 0.16)), yaw)


static func paper(parent: Node3D, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	return box(parent, pos, Vector3(0.07, 0.05, 0.06), flat(Color(0.86, 0.84, 0.76)), Vector3(0.6, yaw, 0.3))


static func _cylinder(parent: Node3D, pos: Vector3, top: float, bottom: float, height: float, lying: bool, mat: Material, yaw: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = top
	cyl.bottom_radius = bottom
	cyl.height = height
	cyl.radial_segments = 8
	m.mesh = cyl
	m.position = pos + (Vector3(0, -height * 0.5 + bottom, 0) if lying else Vector3.ZERO)
	if lying:
		m.rotation = Vector3(0, yaw, PI * 0.5)
	m.material_override = mat
	parent.add_child(m)
	return m


static func flat(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.9
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


static func camp_material(file: String, tint: Color = Color(1, 1, 1), uv := Vector3.ONE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	mat.uv1_scale = uv
	if ResourceLoader.exists(CAMP_TEX + file):
		mat.albedo_texture = load(CAMP_TEX + file)
	mat.albedo_color = tint
	return mat
