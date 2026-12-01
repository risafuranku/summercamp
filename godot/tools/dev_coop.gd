extends "res://tools/coop_check.gd"

## Developer mode for two (scripts/dev/, docs/devmode.md 1. 12.: the host ticks it on the co-op
## application and it holds for every warden): the host's developer camp; the other machine has
## its rules (its panel opens), calls a party to the barrier and turns the bookings on from its
## panel; the party is in the host's camp and on both, the switch on both; its record is kept on
## the host's machine.
## Tagged "DEV_TAG [tag, dev rule, bookings rule, the party's size, its status, Builder 98 all
## open (the bowling's blueprint)]" for
## tools/dev_coop.py.
##   godot --path godot res://tools/dev_coop.tscn -- --role=host --out=DIR


func _ready() -> void:
	super._ready()
	if _role == "host":
		_steps = [
			["auto_checkin", false], ["wait_menu"], ["coop_port"], ["coop_look", 0, 0],
			["call", "_on_menu_new_camp", ["Dev for two", 4242, true, true, {"dev": true}]], ["wait_gameplay"], ["wait", 2.0],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0], ["clear", 7, 3, 12, 5],
			["build", "cabin_1", 8, 5, 0], ["build", "cabin_1", 11, 5, 0], ["build", "cabin_1", 14, 5, 0], ["prep_all"], ["wait", 0.5],
			["coop_signal", "host_up"], ["coop_wait_file", "client_in"], ["wait", 2.0], ["dev_tag", "host_before"],
			["coop_signal", "host_before"], ["coop_wait_file", "client_asked"], ["wait", 4.0], ["dev_tag", "host_after"],
			["coop_signal", "host_after"], ["coop_wait_file", "client_ended"], ["wait", 1.0], ["eval", "get_tree().quit()"],
		]
	else:
		_steps = [
			["auto_checkin", false], ["wait_menu"], ["coop_port"], ["coop_look", CLIENT_LOOK[0], CLIENT_LOOK[1]],
			["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0],
			["dev_tag", "client_before"], ["coop_signal", "client_in"], ["coop_wait_file", "host_before"],
			["eval", "_dev_mode.panel.set_open(true)"], ["eval", "_dev_mode.panel.is_open()"],
			["eval", "_dev_mode.act('call', ['family', 3, 2])"], ["eval", "_dev_mode.act('switch', ['bookings', true])"],
			["wait", 1.0], ["eval", "_dev_mode.panel.set_open(false)"],
			# A record made here goes to the host's machine.
			["eval", "_dev_mode.record.open()"], ["eval", "_dev_mode.record._note.insert_text_at_caret('Z druheho stroje')"],
			["eval", "_dev_mode.record._keep(_dev_mode.record._note.text)"], ["wait", 2.0], ["coop_signal", "client_asked"],
			["coop_wait_file", "host_after"], ["wait", 3.0], ["dev_tag", "client_after"],
			["coop_signal", "client_ended"], ["wait", 1.0], ["eval", "get_tree().quit()"],
		]


func _run_step(step: Array) -> void:
	if str(step[0]) == "dev_tag":
		var rules: Dictionary = _main.get("_camp_rules")
		var party := {}
		for g in CoreRoot.get_state().guests:
			if g is Dictionary and str(g.get("archetype", "")) == "family":
				party = g
		print("DEV_TAG %s" % JSON.stringify([str(step[1]), bool(rules.get("dev", false)), bool(rules.get("bookings", true)),
			int(party.get("party_size", 0)), str(party.get("status", "")), bool(_main.get("_goggle").unlocked("bowling"))]))
		return
	super._run_step(step)
