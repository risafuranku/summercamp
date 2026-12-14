extends RefCounted

## One world (W26, the user 4. 11.: "from outside the rooms real, from inside the camp real,
## always the one same world"): a room is built in the camp's own world where its building
## stands, its viewport drawing that world from the room's eye. Its windows and doorway are
## openings in the building's walls, the sun in it is the camp's own. What every such room
## has in common (the reception has its own copy of these in building_interior.gd).

## The building's glass, its door leaf, its window frames (building_models.GLASS_LAYER): the
## room's eye leaves them out (the room has its own glass, frames and door in them).
const GLASS_LAYER := 1 << 19
## Where a room is put to have its cube drawn (scripts/ui/room_cube.gd): high over the camp,
## past the camp's eye's far plane (under the land nothing is drawn at all).
const BAKE_UP := 2000.0
## A room can still be visible at its old transform for one draw while it is
## being put back. Keep the next one beyond the cube cameras' 40 m far plane.
const BAKE_CABIN := Vector3(0.0, BAKE_UP, 0.0)
const BAKE_CARAVAN := Vector3(96.0, BAKE_UP, 0.0)
const BAKE_TENT := Vector3(-96.0, BAKE_UP, 0.0)
## The camp's weather -> how much of the day's light it lets through (WEATHER_DAY_K, the
## reception's).
const WEATHER_DAY_K := {1: 0.94, 2: 0.76, 3: 0.68, 4: 0.54, 5: 0.36}


## The camp's own view (main's SubViewport) while you are in a room: not drawn (the room's
## viewport draws the camp through its windows: two views of it cost a third of the frame),
## nor heard from (the room's eye is the ear). `on` gives both back.
static func camp_view(tree: SceneTree, on: bool) -> void:
	var scene := tree.current_scene if tree != null else null
	var w3d = scene.get("_world_3d") if scene != null else null
	if not (w3d is Node3D) or not (w3d as Node3D).is_inside_tree():
		return
	var vp := (w3d as Node3D).get_viewport() as SubViewport
	if vp == null:
		return
	vp.audio_listener_enable_3d = on
	if not vp.has_meta("camp_update_mode"):
		vp.set_meta("camp_update_mode", vp.render_target_update_mode)
	vp.render_target_update_mode = int(vp.get_meta("camp_update_mode")) if on else SubViewport.UPDATE_DISABLED


## The room's viewport draws the camp's world (and the retro look treats it as a room's).
static func viewport(vp: SubViewport) -> void:
	vp.own_world_3d = false
	vp.set_meta("retro_room", true)


## The room's eye: far enough for the camp through its windows, the building's own glass
## and leaf left out, an exposure of its own (up by day: `eye_by_day`).
static func eye(cam: Camera3D) -> CameraAttributesPractical:
	cam.far = 600.0
	cam.cull_mask = 0xFFFFF & ~GLASS_LAYER
	var a := CameraAttributesPractical.new()
	cam.attributes = a
	return a


## The light inside the walls: an interior probe, its ambient the room's own (not the camp
## sky's). `fit` gives it its box.
static func probe(parent: Node3D, n: String) -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.name = n
	p.interior = true
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.blend_distance = 0.15
	# On the room's own things only: its box takes in what stands outside the walls too (the
	# reception's lit its back wall and the lean-to's roof from outside with the room's dim
	# ambient, a dark patch on the building, X2 of 5. 11.). `own_layer` marks them.
	p.reflection_mask = ROOM_LAYER
	parent.add_child(p)
	return p


## The roof over the room keeps the rain out: weather_visuals' drops hide where they meet
## this box (they fall round your body, through the roofs).
static func dry(parent: Node3D, n: String) -> GPUParticlesCollisionBox3D:
	var d := GPUParticlesCollisionBox3D.new()
	d.name = n
	# (The rain's streaks are not drawn inside it: weather_visuals._update_dry_boxes.)
	d.add_to_group("dry_box")
	parent.add_child(d)
	return d


## The probe's and the dry box's extent: room space `lo`..`hi` (the floor to under the roof).
static func fit(p: ReflectionProbe, d: GPUParticlesCollisionBox3D, lo: Vector3, hi: Vector3) -> void:
	if p != null:
		p.position = (lo + hi) * 0.5
		p.size = hi - lo + Vector3(0.1, 0.0, 0.1)
	if d != null:
		d.position = (lo + hi) * 0.5 + Vector3(0, -0.25, 0)
		d.size = hi - lo + Vector3(0.1, 0.5, 0.1)


## How much the camp's sun shines now: 0 under the horizon and on a grey day, 1 a clear
## day's sun, low or high.
static func sun_shining(tree: SceneTree, weather: int) -> float:
	var scene := tree.current_scene if tree != null else null
	var sun = scene.get("sun") if scene != null else null
	if not (sun is DirectionalLight3D) or not (sun as Node3D).is_inside_tree() or not (sun as Node3D).visible:
		return 0.0
	var wk: float = WEATHER_DAY_K.get(weather, 1.0)
	return clampf((sun as DirectionalLight3D).light_energy, 0.0, 1.0) * wk * wk


