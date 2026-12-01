extends CanvasLayer

## Developer mode's magnifier (docs/devmode.md „Lupa a štítky“): F3 puts a magnifier's mark in
## the middle of the view (yours, or freelook's); the left button there picks what it is on (a
## party of guests, a night enemy, a building), and a panel on the right shows what the game
## thinks of it, kept up as it changes. Its sections fold and unfold on the keys 1-5 (the mouse
## is the eye's in first person). F3 or Esc puts it away. Picking: the guests and the enemies are
## sprites with no body, so the nearest one within a small angle of the view's middle, closer
## than the building the view's ray hits; a building by that ray (climbing to the node with its
## "grid_origin"). Read only, your own machine's (a client's books are the host's camp).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const LANG = preload("res://scripts/lang.gd")
const SPONSOR = preload("res://core/systems/sponsor_rules.gd")
## The cone the guests and the enemies are picked in (radians), and how far.
const CONE := 0.07
const REACH := 60.0
const NEED_ORDER := ["energy", "hunger", "bladder", "hygiene", "fun", "safety"]

var dev
var _on := false
var _pick := {}
var _open := {"needs": true, "now": true, "day": false, "stay": false, "state": true, "room": true, "place": true}
var _scale := 2
var _mark: Control
var _panel: PanelContainer
var _box: VBoxContainer
var _seen := ""
var _tick := 0.0


func _ready() -> void:
	layer = 119
	_mark = Control.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mark.draw.connect(_draw_mark)
	_mark.visible = false
	add_child(_mark)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_box)


func is_on() -> bool:
	return _on


func set_on(on: bool) -> void:
	_on = on
	_mark.visible = on
	if not on:
		_pick = {}
		_panel.visible = false
	_mark.queue_redraw()


func _input(event: InputEvent) -> void:
	if not _on:
		return
	var b := event as InputEventMouseButton
	if b != null and b.pressed and b.button_index == MOUSE_BUTTON_LEFT:
		pick_now()
		get_viewport().set_input_as_handled()
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and not _pick.is_empty() and k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_5:
		var ids := _section_ids()
		var i := int(k.physical_keycode - KEY_1)
		if i < ids.size():
			_open[ids[i]] = not bool(_open.get(ids[i], true))
			_seen = ""
			_refresh()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _on or _pick.is_empty():
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_refresh()


func _draw_mark() -> void:
	var c := _mark.size * 0.5
	var px := float(maxi(2, _scale))
	var col := RETRO_UI.C_AMBER
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner: Vector2 = c + s * px * 7.0
		_mark.draw_rect(Rect2(corner - Vector2(px * 0.5, px * 0.5) + Vector2(minf(0.0, s.x) * px * 3.0, 0), Vector2(px * 4.0, px)), col)
		_mark.draw_rect(Rect2(corner - Vector2(px * 0.5, px * 0.5) + Vector2(0, minf(0.0, s.y) * px * 3.0), Vector2(px, px * 4.0)), col)


# ── picking ──────────────────────────────────────────────────────────────────

func _camera() -> Camera3D:
	var main = dev.main
	var dc = main.get("debug_camera")
	if dc != null and is_instance_valid(dc):
		return dc
	return main.call("_get_player_camera") if main.has_method("_get_player_camera") else null


## Picks what the view's middle is on and shows it (the left button; tools). What was picked.
func pick_now() -> Dictionary:
	_pick = pick()
	_seen = ""
	_refresh()
	return _pick


## What the view's middle is on: {kind: "party"|"enemy"|"building", ...}; {} nothing.
func pick() -> Dictionary:
	var cam := _camera()
	if cam == null:
		return {}
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var space := cam.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * REACH))
	var wall := from.distance_to(hit["position"]) if not hit.is_empty() else REACH
	var best := {}
	var best_d := wall
	var agents = dev.main.get("_guest_agents")
	var parties: Dictionary = agents.get("_parties") if agents != null and agents.get("_parties") is Dictionary else {}
	for id in parties:
		var p: Dictionary = parties[id]
		var members: Array = p.get("members", [])
		var node: Node3D = members[0] if not members.is_empty() and members[0] is Node3D else p.get("root")
		if node == null or not is_instance_valid(node) or not node.is_visible_in_tree():
			continue
		var d := _in_cone(from, dir, node.global_position + Vector3(0, 1.0, 0))
		if d >= 0.0 and d < best_d:
			best_d = d
			best = {"kind": "party", "id": int(id)}
	for b in dev.main.get("_enemy_brains") if dev.main.get("_enemy_brains") is Array else []:
		var root = b.get("_root") if b != null and is_instance_valid(b) else null
		if root == null or not is_instance_valid(root):
			continue
		var d2 := _in_cone(from, dir, (root as Node3D).global_position + Vector3(0, 1.0, 0))
		if d2 >= 0.0 and d2 < best_d:
			best_d = d2
			best = {"kind": "enemy", "brain": b}
	if best.is_empty() and not hit.is_empty():
		var n: Node = hit["collider"]
		while n != null and not n.has_meta("grid_origin"):
			n = n.get_parent()
		if n != null:
			var o = n.get_meta("grid_origin")
			best = {"kind": "building", "type": str(n.get_meta("building_type", "")), "origin": o if o is Vector2i else Vector2i.ZERO}
	return best


