extends Control

## Room preparation inside an interior (tent, cabin): the things that need doing glow
## faintly under the cursor; hold the left mouse button on one and work it with the job's
## gesture (scripts/ui/gesture.gd: the broom to and fro, the brush round, the bed picked
## up and patted; the brief of 21. 10.): the mess goes from where the tool goes
## (scripts/rooms/mess_wear.gd), bits of it fly (mess_bits.gd), a mop leaves the floor wet
## (wet_patch.gd), every stroke is heard and a pixel ring round the cursor fills a dot
## further; stand still and after a few seconds a see-through hand shows the motion. When
## the ring closes the thing is done (the interior swaps its look) and the checklist ticks.
##
## The interior owns the 3D: it registers each target with a collision body and the
## meshes to highlight, and listens to `task_completed`. Rules (what tasks exist, how
## long they take) come from core/systems/room_rules.gd through GuestManager.

const INSTANCE = preload("res://scripts/instance/instance.gd")
signal task_completed(task_id: String)

const PROMPT = preload("res://scripts/input/prompt.gd")
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const PREP = preload("res://scripts/interior_prep.gd")
## The room's card (12. 11.: it was a list of sentences, "[ ] Sweep up the cigarette ends" ten
## times over): the room, how it stands, then what is left as pictures of it (the mess's own
## sprite; a count when there is more than one of a kind), the done ones dark with a tick. What
## a picture is, the prompt under the pointer says when you look at the thing.
## (12 HUD pixels: at 18 the card took half the view's width, 12. 11.)
const ICON_VP := 12
## Pictures a row at most: more go on under (the card no wider than its heading, about).
const ICONS_A_ROW := 6
## A room that is ready or taken has nothing on its card to do: it goes after this long.
const CARD_DONE_HOLD_SEC := 2.5
const CARD_FADE_SEC := 0.4
const TICK_PATH := "res://assets/textury/hud/job_tick.png"
const WORK_HAND = preload("res://scripts/ui/work_hand.gd")
const GESTURE = preload("res://scripts/ui/gesture.gd")
const WEAR = preload("res://scripts/rooms/mess_wear.gd")
const BITS = preload("res://scripts/rooms/mess_bits.gd")
const WET = preload("res://scripts/rooms/wet_patch.gd")
## Work that leaves the floor (or the tiles) wet.
const WETS := ["Mopping", "Wiping", "Scrubbing"]
const SCRUB = preload("res://scripts/scrub_minigame.gd")
## The thing being worked on shakes in steps, this many a second (see work_hand.gd).
const SHAKE_FPS := 10.0
const SFX_DIR := "res://assets/sfx/rooms/"
const SFX_BY_TASK := {"bed": "task_bed.mp3", "floor": "task_litter.mp3", "bathroom": "task_scrub.mp3"}
## A stroke of the work, and a thing taken in the hand, by what it is (sfx/rooms/work/
## <name>_1.mp3, _2...: one after another, never the same twice in a row). The work without
## a set of its own plays its job's loop while the hand goes.
const WORK_SFX := {"Sweeping": "sweep", "Mopping": "mop", "Wiping": "wipe", "Scraping": "scrape", "Scrubbing": "scrub",
	"Making the bed": "bed", "Rolling out": "bed", "Making up": "bed"}
const TAKE_SFX := {"cans": "take_can", "bottles": "take_glass", "papers": "take_paper", "wads": "take_paper", "clothes": "take_cloth",
	"bedding": "take_cloth", "remains": "take_soft", "mushrooms": "take_soft", "toys": "take_toy"}
const SFX_DONE := "task_done.mp3"
const SFX_READY := "room_ready.mp3"
const RING_DOTS := 16
## Picked up with one click, no gesture (playtest 21. 10.: "picking up the mess just a
## click; I can't move the mouse enough to clear the cans").
const CLICK_VERBS := ["Picking up", "Clearing up", "Bagging", "Throwing out"]
## Missed by the ray, a thing of the mess this close on the screen (a share of the view's
## height) is still taken: cans far off are a few pixels.
const MAGNET := 0.07

var _camera: Camera3D
var _viewport: SubViewport
var _targets: Dictionary = {}   # task_id -> {body, meshes, label, verb, seconds, done}
var _hover := ""
var _holding := ""
var _progress := 0.0
var _room_label := ""
var _room_status := ""
var _highlight: StandardMaterial3D
var _work_player: AudioStreamPlayer
var _one_shot: AudioStreamPlayer
var _scale := 3
var _checklist: VBoxContainer
var _prompt: Label
var _t := 0.0
var _hand: Control
var _shake_acc := 0.0
var _shaken: Dictionary = {}   # MeshInstance3D -> its rest position
## Toilets are scrubbed close up (scripts/scrub_minigame.gd), not held.
var _scrub
var _lmb_was := false
var _scrub_seed := 0
var _gesture = GESTURE.new()
var _mouse_last := Vector2.INF
## Where the tool is on the thing worked on (the world), and which way it goes.
var _tool_at := Vector3.INF
var _tool_way := Vector3.RIGHT
## Where the pointer took hold: the ring stays by the thing while the hand goes about.
var _hold_at := Vector2.ZERO
var _bits: Node3D
var _wet: Dictionary = {}       # task id -> its wet patch
var _there: AudioStreamPlayer3D # the other wardens' work in the room
## The job you finished last, and one just taken in the hand (the others see you at it).
var _mine := ""
var _taking := ""
## Co-op: where the other warden stands in the room (what they pick up goes there).
var partner_spot := Vector3.INF
static var _sounds: Dictionary = {}
static var _sound_turn: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_to_group("room_tasks")


