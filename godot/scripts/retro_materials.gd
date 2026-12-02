extends Node

## The PS1/Build look on every surface in the game's 3D (playtest 17. 10.: "wobbly vertex
## edges, textures stretching with the view, sprites lit properly by the lamps, the torch
## on the corn, real mood"):
##   - no vertex shiver (Richard 25. 11.: „odstranit veškerý PS jiggle (hlavně stromy, sklad
##     apod)“): the vertices used to snap to a coarse screen grid, edges shook as you moved;
##   - textures are mapped affine (as the PlayStation did), so they swim and stretch with
##     the angle you see them at (less on big surfaces, none on the ground);
##   - sprites, cut-outs and the corn are lit by every lamp and the torch whichever way
##     they face (no N.L: Build lit its sprites by the sector), so a lamp behind a guest
##     or a torch on the corn lights them; solid things keep their Lambert.
##
## It does not touch the game's materials: every StandardMaterial3D on a mesh or sprite
## stays the node's (the code that changes a lamp's glow or swaps a window's material
## goes on working on it); the renderer is handed a ShaderMaterial made from it instead
## (RenderingServer instance overrides), and what changes on the original is copied over.
## Godot says nothing when a material's colour or picture changes, nor when a node gets
## another material, so they are looked at a share a frame: the materials (2 500 in a camp)
## one by one, not the nodes (8 600, most of them sharing one), what has changed once
## (a lamp, a window, a fire) every frame from then on, and only what changed is handed on.
## A sprite says when its picture changes (texture_changed). (It was a rolling check of 400
## nodes a frame and every sprite every frame: 5.8 ms of each frame, 2. 12. 2026,
## tools/frame_cost.)
##
## Started by RetroRender.register(), one per game (root/RetroMaterials).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const AFFINE := 0.6
## A frame's share: nodes looked at for another material (a swap shows at once as the plain
## material, the look follows within a cycle), materials for a change of their own, and the
## materials that have changed before (VOLATILE: every frame while there are few of them).
const NODES_PER_FRAME := 160
const STDS_PER_FRAME := 60
const VOLATILE_PER_FRAME := 32
## The multimeshes (the corn, the forest walls) every this many frames.
const MULTIS_EVERY := 4
## After a change a material is copied every frame for this long (a flicker, a fade).
const HOT_SECONDS := 4.0
## Size buckets (how much a surface's texture may swim): 0 small, 1 medium, 2 big (the
## ground, the lake), 3 lying flat on the ground or a tiny tuft: no swim, 4 inside a room
## (a viewport with its own world): none either. A room is all near
## surfaces in layers a centimetre apart (rugs, skirting, posters, bedding): snapped they
## cut into each other and the walls' big triangles tore along the diagonal (playtest
## 18. 10.: "terrible clipping of the textures, mostly in interiors").
const B_FLAT := 3
const B_ROOM := 4
const AFFINE_BY_BUCKET := [AFFINE, AFFINE * 0.3, 0.0, 0.0, 0.0, 0.0]
const AFFINE_TRIPLANAR := [AFFINE * 0.7, AFFINE * 0.2, 0.0, 0.0, 0.0, 0.0]
## Lettering's own bucket: neither swims nor snaps (the playtest of 30. 10.: "the signs
## with a number or a text on them flicker unreadably"). A sign's board, a lodging's plate,
## a poster: meta "retro_text" from the code that makes it, or a picture named for it.
const B_TEXT := 5
const TEXT_PICTURES := ["sign", "poster", "noticeboard", "lettering", "label", "menu_board", "timetable"]

var enabled := true
var _shaders: Dictionary = {}       # variant key -> Shader
var _conv: Dictionary = {}          # "std id|size bucket" -> {std (weak), mat, sig, hot, big}
var _by_std: Dictionary = {}        # std id -> [conv records]
var _hot: Array = []                # conv records being watched every frame
## The nodes as three lists side by side (a dictionary each took a third of the time):
## the node, the material over all of it as last seen, its surfaces' as last seen.
var _n_obj: Array = []
var _n_over: Array = []
var _n_slots: Array = []
var _queue: Array = []
var _cursor := 0
## The originals the same way: a weak ref, its stand-ins (the array in _by_std), its id.
var _s_ref: Array = []
var _s_convs: Array = []
var _s_id: Array = []
var _std_cursor := 0
## Those that have changed before.
var _volatile: Dictionary = {}      # std id -> true
var _v_ref: Array = []
var _v_convs: Array = []
var _vol_cursor := 0
var _multis: Array = []             # {node wr, over}
var _multi_frame := 0
## Forgetting the stand-ins of originals nobody holds any more (a room's materials, made
## anew each time it is built: kept, they piled up visit after visit, hundreds of
## materials and their pictures each time, until the graphics memory ran out and rooms,
## windows and Builder's 3D went black; playtest 21. 10.).
const PRUNE_EVERY_SEC := 3.0
var _prune_t := 0.0


