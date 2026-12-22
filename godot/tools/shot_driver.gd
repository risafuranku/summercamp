extends Node

## Scripted screenshot driver for visual verification.
##
## Boots the real main scene, walks it through a named scenario and writes PNGs.
## It re-parents itself to the SceneTree root before swapping scenes, so it survives
## the change to `main.tscn` and can keep poking the live game.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path godot --rendering-driver opengl3 \
##       res://tools/shot_driver.tscn -- --scenario=tour --out=/tmp/shots
##
## Scenarios are plain step lists (see SCENARIOS); `-- --steps=<file.json>` runs a list of
## one's own instead (a JSON array of the same steps). Steps:
##   ["wait", seconds]          real-time wait
##   ["shot", "name"]           save <out>/<name>.png
##   ["call", "method", args]   call a method on Main
##   ["call_on", "prop", "method", args]  call a method on one of Main's members
##   ["hours", h]               advance the in-game clock by h hours
##   ["eval", "expr"]           evaluate a GDScript Expression with Main as base
##   ["money", amount]          set cash
##   ["clear", x, y, w, h]      bulldoze trees/buildings in a rect (real builder path)
##   ["build", type, x, y, rot] request a build through the real builder authority
##   ["book", name, archetype, party, nights, arrival_min?]  confirm a booking (GuestManager path)
##   ["prep_all"]                                    make every room up (as if done in the interiors)
##   ["player", x, y, yaw_deg]  put the player on a grid tile facing yaw
##   ["torch", on]              the torch switched on or off (F)
##   ["glass", pane, dist_m]    the player outside the reception looking in at a pane
##   ["door_front", type, dist_m]  the player in front of that building's door, facing it
##   ["open_door", type, seconds]  that building's door stands open
##   ["monitor"]                objects, resources, video memory, draw calls (a long run's growth)
##   ["timescale", k]           Engine.time_scale
##
## Debug tooling only; never referenced by the game itself.

const MAIN_SCENE := "res://scenes/main.tscn"