func setup(camera: Camera3D, viewport: SubViewport) -> void:
	_camera = camera
	_viewport = viewport
	_highlight = StandardMaterial3D.new()
	_highlight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_highlight.albedo_color = Color(1.0, 0.85, 0.45, 0.32)
	_highlight.cull_mode = BaseMaterial3D.CULL_DISABLED
	_work_player = AudioStreamPlayer.new()
	_work_player.volume_db = -4.0
	add_child(_work_player)
	_one_shot = AudioStreamPlayer.new()
	_one_shot.volume_db = -3.0
	add_child(_one_shot)
	_hand = WORK_HAND.new()
	_hand.show_behind_parent = true
	_hand.name = "WorkHand"
	add_child(_hand)
	for n in WORK_SFX.values() + TAKE_SFX.values():
		_sounds_of(str(n))
	_build_overlay()


func clear_targets() -> void:
	_set_hover("")
	_cancel_hold()
	for id in _targets.keys():
		_undo_work(id)
	_targets.clear()


## One thing to do. `body` is what the cursor ray hits; `meshes` light up on hover; `stage`
## is told how much of it is done (0..1) as the work goes (interior_prep: a bed half made).
func add_target(task: Dictionary, body: CollisionObject3D, meshes: Array, stage := Callable()) -> void:
	var id := str(task.get("id", ""))
	_targets[id] = {
		"body": body,
		"meshes": meshes,
		"label": str(task.get("label", id)),
		"verb": str(task.get("verb", "Working")),
		"seconds": float(task.get("seconds", 1.5)),
		"sfx": str(task.get("sfx", SFX_BY_TASK.get(id, "task_litter.mp3"))),
		"scrub": bool(task.get("scrub", false)),
		"mess": str(task.get("mess", "")),
		"stage": stage,
		"work": null,
		"done": false,
	}


## The room's state from GuestManager.get_room_state(): label, status, which are done.
func set_room(room: Dictionary) -> void:
	_room_label = str(room.get("label", ""))
	_room_status = str(room.get("status", ""))
	var done: Array = room.get("done", [])
	var occupied := bool(room.get("occupied", false))
	for id in _targets.keys():
		var was: bool = _targets[id]["done"]
		_targets[id]["done"] = done.has(id) or _room_status == "ready" or occupied
		# To do again (the same room dirty once more): as the guests left it.
		if was and not _targets[id]["done"]:
			_undo_work(id)
	_refresh_checklist(room)


func is_busy() -> bool:
	return not _hover.is_empty()


## The scrub close-up is open over the room.
func is_scrubbing() -> bool:
	return _scrub != null and _scrub.is_open()


## Walking through a door (the cabin's bathroom): nothing is hovered or worked on the way.
func pause(on: bool) -> void:
	if on:
		if not _holding.is_empty():
			_let_go()
		_set_hover("")
		if _prompt != null:
			_prompt.visible = false
		queue_redraw()
	set_process(not on)


## Co-op: the jobs the other wardens' hands are on in this room (InteriorManager.coop_partner):
## not yours to take while they are at it.
var coop_taken: Array = []


## The job your hands are on now ("" when none): held, or the bowl being scrubbed.
## Co-op shows the other warden at it (InteriorManager.coop_partner).
func working_on() -> String:
	if not _holding.is_empty():
		return _holding
	if is_scrubbing() and _scrub.get("_task") != null:
		return str(_scrub.get("_task"))
	return _taking


## Co-op: what is begun in this room and not done, by job (mess_wear.packed), for the others
## to see the same half-swept floor.
func work_state() -> Dictionary:
	var out := {}
	for id in _targets.keys():
		var w = _targets[id]["work"]
		if w != null and not bool(_targets[id]["done"]) and not w.steps.is_empty():
			out[id] = w.packed()
	return out


## Co-op: the work begun as another warden's machine has it (work_state): done to ours too,
## seen and heard.
func coop_work(works: Dictionary) -> void:
	for id in works.keys():
		if not _targets.has(id) or bool(_targets[id]["done"]) or id == _holding:
			continue
		var w = _work_of(id)
		var had: int = w.steps.size()
		var took: Dictionary = w.take_over(works[id])
		var now: int = w.steps.size()
		if now == had:
			continue
		_worked(id, took, now - had <= 3)
		# (Begun before you came in: its look, not its sound.)
		if now - had <= 3 and now / WEAR.STEPS_A_STROKE != had / WEAR.STEPS_A_STROKE:
			_stroke_sound(_targets[id], false)


