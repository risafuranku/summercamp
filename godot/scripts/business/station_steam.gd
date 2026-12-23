extends MeshInstance3D

## The steam over something hot at a business's station (materials/steam_wisp.gdshader), its
## foot where it is put; smoke in the same shape off what is burning (`smoke`). `amount`
## follows `target`; `gust()` thickens it for a moment (a cold cob dropped in the pot).

const SHADER := preload("res://materials/steam_wisp.gdshader")
## The room's pixels to a metre (station3d.gd PX_PER_M).
const PX := 128.0 / 1.4

const WHITE := Color(0.93, 0.95, 0.94)
const BLACK := Color(0.2, 0.19, 0.18)

var target := 1.0
## Dark and thick: it burns.
var smoke := false:
	set(v):
		if v != smoke:
			smoke = v
			_mat.set_shader_parameter("color", BLACK if v else WHITE)
var _amount := 0.0
var _gust := 0.0
var _mat: ShaderMaterial


static func make(parent: Node3D, at: Vector3, size: Vector2, seed_of := 0.0) -> MeshInstance3D:
	var s = load("res://scripts/business/station_steam.gd").new()
	s._setup(size, seed_of)
	parent.add_child(s)
	s.position = at
	return s


func _setup(size: Vector2, seed_of: float) -> void:
	name = "Steam"
	var q := QuadMesh.new()
	q.size = size
	q.center_offset = Vector3(0, size.y * 0.5, 0)
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("cells", (size * PX).round())
	_mat.set_shader_parameter("seed", seed_of)
	_mat.set_shader_parameter("amount", 0.0)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("retro_skip", true)


func gust(much := 0.8) -> void:
	_gust = maxf(_gust, much)


func _process(delta: float) -> void:
	_gust = maxf(0.0, _gust - delta * 0.9)
	var was := _amount
	_amount = move_toward(_amount, target + _gust, delta * (4.0 if _gust > 0.0 else 0.8))
	visible = _amount > 0.02
	if visible and absf(was - _amount) > 0.0001:
		_mat.set_shader_parameter("amount", _amount)