static func ensure(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	if tree.root.get_node_or_null("RetroMaterials") != null:
		return
	var n = load("res://scripts/retro_materials.gd").new()
	n.name = "RetroMaterials"
	tree.root.add_child.call_deferred(n)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	# What is already there.
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		_on_node_added(n)


## What is being made out of sight a share at a time (the village, town_trip._start_town):
## its nodes a few a frame. All at once they were 190 ms of one frame.
const PATIENT_PER_FRAME := 40
var patient: Node
var _slow: Array = []
var _slow_at := 0


## Nothing of `patient` left to go through.
func settled() -> bool:
	return _slow_at >= _slow.size()


## Meta "retro_skip": left as it is (the lightning far off past the fog keeps its own
## fog-free material).
func _on_node_added(n: Node) -> void:
	if n.has_meta("retro_skip"):
		return
	if n is MeshInstance3D or n is Sprite3D or n is MultiMeshInstance3D:
		if patient != null and is_instance_valid(patient) and patient.is_ancestor_of(n):
			_slow.append(weakref(n))
		else:
			_queue.append(weakref(n))
	elif n is Label3D:
		_labels_new.append(weakref(n))


## Lettering (Label3D: a sign's name, a lodging's number) is not this look's to redraw,
## so it was not pulled: the board it is painted on was, and from some metres off the
## board came out over its own letters (playtest 25. 10.: "the cabins' numbers drowned
## under the blue, the same with the tents, the caravans and signs in general"). Every
## frame each one is put a share of its distance nearer its eye, along the line to it (so
## it stays where it is on the screen), more than any board or quad (PULL_SMALL).
const LABEL_PULL := 0.011
var _labels_new: Array = []
var _labels: Array = []          # {ref, base: its own position, last: as set here}
## Label id -> its record. A label that comes into the tree again (hung on a door with
## door_anim: reparented) is still the one label: two records took each other's pulled place
## for a move of its own, a share nearer the eye every frame, and the toilets' M and Z flew
## after you all over the map (the user 5. 11., "for the third time").
var _label_recs: Dictionary = {}


func _pull_labels() -> void:
	for wr in _labels_new:
		var l = wr.get_ref()
		if l != null and is_instance_valid(l) and not (l as Label3D).no_depth_test and not (l as Node).has_meta("retro_skip"):
			var id: int = (l as Node).get_instance_id()
			if _label_recs.has(id):
				(_label_recs[id] as Dictionary)["moved"] = true
				continue
			var rec := {"ref": wr, "base": (l as Label3D).position, "last": (l as Label3D).position, "id": id}
			_label_recs[id] = rec
			_labels.append(rec)
	_labels_new.clear()
	var keep: Array = []
	for rec in _labels:
		var l = (rec["ref"] as WeakRef).get_ref()
		if l == null or not is_instance_valid(l):
			_label_recs.erase(int(rec["id"]))
			continue
		keep.append(rec)
		var lb := l as Label3D
		if not lb.is_inside_tree() or not lb.is_visible_in_tree():
			continue
		var cam := lb.get_viewport().get_camera_3d()
		# Under a new parent, kept where it was: pulled as it stood, so its own place is back
		# along the line from the eye.
		if bool(rec.get("moved", false)):
			rec.erase("moved")
			if cam != null and lb.get_parent() is Node3D:
				var eye0 := cam.global_position
				var own: Vector3 = eye0 + (lb.global_position - eye0) / (1.0 - LABEL_PULL)
				rec["base"] = (lb.get_parent() as Node3D).global_transform.affine_inverse() * own
				rec["last"] = lb.position
		# Moved by its own code since: that is where it is now.
		if lb.position != rec["last"]:
			rec["base"] = lb.position
		if cam == null:
			continue
		var p := lb.get_parent() as Node3D
		var at: Vector3 = (p.global_transform if p != null else Transform3D.IDENTITY) * (rec["base"] as Vector3)
		var eye := cam.global_position
		lb.global_position = eye + (at - eye) * (1.0 - LABEL_PULL)
		rec["last"] = lb.position
	_labels = keep


## Build's visibility for the shaders (build_vis_dist, build_vis_dark): by day things
## only dull a little far off; at night the dark comes in close, in steps.
static var _globals_added := false


static func _ensure_globals() -> void:
	if _globals_added:
		return
	_globals_added = true
	for p in [["build_vis_dist", 90.0], ["build_vis_dark", 0.0]]:
		RenderingServer.global_shader_parameter_add(p[0], RenderingServer.GLOBAL_VAR_TYPE_FLOAT, p[1])


## Set by Builder's 3D view while it shows (0: not).
static var vis_far := 0.0


func _visibility() -> void:
	_ensure_globals()
	var main := INSTANCE.main_of(self)
	var h = main.get("_time_of_day_hours") if main != null else null
	var night := 0.0
	if h != null:
		var hr := float(h)
		if hr >= 21.0 or hr < 5.0:
			night = 1.0
		elif hr >= 18.0:
			night = (hr - 18.0) / 3.0
		elif hr < 8.0:
			night = (8.0 - hr) / 3.0
	# Builder's 3D view (scripts/builder/map3d.gd) far up over the map wants to see it: the
	# dark pushed out to its own distance while it shows (the player sits at the PC then).
	var vis := Vector2(maxf(lerpf(90.0, 34.0, night), vis_far), lerpf(0.22, 0.55, night))
	if vis != _vis_set:
		_vis_set = vis
		RenderingServer.global_shader_parameter_set("build_vis_dist", vis.x)
		RenderingServer.global_shader_parameter_set("build_vis_dark", vis.y)


var _vis_set := Vector2(-1.0, -1.0)


func _process(delta: float) -> void:
	if not enabled:
		return
	_visibility()
	_pull_labels()
	# New nodes, once they are in their world.
	var q := _queue
	_queue = []
	var take := _slow.size() if patient == null else mini(_slow_at + PATIENT_PER_FRAME, _slow.size())
	if _slow_at < take:
		q.append_array(_slow.slice(_slow_at, take))
		_slow_at = take
		if _slow_at >= _slow.size():
			_slow.clear()
			_slow_at = 0
	for wr in q:
		var n = wr.get_ref()
		# (Its meta may come just after it went in: still left as it is.)
		if n != null and is_instance_valid(n) and (n as Node).is_inside_tree() and not (n as Node).has_meta("retro_skip"):
			_track(n)
	# Another material on a node (the swap itself shows at once: the node hands it to the
	# renderer; its look follows here).
	for i in mini(NODES_PER_FRAME, _n_obj.size()):
		if _n_obj.is_empty():
			break
		_cursor = (_cursor + 1) % _n_obj.size()
		var o = _n_obj[_cursor]
		if not is_instance_valid(o):
			var last := _n_obj.size() - 1
			_n_obj[_cursor] = _n_obj[last]
			_n_over[_cursor] = _n_over[last]
			_n_slots[_cursor] = _n_slots[last]
			_n_obj.pop_back()
			_n_over.pop_back()
			_n_slots.pop_back()
			continue
		var mi: MeshInstance3D = o
		var was = _n_over[_cursor]
		if mi.material_override != was or (was == null and _slots_changed(mi, _n_slots[_cursor])):
			_apply_at(_cursor)
	# Changes on the originals: the ones that have changed before, then all in turn.
	for i in mini(VOLATILE_PER_FRAME, _v_ref.size()):
		_vol_cursor = (_vol_cursor + 1) % _v_ref.size()
		_check_std(_v_ref[_vol_cursor], _v_convs[_vol_cursor], 0, false)
	for i in mini(STDS_PER_FRAME, _s_ref.size()):
		_std_cursor = (_std_cursor + 1) % _s_ref.size()
		_check_std(_s_ref[_std_cursor], _s_convs[_std_cursor], int(_s_id[_std_cursor]), true)
	var still: Array = []
	for c in _hot:
		c["hot"] = float(c["hot"]) - delta
		_sync(c)
		if float(c["hot"]) > 0.0:
			still.append(c)
	_hot = still
	# Multimeshes: their material swapped (a change on it is the materials' round above).
	_multi_frame += 1
	if _multi_frame % MULTIS_EVERY == 0:
		_check_multis()
	_prune_t -= delta
	if _prune_t <= 0.0:
		_prune_t = PRUNE_EVERY_SEC
		_prune()


func _check_multis() -> void:
	var multis_left: Array = []
	for mr in _multis:
		var mmi = mr["node"].get_ref()
		if mmi == null or not is_instance_valid(mmi):
			continue
		multis_left.append(mr)
		var cur = (mmi as MultiMeshInstance3D).material_override
		if cur != mr["over"]:
			mr["over"] = cur
			var cm := _converted(cur, int(mr.get("big", 1)))
			RenderingServer.instance_geometry_set_material_override(mmi.get_instance(), cm.get_rid() if cm != null else (cur.get_rid() if cur != null else RID()))
	_multis = multis_left


## One original looked at: what changed on it copied to each of its stand-ins (all synced
## together, so the first one's values stand for them), and from then on it is one of the
## volatile (`mark`; its id, which for a material is below zero). A gone one waits for _prune.
func _check_std(ref: WeakRef, convs: Array, id: int, mark: bool) -> void:
	var o = ref.get_ref()
	if o == null or convs.is_empty():
		return
	var std: StandardMaterial3D = o
	if _same(std, convs[0]["sig"]):
		return
	var now := _sig(std)
	for c in convs:
		_sync(c, false, now)
	if mark and not _volatile.has(id):
		_volatile[id] = true
		_v_ref.append(ref)
		_v_convs.append(convs)


## Drops the stand-ins whose original is gone (nothing draws with it any more: a node
## that swaps it out is re-pointed by the rolling check while its record still holds it).
func _prune() -> void:
	var dead: Array = []
	for key in _conv:
		if (_conv[key]["std"] as WeakRef).get_ref() == null:
			dead.append(key)
	if dead.is_empty():
		return
	for key in dead:
		_conv.erase(key)
	for id in _by_std.keys():
		var live: Array = []
		for c in _by_std[id]:
			if (c["std"] as WeakRef).get_ref() != null:
				live.append(c)
		if live.is_empty():
			_by_std.erase(id)
			_volatile.erase(id)
		else:
			_by_std[id] = live
	# The lists again from what is left (_by_std's arrays are new ones now).
	var ref: Array = []
	var convs: Array = []
	var ids: Array = []
	var vref: Array = []
	var vconvs: Array = []
	for k in _s_id.size():
		var id: int = _s_id[k]
		if _by_std.has(id):
			ref.append(_s_ref[k])
			convs.append(_by_std[id])
			ids.append(id)
			if _volatile.has(id):
				vref.append(_s_ref[k])
				vconvs.append(_by_std[id])
	_s_ref = ref
	_s_convs = convs
	_s_id = ids
	_v_ref = vref
	_v_convs = vconvs
	_std_cursor = 0
	_vol_cursor = 0
	var hot: Array = []
	for c in _hot:
		if (c["std"] as WeakRef).get_ref() != null:
			hot.append(c)
	_hot = hot


# ── nodes ────────────────────────────────────────────────────────────────────

func _track(n: Node) -> void:
	if n is Sprite3D:
		_track_sprite(n as Sprite3D)
		return
	if n is MultiMeshInstance3D:
		_track_multi(n as MultiMeshInstance3D)
		return
	var mi := n as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	_n_obj.append(mi)
	_n_over.append(null)
	_n_slots.append([])
	_apply_at(_n_obj.size() - 1)


## The look for node k, and what it has now kept to be compared.
func _apply_at(k: int) -> void:
	var got := _apply_mesh(_n_obj[k])
	_n_over[k] = got[0]
	_n_slots[k] = got[1]


## Its surfaces' materials other than they were (a node with one over all of them has none
## to look at).
static func _slots_changed(mi: MeshInstance3D, slots: Array) -> bool:
	var mesh := mi.mesh
	if mesh == null:
		return false
	if slots.size() != mesh.get_surface_count():
		return true
	for s in slots.size():
		var cur: Material = mi.get_surface_override_material(s)
		if cur == null:
			cur = mesh.surface_get_material(s)
		if cur != slots[s]:
			return true
	return false


## The corn, the forest walls: one material over the lot.
func _track_multi(mmi: MultiMeshInstance3D) -> void:
	var rid := mmi.get_instance()
	var over := mmi.material_override
	if not rid.is_valid() or over == null:
		return
	var big := _multi_bucket(mmi)
	var m := _converted(over, big)
	if m != null:
		RenderingServer.instance_geometry_set_material_override(rid, m.get_rid())
		_multis.append({"node": weakref(mmi), "over": over, "big": big})


## Grass tufts and the like (each piece under a metre) do not snap; the corn and the
## forest walls do.
func _multi_bucket(mmi: MultiMeshInstance3D) -> int:
	if _in_room(mmi):
		return B_ROOM
	var mm := mmi.multimesh
	if mm != null and mm.mesh != null:
		var a := mm.mesh.get_aabb()
		if maxf(a.size.x, maxf(a.size.y, a.size.z)) < 0.8:
			return B_FLAT
	return 1


## How much a mesh is pulled in front of what it lies on (the shader's depth_pull, a share
## of its distance): a quad (a face on a wall, a sign, a window, a poster) and a thin
## board (a door, a shutter, a plank on a box); smaller ones more, so a sign wins over
## the face under it. Everything else 0.
const PULL_BIG := 0.005
const PULL_SMALL := 0.009
const THIN := 0.06


func _pull_of(mi: MeshInstance3D) -> float:
	# A board with lettering on it (building_models._label): pulled, it came out in front
	# of its own letters (the toilets' WC, the showers' plate were blank: playtest 21. 10.).
	if mi.has_meta("retro_no_pull"):
		return 0.0
	# A model's own say, for what must stay over a pulled quad (a window's bar over its pane).
	if mi.has_meta("retro_pull"):
		return float(mi.get_meta("retro_pull"))
	var mesh := mi.mesh
	var s := mi.global_transform.basis.get_scale()
	if mesh is QuadMesh or mesh is PlaneMesh:
		var sz: Vector2 = (mesh as QuadMesh).size if mesh is QuadMesh else (mesh as PlaneMesh).size
		var area := sz.x * sz.y * maxf(s.x, 0.01) * maxf(s.y, 0.01)
		return PULL_BIG if area >= 3.0 else PULL_SMALL
	if mesh is BoxMesh:
		var b := (mesh as BoxMesh).size * s
		if minf(b.x, minf(b.y, b.z)) < THIN and maxf(b.x, maxf(b.y, b.z)) > 0.25:
			return PULL_BIG
	return 0.0


## The stand-ins handed to the renderer for a node: [the material over all of it, its
## surfaces' materials] as they are now.
func _apply_mesh(mi: MeshInstance3D) -> Array:
	var rid := mi.get_instance()
	if not rid.is_valid():
		return [null, []]
	var big := _bucket(mi)
	if big != B_ROOM and _is_text(mi):
		big = B_TEXT
	# (A flat thing's own say counts too: the rain's puddles over the bumps of the ground.)
	var pull := _pull_of(mi) if big != B_FLAT or mi.has_meta("retro_pull") else 0.0
	var no_snow := _bare(mi)
	var over := mi.material_override
	if over != null:
		var m := _converted(over, big, pull, no_snow)
		RenderingServer.instance_geometry_set_material_override(rid, m.get_rid() if m != null else (over as Material).get_rid())
		return [over, []]
	RenderingServer.instance_geometry_set_material_override(rid, RID())
	var slots: Array = []
	for i in mi.mesh.get_surface_count():
		var src: Material = mi.get_surface_override_material(i)
		if src == null:
			src = mi.mesh.surface_get_material(i)
		slots.append(src)
		var m := _converted(src, big, pull, no_snow)
		if m != null:
			RenderingServer.instance_set_surface_override_material(rid, i, m.get_rid())
		elif src != null:
			RenderingServer.instance_set_surface_override_material(rid, i, src.get_rid())
	return [null, slots]


## How much the texture may swim on a thing this size (big walls a little, the ground not).
func _bucket(mi: MeshInstance3D) -> int:
	if _in_room(mi):
		return B_ROOM
	var a := mi.get_aabb()
	var s := mi.global_transform.basis.get_scale()
	var longest := maxf(a.size.x * s.x, maxf(a.size.y * s.y, a.size.z * s.z))
	# Lying flat on the ground (a path, a verge, the grass overlay, a decal).
	var lowest := (mi.global_transform * a.position).y
	if a.size.y * s.y < 0.12 and longest > 0.5 and lowest < 0.6 and absf(mi.global_basis.y.normalized().y) > 0.9:
		return B_FLAT
	if longest > 24.0:
		return 2
	if longest > 6.0:
		return 1
	return 0


## Lettering or a plate it is on (see B_TEXT).
static func _is_text(mi: MeshInstance3D) -> bool:
	if mi.has_meta("retro_text"):
		return true
	var mat := mi.material_override as StandardMaterial3D
	if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		mat = mi.get_active_material(0) as StandardMaterial3D
	if mat == null or mat.albedo_texture == null:
		return false
	var f := mat.albedo_texture.resource_path.get_file().to_lower()
	for w in TEXT_PICTURES:
		if f.contains(w):
			return true
	return false


## A sign's letters (Label3D) drawn from a font with mipmaps, read nearest up close and
## averaged far off: nearest from a few metres, the small letters broke up anew every step
## you took. One copy of each font.
static var _sign_fonts: Dictionary = {}


static func sign_font(f: Font) -> Font:
	if f == null:
		return null
	var id := f.get_instance_id()
	if not _sign_fonts.has(id):
		var c := f.duplicate()
		if c is FontFile:
			(c as FontFile).generate_mipmaps = true
		_sign_fonts[id] = c
	return _sign_fonts[id]


## A sign's letters twice as heavy: the same text again one font pixel to the right and
## one down (copies of it, its children). From a few metres a stroke of one font pixel is
## under one of the game's screen pixels and dropped out as you walked ("1" read ":").
static func bold(l: Label3D) -> void:
	for off in [Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(1, -1, 0)]:
		var c := Label3D.new()
		c.name = "Bold"
		c.text = l.text
		c.font = l.font
		c.font_size = l.font_size
		c.pixel_size = l.pixel_size
		c.modulate = l.modulate
		c.outline_size = 0
		c.shaded = l.shaded
		c.double_sided = l.double_sided
		c.texture_filter = l.texture_filter
		c.alpha_cut = l.alpha_cut
		c.horizontal_alignment = l.horizontal_alignment
		c.vertical_alignment = l.vertical_alignment
		c.position = off * l.pixel_size + Vector3(0, 0, -0.0005)
		c.set_meta("retro_skip", true)
		l.add_child(c)
		# A changed number (a renumbering) is the copies' too.
		l.set_meta("bold_copies", true)


## Drawn by a viewport with a world of its own (the bus, the pipes), or a room's built in the
## camp's world (meta "retro_room" on its viewport: building_interior, W26).
func _in_room(n: Node) -> bool:
	var vp := n.get_viewport()
	return vp is SubViewport and ((vp as SubViewport).own_world_3d or vp.has_meta("retro_room"))


## Out of the snow: the 380 (its floor and seats face up as a roof does).
func _bare(n: Node) -> bool:
	while n != null:
		if n.is_in_group("bus_380"):
			return true
		n = n.get_parent()
	return false


## A sprite's stand-in, kept on it (meta: its own id, the material; a copy made with
## duplicate() carries the meta but not the id) and told of a new picture by the sprite.
const SPRITE_META := "retro_sprite_mat"


func _track_sprite(s: Sprite3D) -> void:
	var rid := s.get_instance()
	if not rid.is_valid() or s.material_override != null:
		return
	var had = s.get_meta(SPRITE_META) if s.has_meta(SPRITE_META) else null
	if had is Array and int(had[0]) == s.get_instance_id():
		# Back in the tree (moved under another parent): the same stand-in.
		RenderingServer.instance_geometry_set_material_override(rid, (had[1] as ShaderMaterial).get_rid())
		return
	var m := ShaderMaterial.new()
	m.shader = _shader(_sprite_variant(s))
	m.set_shader_parameter("albedo_tex", s.texture)
	m.set_shader_parameter("has_tex", s.texture != null)
	m.set_shader_parameter("albedo_color", Color(1, 1, 1, 1))
	m.set_shader_parameter("affine", 0.0)
	RenderingServer.instance_geometry_set_material_override(rid, m.get_rid())
	s.set_meta(SPRITE_META, [s.get_instance_id(), m])
	s.texture_changed.connect(_on_sprite_texture.bind(weakref(s)))


## Birds, leaves, hens: a new picture every few frames.
func _on_sprite_texture(wr: WeakRef) -> void:
	var s = wr.get_ref()
	if s == null:
		return
	var had = (s as Object).get_meta(SPRITE_META) if (s as Object).has_meta(SPRITE_META) else null
	if not (had is Array) or int(had[0]) != (s as Object).get_instance_id():
		return
	var t: Texture2D = (s as Sprite3D).texture
	(had[1] as ShaderMaterial).set_shader_parameter("albedo_tex", t)
	(had[1] as ShaderMaterial).set_shader_parameter("has_tex", t != null)


func _sprite_variant(s: Sprite3D) -> Dictionary:
	return {
		"lit": s.shaded,
		"cull": "disabled" if s.double_sided else "back",
		"alpha": 1 if s.alpha_cut == SpriteBase3D.ALPHA_CUT_DISCARD else (0 if s.alpha_cut == SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS else 2),
		"billboard": int(s.billboard),
		"triplanar": false,
		"emission": 0,
		"sprite_light": true,
		"vcolor": true,
		"no_depth": s.no_depth_test,
	}


# ── materials ────────────────────────────────────────────────────────────────

## The ShaderMaterial for a StandardMaterial3D (made once, kept), or null when it is not
## one we can stand in for.
func _converted(src, big: int, pull := 0.0, no_snow := false) -> ShaderMaterial:
	var std := src as StandardMaterial3D
	if std == null or not _supported(std):
		return null
	var key := "%d|%d|%d|%d" % [std.get_instance_id(), big, roundi(pull * 10000.0), int(no_snow)]
	if _conv.has(key):
		return _conv[key]["mat"]
	var m := ShaderMaterial.new()
	m.shader = _shader(_variant(std))
	m.render_priority = std.render_priority
	var c := {"std": weakref(std), "mat": m, "sig": [], "hot": 0.0, "big": big, "pull": pull, "no_snow": no_snow}
	_conv[key] = c
	if not _by_std.has(std.get_instance_id()):
		_by_std[std.get_instance_id()] = []
		_s_ref.append(c["std"])
		_s_convs.append(_by_std[std.get_instance_id()])
		_s_id.append(std.get_instance_id())
	_by_std[std.get_instance_id()].append(c)
	_sync(c, true)
	return m


func _supported(std: StandardMaterial3D) -> bool:
	if std.normal_enabled or std.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES or std.fixed_size:
		return false
	if std.detail_enabled or std.heightmap_enabled or std.refraction_enabled or std.use_point_size:
		return false
	if std.next_pass != null:
		return false
	return true


func _variant(std: StandardMaterial3D) -> Dictionary:
	var alpha := 0
	if std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
		alpha = 1
	elif std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
		alpha = 2
	var cull := "back"
	if std.cull_mode == BaseMaterial3D.CULL_DISABLED:
		cull = "disabled"
	elif std.cull_mode == BaseMaterial3D.CULL_FRONT:
		cull = "front"
	var emission := 0
	if std.emission_enabled:
		emission = 2 if std.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY else 1
	return {
		"lit": std.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED,
		"cull": cull,
		"alpha": alpha,
		"billboard": int(std.billboard_mode),
		"triplanar": std.uv1_triplanar,
		"emission": emission,
		# Cut-outs seen from both sides (sprites, the corn, fences, washing) and billboards
		# are lit like Build's sprites: by the light, not by which way they face it.
		"sprite_light": std.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or (alpha == 1 and cull == "disabled"),
		"vcolor": std.vertex_color_use_as_albedo,
		"no_depth": std.no_depth_test,
	}


## What the game changes on an original (colour, picture, glow, tiling), as values compared
## (written out as text for each of 400 nodes a frame they took 7 ms, 6. 11.).
static func _sig(std: StandardMaterial3D) -> Array:
	return [std.albedo_color, std.albedo_texture, std.emission_enabled, std.emission, std.emission_energy_multiplier, std.emission_texture, std.uv1_scale, std.uv1_offset]


## The original as it was when last copied (nothing made to compare it: most never change,
## and an array a look was half the cost). What changes most first.
static func _same(std: StandardMaterial3D, s: Array) -> bool:
	return (s.size() == 8 and std.emission_energy_multiplier == s[4] and std.albedo_color == s[0] and std.emission == s[3]
		and std.albedo_texture == s[1] and std.emission_enabled == s[2] and std.uv1_offset == s[7] and std.emission_texture == s[5]
		and std.uv1_scale == s[6])


## Copies onto the stand-in what changed on its original, only that (`sig` the original's
## values when the caller has them). The first time, or forced, or with another shader
## (the glow switched on or off): everything.
func _sync(c: Dictionary, force := false, sig = null) -> void:
	var std := (c["std"] as WeakRef).get_ref() as StandardMaterial3D
	if std == null:
		return
	var old: Array = c["sig"]
	if not force and not (sig is Array) and _same(std, old):
		return
	var now: Array = sig if sig is Array else _sig(std)
	if not force and now == old:
		return
	var all := force or old.is_empty()
	if not all:
		# Something about it is changing: watch it every frame for a while.
		if float(c["hot"]) <= 0.0:
			_hot.append(c)
		c["hot"] = HOT_SECONDS
	c["sig"] = now
	var m: ShaderMaterial = c["mat"]
	if all or now[2] != old[2]:
		var sh := _shader(_variant(std))
		if m.shader != sh:
			m.shader = sh
			all = true
	if all:
		var big: int = c["big"]
		m.set_shader_parameter("alpha_scissor", std.alpha_scissor_threshold)
		m.set_shader_parameter("depth_pull", float(c.get("pull", 0.0)))
		m.set_shader_parameter("room_thing", big == B_ROOM)
		m.set_shader_parameter("bare", bool(c.get("no_snow", false)))
		m.set_shader_parameter("affine", AFFINE_BY_BUCKET[big] if not std.uv1_triplanar else AFFINE_TRIPLANAR[big])
	if all or now[0] != old[0]:
		m.set_shader_parameter("albedo_color", now[0])
	if all or now[1] != old[1]:
		m.set_shader_parameter("albedo_tex", now[1])
		m.set_shader_parameter("has_tex", now[1] != null)
	if all or now[2] != old[2] or now[3] != old[3]:
		m.set_shader_parameter("emission_color", now[3] if now[2] else Color(0, 0, 0))
	if all or now[2] != old[2] or now[4] != old[4]:
		m.set_shader_parameter("emission_energy", now[4] if now[2] else 0.0)
	if all or now[5] != old[5]:
		m.set_shader_parameter("emission_tex", now[5])
		m.set_shader_parameter("has_emission_tex", now[5] != null)
	if all or now[6] != old[6]:
		m.set_shader_parameter("uv_scale", now[6])
	if all or now[7] != old[7]:
		m.set_shader_parameter("uv_offset", now[7])


## One shader per combination of render modes and features.
func _shader(v: Dictionary) -> Shader:
	_ensure_globals()
	var key := str(v)
	if _shaders.has(key):
		return _shaders[key]
	var modes: Array[String] = ["specular_disabled", "cull_" + str(v["cull"])]
	if not v["lit"]:
		modes.append("unshaded")
	if int(v["alpha"]) != 2:
		modes.append("depth_draw_opaque")
	if v["no_depth"]:
		modes.append("depth_test_disabled")
	var defs := ""
	defs += "#define LIT\n" if v["lit"] else ""
	defs += "#define ALPHA_MODE %d\n" % int(v["alpha"])
	defs += "#define BILLBOARD %d\n" % int(v["billboard"])
	defs += "#define TRIPLANAR\n" if v["triplanar"] else ""
	defs += "#define EMISSION_MODE %d\n" % int(v["emission"])
	defs += "#define SPRITE_LIGHT\n" if v["sprite_light"] else ""
	defs += "#define VCOLOR\n" if v["vcolor"] else ""
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode " + ", ".join(modes) + ";\n" + defs + BODY
	_shaders[key] = sh
	return sh


const BODY := """
global uniform float season_snow;
// Under cover from the sky: the bus's seats and floor (retro_materials _bare).
uniform bool bare = false;
// (From a smaller picture far off where it has one: pickets and boughs glittered at a distance.)
uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform float alpha_scissor = 0.5;
uniform vec4 emission_color : source_color = vec4(0.0);
uniform float emission_energy = 0.0;
uniform sampler2D emission_tex : source_color, filter_nearest, repeat_enable;
uniform bool has_emission_tex = false;
// Pulled towards the eye along its own ray (a face or a sign on a wall, a thin board on a
// box: their own material, retro_materials _pull_of): on the screen exactly where it was,
// in depth a little in front of what it lies on (a centimetre between them was not enough:
// they fought). (A plain uniform: an instance uniform took a slot for every instance drawn with
// this shader, ran out of them and crashed the game on quitting.)
uniform float depth_pull = 0.0;
// A room's own thing: pulled only for the room's eye. From the camp (a room built in the
// camp's world) a share of its distance took it out through the wall in front of it. The
// camp's eye alone sees the building's glass (bit 19) and not what lies over a room's windows
// from inside (bit 17, player_controller): a room in a world of its own sees both.
uniform bool room_thing = false;
uniform float affine = 0.8;
// The light as the hands have it (materials/hand_ps1.gdshader): each lamp's, the torch's
// and the sun's light in steps, the steps dithered with a 4x4 Bayer matrix on the game's
// own low-res screen pixels, as the PlayStation dithered (on a far texture's texels the
// pattern turned to moire).
// Ten steps and half the dither (playtest 19. 10.: "the torch's light is far too harshly
// dithered"): the bands still show, the checker between them is a fringe, not a sheet.
uniform float light_steps = 10.0;
uniform float light_dither = 0.5;
// Halfway between the stepped light and the smooth one (playtest 20. 10.: "too strong").
uniform float light_step_mix = 0.5;
// Build's visibility: things darken with distance in shade steps (its palette's shade
// tables), dithered between them; deeper at night (set every frame, see _visibility()).
global uniform float build_vis_dist;
global uniform float build_vis_dark;

varying vec2 v_uv;
varying vec2 v_texel;
varying vec2 v_uv_w;
varying float v_w;

float snow_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float snow_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(snow_hash(i), snow_hash(i + vec2(1.0, 0.0)), f.x), mix(snow_hash(i + vec2(0.0, 1.0)), snow_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
#if BILLBOARD == 1
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
#elif BILLBOARD == 2
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
#endif
	vec2 uv;
#ifdef TRIPLANAR
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * uv_scale + uv_offset;
	vec3 wn = abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
	wp *= vec3(1.0, -1.0, 1.0);
	if (wn.x >= wn.y && wn.x >= wn.z) {
		uv = wp.zy * vec2(-1.0, 1.0);
	} else if (wn.y >= wn.z) {
		uv = wp.xz * vec2(1.0, -1.0);
	} else {
		uv = wp.xy;
	}
#else
	uv = UV * uv_scale.xy + uv_offset.xy;
#endif
	vec4 vpos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// The sun's shadow pass (an orthographic view): no pull there.
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	if (!ortho && !(room_thing && (CAMERA_VISIBLE_LAYERS & 655360u) == 524288u)) {
		vpos.xyz *= 1.0 - depth_pull;
	}
	vec4 clip = PROJECTION_MATRIX * vpos;
	POSITION = clip;
	v_uv = uv;
	v_uv_w = uv * clip.w;
	v_w = clip.w;
}

void fragment() {
	// The lake's mirror (camp_lake.gd) looks from under the water: nothing below the water
	// is drawn for it (the ground's underside was a ceiling over everything it saw).
	if (CAMERA_POSITION_WORLD.y < -0.4 && (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y < 0.1) {
		discard;
	}
	// Affine: interpolated across the screen, not in depth (the stretch and the swim).
	// Not right in your face: a wall a step away would swirl into arcs (the PS1 cut its
	// big polygons up for that); the swim is for what is a few metres off.
	float near_fade = smoothstep(0.6, 3.5, v_w);
	vec2 uv = mix(v_uv, v_uv_w / max(v_w, 0.0001), affine * near_fade);
	vec4 c = albedo_color;
	if (has_tex) {
		c *= texture(albedo_tex, uv);
	}
#ifdef VCOLOR
	c *= COLOR;
#endif
#if defined(LIT) && BILLBOARD == 0
	// The snow lies on whatever faces up, in drifts that join as it goes on lying (only the
	// trees and the grass took it: every roof, fence and bench stood bare and dark in a white
	// meadow, and the meadow itself went white in one frame at eight in the morning).
	if (season_snow > 0.005 && !room_thing && !bare && c.a > 0.5) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		if (up > 0.3) {
			vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
			float n = snow_noise(wp.xz * 0.35 + wp.y) * 0.6 + snow_noise(wp.xz * 1.7) * 0.32 + snow_hash(floor(wp.xz * 9.0)) * 0.08;
			float cov = clamp(season_snow * 1.7, 0.0, 1.0);
			if (cov >= 0.99 || n < smoothstep(0.0, 1.0, cov) * 0.62 + 0.2) {
				c.rgb = mix(c.rgb, vec3(0.88, 0.9, 0.95), smoothstep(0.3, 0.6, up) * 0.94);
			}
		}
	}
#endif
	v_texel = floor(FRAGCOORD.xy);
	// (Not a room seen from the camp: what is lit in there does not go with the night's
	// distance, the lit lodgings went out as you walked away.)
	if (build_vis_dark > 0.0 && !(room_thing && (CAMERA_VISIBLE_LAYERS & 655360u) == 524288u)) {
		const float BV[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		vec2 bm = mod(v_texel, 4.0);
		float bd = (BV[int(bm.x) + int(bm.y) * 4] + 0.5) / 16.0 - 0.5;
		float far = clamp(v_w / max(build_vis_dist, 1.0), 0.0, 1.0) * build_vis_dark;
		far = max(floor(far * 8.0 + 0.5 + bd * 0.6), 0.0) / 8.0;
		c.rgb *= 1.0 - far;
	}
	ALBEDO = c.rgb;
#if ALPHA_MODE == 1
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
#elif ALPHA_MODE == 2
	ALPHA = c.a;
#endif
#if EMISSION_MODE == 1
	vec3 e = emission_color.rgb;
	if (has_emission_tex) {
		e += texture(emission_tex, uv).rgb;
	}
	EMISSION = e * emission_energy;
#elif EMISSION_MODE == 2
	vec3 e = emission_color.rgb;
	if (has_emission_tex) {
		e *= texture(emission_tex, uv).rgb;
	}
	EMISSION = e * emission_energy;
#endif
}

#ifdef LIT
void light() {
#ifdef SPRITE_LIGHT
	float ndl = 0.8;
#else
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
#endif
	float lit = ndl * ATTENUATION;
	if (light_steps > 0.0) {
		const float B[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		vec2 m = mod(v_texel, 4.0);
		float d = (B[int(m.x) + int(m.y) * 4] + 0.5) / 16.0 - 0.5;
		float stepped = max(floor(lit * light_steps + 0.5 + d * light_dither), 0.0) / light_steps;
		lit = mix(lit, stepped, light_step_mix);
	}
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
}
#endif
"""
