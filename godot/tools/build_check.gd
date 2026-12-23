extends Node

## Headless check for building: what is ordered stands at once and is paid for (Richard 23. 12.:
## „odstraň delay stavění věcí, dřív to bylo instant, zachováme to tak“), taken down it gives its
## refund, and a camp saved while buildings still took the workers hours (25. 11. to 23. 12. 2026)
## loads with what was going up standing (camp_snapshot._stood_up).
##
##   godot --headless --path godot res://tools/build_check.tscn

const SNAPSHOT := preload("res://scripts/save/camp_snapshot.gd")
const BALANCE := preload("res://core/balance/balance_config.gd")

var _failures: Array[String] = []


func _ready() -> void:
	var state = CoreRoot.get_state()
	state.grid.init_dimensions(30, 30, 4.0)
	state.grid.cells.clear()
	state.money = 100000
	state.day = 1
	CoreRoot.builder_authority._connect_event_bus()
	var at := Vector2i(3, 3)
	for id in ["cabin_1", "toilet_block", "shower_block", "staffroom", "warehouse", "corn_stand", "pub", "restaurant"]:
		var def = load("res://data/buildings/%s.tres" % id)
		var before := int(state.money)
		EventBus.RequestBuild.emit(id, at, 0)
		_expect(str(state.grid.get_cell_data(at).get("type", "")) == id, "%s stands the moment it is ordered" % id)
		_expect(before - int(state.money) == int(def.cost), "%s is paid for (%d)" % [id, before - int(state.money)])
		before = int(state.money)
		CoreRoot.actions.remove_building(at)
		_expect(int(state.money) - before == int(int(def.cost) * BALANCE.REFUND_RATIO) and state.grid.is_cell_free(at), "%s taken down gives its refund (%d)" % [id, int(state.money) - before])

	# A save of those days: a cabin and the pub going up, a tent standing, a site nobody wrote down.
	var saved := [
		{"building_id": "tent_1", "origin": {"x": 1, "y": 1}, "rotation": 1, "condition": 0.6},
		{"building_id": "site", "origin": {"x": 5, "y": 6}, "rotation": 0, "footprint": {"x": 2, "y": 2}},
		{"building_id": "site", "origin": {"x": 9, "y": 6}, "rotation": 3, "footprint": {"x": 2, "y": 3}},
		{"building_id": "site", "origin": {"x": 15, "y": 6}, "rotation": 0},
	]
	var sites := {"5:6": {"type": "cabin_1", "rot": 2, "fp": [2, 2], "total": 2.0, "left": 1.5}, "9:6": {"type": "pub", "rot": 3, "fp": [2, 3], "total": 3.0, "left": 0.2}}
	var got: Array = SNAPSHOT._stood_up(saved, {"sites": sites})
	_expect(got.map(func(e): return [e["building_id"], int(e["rotation"]), float(e["condition"])]) == [["tent_1", 1, 0.6], ["cabin_1", 2, 1.0], ["pub", 3, 1.0]],
		"an old save's sites stand as what they were to be (%s)" % [got])
	_expect(SNAPSHOT._stood_up(saved.slice(0, 1), null).size() == 1, "a save with none is as it was")

	print("BUILD CHECK: %s" % ("PASS" if _failures.is_empty() else "FAIL"))
	for f in _failures:
		print("  - " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