const SCENARIOS := {
	"boot": [
		["wait", 0.4], ["shot", "00_loading"],
		["wait_menu"], ["wait", 2.5], ["shot", "01_menu"],
	],
	"weekend": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.5],
		["eval", "_week_ledger.note_enemy('silent_man', 2)"], ["eval", "_week_ledger.note_enemy('tourist', 4)"], ["eval", "_week_ledger.note_enemy('silent_man', 5)"],
		["eval", "_week_ledger.note_enemy('stalker', 5)"], ["eval", "_week_ledger.note_hit(20)"], ["eval", "_week_ledger.note_hit(14)"], ["eval", "_week_ledger.note_jobs_left(1)"],
		["eval", "debug_jump_to(8, 6.9)"], ["wait", 0.5], ["shot", "w0_pager"],
		["eval", "debug_jump_to(8, 8.01)"], ["wait", 1.5], ["shot", "w1_report"],
		["eval", "_on_week_report_stay()"], ["wait", 1.0], ["shot", "w2_stayed"],
		["eval", "[_week_ledger.closed, get_tree().paused]"],
	],
	"omens": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.5],
		["player", 15, 3, 180.0], ["eval", "debug_jump_to(2, 22.6)"], ["wait", 1.0],
		["eval", "_omens.debug_force('torch', _omens._last_minute, _player.global_position)"], ["wait", 4.0],
		["eval", "_player.look_at(_omens.debug_live()['torch'] * Vector3(1, 0, 1) + Vector3(0, _player.global_position.y, 0))"], ["wait", 0.5], ["shot", "o0_torch"],
		["player", 15, 12, 180.0], ["eval", "debug_jump_to(3, 23.05)"], ["wait", 1.0],
		["eval", "_omens.debug_force('one_more', _omens._last_minute, _player.global_position)"], ["wait", 0.5],
		["eval", "_player.look_at(_omens.debug_live()['one_more'] * Vector3(1, 0, 1) + Vector3(0, _player.global_position.y, 0))"], ["wait", 0.5], ["shot", "o1_one_more"],
		["player", 12, 8, 0.0], ["eval", "debug_jump_to(7, 23.55)"], ["wait", 1.0],
		["eval", "_omens.debug_force('by_the_office', _omens._last_minute, _player.global_position)"], ["wait", 0.5],
		["eval", "_player.look_at(_omens.debug_live()['by_the_office'] * Vector3(1, 0, 1) + Vector3(0, _player.global_position.y, 0))"], ["wait", 1.5], ["shot", "o2_by_the_office"],
		["eval", "[_omens.debug_live(), _omens.hush, _omen_context()]"],
	],
	"deskchunky": [
		["wait_menu"], ["eval", "debug_render_preset('chunky')"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 7.0], ["shot", "dc0_desk_chunky"], ["eval", "[_interior_manager._building_interior._crt_sharp.visible, _interior_manager._building_interior._crt_sharp.position, _interior_manager._building_interior._crt_sharp.size]"],
		["eval", "debug_render_preset('build')"], ["wait", 1.0], ["shot", "dc1_desk_build"],
	],
	"deskstart": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"],
		["wait", 0.3], ["shot", "d0_desk_03s"], ["wait", 0.9], ["shot", "d1_desk_12s"], ["wait", 2.8], ["shot", "d2_desk_40s"],
	],
	"views": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 2.0],
		["eval", "_player.rotate_y(PI)"], ["wait", 1.0], ["shot", "10_day_camp"],
		["eval", "_player.rotate_y(PI * 0.5)"], ["wait", 1.0], ["shot", "11_day_side"],
		["hours", 9.5], ["wait", 2.0], ["eval", "_player.rotate_y(PI * 0.5)"], ["wait", 1.0], ["shot", "12_dusk"],
		["hours", 3.0], ["wait", 3.0], ["shot", "13_night"],
	],
	"guests": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["money", 20000],
		["clear", 2, 3, 5, 5], ["clear", 7, 3, 5, 5], ["clear", 12, 3, 5, 5],
		["clear", 2, 8, 5, 5], ["clear", 7, 8, 5, 5], ["clear", 12, 8, 5, 5],
		["build", "path", 9, 3, 0], ["build", "path", 9, 4, 0], ["build", "path", 9, 5, 0], ["build", "path", 9, 6, 0],
		["build", "path", 10, 3, 0], ["build", "path", 8, 4, 0], ["build", "path", 7, 4, 0], ["build", "path", 11, 4, 0],
		["build", "tent_1", 4, 5, 0], ["build", "tent_1", 5, 5, 0], ["build", "tent_1", 6, 6, 0],
		["build", "cabin_1", 12, 6, 0], ["build", "toilet_block", 7, 7, 0], ["build", "shower_block", 8, 8, 0],
		["build", "vecerka", 12, 9, 0], ["build", "bonfire", 5, 10, 0], ["build", "lamp_post", 10, 7, 0],
		["wait", 0.5],
		["prep_all"], ["book", "Novak family", "quiet_guy", 2, 2], ["prep_all"], ["book", "Pepa", "drunk", 1, 2], ["prep_all"], ["book", "Kristyna", "cheap_chick", 1, 1],
		["player", 9, 2, 180.0], ["timescale", 3.0],
		["wait", 3.0], ["shot", "20_arrivals"],
		["wait", 10.0], ["shot", "21_camp_life"],
		["hours", 3.0], ["wait", 4.0], ["shot", "22_camp_later"],
		["player", 10, 6, 90.0], ["wait", 2.0], ["shot", "23_close"],
		["player", 8, 4, 150.0], ["wait", 2.0], ["shot", "24_close2"],
		["timescale", 1.0],
	],
	"hud": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["money", 5000], ["clear", 7, 3, 5, 5], ["build", "tent_1", 8, 5, 0], ["build", "tent_1", 9, 5, 0],
		["build", "toilet_block", 10, 5, 0],
		["prep_all"], ["book", "Pepa", "drunk", 2, 2],
		["player", 9, 2, 180.0], ["wait", 2.0],
		["eval", "_hud_manager.push_status('Build confirmed: Toilet Block', 1)"],
		["eval", "_hud_manager.show_quote('Pepa', 'One more beer. Just one.', 70.0)"],
		["eval", "_hud_manager.set_objective({'title': \"Vera's checklist\", 'text': 'Build a toilet block so guests stop using the bushes.', 'progress': '0/1', 'reward': '$150'})"],
		["eval", "_hud_manager.set_hint_text('[E] Enter reception')"],
		["eval", "_hud_manager.show_banner('NIGHT 1', 'BUILDER LOCKED. SURVIVE UNTIL 06:30.', Color(1.0, 0.3, 0.24), 6.0)"],
		["wait", 1.0], ["shot", "30_hud"],
		["guest_card"],
		["wait", 0.5], ["shot", "31_hud_card"],
	],
	"quest": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 14.0],
		["eval", "[_quest_manager.current_step_id(), _is_crt_desktop_active()]"], ["shot", "40_quest_start_at_desk"],
		["mail_read", "task_id", "read_vera"], ["wait", 1.0],
		["eval", "_quest_manager.current_step_id()"],
		["signal", "program_installed", "builder"], ["wait", 1.0],
		["eval", "_quest_manager.current_step_id()"],
		["money", 5000], ["clear", 16, 3, 4, 4], ["build", "tent_1", 17, 4, 0], ["wait", 1.0],
		["eval", "_quest_manager.current_step_id()"],
		["build", "toilet_block", 19, 4, 0], ["wait", 1.0],
		["eval", "_quest_manager.current_step_id()"],
		["mail_accept", "task_id", "accept_booking"], ["wait", 1.0],
		["eval", "_quest_manager.current_step_id()"],
		["call_on", "_interior_manager", "close_main_interior_if_open", []], ["wait", 1.5], ["shot", "41_quest_stood_up"],
		["player", 15, 3, 0.0], ["eval", "_player.rotate_y(PI)"], ["wait", 1.0], ["shot", "42_quest_make_up"],
		["prep_all"], ["wait", 1.0], ["eval", "_quest_manager.current_step_id()"],
		["hours", 1.6], ["wait", 2.0], ["eval", "_quest_manager.current_step_id()"], ["shot", "43_quest_feed"],
		["eval", "_quest_manager.export_state()"],
	],
	"menu": [
		["wait_menu"], ["wait", 2.5], ["shot", "01_menu"],
		["call_on", "_main_menu", "show_page", ["load"]], ["wait", 0.4], ["shot", "05_menu_load"],
		["call_on", "_main_menu", "show_page", ["options"]], ["wait", 0.4], ["shot", "06_menu_options"],
		["call_on", "_main_menu", "show_page", ["controls"]], ["wait", 0.4], ["shot", "07_menu_controls"],
		["call_on", "_main_menu", "show_page", ["main"]],
		["call_on", "_main_menu", "show_loading", ["Generating a fresh camp..."]], ["wait", 0.6], ["shot", "08_menu_loading"],
	],
	# Every page of the title screen (run it with -- --lang=cs to see the Czech).
	"menupages": [
		["wait_menu"], ["wait", 2.5], ["shot", "m1_main"],
		["call_on", "_main_menu", "show_page", ["warden"]], ["wait", 0.4], ["shot", "m2_warden"],
		["call_on", "_main_menu", "show_page", ["newcamp"]], ["wait", 0.4], ["shot", "m4_newcamp"],
		["call_on", "_main_menu", "show_page", ["camps"]], ["wait", 0.4], ["shot", "m5_camps"],
		["call_on", "_main_menu", "show_page", ["load"]], ["wait", 0.4], ["shot", "m6_load"],
		["call_on", "_main_menu", "show_page", ["coop"]], ["wait", 0.4], ["shot", "m7_coop"],
		["call_on", "_main_menu", "show_page", ["options"]], ["wait", 0.4], ["shot", "m8_options"],
		["call_on", "_main_menu", "show_page", ["controls"]], ["wait", 0.4], ["shot", "m9_controls"],
		["call_on", "_main_menu", "show_page", ["main"]],
	],
	"pause": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 2.0],
		["call", "_open_pause_menu", []], ["wait", 0.5], ["shot", "50_pause"],
		["call_on", "_pause_menu", "_show", ["options"]], ["wait", 0.4], ["shot", "51_pause_options"],
		["call_on", "_pause_menu", "_show", ["main"]],
		["call", "_on_pause_save_requested", []], ["wait", 0.4], ["shot", "52_pause_saved"],
		["call", "_close_pause_menu", [true]], ["wait", 0.5], ["shot", "53_resumed"],
	],
	"gameover": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.5],
		["call", "_trigger_game_over", ["death"]], ["wait", 3.5], ["shot", "60_gameover"],
	],
	"crt": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0], ["shot", "70_crt_desktop"],
	],
	"upkeep": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["money", 5000], ["clear", 7, 3, 5, 5],
		["build", "toilet_block", 8, 5, 0], ["build", "shower_block", 10, 5, 0], ["build", "lamp_post", 9, 7, 0],
		["wait", 0.5],
		["condition", 8, 5, 0.3], ["break", 10, 5], ["condition", 9, 7, 0.65],
		["eval", "_maintenance.get_upkeep_snapshot()"], ["eval", "_maintenance._active"], ["eval", "CoreRoot.get_state().failures"],
		["player", 9, 2, 180.0], ["wait", 1.5], ["shot", "90_upkeep_signs"], ["eval", "_maintenance._markers"],
		["player", 8, 4, 180.0], ["wait", 1.0], ["shot", "91_upkeep_hint"],
		["press", "maintain"], ["wait", 0.8], ["shot", "92_upkeep_working"],
		["wait", 1.6], ["release", "maintain"], ["wait", 0.3], ["shot", "93_upkeep_done"],
		["hours", 12.0], ["player", 9, 2, 180.0], ["wait", 2.0], ["shot", "94_upkeep_night"],
	],
	"crtmap": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 20000],
		["clear", 2, 3, 5, 5], ["clear", 7, 3, 5, 5], ["clear", 12, 3, 5, 5], ["clear", 7, 8, 5, 5],
		["build", "path", 9, 3, 0], ["build", "path", 9, 4, 0], ["build", "path", 9, 5, 0], ["build", "path", 9, 6, 0], ["build", "path", 8, 4, 0], ["build", "path", 10, 4, 0],
		["build", "tent_1", 4, 5, 0], ["build", "tent_1", 5, 5, 0], ["build", "cabin_1", 12, 6, 0],
		["build", "toilet_block", 7, 7, 0], ["build", "bonfire", 10, 9, 0], ["build", "lamp_post", 10, 7, 0],
		["prep_all"], ["book", "Novak family", "quiet_guy", 2, 2], ["prep_all"], ["book", "Pepa", "drunk", 1, 2], ["prep_all"], ["book", "Kristyna", "cheap_chick", 1, 1],
		["timescale", 3.0], ["wait", 6.0], ["timescale", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 4.2], ["shot", "b0_crt_builder"],
		["eval", "_interior_manager._building_interior._crt_ui.is_desktop_ready()"],
		["wait", 1.5], ["shot", "b1_crt_builder_later"],
		["crt_screen", "b2_crt_screen"], ["timescale", 3.0], ["wait", 4.0], ["timescale", 1.0], ["crt_screen", "b3_crt_screen_later"],
	],
	"pipes": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["eval", "_sewer_pipe_minigame.set('debug_level', 3)"],
		["eval", "_sewer_pipe_minigame.open_repair(Vector2i(0, 25), 'sewer')"], ["wait", 0.8], ["shot", "c0_pipes_descend"], ["wait", 2.2], ["shot", "c0b_pipes_map_intro"], ["wait", 3.0], ["shot", "c0c_pipes_ladder"],
		["key", "W"], ["wait", 0.35], ["shot", "c1a_pipes_reach"], ["wait", 0.35], ["shot", "c1b_pipes_drag"], ["wait", 1.4], ["shot", "c1c_pipes_arrive"], ["wait", 0.4], ["shot", "c1d_pipes_teach"],
		["wait", 2.0], ["eval", "_sewer_pipe_minigame.debug_goto_junction()"], ["wait", 0.4], ["shot", "c1e_pipes_junction"], ["key", "D"], ["wait", 0.6], ["shot", "c2_pipes_look_right"], ["key", "A"], ["wait", 0.6], ["shot", "c2b_pipes_look_left"],
		["keyhold", "Tab", true], ["wait", 0.4], ["shot", "c3_pipes_map"], ["keyhold", "Tab", false],
		["eval", "_sewer_pipe_minigame.set('_look_side', 0)"], ["wait", 0.6],
		["eval", "_sewer_pipe_minigame._director._try_scene('eyes', _sewer_pipe_minigame._director._line_ahead())"], ["wait", 0.5], ["shot", "c4_pipes_eyes"],
		["eval", "_sewer_pipe_minigame._director.set('_scene', {})"],
		["eval", "_sewer_pipe_minigame._director._try_scene('stand', _sewer_pipe_minigame._director._line_ahead())"], ["wait", 0.5], ["shot", "c5_pipes_stand"],
		["wait", 1.2], ["shot", "c5b_pipes_burst"],
		["eval", "_sewer_pipe_minigame.splatter(4)"], ["wait", 0.3], ["shot", "c5c_pipes_splatter"], ["wait", 6.0],
		["eval", "_sewer_pipe_minigame.set('_at_leak', true)"], ["eval", "_sewer_pipe_minigame._repair.begin('bolts', 3)"], ["wait", 0.5], ["shot", "r1_bolts"], ["eval", "_sewer_pipe_minigame._repair.cancel()"],
		["eval", "_sewer_pipe_minigame._repair.begin('valve', 3)"], ["key", "A"], ["key", "D"], ["key", "A"], ["wait", 0.3], ["shot", "r2_valve"], ["eval", "_sewer_pipe_minigame._repair.cancel()"],
		["eval", "_sewer_pipe_minigame._repair.begin('tar', 3)"], ["wait", 0.3], ["shot", "r3_tar"], ["eval", "_sewer_pipe_minigame._repair.cancel()"],
		["eval", "_sewer_pipe_minigame._repair.begin('clog', 3)"], ["key", "E"], ["wait", 0.15], ["shot", "r4_clog"], ["eval", "_sewer_pipe_minigame._repair.cancel()"], ["eval", "_sewer_pipe_minigame.set('_at_leak', false)"],
		["eval", "_set_player_health(100)"], ["eval", "_sewer_pipe_minigame.debug_catch('rope')"], ["wait", 0.9], ["shot", "k1_rope_wrap"], ["wait", 1.0], ["shot", "k1b_rope_drag"], ["wait", 1.3], ["shot", "k1c_rope_belly"], ["wait", 1.0], ["shot", "k1d_rope_eat"], ["wait", 5.0],
		["eval", "_set_player_health(100)"], ["eval", "_sewer_pipe_minigame.debug_catch('ankle')"], ["wait", 1.0], ["shot", "k2_ankle_drag"], ["wait", 2.2], ["shot", "k2b_ankle_face"], ["wait", 4.0],
		["eval", "_set_player_health(100)"], ["eval", "_sewer_pipe_minigame.debug_catch('face')"], ["wait", 2.1], ["shot", "k3_face_open"], ["wait", 0.8], ["shot", "k3b_face_bite"], ["wait", 4.0],
		["eval", "_set_player_health(100)"], ["eval", "_sewer_pipe_minigame.debug_catch('flood')"], ["wait", 1.4], ["shot", "k4_flood"], ["wait", 5.0],
		["eval", "_set_player_health(100)"], ["eval", "_sewer_pipe_minigame.debug_catch('hand')"], ["wait", 0.3], ["shot", "k5_hand_snatch"], ["wait", 1.2], ["shot", "k5b_hand_eating"], ["wait", 1.6], ["shot", "k5c_hand_look"], ["wait", 5.0], ["shot", "k6_back_at_ladder"],
	],
	"testsilent": [
		["wait_menu"], ["call", "_on_menu_test_night", ["silent_man"]], ["wait", 9.0], ["eval", "_set_player_health(100)"],
		["player", 17, 16, 90.0], ["wait", 0.3], ["eval", "_enemy_brains.back().set('_resume_at', 0.0)"], ["eval", "_enemy_brains.back()._body.set('global_position', _player.global_position + _player.global_transform.basis.z * -6.0)"],
		["eval", "_enemy_brains.back()._set_tex(_enemy_brains.back()._look_for(6.0))"], ["look_at_enemy"], ["torch", true], ["wait", 0.3], ["shot", "s0_near"],
		["eval", "_enemy_brains.back()._driven_off()"], ["wait", 0.1], ["shot", "s1_lit_flinch"], ["wait", 0.5], ["shot", "s2_lit_backing"], ["wait", 1.0],
		["eval", "_set_player_health(100)"], ["eval", "_enemy_brains.back()._start_catch()"], ["eval", "_enemy_brains.back()._seq.merge({'kind': 'ear', 'kill': false}, true)"], ["wait", 0.5], ["shot", "k_ear_a"], ["wait", 0.6], ["shot", "k_ear_b"], ["wait", 2.8], ["eval", "_enemy_brains.back()._end_seq()"], ["eval", "_set_player_health(100)"], ["wait", 0.3],
		["eval", "_set_player_health(100)"], ["eval", "_enemy_brains.back()._start_catch()"], ["eval", "_enemy_brains.back()._seq.merge({'kind': 'above', 'kill': false}, true)"], ["wait", 0.5], ["shot", "k_above_a"], ["wait", 0.6], ["shot", "k_above_b"], ["wait", 2.8], ["eval", "_enemy_brains.back()._end_seq()"], ["eval", "_set_player_health(100)"], ["wait", 0.3],
		["eval", "_set_player_health(100)"], ["eval", "_enemy_brains.back()._start_catch()"], ["eval", "_enemy_brains.back()._seq.merge({'kind': 'turn', 'kill': false}, true)"], ["wait", 0.5], ["shot", "k_turn_a"], ["wait", 0.6], ["shot", "k_turn_b"], ["wait", 2.8], ["eval", "_enemy_brains.back()._end_seq()"], ["eval", "_set_player_health(100)"], ["wait", 0.3],
		["eval", "_set_player_health(100)"], ["eval", "_enemy_brains.back()._start_catch()"], ["eval", "_enemy_brains.back()._seq.merge({'kind': 'strangle', 'kill': true}, true)"], ["wait", 0.5], ["shot", "k_strangle_a"], ["wait", 0.6], ["shot", "k_strangle_b"], ["wait", 2.8], ["eval", "_enemy_brains.back()._end_seq()"], ["eval", "_set_player_health(100)"], ["wait", 0.3],
		["eval", "_set_player_health(100)"], ["eval", "_enemy_brains.back()._start_catch()"], ["eval", "_enemy_brains.back()._seq.merge({'kind': 'snap', 'kill': true}, true)"], ["wait", 0.5], ["shot", "k_snap_a"], ["wait", 0.6], ["shot", "k_snap_b"], ["wait", 2.8], ["eval", "_enemy_brains.back()._end_seq()"], ["eval", "_set_player_health(100)"], ["wait", 0.3],
		["eval", "_set_player_health(100)"], ["eval", "_enemy_brains.back()._start_catch()"], ["eval", "_enemy_brains.back()._seq.merge({'kind': 'bite', 'kill': true}, true)"], ["wait", 0.5], ["shot", "k_bite_a"], ["wait", 0.6], ["shot", "k_bite_b"], ["wait", 2.8], ["eval", "_enemy_brains.back()._end_seq()"], ["eval", "_set_player_health(100)"], ["wait", 0.3],
	],
	"testgirl": [
		["wait_menu"], ["call", "_on_menu_test_night", ["girl"]], ["wait", 9.0],
		["eval", "_enemy_brains.back()._night_entry"], ["gm", "get_liminal_forecast_data"],
		["shot", "t0_testnight_start"], ["look_at_enemy"], ["wait", 0.4], ["enemy_dist"], ["shot", "t1_girl_far"],
		["player", 17, 16, 90.0], ["wait", 0.3], ["eval", "_enemy_brains.back()._begin_loop()"], ["eval", "_enemy_brains.back().set('_behind_done', true)"], ["eval", "_enemy_brains.back()._body.set('global_position', _player.global_position + _player.global_transform.basis.z * -15.0)"],
		["eval", "_enemy_brains.back()._set_look(false, 15.0)"], ["eval", "_enemy_brains.back().set('_unseen_for', -30.0)"], ["look_at_enemy"], ["wait", 0.4], ["enemy_dist"], ["shot", "t1b_eyes_open_ground"],
		["eval", "_enemy_brains.back()._body.set('global_position', _player.global_position + _player.global_transform.basis.z * -32.0)"], ["eval", "_enemy_brains.back()._set_look(false, 32.0)"], ["eval", "_enemy_brains.back().set('_unseen_for', -30.0)"], ["wait", 0.4], ["shot", "t1c_eyeshine_far"],
		["enemy_ray"],
		["eval", "_enemy_brains.back()._body.set('global_position', _player.global_position + _player.global_transform.basis.z * -6.0)"],
		["eval", "_enemy_brains.back()._set_look(false, 6.0)"], ["look_at_enemy"], ["wait", 0.3], ["shot", "t2_girl_near"],
		["eval", "_set_player_health(100)"], ["eval", "_enemy_brains.back()._start_strike()"], ["wait", 0.3], ["shot", "t3_face"], ["wait", 0.35], ["shot", "t4_flip"], ["wait", 0.3], ["shot", "t5_jaw"],
		["wait", 2.5], ["shot", "t6_after"],
		["topdown", 11, 8, 30, 55], ["wait", 0.5], ["shot", "t7_camp_from_above"],
	],
	"girl": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["player", 12, 8, 0.0], ["hours", 14.0], ["wait", 3.0], ["eval", "_set_player_health(100)"],
		["call", "debug_spawn_enemy", ["girl", 3]], ["wait", 0.8], ["enemy_dist"], ["look_at_enemy"], ["wait", 0.5], ["shot", "g0_omen"],
		["eval", "_player.rotate_y(PI)"], ["wait", 8.0], ["look_at_enemy"], ["wait", 0.3], ["enemy_dist"], ["shot", "g1_closer"],
		["eval", "_player.rotate_y(PI)"], ["wait", 8.0], ["look_at_enemy"], ["wait", 0.3], ["enemy_dist"], ["shot", "g2_closer"],
		["eval", "_enemy_brains.back()._body.set('global_position', _player.global_position + _player.global_transform.basis.z * -4.5)"],
		["eval", "_enemy_brains.back()._set_look(false, 4.5)"], ["look_at_enemy"], ["wait", 0.3], ["shot", "g3_close"],
		["eval", "_enemy_brains.back().set('_stutter_next', 0.0)"], ["wait", 0.06], ["shot", "g4_stutter"], ["wait", 0.5],
		["eval", "_enemy_brains.back()._start_strike()"], ["wait", 0.05], ["shot", "g5_freeze"], ["wait", 0.14], ["shot", "g6_face"], ["wait", 0.18], ["shot", "g7_face_b"],
		["wait", 0.3], ["shot", "g8_hit"], ["wait", 1.2], ["shot", "g9_after"], ["wait", 3.0], ["shot", "g10_heel"],
	],
	"night": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["player", 12, 8, 0.0], ["hours", 13.0], ["wait", 3.0],
		["call", "debug_spawn_enemy", ["girl", 3]], ["wait", 1.0], ["enemy_dist"],
		["look_at_enemy"], ["wait", 0.6], ["shot", "a0_girl_far"], ["enemy_dist"],
		["eval", "_player.rotate_y(PI)"], ["wait", 9.0], ["look_at_enemy"], ["wait", 0.4], ["enemy_dist"], ["shot", "a1_girl_closer"],
		["call", "_stop_active_enemy_brain", []],
		["call", "debug_spawn_enemy", ["tourist", 3]], ["wait", 1.0], ["look_at_enemy"], ["enemy_dist"],
		["wait", 6.5], ["shot", "a2_tourist_1"], ["wait", 0.5], ["shot", "a3_tourist_2"], ["wait", 0.6], ["shot", "a4_tourist_3"],
		["call", "_stop_active_enemy_brain", []],
		["call", "debug_spawn_enemy", ["silent_man", 3]], ["wait", 6.0], ["shot", "a5_hatter"],
		["call", "_stop_active_enemy_brain", []],
		["player", 1, 1, 225.0], ["call", "debug_spawn_enemy", ["stalker", 3]], ["wait", 1.0], ["look_at_enemy"], ["enemy_dist"], ["wait", 0.5], ["shot", "a6_stalker"],
		["wait", 5.0], ["look_at_enemy"], ["enemy_dist"], ["shot", "a7_stalker_close"],
	],
	"night2": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["player", 12, 8, 0.0], ["hours", 13.0], ["wait", 3.0],
		["call", "debug_spawn_enemy", ["tourist", 3]],
		["until", "_enemy_brains[0]._phase == 1", 20.0], ["look_at_enemy"], ["wait", 1.2], ["shot", "n0_photo_framing"],
		["eval", "_player.rotate_y(PI)"], ["until", "_enemy_brains[0]._flash_t > 0.2", 10.0], ["shot", "n1_photo_flash_behind"],
		["eval", "_enemy_brains[0].get_debug_snapshot()"],
		["call", "_stop_active_enemy_brain", []],
		["call", "debug_spawn_enemy", ["silent_man", 3]], ["until", "_enemy_brains[0]._dist < 8.0", 40.0],
		["eval", "_enemy_brains[0].get_debug_snapshot()"], ["look_at_enemy"], ["wait", 0.2], ["shot", "n2_hatter_in_light"],
		["eval", "_enemy_brains[0].get_debug_snapshot()"],
	],
	"night3": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["call_on", "_interior_manager", "close_main_interior_if_open", []],
		["player", 12, 8, 0.0], ["hours", 18.0], ["wait", 3.0],
		["call", "debug_spawn_enemy", ["whistler", 3]], ["wait", 6.0], ["eval", "[_enemy_brains[0]._source, _enemy_brains[0]._lured]"],
		["eval", "_enemy_brains[0].set('_lured', 99.0)"], ["wait", 0.5], ["shot", "w0_whistler_behind"], ["eval", "[_enemy_brains[0]._strike_at, _enemy_brains[0]._elapsed, _enemy_brains[0]._resting_until, _enemy_brains[0]._lamp_light_at(_player.global_position), _enemy_brains[0]._is_ready()]"], ["wait", 1.5], ["eval", "_player_health"],
		["call", "_stop_active_enemy_brain", []],
		["call", "debug_spawn_enemy", ["child", 3]], ["wait", 1.0], ["look_at_enemy"], ["enemy_dist"], ["wait", 0.3], ["shot", "w1_child_far"],
		["wait", 1.5], ["look_at_enemy"], ["enemy_dist"], ["shot", "w2_child_running"],
		["call", "_stop_active_enemy_brain", []],
		["call", "debug_spawn_enemy", ["basket", 3]], ["wait", 1.5], ["look_at_enemy"], ["enemy_dist"], ["wait", 0.3], ["shot", "w3_basket"],
		["eval", "_time_of_day_hours"],
	],
	"breaker": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["call_on", "_interior_manager", "close_main_interior_if_open", []],
		["money", 5000], ["clear", 16, 3, 3, 3], ["build", "lamp_post", 17, 4, 0], ["build", "lamp_post", 17, 20, 0],
		["hours", 12.5], ["wait", 2.0], ["player", 15, 5, 0.0], ["eval", "_player.rotate_y(PI)"], ["wait", 1.0], ["shot", "b0_lamps_on"],
		["eval", "_night_jobs._jobs.map(func(j): return [j.kind, j.at])"],
		["eval", "_night_jobs.set('breaker_tripped', true)"], ["eval", "_night_jobs.changed.emit()"], ["wait", 1.0], ["shot", "b1_power_out"],
		["eval", "_breaker_panel.open(1)"], ["wait", 0.6], ["shot", "b2_board"],
		["eval", "_breaker_panel.set('_main_on', true)"], ["wait", 0.5], ["shot", "b3_tripped"],
		["eval", "_breaker_panel._up.fill(false)"], ["eval", "_breaker_panel.set('_main_on', true)"],
		["eval", "_breaker_panel._up.fill(true)"], ["eval", "_breaker_panel._up.set(1, false)"], ["wait", 1.8], ["shot", "b4_fixed"],
		["wait", 2.0], ["shot", "b5_half_lamps"],
	],
	"senses": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 4.0],
		["eval", "[get_tree().root.find_child('RadioOutdoor', true, false).playing, snappedf(get_tree().root.find_child('RadioOutdoor', true, false).volume_db, 0.1), get_tree().root.find_child('RadioOutdoor', true, false).global_position.distance_to(_player.global_position), get_tree().root.find_child('RadioPlayer', true, false).volume_db]"],
		["hours", 13.0], ["wait", 2.0],
		["player", 1, 1, 225.0], ["call", "debug_spawn_enemy", ["girl", 3]], ["wait", 1.0],
		["look_at_enemy"], ["eval", "_player.rotate_y(deg_to_rad(120))"], ["wait", 1.2], ["enemy_dist"],
		["eval", "[_senses.gaze, snappedf(_senses.hush, 0.01), snappedf(_senses.fear, 0.01), _senses.nearest]"],
		["shot", "s0_face_glances"],
		["look_at_enemy"], ["wait", 1.5],
		["eval", "[_senses.gaze, snappedf(_senses.hush, 0.01), snappedf(_senses.fear, 0.01)]"],
		["shot", "s1_face_sees_it"],
		["call", "_stop_active_enemy_brain", []],
		["money", 5000], ["clear", 7, 3, 5, 5], ["build", "tent_1", 8, 5, 0], ["prep_all"], ["book", "Pepa", "drunk", 1, 3], ["wait", 0.5],
		["call", "debug_spawn_enemy", ["girl", 3]], ["wait", 1.0],
		["look_at_enemy"], ["eval", "_player.rotate_y(deg_to_rad(-120))"], ["wait", 1.2],
		["eval", "[_senses.gaze, snappedf(_senses.fear, 0.01)]"],
		["shot", "s2_guest_face_glances"],
	],
	"uncanny": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["money", 5000], ["clear", 7, 3, 5, 5], ["build", "tent_1", 8, 5, 0], ["build", "tent_1", 10, 5, 0],
		["prep_all"], ["book", "Pepa", "drunk", 1, 4], ["book", "Mirek", "quiet_guy", 1, 4], ["wait", 0.5],
		["hours", 33.0], ["wait", 1.0], ["eval", "[_day_index, _time_of_day_hours]"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('guestrack')"],
		["eval", "_interior_manager._building_interior._crt_ui._open_guestrack_app()"], ["wait", 2.0],
		["crt_screen", "u0_guestrack"],
		["eval", "_interior_manager._building_interior._crt_ui._open_email_app()"], ["wait", 1.5],
		["crt_screen", "u1_mail"],
	],
	# Builder at night: open, looking only (playtest 13. 11.).
	"buildernight": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 3000], ["clear", 7, 3, 5, 5], ["build", "tent_1", 8, 5, 0], ["build", "path", 9, 4, 0],
		["eval", "debug_jump_to(1, 22.0)"], ["wait", 1.5],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 2.0],
		["wait", 6.0], ["crt_screen", "bn0_builder_night"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._select('demolish')"],
		["eval", "[_interior_manager._building_interior._crt_ui.app_of('builder')._module._selected, _interior_manager._building_interior._crt_ui.app_of('builder')._module._night_view]"],
		["crt_screen", "bn1_tool_refused"],
	],
	"builder98": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 3000], ["clear", 7, 3, 5, 5], ["clear", 12, 8, 4, 4],
		["build", "path", 9, 3, 0], ["build", "path", 9, 4, 0], ["build", "path", 9, 5, 0], ["build", "path", 9, 6, 0], ["build", "path", 8, 4, 0], ["build", "path", 10, 4, 0],
		["build", "tent_1", 8, 5, 0], ["build", "cabin_1", 10, 6, 0], ["build", "bonfire", 12, 8, 0], ["build", "lamp_post", 10, 5, 0], ["build", "pub", 13, 10, 0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._open_category('housing')"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._select('cabin_1')"], ["wait", 0.3],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.apply_zoom_step(1)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.apply_zoom_step(1)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.apply_zoom_step(1)"],
		["wait", 0.5], ["crt_screen", "c0_builder_catalogue"],
		["build", "tent_1", 7, 7, 0], ["wait", 0.12], ["crt_screen", "c1_builder_dropin"], ["wait", 0.35], ["crt_screen", "c2_builder_pop"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._open_category('fun')"], ["wait", 0.3], ["crt_screen", "c3_builder_fun"],
		["hours", 9.4], ["wait", 1.5], ["crt_screen", "c4_builder_dusk"],
	],
	# The god cursor as a solid, seen from off in the camp (its build staged by force).
	"godlook": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["money", 9000], ["clear", 9, 4, 6, 6], ["wait", 1.0],
		["eval", "_god_cursor.set('debug_force', true)"],
		["build", "cabin_1", 11, 6, 0], ["wait", 1.6],
		["topdown", 4, 16, 12, 18], ["eval", "debug_camera.look_at(_god_cursor.get('_pos') + Vector3(0, -12, 0), Vector3(0, 1, 0))"], ["wait", 0.2], ["shot", "k0_side"], ["wait", 0.5],
		["eval", "debug_camera.look_at(_god_cursor.get('_pos') + Vector3(0, -12, 0), Vector3(0, 1, 0))"], ["shot", "k1_side"],
		["build", "pub", 9, 4, 0], ["wait", 1.4], ["topdown", 22, 18, 10, 22], ["eval", "debug_camera.look_at(_god_cursor.get('_pos') + Vector3(0, -12, 0), Vector3(0, 1, 0))"], ["wait", 0.2], ["shot", "k2_other"], ["wait", 0.6],
		["eval", "debug_camera.look_at(_god_cursor.get('_pos') + Vector3(0, -12, 0), Vector3(0, 1, 0))"], ["shot", "k3_other"],
		["topdown", 10, 5, 75, 60], ["wait", 0.3], ["shot", "k4_above"],
	],
	# The PC's fixes: Builder's first open (warmed during the boot), its Help menu inside the
	# monitor, the program down to its taskbar button and back.
	"pcfix": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.set_meta('builder_nagged', true)"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 3.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.find_children('*', 'MenuButton', true, false)[2].show_popup()"], ["wait", 0.4], ["crt_screen", "f0_help_menu"], ["shot", "f0b_help_menu_room"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.find_children('*', 'MenuButton', true, false)[2].get_popup().hide()"],
		["eval", "_interior_manager._building_interior._crt_ui._minimize_on(0)"], ["wait", 0.15], ["crt_screen", "f1_minimizing"], ["wait", 0.6], ["crt_screen", "f2_desktop"],
		["eval", "_interior_manager._building_interior._crt_ui._select_tab_on('builder', 0)"], ["wait", 0.6], ["crt_screen", "f3_back"],
	],
	# The camera with legs (WASD) and E at the desk; the 3D view free over the whole map.
	"walkcam": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.set_meta('builder_nagged', true)"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 3.0],
		["eval", "[_interior_manager._building_interior._crt_ui.app_of('builder')._module.walk_keys(), _interior_manager._building_interior._crt_keys_taken()]"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._walk_btn.set_pressed(true)"], ["wait", 0.3], ["crt_screen", "w0_walk_on"],
		["eval", "[_interior_manager._building_interior._crt_ui.app_of('builder')._module.walk_on, _interior_manager._building_interior._crt_ui.app_of('builder')._module.walk_keys(), _interior_manager._building_interior._crt_keys_taken(), _interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.wasd]"],
		["eval", "_interior_manager._building_interior._crt_turn(1)"], ["wait", 0.8], ["eval", "[_interior_manager._building_interior._crt_ui.app_of('builder')._module.walk_keys(), _interior_manager._building_interior._crt_keys_taken(), _interior_manager._building_interior._crt_look]"],
		["eval", "_interior_manager._building_interior._crt_turn(0)"], ["wait", 0.8], ["eval", "[_interior_manager._building_interior._crt_ui.app_of('builder')._module.walk_keys(), _interior_manager._building_interior._crt_keys_taken(), _interior_manager._building_interior._crt_look]"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.toggle_3d()"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('_ft', Vector3(2600, 0, -120))"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('_dist_t', 420.0)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('_pitch_t', 0.45)"], ["wait", 6.0],
		["crt_screen", "w1_masts"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.get('_f')"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('_dist_t', 1500.0)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('_pitch_t', 0.9)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('_ft', Vector3(900, 0, 0))"], ["wait", 6.0], ["crt_screen", "w2_whole_map"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._walk_btn.set_pressed(false)"], ["eval", "[_interior_manager._building_interior._crt_ui.app_of('builder')._module.walk_on, _interior_manager._building_interior._crt_keys_taken()]"],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.5], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.walk_on"],
	],
	# Builds while Builder shows the 3D view: they must be there at once.
	"b3dlive": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 9000], ["clear", 7, 2, 8, 8],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.set_meta('builder_nagged', true)"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 3.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.toggle_3d()"], ["wait", 2.0], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.center_on(Vector2(10, 5))"], ["wait", 1.2],
		["crt_screen", "l0_empty"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel._send_build_request('cabin_1', Vector2i(8, 3), 0)"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel._send_build_request('tent_1', Vector2i(11, 4), 0)"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel._send_build_request('path', Vector2i(10, 6), 0)"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel._send_build_request('path', Vector2i(11, 6), 0)"],
		["wait", 0.3], ["crt_screen", "l1_just_built"],
		["eval", "[_god_cursor.busy(), _god_cursor._hidden.size(), grid_manager.get_tile(Vector2i(8, 3)).occupant.find_children('*', 'MeshInstance3D', true, false)[0].layers]"],
		["wait", 1.2], ["crt_screen", "l1b_falling_outside"], ["eval", "[_god_cursor.busy(), _god_cursor._job.get('kind', ''), _god_cursor._job.get('phase', '')]"],
		["wait", 3.0], ["crt_screen", "l2_after_3s"],
		["eval", "[building_manager.get_node('Structures').get_child_count(), grid_manager.get_tile(Vector2i(8, 3)).occupant, grid_manager.get_tile(Vector2i(11, 4)).occupant]"],
		["eval", "[grid_manager.get_tile(Vector2i(8, 3)).occupant.visible, grid_manager.get_tile(Vector2i(8, 3)).occupant.is_visible_in_tree(), grid_manager.get_tile(Vector2i(8, 3)).occupant.global_position, grid_manager.get_tile(Vector2i(8, 3)).occupant.get_world_3d() == _world_3d.get_world_3d()]"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d._vp.world_3d == _world_3d.get_world_3d()"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.toggle_3d() if false else 0"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0], ["topdown", 10, 4, 30, 60], ["wait", 0.6], ["shot", "l3_world_above"],
	],
	# Paths joined (path_tiles.gd): a 2x4 yard, a road off it with a turn, a stub, one alone;
	# the camp from above, Builder's 2D map, its 3D view.
	"pathyard": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 9000], ["clear", 7, 2, 8, 8],
		["build", "path", 8, 3, 0], ["build", "path", 8, 4, 0], ["build", "path", 8, 5, 0], ["build", "path", 8, 6, 0], ["build", "path", 9, 3, 0], ["build", "path", 9, 4, 0], ["build", "path", 9, 5, 0], ["build", "path", 9, 6, 0], ["build", "path", 10, 5, 0], ["build", "path", 11, 5, 0], ["build", "path", 12, 5, 0], ["build", "path", 13, 5, 0], ["build", "path", 13, 6, 0], ["build", "path", 13, 7, 0], ["build", "path", 12, 7, 0], ["build", "path", 11, 8, 0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["topdown", 10, 5, 26, 70], ["wait", 0.6], ["shot", "p0_camp_above"],
		["topdown", 10, 5, 60, 55], ["wait", 0.6], ["shot", "p1_camp_wide"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.set_meta('builder_nagged', true)"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 3.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.debug_center_on(Vector2i(10, 5))"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.apply_zoom_step(1)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.apply_zoom_step(1)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.apply_zoom_step(1)"], ["wait", 1.0],
		["crt_screen", "p2_builder_2d"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.toggle_3d()"], ["wait", 2.0], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.center_on(Vector2(10, 5))"], ["wait", 1.2], ["crt_screen", "p3_builder_3d"],
	],
	# Builder's hidden 3D view (the grip in the status bar's corner): in, a ghost, a row,
	# the overlay, turned, the bulldozer's box, out.
	"builder3d": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 6000], ["clear", 7, 3, 5, 5], ["clear", 12, 8, 4, 4],
		["build", "path", 9, 3, 0], ["build", "path", 9, 4, 0], ["build", "path", 9, 5, 0], ["build", "path", 9, 6, 0], ["build", "path", 8, 4, 0], ["build", "path", 10, 4, 0],
		["build", "tent_1", 8, 5, 0], ["build", "cabin_1", 10, 6, 0], ["build", "bonfire", 12, 8, 0], ["build", "lamp_post", 10, 5, 0], ["build", "pub", 13, 10, 0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.set_meta('builder_nagged', true)"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 3.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._ensure_sw()"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._sw.set('registered', true)"],
		["crt_screen", "e0_2d"], ["eval", "debug_perf()"], ["wait", 2.0], ["eval", "debug_perf()"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.toggle_3d()"], ["wait", 0.25], ["crt_screen", "e1_coming_in"], ["wait", 0.5], ["crt_screen", "e2_coming_in"], ["wait", 1.0],
		["crt_screen", "e3_landed"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('fog_k', 0.0)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('_env_t', 0.0)"], ["wait", 0.3], ["crt_screen", "e3b_nofog"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('fog_k', 0.12)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.set('_env_t', 0.0)"], ["wait", 0.3], ["crt_screen", "e3c_fog12"],
		["eval", "[_world_3d.get_world_3d().environment, world_environment.environment.fog_density, world_environment.environment.fog_enabled, world_environment.environment.fog_light_color, world_environment.environment.ambient_light_energy, world_environment.environment.fog_mode]"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.center_on(Vector2(10, 7))"], ["wait", 1.0], ["crt_screen", "e4_centred"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._open_category('housing')"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._select('cabin_1')"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.set('_ghost_locked', true)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.set('_ghost_coord', Vector2i(11, 3))"], ["wait", 0.6],
		["crt_screen", "e5_ghost"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.set('_ghost_coord', Vector2i(10, 6))"], ["wait", 0.4], ["crt_screen", "e6_ghost_blocked"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._select('lamp_post')"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.set('_ghost_locked', true)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.set('_ghost_coord', Vector2i(11, 4))"], ["wait", 0.5], ["crt_screen", "e7_lamp"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._select('')"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._open_category('')"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._set_overlay('rooms')"], ["wait", 1.3], ["crt_screen", "e8_overlay"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._set_overlay('')"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.turn_view(1)"], ["wait", 1.2], ["crt_screen", "e9_turned"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.zoom_step(1, _interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.size * 0.5)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.map3d.zoom_step(1, _interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.size * 0.5)"], ["wait", 1.0], ["crt_screen", "e10_near"],
		["build", "tent_1", 11, 3, 0], ["wait", 0.3], ["crt_screen", "e11_rising"], ["wait", 2.0], ["eval", "debug_perf()"], ["wait", 2.0], ["eval", "debug_perf()"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._select('demolish')"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.set('_demolish_selection_active', true)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.set('_demolish_selection_rect', Rect2i(7, 4, 4, 3))"], ["wait", 0.4], ["crt_screen", "e12_bulldozer"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._select('')"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.toggle_3d()"], ["wait", 0.5], ["crt_screen", "e13_going_out"], ["wait", 1.2], ["crt_screen", "e14_back_2d"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.toggle_3d()"], ["wait", 2.0], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._menu('Exit')"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 3.5], ["crt_screen", "e15_reopened_3d"],
	],
	# Help > Register... once the key's mail has come: the key filled in, one OK.
	"b98reg": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "builder"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder') != null"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._ensure_sw()"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._sw.order(0)"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._register_dialog()"], ["wait", 0.6],
		["crt_screen", "g0_register_filled"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._sw.registered"],
	],
	"pathlamp": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["money", 3000], ["clear", 13, 3, 3, 6], ["wait", 0.5],
		["build", "path", 14, 3, 0], ["build", "path", 14, 4, 0], ["build", "path", 14, 5, 0], ["build", "path", 14, 6, 0], ["build", "path", 14, 7, 0],
		["build", "lamp_post", 14, 4, 0], ["build", "lamp_post", 14, 6, 0], ["wait", 0.5],
		["eval", "_count_lamps_debug()"], ["eval", "_cell_debug(14, 6)"], ["eval", "_cell_debug(14, 5)"],
		["player", 14, 9, 0.0], ["wait", 1.0], ["shot", "l0_day"],
		["hours", 12.0], ["wait", 2.0], ["player", 14, 9, 0.0], ["wait", 1.0], ["shot", "l1_night"],
	],
	"guestrack": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 5000], ["clear", 7, 3, 6, 5], ["wait", 0.5],
		["build", "tent_1", 8, 5, 0], ["build", "tent_1", 10, 5, 0], ["build", "cabin_1", 8, 7, 0], ["build", "toilet_block", 11, 7, 0], ["wait", 0.5],
		["prep_all"], ["book", "Pepa Novak", "drunk", 1, 3, 0], ["book", "Mirek", "quiet_guy", 2, 2, 0], ["book", "Kristyna", "cheap_chick", 1, 1, 70],
		["hours", 3.0], ["wait", 2.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('guestrack')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('guestrack') != null"], ["wait", 2.5],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('guestrack')._guests.get_root().get_first_child().select(0)"], ["wait", 0.4],
		["crt_screen", "r0_guests"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('guestrack')._tabs.set_current_tab(1)"], ["wait", 0.5], ["crt_screen", "r1_arrivals"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('guestrack')._tabs.set_current_tab(2)"], ["wait", 0.5], ["crt_screen", "r2_rooms"],
	],
	"look": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._tent_interior.open_tent(1)"], ["wait", 1.2], ["shot", "tent_interior_0_center"], ["eval", "_interior_manager._tent_interior._catalog_screen_rect()"],
		["eval", "_interior_manager._tent_interior._look.set('yaw_deg', 48)"], ["eval", "_interior_manager._tent_interior._look.set('pitch_deg', 0)"], ["wait", 0.8], ["shot", "tent_interior_1_left"], ["eval", "_interior_manager._tent_interior._catalog_screen_rect()"],
		["eval", "_interior_manager._tent_interior._look.set('yaw_deg', -48)"], ["eval", "_interior_manager._tent_interior._look.set('pitch_deg', 0)"], ["wait", 0.8], ["shot", "tent_interior_2_right"],
		["eval", "_interior_manager._tent_interior._look.set('yaw_deg', 0)"], ["eval", "_interior_manager._tent_interior._look.set('pitch_deg', 16)"], ["wait", 0.8], ["shot", "tent_interior_3_up"],
		["eval", "_interior_manager._tent_interior._look.set('yaw_deg', 0)"], ["eval", "_interior_manager._tent_interior._look.set('pitch_deg', -30)"], ["wait", 0.8], ["shot", "tent_interior_4_down"],
		["eval", "_interior_manager._tent_interior._look.set('yaw_deg', 48)"], ["eval", "_interior_manager._tent_interior._look.set('pitch_deg', -30)"], ["wait", 0.8], ["shot", "tent_interior_5_left_down"],
		["eval", "_interior_manager._tent_interior.close_tent()"], ["wait", 0.5],
		["eval", "_interior_manager._cabin_interior.open_cabin(1)"], ["wait", 1.2], ["shot", "cabin_interior_0_center"], ["eval", "_interior_manager._cabin_interior._catalog_screen_rect()"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 72)"], ["eval", "_interior_manager._cabin_interior._look.set('pitch_deg', 0)"], ["wait", 0.8], ["shot", "cabin_interior_1_left"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', -72)"], ["eval", "_interior_manager._cabin_interior._look.set('pitch_deg', 0)"], ["wait", 0.8], ["shot", "cabin_interior_2_right"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 0)"], ["eval", "_interior_manager._cabin_interior._look.set('pitch_deg', 20)"], ["wait", 0.8], ["shot", "cabin_interior_3_up"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 0)"], ["eval", "_interior_manager._cabin_interior._look.set('pitch_deg', -30)"], ["wait", 0.8], ["shot", "cabin_interior_4_down"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 72)"], ["eval", "_interior_manager._cabin_interior._look.set('pitch_deg', -30)"], ["wait", 0.8], ["shot", "cabin_interior_5_left_down"],
		["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 0.5],
		["eval", "_interior_manager._use_service_room('toilet_block')"], ["eval", "_interior_manager._service_interior.open_service('toilet_block')"], ["wait", 1.2], ["shot", "service_interior_0_center"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', 65)"], ["eval", "_interior_manager._service_interior._look.set('pitch_deg', 0)"], ["wait", 0.8], ["shot", "service_interior_1_left"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', -65)"], ["eval", "_interior_manager._service_interior._look.set('pitch_deg', 0)"], ["wait", 0.8], ["shot", "service_interior_2_right"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', 0)"], ["eval", "_interior_manager._service_interior._look.set('pitch_deg', 20)"], ["wait", 0.8], ["shot", "service_interior_3_up"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', 0)"], ["eval", "_interior_manager._service_interior._look.set('pitch_deg', -30)"], ["wait", 0.8], ["shot", "service_interior_4_down"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', 65)"], ["eval", "_interior_manager._service_interior._look.set('pitch_deg', -30)"], ["wait", 0.8], ["shot", "service_interior_5_left_down"],
		["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.open_interior()"], ["wait", 1.2], ["shot", "building_interior_0_center"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 70)"], ["eval", "_interior_manager._building_interior._look.set('pitch_deg', 0)"], ["wait", 0.8], ["shot", "building_interior_1_left"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -70)"], ["eval", "_interior_manager._building_interior._look.set('pitch_deg', 0)"], ["wait", 0.8], ["shot", "building_interior_2_right"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 0)"], ["eval", "_interior_manager._building_interior._look.set('pitch_deg', 22)"], ["wait", 0.8], ["shot", "building_interior_3_up"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 0)"], ["eval", "_interior_manager._building_interior._look.set('pitch_deg', -30)"], ["wait", 0.8], ["shot", "building_interior_4_down"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 70)"], ["eval", "_interior_manager._building_interior._look.set('pitch_deg', -30)"], ["wait", 0.8], ["shot", "building_interior_5_left_down"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.5],
	],
	"gate": [
		["auto_checkin", false],
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["eval", "[grid_manager.grid_width, get_tree().get_first_node_in_group('camp_gate').gap_center_x]"],
		["money", 5000], ["clear", 16, 3, 3, 3], ["build", "tent_1", 17, 4, 0], ["build", "tent_1", 18, 4, 0], ["build", "tent_1", 17, 5, 0], ["wait", 0.5],
		["book", "Pepa", "drunk", 1, 2, 0], ["book", "Mirek", "quiet_guy", 1, 1, 0], ["book", "Kristyna", "cheap_chick", 1, 1, 50], ["hours", 0.1], ["wait", 1.0],
		["player", 15, 3, 0.0], ["wait", 1.0], ["shot", "g0_from_camp"],
		["player", 15, -4, 180.0], ["wait", 1.0], ["shot", "g1_from_road"],
		["player", 14, -3, 170.0], ["wait", 0.6], ["shot", "g1b_sign"],
		["player", 16, -4, 135.0], ["wait", 1.0], ["shot", "g2_booth"],
		["player", 15, 1, 180.0], ["wait", 1.0], ["shot", "g2b_checkin_hint"], ["eval", "_find_guest_in_view()"],
		["prep_all"], ["hours", 0.05], ["checkin"], ["player", 14, -3, 160.0], ["wait", 2.2], ["shot", "g3_barrier_up"],
		["wait", 7.0], ["shot", "g4_barrier_down"],
		["hours", 12.0], ["wait", 2.0], ["player", 15, -4, 180.0], ["wait", 1.0], ["shot", "g5_gate_night"], ["eval", "[get_tree().get_first_node_in_group('camp_gate')._booth_light.visible, _time_state, _time_of_day_hours]"],
	],
	"builderperf": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 20.0],
		["eval", "debug_perf()"], ["wait", 2.0], ["eval", "debug_perf()"],
		["money", 9000], ["clear", 8, 5, 8, 6], ["build", "tent_1", 9, 6, 0], ["build", "cabin_1", 11, 6, 0], ["build", "toilet_block", 12, 8, 0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 3.0], ["shot", "b0_builder"],
		["eval", "debug_perf()"], ["wait", 2.0], ["eval", "debug_perf()"],
	],
	"saver": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 20.0],
		["eval", "[_interior_manager._building_interior.is_crt_view_active(), _interior_manager._building_interior._crt_ui.extras().saver_wait, _interior_manager._building_interior._crt_ui.extras().is_saving()]"],
		["eval", "_interior_manager._building_interior._crt_ui.extras().set('saver_wait', 2.0)"], ["wait", 3.0], ["eval", "_interior_manager._building_interior._crt_ui.extras().is_saving()"], ["shot", "s0_saving_at_desk"],
		["eval", "debug_input('move')"], ["wait", 0.3], ["eval", "_interior_manager._building_interior._crt_ui.extras().is_saving()"], ["shot", "s1_after_move"],
		["wait", 3.0], ["eval", "debug_input('click')"], ["wait", 0.3], ["eval", "_interior_manager._building_interior._crt_ui.extras().is_saving()"],
		["wait", 3.0], ["eval", "debug_input('key')"], ["wait", 0.3], ["eval", "_interior_manager._building_interior._crt_ui.extras().is_saving()"],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 3.5], ["eval", "_interior_manager._building_interior._crt_ui.extras().is_saving()"], ["shot", "s2_room_saving"],
		["eval", "_interior_manager._building_interior.enter_crt_view()"], ["wait", 1.5], ["eval", "_interior_manager._building_interior._crt_ui.extras().is_saving()"], ["shot", "s3_sat_down"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 3.5], ["eval", "_interior_manager._building_interior._crt_ui.extras().is_saving()"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('main_building'))"], ["wait", 2.0], ["eval", "[_interior_manager._building_interior._crt_ui.extras().is_saving(), _interior_manager._building_interior.is_crt_view_active()]"], ["shot", "s4_back_in"],
		["eval", "debug_input('move')"], ["wait", 0.3], ["eval", "_interior_manager._building_interior._crt_ui.extras().is_saving()"],
	],
	"window": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["money", 9000], ["clear", 9, 5, 8, 6], ["build", "tent_1", 12, 7, 0], ["build", "cabin_1", 14, 8, 0], ["build", "toilet_block", 11, 9, 0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 2.0], ["shot", "v0_counter"],
		["eval", "[_interior_manager._building_interior._window_cam.global_position, -_interior_manager._building_interior._window_cam.global_transform.basis.z, debug_structure_of_type('main_building').global_position, get_reception_door_position(), _interior_manager._building_interior._portal_xform]"],
		["eval", "_interior_manager._building_interior._window_vp.get_texture().get_image().save_png('C:/Users/arnold/AppData/Local/Temp/sc/win/portal.png')"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 25.0)"], ["wait", 1.0], ["shot", "v1_lean_left"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -25.0)"], ["wait", 1.0], ["shot", "v2_lean_right"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 0.0)"], ["eval", "debug_jump_to(1, 19.6)"], ["wait", 2.5], ["shot", "v3_evening"],
	],
	"hots": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4],
		["eval", "[_interior_manager._building_interior.debug_hit_at(Vector3(1.1, 1.03, 0.32)), _interior_manager._building_interior.debug_hit_at(Vector3(0.98, 1.06, 0.02))]"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -80.0)"], ["wait", 0.9], ["eval", "_interior_manager._building_interior.debug_hit_at(Vector3(2.4, 1.5, -0.45))"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 80.0)"], ["wait", 0.9], ["eval", "_interior_manager._building_interior.debug_hit_at(Vector3(-2.45, 1.2, 1.28))"],
	],
	"checkin": [
		["auto_checkin", false],
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4], ["shot", "k0_counter"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 62.0)"], ["wait", 0.9], ["shot", "k1_pc"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -84.0)"], ["wait", 0.9], ["shot", "k2_keys"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 0.0)"], ["wait", 0.5],
		["money", 9000], ["clear", 8, 5, 6, 5], ["build", "tent_1", 9, 6, 0], ["build", "cabin_1", 11, 6, 0], ["prep_all"],
		["book", "Pepa", "drunk", 1, 2, 0], ["book", "Mirek", "quiet_guy", 2, 1, 0], ["hours", 0.05], ["eval", "debug_arrivals()"], ["hours", 1.6], ["eval", "debug_arrivals()"], ["wait", 20.0],
		["shot", "k3_guest_at_counter"],
		["eval", "_interior_manager._building_interior.open_checkin_desk()"], ["wait", 2.2], ["shot", "k4_desk"],
		["eval", "_interior_manager._building_interior._desk_room.desk.debug_do('wrong_key')"], ["wait", 1.2], ["shot", "k5_wrong_key"],
		["eval", "_interior_manager._building_interior._desk_room.desk.debug_do('write')"], ["wait", 1.4], ["eval", "_interior_manager._building_interior._desk_room.desk.debug_do('key')"], ["wait", 0.6],
		["eval", "_interior_manager._building_interior._desk_room.desk.debug_do('stamp_in')"], ["wait", 0.4], ["shot", "k6_stamped"],
		["eval", "_interior_manager._building_interior._desk_room.desk.debug_do('give')"], ["wait", 0.5], ["shot", "k7_leaving"], ["wait", 2.4], ["shot", "k8_next"],
		["eval", "debug_arrivals()"],
		["eval", "_interior_manager._building_interior._desk_room.desk.export_state()"],
	],
	# The configuration in tabs (playtest 24. 11., P2): the title's printouts sheet by sheet,
	# then the pause menu's plate tab by tab.
	"settings_tabs": [
		["wait_menu"], ["call_on", "_main_menu", "show_page", ["options"]], ["wait", 0.8], ["shot", "st0_title_video"],
		["eval", "[_main_menu._pages['options'].click('tape:audio'), _main_menu._pages['options'].desk.redraw()]"], ["wait", 0.5], ["shot", "st1_title_audio"],
		["eval", "[_main_menu._pages['options'].click('tape:controls'), _main_menu._pages['options'].desk.redraw()]"], ["wait", 0.5], ["shot", "st2_title_controls"],
		["eval", "[_main_menu._pages['options'].click('tape:game'), _main_menu._pages['options'].desk.redraw()]"], ["wait", 0.5], ["shot", "st3_title_game"],
		["call_on", "_main_menu", "show_page", ["main"]], ["wait", 0.4],
		["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.5],
		["call", "_open_pause_menu", []], ["wait", 0.5], ["call_on", "_pause_menu", "_show", ["options"]], ["wait", 0.5], ["shot", "st4_pause_video"],
		["eval", "_pause_menu._options._open_tab('audio')"], ["wait", 0.4], ["shot", "st5_pause_audio"],
		["eval", "_pause_menu._options._open_tab('controls')"], ["wait", 0.4], ["shot", "st6_pause_controls"],
		["eval", "_pause_menu._options._open_tab('game')"], ["wait", 0.4], ["shot", "st7_pause_game"],
		["eval", "['CHANNELS', get_node('/root/GameSettings').get_channel_volume('music'), get_node('/root/GameSettings').get_channel_volume('sfx'), get_node('/root/GameSettings').get_channel_volume('voices')]"],
	],
	# The torch's light at night (playtest 24. 11., P5): out of the office's front door with
	# its lights off, at its front (the same place every game), the old beam (a plain spot)
	# and the new (torch_beam.gd) one after the other; then aside along the camp.
	"torch_cone": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["eval", "debug_jump_to(1, 22.5)"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._toggle_office_lights()"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._extras.go_out_front()"], ["wait", 4.0],
		["torch", true], ["wait", 0.5], ["eval", "_player.rotate_y(PI)"], ["wait", 0.8], ["shot", "tc1_office_new"],
		["eval", "[_player._flashlight.set('light_projector', null), _player._flashlight.set('spot_angle', 19.0), _player._flashlight.set('spot_angle_attenuation', 1.0), _player._flashlight.set('light_color', Color(1.0, 0.92, 0.78)), _player._flashlight.set('shadow_enabled', false)]"],
		["wait", 0.5], ["shot", "tc0_office_old"],
		["eval", "_player._ensure_flashlight()"], ["wait", 0.5],
		["eval", "_player.rotate_y(PI * 0.5)"], ["wait", 0.8], ["shot", "tc2_side_new"],
	],
	# The pager's "%s is at reception." when the party is at the counter, not at the barrier
	# (playtest 24. 11.): the feed at the barrier, then once they are in.
	"at_desk_notice": [
		["auto_checkin", false],
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["money", 9000], ["clear", 8, 5, 6, 5], ["build", "tent_1", 9, 6, 0], ["prep_all"],
		["book", "Pepa", "drunk", 1, 2, 0], ["hours", 0.05], ["wait", 1.5],
		["eval", "['AT_GATE', get_node('/root/GuestManager').get_desk_queue().size(), _interior_manager._building_interior._desk_room.present_queue().size(), str(_hud_manager.feed_log)]"],
		["until", "_interior_manager._building_interior._desk_room.present_queue().size() > 0", 120.0], ["wait", 1.0],
		["eval", "['AT_DESK', get_node('/root/GuestManager').get_desk_queue().size(), _interior_manager._building_interior._desk_room.present_queue().size(), str(_hud_manager.feed_log)]"],
		["shot", "n1_at_desk"],
	],
	"entrance": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["player", 15, 0, 180.0], ["wait", 1.0], ["shot", "e0_gate_inwards"],
		["player", 15, 7, 0.0], ["wait", 1.0], ["shot", "e1_reception_front"],
		["player", 11, 5, 120.0], ["wait", 1.0], ["shot", "e2_path_turn"],
		["eval", "debug_structure_of_type('main_building').get_meta('grid_origin')"],
		["eval", "debug_cells([Vector2i(15, 0), Vector2i(15, 2), Vector2i(15, 4), Vector2i(14, 3), Vector2i(13, 3), Vector2i(13, 1)])"],
		["eval", "debug_demolish_rect(Rect2i(13, 0, 3, 5))"], ["wait", 0.5],
		["eval", "debug_cells([Vector2i(15, 0), Vector2i(15, 2), Vector2i(15, 4), Vector2i(14, 3), Vector2i(13, 3), Vector2i(13, 1)])"],
		["eval", "debug_overview_tile(Vector2i(14, 3))"], ["wait", 0.6], ["shot", "e3_from_above"],
	],
	"prep": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 5000], ["clear", 16, 3, 3, 3], ["build", "tent_1", 17, 4, 0], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.5],
		["book", "Pepa", "drunk", 1, 2, 0], ["hours", 0.05], ["wait", 0.5],
		["open_room", 17, 4], ["wait", 1.2], ["eval", "_interior_manager._tent_interior._look.set('pitch_deg', -26.0)"], ["wait", 0.8], ["shot", "p0_tent_messy"],
		["aim_task", "_tent_interior", "bed"], ["wait", 0.4], ["shot", "p1_hover_bed"],
		["eval", "[_interior_manager._tent_interior._prep.tasks._target_under_cursor(), _interior_manager._tent_interior._prep.tasks._hover, _interior_manager._tent_interior._prep.tasks.is_visible_in_tree(), _interior_manager._tent_interior._prep.tasks._targets.keys()]"],
		["lmb", true], ["wait", 0.9], ["shot", "p2_holding"], ["wait", 1.2], ["lmb", false], ["wait", 0.4], ["shot", "p3_bed_done"],
		["clean_room", "_tent_interior"], ["wait", 0.6], ["shot", "p4_tent_ready"],
		["gm", "get_room_state", "17:4"],
	],
	"cabinlook": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 90000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["wait", 0.5],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "c1_room"], ["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 70.0)"], ["wait", 0.6], ["shot", "c1_left"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', -70.0)"], ["wait", 0.6], ["shot", "c1_right"],
		["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 0.6],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 0.6], ["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["wait", 0.4],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "c2_room"], ["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 70.0)"], ["wait", 0.6], ["shot", "c2_left"],
		["eval", "_interior_manager._cabin_interior._switch_cabin_room(1)"], ["wait", 2.8], ["shot", "c2_bath"],
		["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 0.6],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_2', 'cabin_3', 0)"], ["wait", 0.6], ["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["wait", 0.4],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "c3_room"], ["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', -70.0)"], ["wait", 0.6], ["shot", "c3_right"],
		["eval", "_interior_manager._cabin_interior._switch_cabin_room(1)"], ["wait", 2.8], ["shot", "c3_bath"],
	],
	# Into the done-up cabin's bathroom on foot (TODO T20): the door under the pointer, a
	# click, the walk in frame by frame, the walk back; the same in the best cabin; left
	# from the bathroom and entered again (in by the front door, not in the wall).
	"cabinwalk": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 90000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 0.6], ["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["wait", 0.4],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "w2_room"],
		["eval", "_interior_manager._cabin_interior.debug_look_at_bath_door()"], ["wait", 0.8],
		["eval", "_interior_manager._cabin_interior.debug_pointer_on_bath_door()"], ["wait", 0.4], ["shot", "w2_door"],
		["lmb", true], ["wait", 0.05], ["lmb", false],
		["wait", 0.3], ["shot", "w2_in1"], ["wait", 0.3], ["shot", "w2_in2"], ["wait", 0.3], ["shot", "w2_in3"], ["wait", 0.3], ["shot", "w2_in4"],
		["wait", 0.3], ["shot", "w2_in5"], ["wait", 0.3], ["shot", "w2_in6"], ["wait", 1.0], ["shot", "w2_bath"],
		["key", "S"],
		["wait", 0.3], ["shot", "w2_out1"], ["wait", 0.4], ["shot", "w2_out2"], ["wait", 0.4], ["shot", "w2_out3"], ["wait", 0.4], ["shot", "w2_out4"],
		["wait", 0.4], ["shot", "w2_out5"], ["wait", 1.2], ["shot", "w2_back"],
		["eval", "_interior_manager._cabin_interior._switch_cabin_room(1)"], ["wait", 2.8], ["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 0.6],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "w2_again"], ["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 0.6],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_2', 'cabin_3', 0)"], ["wait", 0.6], ["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["wait", 0.4],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "w3_room"],
		["eval", "_interior_manager._cabin_interior.debug_look_at_bath_door()"], ["wait", 0.8], ["shot", "w3_door"],
		["eval", "_interior_manager._cabin_interior._walk_to('bathroom')"],
		["wait", 0.6], ["shot", "w3_in2"], ["wait", 0.6], ["shot", "w3_in4"], ["wait", 1.4], ["shot", "w3_bath"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 70.0)"], ["wait", 0.6], ["shot", "w3_bath_left"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', -70.0)"], ["wait", 0.6], ["shot", "w3_bath_right"],
		["eval", "_interior_manager._cabin_interior._walk_to('main')"], ["wait", 0.8], ["shot", "w3_out2"], ["wait", 2.4], ["shot", "w3_back"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', -70.0)"], ["wait", 0.6], ["shot", "w3_right"],
	],
	"tentlook": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 90000], ["clear", 16, 3, 4, 4], ["build", "tent_1", 17, 4, 0], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["wait", 0.4],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "t1"], ["eval", "_interior_manager._tent_interior.close_tent()"], ["wait", 0.5],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'tent_1', 'tent_2', 0)"], ["wait", 0.5], ["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["wait", 0.4],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "t2"], ["eval", "_interior_manager._tent_interior.close_tent()"], ["wait", 0.5],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'tent_2', 'tent_3', 0)"], ["wait", 0.5], ["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["wait", 0.4],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "t3"], ["eval", "_interior_manager._tent_interior._look.set('yaw_deg', 160.0)"], ["wait", 0.6], ["shot", "t3_back"],
	],
	"backroom": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4], ["shot", "b0_office"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -62.0)"], ["wait", 0.8], ["shot", "b1_board_wall"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 0.0)"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._extras.phone_view.open_view()"], ["wait", 0.6], ["shot", "b2_phone"],
		["eval", "_interior_manager._building_interior._extras.phone_view._clicked('handset')"], ["wait", 0.3],
		["eval", "_interior_manager._building_interior._extras.phone_view._dial('0')"], ["eval", "_interior_manager._building_interior._extras.phone_view._dial('6')"],
		["eval", "_interior_manager._building_interior._extras.phone_view._dial('6')"], ["eval", "_interior_manager._building_interior._extras.phone_view._dial('3')"],
		["wait", 0.3], ["shot", "b3_phone_dialling"],
		["eval", "_interior_manager._building_interior._extras.phone_view.close_view()"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._extras.board_view.open_view()"], ["wait", 0.6], ["shot", "b4_board"],
		["eval", "_interior_manager._building_interior._extras.board_view._clicked('novotny')"], ["wait", 0.4], ["shot", "b5_board_note"],
		["eval", "_interior_manager._building_interior._extras.board_view._clicked('put_back')"],
		["eval", "_interior_manager._building_interior._extras.board_view._clicked('phones')"], ["wait", 0.4], ["shot", "b6_board_phones"],
		["eval", "_interior_manager._building_interior._extras.board_view.close_view()"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 62.0)"], ["wait", 0.8], ["shot", "b7_door"],
		["eval", "_interior_manager._building_interior._extras.go_back_room()"], ["wait", 0.5], ["shot", "b8_walking"], ["wait", 1.6], ["shot", "b9_backroom"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('yaw_deg', 75.0)"], ["wait", 0.8], ["shot", "b10_tv"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('yaw_deg', -80.0)"], ["wait", 0.8], ["shot", "b11_wardrobe"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('yaw_deg', 0.0)"], ["wait", 0.5],
		["eval", "debug_jump_to(1, 22.4)"], ["wait", 1.5], ["shot", "b12_backroom_night"],
		["eval", "_interior_manager._building_interior._extras._try_sleep()"], ["wait", 1.0], ["shot", "b13_lying"], ["wait", 2.0], ["shot", "b14_watching"],
		["wait", 1.9], ["shot", "b15_lids"], ["wait", 5.0], ["shot", "b16_alarm"],
		["eval", "_interior_manager._building_interior._extras.sleep._enter(6)"], ["wait", 0.7], ["shot", "b17_waking"], ["wait", 2.0], ["shot", "b18_awake"],
		["eval", "[_time_of_day_string(), _day_index]"],
	],
	# The back room in the dark, the door to the lit office shut then open (playtest 13. 11.:
	# the office's light lay on the wall through the shut door), then the walk back.
	"backdark": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["eval", "debug_jump_to(1, 23.0)"], ["wait", 1.5],
		["eval", "_interior_manager._building_interior._extras.go_back_room()"], ["wait", 2.6],
		["eval", "_interior_manager._building_interior._extras.set('back_base_rot', Vector3(-0.08, 1.32, 0.0))"], ["wait", 0.8], ["shot", "bdc0_clock"],
		["eval", "_interior_manager._building_interior._interior_camera.set('position', Vector3(-4.6, 1.6, 0.75))"], ["eval", "_interior_manager._building_interior._extras.set('back_base_rot', Vector3(-0.1, 1.5708, 0.0))"], ["wait", 0.8], ["shot", "bdc1_clock_close"],
		["eval", "_interior_manager._building_interior._interior_camera.set('position', Vector3(-3.15, 1.48, 1.32))"],
		["eval", "_interior_manager._building_interior._extras.back.set_lamp(false)"], ["eval", "_interior_manager._building_interior._extras.back._set_tv(false, false)"],
		["eval", "_interior_manager._building_interior._extras._swing_back_door(false)"], ["wait", 1.0],
		# Back from the door into the room a step, facing the door and the wall beside it.
		["eval", "_interior_manager._building_interior._interior_camera.set('position', Vector3(-4.2, 1.48, 0.6))"],
		["eval", "_interior_manager._building_interior._extras.set('back_base_rot', Vector3(-0.12, -1.05, 0.0))"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('yaw_deg', 0.0)"], ["wait", 0.8], ["shot", "bd0_shut"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('pitch_deg', -22.0)"], ["wait", 0.6], ["shot", "bd1_shut_floor"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('pitch_deg', 0.0)"],
		["eval", "_interior_manager._building_interior._extras._swing_back_door(true)"], ["wait", 1.0], ["shot", "bd3_open"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('yaw_deg', 70.0)"], ["wait", 0.6], ["shot", "bd4_room_open"],
		["eval", "_interior_manager._building_interior._extras.go_office()"], ["wait", 0.6], ["shot", "bd5_back_0"], ["wait", 0.9], ["shot", "bd6_back_1"], ["wait", 0.9], ["shot", "bd7_back_2"], ["wait", 1.4], ["shot", "bd8_office"],
	],
	# Playtest 14. 11. P9: the shower house's outer base band close up, all round.
	"showerbase": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 90000], ["hours", 3.0],
		["clear", 6, 1, 6, 7], ["build", "shower_block", 9, 4, 0], ["clear", 12, 1, 6, 7], ["build", "toilet_block", 14, 4, 0], ["wait", 4.0],
		["view", 9, 4, 1, 1, 4.6, 0, 0.3], ["wait", 0.5], ["shot", "sb0_front"],
		["view", 9, 4, 1, 1, 4.0, 40, 0.3], ["wait", 0.5], ["shot", "sb1_corner"],
		["view", 9, 4, 1, 1, 4.0, 90, 0.3], ["wait", 0.5], ["shot", "sb2_side"],
		["view", 9, 4, 1, 1, 4.4, 150, 0.3], ["wait", 0.5], ["shot", "sb3_back"],
		["view", 14, 4, 1, 1, 4.0, 40, 0.3], ["wait", 0.5], ["shot", "sb4_toilet"],
		["view", 9, 4, 1, 1, 9.0, 30, 0.3], ["wait", 0.5], ["shot", "sb5_far9"],
		["view", 9, 4, 1, 1, 16.0, 30, 0.3], ["wait", 0.5], ["shot", "sb6_far16"],
		["view", 9, 4, 1, 1, 26.0, 60, 0.3], ["wait", 0.5], ["shot", "sb7_far26"],
	],
	# Playtest 14. 11. P10: the office's front doorway, from inside at its jambs and from out.
	"receptdoor": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._extras.go_bench()"], ["wait", 2.6],
		["eval", "_interior_manager._building_interior._interior_camera.set('position', Vector3(0.6, 1.5, -1.4))"], ["eval", "_interior_manager._building_interior._extras.set('bench_base_rot', Vector3(-0.1, -0.79, 0.0))"], ["wait", 0.8], ["shot", "rd0_in"],
		["eval", "_interior_manager._building_interior._interior_camera.set('position', Vector3(1.4, 1.4, -2.0))"], ["eval", "_interior_manager._building_interior._extras.set('bench_base_rot', Vector3(-0.15, -0.99, 0.0))"], ["wait", 0.8], ["shot", "rd1_jamb_r"],
		["eval", "_interior_manager._building_interior._interior_camera.set('position', Vector3(2.0, 1.4, -1.9))"], ["eval", "_interior_manager._building_interior._extras.set('bench_base_rot', Vector3(-0.15, 0.88, 0.0))"], ["wait", 0.8], ["shot", "rd2_jamb_l"],
		["eval", "_interior_manager._building_interior._interior_camera.set('position', Vector3(1.72, 1.5, -1.5))"], ["eval", "_interior_manager._building_interior._extras.set('bench_base_rot', Vector3(0.25, 0.0, 0.0))"], ["wait", 0.8], ["shot", "rd3_lintel"],
		["eval", "_interior_manager._building_interior._interior_camera.set('position', Vector3(1.72, 1.5, -1.5))"], ["eval", "_interior_manager._building_interior._extras.set('bench_base_rot', Vector3(-0.5, 0.0, 0.0))"], ["wait", 0.8], ["shot", "rd4_sill"],
		["eval", "_interior_manager._building_interior._extras.go_office()"], ["wait", 4.0],
		["eval", "_interior_manager._building_interior._extras.go_out_front()"],
		["wait", 1.3], ["shot", "rw0"], ["wait", 0.25], ["shot", "rw1"], ["wait", 0.25], ["shot", "rw2"], ["wait", 0.25], ["shot", "rw3"],
		["wait", 0.25], ["shot", "rw4"], ["wait", 0.25], ["shot", "rw5"], ["wait", 0.25], ["shot", "rw6"], ["wait", 2.0],
		["eval", "_player.rotate_y(PI)"], ["eval", "_player.set('global_position', _player.global_position + _player.global_transform.basis.z * 1.6)"], ["wait", 0.8], ["shot", "rd5_out"],
		["eval", "_player.set('global_position', _player.global_position - _player.global_transform.basis.z * 1.0 + _player.global_transform.basis.x * 0.6)"], ["eval", "_player.rotate_y(-0.6)"], ["wait", 0.8], ["shot", "rd6_out_l"],
		["eval", "_player.rotate_y(0.6)"], ["eval", "_player.set('global_position', _player.global_position - _player.global_transform.basis.x * 1.2)"], ["eval", "_player.rotate_y(0.6)"], ["wait", 0.8], ["shot", "rd7_out_r"],
	],
	# Playtest 13. 11. P1: guests waiting at the desk seen from the camp through the office window.
	"queuewindow": [
		["auto_checkin", false],
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["money", 9000], ["clear", 8, 5, 6, 5], ["build", "tent_1", 9, 6, 0], ["build", "cabin_1", 11, 6, 0], ["build", "tent_2", 13, 6, 0], ["prep_all"],
		["book", "Pepa", "drunk", 1, 2, 0], ["book", "Mirek", "quiet_guy", 2, 1, 0], ["book", "Jana", "family", 1, 1, 0], ["hours", 0.05], ["eval", "debug_arrivals()"], ["glass", "office_glass", 2.5], ["hours", 1.6], ["eval", "debug_arrivals()"],
		["wait", 1.0], ["shot", "qa0"], ["eval", "[_guest_agents.guest_world_position(1), _guest_agents.guest_world_position(2), _guest_agents.guest_world_position(3)]"],
		["wait", 4.0], ["shot", "qa1"], ["eval", "[_guest_agents.guest_world_position(1), _guest_agents.guest_world_position(2), _guest_agents.guest_world_position(3)]"],
		["wait", 5.0], ["shot", "qa2"], ["eval", "[_guest_agents.guest_world_position(1), _guest_agents.guest_world_position(2), _guest_agents.guest_world_position(3)]"],
		["wait", 15.0],
		["eval", "[_interior_manager._building_interior._desk_room._front.visible, _interior_manager._building_interior._desk_room._second.visible, _interior_manager._building_interior.visible]"],
		["glass", "office_glass", 1.6], ["wait", 1.0], ["shot", "qw0_window"],
		["eval", "[_interior_manager._building_interior._desk_room._front.visible, _interior_manager._building_interior._desk_room._second.visible, _interior_manager._building_interior._desk_room._front.layers, _interior_manager._building_interior._desk_room._front.global_position]"],
		["glass", "office_glass", 4.0], ["wait", 1.0], ["shot", "qw1_far"],
	],
	# P1 from inside: while they walk up from the gate nobody is at the counter yet.
	"queueinside": [
		["auto_checkin", false],
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["money", 9000], ["clear", 8, 5, 6, 5], ["build", "tent_1", 9, 6, 0], ["build", "cabin_1", 11, 6, 0], ["prep_all"],
		["book", "Pepa", "drunk", 1, 2, 0], ["book", "Mirek", "quiet_guy", 2, 1, 0], ["hours", 0.05], ["eval", "debug_arrivals()"],
		["wait", 1.5], ["shot", "qi0_walking"], ["eval", "[_interior_manager._building_interior._desk_room._front.visible, _interior_manager._building_interior._desk_room._queue.size(), GuestManager.get_desk_queue().size()]"],
		["wait", 9.0], ["shot", "qi1"], ["wait", 1.0], ["shot", "qi2"], ["wait", 3.0], ["shot", "qi3_in"],
		["eval", "[_interior_manager._building_interior._desk_room._front.visible, _interior_manager._building_interior._desk_room._queue.size(), GuestManager.get_desk_queue().size()]"],
	],
	# Playtest 13. 11. P3: into a tent and out again, frame by frame.
	# The way out of a tent (and other doors) measured frame by frame (playtest 14. 11.: "part
	# inside, part outside, a bit long").
	"tentout": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 9000], ["hours", 2.0],
		["clear", 8, 5, 6, 5], ["build", "tent_1", 10, 7, 0], ["prep_all"], ["wait", 2.0],
		["door_front", "tent_1", 2.2], ["wait", 0.6],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('tent_1'))"], ["wait", 4.0],
		["eye_trace", 5.0, "_tent_interior"], ["key", "Escape"], ["wait", 5.2],
	],
	# The ways out of the other rooms measured the same (playtest 14. 11.: "the same for the
	# cabin, toilets, caravan, shower, reception").
	"doorsout": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.5],
		["eye_trace", 4.0, "_building_interior", "reception"], ["eval", "_interior_manager._building_interior._extras.go_out_front()"], ["wait", 4.2],
		["money", 20000], ["hours", 2.0], ["clear", 8, 5, 12, 8],
		["build", "cabin_1", 9, 6, 0], ["build", "toilet_block", 13, 6, 0], ["build", "caravan_1", 9, 10, 0], ["build", "shower_block", 14, 10, 0], ["prep_all"], ["wait", 2.0],
		["door_front", "cabin_1", 2.2], ["wait", 0.6], ["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('cabin_1'))"], ["wait", 4.0],
		["eye_trace", 4.0, "_cabin_interior", "cabin"], ["key", "Escape"], ["wait", 4.2],
		["door_front", "toilet_block", 2.2], ["wait", 0.6], ["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('toilet_block'))"], ["wait", 4.0],
		["eye_trace", 4.0, "_service_interior", "toilets"], ["key", "Escape"], ["wait", 4.2],
		["door_front", "caravan_1", 2.2], ["wait", 0.6], ["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('caravan_1'))"], ["wait", 4.0],
		["eye_trace", 4.0, "_caravan_interior", "caravan"], ["key", "Escape"], ["wait", 4.2],
		["door_front", "shower_block", 2.2], ["wait", 0.6], ["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('shower_block'))"], ["wait", 4.0],
		["eye_trace", 4.0, "_service_interior", "showers"], ["key", "Escape"], ["wait", 4.2],
	],
	# The title screen and its pages as they are (polish of the main menu, 14. 11.): run with a
	# copy of a warden's profile in the scratch APPDATA for the CONTINUE card.
	"menulook": [
		["wait_menu"], ["wait", 6.0], ["shot", "m0_main"], ["wait", 7.0], ["shot", "m0b_main"],
		["eval", "_main_menu.show_page('camps')"], ["wait", 1.0], ["shot", "m1_camps"],
		["eval", "_main_menu._desk.page.click('saves')"], ["wait", 1.0], ["shot", "m2_load"],
		["eval", "_main_menu.show_page('newcamp')"], ["wait", 1.0], ["shot", "m3_newcamp"], ["eval", "_main_menu._desk.page.click('sandbox')"], ["eval", "_main_menu._desk.redraw()"], ["wait", 0.5], ["shot", "m3b_newcamp_sandbox"],
		["eval", "_main_menu.show_page('coop')"], ["wait", 1.0], ["eval", "_main_menu._desk.page.set('address', '192.168.0.17')"], ["eval", "_main_menu._desk.redraw()"], ["wait", 0.4], ["shot", "m4_coop"],
		["eval", "_main_menu.show_coop_notice('The host did not answer.')"], ["wait", 0.5], ["shot", "m4b_coop_notice"],
		["eval", "_main_menu.show_page('warden')"], ["wait", 1.0], ["shot", "m5_warden"],
		["eval", "_main_menu._desk.page.click('new')"], ["eval", "_main_menu._desk.redraw()"], ["wait", 0.5], ["shot", "m5b_warden_new"], ["eval", "_main_menu._desk.page.click('back')"],
		["eval", "_main_menu.show_page('options')"], ["wait", 1.0], ["shot", "m6_options"],
		["eval", "_main_menu._desk.page.click('tape:body')"], ["eval", "_main_menu._desk.redraw()"], ["wait", 0.5], ["shot", "m6b_body"],
		["eval", "_main_menu.show_page('controls')"], ["wait", 1.0], ["shot", "m7_controls"],
		["eval", "_main_menu._desk.page.click('part:1')"], ["eval", "_main_menu._desk.redraw()"], ["wait", 0.5], ["shot", "m7b_controls_in"],
		["eval", "_main_menu.show_page('credits')"], ["wait", 1.0], ["shot", "m7c_credits"],
		["eval", "_main_menu.show_page('main')"], ["eval", "_main_menu.show_loading('Opening the camp...')"], ["wait", 1.0], ["shot", "m8_loading"],
	],
	# The office at dusk from a few places (the title screen in the reception, 14. 11.).
	"officelook": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0], ["eval", "_build_test_camp('')"], ["wait", 3.0], ["eval", "debug_jump_to(1, 19.5)"], ["wait", 2.0],
		["room_cam", "_building_interior", [0.0, 1.5, 1.15], [-0.4, 1.5, -2.5]], ["wait", 0.8], ["shot", "o1_front"],
		["room_cam", "_building_interior", [1.9, 1.65, 2.1], [-0.8, 1.1, -1.6]], ["wait", 0.8], ["shot", "o2_corner"],
		["room_cam", "_building_interior", [-1.6, 1.6, 1.9], [0.8, 1.0, -0.8]], ["wait", 0.8], ["shot", "o3_desk"],
		["room_cam", "_building_interior", [-1.5, 1.55, -1.2], [2.5, 1.4, 1.2]], ["wait", 0.8], ["shot", "o4_side"],
		["room_cam", "_building_interior", [0.6, 1.25, 1.8], [-0.6, 1.2, -2.5]], ["wait", 0.8], ["shot", "o5_low"],
		["room_cam", "_building_interior", [0.0, 1.7, -1.8], [0.0, 1.1, 2.0]], ["wait", 0.8], ["shot", "o6_back"],
	],
	"officedump": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["dump_nodes", "_building_interior", ["Phone", "Radio", "Key", "Bell", "Lamp", "Book", "Coat", "Hook", "Stove", "Board", "Clock", "Calendar", "Monitor", "Crt", "CRT", "Register", "Dymo", "Jacket", "Window", "Fan", "Cabinet", "Map", "Diploma", "Counter", "Desk"]],
	],
	# Shots of the office for the title (14. 11.).
	"titleshots": [
		["wait_menu"], ["wait", 3.0],
		["eval", "_main_menu.set('visible', false)"], ["eval", "_title_stage.set('eye', Vector3(0.35, 1.45, 1.6))"], ["eval", "_title_stage.set('look', Vector3(-0.55, 1.15, -2.4))"], ["eval", "_title_stage.set('fov', 68.0)"], ["wait", 0.6], ["shot", "t1"],
		["eval", "_main_menu.set('visible', false)"], ["eval", "_title_stage.set('eye', Vector3(0.3, 1.38, 1.9))"], ["eval", "_title_stage.set('look', Vector3(-1.0, 1.25, -1.2))"], ["eval", "_title_stage.set('fov', 56.0)"], ["wait", 0.6], ["shot", "t2"],
		["eval", "_main_menu.set('visible', false)"], ["eval", "_title_stage.set('eye', Vector3(-0.2, 1.32, 1.7))"], ["eval", "_title_stage.set('look', Vector3(-1.2, 1.3, -0.6))"], ["eval", "_title_stage.set('fov', 50.0)"], ["wait", 0.6], ["shot", "t3"],
		["eval", "_main_menu.set('visible', false)"], ["eval", "_title_stage.set('eye', Vector3(0.9, 1.5, 1.8))"], ["eval", "_title_stage.set('look', Vector3(-0.6, 1.2, -2.0))"], ["eval", "_title_stage.set('fov', 52.0)"], ["wait", 0.6], ["shot", "t4"],
		["eval", "_main_menu.set('visible', false)"], ["eval", "_title_stage.set('eye', Vector3(-0.6, 1.25, 1.95))"], ["eval", "_title_stage.set('look', Vector3(-0.9, 1.35, -2.5))"], ["eval", "_title_stage.set('fov', 60.0)"], ["wait", 0.6], ["shot", "t5"],
		["eval", "_main_menu.set('visible', false)"], ["eval", "_title_stage.set('eye', Vector3(0.6, 1.3, 1.4))"], ["eval", "_title_stage.set('look', Vector3(-1.4, 1.25, -0.4))"], ["eval", "_title_stage.set('fov', 48.0)"], ["wait", 0.6], ["shot", "t6"],
	],
	"windowtiles": [
		["wait_menu"], ["wait", 2.0],
		["eval", "[4, -6, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-6, 0.0, -6.5)), world_generator.gate_tile()]"], ["eval", "[4, -0.4, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-0.4, 0.0, -6.5)), world_generator.gate_tile()]"], ["eval", "[4, 5, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(5, 0.0, -6.5)), world_generator.gate_tile()]"], ["eval", "[8, -6, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-6, 0.0, -10.5)), world_generator.gate_tile()]"], ["eval", "[8, -0.4, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-0.4, 0.0, -10.5)), world_generator.gate_tile()]"], ["eval", "[8, 5, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(5, 0.0, -10.5)), world_generator.gate_tile()]"], ["eval", "[12, -6, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-6, 0.0, -14.5)), world_generator.gate_tile()]"], ["eval", "[12, -0.4, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-0.4, 0.0, -14.5)), world_generator.gate_tile()]"], ["eval", "[12, 5, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(5, 0.0, -14.5)), world_generator.gate_tile()]"], ["eval", "[16, -6, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-6, 0.0, -18.5)), world_generator.gate_tile()]"], ["eval", "[16, -0.4, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-0.4, 0.0, -18.5)), world_generator.gate_tile()]"], ["eval", "[16, 5, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(5, 0.0, -18.5)), world_generator.gate_tile()]"], ["eval", "[22, -6, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-6, 0.0, -24.5)), world_generator.gate_tile()]"], ["eval", "[22, -0.4, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-0.4, 0.0, -24.5)), world_generator.gate_tile()]"], ["eval", "[22, 5, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(5, 0.0, -24.5)), world_generator.gate_tile()]"], ["eval", "[30, -6, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-6, 0.0, -32.5)), world_generator.gate_tile()]"], ["eval", "[30, -0.4, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-0.4, 0.0, -32.5)), world_generator.gate_tile()]"], ["eval", "[30, 5, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(5, 0.0, -32.5)), world_generator.gate_tile()]"], ["eval", "[40, -6, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-6, 0.0, -42.5)), world_generator.gate_tile()]"], ["eval", "[40, -0.4, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(-0.4, 0.0, -42.5)), world_generator.gate_tile()]"], ["eval", "[40, 5, grid_manager.world_to_grid(_interior_manager._building_interior._room_root.global_transform * Vector3(5, 0.0, -42.5)), world_generator.gate_tile()]"], 
	],
	"tentcrawl": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 9000], ["hours", 2.0],
		["clear", 8, 5, 6, 5], ["build", "tent_1", 10, 7, 0], ["prep_all"], ["wait", 2.0],
		["door_front", "tent_1", 2.2], ["wait", 0.6], ["shot", "ti_start"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('tent_1'))"],
		["wait", 0.12], ["shot", "ti00"], ["wait", 0.12], ["shot", "ti01"], ["wait", 0.12], ["shot", "ti02"], ["wait", 0.12], ["shot", "ti03"], ["wait", 0.12], ["shot", "ti04"], ["wait", 0.12], ["shot", "ti05"], ["wait", 0.12], ["shot", "ti06"], ["wait", 0.12], ["shot", "ti07"], ["wait", 0.12], ["shot", "ti08"], ["wait", 0.12], ["shot", "ti09"], ["wait", 0.12], ["shot", "ti10"], ["wait", 0.12], ["shot", "ti11"], ["wait", 0.12], ["shot", "ti12"], ["wait", 0.12], ["shot", "ti13"], ["wait", 0.12], ["shot", "ti14"], ["wait", 0.12], ["shot", "ti15"], 
		["wait", 1.5], ["shot", "ti_inside"],
		["key", "Escape"],
		["wait", 0.12], ["shot", "to00"], ["wait", 0.12], ["shot", "to01"], ["wait", 0.12], ["shot", "to02"], ["wait", 0.12], ["shot", "to03"], ["wait", 0.12], ["shot", "to04"], ["wait", 0.12], ["shot", "to05"], ["wait", 0.12], ["shot", "to06"], ["wait", 0.12], ["shot", "to07"], ["wait", 0.12], ["shot", "to08"], ["wait", 0.12], ["shot", "to09"], ["wait", 0.12], ["shot", "to10"], ["wait", 0.12], ["shot", "to11"], ["wait", 0.12], ["shot", "to12"], ["wait", 0.12], ["shot", "to13"], 
		["wait", 0.12], ["shot", "to14"], ["wait", 0.12], ["shot", "to15"], ["wait", 0.12], ["shot", "to16"], ["wait", 0.12], ["shot", "to17"], ["wait", 0.12], ["shot", "to18"], ["wait", 0.12], ["shot", "to19"], ["wait", 0.12], ["shot", "to20"], ["wait", 0.12], ["shot", "to21"], ["wait", 0.12], ["shot", "to22"], ["wait", 0.12], ["shot", "to23"], ["wait", 0.12], ["shot", "to24"], ["wait", 0.12], ["shot", "to25"], 
		["wait", 1.0], ["shot", "to_end"],
	],
	# Playtest 14. 11. P19/P20: one torch, yours alone: in the dark office, out of its windows,
	# out of the door, by day; the HUD's gauge at dawn.
	"torchroom": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["eval", "debug_jump_to(1, 22.5)"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._toggle_office_lights()"], ["wait", 1.0],
		["eval", "[_player.is_flashlight_active(), _player.torch_switch, _player.is_torch_night(), snappedf(_player.flashlight_battery, 0.001), _player.in_room]"], ["shot", "tr0_dark_off"],
		["key", "F"], ["wait", 0.6], ["eval", "[_player.is_flashlight_active(), _player.torch_switch, _player.is_torch_night(), snappedf(_player.flashlight_battery, 0.001), _player.in_room]"], ["shot", "tr1_on"],
		["mouse", 0.3, 0.4], ["wait", 0.8], ["shot", "tr2_window"],
		["eval", "_interior_manager._building_interior._extras.go_bench()"], ["wait", 3.6], ["mouse", 0.5, 0.5],
		["eval", "_interior_manager._building_interior._extras.set('bench_base_rot', Vector3(-0.05, 0.25, 0.0))"], ["wait", 1.0], ["shot", "tr3_out_window"],
		["eval", "_interior_manager._building_interior._extras.go_office()"], ["wait", 3.6],
		["eval", "_interior_manager._building_interior._extras.go_out_front()"], ["wait", 4.0], ["eval", "[_player.is_flashlight_active(), _player.torch_switch, _player.is_torch_night(), snappedf(_player.flashlight_battery, 0.001), _player.in_room]"], ["shot", "tr4_outside_on"],
		["eval", "_player.rotate_y(PI)"], ["wait", 0.6], ["shot", "tr5_at_office"],
		["key", "F"], ["wait", 0.5], ["eval", "[_player.is_flashlight_active(), _player.torch_switch, _player.is_torch_night(), snappedf(_player.flashlight_battery, 0.001), _player.in_room]"], ["shot", "tr6_off"],
		["eval", "debug_jump_to(2, 5.7)"], ["wait", 1.0], ["shot", "tg_night"],
		["eval", "debug_jump_to(2, 7.0)"], ["wait", 0.1], ["shot", "tg00"], ["wait", 0.1], ["shot", "tg01"], ["wait", 0.1], ["shot", "tg02"], ["wait", 0.1], ["shot", "tg03"], ["wait", 0.1], ["shot", "tg04"], ["wait", 0.1], ["shot", "tg05"], ["wait", 0.1], ["shot", "tg06"], ["wait", 0.1], ["shot", "tg07"], ["wait", 0.1], ["shot", "tg08"], ["wait", 0.1], ["shot", "tg09"], ["wait", 0.1], ["shot", "tg10"], ["wait", 0.1], ["shot", "tg11"], ["wait", 0.1], ["shot", "tg12"], ["wait", 0.1], ["shot", "tg13"], ["wait", 0.1], ["shot", "tg14"], ["wait", 0.1], ["shot", "tg15"], 
		["wait", 1.0], ["eval", "[_player.is_flashlight_active(), _player.torch_switch, _player.is_torch_night(), snappedf(_player.flashlight_battery, 0.001), _player.in_room]"],
		["key", "F"], ["wait", 2.0], ["eval", "[_player.is_flashlight_active(), _player.torch_switch, _player.is_torch_night(), snappedf(_player.flashlight_battery, 0.001), _player.in_room]"], ["shot", "tr7_day_on"],
	],
	# Playtest 13. 11. P14: walked up to, the Silent Man goes for you; stood still you are bitten,
	# a step aside and he misses. Both times he comes apart at the end of it.
	"silentlunge": [
		["wait_menu"], ["call", "_on_menu_test_night", ["silent_man"]], ["wait", 9.0], ["eval", "_set_player_health(100)"],
		["player", 17, 16, 90.0], ["wait", 0.3], ["eval", "_enemy_brains.back().set('_resume_at', 0.0)"], ["eval", "_enemy_brains.back().set('_first', false)"],
		["eval", "_enemy_brains.back()._body.set('global_position', _player.global_position + _player.global_transform.basis.z * -5.0)"],
		["eval", "_enemy_brains.back()._set_tex(_enemy_brains.back()._look_for(5.0))"], ["look_at_enemy"], ["wait", 0.3], ["shot", "l0_ahead"], ["eval", "[_player_health, _enemy_brains.back()._lunge_t, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, _enemy_brains.back()._vanish_at]"],
		["press", "move_forward"], ["until", "_enemy_brains.back()._lunge_t >= 0.0", 6.0], ["release", "move_forward"], ["eval", "[_player_health, _enemy_brains.back()._lunge_t, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, _enemy_brains.back()._vanish_at]"],
		["wait", 0.1], ["shot", "la00"], ["wait", 0.1], ["shot", "la01"], ["wait", 0.1], ["shot", "la02"], ["wait", 0.1], ["shot", "la03"], ["wait", 0.1], ["shot", "la04"], ["wait", 0.1], ["shot", "la05"], ["wait", 0.1], ["shot", "la06"], ["wait", 0.1], ["shot", "la07"], ["wait", 0.1], ["shot", "la08"], ["wait", 0.1], ["shot", "la09"], ["wait", 0.1], ["shot", "la10"], ["wait", 0.1], ["shot", "la11"], 
		["eval", "[_player_health, _enemy_brains.back()._lunge_t, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, _enemy_brains.back()._vanish_at]"], ["wait", 2.0], ["eval", "[_player_health, _enemy_brains.back()._lunge_t, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, _enemy_brains.back()._vanish_at]"],
		["eval", "_set_player_health(100)"], ["eval", "_enemy_brains.back().set('_resume_at', 0.0)"], ["eval", "_enemy_brains.back().set('_vanish_at', -1.0)"], ["eval", "_enemy_brains.back().set('_dist', 5.0)"], ["eval", "_enemy_brains.back().set('_walk_t', -1.0)"],
		["eval", "_enemy_brains.back()._body.set('global_position', _player.global_position + _player.global_transform.basis.z * -5.0)"],
		["eval", "_enemy_brains.back()._body.set('visible', true)"], ["eval", "_enemy_brains.back()._set_tex(_enemy_brains.back()._look_for(5.0))"], ["look_at_enemy"], ["wait", 0.2],
		["press", "move_forward"], ["until", "_enemy_brains.back()._lunge_t >= 0.0", 6.0], ["release", "move_forward"], ["press", "move_right"],
		["wait", 0.1], ["shot", "lb00"], ["wait", 0.1], ["shot", "lb01"], ["wait", 0.1], ["shot", "lb02"], ["wait", 0.1], ["shot", "lb03"], ["wait", 0.1], ["shot", "lb04"], ["wait", 0.1], ["shot", "lb05"], ["wait", 0.1], ["shot", "lb06"], ["wait", 0.1], ["shot", "lb07"], ["wait", 0.1], ["shot", "lb08"], ["wait", 0.1], ["shot", "lb09"], 
		["release", "move_right"], ["eval", "[_player_health, _enemy_brains.back()._lunge_t, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, _enemy_brains.back()._vanish_at]"], ["wait", 2.0], ["eval", "[_player_health, _enemy_brains.back()._lunge_t, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, _enemy_brains.back()._vanish_at]"],
	],
	# P21: lamps round the warden; wherever the Silent Man stands, out of their light.
	"silentlamps": [
		["wait_menu"], ["call", "_on_menu_test_night", ["silent_man"]], ["wait", 9.0], ["eval", "_set_player_health(100)"],
		["money", 9000], ["clear", 13, 12, 8, 9], ["build", "lamp_post", 15, 14, 0], ["build", "lamp_post", 19, 14, 0], ["build", "lamp_post", 17, 19, 0], ["build", "lamp_post", 14, 18, 0], ["wait", 1.0],
		["eval", "building_manager.set_lamps_active(true)"], ["wait", 1.0],
		["eval", "[building_manager._lamps_active, building_manager._lamp_runtime.size(), building_manager.get_light_level_at(grid_manager.grid_to_world(Vector2i(15, 14)) + Vector3(1, 0, 1)), grid_manager.grid_to_world(Vector2i(15, 14)), grid_manager.grid_to_world(Vector2i(17, 16))]"],
		["player", 17, 16, 90.0], ["wait", 0.5], ["eval", "_enemy_brains.back().set('_resume_at', 0.0)"], ["eval", "_enemy_brains.back().set('_first', false)"],
		["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], ["eval", "[snappedf(_enemy_brains.back()._lamp_light_at(_enemy_brains.back()._body.global_position), 0.01), _enemy_brains.back()._body.visible, snappedf(_enemy_brains.back()._distance_to_player(_enemy_brains.back()._body.global_position), 0.1), snappedf(_enemy_brains.back()._lamp_light_at(_player.global_position), 0.01), _enemy_brains.back()._lurking]"], ["eval", "_set_player_health(100)"], ["wait", 1.2], 
		["shot", "sl_end"],
	],
	# Playtest 13. 11. P5: splitting logs at the fire's block: a square hard swing splits, a soft
	# one sticks and the next lifts the round and slams it, one off the middle glances.
	# The firewood (playtest 14. 11.): the guests feed the fire from the pile, the pile does not
	# fill by itself, a fire out in the evening is dull for them, a hand with Firewood splits.
	"firewood": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 20000], ["hours", 3.0],
		["clear", 8, 3, 9, 8], ["build", "bonfire", 10, 7, 0], ["build", "staffroom", 14, 8, 0], ["wait", 1.5], ["eval", "[_day_index, _time_of_day_hours, get_tree().get_nodes_in_group('campfire')[0].logs_left, snappedf(get_tree().get_nodes_in_group('campfire')[0].fuel, 0.01), get_tree().get_nodes_in_group('campfire')[0].cold_evening(), get_node('/root/GuestManager')._dull_places()]"],
		["eval", "get_tree().get_nodes_in_group('campfire')[0].global_position"],
		["eval", "_player.set('global_position', get_tree().get_nodes_in_group('campfire')[0].pile_position() * Vector3(1, 0, 1) + Vector3(0.0, get_tree().get_nodes_in_group('campfire')[0].global_position.y + 0.05, 1.5))"], ["eval", "_player.set('rotation', Vector3(0, 0.0, 0))"], ["eval", "_player.set('_pitch', -0.55)"], ["eval", "_player.set('_pitch_target', -0.55)"], ["wait", 4.0], ["shot", "fw0_pile"],
		["eval", "_player.set('global_position', get_tree().get_nodes_in_group('campfire')[0].pile_position() * Vector3(1, 0, 1) + Vector3(0.0, get_tree().get_nodes_in_group('campfire')[0].global_position.y - 0.4, 1.3))"], ["eval", "_player.set('_pitch', -0.6)"], ["eval", "_player.set('_pitch_target', -0.6)"], ["wait", 1.0], ["shot", "fw0b_pile_near"],
		["eval", "debug_structure_of_type('bonfire').get_node('PileLog0').global_transform"],
		["eval", "debug_structure_of_type('bonfire').get_node('PileLog0').get_child(0).global_transform"],
		["eval", "debug_structure_of_type('bonfire').get_node('PileLog0').find_child('Log', true, false).get_aabb()"],
		["eval", "[debug_structure_of_type('bonfire').global_position, debug_structure_of_type('bonfire').scale]"],
		["eval", "debug_jump_to(1, 19.0)"], ["wait", 0.5], ["eval", "get_tree().get_nodes_in_group('campfire')[0].import_state({'fuel': 0.1, 'embers': 0.0, 'logs': 8})"],
		["evals", ["get_tree().get_nodes_in_group('campfire')[0].set('guests_here', 2)", "get_tree().get_nodes_in_group('campfire')[0]._burn(0.02, true)"]], ["wait", 1.0], ["eval", "_player.set('global_position', get_tree().get_nodes_in_group('campfire')[0].global_position * Vector3(1, 0, 1) + Vector3(0.0, get_tree().get_nodes_in_group('campfire')[0].global_position.y + 0.05, 2.2))"], ["eval", "_player.set('_pitch', -0.35)"], ["eval", "_player.set('_pitch_target', -0.35)"], ["wait", 0.6], ["eval", "[_day_index, _time_of_day_hours, get_tree().get_nodes_in_group('campfire')[0].logs_left, snappedf(get_tree().get_nodes_in_group('campfire')[0].fuel, 0.01), get_tree().get_nodes_in_group('campfire')[0].cold_evening(), get_node('/root/GuestManager')._dull_places()]"], ["shot", "fw1_guest_feeds"],
		["evals", ["get_tree().get_nodes_in_group('campfire')[0].set('guests_here', 2)", "get_tree().get_nodes_in_group('campfire')[0].set('fuel', 0.15)", "get_tree().get_nodes_in_group('campfire')[0]._burn(0.02, true)"]], ["wait", 1.0], ["eval", "[_day_index, _time_of_day_hours, get_tree().get_nodes_in_group('campfire')[0].logs_left, snappedf(get_tree().get_nodes_in_group('campfire')[0].fuel, 0.01), get_tree().get_nodes_in_group('campfire')[0].cold_evening(), get_node('/root/GuestManager')._dull_places()]"],
		["eval", "debug_jump_to(2, 8.0)"], ["wait", 1.0], ["eval", "[_day_index, _time_of_day_hours, get_tree().get_nodes_in_group('campfire')[0].logs_left, snappedf(get_tree().get_nodes_in_group('campfire')[0].fuel, 0.01), get_tree().get_nodes_in_group('campfire')[0].cold_evening(), get_node('/root/GuestManager')._dull_places()]"],
		["eval", "get_tree().get_nodes_in_group('campfire')[0].import_state({'fuel': 0.0, 'embers': 0.0, 'logs': 0})"], ["eval", "debug_jump_to(2, 19.5)"], ["evals", ["get_tree().get_nodes_in_group('campfire')[0].set('guests_here', 2)", "get_tree().get_nodes_in_group('campfire')[0]._burn(0.02, true)"]], ["wait", 1.0], ["eval", "[_day_index, _time_of_day_hours, get_tree().get_nodes_in_group('campfire')[0].logs_left, snappedf(get_tree().get_nodes_in_group('campfire')[0].fuel, 0.01), get_tree().get_nodes_in_group('campfire')[0].cold_evening(), get_node('/root/GuestManager')._dull_places()]"],
		["wait", 1.5], ["shot", "fw2_plate"], ["eval", "debug_jump_to(3, 7.5)"], ["eval", "get_tree().get_nodes_in_group('campfire')[0].import_state({'fuel': 0.0, 'embers': 0.0, 'logs': 3})"],
		["staff_hire", "hanka"],
		["eval", "time_system.set('game_hours_per_real_second', 0.25)"], ["wait", 10.0], ["eval", "[_day_index, _time_of_day_hours, get_tree().get_nodes_in_group('campfire')[0].logs_left, snappedf(get_tree().get_nodes_in_group('campfire')[0].fuel, 0.01), get_tree().get_nodes_in_group('campfire')[0].cold_evening(), get_node('/root/GuestManager')._dull_places()]"], ["wait", 10.0], ["eval", "[_day_index, _time_of_day_hours, get_tree().get_nodes_in_group('campfire')[0].logs_left, snappedf(get_tree().get_nodes_in_group('campfire')[0].fuel, 0.01), get_tree().get_nodes_in_group('campfire')[0].cold_evening(), get_node('/root/GuestManager')._dull_places()]"], ["wait", 10.0], ["eval", "[_day_index, _time_of_day_hours, get_tree().get_nodes_in_group('campfire')[0].logs_left, snappedf(get_tree().get_nodes_in_group('campfire')[0].fuel, 0.01), get_tree().get_nodes_in_group('campfire')[0].cold_evening(), get_node('/root/GuestManager')._dull_places()]"],
		["eval", "get_node('/root/CoreRoot').get_state().biz.get('staff', {}).get('acts', {})"],
		["eval", "[get_tree().get_nodes_in_group('staffroom').size(), debug_structure_of_type('staffroom') != null]"],
		["eval", "get_tree().get_first_node_in_group('staff_runtime')._woodpiles()"],
		["eval", "get_node('/root/CoreRoot').get_state().biz.get('staff', {}).get('crew', [])"],
	],
	"logsplit": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 9000], ["hours", 3.0],
		["clear", 8, 5, 6, 6], ["build", "bonfire", 10, 7, 0], ["wait", 1.5],
		["eval", "get_tree().get_nodes_in_group('campfire')[0].import_state({'fuel': 0.0, 'embers': 0.0, 'logs': 2})"],
		["eval", "_player.set('global_position', get_tree().get_nodes_in_group('campfire')[0].axe_position() * Vector3(1, 0, 1) + Vector3(0.9, 0.1, 0.9))"], ["wait", 0.5],
		["eval", "_warden_play._chop(get_tree().get_nodes_in_group('campfire')[0])"], ["wait", 0.8], ["shot", "ls0_open"], ["eval", "[get_tree().get_nodes_in_group('campfire')[0].logs_left, _warden_play._split._stuck, _warden_play._split._round != null, _warden_play.is_active()]" ],
		["lmb", true], ["wait", 0.75], ["shot", "ls1_raised"], ["lmb", false], ["wait", 0.06], ["shot", "ls2a"], ["wait", 0.1], ["shot", "ls2b"], ["wait", 0.15], ["shot", "ls2c"], ["wait", 0.3], ["shot", "ls2d"], ["eval", "[get_tree().get_nodes_in_group('campfire')[0].logs_left, _warden_play._split._stuck, _warden_play._split._round != null, _warden_play.is_active()]" ],
		["wait", 1.0], ["lmb", true], ["wait", 0.12], ["lmb", false], ["wait", 0.4], ["shot", "ls3_stuck"], ["eval", "[get_tree().get_nodes_in_group('campfire')[0].logs_left, _warden_play._split._stuck, _warden_play._split._round != null, _warden_play.is_active()]" ],
		["lmb", true], ["wait", 0.7], ["shot", "ls4_lift"], ["lmb", false], ["wait", 0.08], ["shot", "ls5_slam"], ["wait", 0.3], ["shot", "ls5b"], ["eval", "[get_tree().get_nodes_in_group('campfire')[0].logs_left, _warden_play._split._stuck, _warden_play._split._round != null, _warden_play.is_active()]" ],
		["wait", 1.0], ["eval", "_warden_play._split.set('_yaw', 0.3)"], ["wait", 0.2], ["lmb", true], ["wait", 0.6], ["lmb", false], ["wait", 0.2], ["shot", "ls6_glance"], ["wait", 0.3], ["shot", "ls6b"], ["eval", "[get_tree().get_nodes_in_group('campfire')[0].logs_left, _warden_play._split._stuck, _warden_play._split._round != null, _warden_play.is_active()]" ],
		["wait", 1.2], ["shot", "ls7_set_again"], ["key", "S"], ["wait", 0.6], ["eval", "[get_tree().get_nodes_in_group('campfire')[0].logs_left, _warden_play._split._stuck, _warden_play._split._round != null, _warden_play.is_active()]" ], ["shot", "ls8_out"],
	],
	# Playtest 14. 11. P12a: ICU 98 in the tray; jana_k's first evening, a reply, offline; her last.
	# A new camp's Atlas page: empty, no reviews before the first guest (playtest 14. 11.).
	"atlasnew": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('reviews') != null"], ["wait", 2.0], ["crt_screen", "atlas0_new"],
	],
	"icu": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["eval", "_interior_manager._building_interior._crt_ui.icu.debug_evening(0)"], ["eval", "debug_jump_to(2, 21.0)"], ["wait", 8.0], ["crt_screen", "icu0_tray"],
		["eval", "_interior_manager._building_interior._crt_ui.open_icu() != null"], ["wait", 1.0], ["crt_screen", "icu1_open"],
		["until", "_interior_manager._building_interior._crt_ui.icu.choices().size() > 0", 30.0], ["wait", 0.5], ["crt_screen", "icu2_ask"],
		["eval", "_interior_manager._building_interior._crt_ui.icu.choose(0)"], ["wait", 7.0], ["crt_screen", "icu3_answer"],
		["until", "not _interior_manager._building_interior._crt_ui.icu.is_online()", 40.0], ["wait", 0.6], ["crt_screen", "icu4_off"],
		["eval", "_interior_manager._building_interior._crt_ui.icu.debug_evening(4)"], ["eval", "debug_jump_to(7, 23.0)"],
		["until", "_interior_manager._building_interior._crt_ui.icu.is_gone()", 60.0], ["wait", 0.8], ["crt_screen", "icu5_gone"],
		["eval", "[_interior_manager._building_interior._crt_ui.icu.is_gone(), _interior_manager._building_interior._crt_ui.icu.log_lines().size()]"],
	],
	# P12b: the camp's camera on its web page, by day and at night with a guest out by the lamps.
	"webcam": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('browser') != null"], ["wait", 6.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('cerne-jezero.cz/kamera')"], ["wait", 14.0], ["crt_screen", "wc0_day"],
		["eval", "debug_jump_to(1, 23.0)"], ["wait", 2.0], ["call", "debug_spawn_enemy", ["silent_man", 3]], ["wait", 16.0], ["crt_screen", "wc1_night"],
	],
	# P12c: a wish on Radio Hlubocany's page is the next song on the reception's set.
	"radiowish": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('browser') != null"], ["wait", 6.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('radio-hlubocany.cz')"], ["wait", 6.0], ["crt_screen", "rw0_page"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser')._on_link('radio://dance')"], ["wait", 1.0], ["crt_screen", "rw1_thanks"],
		["eval", "_interior_manager._building_interior._radio_request"],
		["eval", "_interior_manager._building_interior._play_radio_next()"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._radio_last_played_path"],
	],
	# P6: the warehouse, a rack given to the corn stand, filled: the boxes on it.
	"warehouse": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 9000], ["hours", 3.0],
		["clear", 6, 3, 9, 7], ["build", "corn_stand", 7, 5, 0], ["build", "warehouse", 10, 5, 0], ["wait", 3.0],
		["view", 10, 5, 2, 2, 5.0, 0, 1.0], ["wait", 0.6], ["shot", "wh0_outside"],
		["door_front", "warehouse", 2.6], ["wait", 0.6], ["shot", "wh0b_door"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('warehouse'))"], ["wait", 3.5], ["shot", "wh1_inside_empty"],
		["eval", "_interior_manager._service_interior._store_room.next_place(0)"], ["eval", "_interior_manager._service_interior._store_room.next_place(1)"], ["eval", "_interior_manager._service_interior._store_room.next_place(3)"], ["wait", 0.3],
		["eval", "_interior_manager._service_interior._store_room.debug_fill()"], ["wait", 2.5], ["shot", "wh2_inside_full"],
		["eval", "[_interior_manager._service_interior._store_room.key, _interior_manager._service_interior._store_room.tag_of(0), _interior_manager._service_interior._store_room.tag_of(1), _interior_manager._service_interior._store_room.tag_of(2), _interior_manager._service_interior._store_room.tag_of(3), _interior_manager._service_interior._store_room.boxes_on(0), _interior_manager._service_interior._store_room.boxes_on(1), _interior_manager._service_interior._store_room.boxes_on(3)]"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', 55.0)"], ["wait", 0.5], ["shot", "wh3_left_rack"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', -50.0)"], ["wait", 0.5], ["shot", "wh4_junk"],
		["eval", "debug_jump_to(1, 22.5)"], ["wait", 2.0], ["eval", "_interior_manager._service_interior._look.set('yaw_deg', 0.0)"], ["wait", 0.5], ["shot", "wh5_night"],
		["key", "Escape"], ["wait", 3.0], ["shot", "wh6_out"],
	],
	# P12d/e: the guest book signed and answered the next night; the Courier asks after a lost guest.
	"gbook": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('browser') != null"], ["wait", 6.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('cerne-jezero.cz/guestbook')"], ["wait", 5.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser')._on_link('guestbook://sign')"], ["wait", 1.0], ["crt_screen", "gb0_form"],
		["eval", "_interior_manager._building_interior._crt_ui.store('guestbook_mine', [{'name': 'Pepa', 'text': 'very nice camp, quiet nights', 'day': 1, 'time': '10:15'}])"],
		["eval", "debug_jump_to(2, 10.0)"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('cerne-jezero.cz/guestbook')"], ["wait", 6.0], ["crt_screen", "gb1_answered"],
		["eval", "CoreRoot"],
	],
	# P12f: the sites each in its own letters and colours.
	"weblooks": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('browser') != null"], ["wait", 6.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('bohemia-online.cz/prace')"], ["wait", 7.0], ["crt_screen", "lk0"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('bohemia-online.cz/chat')"], ["wait", 7.0], ["crt_screen", "lk1"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('kuryr-hlubocany.cz/dnes')"], ["wait", 7.0], ["crt_screen", "lk2"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('tv.bohemia-online.cz')"], ["wait", 7.0], ["crt_screen", "lk3"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('volny.cz/~strasidla')"], ["wait", 7.0], ["crt_screen", "lk4"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('volny.cz/~infravrany')"], ["wait", 7.0], ["crt_screen", "lk5"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('csad-jihlava.cz/380')"], ["wait", 7.0], ["crt_screen", "lk6"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('browser').navigate('jednota-liblice.cz')"], ["wait", 7.0], ["crt_screen", "lk7"],
	],
	# P12h: SectiTo's photograph of your own camp from the air, your tents to count.
	"census_own": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 9000], ["clear", 6, 4, 9, 6], ["build", "tent_1", 7, 5, 0], ["build", "tent_1", 9, 5, 0], ["build", "tent_2", 11, 5, 0], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
		["signal", "program_installed", "census"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.job_add('census', 3)"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('census') != null"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('jobs').current_app()._new_photo()"], ["wait", 2.0], ["crt_screen", "co0_own"],
		["eval", "[_interior_manager._building_interior._crt_ui.app_of('jobs').current_app()._own, _interior_manager._building_interior._crt_ui.app_of('jobs').current_app()._answer]"],
		["eval", "[get_node_or_null('CampWebcam') != null, get_node('CampWebcam').aerial != null, get_node('CampWebcam').aerial_fresh, get_node('CampWebcam')._mode, get_node('CampWebcam')._wait, _interior_manager._building_interior._crt_ui.app_of('jobs').current_app()._own_tex != null]"],
	],
	# R1 (co-op from a loaded sandbox save, day 3: no mail at all): the mail before and after a load.
	"mailload": [
		["wait_menu"], ["call", "_on_menu_new_camp", ["Load", 4242, false, true, {}]], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 9000],
		["clear", 7, 3, 7, 5], ["build", "tent_1", 8, 5, 0], ["build", "tent_1", 10, 5, 0], ["build", "cabin_1", 12, 5, 0], ["prep_all"], ["wait", 0.5],
		["eval", "time_system.set('game_hours_per_real_second', 0.5)"], ["wait", 40.0], ["eval", "[_day_index, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/EmailManager')._last_tick_signature]"],
		["call", "request_manual_save", ["check"]], ["wait", 0.5],
		["call", "_enter_main_menu", []], ["wait_menu"], ["wait", 1.0],
		["call", "_on_menu_continue_pressed", []], ["wait_gameplay"], ["wait", 1.5], ["eval", "[_day_index, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/EmailManager')._last_tick_signature]"],
		["eval", "_interior_manager._building_interior.close_interior()"],
		["eval", "time_system.set('game_hours_per_real_second', 0.5)"], ["wait", 40.0], ["eval", "[_day_index, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/EmailManager')._last_tick_signature]"],
	],
	# Debug: the save in the scratch file (--save=PATH), loaded, the clock on, the mail roll printed.
	"mailreal": [
		["wait_menu"], ["eval", "_start_loaded_game_from_path('user://debug/manual.ccs2save.json')"], ["call", "_start_game_from_menu", []], ["wait_gameplay"], ["wait", 1.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["eval", "time_system.set('game_hours_per_real_second', 0.4)"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
		["wait", 6.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/GuestManager').get_bed_metrics(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager').reputation, get_node('/root/EmailManager')._goggle_pull(_day_index), time_system.get('game_hours_per_real_second'), get_tree().paused]"],
	],
	# Developer mode's Night / morning (was the debug menu's N) twice a day: the skipped hours roll the mail too.
	"debugskip": [
		["wait_menu"], ["call", "_on_menu_new_camp", ["Skip", 4242, false, true, {}]], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 9000],
		["clear", 7, 3, 7, 5], ["build", "tent_1", 8, 5, 0], ["build", "tent_1", 10, 5, 0], ["build", "cabin_1", 12, 5, 0], ["prep_all"], ["wait", 0.5], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager')._last_hourly_roll_signature]"],
		["eval", "_dev_mode.act('night_or_day')"], ["wait", 0.5], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager')._last_hourly_roll_signature]"],
		["eval", "_dev_mode.act('night_or_day')"], ["wait", 0.5], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager')._last_hourly_roll_signature]"],
		["eval", "_dev_mode.act('night_or_day')"], ["wait", 0.5], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager')._last_hourly_roll_signature]"],
		["eval", "_dev_mode.act('night_or_day')"], ["wait", 0.5], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager')._last_hourly_roll_signature]"],
		["eval", "_dev_mode.act('night_or_day')"], ["wait", 0.5], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager')._last_hourly_roll_signature]"],
		["eval", "_dev_mode.act('night_or_day')"], ["wait", 0.5], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._count_unactioned_customer_mails(), get_node('/root/EmailManager')._last_hourly_roll_signature]"],
	],
	# Playtest 14. 11. (co-op): a single-player sandbox camp saved, then hosted for two.
	"mailcoop": [
		["wait_menu"], ["call", "_on_menu_new_camp", ["Load", 4242, false, true, {}]], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 9000],
		["clear", 7, 3, 7, 5], ["build", "tent_1", 8, 5, 0], ["build", "tent_1", 10, 5, 0], ["build", "cabin_1", 12, 5, 0], ["prep_all"], ["wait", 0.5],
		["eval", "time_system.set('game_hours_per_real_second', 0.5)"], ["wait", 30.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/EmailManager')._last_tick_signature, get_node('/root/Coop').role, time_system.get('game_hours_per_real_second'), get_node('/root/GuestManager').get_bed_metrics()]"],
		["call", "request_manual_save", ["check"]], ["wait", 0.5],
		["call", "_enter_main_menu", []], ["wait_menu"], ["wait", 1.0],
		["eval", "_on_menu_coop_host_saved(get_node('/root/SaveManager').get_latest_save_path())"], ["wait_gameplay"], ["wait", 1.5], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/EmailManager')._last_tick_signature, get_node('/root/Coop').role, time_system.get('game_hours_per_real_second'), get_node('/root/GuestManager').get_bed_metrics()]"],
		["eval", "_interior_manager._building_interior.close_interior()"],
		["eval", "time_system.set('game_hours_per_real_second', 0.5)"], ["wait", 20.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/EmailManager')._last_tick_signature, get_node('/root/Coop').role, time_system.get('game_hours_per_real_second'), get_node('/root/GuestManager').get_bed_metrics()]"], ["wait", 20.0], ["eval", "[_day_index, _time_of_day_hours, get_node('/root/EmailManager').inbox.size(), get_node('/root/EmailManager')._scheduled_mails.size(), get_node('/root/EmailManager')._last_hourly_roll_signature, get_node('/root/EmailManager')._last_tick_signature, get_node('/root/Coop').role, time_system.get('game_hours_per_real_second'), get_node('/root/GuestManager').get_bed_metrics()]"],
	],
	# Out of the office's front door with W held (playtest 13. 11.): walking on, no stop.
	"walkout_w": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["press", "move_forward"],
		["eval", "_interior_manager._building_interior._extras.go_out_front()"], ["wait", 1.0],
		["eval", "[_player.velocity.length(), _player.controls_enabled, _player.global_position, _player.collision_mask, _interior_manager._building_interior.visible]"], ["wait", 1.0],
		["eval", "[_player.velocity.length(), _player.controls_enabled, _player.global_position, _player.collision_mask, _interior_manager._building_interior.visible]"], ["wait", 0.5],
		["eval", "[_player.velocity.length(), _player.controls_enabled, _player.global_position, _player.collision_mask, _interior_manager._building_interior.visible]"], ["wait", 0.5],
		["eval", "[_player.velocity.length(), _player.controls_enabled, _player.global_position, _player.collision_mask, _interior_manager._building_interior.visible]"], ["shot", "ww0_out"],
		["release", "move_forward"],
	],
	"shed": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "debug_jump_to(2, 22.0)"], ["wait", 1.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('power_generator'))"], ["wait", 1.2], ["shot", "s0_set_room"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', -35.0)"], ["wait", 0.8], ["shot", "s1_junk"],
		["eval", "_interior_manager._service_interior._shed._try_door() if false else _interior_manager._service_interior._shed.try_door()"],
		["wait", 0.5], ["shot", "s2_blocked"],
		["eval", "_interior_manager._service_interior._shed.shove('locker')"], ["wait", 0.6],
		["eval", "_interior_manager._service_interior._shed.shove('boxes')"], ["wait", 0.6],
		["eval", "_interior_manager._service_interior._shed.shove('mattress')"], ["wait", 0.8], ["shot", "s3_cleared"],
		["eval", "_interior_manager._service_interior._shed.try_door()"], ["wait", 0.6], ["shot", "s4_locked"],
		["eval", "camp_office.set('has_shed_key', true)"], ["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * 0.5)"], ["eval", "_interior_manager._service_interior._shed.try_door()"], ["wait", 1.2], ["shot", "s5_switch_room"], ["eval", "[_interior_manager._service_interior._interior_camera.global_position, _interior_manager._service_interior._interior_camera.global_rotation_degrees, _interior_manager._service_interior._active_subroom, _interior_manager._service_interior._shed.board_root.global_position]"],
		["eval", "_night_jobs.set('breaker_tripped', true)"], ["eval", "_night_jobs.changed.emit()"], ["wait", 0.6], ["shot", "s6_switch_room_dark"],
		["eval", "open_breaker_board()"], ["wait", 0.8], ["shot", "s7_board"],
	],
	"boat": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * 0.5)"],
		["eval", "_lake_trip._start_rowing('far')"], ["wait", 1.0], ["shot", "w0_in_boat"], ["eval", "[_lake_trip._cam.global_position, _lake_trip._cam.global_rotation_degrees, _lake_trip._lake_node().far_jetty_end, _lake_trip._lake_node().boat.global_position, get_viewport().get_camera_3d(), _lake_trip._cam.get_viewport(), _player.global_position]"],
		["keyhold", "W", true], ["wait", 4.0], ["shot", "w1_rowing"], ["keyhold", "W", false],
		["eval", "_lake_trip.set('_dest', 'far')"], ["eval", "_lake_trip._arrive()"], ["wait", 1.0], ["shot", "w2_far_shore"],
		["eval", "_lake_trip._look.set('yaw_deg', 150.0)"], ["wait", 0.8], ["shot", "w3_camp_across"],
		["eval", "_lake_trip._look.set('yaw_deg', 0.0)"], ["wait", 0.5],
		["eval", "_lake_trip._open_logbook()"], ["wait", 0.6], ["shot", "w4_logbook"],
		["eval", "_lake_trip._logbook._clicked('right')"], ["eval", "_lake_trip._logbook._clicked('right')"], ["wait", 0.3], ["shot", "w5_logbook_1993"],
		["eval", "_lake_trip._logbook.close_view()"], ["wait", 0.5],
		["eval", "_lake_trip._cast()"], ["wait", 0.8], ["shot", "w6_float"],
		["eval", "_lake_trip._land()"], ["wait", 0.5], ["shot", "w7_catch"],
		["eval", "debug_jump_to(1, 23.0)"], ["wait", 1.5], ["shot", "w8_far_night"],
		["eval", "_lake_trip._look.set('yaw_deg', 150.0)"], ["wait", 0.8], ["shot", "w9_camp_night"],
	],
	"nightboat": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "debug_jump_to(3, 22.5)"], ["wait", 1.0],
		["eval", "_lake_trip._start_rowing('far')"], ["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false],
		["eval", "_lake_trip._night._start('lantern')"], ["wait", 2.5], ["shot", "n0_lantern"],
		["eval", "_lake_trip._night._stop_active()"], ["eval", "_lake_trip._night._start('fog')"], ["wait", 6.0], ["shot", "n1_fog"],
		["eval", "_lake_trip._night._stop_active()"], ["wait", 0.5], ["eval", "_lake_trip._night._start('hand')"], ["wait", 1.0], ["shot", "n2_hand"],
		["wait", 3.0], ["eval", "_lake_trip._night._start('knock')"], ["wait", 1.0], ["shot", "n3_knock"],
	],
	"reception": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4], ["shot", "r0_desk"], ["money", 90000], ["clear", 8, 5, 6, 5], ["build", "tent_1", 9, 6, 0], ["build", "tent_1", 11, 6, 0], ["build", "cabin_1", 9, 8, 0], ["build", "toilet_block", 12, 8, 0], ["wait", 0.6],
		["eval", "_interior_manager._building_interior._set_window_view_live(true)"], ["wait", 0.6],
		["eval", "_interior_manager._building_interior._window_vp.get_texture().get_image().save_png('C:/Users/arnold/AppData/Local/Temp/claude/C--grimroot/5d9ab3a2-8011-5b82-9b20-9c1451cbc175/scratchpad/winview.png')"], ["shot", "r0b_desk_camp"], ["eval", "[_interior_manager._building_interior._window_cam.global_position, -_interior_manager._building_interior._window_cam.global_transform.basis.z, debug_structure_of_type('main_building').global_position, grid_manager.get_map_center_world()]"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 65.0)"], ["wait", 0.8], ["shot", "r1_left"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -65.0)"], ["wait", 0.8], ["shot", "r2_right"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('power_generator'))"], ["wait", 1.2], ["shot", "r3_generator"],
	],
	"lake": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["player", 11, 25, 180.0], ["wait", 4.5], ["shot", "l0_lake_day"],
		["player", 3, 24, 150.0], ["wait", 0.8], ["shot", "l1_lake_side"],
		["eval", "debug_jump_to(2, 6.6)"], ["player", 11, 25, 180.0], ["wait", 4.5], ["shot", "l2_lake_dawn"],
		["eval", "debug_jump_to(2, 22.5)"], ["wait", 4.5], ["shot", "l3_lake_night"],
	],
	"cornmaze": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "debug_goto_corn_gate(4.0)"], ["wait", 1.2], ["shot", "c0_gate_from_camp"],
		["eval", "debug_goto_corn_gate(-0.6)"], ["wait", 1.5], ["shot", "c1_gate_open"],
		["eval", "debug_goto_corn_gate(-9.0)"], ["wait", 1.0], ["shot", "c2_maze_mouth"],
		["eval", "debug_corn_overview()"], ["wait", 1.0], ["shot", "c3_maze_above"],
	],
	"autumn": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "debug_jump_to(1, 18.2)"], ["player", 15, 4, 180.0], ["wait", 3.0], ["shot", "a0_day1_evening"],
		["eval", "debug_jump_to(10, 13.0)"], ["wait", 3.0], ["shot", "a1_day10"],
		["eval", "debug_jump_to(18, 15.0)"], ["wait", 3.0], ["shot", "a2_day18"],
		["eval", "debug_jump_to(24, 11.0)"], ["eval", "weather_system.set_weather(2)"], ["wait", 3.0], ["shot", "a3_day24_fog"],
		["eval", "debug_jump_to(28, 10.0)"], ["eval", "weather_system.set_weather(4)"], ["wait", 4.0], ["shot", "a4_day28_snow"], ["eval", "is_snowing()"],
		["eval", "debug_jump_to(30, 21.0)"], ["eval", "weather_system.set_weather(3)"], ["wait", 4.0], ["shot", "a5_day30_night"],
	],
	"cornwalk": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "debug_corn_spot('exit')"], ["wait", 1.5], ["shot", "w0_exit"], ["eval", "debug_player_y()"],
		["eval", "debug_corn_spot('strip')"], ["wait", 1.5], ["shot", "w1_strip"], ["eval", "debug_player_y()"],
		["eval", "debug_corn_spot('hut')"], ["wait", 1.5], ["shot", "w2_hut"], ["eval", "debug_player_y()"],
		["eval", "debug_corn_overview()"], ["wait", 1.0], ["shot", "w3_above"],
	],
	"cornhunt": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "tent_1", 17, 4, 0], ["prep_all"], ["book", "Pepa", "drunk", 1, 2, 0], ["hours", 0.1], ["wait", 1.5],
		["eval", "debug_jump_to(1, 23.0)"], ["wait", 1.0],
		["eval", "start_corn_hunt({})"], ["eval", "[_corn_hunt.guest_name, _corn_hunt._guest.global_position, _corn_field().scarecrow.global_position]"],
		["eval", "debug_goto_corn_gate(-3.0)"], ["wait", 2.0], ["shot", "h0_corn_night"],
		["eval", "debug_corn_face(_corn_hunt._trail[0].global_position, 3.0)"], ["wait", 1.0], ["shot", "h0b_trail"],
		["eval", "_pda.set('force_open', true)"], ["wait", 1.0], ["shot", "h0c_map"], ["eval", "_pda.set('force_open', false)"], ["wait", 0.5],
		["eval", "debug_corn_face(_corn_hunt._guest.global_position, 3.0)"], ["wait", 1.5], ["shot", "h1_found"],
		["eval", "debug_corn_face(_corn_field().scarecrow.global_position, 4.0)"], ["wait", 1.0], ["shot", "h2_scarecrow"],
		["eval", "_corn_hunt.set('_following', true)"], ["eval", "debug_goto_corn_gate(3.0)"], ["eval", "_corn_hunt._guest.set('global_position', Vector3(_corn_field().fence_x + 1.5, 0.0, _corn_field().gate_z))"], ["wait", 1.0],
		["eval", "[_corn_hunt == null, _corn_job]"], ["shot", "h3_rescued"],
	],
	"workhand": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["player", 14, 6, 180.0], ["eval", "_hud_manager.set_work_progress('REPAIRING TOILETS', 0.4)"], ["wait", 0.6], ["shot", "w0_wrench"], ["eval", "[_hud_manager._work_hand != null, _hud_manager._hint_layer.visible, _hud_manager._work_hand.size, _hud_manager._work_hand._raise, _hud_manager._work_hand._active, _hud_manager._work_hand._tex]"],
		["eval", "_hud_manager.clear_work_progress()"], ["wait", 0.5], ["eval", "_hud_manager.set_work_progress('BAGGING RUBBISH', 0.4)"], ["wait", 0.7], ["shot", "w1_bag"],
	],
	"slop": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["book", "Lads", "drunk", 2, 2, 0], ["hours", 0.05], ["checkin"], ["hours", 49.0], ["wait", 1.0],
		["gm", "get_room_state", "17:4"], ["open_room", 17, 4], ["wait", 1.2], ["aim_task", "_cabin_interior", "pail"], ["wait", 0.6], ["shot", "sl0_slop"],
		["lmb", true], ["wait", 2.6], ["lmb", false], ["wait", 0.5], ["shot", "sl1_emptied"],
	],
	"mess": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5], ["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["book", "Lads", "drunk", 3, 2, 0], ["hours", 0.05], ["checkin"], ["hours", 49.0], ["wait", 1.0],
		["gm", "get_room_state", "17:4"], ["open_room", 17, 4], ["wait", 1.2], ["eval", "_interior_manager._cabin_interior._look.set('pitch_deg', -24.0)"], ["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 0.0)"], ["wait", 0.8], ["shot", "m0_after_lads"],
		["eval", "_interior_manager._cabin_interior._prep.tasks.debug_probe()"],
		["clean_room", "_cabin_interior"], ["shot", "m1_main_clean"],
		["eval", "_interior_manager._cabin_interior._switch_cabin_room(1)"], ["wait", 2.8], ["shot", "m2_bathroom"],
		["eval", "_interior_manager._cabin_interior._prep.tasks.debug_probe()"],
		["clean_room", "_cabin_interior"], ["wait", 0.5], ["shot", "m3_ready"], ["gm", "get_room_state", "17:4"],
	],
	# The best cabin's bathroom after the lads, from its doorway (1. 11.: the toilet out
	# from behind the shower curtain): straight in, turned left and right, then cleaned.
	"bathmess": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 90000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 0.5],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_2', 'cabin_3', 0)"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["book", "Lads", "drunk", 3, 2, 0], ["hours", 0.05], ["checkin"], ["hours", 49.0], ["wait", 1.0],
		["gm", "get_room_state", "17:4"], ["open_room", 17, 4], ["wait", 1.2],
		["eval", "_interior_manager._cabin_interior._walk_to('bathroom')"], ["wait", 2.8], ["shot", "bm0_bathroom"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 40.0)"], ["wait", 0.6], ["shot", "bm1_left"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', -40.0)"], ["wait", 0.6], ["shot", "bm2_right"],
		["eval", "_interior_manager._cabin_interior._prep.tasks.debug_probe()"],
		["aim_task", "_cabin_interior", "wc"], ["wait", 0.4], ["shot", "bm3_toilet"],
		["eval", "_interior_manager._cabin_interior._prep.tasks._target_under_cursor()"],
		["clean_room", "_cabin_interior"], ["wait", 0.5], ["shot", "bm4_clean"], ["gm", "get_room_state", "17:4"],
	],
	"blockclean": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "toilet_block", 17, 4, 0], ["clear", 16, 9, 4, 4], ["build", "shower_block", 17, 10, 0], ["wait", 0.5],
		["condition", 17, 4, 0.2], ["break", 17, 4], ["condition", 17, 10, 0.45], ["wait", 0.6],
		["player", 17, 6, 0.0], ["eval", "_player.rotate_y(PI)"], ["wait", 0.8], ["eval", "_hud_manager._hint_label.text if _hud_manager.get('_hint_label') != null else ''"], ["shot", "k0_outside_hint"],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "k1_toilets_center"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.debug_probe()"],
		["clean_room", "_service_interior"],
		["eval", "_interior_manager._service_interior._apply_service_subroom('left')"], ["wait", 0.6], ["shot", "k2_toilets_left"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.debug_probe()"], ["clean_room", "_service_interior"],
		["eval", "_interior_manager._service_interior._apply_service_subroom('right')"], ["wait", 0.6], ["shot", "k3_toilets_right"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.debug_probe()"], ["clean_room", "_service_interior"],
		["wait", 0.4], ["shot", "k4_toilets_done"],
		["eval", "[CoreRoot.get_state().grid.cells[Vector2i(17, 4)].get('maintenance'), CoreRoot.get_state().failures.keys(), CoreRoot.get_state().money]"],
		["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.8],
		["open_room", 17, 10], ["wait", 1.2], ["shot", "k5_showers_center"], ["clean_room", "_service_interior"],
		["eval", "_interior_manager._service_interior._apply_service_subroom('left')"], ["wait", 0.6], ["shot", "k6_showers_left"], ["clean_room", "_service_interior"],
		["eval", "_interior_manager._service_interior._apply_service_subroom('right')"], ["wait", 0.6], ["clean_room", "_service_interior"], ["wait", 0.4], ["shot", "k7_showers_done"],
		["eval", "CoreRoot.get_state().grid.cells[Vector2i(17, 10)].get('maintenance')"],
	],
	"day": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 20000], ["clear", 6, 6, 5, 5], ["build", "restaurant", 7, 7, 0], ["clear", 12, 6, 5, 5], ["build", "cabin_1", 13, 7, 0], ["build", "tent_1", 15, 7, 0],
		["clear", 6, 12, 5, 4], ["build", "path", 7, 13, 0], ["build", "path", 8, 13, 0], ["build", "path", 9, 13, 0], ["build", "bonfire", 12, 13, 0],
		["prep_all"], ["book", "Novak family", "family", 3, 3, 0], ["book", "Kojot", "tramp", 2, 3, 0], ["book", "Vlasta", "picker", 1, 3, 0], ["hours", 0.05], ["checkin"], ["hours", 1.0], ["wait", 1.0],
		["eval", "_day_events.debug_start('litter')"], ["eval", "_day_events.debug_goto(2.2)"], ["wait", 1.0], ["shot", "d0_litter"],
		["keyhold", "E", true], ["wait", 2.2], ["keyhold", "E", false], ["wait", 0.4], ["shot", "d1_litter_done"],
		["eval", "_day_events.debug_start('raccoons')"], ["eval", "_day_events.debug_goto(2.4)"], ["wait", 1.0], ["shot", "d2_raccoons"], ["key", "E"], ["wait", 0.5],
		["eval", "_day_events.debug_start('delivery')"], ["eval", "_day_events.debug_goto(5.0)"], ["wait", 1.0], ["shot", "d3_van"], ["key", "E"], ["wait", 0.5],
		["eval", "_day_events.debug_start('lost_kid')"], ["eval", "_day_events.debug_goto(2.6)"], ["wait", 1.0], ["shot", "d4_kid"], ["key", "E"], ["wait", 0.5],
		["eval", "_day_events.debug_start('tree')"], ["eval", "_day_events.debug_goto(3.0)"], ["wait", 1.0], ["shot", "d5_tree"],
		["eval", "_day_events.debug_start('noise')"], ["wait", 0.5], ["shot", "d6_noise_paged"],
		["eval", "_day_events.open_events().map(func(e): return [e.kind, e.state])"],
		["hours", 6.0], ["wait", 1.0], ["eval", "_day_events._events.map(func(e): return [e.kind, e.state])"],
	],
	"gallery": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 90000], ["hours", 3.0],
		["clear", 0, 3, 5, 5], ["clear", 5, 3, 5, 5], ["clear", 10, 3, 5, 5], ["clear", 15, 3, 5, 5],
		["clear", 0, 8, 5, 4], ["clear", 5, 8, 5, 4], ["clear", 10, 8, 5, 4], ["clear", 15, 8, 5, 4],
		["clear", 0, 12, 5, 5], ["clear", 5, 12, 5, 5], ["clear", 10, 12, 5, 5], ["clear", 15, 12, 5, 5],
		["build", "tent_1", 1, 4, 0], ["build", "tent_2", 3, 4, 0], ["build", "tent_3", 5, 4, 0], ["build", "toilet_block", 7, 4, 0],
		["build", "shower_block", 9, 4, 0], ["build", "power_generator", 11, 4, 0], ["build", "sewer", 13, 4, 0], ["build", "bonfire", 15, 4, 0], ["build", "lamp_post", 17, 4, 0],
		["build", "cabin_1", 1, 8, 0], ["build", "cabin_2", 5, 8, 0], ["build", "cabin_3", 9, 8, 0], ["build", "pub", 13, 8, 0],
		["build", "restaurant", 1, 12, 0], ["build", "vecerka", 5, 12, 0], ["build", "caravan_1", 9, 12, 0], ["build", "sports_field", 13, 12, 0],
		["build", "lake_slide", 1, 15, 0], ["build", "dumpsters", 5, 15, 0], ["wait", 1.5],
		["view", 1, 4, 1, 1, 3.2, 20], ["wait", 0.5], ["shot", "g_tent_1"], ["view", 3, 4, 1, 1, 3.2, 20], ["wait", 0.5], ["shot", "g_tent_2"],
		["view", 5, 4, 1, 1, 3.2, 20], ["wait", 0.5], ["shot", "g_tent_3"], ["view", 7, 4, 1, 1, 4.0, 25], ["wait", 0.5], ["shot", "g_toilet"],
		["view", 9, 4, 1, 1, 4.0, 25], ["wait", 0.5], ["shot", "g_shower"], ["view", 11, 4, 1, 1, 4.0, 25], ["wait", 0.5], ["shot", "g_generator"],
		["view", 13, 4, 1, 1, 3.5, 25], ["wait", 0.5], ["shot", "g_sewer"], ["view", 15, 4, 1, 1, 3.0, 25], ["wait", 0.5], ["shot", "g_bonfire"],
		["view", 1, 8, 2, 2, 6.0, 25], ["wait", 0.5], ["shot", "g_cabin_1"], ["view", 5, 8, 2, 2, 6.0, 25], ["wait", 0.5], ["shot", "g_cabin_2"],
		["view", 9, 8, 2, 2, 6.0, 25], ["wait", 0.5], ["shot", "g_cabin_3"], ["view", 13, 8, 2, 2, 6.5, 25], ["wait", 0.5], ["shot", "g_pub"],
		["view", 1, 12, 2, 2, 6.5, 25], ["wait", 0.5], ["shot", "g_restaurant"], ["view", 5, 12, 2, 2, 6.5, 25], ["wait", 0.5], ["shot", "g_vecerka"],
		["view", 9, 12, 2, 1, 5.0, 25], ["wait", 0.5], ["shot", "g_caravan"], ["view", 13, 12, 2, 1, 6.0, 25], ["wait", 0.5], ["shot", "g_sports"],
		["view", 1, 15, 2, 1, 5.0, 25], ["wait", 0.5], ["shot", "g_slide"], ["view", 5, 15, 1, 1, 3.0, 25], ["wait", 0.5], ["shot", "g_dumpsters"],
		["view", 9, 0, 2, 2, 7.0, 25], ["wait", 0.5], ["shot", "g_reception"],
	],
	"interiors": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["money", 90000],
		["clear", 0, 3, 5, 5], ["clear", 5, 3, 5, 5], ["clear", 10, 3, 5, 5], ["clear", 0, 8, 5, 4], ["clear", 5, 8, 5, 4], ["clear", 10, 8, 5, 4],
		["build", "toilet_block", 1, 4, 0], ["build", "shower_block", 3, 4, 0], ["build", "pub", 6, 4, 0], ["build", "restaurant", 10, 4, 0],
		["build", "vecerka", 1, 8, 0], ["wait", 1.0],
		["open_room", 1, 4], ["wait", 1.2], ["shot", "i_toilets"], ["eval", "_interior_manager._service_interior._apply_service_subroom('left')"], ["wait", 0.5], ["shot", "i_toilets_l"], ["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.6],
		["open_room", 3, 4], ["wait", 1.2], ["shot", "i_showers"], ["eval", "_interior_manager._service_interior._apply_service_subroom('left')"], ["wait", 0.5], ["shot", "i_showers_l"], ["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.6],
		["open_room", 6, 4], ["wait", 1.2], ["shot", "i_pub"], ["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.6],
		["open_room", 10, 4], ["wait", 1.2], ["shot", "i_rest"], ["eval", "_interior_manager._service_interior._apply_service_subroom('kitchen')"], ["wait", 0.5], ["shot", "i_rest_kitchen"], ["eval", "_interior_manager._service_interior._set_restaurant_room('basement', true)"], ["wait", 0.5], ["shot", "i_rest_cellar"], ["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.6],
		["open_room", 1, 8], ["wait", 1.2], ["shot", "i_shop"], ["eval", "_interior_manager._service_interior._apply_service_subroom('storage')"], ["wait", 0.5], ["shot", "i_shop_storage"], ["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.6],
		["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["clear", 21, 3, 3, 3], ["build", "tent_1", 22, 4, 0], ["wait", 0.5],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 0.5], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["open_room", 22, 4], ["wait", 1.2], ["shot", "i_tent"], ["eval", "_interior_manager._tent_interior.close_tent()"], ["wait", 0.6],
		["clear", 21, 8, 3, 3], ["build", "sewer", 22, 9, 0], ["wait", 0.5], ["open_room", 22, 9], ["wait", 1.2], ["shot", "i_sewer"], ["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.6],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "i_cabin"], ["eval", "_interior_manager._cabin_interior._switch_cabin_room(1)"], ["wait", 2.8], ["shot", "i_cabin_bath"],
	],
	"prepcabin": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5], ["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 0.5], ["gm", "get_room_state", "17:4"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8], ["open_room", 17, 4], ["wait", 1.2], ["shot", "q0_cabin_messy"],
		["aim_task", "_cabin_interior", "bed"], ["wait", 0.4], ["shot", "q1_hover_bed"],
		["lmb", true], ["wait", 2.4], ["lmb", false], ["wait", 0.4],
		["clean_room", "_cabin_interior"], ["wait", 0.4], ["shot", "q3_main_done"],
		["eval", "_interior_manager._cabin_interior._switch_cabin_room(1)"], ["wait", 2.8], ["shot", "q4_bathroom_dirty"],
		["aim_task", "_cabin_interior", "wc"], ["wait", 0.3], ["lmb", true], ["wait", 1.2], ["shot", "q5_scrubbing"], ["wait", 1.1], ["shot", "q5b_poof"], ["wait", 0.2], ["lmb", false], ["wait", 0.5],
		["clean_room", "_cabin_interior"], ["wait", 0.35], ["shot", "q6_cabin_ready"],
	],
	# Room work you slip off (TODO S17): the bed held a moment and let go keeps what was
	# done; held again, the pointer dragged right off it to the screen's corner, the work
	# goes on to the end. Read the evals: the kept share, then the bed done.
	"prepslip": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5], ["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8], ["open_room", 17, 4], ["wait", 1.2],
		["aim_task", "_cabin_interior", "bed"], ["wait", 0.4], ["shot", "ps0_bed"],
		["lmb", true], ["wait", 0.7], ["lmb", false], ["wait", 0.3],
		["eval", "_interior_manager._cabin_interior._prep.tasks._partial"],
		["aim_task", "_cabin_interior", "bed"], ["wait", 0.4],
		["lmb", true], ["wait", 0.1], ["mouse", 0.03, 0.04], ["wait", 0.3], ["shot", "ps1_slipped_off"],
		["eval", "_interior_manager._cabin_interior._prep.tasks._target_under_cursor()"], ["wait", 1.1],
		["eval", "_interior_manager._cabin_interior._prep.tasks._targets['bed']['done']"], ["lmb", false], ["wait", 0.5], ["shot", "ps2_bed_made"],
		["gm", "get_room_state", "17:4"],
	],
	# The waypoint's mark by the troubles' plates on the right (TODO S32): the day's events
	# up as plates, the nearest one behind you on the right (the mark on the right edge),
	# then off to the right in front.
	# 2. 11. (S7, S8, S19): a new sandbox camp: the district's first mail with its points, its
	# Builder link opening Builder; then thirty beds built at nine and two days of letters
	# taken as they come (SHOT DRIVER letter ...; the beds taken each evening).
	# The booking card (24. 11.): a letter from each kind and a tempting big party, each card
	# on the CRT (a toilet and a fire built, the rest the guests like missing: red).
	"bookingcard": [
		["wait_menu"], ["call", "_on_menu_new_camp", ["Card", 4242, false, true, {}]], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["money", 60000], ["clear", 4, 4, 18, 12],
		["build", "tent_1", 5, 5, 0], ["build", "tent_1", 7, 5, 0], ["build", "tent_1", 9, 5, 0], ["build", "tent_1", 11, 5, 0],
		["build", "tent_1", 13, 5, 0], ["build", "tent_1", 15, 5, 0], ["build", "tent_1", 17, 5, 0], ["build", "tent_1", 5, 7, 0],
		["build", "cabin_1", 5, 9, 0], ["build", "cabin_1", 8, 9, 0], ["build", "toilet_block", 19, 5, 0], ["build", "bonfire", 17, 13, 0],
		["wait", 1.0], ["prep_all"], ["eval", "debug_jump_to(2, 10.0)"], ["wait", 0.5],
		["eval", "debug_mail_booking('quiet_guy')"], ["eval", "debug_mail_booking('drunk')"], ["eval", "debug_mail_booking('cheap_chick')"],
		["eval", "debug_mail_booking('tramp')"], ["eval", "debug_mail_booking('family')"], ["eval", "debug_mail_booking('picker')"],
		["eval", "debug_mail_booking('tramp', true)"],
		["eval", "_interior_manager._building_interior._crt_ui._open_email_app()"], ["wait", 1.5],
		["mail_show", "archetype", "quiet_guy"], ["wait", 0.6], ["crt_screen", "card_quiet"],
		["mail_show", "archetype", "drunk"], ["wait", 0.6], ["crt_screen", "card_drunk"],
		["mail_show", "archetype", "cheap_chick"], ["wait", 0.6], ["crt_screen", "card_chick"],
		["mail_show", "archetype", "family"], ["wait", 0.6], ["crt_screen", "card_family"],
		["mail_show", "archetype", "picker"], ["wait", 0.6], ["crt_screen", "card_picker"],
		["mail_show", "tempting", true], ["wait", 0.6], ["crt_screen", "card_tempting"],
	],
	# Developer mode (scripts/dev/, 1. 12.): the title's line, a developer camp, its panel's every
	# tab, a party called to the barrier.
	"devmode": [
		["auto_checkin", false], ["wait_menu"], ["wait", 2.5], ["shot", "dev_00_menu"],
		["call", "_on_menu_new_camp", ["Developer camp", 4242, false, true, {"dev": true}]], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0], ["clear", 7, 3, 12, 5],
		["build", "cabin_1", 8, 5, 0], ["build", "cabin_1", 11, 5, 0], ["build", "cabin_1", 14, 5, 0], ["prep_all"], ["wait", 0.5],
		["eval", "[_camp_rules.get('dev'), _camp_rules.get('bookings'), get_node('/root/CoreRoot').get_money()]"],
		["eval", "_dev_mode.act('gate')"], ["wait", 0.5],
		["eval", "_dev_mode.panel.set_open(true)"], ["wait", 0.5], ["shot", "dev_01_guests"],
		["eval", "_dev_mode.act('call', ['drunk', 5, 2])"], ["wait", 1.5], ["shot", "dev_02_called"],
		["eval", "_dev_mode.panel._show('events')"], ["wait", 0.4], ["shot", "dev_03_events"],
		["eval", "_dev_mode.panel._show('night')"], ["wait", 0.4], ["shot", "dev_04_night"],
		["eval", "_dev_mode.panel._show('world')"], ["wait", 0.4], ["shot", "dev_05_world"],
		["eval", "_dev_mode.panel._show('time')"], ["wait", 0.4], ["shot", "dev_06_time"],
		["eval", "_dev_mode.panel._show('switches')"], ["wait", 0.4], ["shot", "dev_07_switches"],
		["eval", "_dev_mode.panel._show('staff')"], ["eval", "_dev_mode.act('applicants', [3])"], ["wait", 0.6], ["shot", "dev_07b_staff"],
		["eval", "_dev_mode.panel._show('bag')"], ["eval", "_dev_mode.act('item', ['matches'])"], ["eval", "_dev_mode.act('item', ['kofola'])"], ["eval", "get_tree().get_first_node_in_group('inventory').uses_of('matches') + get_tree().get_first_node_in_group('inventory').uses_of('kofola')"], ["wait", 0.4], ["shot", "dev_07c_bag"],
		["eval", "_dev_mode.panel._show('tools')"], ["wait", 0.4], ["shot", "dev_07d_tools"],
		["eval", "_dev_mode.panel.set_open(false)"], ["wait", 2.0], ["shot", "dev_08_at_gate"],
		["eval", "_dev_mode.builder.set_open(true)"], ["wait", 4.0], ["shot", "dev_09_builder"],
		["eval", "_dev_mode.builder._module._select('cabin_1')"], ["wait", 1.0], ["shot", "dev_10_builder_tool"],
		["eval", "_dev_mode.builder.set_open(false)"], ["wait", 1.0], ["shot", "dev_11_back"],
		["eval", "_dev_mode.freelook.set_open(true)"], ["eval", "_dev_mode.freelook.fly_to(_dev_mode.freelook._cam.global_position + Vector3(0, 7, 4))"], ["wait", 1.0], ["shot", "dev_12_freelook_up"],
		["eval", "_dev_mode.freelook.fly_to(find_child('MainBuilding', true, false).global_position + Vector3(0, 0.2, 0))"], ["wait", 1.0], ["shot", "dev_13_freelook_in"],
		["eval", "_dev_mode.freelook.set_open(false, true)"], ["wait", 1.0], ["eval", "[_player.global_position, find_child('MainBuilding', true, false).global_position]"], ["shot", "dev_14_warden_there"],
		["eval", "_dev_mode.record.open()"], ["wait", 0.5],
		["eval", "_dev_mode.record._strokes.append(PackedVector2Array([Vector2(560, 300), Vector2(640, 260), Vector2(720, 300), Vector2(700, 380), Vector2(600, 390), Vector2(560, 300)]))"],
		["eval", "_dev_mode.record._pen.queue_redraw()"], ["eval", "_dev_mode.record._note.insert_text_at_caret('Dvere recepce: chybi klika, pristi kolo')"], ["wait", 0.5], ["shot", "dev_15_record"],
		["eval", "_dev_mode.record._keep(_dev_mode.record._note.text)"], ["wait", 1.5], ["eval", "[get_tree().paused, _dev_mode.record.is_open()]"], ["shot", "dev_16_after"],
		["eval", "_dev_mode.act('send_away', [get_node('/root/CoreRoot').get_state().guests[0]['id']])"], ["wait", 0.3],
		["eval", "get_node('/root/GuestManager').debug_check_in_party('Pavel Novak', 'family', 4, 2)"], ["hours", 0.4],
		["eval", "_dev_mode.act('labels')"], ["eval", "_dev_mode.freelook.set_open(true)"],
		["eval", "_dev_mode.freelook.fly_to(find_child('MainBuilding', true, false).global_position + Vector3(14, 9, 14), find_child('MainBuilding', true, false).global_position + Vector3(14, 0, 0))"],
		["wait", 1.2], ["shot", "dev_17_labels"], ["eval", "_dev_mode.freelook.set_open(false)"],
		["eval", "_dev_mode.freelook.set_open(true)"],
		["eval", "_dev_mode.freelook.fly_to(_guest_agents._parties.values()[-1]['members'][0].global_position + Vector3(2.5, 1.2, 2.5), _guest_agents._parties.values()[-1]['members'][0].global_position + Vector3(0, 1.0, 0))"],
		["eval", "_dev_mode.lens.set_on(true)"], ["wait", 0.5], ["eval", "_dev_mode.lens.pick_now()"], ["wait", 0.6], ["shot", "dev_18_lens_party"],
		["eval", "_dev_mode.freelook.fly_to(find_child('MainBuilding', true, false).global_position + Vector3(10, 2.5, 0), find_child('MainBuilding', true, false).global_position)"],
		["wait", 0.5], ["eval", "_dev_mode.lens.pick_now()"], ["wait", 0.6], ["shot", "dev_19_lens_building"],
		["eval", "_dev_mode.lens.set_on(false)"], ["eval", "_dev_mode.freelook.set_open(false)"], ["eval", "_dev_mode.act('labels')"],
	],
	# A sponsor (core/systems/sponsor_rules.gd, 1. 12.): its letter in CampMail, accepted by its
	# link, the billboard in Builder 98's catalogue, built, its poster seen in the camp.
	"sponsor": [
		["auto_checkin", false], ["wait_menu"], ["call", "_on_menu_new_camp", ["Sponsor", 4242, false, true, {"dev": true}]], ["wait_gameplay"], ["wait", 1.0],
		["eval", "get_node('/root/EmailManager').offer_sponsor(1, 9, 'beer')"], ["eval", "get_node('/root/EmailManager')._deliver_due_mails(1000000)"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["eval", "_interior_manager._building_interior._crt_ui._open_email_app()"], ["wait", 1.5],
		["mail_show", "offer", "sponsor|beer"], ["wait", 0.6], ["crt_screen", "sp_01_letter"],
		["mail_link", "offer:sponsor|beer"], ["wait", 0.6], ["crt_screen", "sp_02_accepted"],
		["eval", "get_node('/root/CoreRoot').actions.sponsor_books()"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 6.0], ["eval", "debug_close_msgboxes()"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._open_category('decor')"], ["wait", 1.2], ["crt_screen", "sp_03_catalogue"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module.set('_cat_page', 1)"], ["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._open_category('decor')"], ["wait", 1.2], ["crt_screen", "sp_03b_catalogue_page2"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["clear", 4, 4, 12, 10], ["build", "billboard", 9, 8, 0], ["wait", 2.0], ["hours", 0.2], ["wait", 1.5],
		["eval", "get_node('/root/CoreRoot').actions.sponsor_books()"],
		["eval", "_dev_mode.freelook.set_open(true)"],
		["eval", "_dev_mode.freelook.fly_to(grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(2, 2.2, 9), grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(2, 3.0, 0))"],
		["wait", 1.0], ["shot", "sp_04_board"],
		["eval", "_dev_mode.freelook.fly_to(grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(9, 3.5, -9), grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(2, 2.5, 0))"],
		["wait", 1.0], ["shot", "sp_05_board_back"],
		["eval", "_dev_mode.freelook.set_open(false)"],
		# A week's collection: views, then Monday (the ledger pays and writes).
		["eval", "get_node('/root/CoreRoot').actions.sponsor_seen('9:8', 1, 1, 37)"], ["eval", "_sponsor_ledger.tick(1, 5)"], ["eval", "_sponsor_ledger.tick(8, 5)"],
		["eval", "get_node('/root/CoreRoot').actions.sponsor_seen('9:8', 1, 8, 12)"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 3.0],
		["eval", "debug_browser('reklama-hlubocany.cz')"], ["wait", 4.0], ["crt_screen", "sp_06_agency"],
		# At night: its lamps, weak and yellow, the cone, the insects.
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["eval", "_dev_mode.act('to_hour', [22.0])"], ["wait", 1.0],
		# (The insects keep round lamps near you: the warden stood in front of it.)
		["eval", "_player.set('global_position', grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(2, 0.3, 7))"], ["wait", 2.0],
		["eval", "_dev_mode.freelook.set_open(true)"],
		["eval", "_dev_mode.freelook.fly_to(grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(2, 2.4, 12), grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(2, 3.2, 0))"],
		["wait", 2.0], ["shot", "sp_07_night"],
		["eval", "_dev_mode.freelook.fly_to(grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(3.5, 3.4, 5.5), grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(2, 4.2, 0))"],
		["wait", 2.0], ["shot", "sp_08_night_close"],
		["eval", "_dev_mode.freelook.fly_to(grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(0.6, 4.6, 3.0), grid_manager.grid_to_world(Vector2i(9, 8)) + Vector3(0.6, 4.9, 0.6))"],
		["wait", 2.0], ["shot", "sp_09_night_lamp"],
	],
	# The week's tour (email_manager.offer_tour, 25. 11.): the travel agency's letter and its card.
	"tourcard": [
		["wait_menu"], ["call", "_on_menu_new_camp", ["Tour", 4242, false, true, {}]], ["wait_gameplay"], ["wait", 1.0],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["money", 60000], ["clear", 4, 4, 18, 12],
		["build", "cabin_1", 5, 5, 0], ["build", "cabin_1", 8, 5, 0], ["build", "cabin_1", 11, 5, 0], ["build", "cabin_1", 14, 5, 0],
		["build", "cabin_1", 5, 9, 0], ["build", "cabin_1", 8, 9, 0], ["build", "cabin_1", 11, 9, 0], ["build", "cabin_1", 14, 9, 0],
		["wait", 1.0], ["prep_all"], ["eval", "debug_jump_to(3, 10.0)"], ["wait", 0.5],
		["eval", "debug_mail_tour()"],
		["eval", "_interior_manager._building_interior._crt_ui._open_email_app()"], ["wait", 1.5],
		["mail_show", "by_bus", true], ["wait", 0.6], ["crt_screen", "card_tour"],
	],
	"bookings": [
		["wait_menu"], ["call", "_on_menu_new_camp", ["Bookings", 4242, false, true, {}]], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_time_of_day_string()"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["eval", "_interior_manager._building_interior._crt_ui._open_email_app()"], ["wait", 1.5],
		["mail_show", "subject", "Opening of the camp"], ["wait", 0.8], ["crt_screen", "m0_first_mail"],
		["mail_link", "app:builder"], ["wait", 2.0], ["eval", "debug_close_msgboxes()"], ["wait", 0.5], ["crt_screen", "m1_builder_from_link"],
		["money", 60000], ["clear", 4, 4, 18, 12],
		["build", "tent_1", 5, 5, 0], ["build", "tent_1", 7, 5, 0], ["build", "tent_1", 9, 5, 0], ["build", "tent_1", 11, 5, 0], ["build", "tent_1", 13, 5, 0], ["build", "tent_1", 15, 5, 0], ["build", "tent_1", 17, 5, 0],
		["build", "tent_1", 5, 7, 0], ["build", "tent_1", 7, 7, 0], ["build", "tent_1", 9, 7, 0], ["build", "tent_1", 11, 7, 0], ["build", "tent_1", 13, 7, 0], ["build", "tent_1", 15, 7, 0], ["build", "tent_1", 17, 7, 0],
		["build", "cabin_1", 5, 9, 0], ["build", "cabin_1", 8, 9, 0], ["build", "cabin_1", 11, 9, 0], ["build", "cabin_1", 14, 9, 0],
		["build", "cabin_1", 5, 12, 0], ["build", "cabin_1", 8, 12, 0], ["build", "cabin_1", 11, 12, 0], ["build", "cabin_1", 14, 12, 0],
		["build", "toilet_block", 19, 5, 0], ["build", "toilet_block", 19, 9, 0], ["build", "shower_block", 19, 7, 0],
		["build", "corn_stand", 17, 10, 0], ["build", "bonfire", 17, 13, 0],
		["wait", 1.0], ["prep_all"], ["gm", "get_bed_metrics"],
		["eval", "debug_jump_to(1, 9.0)"], ["wait", 0.5], ["auto_accept", true], ["timescale", 8.0],
		["until", "_day_index >= 1 and _time_of_day_hours >= 14.0", 200.0], ["prep_all"], ["gm", "get_bed_metrics"],
		["until", "_day_index >= 1 and _time_of_day_hours >= 20.0", 200.0], ["timescale", 1.0], ["prep_all"],
		["gm", "get_bed_metrics"], ["eval", "_time_of_day_string()"],
		["eval", "_interior_manager._building_interior._crt_ui._open_email_app()"], ["wait", 1.0], ["crt_screen", "m2_inbox_day1"],
		["timescale", 8.0], ["until", "_day_index >= 2 and _time_of_day_hours >= 14.0", 400.0], ["prep_all"],
		["until", "_day_index >= 2 and _time_of_day_hours >= 20.0", 200.0], ["timescale", 1.0],
		["gm", "get_bed_metrics"], ["eval", "[_day_index, _time_of_day_string()]"],
	],
	"hudmarks": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["eval", "_day_events.debug_start('litter')"], ["eval", "_day_events.debug_start('raccoons')"], ["eval", "_day_events.debug_start('tree')"],
		["eval", "_day_events.debug_start('lost_kid')"], ["eval", "_day_events.debug_start('delivery')"],
		["eval", "_day_events.debug_goto(14.0)"], ["wait", 1.5], ["shot", "hm0_ahead"],
		["eval", "_player.rotate_y(2.4)"], ["wait", 1.0], ["shot", "hm1_behind_right"],
		["eval", "_player.rotate_y(-1.1)"], ["wait", 1.0], ["shot", "hm2_off_right"],
	],
	"saveload": [
		["wait_menu"], ["wait", 1.0], ["shot", "01_menu"],
		["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["money", 5000], ["clear", 7, 3, 5, 5],
		["build", "tent_1", 8, 5, 0], ["build", "toilet_block", 10, 5, 0], ["wait", 0.5],
		["prep_all"], ["book", "Pepa", "drunk", 1, 3], ["condition", 10, 5, 0.4],
		["hours", 26.0], ["wait", 1.0],
		["eval", "get_upkeep_snapshot()['rows'].size()"],
		["eval", "get_electricity_ui_snapshot()['unpaid_count']"],
		["eval", "GuestManager.get_bed_metrics()"],
		["eval", "_day_index"],
		["call", "request_manual_save", ["check"]], ["wait", 0.5],
		["call", "_enter_main_menu", []], ["wait_menu"], ["wait", 1.0],
		["call", "_on_menu_continue_pressed", []], ["wait_gameplay"], ["wait", 1.5],
		["eval", "get_upkeep_snapshot()['rows'].size()"],
		["eval", "get_electricity_ui_snapshot()['unpaid_count']"],
		["eval", "GuestManager.get_bed_metrics()"],
		["eval", "_day_index"],
		["shot", "99_after_load"],
	],
	"blood": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["player", 9, 4, 180.0], ["wait", 0.5],
		["call", "damage_player", [30]], ["wait", 0.12], ["shot", "94_blood_flight"], ["eval", "_blood_fx._drops.size()"],
		["wait", 1.0], ["shot", "95_blood"], ["eval", "[_blood_fx._drops.size(), _blood_fx._decals.size()]"],
		["call", "damage_player", [60]], ["wait", 1.2], ["shot", "96_blood_heavy"], ["eval", "[_blood_fx._drops.size(), _blood_fx._decals.size()]"],
		["eval", "_player.rotate_y(PI)"], ["wait", 0.5], ["shot", "97_blood_behind"],
	],
	"weather": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["player", 9, 2, 180.0], ["wait", 1.0], ["shot", "80_clear"],
		["eval", "weather_system.set_weather(4)"], ["wait", 20.0], ["shot", "81_rain_half"],
		["wait", 25.0], ["shot", "82_rain"],
		["eval", "weather_system.set_weather(2)"], ["wait", 45.0], ["shot", "83_fog"],
		["hours", 13.0], ["eval", "weather_system.set_weather(6)"], ["wait", 45.0], ["shot", "84_anomaly_night"],
	],
	# A camp hand taken on today comes in the next morning through the barrier from the road
	# and walks to the staffroom (25. 11., TODO: „nový zaměstnanec přijede ráno autobusem“).
	# The new camp's form, a sandbox's rows (25. 11.: the nights' four steps).
	"new_camp_form": [
		["wait_menu"], ["call_on", "_main_menu", "show_page", ["newcamp"]], ["wait", 0.6],
		["eval", "_main_menu.get('_desk').page.click('sandbox')"], ["eval", "_main_menu.get('_desk').redraw()"], ["wait", 0.4], ["shot", "nf0_usual"],
		["eval", "_main_menu.get('_desk').page.click('rule:threats')"], ["eval", "_main_menu.get('_desk').redraw()"], ["wait", 0.3], ["shot", "nf1_bad"],
		["eval", "_main_menu.get('_desk').page.click('rule:threats')"], ["eval", "_main_menu.get('_desk').redraw()"], ["wait", 0.3], ["shot", "nf2_off"],
		["eval", "_main_menu.get('_desk').page.click('rule:threats')"], ["eval", "_main_menu.get('_desk').redraw()"], ["wait", 0.3], ["shot", "nf3_quiet"],
		["eval", "_main_menu.get('_desk').page.rules"],
	],
	# A sandbox camp on the small plot (25. 11., core/systems/plot_rules.gd): the stakes and tape
	# at its west edge, Builder 98 with the land tool over the west strip, the strip bought and
	# the stakes moved out.
	"plot": [
		["wait_menu"], ["call", "_start_new_camp", [true, "", "", 0, false, {"plot": 0}]], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.5],
		["eval", "get_node('/root/CoreRoot').get_state().plot"],
		["player", 6, 6, 270.0], ["wait", 2.0], ["shot", "pl0_stakes"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 4.0], ["key", "Enter"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._select('plot')"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('builder')._module._map_panel.set('hover_coord', Vector2i(7, 5))"], ["wait", 0.6],
		["crt_screen", "pl1_builder_land"],
		["eval", "get_node('/root/EventBus').RequestPlot.emit('west')"], ["wait", 1.0],
		["eval", "get_node('/root/CoreRoot').get_state().plot"], ["crt_screen", "pl2_bought"],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 2.0],
		["player", 2, 6, 270.0], ["wait", 2.0], ["shot", "pl3_stakes_moved"],
	],
	# A sandbox camp's goals (25. 11., core/systems/goal_rules.gd): two chosen on the form, the till
	# one met at once (the banner, the fanfare), CampStat's GOALS page with the other's progress,
	# the score and the camp's numbers; the form with the goals ticked.
	"goals": [
		["wait_menu"], ["call_on", "_main_menu", "show_page", ["newcamp"]], ["wait", 0.6],
		["eval", "_main_menu.get('_desk').page.click('sandbox')"], ["eval", "_main_menu.get('_desk').page.click('goal:money')"], ["eval", "_main_menu.get('_desk').redraw()"], ["wait", 0.4], ["shot", "gl0_form"],
		["call", "_start_new_camp", [true, "", "", 0, false, {"goals": ["guests", "money"], "money": 50000}]], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 5.5], ["shot", "gl1_met"], ["wait", 1.0], ["shot", "gl1b_met"],
		["eval", "get_node('/root/CoreRoot').get_state().goals"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('camp_status')"], ["wait", 3.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('camp_status').set('_page', 'goals')"],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('camp_status').refresh()"], ["wait", 1.5], ["crt_screen", "gl2_campstat"],
	],
	"staff_first_day": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["money", 40000], ["clear", 9, 8, 9, 9], ["build", "staffroom", 13, 9, 0], ["wait", 1.0],
		["staff_hire", "marta"],
		["eval", "debug_jump_to(1, 12.0)"], ["wait", 2.0], ["eval", "get_tree().get_first_node_in_group('staff_runtime')._acts()"],
		["eval", "debug_jump_to(2, 4.0)"], ["wait", 2.0], ["hours", 1.5], ["wait", 2.0], ["eval", "get_tree().get_first_node_in_group('staff_runtime')._acts()"],
		["player", 13, 4, 0.0], ["hours", 1.55], ["wait", 2.0], ["eval", "get_tree().get_first_node_in_group('staff_runtime')._acts()"], ["shot", "sf0_coming"],
		["hours", 0.1], ["wait", 2.0], ["shot", "sf1_through"],
		["eval", "get_tree().get_first_node_in_group('staff_runtime')._acts()"],
	],
	# The lightning through the office's window at night (25. 11., room_weather LightningIn): a
	# bolt held, the room lit with the shadow off (as it was: a plain spot) and on (the window's
	# cross, the desk's things throwing shadows).
	"room_flash": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["hours", 12.5], ["eval", "weather_system.set_weather(5)"], ["wait", 4.0], ["shot", "rf0_dark"],
		["eval", "_interior_manager._building_interior.room_weather.set('debug_flash', 1.0)"],
		["eval", "_interior_manager._building_interior.find_child('LightningIn', true, false).set('shadow_enabled', false)"], ["wait", 0.4], ["shot", "rf1_flash_no_shadow"],
		["eval", "_interior_manager._building_interior.find_child('LightningIn', true, false).set('shadow_enabled', true)"], ["wait", 0.4], ["shot", "rf2_flash"],
		["eval", "_interior_manager._building_interior.room_weather.set('debug_flash', -1.0)"],
	],
	"storm": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["clear", 10, 10, 4, 4], ["player", 12, 12, 270.0], ["wait", 1.0], ["shot", "w0_calm"],
		# (The weather blends over 70 s since 24. 11.: the storm whole after that.)
		["eval", "weather_system.set_weather(5)"], ["wait", 12.0], ["shot", "w1_storm_a"], ["wait", 70.0], ["shot", "w2_storm_b"], ["wait", 0.7], ["shot", "w3_storm_c"], ["wait", 0.7], ["shot", "w4_storm_d"],
	],
	# The camp live in the PC's programs (24. 11., docs/pc.md "Kemp naživo"): guests checked in
	# and out about the camp, GuestRack's plan with their dots, CampStat's TODAY with the camera,
	# Boss 98's places with a sale just rung up at the pub lit green.
	"live_pc": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["money", 5000], ["clear", 7, 3, 9, 5], ["build", "tent_1", 8, 5, 0], ["build", "tent_1", 10, 5, 0], ["build", "tent_1", 12, 5, 0], ["build", "tent_1", 14, 5, 0],
		["money", 40000], ["clear", 7, 9, 9, 6], ["build", "pub", 9, 10, 0],
		["prep_all"], ["book", "Pepa", "drunk", 1, 4], ["book", "Mirek", "quiet_guy", 1, 4], ["book", "Babi", "picker", 1, 4], ["book", "Kaja", "cheap_chick", 1, 4], ["wait", 0.5],
		["hours", 3.0], ["checkin"], ["hours", 2.0], ["wait", 1.0],
		["eval", "get_node('/root/CoreRoot').get_state().guests.size()"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('guestrack')"],
		["eval", "_interior_manager._building_interior._crt_ui._open_guestrack_app()"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('guestrack').get('_tabs').set('current_tab', 2)"], ["wait", 1.5],
		["eval", "_interior_manager._building_interior._crt_ui.app_of('guestrack').get('_plan').get('_guests')"],
		["crt_screen", "lp0_guestrack_plan"], ["hours", 0.5], ["wait", 1.5], ["crt_screen", "lp1_guestrack_later"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('camp_status')"], ["wait", 12.0], ["crt_screen", "lp2_campstat_camera"],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('boss_app')"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('shops')"], ["wait", 2.5], ["crt_screen", "lp3_boss"],
		["eval", "get_node('/root/CoreRoot').actions.biz_sale(get_node('/root/CoreRoot').get_state().biz['sites'].keys()[0], 120, 3, false)"], ["wait", 1.3], ["crt_screen", "lp4_boss_sale"],
		["wait", 3.0], ["crt_screen", "lp5_boss_after"],
	],
	# The office printer (24. 11., docs/pc.md): a reminder printed while the PC is on, the slip
	# up out of it, the one before torn off beside it.
	"printer": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 14.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior.set_process(false)"],
		["dump_nodes", "_building_interior", ["Crt", "CRT", "Monitor", "Radio", "Printer", "Case", "Desk", "Keyboard", "Mouse", "Cup", "Lamp", "Tower"]],
		["eval", "_interior_manager._building_interior._interior_camera.look_at_from_position(_interior_manager._building_interior._room_root.get_node('PCCorner/OfficePrinter').to_global(Vector3(1.05, 1.38, -0.75)), _interior_manager._building_interior._room_root.get_node('PCCorner/OfficePrinter').to_global(Vector3(0.79, 0.95, -1.48)), Vector3(0, 1, 0))"],
		["eval", "_interior_manager._building_interior._room_root.get_node('PCCorner/OfficePrinter')._queue.append('Toilets: broken down')"],
		["wait", 0.6], ["shot", "pr0_printing"], ["wait", 2.5], ["shot", "pr1_slip"],
		["eval", "_interior_manager._building_interior._room_root.get_node('PCCorner/OfficePrinter')._queue.append('Tonight: the fuse box in the generator shed - reset it')"],
		["wait", 3.2], ["shot", "pr2_second"],
		["eval", "_interior_manager._building_interior._room_root.get_node('PCCorner/OfficePrinter')._slips.size()"],
		["eval", "_interior_manager._building_interior._interior_camera.look_at_from_position(_interior_manager._building_interior._room_root.get_node('PCCorner/OfficePrinter').to_global(Vector3(0.5, 2.7, -0.9)), _interior_manager._building_interior._room_root.get_node('PCCorner/OfficePrinter').to_global(Vector3(0.5, 0.8, -1.36)), Vector3(0, 1, 0))"],
		["wait", 0.3], ["shot", "pr3_top"],
		["eval", "_interior_manager._building_interior.set_process(true)"],
	],
	# The office PC as a machine (24. 11., docs/pc.md): at the desk its hum and disk play, out
	# in the camp they are quiet ("PCN" evals: the hum's loudness where you are).
	"pc_noises": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 14.0],
		["eval", "_interior_manager._building_interior._crt_ui.get('_noises').get('_hum').playing"],
		["eval", "_interior_manager._building_interior._crt_ui.get('_noises').get('_hum').volume_db"],
		["eval", "_interior_manager._building_interior._crt_ui.sound_db()"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 2.0], ["player", 12, 18, 0.0], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._crt_ui.get('_noises').get('_hum').volume_db"],
		["eval", "_interior_manager._building_interior._crt_ui.sound_db()"],
	],
	# The PDA (24. 11., docs/player.md): up as TAB holds it, each app, a message buzzing in,
	# the snake, and at night with its backlight.
	"pda": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["player", 12, 14, 0.0], ["wait", 1.0],
		["eval", "_hud_manager.push_pager('Pager: the toilets are blocked again', 2, 'x')"], ["wait", 0.6],
		["until", "_pda._mark.visible", 2.0], ["eval", "_pda._mark.position"], ["shot", "pda0_buzz"],
		["eval", "_pda.set('force_open', true)"], ["wait", 0.8], ["shot", "pda1_home"],
		["eval", "_pda._os.open_app('inbox')"], ["wait", 0.4], ["shot", "pda2_inbox"],
		["eval", "_pda._os.open_app('map')"], ["wait", 1.4], ["shot", "pda3_map"],
		["eval", "_pda._os.open_app('tasks')"], ["wait", 0.4], ["shot", "pda4_tasks"],
		["eval", "_pda._os.open_app('clock')"], ["wait", 0.4], ["shot", "pda5_clock"],
		["eval", "_pda._os.open_app('snake')"], ["eval", "_pda._os.app_node('snake').press('play')"], ["wait", 1.6], ["shot", "pda6_snake"],
		["eval", "_pda._os.go_home()"], ["hours", 13.0], ["wait", 2.5], ["shot", "pda7_night"],
		["eval", "_pda.set('force_open', false)"], ["wait", 0.6], ["shot", "pda8_down"],
		# As TAB has it: the bag open on the right, the PDA in the left hand left of the middle.
		["eval", "get_tree().get_first_node_in_group('inventory')._open_bag()"], ["wait", 1.0], ["shot", "pda9_bag"],
		["eval", "get_tree().get_first_node_in_group('inventory').close()"], ["wait", 0.6],
	],
	# The PA pole (24. 11., docs/audio.md): one built by the office, looked at from the meadow
	# by day, from further off, and at night; its horns playing the reception's set.
	# Building takes time (25. 11., core/systems/construction_rules.gd): a cabin and the pub
	# ordered at nine go up as sites with the workers at them, the walls higher an hour and a
	# half on, the cabin standing at half past eleven, a cabin ordered in the evening waits for
	# the morning with nobody on it, the sites on Builder 98's map.
	"site": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["money", 40000], ["clear", 9, 8, 9, 9],
		["eval", "get_node('/root/EventBus').RequestOrder.emit('cabin_1', Vector2i(10, 10), 0)"],
		["eval", "get_node('/root/EventBus').RequestOrder.emit('pub', Vector2i(14, 10), 0)"], ["wait", 1.5],
		["eval", "get_node('/root/CoreRoot').get_state().sites"],
		["player", 13, 16, 0.0], ["wait", 2.0], ["shot", "site0_nine"], ["wait", 0.35], ["shot", "site0b_nine_blow"],
		["hours", 1.5], ["wait", 1.5], ["eval", "get_node('/root/CoreRoot').get_state().sites"], ["shot", "site1_half_ten"],
		["player", 11, 13, -15.0], ["wait", 1.0], ["shot", "site1b_close"], ["wait", 0.4], ["shot", "site1c_close_blow"], ["player", 13, 16, 0.0],
		["hours", 1.0], ["wait", 2.0], ["eval", "get_node('/root/CoreRoot').get_state().sites"], ["shot", "site2_half_eleven"],
		["hours", 8.0], ["wait", 1.0],
		["eval", "get_node('/root/EventBus').RequestOrder.emit('cabin_1', Vector2i(10, 13), 0)"], ["wait", 2.0],
		["player", 13, 16, 0.0], ["wait", 1.0], ["shot", "site3_evening"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 16.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 4.0], ["crt_screen", "site4_builder"],
	],
	"pa_pole": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["money", 5000], ["clear", 9, 8, 7, 11], ["build", "pa_pole", 12, 10, 0], ["wait", 1.5],
		["player", 12, 13, 0.0], ["wait", 2.0],
		["eval", "_pa_horns._poles.size()"], ["eval", "_pa_horns.on_air()"], ["eval", "_pa_horns._horns.size()"],
		["eval", "_pa_horns._horns.values()[0]['radio'].playing if _pa_horns._horns.size() > 0 else 'no horn'"],
		["eval", "_pa_horns._horns.values()[0]['radio'].volume_db if _pa_horns._horns.size() > 0 else 'no horn'"],
		["shot", "pa0_day"],
		["player", 12, 17, 0.0], ["wait", 1.0], ["shot", "pa1_day_far"], ["player", 12, 13, 0.0],
		# A place's news: a pub by it opens late; the gong, the voice, the PDA's line.
		["build", "pub", 14, 12, 0], ["wait", 1.5], ["eval", "get_node('/root/CoreRoot').actions.biz_site('14:12', 'pub')"],
		["eval", "get_node('/root/CoreRoot').actions.biz_set_late('14:12', true)"], ["wait", 1.0],
		["eval", "_pa_horns._news_left"], ["eval", "_pa_horns._horns.values()[0]['news'].playing"],
		["eval", "_pda._os.app_node('inbox').messages[0]['text'] if _pda._os.app_node('inbox').messages.size() > 0 else 'no message'"],
		["wait", 4.0], ["eval", "_pa_horns._horns.values()[0]['news'].stream.resource_path"],
		["hours", 14.0], ["wait", 3.0], ["shot", "pa2_night"],
		# A drift now (the night's draw says when): the static, then the voice.
		["eval", "_pa_horns.set('_plan', [[_pa_horns._night_clock()[1], 'res://assets/sfx/radio/night_hajejdadej.mp3', 0.3, 9.0]])"],
		["eval", "_pa_horns.set('_done', {})"], ["wait", 2.5],
		["eval", "_pa_horns._drift_left"], ["eval", "_pa_horns._horns.values()[0]['noise'].playing"],
		["eval", "_pa_horns._horns.values()[0]['drift'].playing"], ["eval", "_pa_horns._horns.values()[0]['radio'].volume_db"],
		["wait", 8.0], ["eval", "_pa_horns._drift_left"], ["eval", "_pa_horns._horns.values()[0]['radio'].volume_db"],
	],
	# The wind's gusts (wind_things.gd, wind_life.gd): a windy day looking downwind over
	# the meadow, then the storm; a few shots a gust apart.
	"wind": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["player", 9, 2, 180.0], ["eval", "weather_system.set_weather(1)"], ["wait", 15.0],
		["eval", "_weather_visuals.wind_gust"], ["shot", "wd0_windy"], ["wait", 1.5], ["eval", "_weather_visuals.wind_gust"], ["shot", "wd1_windy"],
		["wait", 1.5], ["eval", "_weather_visuals.wind_gust"], ["shot", "wd2_windy"], ["wait", 1.5], ["shot", "wd3_windy"],
		["eval", "weather_system.set_weather(5)"], ["wait", 15.0],
		["eval", "_weather_visuals.wind_gust"], ["shot", "wd4_storm"], ["wait", 1.2], ["shot", "wd5_storm"], ["wait", 1.2], ["shot", "wd6_storm"],
	],
	"hudscale": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.5],
		["eval", "debug_world_2d()"],
		["eval", "debug_render_preset('native')"], ["wait", 1.0], ["shot", "hs0_native"],
		["eval", "debug_render_preset('chunky')"], ["wait", 1.0], ["shot", "hs1_chunky"],
		["eval", "debug_render_preset('svga')"], ["wait", 1.0], ["shot", "hs2_svga"],
		["eval", "debug_render_preset('build')"], ["wait", 1.0], ["shot", "hs3_build"],
	],
	"roomscale": [
		["wait_menu"], ["eval", "debug_render_preset('chunky')"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 7.0], ["shot", "rs0_desk_chunky"],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.5], ["eval", "get_viewport().warp_mouse(Vector2(get_viewport().get_visible_rect().size.x * 0.5, get_viewport().get_visible_rect().size.y * 0.97))"], ["wait", 0.6], ["shot", "rs1_room_chunky"],
		["eval", "_interior_manager._building_interior._window_vp.world_3d"],
		["eval", "debug_render_preset('build')"], ["wait", 1.0], ["shot", "rs2_room_build"],
		["eval", "_interior_manager._building_interior.enter_crt_view()"], ["wait", 2.0], ["eval", "get_viewport().warp_mouse(Vector2(get_viewport().get_visible_rect().size.x * 0.5, get_viewport().get_visible_rect().size.y * 0.97))"], ["wait", 0.6], ["shot", "rs3_stand_band"],
		["eval", "debug_click_at(get_viewport().get_visible_rect().size.x * 0.5, get_viewport().get_visible_rect().size.y * 0.97)"], ["wait", 1.2],
		["eval", "_interior_manager._building_interior.is_crt_view_active()"],
	],
	"startmenu": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 18.0],
		["eval", "_interior_manager._building_interior._crt_ui._close_all_windows() if _interior_manager._building_interior._crt_ui.has_method('_close_all_windows') else null"],
		["eval", "_interior_manager._building_interior._crt_ui._open_start_menu()"], ["wait", 0.8], ["shot", "sm0_start_menu"],
	],
	"backturn": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4],
		["eval", "_interior_manager._building_interior._extras.go_back_room()"], ["wait", 2.5], ["shot", "bt0_back_room"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('yaw_deg', 170.0)"], ["wait", 1.0], ["shot", "bt1_turned_round"],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * 0.5)"], ["wait", 0.4],
		["eval", "[_interior_manager._building_interior._extras.hovered(), _interior_manager._building_interior._extras.where]"],
		["eval", "debug_tap_key(83)"], ["wait", 2.5], ["eval", "_interior_manager._building_interior._extras.where"], ["shot", "bt2_back_in_office"],
	],
	"messclick": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5], ["eval", "_interior_manager._handle_replace_upgrade(Vector2i(17, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior.close_interior()"], ["prep_all"], ["book", "Lads", "drunk", 3, 2, 0], ["hours", 0.05], ["checkin"], ["hours", 49.0], ["wait", 1.0],
		["open_room", 17, 4], ["wait", 1.2], ["eval", "_interior_manager._cabin_interior._look.set('pitch_deg', -24.0)"], ["wait", 0.8],
		["eval", "_interior_manager._cabin_interior._prep.tasks._targets.keys()"],
		["eval", "debug_aim_task(_interior_manager._cabin_interior._prep.tasks, 'f1')"], ["wait", 0.4],
		["eval", "_interior_manager._cabin_interior._prep.tasks._hover"], ["shot", "mc0_hover"],
		["eval", "debug_press_mouse(true)"], ["wait", 1.0], ["shot", "mc1_holding"], ["wait", 2.5], ["eval", "debug_press_mouse(false)"], ["wait", 0.5],
		["eval", "[_interior_manager._cabin_interior._prep.tasks._targets['f1']['done'], _interior_manager._cabin_interior._prep.tasks._hover]"], ["shot", "mc2_done"],
	],
	"spotcheck": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 20000], ["clear", 9, 9, 5, 5], ["build", "pub", 10, 10, 0], ["build", "restaurant", 13, 10, 0], ["wait", 0.6],
		["eval", "debug_event_spot('raccoons')"], ["eval", "debug_event_spot('raccoons')"], ["eval", "debug_event_spot('litter')"], ["eval", "debug_event_spot('litter')"], ["eval", "debug_event_spot('litter')"],
		["player", 11, 15, 180.0], ["wait", 1.5], ["shot", "sp0_pub"],
	],
	"recgeo": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "[find_child('MainBuilding', true, false).global_position, find_child('MainBuilding', true, false).global_rotation_degrees, get_reception_door_position(), get_tree().get_first_node_in_group('camp_gate').global_position, get_tree().get_first_node_in_group('camp_gate').get('gap_center_x'), get_tree().get_first_node_in_group('camp_gate').get('fence_z')]"],
		["eval", "[grid_manager.world_to_grid(find_child('MainBuilding', true, false).global_position), find_child('MainBuilding', true, false).get_meta('footprint', null), find_child('MainBuilding', true, false).get_meta('grid_origin', null)]"],
		["eval", "_interior_manager._building_interior._portal_xform"],
	],
	"rectour": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["wait", 3.0], ["view", 13, 1, 2, 2, 7.0, -20], ["wait", 1.0], ["shot", "rt0_front"],
		["view", 13, 1, 2, 2, 9.5, 70], ["wait", 1.0], ["shot", "rt1_east"],
		["view", 13, 1, 2, 2, 10.0, -55], ["wait", 1.0], ["shot", "rt2_west"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('main_building'))"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.5],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 18.0)"], ["wait", 1.2], ["shot", "rt3_office_day"],
		["eval", "_interior_manager._building_interior._extras.office_curtain.toggle()"], ["wait", 1.5], ["shot", "rt4_office_curtain_shut"],
		["eval", "_interior_manager._building_interior._extras.office_curtain.toggle()"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 55.0)"], ["wait", 1.2], ["shot", "rt5_pc_turned"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 0.0)"],
		["eval", "_interior_manager._building_interior._extras.go_back_room()"], ["wait", 2.5],
		["eval", "_interior_manager._building_interior._extras.back.curtain.toggle()"], ["wait", 1.5], ["shot", "rt6_back_window"],
		["eval", "_interior_manager._building_interior._back_vp"], ["eval", "_interior_manager._building_interior._extras.back.window_quad"], ["eval", "[_interior_manager._building_interior._back_vp.render_target_update_mode, _interior_manager._building_interior._back_vp.world_3d, _interior_manager._building_interior._back_cam.global_position, -_interior_manager._building_interior._back_cam.global_transform.basis.z, _interior_manager._building_interior._portal_ok, _interior_manager._building_interior._extras.back.curtain.open]"],
		["eval", "_interior_manager._building_interior._back_vp.get_texture().get_image().save_png('C:/Users/arnold/AppData/Local/Temp/sc/back_vp.png')"],
		["eval", "_interior_manager._building_interior._extras.look_back.set('yaw_deg', 25.0)"], ["wait", 1.0], ["shot", "rt7_back_window_b"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.5],
		["hours", 12.0], ["wait", 3.0], ["view", 13, 1, 2, 2, 7.0, -20], ["wait", 1.0], ["shot", "rt8_front_night"],
		["view", 13, 1, 2, 2, 9.5, 70], ["wait", 1.0], ["shot", "rt9_east_night"],
	],
	"phonering": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -38.0)"], ["eval", "_interior_manager._building_interior._look.set('pitch_deg', -26.0)"], ["wait", 1.0], ["shot", "ph0_phone_model"],
		["eval", "_interior_manager._building_interior.ring_phone({'who': 'VERA', 'lines': [{'who': 'VERA', 'text': 'It is me. Is everything all right there? Good. Good night.'}]}, 6)"], ["wait", 0.15], ["shot", "ph1_ringing"],
		["eval", "_interior_manager._building_interior._extras.phone_view.open_view()"], ["wait", 1.2],
		["eval", "[_interior_manager._building_interior._extras.phone_view.is_ringing_in(), _interior_manager._building_interior._extras.is_ringing()]"], ["shot", "ph2_closeup_ringing"],
		["eval", "_interior_manager._building_interior._extras.phone_view._clicked('handset')"], ["wait", 1.0],
		["eval", "[_interior_manager._building_interior._extras.phone_view.get('_state'), _interior_manager._building_interior._extras.is_ringing()]"], ["shot", "ph3_answered"],
		["eval", "_interior_manager._building_interior._extras.phone_view.close_view()"], ["wait", 0.8],
		["eval", "_interior_manager._building_interior._extras.phone_view.open_view()"], ["wait", 0.8], ["eval", "_interior_manager._building_interior._extras.phone_view._clicked('key4')"], ["wait", 0.3],
		["eval", "_interior_manager._building_interior._extras.phone_view.get('_state')"], ["shot", "ph4_key_lifts"],
	],
	"scrubtest": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "toilet_block", 17, 4, 0], ["wait", 0.5],
		["condition", 17, 4, 0.1], ["wait", 0.6],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "sc0_stall_left"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks._targets.keys()"],
		["eval", "_interior_manager._service_interior._apply_service_subroom('right')"], ["wait", 0.8], ["shot", "sc1_stall_right"],
		["eval", "_interior_manager._service_interior._apply_service_subroom('left')"], ["wait", 0.8],
		["eval", "debug_aim_task(_interior_manager._service_interior._upkeep_prep.tasks, 'bowl_l')"], ["wait", 0.4],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks._hover"], ["shot", "sc2_hover_bowl"],
		["eval", "debug_press_mouse(true)"], ["wait", 0.1], ["eval", "debug_press_mouse(false)"], ["wait", 0.6],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.is_scrubbing()"], ["shot", "sc3_scrub_open"],
		["eval", "debug_press_mouse(true)"],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.220))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.242))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.264))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.286))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.308))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.330))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.352))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.374))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.396))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.418))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.440))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.462))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.484))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.506))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.528))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.550))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.572))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.594))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.616))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.638))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.660))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.682))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.704))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.726))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.360, 0.748))"], ["wait", 0.06],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.640, 0.770))"], ["wait", 0.06],
		["shot", "sc4_scrub_half"],
		["eval", "[_interior_manager._service_interior._upkeep_prep.tasks._scrub._left, _interior_manager._service_interior._upkeep_prep.tasks._scrub._dirt_left, _interior_manager._service_interior._upkeep_prep.tasks._scrub._ring_left]"],
		["eval", "debug_press_mouse(false)"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks._scrub.debug_finish()"], ["wait", 0.15], ["shot", "sc5a_flush"], ["wait", 0.3], ["shot", "sc5b_flush"], ["wait", 0.3], ["shot", "sc5_spotless"], ["wait", 1.5],
		["eval", "[_interior_manager._service_interior._upkeep_prep.tasks.is_scrubbing(), _interior_manager._service_interior._upkeep_prep.tasks._targets['bowl_l']['done']]"], ["shot", "sc6_after"],
	],
	"lampcross": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["money", 9000], ["clear", 10, 6, 7, 7], ["wait", 0.5],
		["build", "path", 13, 7, 0], ["build", "path", 13, 8, 0], ["build", "path", 13, 9, 0], ["build", "path", 13, 10, 0], ["build", "path", 13, 11, 0],
		["build", "path", 11, 9, 0], ["build", "path", 12, 9, 0], ["build", "path", 14, 9, 0], ["build", "path", 15, 9, 0],
		["build", "lamp_post", 13, 9, 0], ["build", "lamp_post", 13, 7, 0], ["build", "lamp_post", 11, 9, 0], ["wait", 0.5],
		["eval", "debug_cells([Vector2i(13, 9), Vector2i(13, 7), Vector2i(11, 9), Vector2i(12, 9)])"],
		["view", 12, 8, 3, 3, 8.0, 20], ["wait", 1.0], ["shot", "lc0_day"],
		["hours", 12.0], ["wait", 2.5], ["view", 12, 8, 3, 3, 8.0, 20], ["wait", 1.0], ["shot", "lc1_night"],
		["view", 13, 7, 1, 1, 3.2, 35], ["wait", 1.0], ["shot", "lc2_lamp_close"],
		["hours", 12.0], ["wait", 1.0],
		["eval", "_interior_manager.open_startup_crt_view()"], ["wait", 18.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 4.0], ["shot", "lc3_builder"],
	],
	"bzoom": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 18.0],
		["money", 9000], ["clear", 8, 5, 8, 6], ["build", "tent_1", 9, 6, 0], ["build", "cabin_1", 11, 6, 0], ["build", "toilet_block", 12, 8, 0],
		["build", "path", 10, 8, 0], ["build", "path", 11, 8, 0], ["build", "lamp_post", 11, 8, 0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 3.5],
		["eval", "_interior_manager._building_interior._crt_ui.get_node_or_null('.')"],
		["eval", "debug_builder_map()._dismiss_nag() if debug_builder_map().has_method('_dismiss_nag') else null"],
		["eval", "debug_builder_map()._modal_dismiss() if debug_builder_map().has_method('_modal_dismiss') else null"],
		["wait", 1.0], ["shot", "bz0_zoom1"],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 0.2], ["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 0.2], ["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 0.2], ["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 1.5], ["shot", "bz1_zoom2"],
		["eval", "[debug_builder_map()._zoom_level, debug_builder_map()._static_tile_w, debug_builder_map()._static_layer.scale, debug_builder_map()._zoom_anchor]"],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 0.2], ["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 0.2], ["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 0.05], ["shot", "bz2_zooming"], ["wait", 1.5], ["shot", "bz3_zoom3"],
		["eval", "[debug_builder_map()._zoom_level, debug_builder_map()._static_tile_w, debug_builder_map()._static_layer.scale, debug_builder_map().size]"],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["eval", "debug_builder_map().apply_zoom_step(-1)"], ["wait", 0.03],
		["wait", 0.8], ["shot", "bz4_min"],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["eval", "debug_builder_map().set('_zoom_anchor', Vector2(600, 20))"], ["eval", "debug_builder_map().set('_zoom_target', clampf(debug_builder_map()._zoom_target * 1.18, 0.5, 3.0))"], ["wait", 0.03],
		["wait", 0.06], ["shot", "bz5_fast_in"], ["wait", 1.2], ["shot", "bz6_settled"],
		["eval", "[debug_builder_map()._zoom_level, debug_builder_map()._pan_offset, debug_builder_map()._static_layer.scale, debug_builder_map()._static_layer.position]"],
	],
	"lamps": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 5.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 20000], ["clear", 8, 8, 6, 6], ["build", "lamp_post", 10, 10, 0], ["build", "path", 12, 9, 0], ["build", "path", 12, 10, 0], ["build", "path", 12, 11, 0], ["build", "lamp_post", 12, 10, 0], ["wait", 12.0],
		["view", 10, 10, 1, 1, 5.0, 20, 2.2], ["wait", 0.5], ["shot", "lp0"],
		["view", 10, 10, 1, 1, 5.0, 110, 2.2], ["wait", 0.5], ["shot", "lp1"],
		["view", 12, 10, 1, 1, 5.0, 20, 2.2], ["wait", 0.5], ["shot", "lp2"],
		["view", 12, 10, 1, 1, 5.0, 200, 2.2], ["wait", 0.5], ["shot", "lp3"],
		["eval", "debug_parts(debug_structure_of_type('lamp_post'))"],
	],
	"blook": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 40000], ["clear", 4, 4, 15, 10],
		["build", "vecerka", 5, 5, 0], ["build", "vecerka", 8, 5, 2], ["build", "pub", 11, 5, 0], ["build", "pub", 14, 5, 2],
		["build", "cabin_1", 5, 9, 0], ["build", "cabin_1", 8, 9, 2], ["build", "tent_1", 11, 9, 0], ["build", "tent_1", 13, 9, 2],
		["build", "restaurant", 15, 9, 0], ["build", "caravan_1", 17, 5, 0], ["wait", 1.5],
		["eval", "_interior_manager.open_startup_crt_view()"], ["wait", 18.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 3.5],
		["eval", "debug_close_msgboxes()"], ["wait", 0.4],
		["eval", "debug_builder_map().debug_center_on(Vector2i(11, 8))"], ["wait", 1.0], ["crt_screen", "bl0_default"],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 1.2], ["crt_screen", "bl1_zoom1"],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 1.2], ["crt_screen", "bl2_zoom2"],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 1.2], ["crt_screen", "bl3_zoom3"],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 0.3], ["crt_screen", "bl4_zoom4_mid"], ["wait", 1.2], ["crt_screen", "bl5_zoom4"],
		["eval", "debug_builder_map().apply_zoom_step(1)"],
		["eval", "[debug_builder_map()._static_layer.scale, debug_builder_map()._static_layer.position, debug_builder_map()._static_tile_w, debug_builder_map()._zoom_level]"], ["wait", 0.05],
		["eval", "[debug_builder_map()._static_layer.visible, debug_builder_map()._static_layer.modulate, debug_builder_map()._static_layer.get_global_transform(), debug_builder_map()._static_layer.size, debug_builder_map()._static_dirty, debug_builder_map().get_child_count(), debug_builder_map()._static_layer.get_index()]"],
		["eval", "[debug_builder_map()._static_layer.scale, debug_builder_map()._static_layer.position, debug_builder_map()._static_tile_w, debug_builder_map()._zoom_level]"], ["crt_screen", "bl6a"], ["wait", 0.08],
		["eval", "[debug_builder_map()._static_layer.scale, debug_builder_map()._static_layer.position, debug_builder_map()._static_tile_w, debug_builder_map()._zoom_level]"], ["crt_screen", "bl6b"], ["wait", 0.15],
		["eval", "[debug_builder_map()._static_layer.scale, debug_builder_map()._static_layer.position, debug_builder_map()._static_tile_w, debug_builder_map()._zoom_level]"], ["crt_screen", "bl6c"], ["wait", 0.3],
		["eval", "[debug_builder_map()._static_layer.scale, debug_builder_map()._static_layer.position, debug_builder_map()._static_tile_w, debug_builder_map()._zoom_level]"], ["crt_screen", "bl6d"], ["wait", 0.6],
		["eval", "[debug_builder_map()._static_layer.scale, debug_builder_map()._static_layer.position, debug_builder_map()._static_tile_w, debug_builder_map()._zoom_level]"], ["crt_screen", "bl6e"],
	],
	"bfx": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 20000], ["clear", 9, 3, 7, 6], ["build", "tent_1", 10, 4, 0], ["build", "cabin_1", 12, 4, 0], ["build", "path", 13, 3, 0], ["build", "path", 13, 2, 0],
		["prep_all"], ["book", "Novak family", "family", 3, 2], ["book", "Pepa", "drunk", 1, 2], ["book", "Vlasta", "picker", 1, 2], ["hours", 0.5], ["checkin"], ["wait", 1.0],
		["eval", "_interior_manager.open_startup_crt_view()"], ["wait", 18.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 3.5],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["eval", "debug_builder_map().apply_zoom_step(1)"], ["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 1.2],
		["eval", "debug_close_msgboxes()"], ["wait", 0.5],
		["eval", "debug_builder_map().set_selected_building('cabin_1')"],
		["eval", "debug_mouse_to_builder_cell(Vector2i(10, 7))"], ["wait", 0.14], ["shot", "fx0_ghost_ok_wave"],
		["eval", "debug_builder_map().hover_coord"],
		["eval", "debug_mouse_to_builder_cell(Vector2i(6, 9))"], ["wait", 0.6], ["shot", "fx1_ghost_trees"],
		["eval", "debug_builder_map()._bfx.built([Vector2i(10, 7), Vector2i(11, 7), Vector2i(10, 8), Vector2i(11, 8)])"], ["wait", 0.2], ["shot", "fx2_ripple"],
		["eval", "debug_builder_map().set_selected_building('')"], ["eval", "debug_builder_map().debug_center_on(Vector2i(13, 3))"],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 1.5], ["shot", "fx3_guests"],
		["eval", "debug_builder_map()._guests.size()"],
	],
	"director": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 9000], ["clear", 12, 4, 4, 4], ["build", "path", 13, 5, 0], ["build", "path", 13, 6, 0], ["build", "lamp_post", 13, 5, 0],
		["eval", "debug_jump_to(3, 23.5)"], ["wait", 2.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('main_building'))"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4],
		["eval", "debug_director('figure_window')"], ["wait", 0.6], ["shot", "dr0_figure_window"],
		["eval", "_interior_manager._building_interior.is_looking_at_window()"],
		["eval", "debug_director('knock')"], ["wait", 0.5], ["eval", "debug_director('window_tap')"], ["wait", 0.5], ["eval", "debug_director('radio_bleed')"], ["wait", 0.5],
		["eval", "debug_director('phone_night')"], ["wait", 1.0], ["eval", "_interior_manager._building_interior._extras.is_ringing()"],
		["eval", "debug_director('room_changed')"], ["wait", 0.6], ["shot", "dr1_room_changed"],
		["eval", "debug_director('room_changed')"], ["eval", "debug_director('room_changed')"],
		["eval", "_interior_manager._building_interior._room_root.get_node('PCCorner/DeskCup').has_meta('home')"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["player", 13, 7, 0.0], ["eval", "_player.rotate_y(PI)"], ["wait", 1.0], ["shot", "dr2_lamp_before"],
		["eval", "building_manager.get_light_level_at(grid_manager.grid_to_world(Vector2i(13, 5)))"],
		["eval", "debug_director('lamp_out')"], ["wait", 0.4], ["shot", "dr3_lamp_out"],
		["eval", "building_manager.get_light_level_at(grid_manager.grid_to_world(Vector2i(13, 5)))"],
		["eval", "debug_director('call_far')"], ["eval", "debug_director('steps_behind')"], ["eval", "debug_director('omen')"],
		["player", 13, 9, 180.0], ["wait", 0.5], ["eval", "debug_director('silhouette')"], ["wait", 0.5], ["shot", "dr4_silhouette"],
		["eval", "debug_director('far_light')"], ["wait", 0.6], ["shot", "dr4b_far_light"],
		["wait", 12.0], ["shot", "dr5_lamp_back"],
		["eval", "building_manager.get_light_level_at(grid_manager.grid_to_world(Vector2i(13, 5)))"],
		["eval", "_director.snapshot()"],
	],
	"frontdoor": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -30.0)"], ["wait", 1.0],
		["eval", "get_viewport().warp_mouse(debug_screen_of_cam(_interior_manager._building_interior._interior_camera, _interior_manager._building_interior._room_root.to_global(Vector3(1.6, 1.1, -2.4))))"], ["wait", 0.5],
		["eval", "_interior_manager._building_interior._extras.hovered()"], ["shot", "fd0_hover"],
		["eval", "debug_click_at(get_viewport().get_mouse_position().x, get_viewport().get_mouse_position().y)"], ["wait", 1.0],
		["eval", "[_interior_manager._building_interior.is_open(), _is_any_interior_open(), debug_mouse_mode()]"],
	],
	"nightlog": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 18.0],
		["prep_all"], ["book", "Pepa", "drunk", 2, 2], ["book", "Lenka", "cheap_chick", 2, 2], ["hours", 0.4], ["checkin"],
		["eval", "_director.set('last_log', [{'time': '23:14', 'id': 'call_far'}, {'time': '00:02', 'id': 'knock'}, {'time': '01:37', 'id': 'phone_night'}, {'time': '03:20', 'id': 'figure_window'}])"],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('camp_status')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('camp_status')"], ["wait", 2.0],
		["eval", "debug_close_msgboxes()"],
		["eval", "debug_campstat_tab('night')"], ["wait", 1.0], ["shot", "nl0_campstat_night"],
	],
	"officeclicks": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.4],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 14.0)"], ["wait", 1.0],
		["eval", "get_viewport().warp_mouse(debug_screen_of_cam(_interior_manager._building_interior._interior_camera, _interior_manager._building_interior._room_root.to_global(Vector3(0.3, 1.9, -2.3))))"], ["wait", 0.4],
		["eval", "_interior_manager._building_interior._extras.hovered()"],
		["eval", "debug_click_at(get_viewport().get_mouse_position().x, get_viewport().get_mouse_position().y)"], ["wait", 1.2],
		["eval", "_interior_manager._building_interior._office_curtain.open"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 52.0)"], ["eval", "_interior_manager._building_interior._look.set('pitch_deg', -18.0)"], ["wait", 1.0],
		["eval", "get_viewport().warp_mouse(debug_screen_of_cam(_interior_manager._building_interior._interior_camera, _interior_manager._building_interior._room_root.to_global(Vector3(-1.94 - 0.28, 1.15, 1.68 - 1.16))))"], ["wait", 0.4],
		["eval", "_interior_manager._building_interior._extras.hovered()"], ["shot", "oc0_lamp_hover"],
		["eval", "debug_click_at(get_viewport().get_mouse_position().x, get_viewport().get_mouse_position().y)"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior._desk_lamp_on"], ["shot", "oc1_lamp_off"],
	],
	"cabinevent": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "cabin_1", 17, 4, 0], ["wait", 0.5],
		["prep_all"], ["book", "Pepa", "quiet_guy", 2, 3], ["hours", 0.4], ["checkin"], ["wait", 1.0],
		["eval", "CoreRoot.get_state().set('day', 3)"],
		["eval", "_day_events.debug_start('someone')"],
		["eval", "_day_events.open_events().map(func(e): return [e.kind, e.get('where', ''), e.get('coord')])"],
		["eval", "_on_structure_interact_override(debug_structure_of_type('cabin_1'))"],
		["eval", "[_day_events.open_events().size(), _day_events.haunted]"],
		["eval", "_day_events.haunted_near(grid_manager.grid_to_world(Vector2i(17, 4)), 14.0)"],
	],
	"pcseat": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 4.0], ["shot", "pc0_boot"],
		["wait", 6.0], ["shot", "pc1_boot2"], ["wait", 6.0], ["shot", "pc2_desktop"], ["wait", 0.25], ["shot", "pc3_desktop_b"], ["wait", 0.25], ["shot", "pc4_desktop_c"],
		["eval", "[_interior_manager._building_interior._interior_camera.rotation_degrees, _interior_manager._building_interior._interior_camera.position, _interior_manager._building_interior._interior_camera.fov]"],
		["eval", "debug_meshes_in_rect(_interior_manager._building_interior._interior_camera, Rect2(0.0, 0.8, 0.12, 0.2), _interior_manager._building_interior._room_root)"],
	],
	"pckeys": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 17.0],
		["eval", "debug_close_msgboxes()"],
		["keyhold", "D", true], ["wait", 0.9], ["shot", "pk0_lean"],
		["eval", "_interior_manager._building_interior._crt_leaning"],
		["keyhold", "D", false], ["wait", 0.9], ["shot", "pk1_back"],
		["eval", "[_interior_manager._building_interior._crt_viewport.gui_get_focus_owner(), _interior_manager._building_interior._crt_typing()]"],
		["keyhold", "S", true], ["wait", 0.1], ["keyhold", "S", false], ["wait", 1.2], ["shot", "pk2_stood"],
		["eval", "_interior_manager._building_interior._crt_active"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('main_building'))"], ["wait", 1.5], ["shot", "pk3_entered"],
		["keyhold", "A", true], ["wait", 0.6], ["keyhold", "A", false], ["wait", 0.3], ["shot", "pk4_turn_a"],
		["eval", "_interior_manager._building_interior._look.yaw_deg"],
	],
	"cabin2view": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 30000], ["clear", 8, 3, 10, 5], ["build", "cabin_1", 10, 4, 0], ["wait", 1.0], ["eval", "_interior_manager._handle_replace_upgrade(Vector2i(10, 4), 'cabin_1', 'cabin_2', 0)"], ["wait", 5.0],
		["view", 10, 4, 2, 2, 8.0, 60, 1.0], ["wait", 0.5], ["shot", "c2_ext"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('cabin_2'))"], ["wait", 1.6],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', -60)"], ["wait", 0.8], ["shot", "c2_in_right"],
	],
	"cabinview": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 30000], ["clear", 8, 3, 10, 5], ["build", "cabin_1", 10, 4, 0], ["build", "cabin_1", 14, 4, 2], ["wait", 6.0],
		["view", 10, 4, 2, 2, 8.0, 15, 1.0], ["wait", 0.5], ["shot", "cb_ext_front"],
		["view", 10, 4, 2, 2, 8.0, 195, 1.0], ["wait", 0.5], ["shot", "cb_ext_back"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('cabin_1'))"], ["wait", 1.6], ["shot", "cb_in_0"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 70)"], ["wait", 0.8], ["shot", "cb_in_left"],
		["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', -70)"], ["wait", 0.8], ["shot", "cb_in_right"],
	],
	"newstart": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "[ruined_cabin_key(), _quest_manager.current_step_id()]"],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["view_ruined", 8.0, 30.0, 1.6], ["wait", 0.8], ["shot", "ns0_old_cabin"],
		["view_ruined", 5.0, 0.0, 1.4], ["wait", 0.8], ["shot", "ns1_old_cabin_close"],
		["eval", "_quest_manager.current_step_id()"],
		["open_room", 10, 2], ["wait", 1.4], ["shot", "ns2_inside_derelict"],
		["eval", "_interior_manager._cabin_interior._prep.tasks._targets.keys()"],
		["eval", "[_interior_manager._cabin_interior._derelict, _interior_manager._cabin_interior.room_is_dark()]"],
		["eval", "_interior_manager._cabin_interior._look.set('pitch_deg', 14.0)"], ["eval", "_interior_manager._cabin_interior._look.set('yaw_deg', 24.0)"], ["wait", 0.8], ["shot", "ns2b_cobwebs"],
		["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 0.8],
		["eval", "debug_repair_ruined()"], ["wait", 1.0],
		["view_ruined", 8.0, 30.0, 1.6], ["wait", 0.8], ["shot", "ns3_patched"],
		["eval", "_quest_manager.current_step_id()"],
		["open_room", 10, 2], ["wait", 1.2], ["clean_room", "_cabin_interior"], ["wait", 1.0], ["shot", "ns4_clean"],
		["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 1.5],
		["eval", "_quest_manager.current_step_id()"],
		["eval", "_interior_manager.open_startup_crt_view()"], ["wait", 18.0],
		["eval", "_interior_manager._building_interior._crt_ui.open_app('mail')"], ["wait", 2.0], ["crt_screen", "ns5_mail"],
		["mail_show", "subject", "The camp is yours now"], ["wait", 0.8], ["crt_screen", "ns6_vera"],
		["mail_show", "subject", "The camp is yours now", 11], ["wait", 0.8], ["crt_screen", "ns7_vera_links"],
		["mail_link", "dl:BLDR98SW.EXE|www.stavitel98.cz/BLDR98SW.EXE"], ["wait", 1.0], ["crt_screen", "ns8_download"],
		["wait", 12.0], ["crt_screen", "ns9_downloaded"],
	],
	"decormap": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["money", 60000], ["clear", 5, 5, 16, 10],
		["build", "bench", 6, 6, 0], ["build", "picnic_table", 8, 6, 0], ["build", "flower_bed", 10, 6, 0], ["build", "gnome", 11, 6, 0], ["build", "flagpole", 12, 6, 0],
		["build", "playground", 6, 9, 0], ["build", "ping_pong", 9, 9, 0], ["build", "hammock", 11, 9, 0],
		["build", "cabin_1", 6, 12, 0], ["build", "tent_1", 12, 12, 0], ["build", "caravan_1", 15, 9, 0], ["wait", 1.5],
		["eval", "_interior_manager.open_startup_crt_view()"], ["wait", 18.0],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 3.5],
		["eval", "debug_close_msgboxes()"], ["wait", 0.4],
		["eval", "debug_builder_map().debug_center_on(Vector2i(10, 8))"], ["wait", 1.0],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 1.2], ["crt_screen", "dm0_map"],
		["eval", "debug_builder_map().apply_zoom_step(1)"], ["wait", 1.2], ["crt_screen", "dm1_map_zoom"],
		["eval", "debug_builder_module()._open_category('decor')"], ["wait", 1.0], ["crt_screen", "dm2_decor_tab"],
		["eval", "debug_builder_module()._open_category('fun')"], ["wait", 1.0], ["crt_screen", "dm3_fun_tab"],
		["eval", "debug_builder_module()._open_category('services')"], ["wait", 1.0], ["crt_screen", "dm4_services_tab"],
	],
	"decor": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 60000], ["clear", 5, 5, 16, 10],
		["build", "bench", 6, 6, 0], ["build", "picnic_table", 8, 6, 0], ["build", "flower_bed", 10, 6, 0], ["build", "gnome", 11, 6, 0], ["build", "flagpole", 12, 6, 0],
		["build", "playground", 6, 9, 0], ["build", "ping_pong", 9, 9, 0], ["build", "hammock", 11, 9, 0],
		["build", "cabin_1", 6, 12, 0], ["build", "cabin_1", 9, 12, 0], ["build", "tent_1", 12, 12, 0], ["build", "tent_1", 14, 12, 0], ["build", "caravan_1", 15, 9, 0],
		["wait", 3.0],
		["view", 6, 6, 7, 1, 9.0, 10, 1.6], ["wait", 0.6], ["shot", "dc0_row"],
		["view", 12, 6, 1, 1, 6.0, 30, 2.6], ["wait", 0.6], ["shot", "dc1_flag"],
		["view", 10, 6, 2, 1, 3.5, 20, 1.0], ["wait", 0.6], ["shot", "dc2_flowers_gnome"],
		["prep_all"], ["book", "Novak family", "family", 4, 3], ["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["prep_all"], ["book", "Babi", "picker", 1, 3], ["prep_all"], ["book", "Lojza", "tramp", 1, 3],
		["hours", 0.4], ["checkin"], ["hours", 3.0], ["wait", 6.0],
		["eval", "debug_send_guests_to('playground', 240)"], ["wait", 4.0],
		["view", 6, 9, 2, 1, 7.0, 15, 1.4], ["wait", 0.5], ["shot", "dc3_playground"], ["wait", 0.6], ["shot", "dc4_playground_b"],
		["eval", "debug_send_guests_to('ping_pong', 240)"], ["wait", 4.0],
		["view", 9, 9, 1, 1, 5.0, 25, 1.2], ["wait", 0.4], ["shot", "dc5_pingpong"], ["wait", 0.4], ["shot", "dc6_pingpong_b"],
		["eval", "debug_send_guests_to('picnic_table', 240)"], ["wait", 4.0],
		["view", 8, 6, 1, 1, 4.5, 25, 1.1], ["wait", 0.5], ["shot", "dc7_picnic"],
		["eval", "debug_send_guests_to('bench', 240)"], ["wait", 4.0],
		["view", 6, 6, 1, 1, 4.0, 15, 1.1], ["wait", 0.5], ["shot", "dc8_bench"],
		["eval", "debug_send_guests_to('hammock', 240)"], ["wait", 4.0],
		["view", 11, 9, 1, 1, 4.5, 20, 1.1], ["wait", 0.5], ["shot", "dc9_hammock"],
		["eval", "debug_jump_to(2, 9.0)"], ["wait", 3.0], ["view", 10, 6, 2, 1, 3.5, 20, 1.0], ["wait", 0.6], ["shot", "dc10_gnome_morning"],
	],
	"caravanroom": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 40000], ["clear", 8, 5, 6, 4], ["build", "caravan_1", 9, 6, 0], ["wait", 2.0],
		["player", 9, 8, 180.0], ["wait", 0.5],
		["open_room", 9, 6], ["wait", 1.4], ["shot", "cv0_dinette_messy"],
		["eval", "_interior_manager._caravan_interior._prep.tasks._targets.keys()"],
		["eval", "_interior_manager._caravan_interior._prep.tasks.debug_probe()"],
		["eval", "_interior_manager._caravan_interior._look.set('yaw_deg', 90.0)"], ["wait", 0.6], ["shot", "cv1_kitchen"],
		["eval", "_interior_manager._caravan_interior._look.set('yaw_deg', 180.0)"], ["wait", 0.6], ["shot", "cv2_end"],
		["eval", "_interior_manager._caravan_interior._look.set('yaw_deg', -90.0)"], ["wait", 0.6], ["shot", "cv3_door_side"],
		["eval", "_interior_manager._caravan_interior._look.set('yaw_deg', 0.0)"], ["wait", 0.5],
		["clean_room", "_caravan_interior"], ["wait", 0.6], ["shot", "cv4_made_up"],
		["eval", "GuestManager.get_room_state('9:6')"],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(9, 6), 'caravan_1', 'caravan_2', 0)"], ["wait", 1.2],
		["eval", "_interior_manager._caravan_interior._look.set('yaw_deg', 180.0)"], ["wait", 0.6], ["shot", "cv5_lv2_end"],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(9, 6), 'caravan_2', 'caravan_3', 0)"], ["wait", 1.2],
		["eval", "_interior_manager._caravan_interior._look.set('yaw_deg', 180.0)"], ["wait", 0.6], ["shot", "cv6_lv3_end"],
		["eval", "_interior_manager._caravan_interior._look.set('yaw_deg', 70.0)"], ["wait", 0.6], ["shot", "cv7_lv3_kitchen"],
		["eval", "_interior_manager._caravan_interior._look.set('yaw_deg', 0.0)"], ["wait", 0.6], ["shot", "cv8_lv3_dinette"],
	],
	"signs": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 40000], ["clear", 5, 5, 15, 10], ["build", "tent_1", 6, 6, 0], ["build", "tent_1", 8, 6, 0], ["build", "cabin_1", 10, 6, 0], ["build", "caravan_1", 13, 6, 0],
		["build", "cabin_1", 6, 9, 0], ["wait", 3.0],
		["view", 6, 6, 3, 1, 6.0, 0, 1.2], ["wait", 0.5], ["shot", "sg0_tents"],
		["view", 10, 6, 2, 2, 7.0, 0, 1.4], ["wait", 0.5], ["shot", "sg1_cabin"],
		["view", 13, 6, 2, 1, 5.5, 0, 1.3], ["wait", 0.5], ["shot", "sg2_caravan"],
		["player", 7, 8, 0.0], ["wait", 0.8], ["shot", "sg3_walk_tent"],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(13, 6), 'caravan_1', 'caravan_2', 0)"], ["wait", 2.0],
		["view", 13, 6, 2, 1, 6.5, 20, 1.3], ["wait", 0.5], ["shot", "sg4_caravan2"],
		["eval", "_interior_manager._handle_replace_upgrade(Vector2i(13, 6), 'caravan_2', 'caravan_3', 0)"], ["wait", 2.0],
		["view", 13, 6, 2, 1, 6.5, 20, 1.3], ["wait", 0.5], ["shot", "sg5_caravan3"],
		["eval", "debug_jump_to(1, 22.0)"], ["wait", 3.0], ["view", 13, 6, 2, 1, 6.5, 20, 1.3], ["wait", 0.5], ["shot", "sg6_caravan3_night"],
	],
	"wcboth": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 9000], ["clear", 16, 3, 4, 4], ["build", "toilet_block", 17, 4, 0], ["wait", 0.5],
		["condition", 17, 4, 0.05], ["wait", 0.6],
		["player", 16, 5, 0.0], ["wait", 0.3],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "wc0_left"],
		["eval", "_interior_manager._service_interior.toilet_entry"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks._targets.keys()"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.debug_probe()"],
		["eval", "debug_aim_task(_interior_manager._service_interior._upkeep_prep.tasks, 'bowl_l')"], ["wait", 0.3],
		["eval", "debug_press_mouse(true)"], ["wait", 0.1], ["eval", "debug_press_mouse(false)"], ["wait", 0.6],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.is_scrubbing()"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks._scrub.debug_finish()"], ["wait", 2.6],
		["eval", "[_interior_manager._service_interior._upkeep_prep.tasks.is_scrubbing(), _interior_manager._service_interior._upkeep_prep.tasks._targets['bowl_l']['done']]"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.debug_probe()"], ["shot", "wc1_left_done"],
		["eval", "debug_aim_task(_interior_manager._service_interior._upkeep_prep.tasks, 'stall_l')"], ["wait", 0.3],
		["eval", "[_interior_manager._service_interior._upkeep_prep.tasks._hover, get_viewport().get_mouse_position().y / get_viewport().get_visible_rect().size.y]"], ["shot", "wc1b_left_floor"],
		["eval", "_interior_manager._service_interior.close_service()"], ["wait", 0.8],
		["player", 18, 5, 0.0], ["wait", 0.3],
		["open_room", 17, 4], ["wait", 1.2], ["shot", "wc2_right"],
		["eval", "_interior_manager._service_interior.toilet_entry"],
		["eval", "_interior_manager._service_interior._side_hint_texts()"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.debug_probe()"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.debug_target('stall_r')"],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.debug_target('bowl_r')"],
		["eval", "debug_aim_task(_interior_manager._service_interior._upkeep_prep.tasks, 'stall_r')"], ["wait", 0.3],
		["eval", "[_interior_manager._service_interior._upkeep_prep.tasks._hover, get_viewport().get_mouse_position().y / get_viewport().get_visible_rect().size.y]"],
		["eval", "debug_aim_task(_interior_manager._service_interior._upkeep_prep.tasks, 'bowl_r')"], ["wait", 0.3],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks._hover"],
		["eval", "debug_press_mouse(true)"], ["wait", 0.1], ["eval", "debug_press_mouse(false)"], ["wait", 0.6],
		["eval", "_interior_manager._service_interior._upkeep_prep.tasks.is_scrubbing()"], ["shot", "wc3_right_scrub"],
	],
	"recturn": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 2.0],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * 0.5)"], ["wait", 0.3],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 0.0)"], ["wait", 0.6], ["shot", "rt0_front"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 100.0)"], ["wait", 0.6], ["shot", "rt1_left"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', 179.0)"], ["wait", 0.6], ["shot", "rt2_behind"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -120.0)"], ["wait", 0.6], ["shot", "rt3_right_back"],
		["eval", "_interior_manager._building_interior._look.set('yaw_deg', -70.0)"], ["wait", 0.6], ["shot", "rt4_right"],
	],
	"taptest": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 40000], ["clear", 5, 5, 15, 10], ["build", "pub", 6, 6, 0],
		["build", "cabin_1", 6, 11, 0], ["build", "cabin_1", 9, 11, 0], ["build", "tent_1", 12, 11, 0],
		["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["prep_all"], ["book", "Kristyna", "cheap_chick", 1, 3], ["prep_all"], ["book", "Lojza", "tramp", 1, 3],
		["hours", 0.4], ["checkin"], ["hours", 3.0], ["wait", 6.0],
		["eval", "debug_send_guests_to('pub', 240)"], ["wait", 1.0],
		["player", 7, 9, 180.0], ["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('pub'))"], ["wait", 2.0],
		["eval", "get_viewport().warp_mouse(debug_screen_of_cam(_interior_manager._service_interior._interior_camera, _interior_manager._service_interior._pub_main_root.to_global(Vector3(1.275, 1.28, -1.405))))"], ["wait", 0.4], ["shot", "tp0_room_hover"],
		["eval", "_interior_manager._service_interior._open_counter_game()"], ["wait", 2.5], ["shot", "tp1_open"],
		["eval", "_interior_manager._service_interior._counter_game.set('_pull', true)"], ["wait", 1.6], ["shot", "tp2_pulling"],
		["wait", 1.6], ["eval", "_interior_manager._service_interior._counter_game.set('_pull', false)"], ["wait", 0.3],
		["eval", "_interior_manager._service_interior._counter_game.set('_push', true)"], ["wait", 0.5], ["shot", "tp3_foaming"],
		["wait", 0.3], ["eval", "_interior_manager._service_interior._counter_game.set('_push', false)"], ["wait", 0.6], ["shot", "tp4_poured"],
		["eval", "[_interior_manager._service_interior._counter_game.get('_beer'), _interior_manager._service_interior._counter_game.get('_foam'), _interior_manager._service_interior._counter_game.get('_queue').size()]"],
		["eval", "_interior_manager._service_interior._counter_game._serve()"], ["wait", 0.25], ["shot", "tp5_served"], ["wait", 1.5], ["shot", "tp6_next"],
		["eval", "_interior_manager._service_interior._counter_game.set('_pull', true)"], ["wait", 5.0], ["shot", "tp7_overflow"], ["eval", "_interior_manager._service_interior._counter_game.set('_pull', false)"],
		["eval", "CoreRoot.get_money()"],
	],
	"hatchtest": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 40000], ["clear", 5, 5, 15, 10], ["build", "restaurant", 6, 6, 0], ["build", "vecerka", 11, 6, 0],
		["build", "cabin_1", 6, 11, 0], ["build", "cabin_1", 9, 11, 0], ["build", "tent_1", 12, 11, 0],
		["prep_all"], ["book", "Novak family", "family", 4, 3], ["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["prep_all"], ["book", "Babi", "picker", 1, 3],
		["hours", 0.4], ["checkin"], ["hours", 3.0], ["wait", 6.0],
		# (The bistro's stations: tools/bistro_shots.tscn.)
		["player", 7, 9, 180.0],
		["eval", "debug_send_guests_to('vecerka', 240)"], ["wait", 1.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('vecerka'))"], ["wait", 2.0],
		["eval", "_interior_manager._service_interior._open_counter_game()"], ["wait", 2.6], ["shot", "tl0_customer"],
		["eval", "_interior_manager._service_interior._counter_game._press('1')"], ["eval", "_interior_manager._service_interior._counter_game._press('9')"], ["wait", 0.3],
		["eval", "_interior_manager._service_interior._counter_game._clicked('crank')"], ["wait", 0.8], ["shot", "tl1_overcharge"],
		["eval", "_interior_manager._service_interior._counter_game.debug_key_total()"], ["wait", 0.3], ["shot", "tl2_keyed"],
		["eval", "_interior_manager._service_interior._counter_game._clicked('crank')"], ["wait", 0.8], ["shot", "tl3_paid"],
		["eval", "_interior_manager._service_interior._counter_game.debug_count_change()"], ["wait", 0.3], ["shot", "tl4_change"],
		["eval", "_interior_manager._service_interior._counter_game._clicked('note')"], ["wait", 0.5], ["shot", "tl5_done"],
	],
	"torch": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 30000], ["clear", 8, 3, 10, 5], ["build", "cabin_1", 10, 4, 0], ["build", "tent_1", 14, 4, 0], ["wait", 6.0],
		["hours", 14.0], ["wait", 3.0],
		["player", 12, 8, 0.0], ["wait", 1.5], ["shot", "tq0_out"],
		["eval", "_player.rotate_y(0.9)"], ["wait", 0.15], ["shot", "tq1_out_turn"], ["wait", 1.5], ["shot", "tq2_out_settled"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('cabin_1'))"], ["wait", 1.6],
		["eval", "_interior_manager._cabin_interior._toggle_manual_lights()"], ["wait", 0.8],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.5, 0.5))"], ["wait", 1.0], ["shot", "tq3_room_mid"],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.2, 0.62))"], ["wait", 0.08], ["shot", "tq4_room_moving"], ["wait", 1.0], ["shot", "tq5_room_left"],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.82, 0.3))"], ["wait", 1.0], ["shot", "tq6_room_upright"],
		["eval", "_interior_manager._cabin_interior._torch.is_on()"],
		["eval", "_interior_manager._cabin_interior._toggle_manual_lights()"], ["wait", 0.8], ["shot", "tq7_lights_on"],
		["eval", "_interior_manager._cabin_interior._torch.is_on()"], ["wait", 2.0], ["shot", "tq8_lights_on_late"],
		["eval", "_interior_manager._cabin_interior.close_cabin()"], ["wait", 1.0], ["shot", "tq9_back_out"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('tent_1'))"], ["wait", 1.6],
		["eval", "get_viewport().warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.4, 0.7))"], ["wait", 1.0], ["shot", "tq10_tent"],
		["eval", "_interior_manager._tent_interior._torch.is_on()"],
	],
	"rings": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["auto_checkin", false],
		["money", 30000], ["clear", 8, 3, 10, 5], ["build", "cabin_1", 10, 4, 0], ["build", "tent_1", 14, 4, 0], ["wait", 7.0],
		["prep_all"], ["book", "Pepa", "drunk", 2, 3, 90], ["prep_all"], ["book", "Novak family", "family", 1, 3, 240], ["wait", 1.0],
		["player", 12, 7, 180.0], ["wait", 1.0], ["shot", "rg0"],
		["hours", 0.9], ["wait", 1.0], ["shot", "rg1"],
		["hours", 0.7], ["wait", 1.0], ["shot", "rg2_gate"],
		["eval", "debug_arrivals()"],
	],
	"doors": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 30000], ["clear", 8, 3, 10, 5], ["build", "cabin_1", 10, 4, 0], ["wait", 8.0],
		["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["hours", 0.4], ["checkin"],
		["view", 10, 4, 2, 2, 7.0, 15, 1.0],
		["until", "_guest_agents._parties.size() > 0 and str(_guest_agents._parties.values()[0].get('info', {}).get('activity', {}).get('kind', '')) == 'arrive'", 10.0],
		["eval", "[_guest_agents._parties.values()[0].get('entry', {}), _guest_agents._parties.values()[0].get('info', {}).get('activity', {})]"],
		["until", "_guest_agents._parties.values()[0].has('entering')", 60.0],
		["shot", "dr0"], ["wait", 0.25], ["shot", "dr1"], ["wait", 0.25], ["shot", "dr2"], ["wait", 0.25], ["shot", "dr3"], ["wait", 0.25], ["shot", "dr4"], ["wait", 0.5], ["shot", "dr5"], ["wait", 1.5], ["shot", "dr6"],
		["eval", "_guest_agents._parties.values()[0].get('inside', false)"],
	],
	"pubfolk": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 40000], ["clear", 5, 5, 15, 10], ["build", "pub", 6, 6, 0], ["build", "restaurant", 10, 6, 0], ["build", "vecerka", 14, 6, 0],
		["build", "cabin_1", 6, 11, 0], ["build", "cabin_1", 9, 11, 0], ["build", "tent_1", 12, 11, 0], ["build", "tent_1", 14, 11, 0], ["build", "tent_1", 16, 11, 0],
		["prep_all"], ["book", "Lojza", "tramp", 1, 3], ["prep_all"], ["book", "Novak family", "family", 2, 3], ["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["prep_all"], ["book", "Babi", "picker", 1, 3], ["prep_all"], ["book", "Kristyna", "cheap_chick", 1, 3], ["prep_all"], ["book", "Mirek", "quiet_guy", 1, 3],
		["hours", 0.4], ["checkin"], ["eval", "debug_guest_statuses()"], ["hours", 3.0], ["wait", 6.0],
		["eval", "debug_send_guests_to('pub', 240)"], ["wait", 1.0],
		["player", 7, 9, 180.0], ["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('pub'))"], ["wait", 2.5], ["shot", "pf_pub0"], ["wait", 2.0], ["shot", "pf_pub1"],
		["eval", "_interior_manager._service_interior._life.headcount()"],
		["eval", "_interior_manager.close_everything()"], ["wait", 1.0],
		["eval", "debug_send_guests_to('restaurant', 240)"], ["wait", 1.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('restaurant'))"], ["wait", 2.5], ["shot", "pf_bistro0"], ["wait", 2.0], ["shot", "pf_bistro1"],
		["eval", "_interior_manager.close_everything()"], ["wait", 1.0],
		["eval", "debug_send_guests_to('vecerka', 240)"], ["wait", 1.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('vecerka'))"], ["wait", 2.5], ["shot", "pf_shop0"],
	],
	"firefolk": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 30000], ["clear", 6, 6, 12, 8], ["build", "bonfire", 10, 9, 0], ["build", "cabin_1", 6, 6, 0], ["build", "cabin_1", 14, 6, 0], ["build", "tent_1", 7, 11, 0], ["build", "tent_1", 15, 11, 0],
		["prep_all"], ["book", "Lojza", "tramp", 1, 3], ["prep_all"], ["book", "Novak family", "family", 2, 3], ["prep_all"], ["book", "Pepa", "drunk", 1, 3], ["prep_all"], ["book", "Babi", "picker", 1, 3],
		["hours", 0.4], ["checkin"], ["eval", "debug_guest_statuses()"],
		["hours", 7.5], ["wait", 1.0], ["eval", "debug_send_guests_to('bonfire', 240)"], ["wait", 2.5],
		["eval", "get_tree().get_nodes_in_group('campfire')[0].set('fuel', 1.0)"], ["wait", 2.0],
		["eval", "get_tree().get_nodes_in_group('campfire')[0].guests_here"],
		["view", 10, 9, 1, 1, 5.2, 20, 0.9], ["wait", 0.6], ["shot", "ff0"],
		["view", 10, 9, 1, 1, 3.0, 140, 0.8], ["wait", 0.6], ["shot", "ff1"], ["wait", 1.2], ["shot", "ff1b"],
		["view", 10, 9, 1, 1, 4.2, 250, 0.9], ["wait", 0.6], ["shot", "ff2"],
		["eval", "debug_jump_to(1, 21.0)"], ["wait", 2.5],
		["view", 10, 9, 1, 1, 5.2, 20, 0.9], ["wait", 0.6], ["shot", "ff3_night"],
		["view", 10, 9, 1, 1, 3.6, 300, 0.9], ["wait", 0.6], ["shot", "ff4_night"],
	],
	"firetest": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 20000], ["clear", 8, 8, 5, 5], ["build", "bonfire", 10, 10, 0], ["wait", 1.0],
		["eval", "debug_jump_to(1, 21.2)"], ["wait", 2.0],
		["eval", "get_tree().get_nodes_in_group('campfire')[0].set('fuel', 1.0)"], ["wait", 1.5],
		["eval", "[get_tree().get_nodes_in_group('campfire')[0]._bed_mat, get_tree().get_nodes_in_group('campfire')[0]._bed_mat.get_shader_parameter('heat'), get_tree().get_nodes_in_group('campfire')[0]._flames.size(), get_tree().get_nodes_in_group('campfire')[0]._light.light_energy]"],
		["view", 10, 10, 1, 1, 3.2, 20], ["wait", 0.5], ["shot", "ft0"],
		["view", 10, 10, 1, 1, 2.4, 110], ["wait", 0.5], ["shot", "ft1"],
	],
	"playtime": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 40000], ["clear", 5, 5, 15, 10], ["build", "lake_slide", 6, 6, 0], ["build", "sports_field", 10, 6, 0],
		["build", "cabin_1", 6, 11, 0], ["build", "cabin_1", 9, 11, 0], ["build", "tent_1", 12, 11, 0], ["build", "tent_1", 14, 11, 0],
		["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["prep_all"], ["book", "Novak family", "family", 4, 3], ["prep_all"], ["book", "Lojza", "tramp", 1, 3], ["prep_all"], ["book", "Kristyna", "cheap_chick", 1, 3],
		["hours", 0.4], ["checkin"], ["hours", 3.0], ["wait", 6.0],
		["eval", "debug_send_guests_to('lake_slide', 240)"], ["wait", 4.0],
		["view", 6, 6, 2, 1, 9.0, 20], ["wait", 0.5], ["shot", "pl_slide0"], ["wait", 1.2], ["shot", "pl_slide1"], ["wait", 1.2], ["shot", "pl_slide2"],
		["wait", 1.0], ["shot", "pl_slide3"], ["wait", 0.6], ["shot", "pl_slide4"], ["wait", 0.5], ["shot", "pl_slide5"], ["wait", 1.5], ["shot", "pl_slide6"],
		["view", 6, 6, 2, 1, 5.0, 60], ["wait", 2.0], ["shot", "pl_slide_close"],
		["eval", "debug_send_guests_to('sports_field', 240)"], ["wait", 5.0],
		["view", 10, 6, 2, 1, 9.0, 15], ["wait", 0.5], ["shot", "pl_court0"], ["wait", 0.6], ["shot", "pl_court1"], ["wait", 0.6], ["shot", "pl_court2"], ["wait", 2.0], ["shot", "pl_court3"],
		["view", 10, 6, 2, 1, 5.0, 70], ["wait", 1.5], ["shot", "pl_court_close"],
		["eval", "get_tree().get_nodes_in_group('attraction').map(func(n): return [n.name, n.get('guests_here')])"],
	],
	"attractions": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 20000], ["clear", 8, 8, 12, 6], ["build", "bonfire", 10, 10, 0], ["build", "lake_slide", 13, 10, 0], ["build", "sports_field", 16, 10, 0], ["wait", 6.0],
		["view", 10, 10, 1, 1, 4.0, 25], ["wait", 0.5], ["shot", "at_fire_day"],
		["view", 13, 10, 2, 1, 7.0, 30], ["wait", 0.5], ["shot", "at_slide_day"],
		["view", 16, 10, 2, 1, 7.0, 30], ["wait", 0.5], ["shot", "at_field_day"],
		["eval", "debug_jump_to(2, 21.5)"], ["wait", 3.0],
		["view", 10, 10, 1, 1, 4.0, 25], ["wait", 0.5], ["shot", "at_fire_night"],
		["eval", "get_tree().get_nodes_in_group('campfire')[0].set('fuel', 0.8)"], ["wait", 4.0], ["shot", "at_fire_lit"],
		["eval", "get_tree().get_nodes_in_group('campfire')[0].add_log()"], ["wait", 0.35], ["shot", "at_fire_log_fly"], ["wait", 0.35], ["shot", "at_fire_flare"],
		["wait", 2.0], ["view", 10, 10, 1, 1, 2.2, 60], ["wait", 0.5], ["shot", "at_fire_close"],
		["view", 10, 10, 1, 1, 5.5, 200], ["wait", 0.5], ["shot", "at_fire_back"],
		["eval", "debug_jump_to(3, 9.0)"], ["wait", 3.0], ["view", 10, 10, 1, 1, 4.0, 25], ["wait", 0.5], ["shot", "at_fire_morning"],
	],
	"foodtour": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 20000], ["clear", 9, 9, 10, 5], ["build", "pub", 10, 10, 0], ["build", "restaurant", 13, 10, 0], ["build", "vecerka", 16, 10, 0], ["wait", 0.8],
		["view", 10, 10, 2, 2, 7.0, 20], ["wait", 0.5], ["shot", "ft_ext_pub"],
		["view", 13, 10, 2, 2, 7.0, 20], ["wait", 0.5], ["shot", "ft_ext_bistro"],
		["view", 16, 10, 2, 2, 7.0, 20], ["wait", 0.5], ["shot", "ft_ext_jednota"],
		["player", 11, 14, 180.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('pub'))"], ["wait", 1.6], ["shot", "ft_pub"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', 40.0)"], ["wait", 0.6], ["shot", "ft_pub_r"],
		["eval", "_interior_manager._service_interior._look.set('yaw_deg', -40.0)"], ["wait", 0.6], ["shot", "ft_pub_l"],
		["eval", "_interior_manager.close_everything()"], ["wait", 1.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('restaurant'))"], ["wait", 1.6], ["shot", "ft_bistro"],
		["eval", "_interior_manager._service_interior._switch_service_room(1)"], ["wait", 1.4], ["shot", "ft_kitchen"],
		["eval", "_interior_manager._service_interior._switch_service_room(1)"], ["wait", 1.4], ["shot", "ft_cellar"],
		["eval", "_interior_manager.close_everything()"], ["wait", 1.0],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('vecerka'))"], ["wait", 1.6], ["shot", "ft_shop"],
		["eval", "_interior_manager._service_interior._switch_service_room(1)"], ["wait", 1.4], ["shot", "ft_store"],
	],
	"bazaar": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 16.0],
		["eval", "debug_close_msgboxes()"], ["eval", "debug_bazaar_fill(3)"], ["eval", "debug_bazaar()"],
		["eval", "debug_browser('bazar-hlubocany.cz')"], ["wait", 1.0], ["eval", "_debug_browser._start_dial()"], ["wait", 16.0], ["shot", "bz0_page"],
		["eval", "debug_browser_link('bazaar://list/' + str(_bazaar.in_box()[0]['id']))"], ["wait", 5.0], ["shot", "bz1_listed"],
		["eval", "debug_bazaar()"],
		["eval", "_on_day_phase_started()"], ["eval", "debug_bazaar()"],
		["eval", "debug_set_day(_day_index + 1)"], ["eval", "_on_day_phase_started()"], ["eval", "debug_set_day(_day_index + 1)"], ["eval", "_on_day_phase_started()"],
		["eval", "debug_set_day(_day_index + 1)"], ["eval", "_on_day_phase_started()"], ["eval", "debug_set_day(_day_index + 1)"], ["eval", "_on_day_phase_started()"], ["eval", "_day_index"],
		["eval", "debug_bazaar()"],
		["eval", "debug_browser_link('bazar-hlubocany.cz')"], ["wait", 5.0], ["shot", "bz2_sold"],
	],
	"saveround": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 16.0],
		["eval", "debug_mark_saved_bits()"], ["eval", "debug_saved_bits()"],
		["eval", "debug_save_and_reload()"], ["wait", 2.0], ["wait_gameplay"], ["wait", 16.0],
		["eval", "debug_saved_bits()"], ["shot", "sr0_after_load"],
		["eval", "[_interior_manager._building_interior._crt_ui._state, _interior_manager._building_interior._crt_ui._open, _interior_manager._building_interior.is_open(), _interior_manager._building_interior.get('_crt_view_active')]"],
		["wait", 10.0], ["shot", "sr1_later"],
		["eval", "[_interior_manager._building_interior._crt_ui._state, _interior_manager._building_interior._crt_ui._open]"],
	],
	"newgame_crt": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 16.0], ["shot", "ng0"],
		["eval", "[_interior_manager._building_interior._crt_ui._state, _interior_manager._building_interior._crt_ui._open, _interior_manager._building_interior.is_open(), _interior_manager._building_interior.get('_crt_view_active')]"],
	],
	"guestout": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["eval", "debug_set_day(3)"], ["money", 20000], ["clear", 9, 5, 10, 8], ["build", "cabin_1", 10, 6, 0], ["build", "tent_1", 16, 6, 0],
		["build", "path", 13, 5, 0], ["build", "path", 13, 6, 0], ["build", "lamp_post", 13, 5, 0],
		["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["prep_all"], ["book", "Vlasta", "quiet_guy", 1, 3], ["hours", 0.4], ["checkin"],
		["hours", 15.5], ["wait", 2.0], ["eval", "debug_guest_statuses()"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["player", 13, 9, 180.0], ["wait", 1.0], ["shot", "go0_before"],
		["eval", "debug_director('guest_out')"], ["wait", 0.6], ["shot", "go1_guest_out"],
		["eval", "_director_fx.guest_seen"],
		["eval", "_world_3d.get_node('DirectorGuestOut').global_position.distance_to(_player.global_position)"],
		["eval", "debug_player_toward('DirectorGuestOut', 0.3)"], ["wait", 0.8], ["shot", "go2_closer"],
		["eval", "debug_player_toward('DirectorGuestOut', 0.4)"], ["wait", 0.8], ["shot", "go3_gone"],
		["eval", "_world_3d.get_node_or_null('DirectorGuestOut') == null"],
		["eval", "_director_fx.clear()"], ["wait", 0.5], ["eval", "debug_guest_thoughts()"],
	],
	"dirguests": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["money", 20000], ["clear", 9, 5, 10, 8], ["eval", "debug_occupants([Vector2i(10,6), Vector2i(11,7), Vector2i(13,6), Vector2i(14,6), Vector2i(13,7), Vector2i(14,7), Vector2i(16,9), Vector2i(17,10)])"],
		["build", "cabin_1", 10, 6, 0], ["build", "cabin_1", 13, 6, 0], ["build", "tent_1", 16, 6, 0],
		["eval", "debug_cells([Vector2i(10,6), Vector2i(13,6), Vector2i(16,6)])"],
		["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["wait", 0.5], ["eval", "debug_guest_statuses()"],
		["prep_all"], ["book", "Lojza", "drunk", 2, 3], ["wait", 0.5], ["eval", "debug_guest_statuses()"],
		["prep_all"], ["book", "Vlasta", "quiet_guy", 1, 3], ["wait", 0.5], ["eval", "debug_guest_statuses()"],
		["hours", 0.4], ["eval", "debug_arrivals()"], ["checkin"], ["wait", 1.0], ["eval", "debug_guest_statuses()"],
		["hours", 12.0], ["wait", 2.0], ["eval", "debug_guest_statuses()"], ["eval", "_night_feed.slow_context()"],
	],
	"fullnight": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"],
		["eval", "debug_set_day(4)"], ["money", 20000], ["clear", 9, 5, 10, 8], ["build", "cabin_1", 10, 6, 0], ["build", "cabin_1", 13, 6, 0], ["build", "tent_1", 16, 6, 0], ["build", "toilet_block", 12, 9, 0],
		["build", "path", 12, 5, 0], ["build", "path", 12, 6, 0], ["build", "path", 12, 7, 0], ["build", "path", 12, 8, 0], ["build", "lamp_post", 12, 6, 0], ["build", "lamp_post", 12, 8, 0],
		["prep_all"], ["book", "Pepa", "drunk", 2, 3], ["prep_all"], ["book", "Lojza", "drunk", 2, 3], ["prep_all"], ["book", "Vlasta", "quiet_guy", 1, 3], ["hours", 0.4], ["checkin"],
		["eval", "debug_guest_statuses()"], ["eval", "debug_cells([Vector2i(10,6), Vector2i(13,6), Vector2i(16,6)])"],
		["hours", 10.0],
		["wait", 2.0],
		["eval", "[_time_of_day_hours, _director.snapshot().state, _enemy_brains.size()]"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('main_building'))"], ["wait", 2.0], ["eval", "_interior_manager._building_interior._exit_crt_view()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0], ["player", 12, 7, 0.0],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["keyhold", "W", true], ["wait", 3.0], ["keyhold", "W", false], ["eval", "_player.rotate_y(2.4)"], ["wait", 17.0], ["eval", "debug_director_line()"],
		["eval", "_interior_manager.handle_structure_interact(debug_structure_of_type('main_building'))"], ["wait", 2.0], ["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["wait", 20.0], ["eval", "debug_director_line()"],
		["eval", "[_time_of_day_hours, _director.log, _player_health]"],
	],
	"bundo": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 18.0],
		["money", 9000], ["clear", 8, 5, 6, 6],
		["eval", "_interior_manager._building_interior._crt_ui._on_program_installed('builder')"], ["eval", "_interior_manager._building_interior._crt_ui.open_app('builder')"], ["wait", 3.5],
		["eval", "debug_close_msgboxes()"], ["wait", 0.4],
		["eval", "debug_builder_map().debug_center_on(Vector2i(10, 7))"], ["wait", 0.6],
		["eval", "debug_builder_map().set_selected_building('cabin_1')"],
		["eval", "debug_mouse_to_builder_cell(Vector2i(10, 7))"], ["wait", 0.3],
		["eval", "[debug_money(), debug_builder_map().hover_coord]"],
		["eval", "debug_click_at(get_viewport().get_mouse_position().x, get_viewport().get_mouse_position().y)"], ["wait", 0.8],
		["eval", "[debug_money(), debug_cell_type(Vector2i(10, 7)), debug_builder_map()._undo.size(), debug_builder_map()._pending_build_wait, _interior_manager._building_interior.is_crt_view_active(), get_viewport().gui_get_hovered_control()]"],
		["eval", "debug_builder_map()._handle_left_press(debug_builder_map()._cell_iso(Vector2(10, 7)))"], ["wait", 0.6],
		["eval", "[debug_money(), debug_cell_type(Vector2i(10, 7)), debug_builder_map()._undo.size()]"],
		["eval", "debug_builder_map().undo_last()"], ["wait", 0.6],
		["eval", "[debug_money(), debug_cell_type(Vector2i(10, 7)), debug_builder_map()._undo.size()]"],
		["eval", "debug_builder_map().undo_last()"],
	],
	"pauseclick": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 2.0],
		["eval", "debug_tap_key(4194305)"], ["wait", 0.5],
		["eval", "[_pause_menu.is_open(), get_tree().paused, debug_mouse_mode(), _pause_menu._list._rows.size()]"], ["shot", "pc0_paused_at_pc"],
		["eval", "_pause_menu._list._rows[0].get_global_rect()"],
		["eval", "get_viewport().warp_mouse(_pause_menu._list._rows[0].get_global_rect().get_center())"], ["wait", 0.3],
		["eval", "debug_hovered_control()"],
		["eval", "debug_click_at(_pause_menu._list._rows[0].get_global_rect().get_center().x, _pause_menu._list._rows[0].get_global_rect().get_center().y)"], ["wait", 0.5],
		["eval", "[_pause_menu.is_open(), get_tree().paused, debug_mouse_mode(), _interior_manager._building_interior.is_crt_view_active()]"],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.2],
		["eval", "debug_tap_key(4194305)"], ["wait", 0.5], ["eval", "[_pause_menu.is_open(), _pause_menu._leave_text]"], ["shot", "pc1_paused_in_room"],
		["eval", "_pause_menu._on_activated('leave')"], ["wait", 1.0],
		["eval", "[_pause_menu.is_open(), get_tree().paused, _is_any_interior_open(), debug_mouse_mode()]"],
	],
	"farclick": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.6],
		["eval", "_lake_trip._start_rowing('far')"], ["wait", 1.0], ["eval", "_lake_trip.set('_dest', 'far')"],
		["eval", "_lake_trip._lake_node().boat.set('global_position', _lake_trip._lake_node().far_jetty_end + Vector3(1.6, 0, 0))"], ["eval", "_lake_trip._arrive()"], ["wait", 1.0],
		["eval", "_lake_trip._look.set('yaw_deg', 150.0)"], ["wait", 1.0],
		["eval", "debug_screen_of_cam(_lake_trip._cam, _lake_trip._lake_node().boat.global_position + Vector3(0, 0.6, 0))"],
		["eval", "get_viewport().warp_mouse(debug_screen_of_cam(_lake_trip._cam, _lake_trip._lake_node().boat.global_position + Vector3(0, 0.6, 0)))"], ["wait", 0.5],
		["eval", "[_lake_trip._hover, debug_hovered_control(), debug_mouse_mode()]"], ["shot", "fc0_far_boat"],
		["eval", "[_lake_trip._hot.keys(), _lake_trip._lake_node().get_node_or_null('FarShore'), _lake_trip._cam.get_viewport().get_visible_rect().size, _lake_trip._mouse_in_cam_viewport(), _lake_trip._lake_node().boat.global_position, _lake_trip._cam.global_position]"],
		["eval", "debug_click_at(get_viewport().get_mouse_position().x, get_viewport().get_mouse_position().y)"], ["wait", 0.5],
		["eval", "[_lake_trip._state, _lake_trip._dest]"],
	],
	"winnear": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 7.0],
		["eval", "debug_near_window(3.0)"],
	],
	"deskview": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 7.0],
		["eval", "_interior_manager._building_interior._window_vp.render_target_update_mode"], ["eval", "_interior_manager._building_interior._window_cam.global_position"],
		["eval", "_interior_manager._building_interior._exit_crt_view()"], ["wait", 1.5], ["shot", "d0_room_day"],
		["hours", 9.6], ["wait", 2.0], ["shot", "d1_room_dusk"],
		["hours", 1.0], ["wait", 2.0], ["shot", "d2_room_late_dusk"],
		["hours", 2.0], ["wait", 2.0], ["shot", "d3_room_night"],
	],
	"papermap": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["money", 9000], ["clear", 7, 3, 7, 6], ["wait", 2.0],
		["build", "path", 9, 3, 0], ["build", "path", 9, 4, 0], ["build", "path", 9, 5, 0], ["build", "path", 10, 5, 0], ["build", "path", 11, 5, 0],
		["build", "tent_1", 8, 4, 0], ["build", "tent_1", 8, 6, 0], ["build", "cabin_1", 10, 6, 0], ["build", "toilet_block", 12, 3, 0], ["build", "lamp_post", 9, 4, 0], ["wait", 0.5],
		["prep_all"], ["auto_checkin", false], ["book", "Pepa", "drunk", 1, 2, 0], ["build", "tent_1", 12, 7, 0], ["hours", 0.2], ["wait", 1.0],
		["eval", "_pda.set('force_open', true)"], ["eval", "_hud_manager.set('force_side', true)"], ["wait", 1.2], ["shot", "m0_map"],
	],
	"corn": [
		["wait_menu"], ["call", "_on_menu_new_game_pressed", []], ["wait_gameplay"], ["wait", 1.0],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 0.8],
		["clear", 0, 12, 3, 4], ["wait", 1.0],
		["player", 1, 14, 90.0], ["wait", 1.0], ["shot", "k0_a"],
		["player", 1, 14, 270.0], ["wait", 1.0], ["shot", "k1_b"],
		["hours", 12.0], ["wait", 2.0], ["player", 1, 14, 90.0], ["wait", 1.0], ["shot", "k2_night_a"], ["player", 1, 14, 270.0], ["wait", 1.0], ["shot", "k3_night_b"],
	],
	"probe": [
		["wait_menu"], ["wait", 1.0],
		["eval", "get_viewport().get_visible_rect().size"],
		["eval", "get_tree().root.size"],
		["eval", "get_tree().root.content_scale_factor"],
		["eval", "DisplayServer.window_get_size()"],
	],
	"tour": [
		["wait_menu"], ["wait", 2.0], ["shot", "01_menu"],
		["call", "_on_menu_new_game_pressed", []],
		["wait", 0.25], ["shot", "02_loading_new"],
		["wait_gameplay"], ["wait", 1.0], ["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 2.5], ["shot", "03_gameplay"],
		["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 6.0], ["shot", "04_crt"],
	],
}

var _main: Node
var _out_dir := "user://shots"
var _steps: Array = []
var _step_index := 0
var _wait_left := 0.0
var _waiting_for := ""


## Out of the way of whoever sits at this PC while a check runs in a window (the user 12. 11.:
## "every test comes up in a window and I have to alt-tab to free my mouse"): the window cannot
## take the focus (a click on it gives it none), it goes down and comes up again without it, so
## the focus it took as it opened goes back where it was and the game's caught mouse is not
## the PC's; it sits in the screen's bottom right corner. --keep-focus for a check you watch.
func _stay_out_of_the_way() -> void:
	if DisplayServer.get_name() == "headless" or "--keep-focus" in OS.get_cmdline_user_args():
		return
	var w := get_window()
	w.unfocusable = true
	w.mode = Window.MODE_MINIMIZED
	for i in 3:
		await get_tree().process_frame
	w.mode = Window.MODE_WINDOWED
	var usable := DisplayServer.screen_get_usable_rect(w.current_screen)
	w.position = usable.end - w.size - Vector2i(8, 8)


func _ready() -> void:
	_stay_out_of_the_way()
	var scenario := "boot"
	var steps_file := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_out_dir = arg.get_slice("=", 1)
		elif arg.begins_with("--steps="):
			steps_file = arg.substr(8)
		elif arg.begins_with("--follow="):
			_follow_file = arg.substr(9)
	_steps = SCENARIOS.get(scenario, SCENARIOS["boot"]).duplicate(true)
	# A scenario of one's own from a JSON file (an array of the steps above), so a session
	# can look at a moment without adding it here.
	if steps_file != "":
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(steps_file))
		if parsed is Array:
			_steps = parsed
		else:
			push_error("SHOT DRIVER: --steps=%s is not a JSON array" % steps_file)
	# Work goes by gestures of the mouse (scripts/ui/gesture.gd): the scenarios' held
	# clicks and keys make the strokes by themselves.
	load("res://scripts/ui/gesture.gd").auto = true
	DirAccess.make_dir_recursive_absolute(_out_dir)
	EventBus.BuildRejected.connect(func(t, p, _r, why): print("SHOT DRIVER build rejected %s at %s: %s" % [t, p, why]))
	EventBus.DemolishRejected.connect(func(r, why): print("SHOT DRIVER clear rejected %s: %s" % [r, why]))
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Do not steal focus from whoever is using the PC (the user may be playing), and do
	# not pause the game when it does not have focus.
	get_window().unfocusable = true
	call_deferred("_detach_and_boot")


