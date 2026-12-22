extends MeshInstance3D

## Where a mop, a rag or a wet brush went (interior_tasks.gd): the floor dark and shining along
## its path, left behind when the job is done, drying up in patches after a while.

const PX := 72
## The patch over the picture of the mess: this much bigger each way.
const GROW := 1.55
## Half the tool's path and half its width, shares of the patch.
const REACH := 0.17
const WIDE := 0.13
const COLOR := Color(0.03, 0.035, 0.045, 0.4)
const HOLD_SEC := 6.0
const DRY_STEPS := 6
const DRY_STEP_SEC := 1.1

var _img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
var _tex: ImageTexture
var _noise := PackedFloat32Array()
var _flat := true
var _drying: Tween


## Over the picture `size` metres big lying at `xf` (mess_wear.frame), under it by a hair.
func setup(xf: Transform3D, size: Vector2, flat: bool) -> void:
	name = "WetPatch"
	top_level = true
	_flat = flat
	var q := QuadMesh.new()
	q.size = Vector2.ONE * maxf(size.x, size.y) * GROW
	if flat:
		q.orientation = PlaneMesh.FACE_Y
	mesh = q
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tex = ImageTexture.create_from_image(_img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.12
	m.metallic_specular = 0.7
	m.render_priority = -1
	material_override = m
	var n := (xf.basis.y if flat else xf.basis.z).normalized()
	global_transform = xf.translated(n * -0.0015)
	var rng := RandomNumberGenerator.new()
	rng.seed = 98
	for i in PX * PX:
		_noise.append(rng.randf())


## The tool at `at` going `way` (the world's).
func wipe(at: Vector3, way: Vector3) -> void:
	var side := (mesh as QuadMesh).size.x
	var inv := global_transform.affine_inverse()
	var l := inv * at
	var d3 := inv.basis * way
	var c := (Vector2(l.x, l.z if _flat else -l.y) / side + Vector2(0.5, 0.5)) * float(PX)
	var d := Vector2(d3.x, d3.z if _flat else -d3.y)
	d = d.normalized() if d.length() > 0.001 else Vector2.RIGHT
	var reach := REACH * float(PX)
	var wide := WIDE * float(PX)
	var r := int(ceilf(reach + wide)) + 1
	for y in range(maxi(1, int(c.y) - r), mini(PX - 1, int(c.y) + r)):
		for x in range(maxi(1, int(c.x) - r), mini(PX - 1, int(c.x) + r)):
			var p := Vector2(x, y) - c
			var along := maxf(0.0, absf(p.dot(d)) - reach)
			var across := absf(p.x * d.y - p.y * d.x)
			if sqrt(along * along + across * across) < wide * (0.72 + 0.4 * _noise[y * PX + x]):
				_img.set_pixel(x, y, COLOR)
	_tex.update(_img)
	_dry()


## Dry in patches some time after the last wipe, then gone.
func _dry() -> void:
	if _drying != null:
		_drying.kill()
	_drying = create_tween()
	_drying.tween_interval(HOLD_SEC)
	for k in DRY_STEPS:
		_drying.tween_callback(func():
			var over := float(k + 1) / float(DRY_STEPS)
			for i in PX * PX:
				# In patches, not a pixel here and there: the noise of a 4 x 4 of them, mostly.
				var patch := _noise[(i / PX / 4) * PX + (i % PX) / 4] * 0.75 + _noise[i] * 0.25
				if patch <= over:
					_img.set_pixel(i % PX, i / PX, Color(0, 0, 0, 0))
			_tex.update(_img))
		_drying.tween_interval(DRY_STEP_SEC)
	_drying.tween_callback(queue_free)