## Did you do job `id` just now (its thing goes in your hand, not another warden's)?
func was_mine(id: String) -> bool:
	return _mine == id


## Where a thing picked up goes: into your hand, or to the warden who took it (INF: up).
func taken_to(id: String) -> Vector3:
	if was_mine(id) and _camera != null and _camera.is_inside_tree():
		return _camera.global_transform * Vector3(0.1, -0.34, -0.6)
	return partner_spot


## Another warden finished job `id`: heard where it was.
func done_by_other(id: String) -> void:
	if _targets.has(id):
		_play_there(_take_sound(_targets[id]), _targets[id])


## The dust where a thing was (interior_prep).
func puff(at: Vector3, width: float) -> void:
	_bits_node().puff(at, width)


## How much of job `id` is done (0..1): let go, it is kept (playtest 30. 10.: it all went,
## "I must start again").
func share_of(id: String) -> float:
	var w = _targets.get(id, {}).get("work", null)
	return w.share() if w != null else 0.0


## Where a job's mess is (its body, in the room's own world) and how it is done:
## {pos: Vector3, verb: String}, or {} when the room has no such job.
func target_info(id: String) -> Dictionary:
	var t: Dictionary = _targets.get(id, {})
	var body = t.get("body", null)
	if body == null or not is_instance_valid(body) or not (body as Node3D).is_inside_tree():
		return {}
	return {"pos": (body as Node3D).global_position, "verb": str(t.get("verb", "")), "done": bool(t.get("done", false))}


## The interior's day / room key: the same bowl gets new filth on a new day.
func set_scrub_seed(seed: int) -> void:
	_scrub_seed = seed


func _open_scrub(id: String) -> void:
	if _scrub == null:
		_scrub = SCRUB.new()
		add_child(_scrub)
		_scrub.finished.connect(func(done_id: String):
			if _targets.has(done_id) and not _targets[done_id]["done"]:
				_finish(done_id))
	_cancel_hold()
	_set_hover("")
	_scrub.open(id, absi(("%s|%d" % [id, _scrub_seed]).hash()))


func _process(delta: float) -> void:
	_t += delta
	if not is_visible_in_tree() or _camera == null:
		return
	var lmb_now = INSTANCE.input(self).is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var pressed_now = lmb_now and not _lmb_was
	_lmb_was = lmb_now
	# The pause menu over the room (a co-op camp is not paused), the bag and the PDA: their
	# clicks are their own.
	if HandCursor.taken(self):
		if _holding.is_empty():
			_set_hover("")
		return
	if is_scrubbing():
		_prompt.visible = false
		queue_redraw()
		return
	var hit := _target_under_cursor()
	if hit != "" and coop_taken.has(hit) and hit != _holding:
		hit = ""
	if _holding.is_empty():
		_set_hover(hit)
	var lmb = INSTANCE.input(self).is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if pressed_now and not _hover.is_empty() and _holding.is_empty() and bool(_targets[_hover].get("scrub", false)):
		_open_scrub(_hover)
		return
	if pressed_now and not _hover.is_empty() and _holding.is_empty() and str(_targets[_hover].get("verb", "")) in CLICK_VERBS:
		_pick_up(_hover)
		return
	if lmb and not _hover.is_empty() and not bool(_targets[_hover].get("scrub", false)) and (_holding.is_empty() or _holding == _hover):
		if _holding.is_empty():
			_start_hold(_hover)
		# Begun on the thing, the work goes on wherever the hand wanders while the button is
		# held (playtest 30. 10.: "a small hitbox, I slip off it and must start again"); it
		# stops only when the thing was done meanwhile (by the other warden).
		if bool(_targets[_holding].get("done", false)):
			_cancel_hold()
		else:
			var m := _pointer()
			var motion := m - _mouse_last if _mouse_last != Vector2.INF else Vector2.ZERO
			_mouse_last = m
			var t: Dictionary = _targets[_holding]
			var work = _work_of(_holding)
			var high := get_viewport().get_visible_rect().size.y
			var need := float(GESTURE.strokes_for(float(t["seconds"])))
			var strokes: int = _gesture.feed(motion, delta, high)
			_feel_tool(work, m)
			if strokes > 0:
				_progress += float(strokes) / need
				if not work.has_picture():
					_hand.stroke()
				_stroke_sound(t, true)
			elif _gesture.idle > 0.9 and _work_player.playing and not WORK_SFX.has(str(t["verb"])):
				_work_player.stop()
			# The mess goes as the tool goes, not only when a stroke is over.
			_work_up_to(_holding, _progress + _gesture.part(high) / need)
			_hand.aim(m)
			_hand.gesture_offset = Vector2.ZERO
			_hand.ghost_kind = _gesture.kind if _gesture.idle > 2.4 else ""
			if _gesture.idle < 0.4 and not work.has_picture():
				_shake(t, delta)
			if _progress >= 1.0:
				_finish(_holding)
	elif not lmb and not _holding.is_empty():
		_let_go()
	# Gentle pulse on the hovered thing.
	if _highlight != null:
		_highlight.albedo_color.a = 0.12 + 0.08 * (0.5 + 0.5 * sin(_t * 5.0))
	# (The name of the job until you take hold of it; then the ring.)
	_prompt.visible = not _hover.is_empty() and _holding.is_empty()
	if _prompt.visible:
		var target: Dictionary = _targets[_hover]
		var how := "CLICK" if bool(target.get("scrub", false)) or str(target.get("verb", "")) in CLICK_VERBS else "[LMB]"
		# Each piece translated before it is upper-cased and put together (in Czech the
		# whole line was never found: "[LMB]  MAKE THE BED", the playtest of 30. 10.).
		_prompt.text = "%s  %s" % [PROMPT.swap(tr(how)), tr(str(target["label"])).to_upper()]
		var m := _pointer()
		_prompt.position = (m + Vector2(-_prompt.size.x * 0.5, 16.0 * _scale)).floor()
	queue_redraw()


