extends Node

## Headless check for the upkeep loop. Only the lamps wear (maintenance_rules.gd): they
## lose a little every day and go out when spent; nothing else decays or breaks.
##
##   godot --headless --path godot res://tools/upkeep_check.tscn
##
## Run as a SCENE (CoreRoot / EventBus autoloads). Places buildings straight into the
## grid and asserts:
## - nothing breaks at any condition, however long, except a spent lamp;
## - the daily wear touches only the lamps (on their own tile and on a path), and a
##   spent lamp goes out through EventBus.building_failed;
## - servicing a lamp on a path gives it a new bulb;
## - a broken toilet stops serving guests ("rained_out"/"broken" logic in needs);
## - service_building() restores 100%, clears the failure, charges the cost, and
##   refuses (changing nothing) without the cash;
## - the toilets and showers get dirty with use (soil_building), stink when dirty, guests
##   pick a cleaner block, cleaning puts them back to 100%;
## - outdoor attractions close in rain;
## - the camp's lamps catch one after another out from the reception at dusk, all at once
##   after a jump, and one a night's guest put out stays dark.

const RULES = preload("res://core/systems/maintenance_rules.gd")
const BUILDING_MANAGER = preload("res://scripts/building_manager.gd")
const NEEDS = preload("res://core/systems/guest_needs_system.gd")