## How far `at` is along the view, when it is within the cone (-1 when not).
func _in_cone(from: Vector3, dir: Vector3, at: Vector3) -> float:
	var to := at - from
	var d := to.length()
	if d < 0.3 or d > REACH or to.normalized().dot(dir) < cos(CONE + 0.6 / maxf(1.0, d)):
		return -1.0
	return d


# ── the panel ────────────────────────────────────────────────────────────────

func _section_ids() -> Array:
	match str(_pick.get("kind", "")):
		"party":
			return ["needs", "now", "day", "stay"]
		"building":
			return ["state", "room", "place"]
	return []


## [title, [[words, colour]...]] each section, by what was picked; [] when it is gone.
func _sections() -> Array:
	var core = INSTANCE.core(self)
	var st = core.get_state()
	match str(_pick.get("kind", "")):
		"party":
			var g := {}
			for x in st.guests:
				if x is Dictionary and int(x.get("id", -1)) == int(_pick["id"]):
					g = x
			if g.is_empty():
				return []
			var head := "%s  %s x%d  %s" % [str(g.get("name", "")), str(g.get("archetype", "")).to_upper(), int(g.get("party_size", 1)), str(g.get("status", "")).to_upper()]
			var needs: Dictionary = g.get("needs", {})
			var nl: Array = [["Mood %d" % int(round(float(g.get("mood", 0.0)))), _tone(float(g.get("mood", 0.0)))]]
			for k in NEED_ORDER:
				if needs.has(k):
					nl.append(["%s %d" % [tr(k.capitalize()), int(round(float(needs[k])))], _tone(float(needs[k]))])
			var act: Dictionary = g.get("activity", {})
			var now: Array = []
			if not act.is_empty():
				now.append(["%s -> %s %s" % [str(act.get("label", act.get("kind", ""))), str(act.get("target_type", "")), str(act.get("to", ""))], RETRO_UI.C_BONE])
				now.append(["Why: %s" % (str(act.get("need", "")) if str(act.get("need", "")) != "" else "-"), RETRO_UI.C_AMBER_LIGHT])
				now.append(["Until %s%s" % [_hm(int(act.get("end", 0))), "  (queued)" if bool(act.get("queued", false)) else ""], RETRO_UI.C_BONE_DIM])
			if str(g.get("thought", "")) != "":
				now.append(["\"%s\"" % str(g.get("thought", "")), RETRO_UI.C_QUOTE])
			var day: Array = [["Visits %d, complaints %d" % [int(g.get("visits", 0)), int(g.get("complaints", 0))], RETRO_UI.C_BONE],
				["Unhappy for %d min" % int(g.get("unhappy_minutes", 0)), RETRO_UI.C_BONE_DIM], ["At %s" % str(g.get("tile", "")), RETRO_UI.C_BONE_DIM]]
			var stay: Array = [["%d nights, pays %d a day" % [int(g.get("stay_nights", 1)), int(g.get("daily_income", 0))], RETRO_UI.C_BONE],
				["Arrived %s, leaves %s" % [_hm(int(g.get("arrival_abs", 0))), _hm(int(g.get("checkout_abs_minute", 0)))], RETRO_UI.C_BONE_DIM],
				["Lodging %s" % str(g.get("lodging_slots", [])), RETRO_UI.C_BONE_DIM]]
			return [head, [["needs", "Needs", nl], ["now", "Now", now], ["day", "Today", day], ["stay", "Stay", stay]]]
		"enemy":
			var b = _pick.get("brain")
			if b == null or not is_instance_valid(b):
				return []
			var root := b.get("_root") as Node3D
			var lines: Array = [["At %s" % str(root.global_position.snapped(Vector3.ONE * 0.1)) if root != null else "-", RETRO_UI.C_BONE],
				["State %s" % str(b.get("_state")), RETRO_UI.C_AMBER_LIGHT], ["Difficulty %s, %.0f s out" % [str(b.get("_difficulty")), float(b.get("_elapsed"))], RETRO_UI.C_BONE_DIM]]
			return [str(b.call("get_enemy_id")).to_upper(), [["state", "Enemy", lines]]]
		"building":
			var o: Vector2i = _pick["origin"]
			var key := "%d:%d" % [o.x, o.y]
			var cell: Dictionary = st.grid.cells.get(o, {})
			var state: Array = [["Clean / kept %d%%" % int(round(float(cell.get("maintenance", 1.0)) * 100.0)), _tone(float(cell.get("maintenance", 1.0)) * 100.0)]]
			var fail: Dictionary = st.failures.get(key, {}) if st.failures is Dictionary else {}
			if not fail.is_empty():
				state.append(["Failure %s" % str(fail), RETRO_UI.C_RED_LIGHT])
			var room: Array = []
			var rs: Dictionary = INSTANCE.guests(self).get_room_state(key) if INSTANCE.guests(self) != null and INSTANCE.guests(self).has_method("get_room_state") else {}
			if not rs.is_empty():
				room.append(["%s%s" % [str(rs.get("status", "")).to_upper(), ", taken" if bool(rs.get("occupied", false)) else ""], RETRO_UI.C_BONE])
				for t in (rs.get("tasks", []) as Array).slice(0, 4):
					room.append(["- %s" % str((t as Dictionary).get("label", t)), RETRO_UI.C_BONE_DIM])
			var place: Array = []
			var sites: Dictionary = (st.biz as Dictionary).get("sites", {}) if st.biz is Dictionary else {}
			if sites.has(key):
				var s: Dictionary = sites[key]
				for k2 in s.keys().slice(0, 8):
					place.append(["%s: %s" % [str(k2), str(s[k2]).left(48)], RETRO_UI.C_BONE_DIM])
			# A sponsor's billboard: whose, this week's views, what it has earned.
			var books := SPONSOR.books(st.offers if st.offers is Dictionary else {})
			for d in books["deals"]:
				if str((d as Dictionary).get("board", "")) == key:
					var sp := SPONSOR.sponsor(str(d["id"]))
					place.append([tr(str(sp[1])) if not sp.is_empty() else str(d["id"]), RETRO_UI.C_AMBER_LIGHT])
					place.append([LANG.f("%d views this week", [int((books["views"] as Dictionary).get(key, 0))]), RETRO_UI.C_BONE])
					place.append([LANG.f("earned $%d", [int(d.get("earned", 0))]), RETRO_UI.C_BONE])
			return ["%s  %s" % [str(_pick.get("type", "")).to_upper(), key], [["state", "State", state], ["room", "Room", room], ["place", "Place", place]]]
	return []


