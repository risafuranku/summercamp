extends RefCounted

## The corn stand's two stations on its counter (DESIGN.md §7b "The corn stand";
## scripts/corn/*_station.gd on scripts/business/station3d.gd). The stand is
## building_models._corn_stand: a counter 2.6 m wide and 1.3 deep, its top 1.11 m up, its
## front (+z) to the camp. Behind it, from the left: the husking (the crate of cobs in
## their husks, the place to husk one, the bowl the husked ones go in, the bucket for the
## husks) and the counter (the pot of boiling water, the board, the butter and its brush,
## the salt, the napkins, the cash box). The camera stands behind them and looks out
## over the counter into the camp: the counter at the bottom of the picture, the camp
## and whoever comes up to the stand above it (the playtest's split, 18. 10.).
## Everything here is in the stand's own space (its model's root).

## id -> {at (the surface's centre), size, yaw (the vendor faces it), flat, how far back
## and up the camera stands and how far over the top it looks, tex: its Build picture}
## (the eyes go up to the guests and stay there with W: station3d's look). The drinks are on a little table of their own at the stand's end, on the
## counter's side (built by `dress`).
const SURFACES := {
	# (Lower from 25. 10.: "set the camera a little lower", the eye at a man's height.
	# Over the work from 2. 11. (S25: "the husking is tiny, right at the bottom and not
	# turned to the camera... mostly you look at the corn and see a little of the guests
	# at the top, mouse up to look at them, down and back"): it looked out over the
	# counter, the work's front half under the frame's bar; now the eye stands back over
	# the cook's edge and looks down at it, the whole surface from under the guests' chins
	# to just over the bar, the cob in the middle. A little further up from 22. 12.: the empty
	# front of the counter under the bar, the guests' faces clear of the slips.)
	"counter": {"at": Vector3(-0.65, 1.13, -0.28), "size": Vector2(1.3, 0.73125), "yaw": 180.0, "flat": true, "cam_back": 0.64, "cam_up": 0.6, "cam_aim": 0.2, "tex": "res://assets/textury/corn/st_counter_bare.png"},
	"husk": {"at": Vector3(0.65, 1.13, -0.28), "size": Vector2(1.3, 0.73125), "yaw": 180.0, "flat": true, "cam_back": 0.64, "cam_up": 0.6, "cam_aim": 0.2, "tex": "res://assets/textury/corn/st_husk.png"},
	"drinks": {"at": Vector3(-1.78, 0.922, -0.42), "size": Vector2(0.8, 0.45), "yaw": 180.0, "flat": true, "cam_back": 0.46, "cam_up": 0.42, "cam_aim": 0.16, "tex": "res://assets/textury/corn/st_drinks.png"},
}
## id -> {label (said), tab_label (the frame's bar), script}; in the bar's order.
## The stations go in the order of the work, as the frame's tabs and keys 1-9 number them
## (the user, 21. 10.: "1 husk, 2 serve and butter, 3 drinks: it should make sense
## everywhere"): what prepares first, then what makes and serves, then the side jobs.
const STATIONS := {
	"husk": {"label": "the husking", "tab_label": "HUSK", "icon": "res://assets/textury/ui/mark_pot.png", "script": "res://scripts/corn/husk_station.gd"},
	"counter": {"label": "the counter", "tab_label": "COUNTER", "icon": "res://assets/textury/ui/mark_corn.png", "script": "res://scripts/corn/counter_station.gd"},
	"drinks": {"label": "the drinks", "tab_label": "DRINKS", "icon": "res://assets/textury/ui/mark_tea.png", "script": "res://scripts/corn/drinks_station.gd"},
}
## The drinks' table: its top's size and height (the surface lies on it).
const DRINKS_TABLE := Vector3(0.86, 0.9, 0.52)
## Where the one at the stand stands, behind the counter (on the ground), facing out.
const VENDOR := Vector3(0, 0, -1.15)
## The two posts behind the counter: everybody sees them but the eye at the stations, a hand
## from them, for which they came up over the corners of the counter a metre wide and crossed
## the picture on every move along it (the user 7. 11.: "a big clipping of the stand's counter").
const BACK_LAYER := 1 << 14
## The model's own pot, its gas ring and the crate on the counter: the stations draw
## theirs (the painted pot, the crate in the husking's picture).
const MODEL_PARTS := ["Pot", "Ring", "CornCrate"]


## The stations' Build pictures laid on the counter (quads Surface_<id>, at the room's
## pixel) and the model's own pot and crate put away; under `root` (the stand's model).
static func dress(root: Node3D) -> void:
	for n in MODEL_PARTS:
		for c in root.get_children():
			if str(c.name).begins_with(n):
				(c as Node3D).visible = false
	_drinks_table(root)
	for id in SURFACES:
		if root.get_node_or_null("Surface_" + str(id)) != null:
			continue
		var d: Dictionary = SURFACES[id]
		var mi := MeshInstance3D.new()
		mi.name = "Surface_" + str(id)
		var q := QuadMesh.new()
		q.size = d["size"]
		q.orientation = PlaneMesh.FACE_Y
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.roughness = 1.0
		var pic: Texture2D = load("res://scripts/business/station3d.gd").room_tex(str(d["tex"]), (d["size"] as Vector2).x)
		if pic == null:
			continue
		m.albedo_texture = pic
		mi.material_override = m
		mi.position = d["at"]
		mi.rotation_degrees.y = float(d["yaw"])
		root.add_child(mi)


## The little plank table at the counter's end the drinks stand on: a top on four legs.
static func _drinks_table(root: Node3D) -> void:
	if root.get_node_or_null("DrinksTable") != null:
		return
	var kit = load("res://scripts/interior_kit.gd")
	var t := Node3D.new()
	t.name = "DrinksTable"
	var at: Vector3 = SURFACES["drinks"]["at"]
	t.position = Vector3(at.x, 0.0, at.z)
	root.add_child(t)
	var wood: Material = kit.surface("planks_grey", 1.2)
	var top_h := DRINKS_TABLE.y
	kit.slab(t, Vector3(DRINKS_TABLE.x, 0.04, DRINKS_TABLE.z), Vector3(0, top_h - 0.02, 0), wood, "Top")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kit.slab(t, Vector3(0.05, top_h - 0.04, 0.05), Vector3(sx * (DRINKS_TABLE.x * 0.5 - 0.06), (top_h - 0.04) * 0.5, sz * (DRINKS_TABLE.z * 0.5 - 0.06)), wood, "Leg")

