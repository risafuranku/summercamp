extends Node

## Headless check for the businesses' hands (DESIGN.md §7b, the hands;
## core/systems/business_rules.gd, actions biz_*, scripts/business/business_runtime.gd,
## the bistro's kitchen at work: scripts/bistro/kitchen.gd crew).
##
##   godot --headless --path godot res://tools/staff_check.tscn
##
## Run as a SCENE (CoreRoot / EventBus autoloads). Asserts:
## - a person's ways are the same every time in a camp; the wage follows them (the quick
##   and the pleasant dearer, a thief a little cheaper, the two strange ones cheap);
## - three ask at a place each day, the same on every machine, nobody already working;
##   the two strange ones turn up now and then;
## - an old save's one hand becomes a person at the front job;
## - who works now: the shift and who came in today; the front job covered = staffed;
## - everyone works their whole shift and shares the works bus;
## - a dishonest hand leaves the books short now and then, an honest one never;
## - the kitchen's hands: the cellar fills the trays, the stove turns and racks a slice
##   (golden: good quality), the sink washes up, the pass plates a ready ticket.

const RULES = preload("res://core/systems/business_rules.gd")
const STAFF := preload("res://core/systems/staff_rules.gd")
const COMMUTE := preload("res://scripts/business/hands_commute.gd")
const BUSINESS = preload("res://scripts/business/business_runtime.gd")
const KITCHEN = preload("res://scripts/bistro/kitchen.gd")
const BISTRO = preload("res://core/systems/bistro_rules.gd")

var _failures: Array[String] = []


class WalkGrid extends Node:
	func way(a: Vector3, b: Vector3) -> PackedVector3Array:
		return PackedVector3Array([a, b])


## Compare the bus as it actually rounds the bend (both axles) and the
## people's starting point. Same route as the game, no meshes or textures.
func _kerb_test() -> void:
	var street := preload("res://scripts/town/road_south.gd").new()
	street._gx = 6.0
	street._fz = -55.0
	var line := preload("res://scripts/town/bus_line.gd").new()
	_expect(line.build(street), "camp road joins the route")
	if line.is_built():
		var bus := line.pose_at(float(line.stop_at["camp"]))
		var door: Vector3 = bus * Vector3(1.25, 0.04, -4.51)
		var dist := door.distance_to(COMMUTE._camp_stop(street, Vector3.ZERO))
		print("STAFF bus door distance ", dist)
		_expect(dist < 0.25, "first step by the front door on the actual route")
		for r in line.rounds():
			if not r["staff"]:
				continue
			var run := int(r["i"]) - 10
			for leg in line.plan(1, r):
				if leg.get("stop", "") != "camp":
					continue
				var arrival := float(leg["t0"]) - 24.0
				var leave := float(leg["t1"]) - 24.0
				print("STAFF bus ", run, " arrives ", arrival, " leaves ", leave)
				_expect(absf(arrival - float(COMMUTE.TIMES.STAFF_ARRIVE[run])) < 0.001, "arrives on the staff timetable")
				_expect(absf(leave - float(COMMUTE.TIMES.STAFF_LEAVE[run])) < 0.001, "leaves on the staff timetable")
	street.free()


