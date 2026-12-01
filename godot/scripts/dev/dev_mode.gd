extends Node

## Developer mode (docs/devmode.md, Richard 1. 12. 2026): a camp to try the game's mechanics in.
## Started from the title's DEVELOPER MODE line, or ticked on the co-op camp's application for
## every warden: the camp has the rule "dev" (and RULES: nothing comes by itself, money without
## end, nobody hurts you), saved with it. main makes this node once; it does nothing in a camp
## without the rule but open the panel on L in a debug build (the old debug menu's place).
##   F1 (L outdoors)  the panel (dev_panel.gd): guests, events, the night, the world, the clock,
##                    the switches
##   F2               Builder 98 in 3D over the whole screen (dev_builder.gd), from anywhere
##   F3               the magnifier (dev_lens.gd): the view's middle picks a party, an enemy, a
##                    building, a panel on the right shows its insides; the World tab's Labels
##                    put words over every party and building (dev_labels.gd)
##   F4               freelook (dev_freelook.gd): a camera through the walls; T puts you there
##   F12              a record (dev_record.gd): the screen drawn on, a note, the game's state, kept
##                    in zaznamy/ (a co-op client's on the host's machine)
## What the panel does to the camp runs where the camp is simulated (dev_actions.gd): a co-op
## client's is asked of the host (request "dev"). What only touches your own view runs here
## (LOCAL). While the panel is open your legs and your look are its (main's control lock asks
## `holds_player`) and the mouse is free.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const ACTIONS = preload("res://scripts/dev/dev_actions.gd")
const PANEL = preload("res://scripts/dev/dev_panel.gd")
const BUILDER = preload("res://scripts/dev/dev_builder.gd")
const FREELOOK = preload("res://scripts/dev/dev_freelook.gd")
const RECORD = preload("res://scripts/dev/dev_record.gd")
const LENS = preload("res://scripts/dev/dev_lens.gd")
const LABELS = preload("res://scripts/dev/dev_labels.gd")
const RECORDS = preload("res://scripts/dev/dev_records.gd")
## A developer camp's rules ("Nic samo, přepínače"): no booking writes, no night, weather or
## event comes, nothing wears out by itself; money without end, nobody hurts you; the whole land.
const RULES := {"dev": true, "bookings": false, "threats": false, "weather": false, "events": false, "wear": false,
	"dev_money": true, "dev_unhurt": true, "dev_unlock": true, "plot": 2, "goals": []}
## The till kept at this with the money switch on.
const MONEY := 1000000
## What runs on this machine only.
const LOCAL := ["gate", "hurt", "perf", "night_log", "director", "labels", "item", "builder", "lens", "freelook", "record"]

var main: Node
var panel
var builder
var freelook
var record
var lens
var labels
## The frame time in the panel's status line.
var perf_on := false
var _money_t := 0.0


func _ready() -> void:
	panel = PANEL.new()
	panel.dev = self
	add_child(panel)
	builder = BUILDER.new()
	builder.main = main
	add_child(builder)
	freelook = FREELOOK.new()
	freelook.main = main
	add_child(freelook)
	record = RECORD.new()
	record.dev = self
	add_child(record)
	lens = LENS.new()
	lens.dev = self
	add_child(lens)
	labels = LABELS.new()
	labels.main = main
	add_child(labels)


## This camp is a developer camp.
func is_dev() -> bool:
	return main != null and is_instance_valid(main) and bool((main.get("_camp_rules") as Dictionary).get("dev", false))


func playing() -> bool:
	return main != null and is_instance_valid(main) and main.get("_gameplay_started") == true \
		and main.get("_menu_mode") != true and main.get("_game_over_active") != true and not get_tree().paused