## --full-hd: a small or hidden desktop cuts the launcher's --resolution to 720p without a word,
## so the window is set again once the game stands.
var _full_hd_due := "--full-hd" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"


func _go_full_hd() -> void:
	var w := get_tree().root
	w.mode = Window.MODE_WINDOWED
	await get_tree().process_frame
	w.borderless = true
	w.size = Vector2i(1920, 1080)
	for i in 8:
		await get_tree().process_frame
	print("SHOT DRIVER canvas ", w.get_visible_rect().size, " window ", w.size)


func _detach_and_boot() -> void:
	var root := get_tree().root
	get_parent().remove_child(self)
	root.add_child(self)
	get_tree().change_scene_to_file(MAIN_SCENE)


var _until_expr := ""
var _until_deadline := 0


## `-- --follow=FILE`: the steps done, the game stays up and takes the next ones from FILE each
## time it is written (a JSON array, as --steps), so a look is tuned in seconds, not in a boot
## of minutes for every try. An empty array, or FOLLOW_IDLE_S without a new one, ends the run.
const FOLLOW_IDLE_S := 900.0
var _follow_file := ""
var _follow_seen := ""
var _follow_since := 0


## True while there is something to wait for or to do.
func _follow() -> bool:
	if _follow_since == 0:
		_follow_since = Time.get_ticks_msec()
		print("SHOT DRIVER: waiting for %s" % _follow_file)
	_wait_left = 0.25
	var text := FileAccess.get_file_as_string(_follow_file) if FileAccess.file_exists(_follow_file) else ""
	if text == "" or text == _follow_seen:
		return Time.get_ticks_msec() - _follow_since < int(FOLLOW_IDLE_S * 1000.0)
	var parsed = JSON.parse_string(text)
	if not (parsed is Array):
		return true # half written: read again
	_follow_seen = text
	_follow_since = 0
	if (parsed as Array).is_empty():
		return false
	_steps = parsed
	_step_index = 0
	return true


