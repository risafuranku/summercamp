extends "res://tools/coop_check.gd"

## The camp's lamps for two (building_manager.set_lamps_active, 22. 12.): five lamps in the host's
## camp, the clock run over dusk, then the breaker tripped and thrown again: each machine says which lamp
## caught when. Tagged "LAMP_TAG [tag, lit, [[lamp, unix time], ...]]" for tools/lamps_coop.py.
##   godot --path godot res://tools/lamps_coop.tscn -- --role=host --out=DIR

var _caught: Array = []


func _ready() -> void:
	super._ready()
	if _role == "host":
		_steps = [
			["wait_menu"], ["coop_port"], ["coop_look", 0, 0], ["call", "_on_menu_coop_host", []], ["wait_gameplay"], ["wait", 2.0],
			["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["eval", "weather_system.set_auto_cycle_enabled(false)"], ["eval", "weather_system.set_weather(0)"],
			["money", 500000], ["clear", 10, 10, 9, 9], ["wait", 0.5],
			["build", "lamp_post", 11, 18, 0], ["build", "lamp_post", 11, 12, 0], ["build", "lamp_post", 13, 17, 0],
			["build", "lamp_post", 13, 14, 0], ["build", "lamp_post", 11, 16, 0], ["wait", 1.0],
			["eval", "debug_jump_to(1, 18.5)"], ["wait", 1.0], ["eval", "set('clock_scale', 0.0)"],
			["coop_signal", "host_up"], ["coop_wait_file", "client_in"], ["wait", 1.0],
			["eval", "time_system.set_time_hours(18.9)"], ["wait", 3.0], ["lamp_watch"], ["lamp_tag", "host_before"],
			["coop_signal", "host_ready"], ["coop_wait_file", "client_ready"],
			# The clock runs over seven by itself, on both.
			["eval", "time_system.set_time_hours(18.97)"], ["eval", "set('clock_scale', 1.0)"], ["wait", 14.0],
			["lamp_tag", "host_dusk"], ["shot", "h_dusk"], ["coop_signal", "host_dusk"], ["coop_wait_file", "client_dusk"],
			["eval", "_night_jobs.set('breaker_tripped', true)"], ["eval", "_on_night_jobs_changed()"], ["wait", 4.0], ["lamp_watch"], ["lamp_tag", "host_cut"],
			["coop_signal", "host_cut"], ["coop_wait_file", "client_cut"],
			["eval", "_night_jobs.on_breaker_fixed(-1)"], ["wait", 9.0], ["lamp_tag", "host_back"],
			["coop_signal", "host_back"], ["coop_wait_file", "client_ended"], ["wait", 1.0], ["eval", "get_tree().quit()"],
		]
	else:
		_steps = [
			["wait_menu"], ["coop_port"], ["coop_look", CLIENT_LOOK[0], CLIENT_LOOK[1]],
			["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0], ["coop_signal", "client_in"],
			["coop_wait_file", "host_ready"], ["lamp_watch"], ["lamp_tag", "client_before"], ["coop_signal", "client_ready"],
			["coop_wait_file", "host_dusk"], ["lamp_tag", "client_dusk"], ["shot", "c_dusk"], ["coop_signal", "client_dusk"],
			["coop_wait_file", "host_cut"], ["lamp_watch"], ["lamp_tag", "client_cut"], ["coop_signal", "client_cut"],
			["coop_wait_file", "host_back"], ["lamp_tag", "client_back"], ["coop_signal", "client_ended"], ["wait", 1.0], ["eval", "get_tree().quit()"],
		]


func _run_step(step: Array) -> void:
	var bm = _main.get("building_manager") if _main != null else null
	match str(step[0]):
		"lamp_watch":
			_caught.clear()
			if not bm.is_connected("lamp_struck", _on_struck):
				bm.connect("lamp_struck", _on_struck)
		"lamp_tag":
			print("LAMP_TAG %s" % JSON.stringify([str(step[1]), (bm.lit_lamp_positions() as Array).size(), _caught]))
		_:
			super._run_step(step)


func _on_struck(at: Vector3) -> void:
	_caught.append(["%.1f,%.1f" % [at.x, at.z], Time.get_unix_time_from_system()])