func _draw() -> void:
	if _holding.is_empty():
		return
	var radius := 9.0 * _scale
	var m := (_hold_at + Vector2(0.0, 26.0 * _scale)).clamp(Vector2.ONE * radius * 1.5, size - Vector2.ONE * radius * 1.5).floor()
	var dot := float(_scale) * 2.0
	var lit := int(floor(_progress * RING_DOTS))
	for i in RING_DOTS:
		var a := -PI * 0.5 + TAU * float(i) / float(RING_DOTS)
		var p := (m + Vector2(cos(a), sin(a)) * radius - Vector2(dot, dot) * 0.5).floor()
		draw_rect(Rect2(p + Vector2(_scale, _scale), Vector2(dot, dot)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p, Vector2(dot, dot)), RETRO_UI.C_AMBER if i < lit else Color(0.25, 0.22, 0.18, 0.9))


# ── internals ─────────────────────────────────────────────────────────────────

## Shot driver (tools/coop_check.gd): the job the cursor is taken to be on ("" the real
## cursor). Two copies of the game on one desktop share the one OS cursor.
var debug_aim := ""
## Tools: the pointer is here whatever the system's cursor does (it does not move on the
## hidden desktop the pictures are taken on); INF: the real one.
var debug_pointer := Vector2.INF


func _pointer() -> Vector2:
	return debug_pointer if debug_pointer != Vector2.INF else get_viewport().get_mouse_position()


func _target_under_cursor() -> String:
	if debug_aim != "" and _targets.has(debug_aim):
		return "" if bool(_targets[debug_aim].get("done", false)) else debug_aim
	# A SubViewport with its own world returns null from get_world_3d(); ask the camera.
	if _viewport == null or _camera.get_world_3d() == null:
		return ""
	var screen := get_viewport().get_visible_rect().size
	if screen.x <= 0.0 or screen.y <= 0.0:
		return ""
	var m := _pointer()
	var local := Vector2(clampf(m.x / screen.x, 0.0, 1.0) * float(_viewport.size.x), clampf(m.y / screen.y, 0.0, 1.0) * float(_viewport.size.y))
	return str(_pick(local)[0])


## Shot driver: for every task, what a ray at its own mess hits ([id, hit, collider]).
func debug_probe() -> Array:
	var out := []
	for id in _targets.keys():
		var t: Dictionary = _targets[id]
		var at: Vector3 = (t["body"] as Node3D).global_position
		for mm in t["meshes"]:
			if mm is MeshInstance3D and is_instance_valid(mm) and (mm as Node3D).is_visible_in_tree():
				at = (mm as Node3D).global_position
				break
		if _camera.is_position_behind(at):
			out.append([id, "behind", ""])
			continue
		var r: Array = _pick(_camera.unproject_position(at))
		out.append([id, r[0], r[1], t["done"]])
	return out


