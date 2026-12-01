extends Node

const INSTANCE = preload("res://scripts/instance/instance.gd")
const BALANCE_CONFIG = preload("res://core/balance/balance_config.gd")
const CONSTRUCTION = preload("res://core/systems/construction_rules.gd")
const PLOT = preload("res://core/systems/plot_rules.gd")

## The bulldozer is paid by the tile it clears (a tree, corn, a building's footprint),
## not by the empty grass the box happens to cover.
const DEMOLISH_FEE_PER_TILE: int = 4
## Only a sanity bound on one request: the whole site fits under it.
const DEMOLISH_MAX_SIZE: int = 64
## Jednota (vecerka) is back (DESIGN §5i, the user 20. 10.): the camp's own, very dear,
## opened on Goggle at 4.0 (the lock is Builder 98's, scripts/reviews/goggle.gd). The
## Mega gnome is Builder 98's registered copies' (scripts/builder/shareware.gd).
const ALLOWED_BUILD_TYPES: Dictionary = {
	"tent_1": true,
	"warehouse": true,
	"cabin_1": true,
	"caravan_1": true,
	"bonfire": true,
	"sports_field": true,
	"lake_slide": true,
	"toilet_block": true,
	"shower_block": true,
	"pub": true,
	"restaurant": true,
	"sewer": true,
	"lamp_post": true,
	"path": true,
	"bench": true,
	"picnic_table": true,
	"flower_bed": true,
	"tree_spruce": true,
	"tree_birch": true,
	"gnome": true,
	"flagpole": true,
	# The PA pole (24. 11., docs/audio.md): the reception's radio over the camp.
	"pa_pole": true,
	# A sponsor's billboard (1. 12., core/systems/sponsor_rules.gd).
	"billboard": true,
	"playground": true,
	"ping_pong": true,
	"hammock": true,
	"corn_stand": true,
	"vecerka": true,
	"mega_gnome": true,
	"bowling": true,
	# The staffroom (core/systems/staff_rules.gd): one for the camp.
	"staffroom": true,
}
## Only one of these in the camp.
const ONE_ONLY := ["staffroom"]

var _state
var _actions
var _registry
var _economy_manager: Node = null


func setup(state, actions, registry) -> void:
	_state = state
	_actions = actions
	_registry = registry
	_connect_event_bus()


func _ready() -> void:
	_connect_event_bus()


func _connect_event_bus() -> void:
	if not INSTANCE.bus(self).has_signal("RequestBuild"):
		return
	var build_cb := Callable(self, "_on_request_build")
	if not EventBus.RequestBuild.is_connected(build_cb):
		EventBus.RequestBuild.connect(build_cb)
	var order_cb := Callable(self, "_on_request_order")
	if INSTANCE.bus(self).has_signal("RequestOrder") and not EventBus.RequestOrder.is_connected(order_cb):
		EventBus.RequestOrder.connect(order_cb)
	var plot_cb := Callable(self, "_on_request_plot")
	if INSTANCE.bus(self).has_signal("RequestPlot") and not EventBus.RequestPlot.is_connected(plot_cb):
		EventBus.RequestPlot.connect(plot_cb)
	var demolish_cb := Callable(self, "_on_request_demolish")
	if INSTANCE.bus(self).has_signal("RequestDemolish") and not EventBus.RequestDemolish.is_connected(demolish_cb):
		EventBus.RequestDemolish.connect(demolish_cb)
	var rotate_cb := Callable(self, "_on_request_rotate")
	if INSTANCE.bus(self).has_signal("RequestRotate") and not EventBus.RequestRotate.is_connected(rotate_cb):
		EventBus.RequestRotate.connect(rotate_cb)


func _on_request_build(building_type: String, pos: Vector2i, rot: int) -> void:
	_build(building_type, pos, rot, false)


## Ordered in Builder 98: what takes the workers hours goes up as a site first
## (construction_rules.gd: chatka a podniky 2 až 4 herní hodiny, stan a lavička hned).
func _on_request_order(building_type: String, pos: Vector2i, rot: int) -> void:
	_build(building_type, pos, rot, true)