func _refresh() -> void:
	var s := _sections()
	if s.is_empty():
		_panel.visible = false
		return
	var key := str(s) + str(_open)
	if key == _seen:
		return
	_seen = key
	var vp := get_viewport().get_visible_rect().size
	_scale = RETRO_UI.ui_scale(vp.y, vp.x)
	_panel.add_theme_stylebox_override("panel", RETRO_UI.flat_box(RETRO_UI.C_PANEL, RETRO_UI.C_AMBER_DIM, _scale, 1, 4))
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_box.add_theme_constant_override("separation", _scale)
	_box.add_child(RETRO_UI.label(str(s[0]), RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_AMBER, _scale))
	var n := 0
	for sec in s[1]:
		n += 1
		var lines: Array = sec[2]
		if lines.is_empty():
			continue
		var open := bool(_open.get(str(sec[0]), true))
		# (The key that folds it, its name, open or shut.)
		_box.add_child(RETRO_UI.label("%d %s  %s" % [n, tr(str(sec[1])).to_upper(), "-" if open else "+"], RETRO_UI.FONT_LABEL, RETRO_UI.SIZE_LABEL, RETRO_UI.C_AMBER_DIM, _scale))
		if open:
			for l in lines:
				_box.add_child(RETRO_UI.label(str(l[0]), RETRO_UI.FONT_TEXT, RETRO_UI.SIZE_TEXT, l[1], _scale))
	_panel.visible = true
	_panel.reset_size()
	_panel.position = Vector2(vp.x - _panel.get_combined_minimum_size().x - _scale * 6, _scale * 48)


func _tone(v: float) -> Color:
	if v < 30.0:
		return RETRO_UI.C_RED_LIGHT
	if v < 60.0:
		return RETRO_UI.C_AMBER
	return RETRO_UI.C_BONE


## An absolute game minute as "day d hh:mm".
func _hm(abs_min: int) -> String:
	if abs_min <= 0:
		return "-"
	return "d%d %02d:%02d" % [abs_min / 1440 + 1, (abs_min % 1440) / 60, abs_min % 60]
