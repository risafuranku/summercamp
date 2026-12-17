extends "res://tools/shot_driver.gd"

## The bistro (DESIGN.md §7b): the dining room, the kitchen, the cellar, each station full
## screen and worked a little, with guests in. Debug tooling only.
##   godot --path godot --resolution 1280x720 res://tools/bistro_shots.tscn -- --out=<dir>

const SI := "_interior_manager._service_interior"
const KS := "get_tree().get_first_node_in_group('kitchens')"


func _st(id: String) -> String:
	return SI + "._stations['%s']" % id


func _ready() -> void:
	super._ready()
	_steps = [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 40000], ["clear", 5, 5, 15, 10], ["build", "restaurant", 6, 6, 0],
		["build", "cabin_1", 6, 11, 0], ["build", "cabin_1", 9, 11, 0], ["build", "tent_1", 12, 11, 0],
		# A new bistro has the sausage alone (24. 11.): the whole menu bought (the cheese after the
		# chips, MENU_NEEDS), or the stations are shut and their shots show the bare room.
		["eval", "get_node('/root/CoreRoot').actions.biz_site('6:6', 'restaurant')"],
		["eval", "get_node('/root/CoreRoot').actions.biz_buy_menu('6:6', 'fries')"],
		["eval", "get_node('/root/CoreRoot').actions.biz_buy_menu('6:6', 'smazak')"],
		["eval", "get_node('/root/CoreRoot').actions.biz_buy_menu('6:6', 'soup')"],
		["eval", "get_node('/root/CoreRoot').actions.biz_buy_menu('6:6', 'goulash')"],
		["prep_all"], ["book", "Novak family", "family", 4, 3], ["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["prep_all"], ["book", "Babi", "picker", 1, 3],
		["hours", 0.4], ["checkin"], ["hours", 3.0], ["wait", 6.0],
		["eval", "debug_send_guests_to('restaurant', 240)"], ["wait", 1.0],
		["player", 7, 9, 180.0], ["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('restaurant'))"], ["wait", 4.0],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.5, 0.5))"], ["wait", 1.0], ["shot", "b01_dining"],
		["eval", SI + "._look.set('yaw_deg', 50.0)"], ["wait", 0.6], ["shot", "b02_dining_r"],
		["eval", SI + "._look.set('yaw_deg', -50.0)"], ["wait", 0.6], ["shot", "b03_dining_l"],
		["eval", SI + "._look.set('yaw_deg', 0.0)"],
		["eval", KS + ".tickets(" + SI + "._upkeep_key).size()"],
		["eval", SI + "._go_door('d_kitchen')"], ["wait", 3.0], ["shot", "b04_kitchen"],
		["eval", "[" + SI + "._interior_camera.global_position, " + SI + "._interior_camera.rotation_degrees, " + SI + "._cam_base_rot, get_viewport().get_mouse_position()]"],
		["eval", SI + "._look.set('yaw_deg', 50.0)"], ["wait", 0.6], ["shot", "b05_kitchen_r"],
		["eval", SI + "._look.set('yaw_deg', -50.0)"], ["wait", 0.6], ["shot", "b06_kitchen_l"],
		["eval", SI + "._look.set('yaw_deg', 0.0)"],
		# Trays filled as if the cellar had been worked.
		["eval", KS + ".act(" + SI + "._upkeep_key, 'prep', ['cheese_raw', 4])"],
		["eval", KS + ".act(" + SI + "._upkeep_key, 'prep', ['chips_raw', 6])"],
		["eval", SI + "._open_station('stove')"], ["wait", 1.0],
		["eval", _st("stove") + ".debug_lay()"], ["eval", _st("stove") + ".debug_lay()"], ["eval", _st("stove") + ".debug_click('bucket')"], ["eval", _st("stove") + ".debug_click('basket')"],
		["wait", 3.5], ["shot", "b07_stove"],
		["eval", _st("stove") + ".debug_click('slot:0')"], ["wait", 7.0], ["shot", "b08_stove_later"],
		["eval", _st("stove") + ".debug_click('slot:0')"], ["eval", _st("stove") + ".debug_click('slot:1')"], ["eval", _st("stove") + ".debug_click('basket')"], ["wait", 0.5], ["shot", "b09_stove_done"],
		["eval", SI + "._switch_station('pot')"], ["wait", 1.0],
		["eval", _st("pot") + ".debug_click('steamer')"], ["eval", _st("pot") + ".debug_click('loaf')"], ["eval", _st("pot") + ".debug_click('loaf')"], ["wait", 0.3], ["shot", "b10_pot"],
		["eval", SI + "._switch_station('pass')"], ["wait", 1.0], ["shot", "b11_pass"],
		["eval", _st("pass") + ".debug_click('stack')"], ["eval", _st("pass") + ".debug_click('cheese')"], ["eval", _st("pass") + ".debug_click('fries')"], ["eval", _st("pass") + ".debug_click('tartar')"],
		["wait", 0.4], ["shot", "b12_pass_plate"],
		["eval", _st("pass") + ".debug_click('bell')"], ["wait", 0.2], ["shot", "b13_pass_bell"], ["wait", 1.0], ["shot", "b14_pass_after"],
		["eval", SI + "._switch_station('sink')"], ["wait", 1.0],
		["eval", KS + ".act(" + SI + "._upkeep_key, 'plates', [0, 3])"],
		["eval", _st("sink") + ".debug_into_water()"], ["wait", 0.3], ["shot", "b15_sink"],
		["eval", _st("sink") + ".close_station()"], ["wait", 0.8], ["shot", "b16_kitchen_marks"],
		["eval", SI + "._go_door('k_cellar')"], ["wait", 3.0], ["shot", "b17_cellar"],
		["eval", SI + "._look.set('yaw_deg', 50.0)"], ["wait", 0.6], ["shot", "b18_cellar_r"],
		["eval", SI + "._look.set('yaw_deg', -50.0)"], ["wait", 0.6], ["shot", "b19_cellar_l"],
		["eval", SI + "._look.set('yaw_deg', 0.0)"],
		["eval", SI + "._open_station('potatoes')"], ["wait", 1.0],
		["eval", _st("potatoes") + ".debug_click('sack')"], ["eval", _st("potatoes") + ".debug_click('switch')"], ["wait", 2.0], ["shot", "b20_potatoes"],
		["eval", SI + "._switch_station('breading')"], ["wait", 1.0],
		["eval", _st("breading") + ".debug_click('block')"], ["eval", _st("breading") + ".debug_click('bowl:0')"], ["wait", 0.2], ["shot", "b21_breading"],
		["eval", _st("breading") + ".close_station()"], ["wait", 0.8],
		["eval", SI + "._open_station('machine')"], ["wait", 1.0], ["shot", "b22_machine"],
		["eval", _st("machine") + ".close_station()"], ["wait", 0.8],
		["eval", SI + "._go_door('c_kitchen')"], ["wait", 3.0],
		["eval", SI + "._go_door('k_dining')"], ["wait", 3.0], ["shot", "b23_dining_after"],
		["eval", "debug_jump_to(1, 21.6)"], ["wait", 3.0], ["shot", "b24_dining_night"],
	]
