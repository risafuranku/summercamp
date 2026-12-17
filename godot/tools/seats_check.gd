extends Node3D

## Walk a camera around real guests on a real model. A bench faces out,
## a picnic table in, regardless of which corner of the site owns the visit.
## The view may change the picture, never the direction of their feet.
const MODELS := preload("res://scripts/building_models.gd")
const AGENTS := preload("res://scripts/guest_agents.gd")
const TILE := Vector2i(2, 4)
var _bad := 0
var _tests := 0
var _cam: Camera3D
var _agents: AGENTS
var _out := ""


func grid_to_world(_cell: Vector2i) -> Vector3:
	return Vector3.ZERO


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.trim_prefix("--out=")
	_agents = AGENTS.new()
	add_child(_agents)
	_agents.set_process(false)
	_agents._grid_manager = self
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -24, 0)
	add_child(sun)
	for kind in ["bench", "picnic_table", "hammock", "playground", "corn_stand", "sports_field", "ping_pong"]:
		await _visit(kind)
	print("SEATS CHECK: ", "PASS" if _bad == 0 and _tests > 0 else "FAIL", " (", _bad, " out of ", _tests, " directions wrong)")
	get_tree().quit(int(_bad != 0 or _tests == 0))


func _visit(kind: String) -> void:
	var model := Node3D.new()
	model.set_meta("grid_origin", TILE)
	model.set_meta("grid_footprint", Vector2i(2, 2))
	MODELS.new().build(kind, model, 2.0, Vector2i(2, 2))
	add_child(model)
	await get_tree().process_frame
	var use := _agents._attraction_at(TILE)
	if use == null:
		push_error("Missing attraction " + kind)
		_bad += 1
		model.free()
		return
	var count := mini(4, model.get_meta("seats").size()) if model.has_meta("seats") else 4
	if count == 0:
		_bad += 1
	var info := {"id": 8, "party_size": count, "sprite_path": "res://assets/textury/npc/host1.png",
		"activity": {"kind": "visit", "target_type": kind, "arrive": 10}}
	var group := _agents._create_party(info)
	group.target_tile = TILE
	group.path = PackedVector3Array([Vector3.ZERO])
	var initial := _bad
	for quarter in 4:
		model.rotation.y = PI * 0.5 * quarter
		for eye in [Vector3(0, 1.6, 3.2), Vector3(3.8, 2.1, 0), Vector3(-1.7, 1.7, -3.4)]:
			_cam.position = eye
			_cam.look_at(Vector3(0, 0.78, 0))
			_agents._update_party(group, 20.0, 1.0 / 12.0)
			for i in group.members.size():
				var member: Node3D = group.members[i]
				var fig := _agents._figure(member.get_node("Sprite"))
				var target: Vector3 = model.global_position if kind == "corn_stand" else use.warden_focus(80 + i)
				target -= member.global_position
				var dir := Vector2(target.x, target.z).normalized()
				_tests += 1
				if kind == "ping_pong" and i < 2 and fig == null:
					var across := target.dot(_cam.global_basis.x)
					if absf(across) > 0.05 and member.get_node("Sprite").flip_h != (across < 0.0):
						_bad += 1
					continue
				if fig == null or dir.dot(Vector2(-sin(fig.yaw), -cos(fig.yaw))) < 0.995:
					_bad += 1
			if not _out.is_empty() and quarter == 0 and eye.z > 3.0:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(_out.path_join(kind + ".png"))
	print("SEATS ", kind, " seated=", group.members.size(), " wrong=", _bad - initial)
	group.root.free()
	model.free()
