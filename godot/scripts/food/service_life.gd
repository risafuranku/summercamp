extends Node3D

## The people in the pub, the bistro and the Jednota while you are in there (built by
## scripts/service_interior.gd for those rooms). Whoever the guest simulation has visiting
## this building right now is here, in their own sprites:
##   pub      at the tables and on the bar stools, raising the mug now and then (a table
##            drinks together: the glasses clink); in front of each what was poured for
##            them (taproom.glass_of: the mug, the kofola, the shot as sprites at the
##            room's pixel), nothing between rounds; the room murmurs;
##   bistro   at the gingham tables, eating (the food on the plate goes down); cutlery
##            and low voices;
##   shop     standing at the racks, a step this way and that; with their basket in
##            the queue along the till, in its order (scripts/jednota/jednota.gd tickets);
##            paid, or tired of waiting, out of the door, and they do not come back in.
## A visit goes: in through the door (from beside you, `entry`), across to a free seat,
## sit down and wait with nothing on the table, looking about for somebody; served (by
## you in the counter's game, or by a hand) the mug or the plate comes; when the visit
## ends they get up, pay (the till) and walk out the way they came. Nobody served: they
## get up and go all the same (business_runtime has them grumble). A building without
## books (an old save) serves itself, as before.
## Seated people are the *_sit / *_drink / *_eat poses (scripts/attractions/poses.gd).
## Stepped like the rest of the game (8 frames a second).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const POSES = preload("res://scripts/attractions/poses.gd")
## Guests with a set seen from eight sides (scripts/figures/doom_figure.gd): walking in
## frames to their seat, facing their table, the till, the rack.
const DOOM = preload("res://scripts/figures/doom_figure.gd")
const ORDERS = preload("res://scripts/food/orders.gd")
const BISTRO_LAYOUT = preload("res://scripts/bistro/bistro_layout.gd")
const JEDNOTA_LAYOUT = preload("res://scripts/jednota/jednota_layout.gd")
const STEP := 0.125
const WALK_SPEED := 1.1
const SFX := {"pub": "res://assets/sfx/pub/pub_room.mp3", "rest": "res://assets/sfx/bistro/dining_room.mp3"}
const SFX_CLINK := "res://assets/sfx/pub/glass_clink.mp3"
const SFX_DOWN := "res://assets/sfx/pub/glass_down.mp3"
const SFX_SERVED := {"pub": "res://assets/sfx/pub/glass_down.mp3", "rest": "res://assets/sfx/bistro/plate_down.mp3"}
const SFX_PAY := {"pub": "res://assets/sfx/pub/coins_bar.mp3", "rest": "res://assets/sfx/bistro/till.mp3", "vecerka": "res://assets/sfx/bistro/till.mp3"}
const SFX_DOOR := "res://assets/sfx/town/shop_bell.mp3"

var profile := ""
var key := ""
## Seen from the camp through the business's windows (room_lights.gd): no sounds, already
## in their seats, gone when they go, the simulation asked less often.
var quiet := false
## [{pos: Vector3 (room), face: Vector3, table: int (-1 none), stand: bool}]
var seats: Array = []
## Where a mug or plate goes for a seat: seat index -> Vector3 (room).
var setting: Dictionary = {}
## Where you stand (room, on the floor): they come in and go out just beside it.
var entry := Vector3.INF
## The Jednota: the queue's places along the till ([position, facing], the first at the
## till); the stations worked now, by this warden or another (who stands where one is worked steps
## aside).
var queue_spots: Array = []
var deli_spots: Array = []
var queue2_spots: Array = []
var worked: Callable
var _shop
## The Jednota's visits that have paid or given up and gone out: not let back in.
var _out_visits: Dictionary = {}

## The pub's chair across the cards from the warden's (its place in seats_of's list).
const CARDS_SEAT := 2