## The task whose body a ray through `local` (the interior viewport's pixels) hits
## first, and the name of what it hit.
func _pick(local: Vector2) -> Array:
	var from := _camera.project_ray_origin(local)
	var q := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(local) * 6.0)
	q.collide_with_areas = false
	# Things already done (a made bed, a scrubbed toilet) must not hide the mess behind them.
	var skip: Array[RID] = []
	for id in _targets.keys():
		var b = _targets[id]["body"]
		if _targets[id]["done"] and b != null and is_instance_valid(b):
			skip.append((b as CollisionObject3D).get_rid())
	# Through everything else on the ray (the bed you lie down on, a heap's big box), and of
	# the mess it passes, the smallest: the cans by the sleeping bag, not the bag (playtest
	# 18. 10.: in the tents the bed's bodies took every click meant for the litter).
	var space := _camera.get_world_3d().direct_space_state
	var first_name := ""
	var best := ""
	var best_size := INF
	for _i in 8:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var collider = hit.get("collider")
		if first_name == "":
			first_name = str(collider.get_path()) if collider is Node else str(collider)
		var id := _target_of(collider)
		if id != "":
			var size := _body_size(collider)
			if size < best_size:
				best = id
				best_size = size
		skip.append(hit.get("rid"))
	if best != "":
		return [best, str((_targets[best]["body"] as Node).name)]
	# Nothing on the ray: the nearest of the mess on the screen, if it is close enough.
	var reach := MAGNET * float(_viewport.size.y)
	for id in _targets.keys():
		var t: Dictionary = _targets[id]
		var b = t["body"]
		if t["done"] or bool(t.get("scrub", false)) or coop_taken.has(id) or b == null or not is_instance_valid(b) or not (b as Node3D).is_visible_in_tree():
			continue
		var at: Vector3 = (b as Node3D).global_position
		if _camera.is_position_behind(at) or at.distance_to(_camera.global_position) > 6.0:
			continue
		var d := _camera.unproject_position(at).distance_to(local)
		if d < reach:
			reach = d
			best = id
	if best != "":
		return [best, str((_targets[best]["body"] as Node).name)]
	return ["", first_name]


func _target_of(collider) -> String:
	for id in _targets.keys():
		var t: Dictionary = _targets[id]
		if t["done"]:
			continue
		var body = t["body"]
		if body != null and is_instance_valid(body) and body.is_visible_in_tree() and body == collider:
			return id
	return ""


## How big a target's body is (the volume of its boxes).
static func _body_size(body) -> float:
	var v := 0.0
	if body is Node:
		for c in (body as Node).get_children():
			var cs := c as CollisionShape3D
			if cs != null and cs.shape is BoxShape3D:
				var s: Vector3 = (cs.shape as BoxShape3D).size * cs.global_basis.get_scale()
				v += s.x * s.y * s.z
	return v if v > 0.0 else 1.0


func _set_hover(id: String) -> void:
	if id == _hover:
		return
	if not _hover.is_empty() and _targets.has(_hover):
		_apply_highlight(_targets[_hover], false)
	_hover = id
	if not _hover.is_empty():
		_apply_highlight(_targets[_hover], true)


## Lit while you look at it; taken hold of it is in its own colours again (blood is blood).
func _apply_highlight(target: Dictionary, on: bool) -> void:
	for m in target["meshes"]:
		if m is MeshInstance3D and is_instance_valid(m):
			var mi := m as MeshInstance3D
			# A flat mess sprite glows itself (an overlay would light its whole quad).
			if mi.has_meta("hl_material"):
				mi.material_override = mi.get_meta("hl_material") if on else mi.get_meta("base_material")
			else:
				mi.material_overlay = _highlight if on else null


## The mess jumps about under the brush, a few millimetres, in steps.
func _shake(target: Dictionary, delta: float) -> void:
	_shake_acc += delta
	if _shake_acc < 1.0 / SHAKE_FPS:
		return
	_shake_acc = 0.0
	for m in target["meshes"]:
		if not (m is Node3D) or not is_instance_valid(m):
			continue
		var n := m as Node3D
		if not _shaken.has(n):
			_shaken[n] = n.position
		n.position = (_shaken[n] as Vector3) + Vector3(randf_range(-0.012, 0.012), randf_range(0.0, 0.01), randf_range(-0.012, 0.012))


func _unshake() -> void:
	for n in _shaken.keys():
		if is_instance_valid(n):
			(n as Node3D).position = _shaken[n]
	_shaken.clear()


## The job's record of what was done of it (mess_wear.gd), made when it is first touched.
func _work_of(id: String):
	var t: Dictionary = _targets[id]
	if t["work"] == null:
		t["work"] = WEAR.new()
		t["work"].setup(t["meshes"], str(t["verb"]), GESTURE.strokes_for(float(t["seconds"])))
	return t["work"]


func _undo_work(id: String) -> void:
	var t: Dictionary = _targets[id]
	if t["work"] == null:
		return
	t["work"].reset()
	t["work"] = null
	if (t["stage"] as Callable).is_valid():
		(t["stage"] as Callable).call(0.0)


## The pointer put on the thing worked on, and which way it goes over it.
func _feel_tool(work, m: Vector2) -> void:
	var f: Transform3D = work.frame()
	if debug_aim != "" or GESTURE.auto:
		# (By the clock, no hand: round and round over it.)
		var a := float(work.steps.size()) * 2.4
		var s: Vector2 = work.frame_size() * 0.3
		var side: Vector3 = f.basis.z if work.is_flat() else f.basis.y
		_tool_at = f.origin + f.basis.x * cos(a) * s.x + side * sin(a) * s.y
		_tool_way = f.basis.x * -sin(a) + side * cos(a)
		return
	var screen := get_viewport().get_visible_rect().size
	var local := Vector2(m.x / maxf(1.0, screen.x) * float(_viewport.size.x), m.y / maxf(1.0, screen.y) * float(_viewport.size.y))
	var hit = Plane(work.frame_normal(), f.origin).intersects_ray(_camera.project_ray_origin(local), _camera.project_ray_normal(local))
	var at: Vector3 = hit if hit != null else f.origin
	if _tool_at != Vector3.INF and at.distance_to(_tool_at) > 0.003:
		_tool_way = (at - _tool_at).normalized()
	_tool_at = at