## Waiting parties are checked in by hand in the game; scenarios that are not about the
## barrier get it done for them every second. ["auto_checkin", false] turns it off.
var _auto_checkin := true
var _checkin_timer := 0.0
## ["auto_accept", true]: every booking letter answered as it comes, taken if it fits (a
## player at the PC all day: the letters' cadence in the real camp).
var _auto_accept := false


## ["eye_trace", seconds, room]: every frame the eye on the screen (the room's, interior_manager's
## `room`, while it is open, else the camp's) printed "EYETRACE t which x y z yaw pitch" (a walk
## through a door measured: where it stops, where the two walks hand over).
var _trace_left := 0.0
var _trace_t := 0.0
var _trace_room := ""
var _trace_tag := ""


func _eye_trace(delta: float) -> void:
	_trace_left -= delta
	_trace_t += delta
	var room = _main._interior_manager.get(_trace_room) if _main != null else null
	var cam: Camera3D = null
	var which := "camp"
	if room != null and room.has_method("is_open") and bool(room.call("is_open")):
		cam = room.get("_interior_camera") as Camera3D
		which = "room"
	if cam == null and _main.get("_player") != null:
		var cams: Array = (_main.get("_player") as Node).find_children("*", "Camera3D", true, false)
		cam = cams[0] as Camera3D if not cams.is_empty() else null
	if cam == null:
		return
	var p := cam.global_position
	var r := cam.global_rotation
	var bp: Vector3 = (_main.get("_player") as Node3D).global_position if _main.get("_player") != null else Vector3.ZERO
	print("EYETRACE %.4f %s %.4f %.4f %.4f %.4f %.4f %s %.4f %.4f %d %s" % [_trace_t, which, p.x, p.y, p.z, r.y, r.x, cam.name, bp.x, bp.z, Engine.get_physics_frames(), _trace_tag])


