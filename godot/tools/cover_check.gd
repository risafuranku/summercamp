extends Node

## Exercise the same visual occupancy changes as construction, demolition and
## loading. A change in one patch must leave its neighbours in the renderer.
const COVER = preload("res://scripts/ambient/ground_cover.gd")
const GRID = preload("res://scripts/grid_manager.gd")

var failed := false


func _ready() -> void:
	var grid := GRID.new()
	add_child(grid)
	grid.initialize_grid(Vector2i(16, 8), 4.0)
	grid.reset_tiles()
	var cover := COVER.new()
	add_child(cover)
	cover.build(grid, 98)
	var before := _counts(cover)
	var neighbour := cover.get_node_or_null("Cover_1_0_spr_tuft_grass_a")
	_expect(neighbour != null and not before.is_empty(), "both patches populated")
	var t0 := Time.get_ticks_usec()
	for i in 12:
		grid.set_tile_occupied(Vector2i(2, 1), i % 2 == 0)
		cover._rebuild()
		if i == 0:
			_expect(_counts(cover) != before, "no grass under a building")
	print("COVER one edit %.2f ms" % ((Time.get_ticks_usec() - t0) / 12000.0))
	_expect(_counts(cover) == before, "the seeded plants return")
	_expect(cover.get_node_or_null("Cover_1_0_spr_tuft_grass_a") == neighbour, "the unaffected patch stayed put")
	for y in 8:
		for x in 8:
			grid.set_tile_type(Vector2i(x, y), GridModel.TILE_LAKE)
	cover._process(2.1)
	_expect(cover.get_node_or_null("Cover_0_0_spr_tuft_grass_a") == null, "an empty patch after a silent terrain change")
	grid.reset_tiles()
	cover._process(2.1)
	_expect(_counts(cover) == before, "a dry patch comes back")
	print("COVER CHECK: ", "FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)


func _counts(cover: Node) -> Dictionary:
	var counts := {}
	for child: MultiMeshInstance3D in cover.get_children():
		counts[child.name] = child.multimesh.instance_count
	return counts


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		print("COVER FAIL ", message)
