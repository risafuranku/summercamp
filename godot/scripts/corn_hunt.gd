extends Node

## Night job "Someone is in the corn" (scripts/night_jobs.gd). A guest has wandered into
## the corn maze behind the wicket gate (cornfield.gd) and is standing at the end of some
## corridor, calling out now and then. Find them by their voice, press E, and they follow
## you; walk them out through the gate into the camp.
##
## This file is the search itself: who is lost and where, who leads them, what they dropped
## on the way in and when it is over. Who is in it with you:
##   scripts/night/corn_lost.gd       the lost one: standing, following, running
##   scripts/night/corn_scarecrow.gd  the scarecrow, nearer whenever nobody sees it; it
##                                    reaches you: a hit, and the guest runs off into the corn
##   scripts/night/corn_boy.gd        with `boy` > 0 it is the family's boy who hides, and
##                                    the search is his game of hide and seek
##   scripts/night/night_warden.gd    each warden as all of them see, hear and hit them
##
## The host runs it for everyone (docs/coop.md): any warden in the corn is hunted, whispered
## to and followed, on their own machine.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const INTERIOR_PREP = preload("res://scripts/interior_prep.gd")
const WARDEN = preload("res://scripts/night/night_warden.gd")
const LOST = preload("res://scripts/night/corn_lost.gd")
const SCARECROW = preload("res://scripts/night/corn_scarecrow.gd")
const LEAVES = preload("res://scripts/night/corn_leaves.gd")
const BOY = preload("res://scripts/night/corn_boy.gd")
const RUSH_SFX := "res://assets/sfx/world/corn_rush.mp3"
const SLEEVE_SFX := "res://assets/sfx/world/corn_sleeve.mp3"
const TAKE_M := 1.8
const BOY_TAKE_M := 1.6
## The call's beat: the voice ("hellooo") every CALL_EVERY-th, between them only their
## steps in the stalks to go by (playtest 25. 10.: "let the lost ones call only every
## fourth hello").
const CALL_EVERY := 4
const FOLLOW_LINES := [
	"Is it still behind us?", "Don't turn round. Just don't.", "It was looking at me. All night.",
	"Which way? They all look the same.", "I only went for a pee, I swear.", "Faster. Please, faster.",
]
const TAKEN_LINE := "Get me out of here."
const TRAIL_KINDS := ["cans", "papers", "clothes", "bottles", "cans"]

signal finished(rescued: bool)

## The family's boy instead of a guest: his tier 1-3 (0: a guest).
var boy := 0
## His game (corn_boy.gd), with `boy` > 0.
var game: BOY
var guest_id := -1
var guest_name := ""
## Co-op: who leads them out (another warden's stand-in when they took the arm; null: the
## host's own warden).
var leader: Node3D
## Their co-op id (scripts/camp/work_news.gd): the others are told who is back.
var led_by := 1
## The insects fall silent when the scarecrow is near (main reads this, like the omens).
var hush := 0.0

var _main: Node
var _corn: Node
var _guest: LOST
var _scare: SCARECROW
var _leaves: LEAVES
var _rush: AudioStreamPlayer3D
var _trail: Array[Node3D] = []
var _lighter: OmniLight3D
var _lighter_timer := 1.0
var _following := false
var _call_timer := 2.0
var _call_n := 0
var _quote_timer := 6.0
var _elapsed := 0.0
var _done := false
var _hint_shown := ""