func _bus_tests() -> void:
	_kerb_test()
	var early := {"slug": "franta"}
	var late := {"slug": "anna", "shift": "late", "since": 3}
	var shop := {"crew": [early, late], "late": true}
	var biz := {"sites": {"1:1": shop}, "staff": {"crew": [{"slug":"iva"}, {"slug":"adam"}]}}
	_expect(RULES.shift_hours(shop, early, 2) == Vector2(7, 23), "tomorrow's relief cannot leave the counter empty")
	var rows := STAFF.roster(biz, 3)
	_expect(rows.size() == 4 and rows[1]["hours"] == Vector2(7.25, 20), "both departments on one roster")
	_expect(rows[2]["hours"] == Vector2(7, 20) and rows[3]["hours"] == Vector2(20, 23), "exact handover at eight")
	_expect(STAFF.home_run(rows, {}, 3, 20.1) == 2, "late hand keeps the entire team")
	shop["late"] = false
	rows = STAFF.roster(biz, 3)
	_expect(rows.size() == 3 and STAFF.home_run(rows, {}, 3, 20.1) == 1, "nobody works an unplanned late shift")
	_expect(STAFF.home_run(rows, {"iva":{"do":"bus","day":3,"left":20.5}}, 3, 21.0) == 2, "overtime holds the group")
	var walker := COMMUTE.new()
	var grid := WalkGrid.new()
	var stop := Vector3.ZERO
	var road := Vector3(3, 0, 0)
	var door := Vector3(15, 0, 0)
	var post := Vector3(94, 0, 0)
	var slots := []
	for i in 12:
		var slot := COMMUTE.waiting_spot(stop, road, i)
		_expect(not slots.has(slot), "separate places at the stop")
		slots.append(slot)
		var hours := Vector2(7, 20) if i % 2 == 0 else Vector2(20, 23)
		for closed in [6.72, 23.89]:
			_expect(walker._trip(grid, str(i), hours, closed, stop, road, door, post, i, 12, 2).is_empty(), "never through closed doors")
		for h in [6.76, 6.99, 7.0, 11.0, 19.99, 20.0, 20.91, 22.99, 23.0, 23.72, 23.92]:
			var w := walker._trip(grid, str(i), hours, h, stop, road, door, post, i, 12, 2)
			var on := float(h) >= hours.x and float(h) < hours.y
			_expect(w.is_empty() == (on or float(h) > 23.9), "visible on shared trip, never twice: %s at %s" % [i, h])
			if h == 11.0 and hours.x == 20:
				_expect(w.get("standing", false), "late hand waits by the staffroom")
			if h == 22.99 and hours.y == 20:
				_expect(w.get("standing", false), "still at the stop three hours later")
	grid.free()
	walker.free()


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var state = CoreRoot.get_state()
	var a = CoreRoot.actions
	state.grid.cells.clear()
	state.biz = {}
	state.money = 5000

	# Ways and wages.
	_expect(RULES.traits("pepa", "rest", 7) == RULES.traits("pepa", "rest", 7), "a person's ways are fixed in a camp")
	var quick_warm := RULES.wage("rest", 2, true, "warm")
	var slow_sour := RULES.wage("rest", 0, true, "sour")
	_expect(quick_warm > RULES.wage("rest", 1, true, "flat") and slow_sour < RULES.wage("rest", 1, true, "flat"), "the quick and pleasant dearer, the slow and sour cheaper")
	_expect(RULES.wage("rest", 1, false, "flat") < RULES.wage("rest", 1, true, "flat"), "a thief asks a little less")
	var jar := RULES.traits("jaromir", "rest", 7)
	_expect(str(jar["strange"]) == "night" and int(jar["speed"]) == 2 and bool(jar["honest"]) and int(jar["wage"]) < RULES.wage("rest", 2, true, "warm"), "the strange one is good and cheap (%s)" % str(jar))

	# Applicants.
	var ap1 := RULES.applicants("rest", "4:4", 5, [], 7)
	var ap2 := RULES.applicants("rest", "4:4", 5, [], 7)
	_expect(ap1 == ap2 and ap1.size() == RULES.ASKING, "%d ask, the same on every machine (%d)" % [RULES.ASKING, ap1.size()])
	var slugs := {}
	var asked := 0
	for p in ap1:
		slugs[str(p["slug"])] = true
		if (RULES.PEOPLE[str(p["slug"])]["asks"] as Array).has("rest"):
			asked += 1
	# Those asking for the bistro first, then anybody not in work (4. 11.: "hardly anybody").
	_expect(asked >= mini(RULES.ASKING, 8), "the bistro's own first (%d of %d)" % [asked, ap1.size()])
	_expect(slugs.size() == RULES.ASKING, "different people")
	var ap3 := RULES.applicants("rest", "4:4", 5, ["pepa", "hanka", "dvorakova"], 7)
	for p in ap3:
		_expect(not (str(p["slug"]) in ["pepa", "hanka", "dvorakova"]), "nobody already working asks (%s)" % str(p["slug"]))
	var strange := 0
	for d in 60:
		for p in RULES.applicants("vecerka", "8:8", d, [], 3):
			if str(p["strange"]) != "":
				strange += 1
	_expect(strange >= 6 and strange <= 30, "the strange ones turn up now and then (%d in 60 days)" % strange)

	# An old save's hand.
	state.grid.occupy_cell(Vector2i(4, 4), "restaurant", "restaurant_4_4", Vector2i(4, 4))
	state.biz = {"sites": {"4:4": {"kind": "rest", "stock": {"goulash": 12, "cheese": 10, "potatoes": 20, "dumplings": 15}, "staff": true, "staff_name": "Pepa", "since_day": 2,
		"today": RULES.empty_day(), "yesterday": RULES.empty_day()}}, "orders": [], "licences": []}
	var site: Dictionary = a.biz_site("4:4", "restaurant")
	_expect((site["crew"] as Array).size() == 1 and str(site["crew"][0]["slug"]) == "pepa" and str(site["crew"][0]["role"]) == "pass", "the old hand is Pepa at the pass (%s)" % str(site.get("crew", [])))
	_expect(int(site["lots"]["cheese"][0][0]) == 10, "the old shelves become a lot")

	# Who works now.
	GuestManager._last_known_hour = 10
	_expect(BUSINESS.shift_now(site) == "day", "ten in the morning: the day shift")
	_expect(BUSINESS.crew_now("4:4").size() == 1, "Pepa is in")
	a.biz_crew_note("4:4", "pepa", {"absent": CoreRoot.get_day()})
	_expect(BUSINESS.crew_now("4:4").size() == 1, "an old absence flag never skips a shift")
	a.biz_crew_note("4:4", "pepa", {"absent": -1})
	GuestManager._last_known_hour = 21
	_expect(BUSINESS.shift_now(site) == "closed" and BUSINESS.crew_now("4:4").is_empty(), "nine at night, not open late: shut")
	a.biz_set_late("4:4", true)
	# (Nobody on the late shift: the day's hands stay on, 4. 11.: the shifts are no longer
	# handed out on the PC.)
	_expect(BUSINESS.shift_now(site) == "late" and BUSINESS.crew_now("4:4").size() == 1, "open late with nobody on the late shift: Pepa stays on")
	a.biz_set_job("4:4", "pepa", "pass", "late")
	_expect(BUSINESS.crew_now("4:4").size() == 1, "Pepa on the late shift")
	a.biz_set_job("4:4", "pepa", "pass", "day")
	a.biz_set_late("4:4", false)
	GuestManager._last_known_hour = 10

	_bus_tests()
	var rt = BUSINESS.new()
	add_child(rt)
	for slug in ["hanka", "dvorakova", "marta"]:
		a.biz_hire("4:4", RULES.person(slug, "rest"), 1)

	# A dishonest hand leaves the books short; an honest one never.
	for p in site["crew"]:
		p["honest"] = str(p["slug"]) != "hanka"
	var short := 0
	for d in range(500, 540):
		site["today"]["short"] = 0
		rt._thieves("4:4", d)
		short += int(site["today"]["short"])
	_expect(short > 0, "the books come up short now and then (%d)" % short)
	for p in site["crew"]:
		p["honest"] = true
	site["today"]["short"] = 0
	for d in range(600, 640):
		rt._thieves("4:4", d)
	_expect(int(site["today"]["short"]) == 0, "honest hands take nothing")

	# The kitchen's hands at work.
	var k: KITCHEN = get_tree().get_first_node_in_group("kitchens")
	if k == null:
		k = KITCHEN.new()
		add_child(k)
	var ks := k.site("4:4")
	_expect(k._crew_cellar("4:4", false) and k.prep("4:4", "chips_raw") == 1, "the cellar cuts chips")
	k.act("4:4", "prep", ["cheese_raw", 1])
	k.act("4:4", "prep", ["chips_raw", -k.prep("4:4", "chips_raw")])
	_expect(k._crew_stove("4:4", false), "the stove lays a slice")
	var slot: Dictionary = ks["pan"][0]
	_expect(not slot.is_empty(), "a slice in the pan")
	slot["t"] = [BISTRO.CHEESE_GOLD + 3.0, 0.0]
	_expect(k._crew_stove("4:4", false) and int(ks["pan"][0]["down"]) == 1, "golden underneath: turned")
	ks["pan"][0]["t"] = [BISTRO.CHEESE_GOLD + 3.0, BISTRO.CHEESE_GOLD + 3.0]
	_expect(k._crew_stove("4:4", false) and k.prep("4:4", "cheese") == 1, "golden both sides: racked")
	var q: Array = (ks["q"] as Dictionary).get("cheese", [])
	_expect(q.size() == 1 and float(q[0]) > 0.9, "a slice from the middle of the window is good (%s)" % str(q))
	k.act("4:4", "plates", [0, 2])
	var clean0 := int(k.plates("4:4")["clean"])
	_expect(k._crew_sink("4:4", false) and int(k.plates("4:4")["clean"]) == clean0 + 1, "the sink washes a plate")

	# The camp running without you (DESIGN §7c): what goes on the van by itself.
	var gd: Dictionary = RULES.goods("pub")
	var stock := {}
	for g in gd:
		stock[g] = int((gd[g] as Dictionary).get("cap", 100))
	_expect(RULES.restock("pub", stock, {}).is_empty(), "full shelves: nothing ordered")
	stock["beer"] = 10
	_expect(int(RULES.restock("pub", stock, {}).get("beer", 0)) == 1, "running low: one pack")
	stock["beer"] = 0
	_expect(int(RULES.restock("pub", stock, {}).get("beer", 0)) == 2, "gone altogether: two packs")
	_expect(not RULES.restock("pub", stock, {"beer": 50}).has("beer"), "on its way: not again")
	var rd: Dictionary = RULES.goods("rest")
	var rstock := {}
	for g2 in rd:
		rstock[g2] = 0
	var rw: Dictionary = RULES.restock("rest", rstock, {})
	_expect(not rw.has("chips_cut") and not rw.has("cheese_breaded"), "the ready-made extras are nobody's to keep")
	_expect(not RULES.orders_itself({}, {"crew": [{}], "auto_order": true}), "hiring no longer buys stock")
	_expect(RULES.orders_itself({"autorestock": true}, {"crew": []}), "the extension works without hands")
	_expect(not RULES.orders_itself({"autorestock": true}, {"restock_paused": true}), "a paused place")
	var basic := RULES.new_site("rest")
	var low := RULES.restock("rest", rstock, {}, basic)
	_expect(low.has("sausage") and low.has("bread") and not low.has("dumplings") and not low.has("potatoes") and not low.has("cheese"), "ingredients for today's menu")
	basic["menu_bought"] = ["fries", "smazak"]
	basic["menu_off"] = ["fries"]
	_expect(RULES.restock("rest", rstock, {}, basic).has("potatoes"), "the cheese still needs chips")

	# Who will get to what.
	var SR = load("res://core/systems/staff_rules.gd")
	var hand: Dictionary = {"slug": "h", "since": 1, "jobs": SR.default_jobs()}
	var desk_hand: Dictionary = {"slug": "d", "since": 1, "jobs": SR.default_jobs()}
	desk_hand["jobs"]["desk"] = true
	_expect(SR.covered({"crew": [hand]}, "rooms", 10.0, 3), "a hand on shift has the lodgings")
	_expect(not SR.covered({"crew": [hand]}, "rooms", 19.9, 3), "not as they are going home")
	_expect(not SR.covered({"crew": [hand]}, "rooms", 3.0, 3), "not in the night")
	_expect(not SR.covered({"crew": [desk_hand]}, "rooms", 10.0, 3), "the one at the desk does not sweep")
	_expect(SR.covered({"crew": [desk_hand]}, "desk", 10.0, 3), "the one at the desk has the desk")
	_expect(not SR.covered({"crew": [{"slug": "n", "since": 5, "jobs": SR.default_jobs()}]}, "rooms", 10.0, 3), "taken on for a later day: not yet")
	_expect(SR.letters_covered({"crew": [desk_hand]}, 3), "the desk answers the letters")
	desk_hand["jobs"]["letters"] = false
	_expect(not SR.letters_covered({"crew": [desk_hand]}, 3), "bookings ticked off: the letters are yours")

	print("")
	if _failures.is_empty():
		print("STAFF CHECK: PASS")
		get_tree().quit(0)
	else:
		print("STAFF CHECK: %d FAILURE(S)" % _failures.size())
		for f in _failures:
			print("  - " + f)
		get_tree().quit(1)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