var _failures: Array[String] = []
var _failed_events: Array = []


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var state = CoreRoot.get_state()
	state.grid.cells.clear()
	state.failures.clear()
	EventBus.building_failed.connect(func(coord: Vector2i, type: String) -> void:
		_failed_events.append([coord, type]))

	_place("toilet_block", Vector2i(2, 2))
	_place("shower_block", Vector2i(4, 2))
	_place("bonfire", Vector2i(6, 2))
	_place("lamp_post", Vector2i(8, 2))
	_place("path", Vector2i(9, 2))
	_place("sewer", Vector2i(10, 2))
	# A lamp on the path.
	var path_cell: Dictionary = state.grid.cells[Vector2i(9, 2)]
	path_cell["lamp"] = true
	state.grid.cells[Vector2i(9, 2)] = path_cell

	var fs = CoreRoot.failure_system
	fs.enabled = true

	# Nothing breaks by chance: 400 hours at 10% condition, no breakdowns at all.
	_set_condition(0.1)
	for h in 400:
		fs.roll_hour()
	_expect(state.failures.is_empty(), "no breakdowns at 10%% condition (got %s)" % ", ".join(state.failures.keys()))

	# The daily wear: only the lamps.
	_set_condition(1.0)
	var ms = CoreRoot.get("maintenance_system")
	if ms == null:
		ms = CoreRoot.get("_maintenance_system")
	_expect(ms != null, "the maintenance system is there")
	if ms != null:
		ms.process_daily_costs()
		_expect(is_equal_approx(float(state.grid.cells[Vector2i(2, 2)].get("maintenance", 1.0)), 1.0), "toilets do not wear")
		_expect(float(state.grid.cells[Vector2i(8, 2)].get("maintenance", 1.0)) < 1.0, "a lamp wears")
		_expect(float(state.grid.cells[Vector2i(9, 2)].get("lamp_maintenance", 1.0)) < 1.0, "a lamp on a path wears")
		_expect(is_equal_approx(float(state.grid.cells[Vector2i(9, 2)].get("maintenance", 1.0)), 1.0), "the path under it does not")

	# A spent lamp goes out (and says so); the others do not.
	var lamp_cell: Dictionary = state.grid.cells[Vector2i(8, 2)]
	lamp_cell["maintenance"] = 0.0
	state.grid.cells[Vector2i(8, 2)] = lamp_cell
	fs.roll_hour()
	_expect(state.failures.has("8:2") and state.failures.size() == 1, "the spent lamp goes out, nothing else")
	_expect(_failed_events.size() == 1, "its going out is announced")

	# A new bulb in the lamp on the path.
	var pc: Dictionary = state.grid.cells[Vector2i(9, 2)]
	pc["lamp_maintenance"] = 0.2
	state.grid.cells[Vector2i(9, 2)] = pc
	state.money = 50
	_expect(CoreRoot.actions.service_building(Vector2i(9, 2), 5), "the lamp on the path is serviced")
	_expect(is_equal_approx(float(state.grid.cells[Vector2i(9, 2)].get("lamp_maintenance", 0.0)), 1.0), "its bulb is new")

	# A broken toilet serves nobody.
	state.failures["2:2"] = {"type": "toilet_block", "coord": Vector2i(2, 2), "since_day": 1, "repair_progress": 0.0}
	var fac := _facility("toilet_block", {"failures": state.failures, "power_available": true, "weather": 0})
	_expect(not fac.is_empty() and not bool(fac["working"]), "broken toilet is not working")

	# Service without cash: refused, nothing changes.
	var def = CoreRoot.registry.get_def(&"toilet_block")
	var cost := RULES.repair_cost(def)
	state.money = cost - 1
	_expect(not CoreRoot.actions.service_building(Vector2i(2, 2), cost), "repair refused without cash")
	_expect(state.failures.has("2:2"), "refused repair leaves the failure")
	# With cash: fixed, full condition, charged.
	state.money = cost + 100
	_expect(CoreRoot.actions.service_building(Vector2i(2, 2), cost), "repair succeeds with cash")
	_expect(not state.failures.has("2:2"), "repair clears the failure")
	_expect(is_equal_approx(float(state.grid.cells[Vector2i(2, 2)].get("maintenance", 0.0)), 1.0), "repair restores 100%")
	_expect(state.money == 100, "repair charged $%d (money now %d)" % [cost, state.money])

	# The toilets and showers get dirty with use, stink when dirty, are clean once
	# serviced (from inside), and guests would rather walk to a cleaner one.
	state.failures.clear()
	var visits_to_filthy := int(ceil((1.0 - RULES.FILTHY) / float(RULES.SOILED_BY_USE["toilet_block"])))
	for i in visits_to_filthy:
		CoreRoot.actions.soil_building(Vector2i(2, 2), float(RULES.SOILED_BY_USE["toilet_block"]))
	var dirty := float(state.grid.cells[Vector2i(2, 2)].get("maintenance", 1.0))
	_expect(dirty <= RULES.FILTHY + 0.001, "%d visits make the toilets filthy (%.2f)" % [visits_to_filthy, dirty])
	_expect(RULES.stink(dirty) > 0.4 and is_equal_approx(RULES.stink(1.0), 0.0), "filthy toilets stink, clean ones do not")
	_expect(not RULES.soils("bonfire") and RULES.soils("shower_block"), "only the toilets and showers get dirty")
	var dirty_fac := _facility("toilet_block", {"failures": state.failures, "power_available": true, "weather": 0})
	_expect(absf(float(dirty_fac.get("condition", 1.0)) - dirty) < 0.001, "the facility list carries how clean it is")
	_place("toilet_block", Vector2i(3, 3))
	var both := NEEDS.collect_facilities(state.grid, CoreRoot.registry, {"failures": state.failures, "power_available": true, "weather": 0})
	var pick: Dictionary = NEEDS._best_facility_for("bladder", both, Vector2i(2, 3), {}, {})
	_expect(pick.get("coord", Vector2i.ZERO) == Vector2i(3, 3), "a guest goes to the clean toilet next door (went to %s)" % str(pick.get("coord", "")))
	state.money = 500
	_expect(CoreRoot.actions.service_building(Vector2i(2, 2), RULES.service_cost(def, dirty)), "the dirty toilets are cleaned")
	_expect(is_equal_approx(float(state.grid.cells[Vector2i(2, 2)].get("maintenance", 0.0)), 1.0), "cleaned toilets are clean again")

	# Rain closes the bonfire, not the toilet.
	state.failures.clear()
	var rainy := {"failures": state.failures, "power_available": true, "weather": 4}
	var bonfire := _facility("bonfire", rainy)
	_expect(not bonfire.is_empty() and str(bonfire["reason"]) == "rained_out", "bonfire is rained out in rain")
	var toilet := _facility("toilet_block", rainy)
	_expect(not toilet.is_empty() and bool(toilet["working"]), "toilet works in rain")
	var dry := _facility("bonfire", {"failures": state.failures, "power_available": true, "weather": 0})
	_expect(not dry.is_empty() and bool(dry["working"]), "bonfire works in clear weather")

	await _check_lamps()

	fs.enabled = false
	print("")
	if _failures.is_empty():
		print("UPKEEP CHECK: PASS")
		get_tree().quit(0)
	else:
		print("UPKEEP CHECK: %d FAILURE(S)" % _failures.size())
		for f in _failures:
			print("  - " + f)
		get_tree().quit(1)