## The land tool (a sandbox's plot, plot_rules.gd): the strip along `side` bought.
func _on_request_plot(side: String) -> void:
	if _state == null or _actions == null or _state.grid == null:
		EventBus.PlotRejected.emit(side, "authority_not_ready")
		return
	var rect: Array = _actions.plot_rect()
	if rect.is_empty() or PLOT.strip(rect, _state.grid.get_grid_size(), side).size == Vector2i.ZERO:
		EventBus.PlotRejected.emit(side, "no_land")
		return
	var cost := PLOT.price(int(_state.plot.get("bought", 0)))
	if INSTANCE.core(self).get_money() < cost or not _actions.buy_plot_strip(side):
		EventBus.PlotRejected.emit(side, "insufficient_funds")
		return
	EventBus.PlotBought.emit(side, cost)


func _build(building_type: String, pos: Vector2i, rot: int, ordered: bool) -> void:
	var normalized_type = building_type.strip_edges()
	var normalized_rot = wrapi(rot, 0, 4)
	if _state == null or _actions == null or _state.grid == null:
		EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "authority_not_ready")
		return
	if not ALLOWED_BUILD_TYPES.has(normalized_type):
		EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "not_buildable")
		return

	# A lamp on a path: it stands at the path's edge and the tile stays walkable.
	if normalized_type == "lamp_post" and str((_state.grid.cells.get(pos, {}) as Dictionary).get("type", "")) == "path":
		var cell: Dictionary = _state.grid.cells[pos]
		if bool(cell.get("lamp", false)) or cell.has("bench"):
			EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "blocked_or_out_of_bounds")
			return
		var lamp_cost = _get_build_cost(normalized_type)
		if INSTANCE.core(self).get_money() < lamp_cost or not _actions.spend_money(lamp_cost):
			EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "insufficient_funds")
			return
		_actions.note_camp("invest", int(lamp_cost))
		cell["lamp"] = true
		_state.grid.cells[pos] = cell
		INSTANCE.bus(self).building_placed.emit("lamp_post", pos, Vector2i.ONE, normalized_rot)
		EventBus.BuildConfirmed.emit(normalized_type, pos, normalized_rot)
		return

	# A bench on a path the same way (playtest 1. 11.): at the edge its turn picks (the
	# camp's LampSpot.bench_edge), the tile still a path; "bench" keeps the turn.
	if normalized_type == "bench" and str((_state.grid.cells.get(pos, {}) as Dictionary).get("type", "")) == "path":
		var pcell: Dictionary = _state.grid.cells[pos]
		if bool(pcell.get("lamp", false)) or pcell.has("bench"):
			EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "blocked_or_out_of_bounds")
			return
		var bench_cost = _get_build_cost(normalized_type)
		if INSTANCE.core(self).get_money() < bench_cost or not _actions.spend_money(bench_cost):
			EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "insufficient_funds")
			return
		_actions.note_camp("invest", int(bench_cost))
		pcell["bench"] = normalized_rot
		_state.grid.cells[pos] = pcell
		INSTANCE.bus(self).building_placed.emit("bench", pos, Vector2i.ONE, normalized_rot)
		EventBus.BuildConfirmed.emit(normalized_type, pos, normalized_rot)
		return

	if ONE_ONLY.has(normalized_type):
		for c in _state.grid.cells:
			if str((_state.grid.cells[c] as Dictionary).get("type", "")) == normalized_type:
				EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "only_one")
				return
	var footprint := GridModel.turned(_resolve_footprint(normalized_type), normalized_rot)
	# Off the camp's own land (a sandbox's plot): not yours to build on.
	if not PLOT.fits(_actions.plot_rect(), _state.grid.get_grid_size(), pos, footprint):
		EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "outside_plot")
		return
	if not _state.grid.can_place_footprint(pos, footprint):
		EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "blocked_or_out_of_bounds")
		return

	var cost = _get_build_cost(normalized_type)
	if INSTANCE.core(self).get_money() < cost:
		EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "insufficient_funds")
		return

	var hours := CONSTRUCTION.hours(normalized_type) if ordered else 0.0
	var success = _actions.place_site(normalized_type, pos, footprint, normalized_rot, hours) if hours > 0.0 else _actions.place_building(normalized_type, pos, footprint, normalized_rot)
	if success:
		EventBus.BuildConfirmed.emit(normalized_type, pos, normalized_rot)
	else:
		EventBus.BuildRejected.emit(normalized_type, pos, normalized_rot, "placement_denied")