func setup(main_node: Node, corn: Node, guest: Dictionary) -> bool:
	_main = main_node
	_corn = corn
	guest_id = int(guest.get("id", -1))
	guest_name = str(guest.get("name", "A guest"))
	boy = int(guest.get("boy", 0))
	var ends: Array = corn.dead_ends()
	if ends.is_empty():
		return false
	# A dead end well in, but not the very farthest (it took all night: playtest 21. 10.).
	ends.sort_custom(func(a, b): return a.distance_squared_to(corn.entrance) > b.distance_squared_to(corn.entrance))
	var lo := mini(ends.size() / 4, ends.size() - 1)
	var pick: Vector2i = ends[randi_range(lo, mini(lo + maxi(2, ends.size() / 4), ends.size() - 1))]
	_leaves = LEAVES.new()
	corn.add_child(_leaves)
	_guest = LOST.new()
	corn.add_child(_guest)
	_guest.setup(str(guest.get("sprite_path", "")), boy > 0)
	_guest.global_position = corn.tile_world(pick)
	var way_in: Array = corn.path_between(corn.entrance, pick)
	if way_in.size() > 1:
		_guest.stand(corn.tile_world(pick) - corn.tile_world(way_in[way_in.size() - 2]))
	_rush = AudioStreamPlayer3D.new()
	_rush.stream = load(RUSH_SFX) if ResourceLoader.exists(RUSH_SFX) else null
	_rush.unit_size = 4.0
	_rush.max_distance = 60.0
	_guest.add_child(_rush)
	# The night's screen made now: made at a strike it is not up till the frame after and
	# the face would not show.
	WARDEN.new(main_node, main_node.get("_player")).fx()
	_lay_trail(way_in)
	if boy > 0:
		game = BOY.new(boy, corn, _guest)
	else:
		# A lighter they keep clicking: a small warm light you can see over the stalks (not
		# the boy: he hides in the dark).
		_lighter = OmniLight3D.new()
		_lighter.light_color = Color(1.0, 0.72, 0.36)
		_lighter.omni_range = 5.0
		_lighter.light_energy = 0.0
		_lighter.position = Vector3(0.25, 1.3, 0.0)
		_guest.add_child(_lighter)
	# The scarecrow starts at another dead end, well away from both of you.
	_scare = SCARECROW.new()
	add_child(_scare)
	_scare.setup(corn, _leaves, [pick, corn.entrance])
	_scare.caught.connect(_on_caught)
	return true


## What they dropped on the way in: a trail every few tiles from the gate to them.
func _lay_trail(way_in: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var k := 4
	while k < way_in.size() - 2:
		var at: Vector3 = _corn.tile_world(way_in[k]) + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))
		var built: Dictionary = INTERIOR_PREP.build_mess(_corn, at, TRAIL_KINDS[rng.randi_range(0, TRAIL_KINDS.size() - 1)], rng, rng.randf() * TAU)
		(built["body"] as Node).queue_free()
		var root: Node3D = built["root"]
		root.add_to_group("coop_mirror")
		for d in root.find_children("Decal_*", "MeshInstance3D", true, false):
			d.set_meta("coop_decal", [str(d.name).trim_prefix("Decal_").rstrip("0123456789"), ((d as MeshInstance3D).mesh as QuadMesh).size.x])
		_trail.append(root)
		k += rng.randi_range(4, 7)


func _process(delta: float) -> void:
	if _done or _main == null or _corn == null or get_tree().paused:
		return
	var wardens: Array = WARDEN.all(_main)
	if wardens.is_empty():
		return
	_elapsed += delta
	if _following and leader != null and not is_instance_valid(leader):
		# The one who led them is gone from the game: they stand where they were left.
		_let_go()
	var with: RefCounted = _with_them(wardens)
	if game != null:
		game.tick(delta, with if with != null else wardens[0])
	if _guest.bolting:
		if _guest.run(delta):
			_leaves.shed(_guest.global_position, 4)
			_rush.pitch_scale = randf_range(1.0, 1.2)
			_rush.play()
	elif _following:
		_lead(delta, with)
		if _done:
			return
	else:
		_search(delta, with)
	var cam: Camera3D = with.eye() if with != null else wardens[0].eye()
	if cam != null:
		_guest.show_to(cam.global_position, _following)
	_update_lighter(delta)
	# The scarecrow: only while someone is in the corn. The crickets know where it is.
	var mine: RefCounted = wardens[0]
	hush = move_toward(hush, _scare.nearness(mine.at()) if mine.peer == 0 and _in_corn(mine) else 0.0, delta * 0.8)
	if with != null or _scare.striking():
		_scare.tick(delta, with, wardens, _elapsed)


func _in_corn(w: RefCounted) -> bool:
	var p: Vector3 = w.at()
	return _corn.in_maze(p) or (p.x < _corn.fence_x and absf(p.z - _corn.gate_z) < 2.0)


## Who has them by the arm, else the warden in the corn who is nearest to them; null while
## nobody is in there.
func _with_them(wardens: Array) -> RefCounted:
	if _following:
		for w in wardens:
			if (leader == null and w.peer == 0) or (leader != null and w.body == leader):
				return w
		return WARDEN.new(_main, leader if leader != null else _main.get("_player"))
	return WARDEN.nearest(wardens.filter(_in_corn), _guest.global_position)