## How far a room's own light goes down by day: `x` the day (by the hour, or while the sun
## still shines in), `y` how bright it is out there (a grey day has the lamp back on and
## the eye open for it).
static func day_of(daylight: float, tree: SceneTree, weather: int) -> Vector2:
	var day := maxf(clampf(daylight, 0.0, 1.0), sun_shining(tree, weather))
	return Vector2(day, day * float(WEATHER_DAY_K.get(weather, 1.0)))


## A lit room seen from out in the dark: its fill this many times what it is from inside, a
## lamp of this much more beside its own. To the eye used to the night a lit window is the
## brightest thing on the path (the user 6. 11.: the lit cabins darker than the grass in
## front of them); in the room the eye has come round and the lamp is the lamp.
const CAMP_GLOW := 2.6
const CAMP_LAMP := 1.9
## How quickly it goes as you come in at the door and is back as you walk off (a share a second).
const GLOW_SPEED := 2.5


## The lamp for the eye outside: on the room's own layer, no shadows.
static func camp_lamp(parent: Node3D, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "CampGlow"
	l.position = at
	l.light_color = Color(1.0, 0.86, 0.64)
	l.omni_range = 6.0
	l.light_energy = 0.0
	l.light_cull_mask = ROOM_LAYER
	l.visible = false
	parent.add_child(l)
	return l


## This frame's glow, from `now` (0 you in the room, 1 lit and seen from the dark), its lamp set.
static func glow_step(now: float, want: bool, delta: float, lamp: OmniLight3D) -> float:
	now = move_toward(now, 1.0 if want else 0.0, delta * GLOW_SPEED)
	if lamp != null:
		lamp.light_energy = CAMP_LAMP * now
		lamp.visible = now > 0.0
	return now


## The room's fill at that glow.
static func glow_fill(energy: float, glow: float) -> float:
	return lerpf(energy, maxf(energy, 0.3) * CAMP_GLOW, glow)


## The room's sounds are the camp's now (a fridge, a stove, a telly): heard from the camp,
## they come through the walls.
static func sounds_through_walls(root: Node, walls: bool) -> void:
	if root == null:
		return
	var ws = load("res://scripts/ambient/world_sounds.gd")
	for n in root.find_children("*", "AudioStreamPlayer3D", true, false):
		var a := n as AudioStreamPlayer3D
		if not a.has_meta("bus_in"):
			a.set_meta("bus_in", str(a.bus))
		var bus_in := str(a.get_meta("bus_in"))
		a.bus = StringName(ws.wall_bus(bus_in) if walls else bus_in)


## A room's own layer (building_models.ROOM_LAYER, the businesses' rooms have it too): its
## lamps light it and nothing outside its walls (a hall's tubes lit the grass round the
## building through them). Every mesh under `root` on the camp's layer gets it, every lamp
## lights only it; again now and then for what comes in later (guests, things).
const ROOM_LAYER := 1 << 13
## A layer no camera has (their masks end at bit 19). Not 0: a mesh on no layer at all, shown
## as a door opened, was paired with the lamps in reach and never let go of them: the engine's
## "indexing did not unpair geometries from light" when the game was shut, and a crash after it.
const NO_EYE := 1 << 20


static func own_lights(root: Node) -> void:
	if root == null:
		return
	own_layer(root)
	for n in root.find_children("*", "Light3D", true, false):
		(n as Light3D).light_cull_mask = ROOM_LAYER


## Every mesh under `root` on the room's own layer as well as the camp's: its probe's ambient
## is for them (now and then again, for what comes in later).
static func own_layer(root: Node) -> void:
	if root == null:
		return
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if (g.layers & 1) != 0 and (g.layers & ROOM_LAYER) == 0:
			g.layers |= ROOM_LAYER


## The dark doorways behind a building's leaves (door_anim's, a tent's own): not drawn while
## the room stands in the building, the room itself being there (seen from the room, the dark
## stood in the doorway, the camp behind it).
static func doorways(structure: Node3D) -> Array:
	var out: Array = []
	if structure == null or not is_instance_valid(structure):
		return out
	var da = load("res://scripts/attractions/door_anim.gd")
	for d in da.find_doors(structure):
		var w = da.way_of(d)
		if w != null and not w in out:
			out.append(w)
	for w in structure.find_children("*Way", "MeshInstance3D", true, false):
		if not w in out:
			out.append(w)
	return out


## Every way in `ways` hidden (on no eye's layer) or back (the camp's layer).
static func hide_ways(ways: Array, hide: bool) -> void:
	for w in ways:
		if w != null and is_instance_valid(w):
			(w as MeshInstance3D).layers = NO_EYE if hide else 1


## Window glass: a little grey-green, the sky and the sun's glint on it at a slant.
## The same with somebody's shape able to go by behind it (a lodging's panes).
static func figure_glass() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://materials/pane_figure.gdshader")
	m.set_shader_parameter("figure_tex", load("res://assets/textury/npc/host1.png"))
	return m


static func clear_glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Dark, its shine all reflection: a pale pane took the torch's beam as a grey disc, the light
	# seemingly stopped on the glass (playtest 14. 11.: "most of the light splats on the window").
	m.albedo_color = Color(0.05, 0.06, 0.06, 0.14)
	m.roughness = 0.06
	m.metallic_specular = 0.9
	return m