func _process(delta: float) -> void:
	if _trace_left > 0.0:
		_eye_trace(delta)
	_checkin_timer -= delta
	if _checkin_timer <= 0.0 and _main != null and (_auto_checkin or _auto_accept):
		_checkin_timer = 1.0
		if _auto_checkin:
			for row in GuestManager.get_arrivals():
				if bool(row.get("at_gate", false)):
					GuestManager.request_check_in(int(row.get("id", -1)))
		if _auto_accept:
			for m in EmailManager.inbox.duplicate():
				if EmailManager._is_customer_mail(m) and not bool(m.get("_actioned", false)):
					var fits: bool = EmailManager.can_accept_customer_booking(m)
					print("SHOT DRIVER letter %s %s: party of %d, %s" % [_main._time_of_day_string(), m.get("archetype", ""), int(m.get("party_size", 1)), "taken" if fits else "no beds"])
					if fits:
						EmailManager.confirm_customer_booking(m)
					else:
						EmailManager.reject_customer_booking(m)
	if _main == null or not is_instance_valid(_main):
		_main = get_tree().current_scene
		if _main != null and _main.get("pause_on_focus_loss") != null:
			_main.set("pause_on_focus_loss", false)
		if _main == null or _main == self:
			return
		if "pause_on_focus_loss" in _main:
			_main.set("pause_on_focus_loss", false)
	if _wait_left > 0.0:
		_wait_left -= delta
		return
	if not _waiting_for.is_empty():
		if not _condition_met(_waiting_for):
			return
		_waiting_for = ""
	if not _until_expr.is_empty():
		var ex := Expression.new()
		if ex.parse(_until_expr) == OK and bool(ex.execute([], _main)) == false and Time.get_ticks_msec() < _until_deadline:
			return
		_until_expr = ""
	if _step_index >= _steps.size():
		if _follow_file != "" and _follow():
			return
		# `-- --lang-audit`: the texts asked for in Czech that had no translation (lang.gd).
		var lang = load("res://scripts/lang.gd")
		if lang.audit:
			lang.dump_missing(_out_dir.path_join("lang_missing.txt"))
			print("SHOT DRIVER: %d texts without Czech -> lang_missing.txt" % lang.missing.size())
		print("SHOT DRIVER: done")
		get_tree().quit(0)
		set_process(false)
		return
	var step: Array = _steps[_step_index]
	_step_index += 1
	_run_step(step)