func _check_lamps() -> void:
	var bm: Node3D = BUILDING_MANAGER.new()
	add_child(bm)
	bm.call("_ensure_structures_root")
	var root: Node3D = bm.get("_structures_root")
	var office := Node3D.new()
	root.add_child(office)
	office.position = Vector3(20, 0, 0)
	bm.call("_tag_structure", office, Vector2i(10, 0), Vector2i(2, 2), "main_building", true)
	# Put up in no order: 30, 5, 15, 10 and 22 m from the reception.
	for d in [30, 5, 15, 10, 22]:
		var lamp := Node3D.new()
		root.add_child(lamp)
		lamp.position = Vector3(20, 0, d)
		bm.call("_tag_structure", lamp, Vector2i(10, d), Vector2i(1, 1), "lamp_post", false)
		var spot := SpotLight3D.new()
		lamp.add_child(spot)
		bm.call("_register_lamp_runtime", lamp, spot, null, null, null)
	var lit := func() -> int: return (bm.call("lit_lamp_positions") as Array).size()
	bm.call("set_lamps_active", true)
	_expect(lit.call() == 5, "after a jump into the night every lamp is lit (%d of 5)" % lit.call())
	bm.call("set_lamps_active", false)
	_expect(lit.call() == 0, "by day none is")

	bm.call("set_lamps_active", true)
	bm.call("darken_lamp_near", Vector3(20, 0, 15), 1.0, 3600.0)
	bm.call("set_lamps_active", false)
	var caught: Array = []
	bm.connect("lamp_struck", func(at: Vector3) -> void: caught.append(int(roundf(at.z))))
	bm.call("set_lamps_active", true, true)
	_expect(lit.call() == 0, "at dusk they start dark (%d lit)" % lit.call())
	# The clock says the same again on its next minute: no short cut.
	bm.call("set_lamps_active", true)
	_expect(lit.call() == 0, "and wait their turn (%d lit)" % lit.call())
	var most_at_once := 0
	var before := 0
	var until := Time.get_ticks_msec() + 4000
	while caught.size() < 4 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		most_at_once = maxi(most_at_once, caught.size() - before)
		before = caught.size()
	_expect(caught == [5, 10, 22, 30], "they catch out from the reception, the dark one left out (%s)" % str(caught))
	_expect(most_at_once == 1, "one at a time (%d)" % most_at_once)
	_expect(lit.call() == 4, "four of five are lit in the end (%d)" % lit.call())
	bm.queue_free()


func _place(type: String, origin: Vector2i) -> void:
	CoreRoot.get_state().grid.occupy_cell(origin, type, "%s_%d_%d" % [type, origin.x, origin.y], origin)


func _set_condition(value: float) -> void:
	var state = CoreRoot.get_state()
	state.failures.clear()
	_failed_events.clear()
	for c in state.grid.cells.keys():
		var d: Dictionary = state.grid.cells[c]
		d["maintenance"] = value
		state.grid.cells[c] = d


func _facility(type: String, flags: Dictionary) -> Dictionary:
	for f in NEEDS.collect_facilities(CoreRoot.get_state().grid, CoreRoot.registry, flags):
		if str(f["type"]) == type:
			return f
	return {}


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