## The job's work brought up to `upto` (0..1). The last step of it is the finish's own.
func _work_up_to(id: String, upto: float) -> void:
	var work = _work_of(id)
	var want := mini(int(floorf(upto * float(work.total) + 0.001)), work.total - 1)
	while work.steps.size() < want:
		_worked(id, work.add(work.step_for(_tool_at, _tool_way)), true)


## A step of job `id` was done (`took`: mess_wear.add), by you or by another warden: what
## flies off, what is left wet, how the thing stands now.
func _worked(id: String, took: Dictionary, bits: bool) -> void:
	var t: Dictionary = _targets[id]
	var work = t["work"]
	var wet: bool = str(t["verb"]) in WETS
	if not took.is_empty():
		if bits:
			_bits_node().fly(took, _camera.global_position.y - _camera.position.y + 0.05, wet)
		if wet:
			var patch = _wet.get(id, null)
			if patch == null or not is_instance_valid(patch):
				patch = WET.new()
				_viewport.add_child(patch)
				patch.setup(work.frame(), work.frame_size(), work.is_flat())
				_wet[id] = patch
			patch.wipe(took["tool"], took["way"])
	if (t["stage"] as Callable).is_valid():
		(t["stage"] as Callable).call(work.share())


func _bits_node() -> Node3D:
	if _bits == null or not is_instance_valid(_bits):
		_bits = BITS.new()
		_viewport.add_child(_bits)
	return _bits


## What this room's work left in the room's own world goes with it.
func _exit_tree() -> void:
	for n in [_bits, _there] + _wet.values():
		if n != null and is_instance_valid(n):
			n.queue_free()
	_wet.clear()


static func _sounds_of(name: String) -> Array:
	if not _sounds.has(name):
		var set: Array = []
		while ResourceLoader.exists("%swork/%s_%d.mp3" % [SFX_DIR, name, set.size() + 1]):
			set.append(load("%swork/%s_%d.mp3" % [SFX_DIR, name, set.size() + 1]))
		_sounds[name] = set
	return _sounds[name]


static func _next_sound(name: String) -> AudioStream:
	var set := _sounds_of(name)
	if set.is_empty():
		return null
	_sound_turn[name] = int(_sound_turn.get(name, -1)) + 1
	return set[int(_sound_turn[name]) % set.size()]


## A stroke of the work on `t` heard: yours in your hands, another warden's where it is.
func _stroke_sound(t: Dictionary, mine: bool) -> void:
	var s := _next_sound(str(WORK_SFX.get(str(t["verb"]), "")))
	if s == null:
		s = load(SFX_DIR + str(t["sfx"])) if ResourceLoader.exists(SFX_DIR + str(t["sfx"])) else null
		if mine and _work_player.playing:
			return
	if s == null:
		return
	if mine:
		_work_player.stream = s
		_work_player.pitch_scale = randf_range(0.95, 1.06)
		_work_player.play()
	else:
		_play_there(s, t)


func _take_sound(t: Dictionary) -> AudioStream:
	var s := _next_sound(str(TAKE_SFX.get(str(t["mess"]), ""))) if str(t["verb"]) in CLICK_VERBS else null
	var path := SFX_DIR + (str(t["sfx"]) if str(t["verb"]) in CLICK_VERBS else SFX_DONE)
	return s if s != null else (load(path) if ResourceLoader.exists(path) else null)


func _play_there(s: AudioStream, t: Dictionary) -> void:
	var b = t["body"]
	if s == null or b == null or not is_instance_valid(b) or not (b as Node3D).is_inside_tree():
		return
	if _there == null or not is_instance_valid(_there):
		_there = AudioStreamPlayer3D.new()
		_there.unit_size = 2.0
		_there.max_distance = 20.0
		_there.volume_db = -6.0
		_there.bus = _work_player.bus
		_viewport.add_child(_there)
	_there.global_position = (b as Node3D).global_position
	_there.stream = s
	_there.pitch_scale = randf_range(0.95, 1.06)
	_there.play()


func _start_hold(id: String) -> void:
	_holding = id
	_apply_highlight(_targets[id], false)
	_progress = _work_of(id).share()
	_tool_at = Vector3.INF
	_gesture.reset()
	_gesture.kind = GESTURE.kind_for(str(_targets[id].get("verb", "")))
	_mouse_last = _pointer()
	_hold_at = _pointer()
	_hand.start(str(_targets[id].get("verb", "")), _hold_at, not _work_of(id).has_picture())
	_hand.gesture_offset = Vector2.ZERO


