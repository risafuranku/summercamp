extends Node

## Headless layout check for the world HUD (Build-engine status bar).
##
## Run it as a SCENE, not with --script: hud_manager.gd references the EmailManager /
## GuestManager / CoreRoot autoloads, and --script mode does not register autoloads,
## so the HUD would fail to compile and the check would report a false pass.
##
##   godot --headless --path godot res://tools/hud_layout_check.tscn
##
## For each logical viewport size (the project stretches canvas_items with aspect
## "expand", so the logical size is what matters) it builds the HUD, feeds it sample
## data, forces layout synchronously and asserts: every status-bar cell fits the bar
## height, the row of cells fits the viewport width, and the readouts render.

const HUD_MANAGER_SCRIPT = preload("res://scripts/hud_manager.gd")

## (640 x 720 and 960 x 1080: a half of the split screen, its bar in two rows.)
const TEST_SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 576), Vector2i(1280, 960), Vector2i(1280, 800), Vector2i(1680, 720), Vector2i(640, 720), Vector2i(960, 1080)]
const EXPECTED_CAPTIONS := ["HEALTH", "STAMINA", "LIGHT", "CASH", "21 SEP", "EVENING", "GUESTS", "MAIL", "NIGHT RISK"]
const EXPECTED_READOUTS := ["62", "$1,234", "18:42", "RAIN", "DRUNK 27%"]

const SAMPLE_FORECAST := {
	"ok": true,
	"hud_level": 2,
	"safe_count": 3,
	"totals": {"guests": 9, "expected_spawns": 0.41, "guaranteed_spawns": 0},
	"archetypes": [{
		"archetype": "drunk", "label": "Drunk", "count": 7,
		"guaranteed_spawns": 0, "chance_tier": "small",
		"chance_probability": 0.27, "expected_spawns": 0.27,
		"next_thresholds": {"small_at": 6, "medium_at": 12, "large_at": 18, "guaranteed_at": 24},
	}],
}


func _ready() -> void:
	var failures: Array[String] = []
	# The captions it expects are English: on a Czech Windows the clock's date followed
	# the system's locale ("21. 9.") and the check failed whatever the HUD did.
	load("res://scripts/lang.gd").apply("en")
	# A script that fails to compile still loads as a GDScript resource; without this the
	# per-size checks error out silently and the harness would report a false PASS.
	var hud_script: Script = load("res://scripts/hud_manager.gd")
	if not hud_script.can_instantiate():
		print("HUD LAYOUT CHECK: FAILED - hud_manager.gd does not compile")
		get_tree().quit(1)
		return
	for size in TEST_SIZES:
		failures.append_array(await _check_size(size))
	print("")
	if failures.is_empty():
		print("HUD LAYOUT CHECK: PASS")
		get_tree().quit(0)
	else:
		print("HUD LAYOUT CHECK: %d FAILURE(S)" % failures.size())
		for f in failures:
			print("  - %s" % f)
		get_tree().quit(1)