## Still lost: the voice, the steps, the hints, and the arm to take.
func _search(delta: float, w: RefCounted) -> void:
	if w != null:
		_guest.wait_for(w.at(), delta)
	if game != null:
		if w != null:
			game.seek(delta, w)
	else:
		_call_timer -= delta
		if _call_timer <= 0.0:
			_call_timer = randf_range(3.0, 5.5)
			_call_n += 1
			if _call_n % CALL_EVERY == 1:
				_guest.call_out()
			else:
				_guest.shuffle()
	# (The others take them on their own machines: coop_camp.gd "corn_take".)
	var me = _main.get("_player")
	var to: Vector3 = _guest.global_position - me.global_position if me != null and is_instance_valid(me) else Vector3.INF
	if Vector2(to.x, to.z).length() >= (BOY_TAKE_M if boy > 0 else TAKE_M):
		_hint_shown = ""
		return
	_hint_shown = "[E] Take his hand" if boy > 0 else "[E] Take %s by the arm" % guest_name
	if INSTANCE.input(self).is_action_just_pressed("interact"):
		_take(null)


## Another warden took them by the arm (their stand-in leads from here).
func coop_take(by: Node3D) -> void:
	if not _done and not _following and not _guest.bolting:
		_take(by)


func _take(by: Node3D) -> void:
	leader = by
	var news = _main.get("work_news")
	led_by = news.doer() if news != null else 1
	_following = true
	_hint_shown = ""
	_guest.taken()
	var w: RefCounted = WARDEN.new(_main, by if by != null else _main.get("_player"))
	if game != null:
		game.taken(w)
		return
	_quote_timer = randf_range(8.0, 13.0)
	w.hear(SLEEVE_SFX, -5.0)
	w.told(guest_name, TAKEN_LINE, 20.0)


func _let_go() -> void:
	_following = false
	leader = null


## On the way out, behind `w`.
func _lead(delta: float, w: RefCounted) -> void:
	_guest.follow(w.at(), delta)
	# Out through the gate, into the camp: done.
	if _guest.global_position.x > _corn.fence_x + 0.8 and w.at().x > _corn.fence_x + 0.8:
		_finish(true)
		return
	if game != null:
		if game.led(delta, w):
			_boy_away(w)
		return
	_quote_timer -= delta
	if _quote_timer <= 0.0:
		_quote_timer = randf_range(9.0, 16.0)
		w.told(guest_name, FOLLOW_LINES.pick_random(), 20.0)


## The boy back in the corn, far from them, hiding again.
func _boy_away(w: RefCounted) -> void:
	_let_go()
	_guest.hide_again()
	_guest.global_position = _corn.tile_world(_corn.far_tile([_corn.maze_tile(w.at())]))


## The scarecrow has `w`: the one on their arm runs.
func _on_caught(w: RefCounted) -> void:
	if not _following or (leader != null and w.body != leader) or (leader == null and w.peer != 0):
		return
	if game != null:
		_boy_away(w)
		return
	_let_go()
	_guest.bolt(_way_off(_corn.maze_tile(w.at())))


## A way through the maze to a dead end far off that does not run past `tile`.
func _way_off(tile: Vector2i) -> Array[Vector3]:
	var from: Vector2i = _corn.maze_tile(_guest.global_position)
	var best: Array = []
	for end in _corn.dead_ends():
		var way: Array = _corn.path_between(from, end)
		var past: bool = way.find(tile) > 0
		if best.is_empty() or (not past and way.size() + randi() % 6 > best.size()):
			best = way
	var out: Array[Vector3] = []
	for t in best:
		out.append(_corn.tile_world(t))
	return out


## Click... a flame for a moment... gone. Stepped, flickering, until they are found.
func _update_lighter(delta: float) -> void:
	if _lighter == null:
		return
	_lighter_timer -= delta
	if _following or _guest.bolting:
		_lighter.light_energy = 0.0
		return
	if _lighter_timer <= 0.0:
		var lit := _lighter.light_energy > 0.0
		_lighter_timer = randf_range(2.0, 4.5) if lit else randf_range(1.2, 2.5)
		_lighter.light_energy = 0.0 if lit else 1.2
	elif _lighter.light_energy > 0.0 and fmod(_elapsed, 0.1) < delta:
		_lighter.light_energy = randf_range(0.9, 1.5)


func _finish(rescued: bool) -> void:
	if _done:
		return
	_done = true
	_hint_shown = ""
	if game != null:
		game.stop()
	if _guest != null and is_instance_valid(_guest):
		_guest.queue_free()
	finished.emit(rescued)


## Dawn came first.
func abandon() -> void:
	_finish(false)


## The interaction line for the HUD (main shows it before anything else).
func hint() -> String:
	return "" if _done else _hint_shown


func _exit_tree() -> void:
	for n in _trail + [_leaves, _guest]:
		if n != null and is_instance_valid(n):
			n.queue_free()
