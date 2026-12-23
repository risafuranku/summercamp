extends RefCounted

## The hover highlight for things in a room you can use (doors, the phone, the bed...):
## one shared overlay material (materials/hover_glint.gdshader) laid over the hovered
## object's meshes and taken off again. The glints come from a Grok texture
## (assets/textury/ui/hover_glint.png); without it the object only warms up. A sprite (a
## cut-out picture, maybe turned to you) gets a copy that keeps its shape and its turn.
##
##   var glint = HOVER_GLINT.new()
##   glint.show_on(meshes)    # every frame or on change; [] clears it

const SHADER := preload("res://materials/hover_glint.gdshader")
const GLINT_TEX := "res://assets/textury/ui/hover_glint.png"

static var _mat: ShaderMaterial
static var _soft_mat: ShaderMaterial
## The sprites' copies, by picture and turn.
static var _sprite_mats: Dictionary = {}

var _meshes: Array = []
## The next step of the work breathing on its thing (station3d.show_hint): warmer, hardly
## sparkling.
var soft := false


func _init(softly := false) -> void:
	soft = softly


## Let the renderer prepare the shared highlight while the office loads.
## A curtain under the cursor used to stall the first step into a caravan.
static func prewarm(world: Node3D) -> void:
	if world == null or DisplayServer.get_name() == "headless":
		return
	var sample := MeshInstance3D.new()
	sample.set_meta("retro_skip", true)
	sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sample.mesh = BoxMesh.new()
	sample.material_override = material()
	sample.position.y = -1000.0
	world.add_child(sample)
	RenderingServer.frame_post_draw.connect(sample.queue_free, CONNECT_ONE_SHOT)


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		if ResourceLoader.exists(GLINT_TEX):
			_mat.set_shader_parameter("glint", load(GLINT_TEX))
			_mat.set_shader_parameter("has_glint", true)
	return _mat


static func soft_material() -> ShaderMaterial:
	if _soft_mat == null:
		_soft_mat = material().duplicate() as ShaderMaterial
		_soft_mat.set_shader_parameter("tint", Color(1.0, 0.72, 0.3, 1.0))
		_soft_mat.set_shader_parameter("wash", 0.26)
		_soft_mat.set_shader_parameter("sparkle", 0.3)
	return _soft_mat


## Puts the glint on these meshes (MeshInstance3D or nodes holding them) and takes it
## off whatever had it before.
func show_on(nodes: Array) -> void:
	var meshes: Array = []
	for n in nodes:
		_collect(n, meshes)
	if meshes == _meshes:
		return
	for m in _meshes:
		if is_instance_valid(m) and ((m as MeshInstance3D).material_overlay == (_soft_mat if soft else _mat) or _sprite_mats.values().has((m as MeshInstance3D).material_overlay)):
			(m as MeshInstance3D).material_overlay = null
	_meshes = meshes
	var mat := soft_material() if soft else material()
	for m in _meshes:
		(m as MeshInstance3D).material_overlay = _for_mesh(m as MeshInstance3D, mat)


## The overlay for this mesh: the shared one, or for a sprite its own copy.
static func _for_mesh(mi: MeshInstance3D, shared: ShaderMaterial) -> ShaderMaterial:
	var base := mi.material_override as BaseMaterial3D
	if base == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		base = mi.mesh.surface_get_material(0) as BaseMaterial3D
	if base == null or base.albedo_texture == null:
		return shared
	var cut := base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var bb := 0
	match base.billboard_mode:
		BaseMaterial3D.BILLBOARD_ENABLED:
			bb = 1
		BaseMaterial3D.BILLBOARD_FIXED_Y:
			bb = 2
	if not cut and bb == 0:
		return shared
	var key := "%d|%d|%d" % [base.albedo_texture.get_instance_id(), bb, shared.get_instance_id()]
	if not _sprite_mats.has(key):
		var m := shared.duplicate() as ShaderMaterial
		m.set_shader_parameter("sprite_tex", base.albedo_texture)
		m.set_shader_parameter("use_sprite", cut)
		m.set_shader_parameter("sprite_billboard", bb)
		_sprite_mats[key] = m
	return _sprite_mats[key]


func clear() -> void:
	show_on([])


static func _collect(n, out: Array) -> void:
	if n == null or not is_instance_valid(n):
		return
	if n is MeshInstance3D and not (n as Node).has_meta("shade"):
		out.append(n)
	for c in (n as Node).get_children():
		_collect(c, out)
