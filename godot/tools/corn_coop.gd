extends "res://tools/coop_check.gd"

## The corn maze for two (DESIGN.md §5b): the host stays in the camp, the joining warden
## goes in after the lost guest and has all of it on their own machine: the guest drawn from
## where they stand (figures/doom_figure.gd), one scarecrow and not two, the sleeve and the
## line in their ear, the scarecrow's face over their shoulder and the hit, the guest
## running off. Then the family's boy whispers to them, and his face is theirs. Nothing of
## it on the host's screen, at its ear or on its health. Lines ["CORN <role> <tag>", value]
## for tools/corn_coop.py; pictures of each.
##   godot --path godot res://tools/corn_coop.tscn -- --role=host --out=DIR

const BI := "_interior_manager._building_interior"
const HUNT := "_corn_hunt"

## What this machine has played at the ear and shown over the picture since the last tag.
var _ears: Array = []
var _close := false


func _ready() -> void:
	super._ready()
	get_tree().node_added.connect(_on_node)
	RenderingServer.frame_pre_draw.connect(_look)
	if _role == "host":
		_steps = [
			["wait_menu"], ["coop_port"], ["coop_look", 0, 0], ["call", "_on_menu_coop_host", []], ["wait_gameplay"], ["wait", 1.5],
			["eval", BI + "._exit_crt_view()"], ["wait", 0.5], ["eval", BI + ".close_interior()"], ["wait", 0.5],
			["money", 9000], ["clear", 16, 3, 4, 4], ["build", "tent_1", 17, 4, 0], ["prep_all"], ["wait", 0.5],
			["coop_place", 12, 14, 1.0], ["coop_signal", "host_up"], ["coop_wait", "partner_seen"], ["coop_wait_file", "client_ready"],
			["eval", "time_system.set_time_hours(23.0)"], ["eval", "_sync_runtime_state_from_systems(true)"], ["wait", 2.0],
			["eval", "get_node('/root/GuestManager').debug_check_in_party('Pepa', 'drunk', 1, 2)"],
			["eval", "_set_player_health(100)"], ["eval", "start_corn_hunt({})"], ["scare_wait"], ["wait", 0.5], ["coop_signal", "corn"],
			["coop_wait_file", "client_took"], ["wait", 0.8], ["tag", "led", "_led()"], ["tag", "ears_take", "_heard()"],
			["strike"], ["coop_signal", "strike"], ["wait", 2.4], ["tag", "bolted", "_guest_ran()"],
			["tag", "screen", "[_close, _main._player_health]"], ["tag", "ears_strike", "_heard()"], ["wait", 3.0], ["tag", "guest_at", "_guest_at()"], ["coop_signal", "ran"],
			["coop_wait_file", "client_ran"], ["eval", "end_corn_hunt()"], ["wait", 0.6], ["coop_signal", "over"], ["coop_wait_file", "client_over"],
			["eval", "start_corn_hunt({'boy': 1, 'boy_of': {}})"], ["scare_wait"], ["tag", "ears_clear", "_heard()"], ["coop_signal", "boy"],
			["coop_wait_file", "client_boy"], ["boy_face"], ["coop_signal", "face"], ["wait", 2.0], ["tag", "boy_screen", "[_close, _main._player_health]"], ["tag", "ears_boy", "_heard()"],
			["coop_wait_file", "client_done"], ["eval", "get_tree().quit()"],
		]
	else:
		_steps = [
			["wait_menu"], ["coop_port"], ["coop_look", CLIENT_LOOK[0], CLIENT_LOOK[1]],
			["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 2.0],
			["eval", BI + "._exit_crt_view()"], ["wait", 0.5], ["eval", BI + ".close_interior()"], ["wait", 1.0], ["coop_signal", "client_ready"],
			["coop_wait_file", "corn"], ["torch", true], ["wait", 1.0], ["to_guest", 3], ["wait", 1.2], ["tag", "guest", "_guest_drawn()"], ["tag", "scarecrows", "_scarecrows()"], ["shot", "c1_guest"],
			["to_guest", 1], ["wait", 0.8], ["eval", "_set_player_health(100)"], ["tag", "ears_before", "_heard()"], ["eval", "_coop_camp.client_interact()"], ["wait", 0.8], ["shot", "c2_taken"], ["tag", "ears_take", "_heard()"], ["coop_signal", "client_took"],
			["coop_wait_file", "strike"], ["wait", 0.25], ["shot", "c3_face"], ["wait", 0.8], ["shot", "c4_hit"], ["wait", 1.2], ["shot", "c5_after"], ["tag", "screen", "[_close, _main._player_health]"], ["tag", "ears_strike", "_heard()"],
			["coop_wait_file", "ran"], ["wait", 0.5], ["tag", "guest_at", "_guest_at()"], ["coop_signal", "client_ran"],
			["coop_wait_file", "over"], ["wait", 0.8], ["tag", "after", "_scarecrows()"], ["coop_signal", "client_over"],
			["coop_wait_file", "boy"], ["wait", 0.8], ["eval", "_set_player_health(100)"], ["to_guest", 4], ["wait", 6.5], ["shot", "c6_boy"], ["tag", "ears_seek", "_heard()"], ["coop_signal", "client_boy"],
			["coop_wait_file", "face"], ["wait", 0.5], ["shot", "c7_boy_face"], ["wait", 1.5], ["tag", "boy_screen", "[_close, _main._player_health]"], ["tag", "ears_boy", "_heard()"],
			["coop_signal", "client_done"], ["wait", 0.5], ["eval", "get_tree().quit()"],
		]


func _on_node(n: Node) -> void:
	if n is AudioStreamPlayer:
		_note.call_deferred(n)


func _note(p: Node) -> void:
	if is_instance_valid(p) and (p as AudioStreamPlayer).stream != null:
		var path: String = (p as AudioStreamPlayer).stream.resource_path
		if path.contains("/npc/boy/") or path.contains("/corn_") or path.contains("/scarecrow_"):
			_ears.append(path.get_file().get_basename())


func _look() -> void:
	var fx := get_tree().root.get_node_or_null("NightmareFX")
	if fx != null and bool(fx.get("_close").visible):
		_close = true


## Everything played at the ear since the last time (and what the screen held is over).
func _heard() -> Array:
	var out := _ears.duplicate()
	_ears.clear()
	_close = false
	return out


func _hunt() -> Node:
	return _main.get("_corn_hunt")


func _guest_node() -> Node3D:
	return _hunt()._guest if _role == "host" else _main.get("_coop_night").tagged_near("corn_guest", Vector3.ZERO, INF)


func _guest_at() -> Array:
	var g := _guest_node()
	return [snappedf(g.global_position.x, 0.1), snappedf(g.global_position.z, 0.1)] if g != null else []


## Whether the guest is drawn here as one picture out of theirs from every side.
func _guest_drawn() -> Array:
	var g := _guest_node() as Sprite3D
	if g == null:
		return []
	return [g.region_enabled, g.region_rect.size.x < g.texture.get_width() * 0.5 if g.texture != null else false]


## The scarecrows there are to see here: the field's own, and the host's shown.
func _scarecrows() -> Array:
	var led: Node3D = _main.get("_coop_night").tagged_near("corn_scarecrow", Vector3.ZERO, INF)
	return [_main._corn_field().scarecrow.visible, led != null]


func _led() -> bool:
	return _hunt()._following and _hunt().leader != null


func _guest_ran() -> Array:
	return [_hunt()._following, _hunt()._guest.bolting, _main._player_health]


func _run_step(step: Array) -> void:
	match str(step[0]):
		"to_guest":
			var g := _guest_node()
			if g != null:
				_main.debug_corn_face(g.global_position, float(step[1]))
		"scare_wait":
			_hunt()._scare.set("_wait", 99.0)
		"strike":
			# It stands where they stand: at their shoulder with its next step.
			var s = _hunt()._scare
			s.set("_tile", _main._corn_field().maze_tile(_hunt().leader.global_position))
			s.set("_flee", false)
			s.set("_wait", 0.0)
		"boy_face":
			var w: Array = load("res://scripts/night/night_warden.gd").all(_main).filter(func(x): return x.peer != 0)
			_hunt().game.strike(w[0])
		"tag":
			var expr := Expression.new()
			expr.parse(str(step[2]))
			print("CORN_TAG [\"CORN %s %s\", %s]" % [_role, str(step[1]), JSON.stringify(expr.execute([], self))])
		_:
			super._run_step(step)