func _condition_met(what: String) -> bool:
	match what:
		"menu":
			return bool(_main.get("_startup_bootstrap_complete")) and bool(_main.get("_menu_mode"))
		"gameplay":
			# (And the loading card gone: main draws the first views under it, _reveal_game.)
			return bool(_main.get("_gameplay_started")) and not bool(_main.get("_menu_mode")) and not bool(_main.get("_revealing"))
	return true


func _run_step(step: Array) -> void:
	if _full_hd_due and _main != null:
		_full_hd_due = false
		_go_full_hd()
	var kind := str(step[0])
	match kind:
		"wait":
			_wait_left = float(step[1])
		"wait_menu":
			_waiting_for = "menu"
		"eye_trace":
			_trace_left = float(step[1])
			_trace_t = 0.0
			_trace_room = str(step[2])
			_trace_tag = str(step[3]) if step.size() > 3 else ""
		"wait_gameplay":
			_waiting_for = "gameplay"
		"shot":
			_save_shot(str(step[1]))
		"call":
			var args: Array = step[2] if step.size() > 2 else []
			if _main.has_method(str(step[1])):
				_main.callv(str(step[1]), args)
			else:
				push_warning("SHOT DRIVER: Main has no method %s" % step[1])
		"call_on":
			var target = _main.get(str(step[1]))
			var args2: Array = step[3] if step.size() > 3 else []
			if target != null and target.has_method(str(step[2])):
				target.callv(str(step[2]), args2)
			else:
				push_warning("SHOT DRIVER: %s has no method %s" % [step[1], step[2]])
		"money":
			CoreRoot.apply_changes({"money": int(step[1])})
		"clear":
			EventBus.RequestDemolish.emit(Rect2i(int(step[1]), int(step[2]), int(step[3]), int(step[4])))
		"build":
			EventBus.RequestBuild.emit(str(step[1]), Vector2i(int(step[2]), int(step[3])), int(step[4]))
		"book":
			# Optional 6th field: minutes until the party reaches the barrier (default 0).
			EventBus.customer_booking_confirmed.emit({
				"guest_name": str(step[1]), "archetype": str(step[2]),
				"guests": int(step[3]), "nights": int(step[4]), "from": "%s <guest@mail>" % step[1],
				"arrival_minutes": int(step[5]) if step.size() > 5 else 0,
			})
		"until":
			# Hold the script until an Expression on Main is true (or [2] seconds pass).
			_until_expr = str(step[1])
			_until_deadline = Time.get_ticks_msec() + int(float(step[2] if step.size() > 2 else 20.0) * 1000.0)
		"gm":
			# Call a GuestManager method (Expression cannot reach autoloads): [method, args...]
			print("SHOT DRIVER gm %s -> %s" % [step[1], GuestManager.callv(str(step[1]), step.slice(2))])
		"auto_checkin":
			_auto_checkin = bool(step[1])
		"auto_accept":
			_auto_accept = bool(step[1])
		"checkin":
			for row in GuestManager.get_arrivals():
				print("SHOT DRIVER checkin %s -> %s" % [row.get("name", ""), GuestManager.request_check_in(int(row.get("id", -1)))])
		"prep_all":
			# Make every room up, as the player would in the interiors.
			for key in GuestManager.get_accommodation_states().keys():
				for t in GuestManager.get_room_state(str(key)).get("tasks", []):
					GuestManager.complete_room_task(str(key), str(t["id"]))
		"player":
			_main.set("debug_camera", null)
			var player = _main.get("_player")
			var gm = _main.get("grid_manager")
			if player != null and gm != null:
				player.global_position = gm.grid_to_world(Vector2i(int(step[1]), int(step[2]))) + Vector3(0, 0.2, 0)
				player.rotation.y = deg_to_rad(float(step[3]))
		"door_front":
			# ["door_front", building_type, dist_m (, door)]: the player `dist_m` in front of the
			# first such building's door (its `door`-th: the toilet block has two), looking at it
			# (then "eval" handle_structure_interact).
			var st: Node3D = _main.debug_structure_of_type(str(step[1]))
			var way: Dictionary = load("res://scripts/attractions/door_anim.gd").entry_points(st, int(step[3]) if step.size() > 3 else 0) if st != null else {}
			if not way.is_empty():
				var out_dir: Vector3 = (way["outside"] as Vector3) - (way["inside"] as Vector3)
				out_dir.y = 0.0
				_main.set("debug_camera", null)
				var pl: Node3D = _main._player
				pl.global_position = (way["outside"] as Vector3) + out_dir.normalized() * float(step[2])
				pl.look_at(Vector3(way["inside"].x, pl.global_position.y, way["inside"].z), Vector3.UP)
		"monitor":
			# ["monitor"]: objects, resources, video memory (MB), draw calls, the clock (a
			# long run's growth: Expression cannot reach Performance).
			print("SHOT DRIVER monitor: ", [Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
				snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _main._time_of_day_string()])
		"open_door":
			# ["open_door", building_type, seconds]: that building's door leaf stands open.
			var sd: Node3D = _main.debug_structure_of_type(str(step[1]))
			var da = load("res://scripts/attractions/door_anim.gd")
			if sd != null and da.find_door(sd) != null:
				da.open_now(da.find_door(sd), float(step[2]))
		"glass":
			# ["glass", "office_glass"|"back_glass", dist_m]: the player outside the
			# reception, `dist_m` off that pane, looking in (as tools/window_coop.gd does).
			var bi = _main._interior_manager._building_interior
			bi._sync_reception_glass()
			var g: MeshInstance3D = bi._glass_cache.get(str(step[1]))
			if g != null:
				var s := (g.mesh as BoxMesh).size
				var n := (g.global_basis * (Vector3.RIGHT if s.x < s.y and s.x < s.z else Vector3.BACK)).normalized()
				var shell := g.get_parent() as Node3D
				if (g.global_position + n - shell.global_position).length() < (g.global_position - n - shell.global_position).length():
					n = -n
				_main.set("debug_camera", null)
				var p: Node3D = _main._player
				p.global_position = g.global_position + n * float(step[2]) - Vector3(0, 1.6, 0)
				p.look_at(Vector3(g.global_position.x, p.global_position.y, g.global_position.z), Vector3.UP)
				var head := p.get_node_or_null("Head") as Node3D
				if head != null:
					head.rotation.x = 0.0
		"view":
			# ["view", x, y, w, h, dist_m, angle_deg]: a camera `dist_m` from the footprint's
			# centre on the side `angle_deg` (0 = its front, +Z), a little above eye height,
			# looking at it (for model shots; the player stays where it is).
			var gm_v = _main.get("grid_manager")
			var world_v: Node3D = _main.get("_world_3d")
			var center: Vector3 = gm_v.get_footprint_center(Vector2i(int(step[1]), int(step[2])), Vector2i(int(step[3]), int(step[4])))
			var a := deg_to_rad(float(step[6]))
			var cam_v := Camera3D.new()
			world_v.add_child(cam_v)
			cam_v.fov = 62.0
			# Optional 8th field: the height looked at (default 1 m; lamps' heads are at 3 m).
			var look_h := float(step[7]) if step.size() > 7 else 1.0
			cam_v.global_position = center + Vector3(sin(a), 0.0, cos(a)) * float(step[5]) + Vector3(0, 0.7 + look_h + float(step[5]) * 0.18, 0)
			cam_v.look_at(center + Vector3(0, look_h, 0), Vector3.UP)
			var old_v = _main.get("debug_camera")
			if old_v != null and is_instance_valid(old_v):
				old_v.queue_free()
			_main.set("debug_camera", cam_v)
		"view_ruined":
			# ["view_ruined", dist_m, angle_deg, look_h]: "view" at the camp's old cabin
			# (main.ruined_cabin_key(), picked when the game was made).
			var key_r := str(_main.ruined_cabin_key())
			if key_r != "":
				var pr := key_r.split(":")
				_run_step(["view", int(pr[0]), int(pr[1]), 2, 2, float(step[1]), float(step[2]), float(step[3])])
		"mail_show":
			# ["mail_show", field, value(, line)]: the open CampMail window shows that mail,
			# scrolled down to `line` of the body.
			var shown: Dictionary = EmailManager.find_mail(str(step[1]), step[2])
			var bi_m = _main.get("_interior_manager").get("_building_interior")
			var ui_m = bi_m.get("_crt_ui") if bi_m != null else null
			if ui_m != null and not shown.is_empty():
				for n in ui_m.find_children("*", "Control", true, false):
					if n.get_script() == load("res://scripts/os98/apps/mail_app.gd"):
						n.call("_show_message", shown)
						if step.size() > 3:
							(n.get("_body") as RichTextLabel).call_deferred("scroll_to_line", int(step[3]))
		"mail_link":
			# ["mail_link", meta]: as if the link in the open mail were clicked.
			var bi_l = _main.get("_interior_manager").get("_building_interior")
			var ui_l = bi_l.get("_crt_ui") if bi_l != null else null
			if ui_l != null:
				for n in ui_l.find_children("*", "Control", true, false):
					if n.get_script() == load("res://scripts/os98/apps/mail_app.gd"):
						n.call("_on_link", str(step[1]))
		"mail_push":
			# ["mail_push", subject, body(, rich)]: a mail from the district into the inbox.
			EmailManager.push_system_mail({"from": "District Office Hlubocany <kempy@okres-hlubocany.cz>", "subject": str(step[1]), "body": str(step[2]), "rich": step.size() > 3 and bool(step[3])})
		"mail_read":
			var mail: Dictionary = EmailManager.find_mail(str(step[1]), step[2])
			print("SHOT DRIVER mail_read: ", mail.get("subject", "(none)"))
			if not mail.is_empty():
				EmailManager.mark_read(mail)
		"mail_accept":
			var mail2: Dictionary = EmailManager.find_mail(str(step[1]), step[2])
			print("SHOT DRIVER mail_accept: ", mail2.get("subject", "(none)"), " -> ", EmailManager.confirm_customer_booking(mail2) if not mail2.is_empty() else false)
		"signal":
			EventBus.emit_signal(str(step[1]), step[2])
		"guest_card":
			var snap: Array = GuestManager.get_guest_life_snapshot()
			if not snap.is_empty():
				_main.get("_hud_manager").show_guest_card(snap[0])
		"press":
			Input.action_press(str(step[1]))
		"release":
			Input.action_release(str(step[1]))
		"condition":
			# ["condition", x, y, value] sets a building's condition (0..1)
			var st = CoreRoot.get_state()
			var at := Vector2i(int(step[1]), int(step[2]))
			for c in st.grid.cells.keys():
				var d: Dictionary = st.grid.cells[c]
				if d.get("root_coord", c) == at:
					d["maintenance"] = float(step[3])
					st.grid.cells[c] = d
		"break":
			var bc := Vector2i(int(step[1]), int(step[2]))
			var bstate = CoreRoot.get_state()
			bstate.failures["%d:%d" % [bc.x, bc.y]] = {"type": "x", "coord": bc, "since_day": 1, "repair_progress": 0.0}
			EventBus.building_failed.emit(bc, str(bstate.grid.cells[bc].get("type", "")))
		"key":
			var ev := InputEventKey.new()
			ev.physical_keycode = OS.find_keycode_from_string(str(step[1]))
			ev.keycode = ev.physical_keycode
			ev.pressed = true
			Input.parse_input_event(ev)
			var up := ev.duplicate()
			up.pressed = false
			Input.parse_input_event(up)
		"keyhold":
			var ev2 := InputEventKey.new()
			ev2.physical_keycode = OS.find_keycode_from_string(str(step[1]))
			ev2.keycode = ev2.physical_keycode
			ev2.pressed = bool(step[2])
			Input.parse_input_event(ev2)
		"crt_screen":
			# Save the CRT desktop's own viewport (what is drawn on the monitor).
			var crt = _main.get("_interior_manager").get("_building_interior").get("_crt_ui")
			if crt != null:
				var img: Image = crt.get_viewport().get_texture().get_image()
				img.save_png(_out_dir.path_join(str(step[1]) + ".png"))
				print("SHOT DRIVER: crt %s %s" % [step[1], img.get_size()])
		"topdown":
			# A camera high above a point (grid x, y, height, tilt deg) for layout shots.
			var gm2 = _main.get("grid_manager")
			var world3d: Node3D = _main.get("_world_3d")
			var cam3 := Camera3D.new()
			world3d.add_child(cam3)
			var at: Vector3 = gm2.grid_to_world(Vector2i(int(step[1]), int(step[2])))
			cam3.global_position = at + Vector3(0, float(step[3]), float(step[3]) * tan(deg_to_rad(90.0 - float(step[4]))))
			cam3.look_at(at, Vector3.FORWARD if float(step[4]) >= 89.0 else Vector3.UP)
			cam3.far = 600.0
			var env_src: Environment = cam3.get_world_3d().environment if cam3.get_world_3d() != null else null
			if env_src == null:
				var we = _main.find_child("WorldEnvironment", true, false)
				if we != null:
					env_src = we.environment
			if env_src != null:
				var env_clear: Environment = env_src.duplicate()
				env_clear.fog_enabled = false
				env_clear.volumetric_fog_enabled = false
				cam3.environment = env_clear
			var old_cam = _main.get("debug_camera")
			if old_cam != null and is_instance_valid(old_cam):
				old_cam.queue_free()
			_main.set("debug_camera", cam3)
		"open_room":
			# Walk into the structure at grid (x, y) through the real interaction path.
			var bm = _main.get("building_manager")
			var root3 = bm.get_node_or_null("Structures")
			for c in root3.get_children():
				if c.get_meta("grid_origin", Vector2i(-99, -99)) == Vector2i(int(step[1]), int(step[2])):
					var im = _main.get("_interior_manager")
					print("SHOT DRIVER open_room %s type=%s module=%s" % [c.name, c.get_meta("building_type", ""), im._module_for_building_type(str(c.get_meta("building_type", "")))])
					im.handle_structure_interact(c)
					break
		"aim_task":
			# Turn the interior's head toward a room task, then put the OS cursor on it
			# ([interior, id]), as a player would look at the thing before clicking it.
			var interior = _main.get("_interior_manager").get(str(step[1]))
			var tasks = _prep_of(interior).tasks
			var target: Dictionary = tasks._targets.get(str(step[2]), {})
			if not target.is_empty():
				var cam: Camera3D = tasks._camera
				var look = interior.get("_look")
				var base: Vector3 = interior.get("_cam_base_rot")
				var to: Vector3 = _aim_point(target) - cam.global_position
				var yaw := rad_to_deg(atan2(-to.x, -to.z) - base.y)
				var pitch := rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()) - base.x)
				look.yaw_deg = clampf(yaw, -look.yaw_limit_deg, look.yaw_limit_deg)
				look.pitch_deg = clampf(pitch, -look.pitch_down_deg, look.pitch_up_deg)
				Input.warp_mouse(Vector2(DisplayServer.window_get_size()) * 0.5)
				print("SHOT DRIVER aim look -> %.1f %.1f (base %s, to %s)" % [look.yaw_deg, look.pitch_deg, base, to])
				# Let the head turn settle, then aim (an internal follow-up step).
				_steps.insert(_step_index, ["_aim_cursor", step[1], step[2]])
				_wait_left = 0.6
		"clean_room":
			# Clean everything visible in the interior's current room, as a player would:
			# look at each thing, hold the button until it is done ([interior]).
			var interior3 = _main.get("_interior_manager").get(str(step[1]))
			var tasks3 = _prep_of(interior3).tasks
			var queue: Array = []
			# Ahead of where you stand, not of where the last aim left the head (in the cabin's
			# bathroom the room behind you is still drawn).
			var cam3: Camera3D = tasks3._camera
			var base3 = interior3.get("_cam_base_rot")
			var ahead: Vector3 = -(Basis.from_euler(base3) if base3 is Vector3 else cam3.global_basis).z
			for id in tasks3._targets.keys():
				var t3: Dictionary = tasks3._targets[id]
				if t3["done"] or not is_instance_valid(t3["body"]) or not t3["body"].is_visible_in_tree():
					continue
				if ((t3["body"] as Node3D).global_position - cam3.global_position).dot(ahead) <= 0.0:
					continue
				if bool(t3.get("scrub", false)):
					# A toilet: the click opens the scrub close-up; it is finished there.
					queue.append_array([["aim_task", step[1], id], ["wait", 0.3], ["lmb", true], ["wait", 0.1], ["lmb", false], ["wait", 0.4], ["scrub_done", step[1]], ["wait", 2.4]])
				else:
					queue.append_array([["aim_task", step[1], id], ["wait", 0.3], ["lmb", true], ["wait", float(t3["seconds"]) + 0.5], ["lmb", false], ["wait", 0.3]])
			print("SHOT DRIVER clean_room %s: %d steps" % [step[1], queue.size()])
			for i in queue.size():
				_steps.insert(_step_index + i, queue[i])
		"scrub_done":
			var interior4 = _main.get("_interior_manager").get(str(step[1]))
			var tasks4 = _prep_of(interior4).tasks
			if tasks4.is_scrubbing():
				tasks4._scrub.debug_finish()
		"_aim_cursor":
			var interior2 = _main.get("_interior_manager").get(str(step[1]))
			var tasks2 = _prep_of(interior2).tasks
			var target2: Dictionary = tasks2._targets.get(str(step[2]), {})
			if not target2.is_empty():
				var cam2: Camera3D = tasks2._camera
				var vp_size := Vector2(tasks2._viewport.size)
				var screen := get_viewport().get_visible_rect().size
				var sp: Vector2 = cam2.unproject_position(_aim_point(target2)) / vp_size * screen
				# warp_mouse takes window pixels; the canvas may be scaled to the window.
				Input.warp_mouse(sp * Vector2(DisplayServer.window_get_size()) / screen)
				print("SHOT DRIVER aim_task %s at %s look now %.1f %.1f rot %s" % [step[2], sp, interior2.get("_look").yaw_deg, interior2.get("_look").pitch_deg, cam2.rotation_degrees])
		"lmb":
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = bool(step[1])
			ev.position = get_viewport().get_mouse_position()
			ev.button_mask = MOUSE_BUTTON_MASK_LEFT if bool(step[1]) else 0
			Input.parse_input_event(ev)
		"mouse":
			# The pointer to a share of the window ([x, y], 0..1), the button left as it is
			# (eval cannot reach Input).
			Input.warp_mouse(Vector2(DisplayServer.window_get_size()) * Vector2(float(step[1]), float(step[2])))
		"gd":
			# ["gd", FILE]: a script from outside the project, its `run(main, driver)` called
			# (a try of a look: what an Expression cannot assign or load).
			var tried := GDScript.new()
			tried.source_code = FileAccess.get_file_as_string(str(step[1]))
			if tried.reload() == OK:
				print("SHOT DRIVER gd: %s" % [tried.new().run(_main, self)])
			else:
				push_error("SHOT DRIVER gd: %s does not parse" % step[1])
		"torch":
			# ["torch", on]: the torch's own switch (F), as the warden has it. Since 14. 11.
			# nothing turns it on by itself at night: a night's shots without it are black.
			var plt = _main.get("_player")
			if plt != null:
				plt.set("torch_carried", true)
				if float(plt.get("flashlight_battery")) < 0.5:
					plt.set("flashlight_battery", 1.0)
				if bool(plt.get("torch_switch")) != bool(step[1]):
					plt.call("toggle_flashlight")
		"look_at_enemy":
			# Turn the player toward the newest enemy's body.
			var brains: Array = _main.get("_enemy_brains")
			var pl = _main.get("_player")
			if not brains.is_empty() and pl != null:
				var body = brains.back().get("_body")
				if body != null and is_instance_valid(body):
					var to: Vector3 = body.global_position - pl.global_position
					pl.rotation.y = atan2(-to.x, -to.z)
		"enemy_ray":
			# What stands between the camera and the newest enemy's head (line-of-sight checks).
			var brains3: Array = _main.get("_enemy_brains")
			var pl3 = _main.get("_player")
			if not brains3.is_empty() and pl3 != null:
				var cam4: Camera3D = pl3.get_node_or_null("Head/Camera3D")
				var b3 = brains3.back().get("_body")
				if cam4 != null and b3 != null:
					var q := PhysicsRayQueryParameters3D.create(cam4.global_position, b3.global_position + Vector3(0, 1.45, 0))
					q.exclude = [pl3.get_rid()]
					var hit: Dictionary = cam4.get_world_3d().direct_space_state.intersect_ray(q)
					var col = hit.get("collider")
					print("SHOT DRIVER enemy_ray -> %s at %s (parent %s)" % [col, hit.get("position"), (col as Node).get_parent().name if col is Node else "-"])
		"enemy_dist":
			var brains2: Array = _main.get("_enemy_brains")
			var pl2 = _main.get("_player")
			if not brains2.is_empty() and pl2 != null:
				var b2 = brains2.back().get("_body")
				if b2 != null:
					print("SHOT DRIVER enemy %s at %.1f m visible=%s" % [brains2.back().get_enemy_id(), b2.global_position.distance_to(pl2.global_position), b2.visible])
		"timescale":
			Engine.time_scale = float(step[1])
		"hours":
			var ts = _main.get("time_system")
			if ts != null:
				ts.step_time_hours(float(step[1]))
				_main.call("_sync_runtime_state_from_systems", true)
		"eval":
			_eval(str(step[1]))
		"room_cam":
			# ["room_cam", room, [x, y, z], [tx, ty, tz]]: interior_manager's `room`'s eye put at a
			# point of its own space looking at another (and kept there by its look).
			var room = _main._interior_manager.get(str(step[1]))
			var cam: Camera3D = room.get("_interior_camera") if room != null else null
			if cam != null:
				var at := Vector3(step[2][0], step[2][1], step[2][2])
				var to := Vector3(step[3][0], step[3][1], step[3][2])
				var rot := Basis.looking_at(to - at, Vector3.UP).get_euler()
				cam.position = at
				cam.rotation = rot
				if "_idle_cam_base_rot" in room:
					room.set("_idle_cam_base_rot", rot)
		"dump_nodes":
			# ["dump_nodes", room, [name parts]]: interior_manager's `room`'s things whose names
			# have one of the parts, where they are in its room space ("DUMP name (x, y, z)").
			var droom = _main._interior_manager.get(str(step[1]))
			var rr: Node3D = droom.get("_room_root") if droom != null else null
			if rr != null:
				var seen := {}
				for n in rr.find_children("*", "Node3D", true, false):
					var nm := str(n.name)
					if seen.has(nm):
						continue
					for part in step[2]:
						if nm.find(str(part)) >= 0:
							seen[nm] = true
							print("DUMP %s %s" % [nm, str((rr.global_transform.affine_inverse() * (n as Node3D).global_position).snapped(Vector3(0.01, 0.01, 0.01)))])
							break
		"evals":
			# Several in the same frame (what a node's own frame would undo in between).
			for e in step[1]:
				_eval(str(e))
		"staff_hire":
			# A camp hand (the staffroom's), every job ticked, hired yesterday.
			var hand: Dictionary = load("res://core/systems/business_rules.gd").person(str(step[1]), "staff", 0)
			hand["jobs"] = load("res://core/systems/staff_rules.gd").default_jobs()
			print("SHOT DRIVER hired %s: %s" % [step[1], str(CoreRoot.actions.staff_hire(hand, CoreRoot.get_day() - 1))])


