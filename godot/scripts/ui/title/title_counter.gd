extends Node3D

## Things the guest book points to. Only here while the title has the room.
## No physics bodies or extra input path in the playable office.
const GLINT = preload("res://scripts/ui/hover_glint.gd")
const LOOKS = preload("res://scripts/coop/warden_looks.gd")
const PROFILES = preload("res://scripts/profiles.gd")
const DESK = preload("res://scripts/ui/title/title_desk.gd")
const RACK := "res://assets/textury/desk/key_rack.png"
const KEY := "res://assets/textury/desk/key_fob.png"

var _parts: Dictionary[String, Node3D] = {}
var _boxes: Dictionary[String, AABB] = {}
var _highlight := GLINT.new()
var _lit := ""
var _bezel: ShaderMaterial
var _phone_home: Transform3D
var _face: Sprite3D
var _keys: Array[Sprite3D] = []


func arrange(room: Node3D) -> void:
	name = "TitleCounter"
	room.add_child(self)
	var pc := room.get_node_or_null("PCCorner/CRTMonitor/Face_monitor_front") as MeshInstance3D
	if pc != null:
		_register("options", pc, pc.get_aabb().grow(0.005))
		# Stay behind the bowed glass. The usual depth bias cut into the logo.
		_bezel = GLINT.material().duplicate()
		_bezel.set_shader_parameter("depth_pull", 0.00025)
	var printer := room.get_node_or_null("PCCorner/OfficePrinter/OfficePrinter") as MeshInstance3D
	if printer != null:
		_register("new", printer, printer.get_aabb().grow(0.008))
	var phone := room.get_node_or_null("OfficePhone") as Node3D
	if phone != null:
		_phone_home = phone.transform
		phone.position = Vector3(-1.0, 0.826, 0.552)
		phone.rotation_degrees.y = 199.0
		_register("coop", phone, AABB(Vector3(-0.13, 0.0, -0.115), Vector3(0.29, 0.116, 0.23)))
	var rack := _picture("CampKeys", RACK, 0.005, Vector3(-2.057, 1.73, -2.467), 0.84)
	_register("load", rack, rack.get_aabb().grow(0.005))
	# The top eight hooks, in the same order as the first page of camps.
	for i in 8:
		var key := _detail(rack, Vector2(-71 + 21 * i, 29), 0.005)
		key.texture = load(KEY)
		_keys.append(key)
	var card := _picture("WardenID", DESK.ID_CARD, 0.0021, Vector3(-0.729, 0.897, 0.329), 0.88)
	card.rotation_degrees = Vector3(-16.0, 19.0, -3.0)
	_register("warden", card, card.get_aabb().grow(0.005))
	_face = _detail(card, Vector2(-26, 0), 0.0021)
	_face.region_enabled = true
	# A little bounce off the lit desk, local to the telephone and printer.
	var fill := OmniLight3D.new()
	fill.name = "DeskBounce"
	fill.position = Vector3(-1.12, 1.31, 0.82)
	fill.light_color = Color(1.0, 0.89, 0.72)
	fill.light_energy = 0.265
	fill.omni_range = 1.05
	fill.shadow_enabled = false
	add_child(fill)


func _register(id: String, part: Node3D, box: AABB) -> void:
	_parts[id] = part
	_boxes[id] = box


## The same paperwork as in the close-ups, at the room's pixel density and in lamplight.
func _picture(label: String, path: String, metres: float, at: Vector3, brightness: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.set_meta("retro_skip", true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(path)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.89, 0.72) * brightness
	var quad := QuadMesh.new()
	quad.size = mat.albedo_texture.get_size() * metres
	mesh.mesh = quad
	mesh.material_override = mat
	mesh.position = at
	add_child(mesh)
	return mesh


func _detail(parent: MeshInstance3D, px: Vector2, metres: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.pixel_size = metres
	s.position = Vector3(px.x * metres, px.y * metres, 0.002)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.modulate = Color(0.88, 0.78, 0.65)
	parent.add_child(s)
	return s


func refresh(camps: int) -> void:
	for i in _keys.size():
		_keys[i].visible = i < camps
	_face.visible = PROFILES.has_profile()
	if _face.visible:
		var look := PROFILES.profile_look()
		var t := LOOKS.texture(maxi(0, int(look.m)), int(look.c), "stand")
		_face.texture = t
		if t != null:
			_face.region_rect = Rect2(t.get_width() / 2 - DESK.FACE.x / 2, 0, DESK.FACE.x, DESK.FACE.y)


func restore() -> void:
	light("")
	if is_instance_valid(_parts.get("coop")):
		_parts["coop"].transform = _phone_home
	get_parent().remove_child(self)
	queue_free()


func light(id: String) -> void:
	if _lit == id:
		return
	if _lit == "options" and _bezel != null:
		(_parts["options"] as MeshInstance3D).material_overlay = null
	_lit = id
	if id == "options" and _bezel != null:
		_highlight.clear()
		(_parts["options"] as MeshInstance3D).material_overlay = _bezel
	else:
		_highlight.show_on([_parts[id]] if _parts.has(id) else [])


## Room space, including the two views out of the office and the developer's keyboard.
func spot(id: String) -> Vector3:
	if _parts.has(id):
		return to_local(_parts[id].to_global(_boxes[id].get_center()))
	match id:
		"continue": return Vector3(-0.4, 1.62, -2.5)
		"quit": return Vector3(1.725, 1.15, -2.5)
		"dev": return Vector3(-1.68, 0.85, 0.68)
	return Vector3.ZERO


## The camera lives in a low-resolution SubViewport. Pick in its own pixels, using
## the actual transforms (including the room's), only on pointer movement or press.
func pick(cam: Camera3D, uv: Vector2) -> String:
	var pixel := uv * cam.get_viewport().get_visible_rect().size
	var start := cam.project_ray_origin(pixel)
	var end := start + 8.0 * cam.project_ray_normal(pixel)
	var closest := INF
	var id := ""
	for key in _parts:
		var part := _parts[key]
		var hit = _boxes[key].intersects_segment(part.to_local(start), part.to_local(end))
		if hit != null:
			var dist := start.distance_squared_to(part.to_global(hit))
			if dist < closest:
				closest = dist
				id = key
	return id
