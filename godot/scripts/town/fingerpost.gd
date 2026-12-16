extends RefCounted

## Enamel fingerboards on the walk from the coach. All lettering is baked
## once on the same small boards used by the bus stops. Czech signs in world.
const FONT := preload("res://assets/fonts/tiny5.fnt")
const GEO = preload("res://scripts/geo/geo_data.gd")


static func put(parent: Node3D, s: float, lane: float, destinations: Array, reverse := false) -> void:
	var road := GEO.at(s, lane)
	var root := Node3D.new()
	root.name = "Fingerpost"
	parent.add_child(root)
	var face: Vector3 = road.dir if reverse else -road.dir
	root.global_transform = Transform3D(Basis(Vector3.UP, atan2(face.x, face.z)), road.p)
	var metal := _paint(Color("77766e"))
	var ivory := _paint(Color("e7dbb2"))
	_piece(root, Vector3(0, 1.33, 0), Vector3(0.085, 2.66, 0.085), metal)
	_piece(root, Vector3(0, 0.11, 0), Vector3(0.23, 0.22, 0.23), metal)
	for i in destinations.size():
		var item: Array = destinations[i]
		var y := 2.43 - i * 0.512
		var center := Vector3(0, y, 0.075)
		_piece(root, center, Vector3(2.40, 0.44, 0.052), ivory)
		_face(root, center, item, i == 0)


## Keep arrow, letters and rim in one plane. At road distances the depth
## buffer cannot consistently separate paint from a thin sheet of metal.
static func _face(root: Node3D, center: Vector3, item: Array, first: bool) -> void:
	var canvas := SubViewport.new()
	canvas.size = Vector2i(64, 12)
	canvas.disable_3d = true
	canvas.gui_disable_input = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(canvas)
	RenderingServer.viewport_set_scenario(canvas.get_viewport_rid(), RID())
	var paper := Control.new()
	canvas.add_child(paper)
	paper.size = Vector2(canvas.size)
	paper.draw.connect(func():
		var ink := Color("fff3cf")
		paper.draw_rect(Rect2(0, 0, 64, 12), ink)
		paper.draw_rect(Rect2(1, 1, 62, 10), Color("243950" if first else "19392f"))
		paper.draw_string(FONT, Vector2(11, 9), str(item[0]), HORIZONTAL_ALIGNMENT_CENTER, 51, 8, ink)
		paper.draw_set_transform(Vector2(7, 6), -float(item[1]) * PI * 0.5)
		paper.draw_rect(Rect2(-1, -3, 2, 7), ink)
		for j in 4:
			paper.draw_rect(Rect2(-j - 1, j - 4, 2 * j + 2, 1), ink))
	var plane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.44, 0.46)
	plane.mesh = quad
	var material := _paint(Color.WHITE)
	material.albedo_texture = canvas.get_texture()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	plane.material_override = material
	plane.position = center + Vector3(0, 0, 0.086)
	plane.visibility_range_end = 105.0
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(plane)


static func _piece(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var block := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	block.mesh = shape
	block.material_override = mat
	block.position = at
	block.visibility_range_end = 105.0
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(block)


static func _paint(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	return mat
