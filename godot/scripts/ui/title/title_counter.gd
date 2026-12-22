extends Node3D

## Things the guest book points to. Only here while the title has the room.
## No physics bodies or extra input path in the playable office. The one pointed at does
## what such a thing does when it is touched (the keys on the board swing, the printer feeds
## out a sheet, the handset comes up off its cradle, the ID card tips up to you, the monitor's
## picture jumps) and stays so while it is pointed at; it is lit a little, and where it is
## clicked it is where it lies at rest, so what moves never slips from under the pointer.
const GLINT = preload("res://scripts/ui/hover_glint.gd")
const LOOKS = preload("res://scripts/coop/warden_looks.gd")
const PROFILES = preload("res://scripts/profiles.gd")
const DESK = preload("res://scripts/ui/title/title_desk.gd")
const SPRINGS = preload("res://scripts/ui/title/springs.gd")
const RACK := "res://assets/textury/desk/key_rack.png"
const KEY := "res://assets/textury/desk/key_fob.png"
const FEED := "res://assets/textury/title/feed.png"
## A key's ring in its picture (20 px): what it swings by.
const KEY_RING := Vector2(7, 2)
## The lamplight on the pictures laid in the room, and as much brighter when pointed at.
const LAMPLIGHT := Color(1.0, 0.89, 0.72)
const LIT := 0.3
## The printer's sheet: its size and how far it comes out (m).
const SLIP := Vector2(0.17, 0.12)

var _parts: Dictionary[String, Node3D] = {}
var _boxes: Dictionary[String, AABB] = {}
## Where each part lies at rest, in this node's space (pick, spot).
var _rest: Dictionary[String, Transform3D] = {}
var _highlight := GLINT.new()
var _lit := ""
var _bezel: ShaderMaterial
var _phone_home: Transform3D
var _handset: Node3D
var _handset_home: Transform3D
var _face: Sprite3D
var _card: MeshInstance3D
var _slip: MeshInstance3D
var _keys: Array[Sprite3D] = []
## The pictures laid in the room and how bright each is: [material or sprite, its colour, id].
var _papers: Array = []
var _springs := SPRINGS.new()
## How far out the printer's sheet is, 0..1.
var _fed := 0.0
var _crt: Control


func arrange(room: Node3D, crt: Control = null) -> void:
	name = "TitleCounter"
	room.add_child(self)
	_crt = crt
	var pc := room.get_node_or_null("PCCorner/CRTMonitor/Face_monitor_front") as MeshInstance3D
	if pc != null:
		_register("options", pc, pc.get_aabb().grow(0.005))
		# Stay behind the bowed glass. The usual depth bias cut into the logo.
		_bezel = GLINT.material().duplicate()
		_bezel.set_shader_parameter("depth_pull", 0.00025)
		_bezel.set_shader_parameter("wash", 0.1)
		_bezel.set_shader_parameter("sparkle", 0.45)
	var printer := room.get_node_or_null("PCCorner/OfficePrinter/OfficePrinter") as MeshInstance3D
	if printer != null:
		_register("new", printer, printer.get_aabb().grow(0.008))
		_slip = _paper_slip(printer)
	var phone := room.get_node_or_null("OfficePhone") as Node3D
	if phone != null:
		_phone_home = phone.transform
		phone.position = Vector3(-1.0, 0.826, 0.552)
		phone.rotation_degrees.y = 199.0
		_register("coop", phone, AABB(Vector3(-0.13, 0.0, -0.115), Vector3(0.29, 0.116, 0.23)))
		_handset = phone.get_node_or_null("Handset") as Node3D
		if _handset != null:
			_handset_home = _handset.transform
	var rack := _picture("CampKeys", RACK, 0.005, Vector3(-2.057, 1.73, -2.467), 0.84)
	_register("load", rack, rack.get_aabb().grow(0.005))
	_papers.append([rack.material_override, LAMPLIGHT * 0.84, "load"])
	# The top eight hooks, in the same order as the first page of camps.
	for i in 8:
		var key := _detail(rack, Vector2(-71 + 21 * i, 29), 0.005)
		key.texture = load(KEY)
		# Hung by its ring: the picture's own middle back where it was.
		key.offset = Vector2(10.0 - KEY_RING.x, KEY_RING.y - 10.0)
		key.position += Vector3(KEY_RING.x - 10.0, 10.0 - KEY_RING.y, 0.0) * 0.005
		_keys.append(key)
		_papers.append([key, key.modulate, "load"])
	_card = _picture("WardenID", DESK.ID_CARD, 0.0021, Vector3(-0.752, 0.897, 0.329), 0.88)
	_card.rotation_degrees = Vector3(-16.0, 19.0, -3.0)
	_register("warden", _card, _card.get_aabb().grow(0.005))
	_papers.append([_card.material_override, LAMPLIGHT * 0.88, "warden"])
	_face = _detail(_card, Vector2(-26, 0), 0.0021)
	_face.region_enabled = true
	_papers.append([_face, _face.modulate, "warden"])
	# A little bounce off the lit desk, local to the telephone and printer.
	var fill := OmniLight3D.new()
	fill.name = "DeskBounce"
	fill.position = Vector3(-1.12, 1.31, 0.82)
	fill.light_color = Color(1.0, 0.89, 0.72)
	fill.light_energy = 0.265
	fill.omni_range = 1.05
	fill.shadow_enabled = false
	add_child(fill)
	_pose()