## "id:member" -> {node, sprite, seat, base, prop, food, t0, next, pose, state (in, seat,
## out), visit, served, member, from, to, walk_t0, walk_dur}
var _people: Dictionary = {}
var _poll := 0.0
var _acc := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _room_sound: AudioStreamPlayer
var _one: AudioStreamPlayer
var _plate_mat: StandardMaterial3D
var _food_mat: StandardMaterial3D
## The bistro's kitchen (scripts/bistro/kitchen.gd): whose plate has come, and what is on it.
const KITCHEN = preload("res://scripts/bistro/kitchen.gd")
var _kitchen: KITCHEN
## The pub's bars (scripts/pub/taproom.gd): what each has in front of them.
const TAPROOM = preload("res://scripts/pub/taproom.gd")
const PUB_RULES = preload("res://core/systems/pub_rules.gd")
const STATION3D = preload("res://scripts/business/station3d.gd")
var _taproom
const TABLE_TEX := "res://assets/textury/bistro/table_"


func setup(p: String, building_key: String, seat_list: Array, settings: Dictionary, door := Vector3.INF) -> void:
	profile = p
	key = building_key
	seats = seat_list
	setting = settings
	entry = door
	_rng.randomize()
	add_to_group("service_life")
	_room_sound = AudioStreamPlayer.new()
	_room_sound.volume_db = -60.0
	add_child(_room_sound)
	var path := "" if quiet else str(SFX.get(p, ""))
	if path != "" and ResourceLoader.exists(path):
		var st = load(path)
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = true
		_room_sound.stream = st
		_room_sound.play()
	_one = AudioStreamPlayer.new()
	_one.volume_db = -10.0
	add_child(_one)
	_plate_mat = _mat(Color(0.95, 0.95, 0.92), false)
	_food_mat = _mat(Color(0.5, 0.2, 0.1), false)
	if p == "rest":
		_kitchen = get_tree().get_first_node_in_group("kitchens") as KITCHEN
	elif p == "pub":
		_taproom = TAPROOM.of(get_tree())
	elif p == "vecerka":
		_shop = get_tree().get_first_node_in_group("jednotas")
	# Whoever is in already when you come in is in their seat.
	_refresh(true)
	if _shop != null:
		# People already waiting should be at the till the first time
		# the door opens, not walking back from the shelves.
		_queue_tick(true)