func _check_size(size: Vector2i) -> Array[String]:
	var failures: Array[String] = []
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_tree().root.size = size
	await get_tree().process_frame

	CoreRoot.apply_changes({"money": 1234})
	var hud = HUD_MANAGER_SCRIPT.new()
	add_child(hud)
	hud.setup_money_hud()
	hud.update_time("18:42", 3)
	hud.update_weather(4)
	hud.on_money_changed(1234)
	hud.set_bed_metrics(4, 9)
	hud.set_health_ratio(0.62)
	hud.set_liminal_forecast(SAMPLE_FORECAST)
	hud.push_status("Build rejected: insufficient funds", 3)
	hud.set_objective({"title": "Vera's checklist", "text": "Guests get hungry. Build a Jednota Mart, a Bistro or a Pub so nobody has to walk to the village.", "hint": "Builder: Services. Food needs power.", "reward": "$150"})
	hud.show_guest_card({"name": "Pepa", "archetype": "drunk", "party_size": 2, "mood": 48.0, "mood_label": "Grumpy", "needs": {"energy": 80.0, "hunger": 30.0}, "thought": "One more beer. Just one, I promise."})
	hud.show_banner("TASK COMPLETE", "+$150", Color(0.46, 0.86, 0.36), 5.0)
	for i in 4:
		await get_tree().process_frame

	var root := hud.get_node_or_null("RetroHudLayer/RetroHudRoot") as Control
	if root == null:
		hud.free()
		return ["%s: HUD root was never built" % size] as Array[String]
	var bar := root.get_node_or_null("StatusBar") as Control
	var lines := bar.get_node_or_null("Lines") as Control if bar != null else null
	if bar == null or lines == null or lines.get_child_count() == 0:
		hud.free()
		return ["%s: status bar missing" % size] as Array[String]

	var scale := int(hud.get("_scale"))
	var inner_h := float(HUD_MANAGER_SCRIPT.CELL_HEIGHT_VP * scale)
	print("")
	print("=== logical %d x %d  (ui scale %d, %d row(s)) ===" % [size.x, size.y, scale, lines.get_child_count()])
	if scale < 2:
		failures.append("%s: ui scale %d (the pixel font is unreadable under 2)" % [size, scale])
	for line in lines.get_children():
		_check_line(line as Control, size, scale, inner_h, failures)
	# The clock caption ("DAY 12") and the weather word share one row.
	var clock_content := bar.find_child("Cell_clock", true, false).get_node_or_null("Content") as Control if bar.find_child("Cell_clock", true, false) != null else null
	if clock_content != null:
		var cap_font := clock_content.get_child(0).get_theme_font("font") as Font
		var fsize := (clock_content.get_child(0) as Label).get_theme_font_size("font_size")
		var need := cap_font.get_string_size("DAY 12", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + cap_font.get_string_size("ANOMALY", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + float(scale) * 3.0
		if need > clock_content.size.x + 0.5:
			failures.append("%s: 'DAY 12' + 'ANOMALY' need %.0fpx, clock row has %.0fpx" % [size, need, clock_content.size.x])
	return _check_rest(hud, root, size, failures)


## One row of the bar's cells: each fits its height, its labels their cells, the row the width.
func _check_line(cells: Control, size: Vector2i, scale: int, inner_h: float, failures: Array[String]) -> void:
	var total_w := 0.0
	for child in cells.get_children():
		var cell := child as Control
		if cell == null:
			continue
		var have := cell.custom_minimum_size
		total_w += have.x
		print("  %-14s cell %4dx%3d" % [cell.name, have.x, have.y])
		if have.y > inner_h + 0.5:
			failures.append("%s: %s taller than the bar" % [size, cell.name])
		var content := cell.get_node_or_null("Content") as Control
		if content == null:
			failures.append("%s: %s has no content" % [size, cell.name])
			continue
		var inner_w := have.x - 4.0 * scale
		for item in content.get_children():
			var l := item as Label
			if l == null:
				continue
			var font := l.get_theme_font("font")
			var fsize := l.get_theme_font_size("font_size")
			var text_w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			var baseline := l.offset_top + font.get_ascent(fsize)
			var avail_w := inner_w - l.offset_left
			if text_w > avail_w + 0.5:
				failures.append("%s: %s '%s' is %.0fpx wide, room %.0fpx" % [size, cell.name, l.text, text_w, avail_w])
			if baseline > have.y - 1.0 * scale:
				failures.append("%s: %s '%s' baseline %.0f below cell %.0f" % [size, cell.name, l.text, baseline, have.y])
	total_w += float(cells.get_theme_constant("separation")) * float(cells.get_child_count() - 1)
	print("  cells total width %.0f of %d" % [total_w, size.x])
	if total_w > float(size.x):
		failures.append("%s: status bar needs %.0fpx, viewport is %d" % [size, total_w, size.x])


func _check_rest(hud: Node, root: Control, size: Vector2i, failures: Array[String]) -> Array[String]:
	var bar_h := float(hud.call("get_bar_height_px"))
	var labels := _collect_labels(root)
	for expected in EXPECTED_CAPTIONS:
		if not labels.has(expected):
			failures.append("%s: caption '%s' missing" % [size, expected])
	for expected_value in EXPECTED_READOUTS:
		if not labels.has(expected_value):
			failures.append("%s: readout '%s' missing (labels: %s)" % [size, expected_value, ", ".join(labels)])
	var objective := hud.find_child("Objective", true, false) as Control
	var card := root.get_node_or_null("GuestCard") as Control
	var feed := root.get_node_or_null("MessageFeed") as Control
	var banner := root.get_node_or_null("Banner") as Control
	if objective == null or not objective.visible:
		failures.append("%s: objective tracker not shown" % size)
	else:
		var o_rect := objective.get_global_rect()
		print("  tracker %s" % o_rect)
		if o_rect.end.x > float(size.x) + 0.5 or o_rect.position.x < 0.0:
			failures.append("%s: objective tracker off-screen" % size)
		if card != null and card.visible:
			var c_rect := card.get_global_rect()
			print("  card    %s" % c_rect)
			if c_rect.intersects(o_rect):
				failures.append("%s: guest card overlaps the tracker" % size)
			if c_rect.end.y > float(size.y) - bar_h:
				failures.append("%s: guest card runs into the status bar" % size)
		if feed != null and feed.get_global_rect().intersects(o_rect):
			failures.append("%s: message feed runs under the tracker" % size)
	if banner == null or not banner.visible:
		failures.append("%s: banner not shown" % size)
	_check_cash(hud, size, failures)
	hud.free()
	return failures


func _check_cash(hud: Node, size: Vector2i, failures: Array[String]) -> void:
	var lang := load("res://scripts/lang.gd")
	for locale in ["cs", "en"]:
		lang.apply(locale)
		var previous := 1234
		for amount in [59332, 40000, -1234567, 1250, 1234]:
			hud.call("on_money_changed", amount)
			_check_cash_roll(hud, size, previous, int(amount), failures)
			for pass_i in 2:
				# The second pass has no measured cell yet (join or a resize mid-purchase).
				if pass_i == 1:
					hud.call("_rebuild_layout")
				var scale := int(hud.get("_scale"))
				var value := hud.get("_cash_value") as Label
				var caption := value.get_parent().get_child(0) as Label
				var unit := "Kč" if locale == "cs" else "$"
				for field in [value, hud.get("_cash_delta") as Label]:
					var l := field as Label
					var showing := l.tr(l.text)
					var is_delta := l != value
					var expected := int(amount) - previous if is_delta else int(amount)
					if locale == "cs":
						expected *= 10
					var digits := showing.replace(unit, "").replace(" ", "").replace(",", "")
					var font := l.get_theme_font("font")
					var width := font.get_string_size(showing, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
					if not digits.is_valid_int() or int(digits) != expected or (is_delta and expected > 0 and not digits.begins_with("+")):
						failures.append("%s %s: got '%s', wanted %d" % [size, locale, showing, expected])
					if not is_delta and not (showing + caption.tr(caption.text)).contains(unit):
						failures.append("%s %s: no unit for '%s'" % [size, locale, showing])
					if width > (HUD_MANAGER_SCRIPT.CELL_WIDTHS["cash"] - 6) * scale:
						failures.append("%s %s: '%s' touches cash bezel" % [size, locale, showing])
			previous = amount
	lang.apply("en")


## The drum on its way: inside the cell, never past the sum, and at rest on it.
func _check_cash_roll(hud: Node, size: Vector2i, from: int, to: int, failures: Array[String]) -> void:
	var room: float = (HUD_MANAGER_SCRIPT.CELL_WIDTHS["cash"] - 6) * int(hud.get("_scale"))
	var last := from
	for i in 20:
		hud.call("_update_cash_roll", 0.05)
		var shown := int(hud.get("_money_shown"))
		if (to > from and (shown < last or shown > to)) or (to < from and (shown > last or shown < to)):
			failures.append("%s: the cash went %d -> %d on the way from %d to %d" % [size, last, shown, from, to])
		last = shown
		var l := hud.get("_cash_value") as Label
		var width := l.get_theme_font("font").get_string_size(l.tr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if width > room:
			failures.append("%s: '%s' touches the bezel on its way" % [size, l.text])
	if last != to:
		failures.append("%s: the cash stopped at %d, not %d" % [size, last, to])


func _collect_labels(node: Node, out: Array[String] = []) -> Array[String]:
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		_collect_labels(child, out)
	return out