func _eval(text: String) -> void:
	var expr := Expression.new()
	if expr.parse(text) == OK:
		var result = expr.execute([], _main)
		if expr.has_execute_failed():
			push_warning("SHOT DRIVER: eval failed: %s" % text)
		else:
			print("SHOT DRIVER eval: %s -> %s" % [text, str(result)])
	else:
		push_warning("SHOT DRIVER: eval parse error: %s" % expr.get_error_text())


func _save_shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		# No framebuffer without a window (the co-op runners' --headless, for a PC short of memory).
		print("SHOT DRIVER: %s skipped (headless)" % shot_name)
		return
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	print("SHOT DRIVER: %s -> %s (%s)" % [shot_name, path, error_string(err)])


## Rooms keep their InteriorPrep in `_prep`; toilet / shower blocks in `_upkeep_prep`.
func _prep_of(interior):
	var p = interior.get("_prep")
	return p if p != null else interior.get("_upkeep_prep")


## Where a player points at a room task: its mess as drawn (the toilet's click box sits
## lower than the grime on its seat, and a ray at the box clipped the basin's), else its body.
func _aim_point(t: Dictionary) -> Vector3:
	for mm in t["meshes"]:
		if mm is MeshInstance3D and is_instance_valid(mm) and (mm as Node3D).is_visible_in_tree():
			return (mm as Node3D).global_position
	return (t["body"] as Node3D).global_position
