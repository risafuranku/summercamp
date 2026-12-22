extends "res://tools/coop_check.gd"

## Two copies in different languages. The sandbox has no inspection of its own.
## Force one here once both wardens are walking around, then let the host stay on.
## Run with python godot/tools/books_coop.py.


const VAN = preload("res://scripts/business/business_runtime.gd")
const GOODS = preload("res://core/systems/business_rules.gd")
var _held: Array = []
var _receipts: Array = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_window().size = Vector2i(1280, 720)
	super._ready()
	if _role == "host":
		_steps = [
			["wait_menu"], ["coop_port"], ["coop_look", 0, 0], ["call", "_on_menu_coop_host", []], ["wait_gameplay"],
			["wait", 2.0], ["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["money", 9000], ["clear", 11, 12, 5, 5], ["build", "corn_stand", 15, 13, 0],
			["wait", 1.0], ["money", 59332], ["coop_signal", "host_up"], ["coop_wait_file", "client_in"],
			["shot", "host_cash"], ["close_month"], ["wait", 1.0], ["read_books"], ["shot", "host_books"],
			["coop_signal", "books_open"], ["coop_wait_file", "client_read"],
			["eval", "_on_week_report_stay()"], ["coop_signal", "books_shut"], ["wait", 1.0],
			["back_at_work"], ["coop_wait_file", "client_back"], ["wait", 1.0],
			["order_one", "cobs"], ["coop_signal", "host_order"], ["coop_wait_file", "client_sent"],
			["wait", 2.0], ["shelves"], ["coop_signal", "host_shelves"], ["coop_wait_file", "client_shelves"], ["wait", 0.6], ["eval", "get_tree().quit()"],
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
			["wait", 1.0], ["back_at_work"], ["shot", "client_back"], ["hold_order"], ["coop_signal", "client_back"],
			["coop_wait_file", "host_order"], ["wait", 1.5], ["release_order"], ["wait", 1.5], ["order_one", "butter"],
			["coop_signal", "client_sent"], ["coop_wait_file", "host_shelves"], ["wait", 1.0], ["shelves"],
			["eval", "_pda.set('force_open', true)"], ["wait", 0.6],
			["eval", "_pda._os.open_app('inbox')"],
			["wait", 0.5], ["shot", "client_receipts"], ["follow_supplies"], ["wait", 0.6],
			["shot", "client_destination"], ["eval", "_pda._os.open_app('inbox')"], ["wait", 0.5],
			["check_journal"], ["shot", "client_journal"], ["eval", "_pda.set('force_open', false)"],
			["coop_signal", "client_shelves"], ["eval", "get_tree().quit()"],
		]


func _run_step(step: Array) -> void:
	match str(step[0]):
		"shot":
			if DisplayServer.get_name() != "headless":
				super._run_step(step)
		"hold_order":
			# Hold one real outgoing request while the host buys the last pack.
			# The whole mixed order must be declined, including the butter.
			EventBus.supply_receipt.connect(func(ok: bool, cost: int, _due: int): _receipts.append([ok, cost]))
			var forward: Callable = CoreRoot.actions.biz_remote
			CoreRoot.actions.biz_remote = func(kind: String, data: Array): _held.append([kind, data.duplicate(true)])
			var ok: bool = CoreRoot.actions.biz_order("15:13", {"cobs": 1, "butter": 1}, VAN.van_day())
			CoreRoot.actions.biz_remote = forward
			print("DELAYED ", ok, " ", _held.size(), " ", forward.is_valid(), " cash ", CoreRoot.get_money())
		"release_order":
			for parcel in _held:
				CoreRoot.actions.biz_remote.call(parcel[0], parcel[1])
			_held.clear()
		"order_one":
			var ok: bool = CoreRoot.actions.biz_order("15:13", {str(step[1]): 1}, VAN.van_day())
			print("BOUGHT ", step[1], " ", ok, " cash ", CoreRoot.get_money())
		"shelves":
			var biz: Dictionary = CoreRoot.get_state().biz
			var key := "15:13"
			var orders: Array = biz.get("orders", [])
			var site: Dictionary = biz.get("sites", {}).get(key, {})
			var goods := {"cobs": 1, "butter": 1}
			var fee: int = GOODS.DELIVERY_FEE
			var due: int = 59332 - GOODS.goods_cost("corn", goods) - fee
			print("VAN ", JSON.stringify([orders, CoreRoot.get_money(), due, site.get("today", {}).get("van", 0)]))
			var match_order: bool = orders.size() == 2 and orders[0].goods == {"cobs": 1} and orders[1].goods == {"butter": 1}
			var receipts_ok := _receipts.is_empty() if _role == "host" else _receipts == [[false, 0], [true, GOODS.goods_cost("corn", {"butter": 1})]]
			var messages: Array = _main.get("_pda")._os.app_node("inbox").messages
			var slips: Array = []
			for m in messages:
				if str(m.text).begins_with("Objednávka zamítnuta") or str(m.text).begins_with("Zásoby objednány") or str(m.text).begins_with("Supplies ordered") or str(m.text).begins_with("Order declined"):
					slips.append(m.text)
			if _role == "host":
				receipts_ok = receipts_ok and slips.is_empty()
			else:
				receipts_ok = receipts_ok and slips.size() == 2 and "150 Kč" in str(slips[0]) and "Nic se nestrhlo" in str(slips[1])
			print("RECEIPTS ", _receipts, " PDA ", slips)
			print("SHELVES ", receipts_ok and match_order and CoreRoot.get_money() == due and int(site.get("today", {}).get("van", 0)) == fee)
		"follow_supplies":
			var os = _main.get("_pda")._os
			var journal = os.app_node("inbox")
			var found := false
			for slip in journal.messages:
				if slip.link == "supply:corn:15:13":
					var card := "show:" + str(slip.id)
					if DisplayServer.get_name() == "headless":
						journal.press(card)
					else:
						for hit in os._hits:
							if str(hit[0]) == card:
								for down in [true, false]:
									var click := InputEventMouseButton.new()
									click.position = hit[1].get_center()
									click.button_index = MOUSE_BUTTON_LEFT
									click.pressed = down
									os._gui_input(click)
								break
					found = os.guide.target.get("message", "") == slip.id and os.guide.target.pos.distance_to(os.guide.place(Vector2i(15, 13))) < 0.01
					break
			var money: Array = os.wrap("Zásoby objednány za 150 Kč.", 92.0)
			var obsolete: Dictionary = os.guide.resolve("supply:pub:15:13")
			var more: Array = os.wrap("Náklad na cestě za 10 500 Kč.", 92.0)
			var together: bool = "150 Kč." in str(money[-1]) and "10 500 Kč." in str(more[-1])
			var note: String = VAN.restock_note(["Corn stand"], 15)
			print("FOLLOWED ", found and obsolete.is_empty() and together and "150 Kč" in note and "Corn stand" not in note, " ", money, " ", more, " ", note)
		"check_journal":
			var pda_os = _main.get("_pda")._os
			var led := "show:" + str(pda_os.guide.target.get("message", ""))
			print("JOURNAL ", pda_os.app == "inbox" and (DisplayServer.get_name() == "headless" or pda_os._hits.any(func(h): return h[0] == led)))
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
