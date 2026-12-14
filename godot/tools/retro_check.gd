extends Node

## Headless check for the PS1 look's stand-ins (scripts/retro_materials.gd, rewritten 2. 12.
## 2026 to look at a share a frame): a mesh's material converted; its colour changed reaches
## the stand-in within a round of the materials, and once it has changed, its glow within a few
## frames; another material on the node gets its own stand-in; a sprite's new picture at once
## (texture_changed), still its own after a move and not its copy's; a gone material forgotten;
## a multimesh's material swapped.
##
##   godot --headless --path godot res://tools/retro_check.tscn

const RETRO := preload("res://scripts/retro_materials.gd")

var _failures: Array[String] = []
var rm


func _ready() -> void:
	await get_tree().process_frame
	rm = RETRO.new()
	rm.name = "RetroMaterials"
	get_tree().root.add_child(rm)
	var world := Node3D.new()
	add_child(world)
	# A few hundred others, so the rounds are rounds.
	var others: Array = []
	for i in 400:
		var o := MeshInstance3D.new()
		o.mesh = BoxMesh.new()
		var om := StandardMaterial3D.new()
		om.albedo_color = Color(0.2, 0.2, float(i) / 400.0)
		o.material_override = om
		world.add_child(o)
		others.append(o)

	# A mesh: converted.
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(1, 0, 0)
	mi.material_override = red
	world.add_child(mi)
	await _frames(3)
	var conv := _conv_of(red)
	_expect(conv != null and conv.get_shader_parameter("albedo_color") == Color(1, 0, 0), "a mesh's material converted, its colour on the stand-in")

	# Its colour changed: within a round of the materials.
	red.albedo_color = Color(0, 0, 1)
	var n := await _until(func(): return conv.get_shader_parameter("albedo_color") == Color(0, 0, 1), 200)
	_expect(n >= 0, "the changed colour on the stand-in (%d frames, a round is %d)" % [n, ceili(float(rm._s_ref.size()) / RETRO.STDS_PER_FRAME)])
	_expect(rm._volatile.has(red.get_instance_id()), "a material that has changed is watched closely from then on")

	# Again, after the hot seconds are over: a volatile one is quick.
	await _seconds(RETRO.HOT_SECONDS + 0.5)
	red.emission_enabled = true
	red.emission = Color(1, 1, 0)
	red.emission_energy_multiplier = 2.0
	n = await _until(func(): return conv.get_shader_parameter("emission_energy") == 2.0 and conv.get_shader_parameter("emission_color") == Color(1, 1, 0), 60)
	_expect(n >= 0 and n <= ceili(float(rm._v_ref.size()) / RETRO.VOLATILE_PER_FRAME) + 2, "a volatile material's glow on the stand-in within a few frames (%d)" % n)
	_expect(conv.shader != null and conv.shader.code.contains("EMISSION_MODE 1"), "the glow switched on: the stand-in's shader with it")

	# A room variant created while its original is flickering has to keep up.
	var inside: ShaderMaterial = rm._converted(red, RETRO.B_ROOM)
	red.emission_energy_multiplier = 0.75
	await _frames(2)
	_expect(inside.get_shader_parameter("emission_energy") == 0.75 and conv.get_shader_parameter("emission_energy") == 0.75, "a late room variant follows the same flicker")
	_expect(rm._hot.size() == 1, "one watch per original, including late variants")

	# Another material on the node: its own stand-in.
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0, 1, 0)
	mi.material_override = green
	n = await _until(func(): return _conv_of(green) != null, 200)
	_expect(n >= 0 and _conv_of(green).get_shader_parameter("albedo_color") == Color(0, 1, 0), "another material on the node converted (%d frames)" % n)

	# A sprite: its picture told at once, kept after a move, its copy its own.
	var a := PlaceholderTexture2D.new()
	var b := PlaceholderTexture2D.new()
	var c := PlaceholderTexture2D.new()
	var s := Sprite3D.new()
	s.texture = a
	world.add_child(s)
	await _frames(2)
	var had = s.get_meta(RETRO.SPRITE_META) if s.has_meta(RETRO.SPRITE_META) else null
	var sm: ShaderMaterial = had[1] if had is Array else null
	_expect(sm != null and sm.get_shader_parameter("albedo_tex") == a, "a sprite's stand-in with its picture")
	s.texture = b
	_expect(sm != null and sm.get_shader_parameter("albedo_tex") == b, "a sprite's new picture at once")
	var other := Node3D.new()
	world.add_child(other)
	s.reparent(other)
	await _frames(2)
	var had2 = s.get_meta(RETRO.SPRITE_META) if s.has_meta(RETRO.SPRITE_META) else null
	_expect(had2 is Array and had2[1] == sm, "a moved sprite keeps its stand-in")
	s.texture = a
	_expect(sm.get_shader_parameter("albedo_tex") == a, "a moved sprite still told of its picture")
	var dup := s.duplicate() as Sprite3D
	world.add_child(dup)
	await _frames(2)
	dup.texture = c
	var had3 = dup.get_meta(RETRO.SPRITE_META) if dup.has_meta(RETRO.SPRITE_META) else null
	_expect(had3 is Array and had3[1] != sm and (had3[1] as ShaderMaterial).get_shader_parameter("albedo_tex") == c and sm.get_shader_parameter("albedo_tex") == a, "a sprite's copy has a stand-in of its own")

	# A multimesh's material swapped.
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = 2
	mmi.multimesh = mm
	var corn := StandardMaterial3D.new()
	mmi.material_override = corn
	world.add_child(mmi)
	await _frames(3)
	var dry := StandardMaterial3D.new()
	dry.albedo_color = Color(0.6, 0.5, 0.2)
	mmi.material_override = dry
	var dry_id := dry.get_instance_id()
	n = await _until(func(): return rm._by_std.has(dry_id), 30)
	_expect(n >= 0 and n <= RETRO.MULTIS_EVERY + 1, "a multimesh's new material converted (%d frames)" % n)

	# Retire every variant, including a hot original and a volatile one.
	var gone_id := green.get_instance_id()
	var hot_id := red.get_instance_id()
	rm._converted(green, RETRO.B_ROOM)
	mi.queue_free()
	green = null
	corn = null
	red = null
	await _frames(20)
	_expect(not rm._by_std.has(gone_id) and not rm._s_id.has(gone_id), "a gone material forgotten")
	_expect(not rm._volatile.has(hot_id) and rm._v_ref.is_empty() and rm._hot.is_empty(), "a volatile material forgotten")
	_expect(rm._s_ref.size() == rm._s_convs.size() and rm._s_ref.size() == rm._s_id.size(), "the lists side by side")
	_expect(rm._conv.size() == others.size() + 1, "only the live variants remain")
	# Let the last visit shrink each list to zero and then start a new round.
	world.queue_free()
	dry = null
	await _frames(24)
	_expect(rm._s_ref.is_empty() and rm._multis.is_empty() and rm._conv.is_empty(), "empty after removing the world")
	var fresh := StandardMaterial3D.new()
	var next := MeshInstance3D.new()
	next.mesh = BoxMesh.new()
	next.material_override = fresh
	add_child(next)
	await _frames(3)
	_expect(_conv_of(fresh) != null, "a new world after the last removal")

	# Joining a camp replaces the preview. It can change a detached mesh's
	# material before adding it to the new world.
	remove_child(next)
	var replacement := StandardMaterial3D.new()
	next.material_override = replacement
	await _frames(3)
	_expect(_conv_of(replacement) == null and rm._n_obj.is_empty(), "detached mesh retired without reading its transform")
	add_child(next)
	await _frames(3)
	_expect(_conv_of(replacement) != null and rm._n_obj.size() == 1, "reattached mesh converted in its new world once")

	if _failures.is_empty():
		print("RETRO CHECK: PASS")
	else:
		print("RETRO CHECK: FAIL")
		for f in _failures:
			print("  - " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)


## The stand-in made for `std` (any size bucket), or null.
func _conv_of(std: StandardMaterial3D) -> ShaderMaterial:
	var convs = rm._by_std.get(std.get_instance_id())
	if convs == null or (convs as Array).is_empty():
		return null
	return convs[0]["mat"]


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _seconds(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await get_tree().process_frame


## Frames till `ok` holds, -1 if not within `most`.
func _until(ok: Callable, most: int) -> int:
	for i in most:
		if ok.call():
			return i
		await get_tree().process_frame
	return -1


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
