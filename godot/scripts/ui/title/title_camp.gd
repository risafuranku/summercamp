extends RefCounted

## The title screen's camp (playtest 14. 11.: "always a showcase camp behind the window"):
## the same world every time (SEED), the reception and what can be seen of the camp out of
## its front window in the last of the light: the lamps along the way lit, two tents and a
## cabin, the bonfire burning. Never the player's camp; the game starts its own world.
## Places are worked out along the window's own line of sight (ReceptionLayout room space:
## out of the front wall, -Z, `d` metres from the glass and `x` across), so they stand in
## view whatever the world makes of the land round the reception.

const RL = preload("res://scripts/reception/reception_layout.gd")
const SEED := 19981031
## [building, metres out of the window, metres across (room x), turned (quarters)]: the tents
## with their fronts to the window, or they are only boxes in the dusk.
const PLAN := [
	["bonfire", 14.0, -1.2, 0],
	["picnic_table", 14.5, 3.5, 0],
	["lamp_post", 12.0, -3.5, 0],
	["tent_1", 17.0, -3.6, 1],
	["tent_1", 19.0, 1.8, 1],
	["lamp_post", 24.0, -4.4, 0],
	["cabin_1", 30.0, -1.2, 0],
]


## Builds it in main's fresh world (called after the world is generated, before the title
## stage opens).
static func build(main: Node) -> void:
	var world: Node3D = main.get("_world_3d")
	var grid = main.get("grid_manager")
	var office := world.find_child("MainBuilding", true, false) as Node3D if world != null else null
	if office == null or grid == null:
		return
	CoreRoot.actions.add_money(20000)
	var room_xf: Transform3D = office.global_transform * RL.room_to_local()
	# Clear the view once, before placing anything. A 3x3 clearance per item
	# used to demolish the fire, the lamp and a just-built tent still waiting
	# for its deferred setup. The Builder accepts level one tents here.
	var plan: Dictionary[Vector2i, Array] = {}
	var clearing := Rect2i()
	for item in PLAN:
		var p: Vector3 = room_xf * Vector3(float(item[2]), 0.0, RL.OFFICE_WINDOW_CENTER.z - float(item[1]))
		var tile: Vector2i = grid.world_to_grid(p)
		var cell := Rect2i(tile, Vector2i.ONE)
		clearing = cell if plan.is_empty() else clearing.merge(cell)
		plan[tile] = item
	var bounds := Rect2i(Vector2i.ZERO, Vector2i(grid.grid_width, grid.grid_height))
	EventBus.RequestDemolish.emit(clearing.grow(1).intersection(bounds))
	for tile in plan:
		EventBus.RequestBuild.emit(str(plan[tile][0]), tile, int(plan[tile][3]))


## The bonfire going (the guests have just put a piece on), once the camp stands.
static func light(main: Node) -> void:
	var tree := main.get_tree() if main != null else null
	if tree == null:
		return
	for f in tree.get_nodes_in_group("campfire"):
		if f.has_method("import_state"):
			# (After its own setup, deferred when it was built: its sparks are made there.)
			f.call_deferred("import_state", {"fuel": 1.1, "embers": 0.3, "logs": 6})