func _cancel_hold() -> void:
	if not _holding.is_empty() and _holding == _hover and _targets.has(_hover) and not _targets[_hover]["done"]:
		_apply_highlight(_targets[_hover], true)
	_holding = ""
	_progress = 0.0
	if _hand != null:
		_hand.stop()
	_unshake()
	# (A stroke rings out; a loop stops with the hand.)
	if _work_player != null and _work_player.playing and _work_player.stream != null and _work_player.stream.get_length() > 1.2:
		_work_player.stop()


## The button let go before the thing is done: what was done of it stays done (share_of).
func _let_go() -> void:
	_cancel_hold()


## One click: the hand takes it with the work's sound, and it is done.
func _pick_up(id: String) -> void:
	var t: Dictionary = _targets[id]
	_targets[id]["done"] = true
	_mine = id
	_taking = id
	_set_hover("")
	_one_shot.stream = _take_sound(t)
	_one_shot.pitch_scale = randf_range(0.95, 1.06)
	_one_shot.play()
	task_completed.emit(id)
	_hand.start(str(t.get("verb", "")), _pointer(), false)
	get_tree().create_timer(0.45).timeout.connect(func():
		if _taking == id:
			_taking = ""
		if _holding.is_empty() and _hand != null and is_instance_valid(_hand):
			_hand.stop())


func _finish(id: String) -> void:
	var work = _work_of(id)
	while work.steps.size() < work.total:
		_worked(id, work.add(work.step_for(_tool_at if _tool_at != Vector3.INF else work.frame().origin, _tool_way)), true)
	_targets[id]["done"] = true
	_mine = id
	_cancel_hold()
	_set_hover("")
	_play(SFX_DONE)
	task_completed.emit(id)


func play_room_ready() -> void:
	_play(SFX_READY)
	_stamp()


## A rubber stamp slams down in the middle of the screen: big, then down to size with a
## jolt, held, then fades out, in steps (8 a second).
func _stamp() -> void:
	var lbl := RETRO_UI.label("READY", RETRO_UI.FONT_BIG, RETRO_UI.SIZE_BIG * 3, RETRO_UI.C_GREEN_LIGHT, _scale)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.2, 0.05))
	lbl.add_theme_constant_override("outline_size", 2 * _scale)
	add_child(lbl)
	lbl.reset_size()
	lbl.pivot_offset = lbl.size * 0.5
	lbl.rotation = deg_to_rad(-8.0)
	var screen := get_viewport().get_visible_rect().size
	lbl.position = (screen - lbl.size) * 0.5 - Vector2(0, screen.y * 0.12)
	var tw := lbl.create_tween()
	for k in [2.2, 1.5, 0.92, 1.0]:
		tw.tween_callback(func(): lbl.scale = Vector2.ONE * k)
		tw.tween_interval(0.125)
	tw.tween_interval(1.0)
	for a in [0.7, 0.4, 0.15]:
		tw.tween_callback(func(): lbl.modulate.a = a)
		tw.tween_interval(0.125)
	tw.tween_callback(lbl.queue_free)


func _play(file: String) -> void:
	if ResourceLoader.exists(SFX_DIR + file):
		_one_shot.stream = load(SFX_DIR + file)
		_one_shot.pitch_scale = 1.0
		_one_shot.play()


func _build_overlay() -> void:
	_scale = RETRO_UI.ui_scale(get_viewport().get_visible_rect().size.y)
	var plate := RETRO_UI.BevelPanel.new()
	plate.fit_children = true
	plate.position = Vector2(4, 4) * _scale
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.ui_scale = _scale
	add_child(plate)
	_checklist = VBoxContainer.new()
	_checklist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_checklist.add_theme_constant_override("separation", 2 * _scale)
	plate.add_child(_checklist)
	_prompt = RETRO_UI.label("", RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_AMBER_LIGHT, _scale)
	_prompt.visible = false
	add_child(_prompt)