func _on_request_demolish(area: Rect2i) -> void:
	if _state == null or _actions == null or _state.grid == null:
		EventBus.DemolishRejected.emit(area, "authority_not_ready")
		return

	var rect = _normalize_rect(area)
	if rect.size.x <= 0 or rect.size.y <= 0:
		EventBus.DemolishRejected.emit(rect, "invalid_area")
		return
	if rect.size.x > DEMOLISH_MAX_SIZE or rect.size.y > DEMOLISH_MAX_SIZE:
		EventBus.DemolishRejected.emit(rect, "area_too_large")
		return

	var bounds = _state.grid.get_grid_size()
	if rect.position.x < 0 or rect.position.y < 0:
		EventBus.DemolishRejected.emit(rect, "out_of_bounds")
		return
	if rect.position.x + rect.size.x > bounds.x or rect.position.y + rect.size.y > bounds.y:
		EventBus.DemolishRejected.emit(rect, "out_of_bounds")
		return

	var summary = _collect_demolish_targets(rect)
	var removable_count = int(summary.get("removable_count", 0))
	var blocked_count = int(summary.get("blocked_count", 0))
	if removable_count <= 0:
		var reason = "protected_structure" if blocked_count > 0 else "empty_selection"
		EventBus.DemolishRejected.emit(rect, reason)
		return

	var fee = int(summary.get("fee", 0))
	if INSTANCE.core(self).get_money() < fee:
		EventBus.DemolishRejected.emit(rect, "insufficient_funds")
		return

	var removed_count = 0
	var refund_total = 0
	var building_targets: Array = summary.get("building_targets", [])
	for target in building_targets:
		var origin: Vector2i = target.get("origin", Vector2i.ZERO)
		var building_type: String = str(target.get("type", ""))
		if _actions.remove_building(origin):
			removed_count += 1
			refund_total += _get_build_refund(building_type)

	var tree_targets: Array = summary.get("tree_targets", [])
	for coord in tree_targets:
		if _actions.remove_building(coord):
			removed_count += 1

	if removed_count <= 0:
		EventBus.DemolishRejected.emit(rect, "demolish_failed")
		return

	if fee > 0 and not _actions.spend_money(fee):
		EventBus.DemolishRejected.emit(rect, "fee_payment_failed")
		return
	_actions.note_camp("invest", fee)

	EventBus.DemolishConfirmed.emit(rect, removed_count, fee, refund_total)


func _on_request_rotate(dir: int) -> void:
	# Rotation is local UI state for now; keep this signal consumed and validated.
	if dir != -1 and dir != 1:
		return


func _collect_demolish_targets(rect: Rect2i) -> Dictionary:
	var building_targets: Array = []
	var tree_targets: Array[Vector2i] = []
	var blocked_count = 0

	var seen_roots: Dictionary = {}
	var seen_instances: Dictionary = {}
	var seen_trees: Dictionary = {}
	var seen_blocked: Dictionary = {}

	for y in range(rect.position.y, rect.position.y + rect.size.y):
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			var coord = Vector2i(x, y)
			# Off the camp's own land (a sandbox's plot): its trees and all are not yours.
			if not PLOT.contains(_actions.plot_rect(), _state.grid.get_grid_size(), coord):
				continue

			if _state.grid.cells.has(coord):
				var data: Dictionary = _state.grid.cells[coord]
				var instance_id = str(data.get("id", ""))
				var origin: Vector2i = data.get("root_coord", coord)
				var building_type = str(data.get("type", ""))
				var target_key = "%s@%d:%d" % [instance_id, origin.x, origin.y]
				if not seen_instances.has(target_key):
					seen_instances[target_key] = true
					if _is_permanent_type(building_type) or _is_permanent_cell(coord):
						if not seen_blocked.has(target_key):
							seen_blocked[target_key] = true
							blocked_count += 1
					else:
						building_targets.append({
							"origin": origin,
							"type": building_type,
						})

			var occupant_root = _resolve_occupant_root(_state.grid.get_occupant(coord))
			if occupant_root == null:
				continue
			var root_id = int(occupant_root.get_instance_id())
			if seen_roots.has(root_id):
				continue
			seen_roots[root_id] = true

			var root_type = str(occupant_root.get_meta("building_type", ""))
			if _is_permanent_type(root_type) or bool(occupant_root.get_meta("permanent", false)):
				var blocked_key = "root_%d" % root_id
				if not seen_blocked.has(blocked_key):
					seen_blocked[blocked_key] = true
					blocked_count += 1
				continue

			if occupant_root.is_in_group("trees"):
				if not seen_trees.has(root_id):
					seen_trees[root_id] = true
					tree_targets.append(coord)

	var tiles := tree_targets.size()
	var refund := 0
	for t in building_targets:
		var fp := _resolve_footprint(str(t["type"]))
		tiles += maxi(1, fp.x * fp.y)
		refund += _get_build_refund(str(t["type"]))
	return {
		"building_targets": building_targets,
		"tree_targets": tree_targets,
		"removable_count": building_targets.size() + tree_targets.size(),
		"blocked_count": blocked_count,
		"tiles": tiles,
		"fee": tiles * DEMOLISH_FEE_PER_TILE,
		"refund": refund,
	}


