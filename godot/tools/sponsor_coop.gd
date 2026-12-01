extends "res://tools/coop_check.gd"

## A sponsor for two (core/systems/sponsor_rules.gd, 1. 12.): the host's camp gets the brewery's
## letter; the other warden accepts it in their CampMail (the deal made in the host's camp); the
## billboard is in both Builders' catalogues; the host builds it: the deal has its board on both
## machines and both billboards carry the brewery's poster.
## Tagged "SPONSOR_TAG [tag, deals, billboard offered, the poster at 9:8]" for tools/sponsor_coop.py.
##   godot --path godot res://tools/sponsor_coop.tscn -- --role=host --out=DIR


func _ready() -> void:
	super._ready()
	if _role == "host":
		_steps = [
			["auto_checkin", false], ["wait_menu"], ["coop_port"], ["coop_look", 0, 0],
			["call", "_on_menu_new_camp", ["Sponsor for two", 4242, true, true, {"dev": true}]], ["wait_gameplay"], ["wait", 2.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0], ["clear", 4, 4, 12, 10],
			["coop_signal", "host_up"], ["coop_wait_file", "client_in"], ["wait", 2.0],
			["eval", "get_node('/root/EmailManager').offer_sponsor(1, 9, 'beer')"], ["eval", "get_node('/root/EmailManager')._deliver_due_mails(1000000)"],
			["wait", 3.0], ["coop_signal", "host_letter"], ["coop_wait_file", "client_accepted"], ["wait", 3.0], ["sponsor_tag", "host_deal"],
			["build", "billboard", 9, 8, 0], ["wait", 2.0], ["hours", 0.2], ["wait", 3.0], ["sponsor_tag", "host_board"],
			["coop_signal", "host_board"], ["coop_wait_file", "client_ended"], ["wait", 1.0], ["eval", "get_tree().quit()"],
		]
	else:
		_steps = [
			["auto_checkin", false], ["wait_menu"], ["coop_port"], ["coop_look", CLIENT_LOOK[0], CLIENT_LOOK[1]],
			["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0], ["coop_signal", "client_in"],
			["coop_wait_file", "host_letter"], ["wait", 3.0], ["accept_offer"], ["wait", 3.0], ["sponsor_tag", "client_deal"],
			["coop_signal", "client_accepted"],
			["coop_wait_file", "host_board"], ["wait", 4.0], ["sponsor_tag", "client_board"],
			["coop_signal", "client_ended"], ["wait", 1.0], ["eval", "get_tree().quit()"],
		]


func _run_step(step: Array) -> void:
	match str(step[0]):
		"accept_offer":
			for m in EmailManager.inbox:
				if str((m as Dictionary).get("offer", "")) == "sponsor|beer":
					EmailManager.accept_offer(m)
			return
		"sponsor_tag":
			var b: Dictionary = CoreRoot.actions.sponsor_books()
			var deals: Array = []
			for d in b["deals"]:
				deals.append([str(d["id"]), str(d["board"])])
			var poster := ""
			var bm = _main.get("building_manager")
			var built = bm.get("_structures_root") if bm != null else null
			if built != null:
				for s in built.get_children():
					if s.get_meta("grid_origin", Vector2i(-1, -1)) == Vector2i(9, 8):
						poster = str(s.get_meta("poster", "")).get_file()
			var offered: bool = load("res://core/systems/sponsor_rules.gd").unplaced(b) > 0
			print("SPONSOR_TAG %s" % JSON.stringify([str(step[1]), deals, offered, poster]))
			return
	super._run_step(step)