## Your legs and look are the developer's tools' now.
func holds_player() -> bool:
	return (panel != null and panel.is_open()) or (builder != null and builder.is_open()) or (freelook != null and freelook.is_open())


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if panel != null and panel.is_open() and (key.physical_keycode == KEY_F1 or key.physical_keycode == KEY_L or key.physical_keycode == KEY_ESCAPE):
		panel.set_open(false)
		get_viewport().set_input_as_handled()
		return
	if builder != null and builder.is_open() and (key.physical_keycode == KEY_F2 or key.physical_keycode == KEY_ESCAPE):
		builder.set_open(false)
		get_viewport().set_input_as_handled()
		return
	if freelook != null and freelook.is_open() and (key.physical_keycode == KEY_F4 or key.physical_keycode == KEY_ESCAPE):
		freelook.set_open(false)
		get_viewport().set_input_as_handled()
		return
	if not playing():
		return
	var dev := is_dev()
	if lens != null and lens.is_on() and key.physical_keycode == KEY_ESCAPE:
		lens.set_on(false)
		get_viewport().set_input_as_handled()
		return
	if key.physical_keycode == KEY_F3 and dev:
		lens.set_on(not lens.is_on())
		get_viewport().set_input_as_handled()
		return
	if key.physical_keycode == KEY_F12 and dev and not record.is_open():
		record.open()
		get_viewport().set_input_as_handled()
		return
	if key.physical_keycode == KEY_F4 and dev and not freelook.is_open() and not builder.is_open():
		panel.set_open(false)
		freelook.set_open(true)
		get_viewport().set_input_as_handled()
		return
	if key.physical_keycode == KEY_F2 and dev:
		builder.set_open(true)
		get_viewport().set_input_as_handled()
		return
	var in_room: bool = main.has_method("_is_any_interior_open") and bool(main.call("_is_any_interior_open"))
	if (key.physical_keycode == KEY_F1 and dev) or (key.physical_keycode == KEY_L and (dev or OS.is_debug_build()) and not in_room):
		panel.set_open(true)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not playing():
		if panel != null and panel.is_open():
			panel.set_open(false)
		if builder != null and builder.is_open():
			builder.set_open(false)
		if freelook != null and freelook.is_open():
			freelook.set_open(false)
	_money_t -= delta
	if _money_t > 0.0:
		return
	_money_t = 0.5
	if not playing():
		return
	var rules: Dictionary = main.get("_camp_rules")
	# Builder 98 all open while the switch is on: on every warden's machine, each has its own
	# Atlas (a client's rules come in the host's pulse), and shut again in a camp that is not
	# a developer's.
	var g = main.get("_goggle")
	if g != null:
		g.set("all_open", is_dev() and bool(rules.get("dev_unlock", false)))
	if not is_dev() or not INSTANCE.coop(self).sim_here():
		return
	var core = INSTANCE.core(self)
	if bool(rules.get("dev_money", false)) and core != null and int(core.get_money()) < MONEY:
		core.apply_changes({"money": MONEY})


## The panel's action `action`: here (LOCAL, or this machine simulates the camp) or asked of
## the host.
func act(action: String, args: Array = []) -> void:
	if LOCAL.has(action):
		_local(action, args)
		return
	if INSTANCE.coop(self).is_client():
		INSTANCE.coop(self).send_request("dev", [action, args])
		return
	ACTIONS.run(main, action, args)


## The host: another warden's record (coop_camp's request "dev_record"), kept here.
func keep_remote(warden: String, note: String, state: Dictionary, drawn: PackedByteArray, clean: PackedByteArray) -> void:
	if not is_dev():
		return
	RECORDS.write(warden, note, state, drawn, clean, "jpg")
	var hud = main.get("_hud_manager")
	if hud != null:
		hud.push_status(tr("Record kept."), 1)


## The host: another warden's panel asked for `action` (coop_camp's request "dev"); a developer
## camp's only.
func run_remote(action: String, args: Array) -> void:
	if is_dev() and not LOCAL.has(action):
		ACTIONS.run(main, action, args)


func _local(action: String, args: Array = []) -> void:
	match action:
		"item":
			# Into your own bag (each warden's own: scripts/ui/inventory.gd).
			var bag = get_tree().get_first_node_in_group("inventory")
			if bag != null and args.size() > 0:
				bag.add_item(str(args[0]))
		"builder":
			panel.set_open(false)
			builder.set_open(true)
		"lens":
			panel.set_open(false)
			lens.set_on(true)
		"freelook":
			panel.set_open(false)
			freelook.set_open(true)
		"record":
			panel.set_open(false)
			_record_after_panel()
		"gate":
			_to_gate()
		"hurt":
			main.call("_debug_damage_player")
		"perf":
			perf_on = not perf_on
		"night_log":
			main.call("_toggle_liminal_debug_window")
		"director":
			var fx = main.get("_director_fx")
			if fx != null and fx.has_method("toggle_debug"):
				fx.toggle_debug()
		"labels":
			labels.set_on(not labels.is_on())


## A record from the panel: once the panel is off the screen (the picture is the last frame drawn).
func _record_after_panel() -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	record.open()


## On the road outside the barrier, facing the camp: where the bus leaves its passengers
## (playtest 1. 11.: "a teleport to the camp, in front of the gate").
func _to_gate() -> void:
	var gate = get_tree().get_first_node_in_group("camp_gate")
	var player := main.get("_player") as Node3D
	if gate == null or player == null:
		return
	var spot: Vector3 = gate.to_global(Vector3(float(gate.get("gap_center_x")) - 1.2, 0.0, float(gate.get("fence_z")) - 3.5))
	player.global_position = spot + Vector3(0, 0.3, 0)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	player.rotation.y = PI
	main.set("debug_camera", null)
	panel.set_open(false)