## What bulldozing `area` would do, for the Builder's tag: {count, blocked, tiles, fee,
## refund}, the same numbers the request will use.
func summarize_demolish(area: Rect2i) -> Dictionary:
	if _state == null or _state.grid == null:
		return {}
	var rect := _normalize_rect(area)
	var bounds: Vector2i = _state.grid.get_grid_size()
	rect = rect.intersection(Rect2i(Vector2i.ZERO, bounds))
	if rect.size.x <= 0 or rect.size.y <= 0:
		return {"count": 0, "blocked": 0, "tiles": 0, "fee": 0, "refund": 0}
	var s := _collect_demolish_targets(rect)
	return {"count": int(s["removable_count"]), "blocked": int(s["blocked_count"]), "tiles": int(s["tiles"]), "fee": int(s["fee"]), "refund": int(s["refund"])}


func _resolve_occupant_root(occupant: Variant) -> Node:
	if occupant == null:
		return null
	var node = occupant as Node
	if node == null:
		return null
	if node.has_meta("grid_origin"):
		return node
	var current = node.get_parent()
	while current != null:
		if current.has_meta("grid_origin"):
			return current
		current = current.get_parent()
	return node


func _is_permanent_type(building_type: String) -> bool:
	return building_type == "main_building" or building_type == "power_generator"


## A single structure marked permanent (the starter path from the gate to the reception,
## world_generator.gd place_starter_path).
func _is_permanent_cell(coord: Vector2i) -> bool:
	var root = _resolve_occupant_root(_state.grid.get_occupant(coord))
	return root != null and bool(root.get_meta("permanent", false))


func _resolve_footprint(building_type: String) -> Vector2i:
	if _registry != null and _registry.has_method("get_def"):
		var def = _registry.get_def(building_type)
		if def != null:
			return def.footprint
	return Vector2i.ONE


func _get_build_cost(building_type: String) -> int:
	if _registry != null and _registry.has_method("get_def"):
		var def = _registry.get_def(building_type)
		if def != null:
			return int(def.cost)
	var econ = _resolve_economy_manager()
	if econ != null and econ.has_method("get_cost"):
		return int(econ.get_cost(building_type))
	return 0


func _get_build_refund(building_type: String) -> int:
	var cost = _get_build_cost(building_type)
	if cost <= 0:
		return 0
	return int(round(float(cost) * BALANCE_CONFIG.REFUND_RATIO))


func _resolve_economy_manager() -> Node:
	if _economy_manager != null and is_instance_valid(_economy_manager):
		return _economy_manager
	var scene_tree = get_tree()
	if scene_tree == null or scene_tree.root == null:
		return null
	_economy_manager = scene_tree.root.find_child("EconomyManager", true, false)
	return _economy_manager


func _normalize_rect(area: Rect2i) -> Rect2i:
	if area.size.x <= 0 or area.size.y <= 0:
		return Rect2i(area.position, Vector2i.ZERO)
	var x0 = min(area.position.x, area.position.x + area.size.x - 1)
	var y0 = min(area.position.y, area.position.y + area.size.y - 1)
	var x1 = max(area.position.x, area.position.x + area.size.x - 1)
	var y1 = max(area.position.y, area.position.y + area.size.y - 1)
	return Rect2i(Vector2i(x0, y0), Vector2i(x1 - x0 + 1, y1 - y0 + 1))