func _register(id: String, part: Node3D, box: AABB) -> void:
	_parts[id] = part
	_boxes[id] = box
	_rest[id] = global_transform.affine_inverse() * part.global_transform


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
	mat.albedo_color = LAMPLIGHT * brightness
	var quad := QuadMesh.new()
	quad.size = mat.albedo_texture.get_size() * metres
	mesh.mesh = quad
	mesh.material_override = mat
	mesh.position = at
	add_child(mesh)
	return mesh


## The sheet the printer feeds out: the striped paper, standing up out of its slot behind the
## printer's own picture, the part of it still inside not there.
func _paper_slip(printer: MeshInstance3D) -> MeshInstance3D:
	var mesh := _picture("PrinterSheet", FEED, 0.001, Vector3.ZERO, 0.74)
	var quad := mesh.mesh as QuadMesh
	quad.size = SLIP
	quad.center_offset = Vector3(0.0, SLIP.y * 0.5, 0.0)
	var mat := mesh.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mesh.transform = global_transform.affine_inverse() * printer.global_transform
	var top := printer.get_aabb().end.y
	mesh.translate_object_local(Vector3(0.0, top - 0.055, -0.004))
	_papers.append([mat, LAMPLIGHT * 0.74, "new"])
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
	if is_instance_valid(_handset):
		_handset.transform = _handset_home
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
		# (The pictures laid in the room are only lit more: the glints ate their drawing.)
		_highlight.show_on([_parts[id]] if id == "new" or id == "coop" else [])
	match id:
		"load":
			for i in _keys.size():
				_springs.kick("key:%d" % i, _springs.value("key:%d" % i), (4.2 if i % 2 == 0 else -3.4) + 0.4 * float(i % 3), 9.0, 0.1)
		"options":
			if is_instance_valid(_crt):
				_crt.jolt()


## What moves, a frame of it (title_stage.gd): nothing to do once all is at rest.
func update(delta: float) -> void:
	for what in ["load", "warden", "new", "coop", "options"]:
		_springs.to("lit:" + what, 1.0 if _lit == what else 0.0, 16.0, 1.0)
	_springs.to("card", 1.0 if _lit == "warden" else 0.0, 15.0, 0.62)
	_springs.to("handset", 1.0 if _lit == "coop" else 0.0, 17.0, 0.5)
	# The sheet at the platen's own pace, not a spring's.
	var to := 1.0 if _lit == "new" else 0.0
	var feeding := _fed != to
	_fed = move_toward(_fed, to, delta * (3.2 if to > _fed else 7.0))
	if _springs.step(delta) or feeding:
		_pose()


func _pose() -> void:
	for i in _keys.size():
		_keys[i].rotation.z = _springs.value("key:%d" % i)
	var up := _springs.value("card")
	if _card != null:
		_card.position = Vector3(-0.752, 0.897, 0.329) + Vector3(0.012, 0.016, 0.045) * up
		_card.rotation_degrees = Vector3(-16.0 + 13.0 * up, 19.0 - 7.0 * up, -3.0 + 3.0 * up)
	if is_instance_valid(_handset):
		var off := _springs.value("handset")
		_handset.transform = _handset_home.translated_local(Vector3(0.0, 0.034 * off, 0.0)) * Transform3D(Basis(Vector3.RIGHT, 0.2 * off), Vector3.ZERO)
	if _slip != null:
		# A line of print at a time.
		var out := floorf(_fed * 9.0) / 9.0
		_slip.visible = out > 0.0
		_slip.scale.y = maxf(0.01, 0.34 + 0.66 * out)
		(_slip.material_override as StandardMaterial3D).uv1_scale.y = _slip.scale.y
	for p in _papers:
		var col: Color = p[1] * (1.0 + LIT * _springs.value("lit:" + str(p[2])))
		col.a = 1.0
		if p[0] is StandardMaterial3D:
			(p[0] as StandardMaterial3D).albedo_color = col
		else:
			(p[0] as Sprite3D).modulate = col


## Room space, including the two views out of the office and the developer's keyboard.
func spot(id: String) -> Vector3:
	if _parts.has(id):
		return _rest[id] * _boxes[id].get_center()
	match id:
		"continue": return Vector3(-0.4, 1.62, -2.5)
		"quit": return Vector3(1.725, 1.15, -2.5)
		"dev": return Vector3(-1.68, 0.85, 0.68)
	return Vector3.ZERO


## The camera lives in a low-resolution SubViewport. Pick in its own pixels, using
## the actual transforms (including the room's), only on pointer movement or press.
func pick(cam: Camera3D, uv: Vector2) -> String:
	var pixel := uv * cam.get_viewport().get_visible_rect().size
	var start := to_local(cam.project_ray_origin(pixel))
	var end := to_local(cam.project_ray_origin(pixel) + 8.0 * cam.project_ray_normal(pixel))
	var closest := INF
	var id := ""
	for key in _parts:
		var back := _rest[key].affine_inverse()
		var hit = _boxes[key].intersects_segment(back * start, back * end)
		if hit != null:
			var dist := start.distance_squared_to(_rest[key] * (hit as Vector3))
			if dist < closest:
				closest = dist
				id = key
	return id
