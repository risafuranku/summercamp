extends CanvasLayer

## Developer mode's labels (docs/devmode.md „Lupa a štítky“): a few words over every party of
## guests (name, mood, what they are doing and why) and every building (its type and what is
## wrong with it: dirty, a failure, a room not made up), within LABEL_REACH of the view. Drawn
## flat over the picture in the UI's own pixel letters at a whole scale (3D text of a pixel font
## came out smeared at the sizes a distance makes), each put where its thing is seen every frame;
## the words are read twice a second. Your own view (the World tab's Labels).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const SPONSOR = preload("res://core/systems/sponsor_rules.gd")
const LABEL_REACH := 45.0
## Built things that say nothing while nothing is wrong with them (a path a tile: only noise).
const QUIET := ["path", "fence", "hedge", "lamp_post", "flower_bed"]

var main: Node
var _on := false
## key -> {"at": Vector3, "label": Label}
var _labels: Dictionary = {}
var _t := 0.0
var _scale := 2


func _ready() -> void:
	layer = 105


func is_on() -> bool:
	return _on


func set_on(on: bool) -> void:
	_on = on
	_t = 0.0
	if not on:
		for k in _labels:
			(_labels[k]["label"] as Node).queue_free()
		_labels.clear()


func _process(delta: float) -> void:
	if not _on:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_read()
	_place()


func _camera() -> Camera3D:
	var dc = main.get("debug_camera")
	if dc != null and is_instance_valid(dc):
		return dc
	return main.call("_get_player_camera") if main.has_method("_get_player_camera") else null


## Each label where its thing is seen (hidden behind the view or too far).
func _place() -> void:
	var cam := _camera()
	if cam == null:
		return
	var own := cam.get_viewport().get_visible_rect().size
	var screen := get_viewport().get_visible_rect().size
	for k in _labels:
		var e: Dictionary = _labels[k]
		var l: Label = e["label"]
		var at: Vector3 = e["at"]
		var far := cam.global_position.distance_to(at) > LABEL_REACH
		l.visible = not far and not cam.is_position_behind(at)
		if l.visible:
			var p := cam.unproject_position(at) * screen / own
			l.position = (p - Vector2(l.size.x * 0.5, l.size.y)).floor()


## The words and the places, from the camp's books and the figures.
func _read() -> void:
	var vp := get_viewport().get_visible_rect().size
	_scale = RETRO_UI.ui_scale(vp.y, vp.x)
	var seen := {}
	var st = INSTANCE.core(self).get_state()
	var agents = main.get("_guest_agents")
	var parties: Dictionary = agents.get("_parties") if agents != null and agents.get("_parties") is Dictionary else {}
	var guests := {}
	for g in st.guests:
		if g is Dictionary:
			guests[int(g.get("id", -1))] = g
	for id in parties:
		var members: Array = (parties[id] as Dictionary).get("members", [])
		if members.is_empty() or not (members[0] is Node3D) or not guests.has(int(id)) or not (members[0] as Node3D).is_visible_in_tree():
			continue
		var g: Dictionary = guests[int(id)]
		var act: Dictionary = g.get("activity", {})
		var words := "%s  %d\n%s %s" % [str(g.get("name", "")), int(round(float(g.get("mood", 0.0)))), str(act.get("kind", g.get("status", ""))), str(act.get("need", ""))]
		_put("p%d" % int(id), (members[0] as Node3D).global_position + Vector3(0, 2.1, 0), words.strip_edges(), _tone(float(g.get("mood", 60.0))))
		seen["p%d" % int(id)] = true
	var bm = main.get("building_manager")
	var built = bm.get("_structures_root") if bm != null else null
	if built != null:
		for s in built.get_children():
			if not (s is Node3D) or not s.has_meta("grid_origin") or not (s.get_meta("grid_origin") is Vector2i):
				continue
			var o: Vector2i = s.get_meta("grid_origin")
			var key := "%d:%d" % [o.x, o.y]
			var cell: Dictionary = st.grid.cells.get(o, {})
			var wrong: Array = []
			if float(cell.get("maintenance", 1.0)) < 0.5:
				wrong.append("dirty %d%%" % int(round(float(cell.get("maintenance", 1.0)) * 100.0)))
			if st.failures is Dictionary and st.failures.has(key) and not (st.failures[key] as Dictionary).is_empty():
				wrong.append("failure")
			var acc: Dictionary = st.accommodation_states.get(key, {})
			if not acc.is_empty() and str(acc.get("status", "")) != "ready":
				wrong.append(str(acc.get("status", "")))
			var btype := str(s.get_meta("building_type", ""))
			if wrong.is_empty() and QUIET.has(btype):
				continue
			# A billboard: its sponsor and this week's views (not a fault: not red).
			var about := ""
			if btype == SPONSOR.TYPE:
				var books := SPONSOR.books(st.offers if st.offers is Dictionary else {})
				about = " %s %d" % [SPONSOR.of_board(books, key), int((books["views"] as Dictionary).get(key, 0))]
			var words2 := btype + about + ("\n" + ", ".join(wrong) if not wrong.is_empty() else "")
			_put("b" + key, (s as Node3D).global_position + Vector3(0, 3.4, 0), words2, RETRO_UI.C_RED_LIGHT if not wrong.is_empty() else RETRO_UI.C_BONE_DIM)
			seen["b" + key] = true
	for k in _labels.keys():
		if not seen.has(k):
			(_labels[k]["label"] as Node).queue_free()
			_labels.erase(k)


func _put(key: String, at: Vector3, words: String, col: Color) -> void:
	if not _labels.has(key):
		var l := RETRO_UI.label("", RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, col, _scale)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_labels[key] = {"label": l, "at": at}
	var e: Dictionary = _labels[key]
	e["at"] = at
	var lbl: Label = e["label"]
	if lbl.text != words:
		lbl.text = words
		lbl.reset_size()
	lbl.add_theme_color_override("font_color", col)


func _tone(v: float) -> Color:
	if v < 30.0:
		return RETRO_UI.C_RED_LIGHT
	if v < 60.0:
		return RETRO_UI.C_AMBER
	return RETRO_UI.C_BONE