func _refresh_checklist(room: Dictionary) -> void:
	if _checklist == null:
		return
	for c in _checklist.get_children():
		_checklist.remove_child(c)
		c.queue_free()
	var plate := _checklist.get_parent() as Control
	if room.is_empty():
		plate.visible = false
		return
	plate.visible = true
	var occupied := bool(room.get("occupied", false))
	var ready := _room_status == "ready"
	_fade_card(plate, ready or occupied)
	var state := "OCCUPIED" if occupied else (str(room.get("ready_text", "READY FOR GUESTS")) if ready else (str(room.get("dirty_text", "NEEDS CLEANING")) if _room_status == "dirty" else "NOT MADE UP"))
	# The room and how it stands on one line.
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 4 * _scale)
	head.add_child(RETRO_UI.label(_room_label.to_upper(), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_AMBER, _scale))
	head.add_child(RETRO_UI.label(state, RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, RETRO_UI.C_GREEN if (ready or occupied) else RETRO_UI.C_RED_LIGHT, _scale))
	_checklist.add_child(head)
	if not str(room.get("note", "")).is_empty():
		_checklist.add_child(RETRO_UI.label(str(room["note"]), RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, RETRO_UI.C_RED_LIGHT, _scale))
	if ready or occupied:
		return
	var done: Array = room.get("done", [])
	# A block's jobs by its parts, each its own row under its heading (the toilets' cubicles,
	# the showers: playtest 25. 10., "split the toilets' list for each cubicle"); in a row one
	# picture a kind of job, its count.
	var rows: Array = []      # [[heading, {kind: [left, all, label]}, [kinds in order]]]
	for t in room.get("tasks", []):
		var g := str((t as Dictionary).get("group", ""))
		if rows.is_empty() or str(rows[-1][0]) != g:
			rows.append([g, {}, []])
		var kind := str((t as Dictionary).get("mess", t.get("id", "")))
		var row: Array = rows[-1]
		if not (row[1] as Dictionary).has(kind):
			row[1][kind] = [0, 0, str(t.get("label", ""))]
			(row[2] as Array).append(kind)
		row[1][kind][1] += 1
		if not done.has(str(t["id"])):
			row[1][kind][0] += 1
	for row in rows:
		var line: HBoxContainer = null
		var n := 0
		for kind in row[2]:
			if n % ICONS_A_ROW == 0:
				line = HBoxContainer.new()
				line.mouse_filter = Control.MOUSE_FILTER_IGNORE
				line.add_theme_constant_override("separation", 2 * _scale)
				_checklist.add_child(line)
				# (A part's name at the head of its row, not on a line over it.)
				if n == 0 and str(row[0]) != "":
					var g := RETRO_UI.label(str(row[0]), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_TEXT, RETRO_UI.C_AMBER_LIGHT, _scale)
					g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					line.add_child(g)
			var c: Array = row[1][kind]
			var cell := _job_cell(str(kind), int(c[0]), int(c[1]), str(c[2]))
			line.add_child(cell)
			var key := "%s|%s|%s" % [_room_label, row[0], kind]
			if int(c[0]) < int(_card_left.get(key, 0)):
				_tick_pop(cell)
			_card_left[key] = int(c[0])
			n += 1


## How many of each kind were left the last time the card was written.
var _card_left: Dictionary = {}


## One more of these done: its picture jumps on the card, in steps.
func _tick_pop(cell: Control) -> void:
	for ch in cell.get_children():
		var c := ch as Control
		if c == null:
			continue
		c.pivot_offset = Vector2(ICON_VP, ICON_VP) * 0.5 * float(_scale) - c.position
		var tw := c.create_tween()
		for k in [1.5, 1.25, 0.9, 1.0]:
			tw.tween_callback(func(): c.scale = Vector2.ONE * k)
			tw.tween_interval(0.07)


## The card stays while there is work in the room; ready or taken, it goes after a moment
## (and comes back when the room's state does).
var _card_tween: Tween


func _fade_card(plate: Control, done: bool) -> void:
	if _card_tween != null:
		_card_tween.kill()
		_card_tween = null
	plate.modulate.a = 1.0
	if done:
		_card_tween = create_tween()
		_card_tween.tween_interval(CARD_DONE_HOLD_SEC)
		_card_tween.tween_property(plate, "modulate:a", 0.0, CARD_FADE_SEC)


## One kind of job on the card: its picture (`left` of `all` still to do: the count when more
## than one is left; none left, dark with a tick). Without a picture, its line as before.
func _job_cell(kind: String, left: int, all: int, label: String) -> Control:
	var tex := PREP.job_icon(kind)
	if tex == null:
		return RETRO_UI.label("%s %s" % ["[X]" if left == 0 else "[ ]", tr(label)], RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, RETRO_UI.C_BONE_DIM if left == 0 else RETRO_UI.C_BONE, _scale)
	var cell := Control.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.custom_minimum_size = Vector2(ICON_VP, ICON_VP) * float(_scale)
	var pic := TextureRect.new()
	pic.texture = tex
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.modulate = Color(0.3, 0.3, 0.3) if left == 0 else Color(1, 1, 1)
	cell.add_child(pic)
	if left == 0 and ResourceLoader.exists(TICK_PATH):
		var tick := TextureRect.new()
		tick.texture = load(TICK_PATH)
		tick.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tick.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tick.set_anchors_preset(Control.PRESET_FULL_RECT)
		tick.offset_left = float(ICON_VP) * 0.35 * float(_scale)
		tick.offset_top = float(ICON_VP) * 0.35 * float(_scale)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(tick)
	elif left > 1:
		var n := RETRO_UI.label(str(left), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_AMBER_LIGHT, _scale)
		n.position = Vector2(float(ICON_VP) - 5.0, float(ICON_VP) - 7.0) * float(_scale)
		cell.add_child(n)
	return cell


## Shot driver: what a task's registered body is ([path, visible, instance id, done]).
func debug_target(id: String) -> Array:
	if not _targets.has(id):
		return ["none"]
	var b = _targets[id]["body"]
	if b == null or not is_instance_valid(b):
		return ["freed"]
	return [str((b as Node).get_path()), (b as Node3D).is_visible_in_tree(), (b as Object).get_instance_id(), _targets[id]["done"]]
