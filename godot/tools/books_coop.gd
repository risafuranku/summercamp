extends "res://tools/coop_check.gd"

## Two copies in different languages. The sandbox has no inspection of its own.
## Force one here once both wardens are walking around, then let the host stay on.
## Run with python godot/tools/books_coop.py.


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_window().size = Vector2i(1280, 720)
	super._ready()
	if _role == "host":
		_steps = [
			["wait_menu"], ["coop_port"], ["coop_look", 0, 0], ["call", "_on_menu_coop_host", []], ["wait_gameplay"],
			["wait", 2.0], ["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["money", 59332], ["coop_signal", "host_up"], ["coop_wait_file", "client_in"],
			["shot", "host_cash"], ["close_month"], ["wait", 1.0], ["read_books"], ["shot", "host_books"],
			["coop_signal", "books_open"], ["coop_wait_file", "client_read"],
			["eval", "_on_week_report_stay()"], ["coop_signal", "books_shut"], ["wait", 1.0],
			["back_at_work"], ["coop_wait_file", "client_back"], ["wait", 0.6], ["eval", "get_tree().quit()"],
		]
	else:
		_steps = [
			["wait_menu"], ["coop_port"], ["coop_look", CLIENT_LOOK[0], CLIENT_LOOK[1]],
			["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0],
			["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["shot", "client_cash"], ["coop_signal", "client_in"], ["coop_wait_file", "books_open"],
			["until", "_week_report_screen != null", 8.0], ["wait", 0.6], ["read_books"], ["shot", "client_books"],
			["coop_signal", "client_read"], ["coop_wait_file", "books_shut"], ["until", "_week_report_screen == null", 8.0],
			["wait", 1.0], ["back_at_work"], ["shot", "client_back"], ["coop_signal", "client_back"], ["eval", "get_tree().quit()"],
		]


func _run_step(step: Array) -> void:
	match str(step[0]):
		"shot":
			if DisplayServer.get_name() != "headless":
				super._run_step(step)
		"close_month":
			var reviews: Array[Dictionary] = [{"rating": 5}, {"rating": 4}]
			CoreRoot.apply_changes({"guest_reviews": reviews})
			var ledger: Node = _main.get("_week_ledger")
			ledger.call("note_enemy", "girl", 4)
			ledger.call("note_enemy", "girl", 8)
			ledger.call("note_hit", 10)
			ledger.call("note_jobs_left", 3)
			_main.call("_show_week_report")
		"read_books":
			var page: Node = _main.get("_week_report_screen")
			if page == null:
				push_error("Missing books")
				return
			var report: Dictionary = page.call("report_data")
			var box: Control = page.get("_root").get_child(1)
			var list: Control = page.get("_list")
			var fits := box.global_position.y >= 0.0 and box.position.y + box.get_combined_minimum_size().y <= list.position.y
			print("BOOKS_LAYOUT ", get_viewport().get_visible_rect(), " top ", box.position.y, " page ", box.get_combined_minimum_size(), " list ", list.position.y)
			print("BOOKS ", JSON.stringify([_role, page.get("follower"), get_tree().paused, fits,
				report.get("grade"), report.get("coda"), report.get("rows")]))
		"back_at_work":
			var player: Node = _main.get("_player")
			print("RESUMED ", _main.get("_week_report_screen") == null and not get_tree().paused and player.can_process() and _main.get("_gameplay_started"))
		_:
			super._run_step(step)