func _mat(c: Color, glassy: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.3 if glassy else 0.9
	if glassy:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## The places in a pub / bistro / shop room built by its layout (`root`: the room's root,
## its own space): {seats, settings} for setup(). The service interior's and the room seen
## through the windows (room_lights.gd) the same.
static func seats_of(p: String, root: Node3D) -> Dictionary:
	var seats: Array = []
	var settings: Dictionary = {}
	match p:
		"pub":
			var ti := 0
			for t: Vector3 in [Vector3(-1.6, 0.05, -1.0), Vector3(-1.6, 0.05, 0.9)]:
				var top := _top_near(root, "PubTable", t, 0.78)
				for side: float in [-1.0, 1.0]:
					settings[seats.size()] = t + Vector3(side * 0.2, top, 0)
					seats.append({"pos": t + Vector3(side * 0.45, 0, 0), "table": ti})
				ti += 1
			# The warden's chair at the cards (pub_layout SURFACES "cards").
			(seats[CARDS_SEAT + 1] as Dictionary).merge({"clear_of": ["cards"], "aside": Vector3(-2.35, 0.05, 1.72)})
			# The counter top of the model (bar_counter.glb: 1.05 m; the tap tower stands on it).
			var bar_top := 0.05 + 1.05
			for x: float in [0.6, 1.3, 2.0]:
				settings[seats.size()] = Vector3(x, bar_top, -1.08)
				# Up on a bar stool: the figure's seat (0.45 m up the sprite) on the stool
				# top, just in front of it so the seat does not cut through the legs.
				var stool_top := _top_near(root, "BarStool", Vector3(x, 0.05, -0.6), 0.78)
				seats.append({"pos": Vector3(x, stool_top - 0.45, -0.36), "table": -1})
			# On their feet at the LUCKY 7 and at the darts line (pub_layout STATIONS), facing
			# the machine, the board; grown-ups only; out of the way of who works the station.
			seats.append({"pos": Vector3(-2.35, 0.05, -1.3), "face": Vector3(0, 0, -1), "stand": true, "still": true, "adult": true, "clear_of": ["slot"], "aside": Vector3(-1.75, 0.05, -0.45)})
			seats.append({"pos": Vector3(-0.6, 0.05, -1.0), "face": Vector3(-1, 0, 0), "stand": true, "still": true, "adult": true, "clear_of": ["darts"], "aside": Vector3(-0.35, 0.05, -0.15)})
		"rest":
			var tj := 0
			for t: Vector3 in BISTRO_LAYOUT.TABLES:
				var top2 := _top_near(root, "GinghamTable", t, 0.78)
				for side: float in [-1.0, 1.0]:
					settings[seats.size()] = t + Vector3(side * 0.2, top2, 0)
					seats.append({"pos": t + Vector3(side * 0.45, 0, 0), "table": tj})
				tj += 1
		"vecerka":
			# Looking round at the racks (jednota_layout.BROWSE); the queue's places along
			# the till are service_life's (it walks them there when they have their basket).
			for b in JEDNOTA_LAYOUT.BROWSE:
				var bd: Dictionary = b
				seats.append({"pos": bd["pos"], "face": bd["face"], "stand": true, "clear_of": bd.get("clear_of", []), "aside": bd.get("aside", bd["pos"])})
	return {"seats": seats, "settings": settings}


## The top of the prop called `n` nearest `at` under `root` (room y), or `fallback`.
static func _top_near(root: Node3D, n: String, at: Vector3, fallback: float) -> float:
	var best: Node3D = null
	var best_d := INF
	for c in root.find_children(n + "*", "Node3D", false, false):
		var d := (c as Node3D).position.distance_to(at)
		if d < best_d:
			best_d = d
			best = c
	if best == null or best_d > 0.6:
		return fallback
	var top := -INF
	for m in best.find_children("*", "MeshInstance3D", true, false):
		var bb := (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		top = maxf(top, bb.end.y)
	if top == -INF:
		return fallback
	# Only a plain offset in y between the room and the world (a building turns about y).
	return top - root.global_position.y


func headcount() -> int:
	var n := 0
	for p in _people.values():
		if str(p["state"]) != "out":
			n += 1
	return n


## Visitors sitting with nothing in front of them yet.
func waiting_count() -> int:
	var n := 0
	for p in _people.values():
		if str(p["state"]) == "seat" and not bool(p["served"]) and not bool(p["stand"]):
			n += 1
	return n


func _process(delta: float) -> void:
	_t += delta
	_poll -= delta
	if _poll <= 0.0:
		_poll = 2.0 if quiet else 0.5
		_refresh()
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	_animate()
	var heads := headcount()
	var want := -60.0 if heads == 0 else lerpf(-16.0, -5.0, clampf(float(heads) / 6.0, 0.0, 1.0))
	_room_sound.volume_db = move_toward(_room_sound.volume_db, want, 3.0)


## Who the simulation has in this building now (arrived, not queuing outside).
func _visitors() -> Array:
	var out: Array = []
	if GuestManager == null:
		return out
	var now: int = INSTANCE.guests(self)._absolute_minutes(maxi(1, INSTANCE.guests(self)._last_known_day), INSTANCE.guests(self)._last_known_hour, INSTANCE.guests(self)._last_known_minute)
	for g in INSTANCE.guests(self).get_guest_life_snapshot():
		var act: Dictionary = g.get("activity", {}) if g.get("activity", {}) is Dictionary else {}
		if str(act.get("kind", "")) != "visit" or str(act.get("target_key", "")) != key or bool(act.get("queued", false)):
			continue
		if int(act.get("arrive", now)) > now:
			continue
		out.append(g)
	return out


func _refresh(first := false) -> void:
	var seen := {}
	var visits := {}
	for g in _visitors():
		var act: Dictionary = g.get("activity", {})
		var visit := "%d@%d" % [int(g.get("id", 0)), int(act.get("start", 0))]
		visits[visit] = true
		if _out_visits.has(visit):
			continue
		var n: int = POSES.figure_count(str(g.get("archetype", "")), int(g.get("party_size", 1)))
		for i in n:
			var k := "%d:%d" % [int(g.get("id", 0)), i]
			seen[k] = true
			if _people.has(k):
				continue
			var seat := _free_seat("%s:%d" % [visit, i], POSES.member_path(str(g.get("archetype", "")), str(g.get("sprite_path", "")), i).contains("kid"))
			if seat < 0:
				continue
			_people[k] = _spawn(g, seat, visit, i, first or entry == Vector3.INF)
	for k in _people.keys():
		var p: Dictionary = _people[k]
		if not seen.has(k) and str(p["state"]) != "out":
			_leave(k, p)
	for v in _out_visits.keys():
		if not visits.has(v):
			_out_visits.erase(v)


## A seat nobody has, by who it is and which visit: the same one on every warden's machine.
func _free_seat(who: String, child := false) -> int:
	var taken := {}
	for p in _people.values():
		taken[int(p["seat"])] = true
	var pick := RandomNumberGenerator.new()
	pick.seed = hash(who)
	var free: Array = range(seats.size()).filter(func(i: int) -> bool:
		return not taken.has(i) and not (child and bool((seats[i] as Dictionary).get("adult", false))))
	return free[pick.randi() % free.size()] if not free.is_empty() else -1


## The pub: guest `id` comes over to the chair across the cards from the warden (they are
## there already: nothing; somebody else in it changes places with them).
func call_to_cards(id: int) -> void:
	var k := "%d:0" % id
	if profile != "pub" or not _people.has(k):
		return
	var p: Dictionary = _people[k]
	var from := int(p["seat"])
	if from == CARDS_SEAT or from < 0:
		return
	for other in _people.keys():
		if int(_people[other]["seat"]) == CARDS_SEAT:
			_change_seat(_people[other], from)
	_change_seat(p, CARDS_SEAT)


## To another seat on foot, what they had in front of them with them.
func _change_seat(p: Dictionary, seat: int) -> void:
	var s: Dictionary = seats[seat]
	p["seat"] = seat
	p["aside"] = false
	p["stand"] = bool(s.get("stand", false))
	var prop: Node3D = p.get("prop", null)
	if prop != null:
		if setting.has(seat):
			prop.position = setting[seat]
		prop.visible = setting.has(seat) and bool(p["served"])
	POSES.set_pose(p["sprite"], str(p["base"]), "")
	_walk(p, (p["node"] as Node3D).position, s["pos"], "in")


## Who sits across the cards from the warden (-1 nobody).
func cards_guest() -> int:
	for k in _people:
		if int(_people[k]["seat"]) == CARDS_SEAT and int(_people[k]["member"]) == 0:
			return int(str(k).get_slice(":", 0))
	return -1


## Just inside the door, on the side of the room the seat is on (out of the lens: they
## walk into the picture).
func _door_for(at: Vector3) -> Vector3:
	var side := 1.0 if at.x >= entry.x else -1.0
	return Vector3(entry.x + side * 1.15, entry.y, entry.z - 0.8)


func _spawn(g: Dictionary, seat: int, visit: String, member: int, seated: bool) -> Dictionary:
	var s: Dictionary = seats[seat]
	var node := Node3D.new()
	node.name = "Guest"
	add_child(node)
	node.position = s["pos"]
	var sprite := Sprite3D.new()
	sprite.name = "Sprite"
	# The family's people each in their own sprite (poses.gd FAMILY); a child as small as it is.
	var base := POSES.member_path(str(g.get("archetype", "")), str(g.get("sprite_path", "")), member)
	if ResourceLoader.exists(base):
		sprite.texture = load(base)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.double_sided = true
	if sprite.texture != null:
		var child_k := float(sprite.texture.get_height()) / 128.0 if sprite.texture.get_height() < 110 else 1.0
		sprite.set_meta("scale_k", child_k)
		sprite.pixel_size = 1.72 * child_k / float(sprite.texture.get_height())
		sprite.offset = Vector2(0, sprite.texture.get_height() * 0.5)
	node.add_child(sprite)
	var dset := DOOM.set_for(base)
	if not dset.is_empty():
		DOOM.new(sprite, dset, 1.72 * minf(1.0, float(dset.get("h", 128)) / 128.0))
	var standing := bool(s.get("stand", false))
	var figures := POSES.figure_count(str(g.get("archetype", "")), int(g.get("party_size", 1)))
	var served := ORDERS.served(key, visit) if _kitchen == null else not _kitchen.plate_for(key, visit, member, figures, str(g.get("archetype", ""))).is_empty()
	var p := {"node": node, "sprite": sprite, "seat": seat, "base": base, "t0": _t, "next": _t + _rng.randf_range(1.0, 6.0),
		"pose": "sit", "stand": standing, "arch": str(g.get("archetype", "")), "state": "seat", "visit": visit,
		"served": served, "member": member, "figures": figures}
	if setting.has(seat) and not standing:
		var prop := Node3D.new()
		prop.name = "Setting"
		add_child(prop)
		prop.position = setting[seat]
		if profile == "pub" and _taproom != null:
			# What was poured for them, standing on the table (a sprite at the room's pixel).
			var drink := Sprite3D.new()
			drink.name = "Drink"
			drink.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			drink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			drink.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			drink.shaded = true
			prop.add_child(drink)
			p["drink"] = drink
			p["served"] = _drink_of(p)
		elif _kitchen != null:
			# The bistro: the plate as it came out of the hatch (bistro_rules parts).
			p["food"] = _plate_of(prop, _kitchen.plate_for(key, visit, member, figures, str(g.get("archetype", ""))))
		else:
			var plate := _cyl(prop, 0.13, 0.015, _plate_mat)
			plate.position.y = 0.008
			var food := _cyl(prop, 0.085, 0.03, _food_mat)
			food.position.y = 0.025
			p["food"] = food
		prop.visible = bool(p["served"])
		p["prop"] = prop
	if seated:
		POSES.set_pose(sprite, base, "" if standing else "sit")
	else:
		POSES.set_pose(sprite, base, "")
		_walk(p, _door_for(s["pos"]), s["pos"], "in")
		if member == 0 and _rng.randf() < 0.7:
			_play(SFX_DOOR, -18.0)
	return p


## Off they go: the till for what they had, then out the way they came.
func _leave(k: String, p: Dictionary) -> void:
	var prop: Node3D = p.get("prop", null)
	if prop != null and is_instance_valid(prop):
		prop.queue_free()
	p.erase("prop")
	p.erase("food")
	if entry == Vector3.INF:
		_free(k)
		return
	if (bool(p["served"]) or (_taproom != null and ORDERS.served(key, str(p["visit"])))) and int(p["member"]) == 0:
		_play(str(SFX_PAY.get(profile, "")), -12.0)
	elif not bool(p["served"]) and profile == "rest" and int(p["member"]) == 0:
		# Got up hungry.
		_play("res://assets/sfx/bistro/guest_grumble.mp3", -10.0)
	var node: Node3D = p["node"]
	POSES.set_pose(p["sprite"], str(p["base"]), "")
	_walk(p, node.position, _door_for(node.position), "out")
	p["seat"] = -1


func _walk(p: Dictionary, from: Vector3, to: Vector3, state: String) -> void:
	p["state"] = state
	p["from"] = Vector3(from.x, 0.05, from.z)
	p["to"] = to
	p["walk_t0"] = _t
	p["walk_dur"] = maxf(0.5, Vector2(to.x - from.x, to.z - from.z).length() / WALK_SPEED)
	(p["node"] as Node3D).position = p["from"]


func _free(k: String) -> void:
	var p: Dictionary = _people[k]
	for n in [p["node"], p.get("prop", null)]:
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_people.erase(k)


func _cyl(parent: Node3D, r: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	mi.mesh = c
	mi.material_override = m
	parent.add_child(mi)
	return mi


## The figure of a sprite with a set that draws its own picture now, or null.
func _fig(sprite: Sprite3D) -> DOOM:
	if sprite == null or not sprite.has_meta("doom"):
		return null
	var f: DOOM = sprite.get_meta("doom")
	return f if f.held() else null


## Each figure's picture for where the room's camera is; seated or standing, facing their
## seat's way (its table, the till, the rack).
func _show_figures() -> void:
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam == null:
		return
	for k in _people:
		var p: Dictionary = _people[k]
		var fig := _fig(p["sprite"])
		if fig == null:
			continue
		if str(p["state"]) == "seat":
			var s: Dictionary = seats[int(p["seat"])]
			var q := int(p.get("queue", -1))
			if q >= 0 and q < queue_spots.size() + deli_spots.size():
				fig.face(global_basis * (_queue_spot(q)[1] as Vector3))
			elif s.has("face"):
				fig.face(global_basis * (s["face"] as Vector3))
		fig.show(cam.global_position)


func _animate() -> void:
	_show_figures.call_deferred()
	var tables_drinking := {}
	var busy: Array = worked.call() if worked.is_valid() else []
	if _shop != null and is_instance_valid(_shop):
		_queue_tick()
	for k in _people.keys():
		var p: Dictionary = _people[k]
		var node: Node3D = p["node"]
		var sprite: Sprite3D = p["sprite"]
		var state := str(p["state"])
		if state == "in" or state == "out":
			var f := clampf((_t - float(p["walk_t0"])) / float(p["walk_dur"]), 0.0, 1.0)
			var from: Vector3 = p["from"]
			var to: Vector3 = p["to"]
			var was := node.position
			node.position = from.lerp(Vector3(to.x, from.y, to.z), f)
			var fig := _fig(sprite)
			if fig != null:
				fig.face(global_basis * (to - from))
				fig.set_anim("walk")
				fig.advance(Vector2(node.position.x - was.x, node.position.z - was.z).length())
				sprite.position.y = 0.01 if fig.frame % 2 == 1 else 0.0
			else:
				sprite.position.y = 0.03 if int(_t / STEP) % 2 == 0 else 0.0
				sprite.flip_h = to.x < from.x
			if f < 1.0:
				continue
			sprite.position.y = 0.0
			if state == "out":
				_free(k)
				continue
			p["state"] = "seat"
			node.position = to
			p["next"] = _t + _rng.randf_range(1.5, 4.0)
			POSES.set_pose(sprite, str(p["base"]), "" if bool(p["stand"]) else "sit")
			continue
		var s: Dictionary = seats[int(p["seat"])]
		if int(p.get("queue", -1)) >= 0:
			# Directional sheets choose the right view and flip in show().
			if _fig(sprite) == null and _t >= float(p["next"]):
				p["next"] = _t + _rng.randf_range(2.5, 6.0)
				sprite.flip_h = _rng.randf() < 0.25
			continue
		var aside: bool = (s.get("clear_of", []) as Array).any(func(st) -> bool: return busy.has(st))
		if aside != bool(p.get("aside", false)):
			p["aside"] = aside
			node.position = s["pos"]
			if not bool(p["stand"]):
				# Up from the chair with what they have, and back.
				POSES.set_pose(sprite, str(p["base"]), "" if aside else "sit")
				if p.get("prop", null) != null:
					(p["prop"] as Node3D).visible = not aside and bool(p["served"])
		if aside:
			# Where a station is worked: out of its way.
			node.position = s.get("aside", s["pos"])
			continue
		if bool(p["stand"]) and bool(s.get("still", false)):
			# At the machine, at the line: where they stand, facing it.
			node.position = s["pos"]
			continue
		if bool(p["stand"]):
			# Browsing: a small step along the rack now and then, a turn of the head.
			if _t >= float(p["next"]):
				p["next"] = _t + _rng.randf_range(2.0, 5.0)
				var face: Vector3 = s.get("face", Vector3.FORWARD)
				var along := face.cross(Vector3.UP).normalized()
				node.position = (s["pos"] as Vector3) + along * _rng.randf_range(-0.3, 0.3)
				if _fig(sprite) == null:
					sprite.flip_h = _rng.randf() < 0.5
			continue
		if _taproom != null and bool(p["served"]) and not _drink_of(p):
			# Drunk: the empty goes back to the bar, and they wait for the next round.
			p["served"] = false
			var empty_prop: Node3D = p.get("prop", null)
			if empty_prop != null:
				empty_prop.visible = false
		if not bool(p["served"]) and _is_served(p):
			# Here it comes: the mug or the plate on the table.
			p["served"] = true
			p["t0"] = _t
			p["next"] = _t + _rng.randf_range(0.8, 2.0)
			var prop_now: Node3D = p.get("prop", null)
			if prop_now != null:
				if _kitchen != null:
					for c in prop_now.get_children():
						c.queue_free()
					p["food"] = _plate_of(prop_now, _kitchen.plate_for(key, str(p["visit"]), int(p["member"]), int(p["figures"]), str(p["arch"])))
				prop_now.visible = true
			if int(p["member"]) == 0:
				_play(str(SFX_SERVED.get(profile, "")), -12.0)
			if _kitchen != null and _rng.randf() < 0.6:
				_play("res://assets/sfx/bistro/guest_happy.mp3", -12.0)
		if not bool(p["served"]):
			# Waiting: sat, nothing in front of them, a look round for somebody now and then.
			if _t >= float(p["next"]):
				p["next"] = _t + _rng.randf_range(1.5, 3.5)
				sprite.flip_h = not sprite.flip_h
			POSES.set_pose(sprite, str(p["base"]), "sit")
			continue
		var pose := str(p["pose"])
		if _t >= float(p["next"]):
			if pose == "sit":
				pose = "drink" if profile == "pub" else "eat"
				p["next"] = _t + (_rng.randf_range(1.2, 2.0) if profile == "pub" else _rng.randf_range(0.8, 1.4))
				if profile == "pub" and int(s.get("table", -1)) >= 0:
					tables_drinking[int(s["table"])] = int(tables_drinking.get(int(s["table"]), 0)) + 1
			else:
				pose = "sit"
				p["next"] = _t + (_rng.randf_range(5.0, 11.0) if profile == "pub" else _rng.randf_range(2.0, 4.5))
				if profile == "pub":
					_play(SFX_DOWN, -16.0)
			p["pose"] = pose
		POSES.set_pose(sprite, str(p["base"]), pose)
		# A word to the one opposite: a hair of a bob while sitting.
		sprite.position.y = 0.008 if (pose == "sit" and int(_t * 4.0 + float(p["seat"])) % 6 == 0) else 0.0
		# The mug is in their hand while they drink; the plate empties as they eat.
		var prop: Node3D = p.get("prop", null)
		if prop != null and profile == "pub":
			prop.visible = pose != "drink"
		var food: Node3D = p.get("food", null)
		if food != null:
			var eaten := clampf((_t - float(p["t0"])) / 90.0, 0.0, 0.9)
			food.scale = Vector3(1.0 - eaten, 1.0, 1.0 - eaten)
	# Two at a table lift their mugs at once: na zdravi.
	for t in tables_drinking.keys():
		if int(tables_drinking[t]) >= 1 and _rng.randf() < 0.5:
			_cheers(int(t))


func _queue_spot(slot: int) -> Array:
	return queue_spots[slot] if slot < queue_spots.size() else deli_spots[slot - queue_spots.size()]


## The Jednota: who has their basket walks to their place in the queue (the first at the
## till); paid or given up, out of the door.
func _queue_tick(already_here := false) -> void:
	var q: Array = _shop.tickets(key)
	var place := {}
	var site: Dictionary = _shop.site(key)
	var at_scale := 0
	# They browse until they have their basket, then wait to collect
	# the parcel before joining the till queue.
	for visit in site["deli"]:
		if at_scale >= deli_spots.size():
			break
		if site["picked"].has(visit) and not site["gone"].has(visit) and not site["served"].has(visit) and _shop.waits_for_parcel(site, visit):
			place[visit] = queue_spots.size() + at_scale
			at_scale += 1
	var room := queue_spots.size() if at_scale == 0 else mini(queue_spots.size(), 2)
	for i in mini(q.size(), room):
		place[str(q[i]["visit"])] = i
	for k in _people.keys():
		var p: Dictionary = _people[k]
		var state := str(p["state"])
		if state == "out":
			continue
		var visit := str(p["visit"])
		if (site["served"] as Dictionary).has(visit) or (site["gone"] as Dictionary).has(visit):
			_out_visits[visit] = true
			if (site["gone"] as Dictionary).has(visit) and int(p["member"]) == 0:
				_play("res://assets/sfx/bistro/guest_grumble.mp3", -12.0)
			p["queue"] = -1
			_leave(k, p)
			continue
		if state != "seat" or int(p["member"]) != 0:
			continue
		var want := int(place.get(visit, -1))
		if int(p.get("queue", -1)) == want:
			continue
		var node: Node3D = p["node"]
		var to: Vector3 = (_queue_spot(want)[0] as Vector3) if want >= 0 else (seats[int(p["seat"])]["pos"] as Vector3)
		p["queue"] = want
		POSES.set_pose(p["sprite"], str(p["base"]), "")
		if already_here:
			node.position = to
		else:
			_walk(p, node.position, to, "in")


func _cheers(table: int) -> void:
	var at_table: Array = []
	for p in _people.values():
		if str(p["state"]) != "seat" or int(p["seat"]) < 0 or bool(p["stand"]) or not bool(p["served"]):
			continue
		if int((seats[int(p["seat"])] as Dictionary).get("table", -2)) == table:
			at_table.append(p)
	if at_table.size() < 2:
		return
	for p in at_table:
		p["pose"] = "drink"
		p["next"] = _t + 1.6
	_play(SFX_CLINK, -6.0)


func _play(path: String, db: float) -> void:
	if not quiet and path != "" and ResourceLoader.exists(path):
		_one.stream = load(path)
		_one.volume_db = db
		_one.play()


func _is_served(p: Dictionary) -> bool:
	if _taproom != null:
		return _drink_of(p)
	if _kitchen == null:
		return ORDERS.served(key, str(p["visit"]))
	return not _kitchen.plate_for(key, str(p["visit"]), int(p["member"]), int(p["figures"]), str(p["arch"])).is_empty()


## The pub: what this one has in front of them now (taproom.glass_of), its sprite on
## their place; false when nothing (between rounds).
func _drink_of(p: Dictionary) -> bool:
	var g: Dictionary = _taproom.glass_of(key, str(p["visit"]), int(p["member"]))
	var spr: Sprite3D = p.get("drink", null)
	if g.is_empty() or spr == null:
		return false
	var drink := str(g.get("drink", "hladinka"))
	var pic := "mug_beer"
	var metres := 0.18
	if drink == "kofola":
		pic = "glass_kofola"
		metres = 0.17
	elif PUB_RULES.kind(drink) == "bar":
		pic = "shot_full"
		metres = 0.08
	var path := "res://assets/textury/pub/%s.png" % pic
	if str(spr.get_meta("pic", "")) != pic and ResourceLoader.exists(path):
		spr.texture = STATION3D.room_tex(path, metres)
		if spr.texture != null:
			spr.pixel_size = metres / float(maxi(1, spr.texture.get_height()))
			spr.offset = Vector2(0, float(spr.texture.get_height()) * 0.5)
		spr.set_meta("pic", pic)
	return true


## A plate lying on the table with what was put on it at the pass (the goulash and its
## dumplings, the fried cheese and chips...): flat pictures at the room's pixel. Returns
## the food's node (it goes down as they eat).
func _plate_of(prop: Node3D, plate: Dictionary) -> Node3D:
	_flat_quad(prop, "plate", 0.26, 0.004)
	var food := Node3D.new()
	food.name = "Food"
	prop.add_child(food)
	var parts: Dictionary = plate.get("parts", {})
	if parts.is_empty():
		parts = {"goulash": 1}
	if int(parts.get("goulash", 0)) > 0:
		_flat_quad(food, "goulash", 0.15, 0.012, Vector3(-0.03, 0, 0))
	for i in mini(int(parts.get("dumpling", 0)), 6):
		_flat_quad(food, "dumpling", 0.075, 0.014 + i * 0.001, Vector3(0.06, 0, -0.04 + (i % 3) * 0.04) + Vector3((i / 3) * 0.03, 0, 0))
	if int(parts.get("cheese", 0)) > 0:
		_flat_quad(food, "cheese", 0.13, 0.012, Vector3(-0.04, 0, 0))
	if int(parts.get("fries", 0)) > 0:
		_flat_quad(food, "fries", 0.11, 0.014, Vector3(0.05, 0, 0.02))
	return food


func _flat_quad(parent: Node3D, n: String, size_m: float, y: float, at := Vector3.ZERO) -> void:
	var path := TABLE_TEX + n + ".png"
	if not ResourceLoader.exists(path):
		return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size_m, size_m)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	mi.material_override = m
	mi.position = at + Vector3(0, y, 0)
	parent.add_child(mi)


## The bistro's marks: each person's head (global), whose visit and seat, their plate.
func heads() -> Array:
	var out: Array = []
	for k in _people:
		var p: Dictionary = _people[k]
		var node: Node3D = p["node"]
		if not is_instance_valid(node):
			continue
		var seated := str(p["state"]) == "seat" and not bool(p.get("stand", false))
		out.append({"head": node.global_position + Vector3(0, 1.32 if seated else 1.86, 0), "visit": str(p["visit"]),
			"member": int(p["member"]), "served": bool(p["served"]), "state": str(p["state"])})
	return out
