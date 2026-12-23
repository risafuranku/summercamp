extends RefCounted

## The corn stand's two stations on its counter (DESIGN.md §7b "The corn stand";
## scripts/corn/*_station.gd on scripts/business/station3d.gd). The stand is
## building_models._corn_stand: a counter 2.6 m wide and 1.3 deep, its top 1.13 m up, its
## front (+z) to the camp. Behind it, from the left: the husking (the crate of cobs in
## their husks, the place to husk one, the bowl the husked ones go in, the bucket for the
## husks) and the counter (the pot of boiling water, the board, the butter and its brush,
## the salt, the napkins, the cash box). The camera stands behind them and looks out
## over the counter into the camp: the counter at the bottom of the picture, the camp
## and whoever comes up to the stand above it (the playtest's split, 18. 10.).
## Everything here is in the stand's own space (its model's root).

## The counter's top, and how thick its boards are (the model booth_top).
const TOP := 1.13
const BOARDS := 0.07
## id -> {at (the surface's centre), size, yaw (the vendor faces it), flat, how far back
## and up the camera stands and how far over the top it looks} (the eyes go up to the guests
## and stay there with W: station3d's look). The drinks are on a little table of their own at
## the stand's end, on the counter's side (built by `dress`).
const SURFACES := {
	# (Lower from 25. 10.: "set the camera a little lower", the eye at a man's height.
	# Over the work from 2. 11. (S25: "the husking is tiny, right at the bottom and not
	# turned to the camera... mostly you look at the corn and see a little of the guests
	# at the top, mouse up to look at them, down and back"): it looked out over the
	# counter, the work's front half under the frame's bar; now the eye stands back over
	# the cook's edge and looks down at it, the whole surface from under the guests' chins
	# to just over the bar, the cob in the middle. A little further up from 22. 12.: the empty
	# front of the counter under the bar, the guests' faces clear of the slips.)
	"counter": {"at": Vector3(-0.65, TOP, -0.28), "size": Vector2(1.3, 0.73125), "yaw": 180.0, "flat": true, "cam_back": 0.64, "cam_up": 0.6, "cam_aim": 0.2},
	"husk": {"at": Vector3(0.65, TOP, -0.28), "size": Vector2(1.3, 0.73125), "yaw": 180.0, "flat": true, "cam_back": 0.64, "cam_up": 0.6, "cam_aim": 0.2},
	"drinks": {"at": Vector3(-1.78, 0.92, -0.42), "size": Vector2(0.8, 0.45), "yaw": 180.0, "flat": true, "cam_back": 0.46, "cam_up": 0.42, "cam_aim": 0.16},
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
## The pot and the crate, where the stations have them (counter_station.POT, husk_station.CRATE).
const POT_AT := Vector3(-0.193, TOP, -0.264)
const CRATE_AT := Vector3(1.112, TOP, -0.214)
## Where the one at the stand stands, behind the counter (on the ground), facing out.
const VENDOR := Vector3(0, 0, -1.15)
## The two posts behind the counter: everybody sees them but the eye at the stations, a hand
## from them, for which they came up over the corners of the counter a metre wide and crossed
## the picture on every move along it (the user 7. 11.: "a big clipping of the stand's counter").
const BACK_LAYER := 1 << 14
## What the stand has on its counter before its stations are made (the Builder's picture, a
## stand just built), put away by them.
const WARES := "Wares"


## The pot over its ring and a crate, on the counter of `root` (the stand's model).
static func show_wares(root: Node3D) -> void:
	var kit = load("res://scripts/interior_kit.gd")
	var w := Node3D.new()
	w.name = WARES
	root.add_child(w)
	kit.prop(w, "stand_pot", POT_AT, 180.0)
	kit.prop(w, "stand_crate", CRATE_AT, 180.0)
	for i in 6:
		var c: Node3D = kit.prop(w, "cob_husk", Vector3.ZERO, 0.0, 1.0, false)
		c.basis = Basis(Vector3.UP, 0.1 * float(i % 3 - 1)) * Basis(Vector3.BACK, PI * 0.5)
		c.position = CRATE_AT + Vector3(0.11, 0.15, (float(i) - 2.5) * 0.068)


## The stand made ready for its stations (corn_stand_life.make_stations): their own things take
## the wares' place, the drinks get their table; under `root` (the stand's model).
static func dress(root: Node3D) -> void:
	var w := root.get_node_or_null(WARES) as Node3D
	if w != null:
		w.visible = false
	if root.get_node_or_null("DrinksTable") == null:
		var at: Vector3 = SURFACES["drinks"]["at"]
		var t: Node3D = load("res://scripts/interior_kit.gd").prop(root, "booth_table", Vector3(at.x, 0.0, at.z))
		t.name = "DrinksTable"
