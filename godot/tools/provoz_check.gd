extends "res://tools/shot_driver.gd"

## The camp run without you (Richard 8. 11.: "when I have plenty of staff the whole camp
## should run by itself and I only help out now and then"): a whole camp built and staffed
## at the start, then days on a fast clock with nobody at the keys. An hourly line of what
## stands and what has piled up, a day's sums; "PROVOZ ..." lines.
##   godot --path godot --audio-driver Dummy --resolution 1280x720 res://tools/provoz_check.tscn -- --out=DIR [--days=4] [--speed=24] [--hands=full|none] [--accept=1] [--verbose]
## --accept=1: this script answers every letter as the player would; the default leaves the
## post to whoever is at the desk.

const C := "get_tree().root.get_node('ProvozCheck')"
const BRT := preload("res://core/systems/business_rules.gd")
const STAFF := preload("res://core/systems/staff_rules.gd")

var _days := 4
var _speed := 24.0
var _hands := "full"
var _accept := false
## --verbose: every three hours each guest's needs and what they are at, the bistro's kitchen.
var _verbose := false
## --money: at 11:00 on the last day every book and every office program, with the days' real
## numbers in them; "PROVOZ money" lines say what the camp's own book holds each night.
var _money := false
var _last_hour := -1
var _start_day := 1
var _running := false
var _day_stats: Dictionary = {}
var _keys: Dictionary = {}


func _stat(k: String, n := 1) -> void:
	_day_stats[k] = int(_day_stats.get(k, 0)) + n


func camp() -> void:
	var g: Vector2i = _main.get("world_generator").gate_tile()
	for y0 in range(4, 24, 5):
		for x0 in range(g.x - 13, g.x + 12, 5):
			EventBus.RequestDemolish.emit(Rect2i(x0, y0, 5, 5))
	for y in range(5, 19):
		EventBus.RequestBuild.emit("path", Vector2i(g.x, y), 0)
	for x in range(g.x - 13, g.x + 12):
		if x != g.x:
			EventBus.RequestBuild.emit("path", Vector2i(x, 8), 0)
			EventBus.RequestBuild.emit("path", Vector2i(x, 14), 0)
	var plan := [
		["lamp_post", Vector2i(g.x + 1, 6)],
		["tent_1", Vector2i(g.x - 2, 6)], ["tent_1", Vector2i(g.x - 4, 6)], ["tent_1", Vector2i(g.x - 6, 6)], ["tent_1", Vector2i(g.x - 8, 6)],
		["tent_1", Vector2i(g.x - 2, 9)], ["tent_1", Vector2i(g.x - 4, 9)],
		["cabin_1", Vector2i(g.x + 2, 6)], ["cabin_1", Vector2i(g.x + 5, 6)], ["cabin_1", Vector2i(g.x + 8, 6)],
		["caravan_1", Vector2i(g.x + 2, 9)], ["caravan_1", Vector2i(g.x + 5, 9)],
		["toilet_block", Vector2i(g.x - 10, 6)], ["toilet_block", Vector2i(g.x + 11, 7)],
		["shower_block", Vector2i(g.x - 11, 6)], ["shower_block", Vector2i(g.x + 11, 9)],
		["corn_stand", Vector2i(g.x - 2, 12)],
		["pub", Vector2i(g.x - 6, 12)],
		["restaurant", Vector2i(g.x + 2, 12)],
		["vecerka", Vector2i(g.x + 5, 11)],
		["staffroom", Vector2i(g.x - 10, 12)],
		["bonfire", Vector2i(g.x - 12, 9)],
		["bowling", Vector2i(g.x + 3, 16)],
		["lamp_post", Vector2i(g.x - 5, 8 - 1)], ["lamp_post", Vector2i(g.x + 5, 15)],
	]
	for item in plan:
		EventBus.RequestBuild.emit(str(item[0]), item[1], 0)
	print("PROVOZ camp asked for")


func staff() -> void:
	var a = CoreRoot.actions
	var day: int = CoreRoot.get_day()
	var built := {}
	for c in CoreRoot.get_state().grid.cells:
		var d: Dictionary = CoreRoot.get_state().grid.cells[c]
		if d.get("root_coord", c) == c:
			built[str(d.get("type", ""))] = int(built.get(str(d.get("type", "")), 0)) + 1
	print("PROVOZ built ", built)
	CoreRoot.apply_changes({"money": 60000})
	if _hands != "full":
		return
	var taken: Array = []
	var biz = _main.get("_interior_manager").get("business")
	biz._process(2.0)
	var live: Dictionary = biz._live_sites()
	for key in live:
		a.biz_site(key, live[key])
		var kind: String = BRT.kind_of(str(live[key]))
		_keys[key] = kind
		var roles: Array = BRT.ROLES.get(kind, [])
		var want: int = {"corn": 1, "pub": 2, "rest": 3, "vecerka": 2}.get(kind, 1)
		for i in want:
			var p := BRT.person("ivan", "bowl", 0) if kind == "bowl" else _person(kind, taken)
			if p.is_empty():
				break
			if kind == "bowl":
				taken.append("ivan")
			p["role"] = str(roles[i][0])
			a.biz_hire(key, p, day - 1)
		# Well stocked from the start.
		print("PROVOZ site %s %s crew %s" % [key, kind, str(CoreRoot.get_state().biz["sites"][key]["crew"].map(func(x): return "%s/%s" % [x["slug"], x["role"]]))])
	a.staff_add_gear("locker")
	a.staff_add_gear("locker")
	a.staff_add_gear("armchair")
	var names := ["hanka", "dvorakova", "mirek", "zdenka", "ivan"]
	for i in names.size():
		if taken.has(names[i]):
			continue
		var p := BRT.person(names[i], "staff", 0)
		p["jobs"] = STAFF.default_jobs()
		a.staff_hire(p, day - 1)
		taken.append(names[i])
	var crew: Array = a.staff_state().get("crew", [])
	if not crew.is_empty():
		a.staff_set_job(str(crew[0]["slug"]), "desk", true)
	print("PROVOZ staff ", crew.map(func(x): return x["slug"]))
	if OS.get_cmdline_user_args().has("--part=boss") or OS.get_cmdline_user_args().has("--part=bus"):
		_check_bus(day)


## Real staffroom, road, building doors, and a late replacement. No time skips
## in the running simulation: sample the same path renderer used by both peers.
func _check_bus(day: int) -> void:
	var biz: Dictionary = CoreRoot.get_state().biz
	var walk = _main.get("_interior_manager").get("_hands_commute")
	var street := get_tree().get_first_node_in_group("road_south")
	_boss_is(street != null, "camp bus stop present")
	var a = CoreRoot.actions
	for k in biz["sites"]:
		var shop: Dictionary = biz["sites"][k]
		if shop.get("kind") != "pub" or shop.get("crew", []).size() < 2:
			continue
		var p: Dictionary = shop["crew"][1]
		var role := str(p["role"])
		var slug := str(p["slug"])
		a.biz_set_late(k, true)
		a.biz_set_job(k, slug, role, "late")
		var n := STAFF.roster(biz, day).size()
		for sample in [[6.76, n], [13.0, 1], [21.5, n - 1], [23.72, n], [23.96, 0]]:
			var seen := {}
			var slots := {}
			for f in walk._now_walking(float(sample[0])):
				seen[f["slug"]] = true
				var pos: Vector3 = f["path"][0]
				if street != null and sample[0] == 6.76:
					_boss_is(pos.distance_to(street.at_stop(5, 2.55)) < 0.2, "off at the front door")
				if street != null and sample[0] == 23.72:
					_boss_is(f.get("standing", false) and pos.distance_to(street.at_stop(0, 3.5)) < 5, "waiting by the shelter")
					_boss_is(not slots.has(pos), "own spot on the pavement")
					slots[pos] = true
			print("WORKS BUS ", sample[0], " ", seen.size(), "/", sample[1], " ", seen.keys())
			_boss_is(seen.size() == int(sample[1]), "staff outside at %.2f" % float(sample[0]))
		if OS.get_cmdline_user_args().has("--part=bus"):
			return
		a.biz_set_job(k, slug, role, "day")
		a.biz_set_late(k, false)
		return
	_boss_is(false, "pub relief shift missing")


func _person(kind: String, taken: Array) -> Dictionary:
	for slug in BRT.PEOPLE:
		if taken.has(slug) or str(BRT.PEOPLE[slug].get("strange", "")) != "" or slug in ["hanka", "dvorakova", "mirek", "zdenka", "ivan"]:
			continue
		if (BRT.PEOPLE[slug]["asks"] as Array).has(kind):
			taken.append(slug)
			return BRT.person(slug, kind, 0)
	for slug in BRT.PEOPLE:
		if not taken.has(slug) and str(BRT.PEOPLE[slug].get("strange", "")) == "" and not (slug in ["hanka", "dvorakova", "mirek", "zdenka", "ivan"]):
			taken.append(slug)
			return BRT.person(slug, kind, 0)
	return {}


func go() -> void:
	_start_day = int(_main.get("_day_index"))
	_running = true
	Engine.time_scale = _speed
	EventBus.guest_gave_up.connect(func(_r): _stat("gave_up"))
	EventBus.guest_checked_in.connect(func(_r): _stat("checked_in"))
	EventBus.customer_booking_confirmed.connect(func(_r): _stat("booked"))
	EventBus.guest_review_posted.connect(func(r):
		_stat("reviews")
		_stat("stars", int(r.get("rating", 0)))
		print("PROVOZ review %d mood %.0f %s: %s" % [int(r.get("rating", 0)), float(r.get("mood", 0.0)), str(r.get("archetype", "")), str(r.get("text", ""))]))
	var hud = _main.get("_hud_manager")
	if hud != null and hud.has_signal("status_pushed"):
		pass


func _plates() -> Array:
	var biz = _main.get("_interior_manager").get("business")
	var rows: Array = _main._troubles.mark_taken(_main._troubles.rows(biz))
	return rows.map(func(r): return "%s%s" % [str(r.get("word", "")), "(%s)" % str(r["who"]) if r.has("who") else ""])


func _process(delta: float) -> void:
	super._process(delta)
	if not _running or _main == null:
		return
	if _main.has_method("_set_player_health") and int(_main.get("_player_health")) < 60:
		_main.call("_set_player_health", 100, false)
	var ts = _main.get("time_system")
	var h := int(float(ts.get("time_of_day_hours")))
	var day := int(_main.get("_day_index"))
	if h == _last_hour:
		return
	_last_hour = h
	var st = CoreRoot.get_state()
	var counts := {"expected": 0, "waiting": 0, "active": 0, "other": 0}
	for g in st.guests:
		var s := str((g as Dictionary).get("status", ""))
		if counts.has(s):
			counts[s] += 1
		else:
			counts["other"] += 1
	var dirty := 0
	var ready := 0
	for key in st.accommodation_states:
		var rs: Dictionary = GuestManager.get_room_state(str(key))
		if bool(rs.get("occupied", false)):
			continue
		if str(rs.get("status", "")) == "ready":
			ready += 1
		else:
			dirty += 1
	var unread: int = EmailManager.get_unread_count()
	var acts: Dictionary = (st.biz.get("staff", {}) as Dictionary).get("act", {})
	var doing: Array = []
	for slug in acts:
		var a: Dictionary = acts[slug]
		var what := str(a.get("what", (a.get("next", {}) as Dictionary).get("what", "")))
		doing.append("%s:%s%s" % [str(slug).substr(0, 3), str(a.get("do", "")), ("/" + what) if what != "" else ""])
	var bill_snap: Dictionary = _main.call("get_electricity_ui_snapshot") if _main.has_method("get_electricity_ui_snapshot") else {}
	print("PROVOZ d%d %02d:00 $%d mail %d exp %d wait %d act %d free r/d %d/%d bills %s plates %s | %s" % [day, h, int(st.money), unread, counts["expected"], counts["waiting"], counts["active"], ready, dirty,
		str(bill_snap.get("unpaid_count", "?")), str(_plates()), " ".join(doing)])
	if _verbose and h % 3 == 0 and h >= 9 and h <= 21:
		for g5 in st.guests:
			var g6: Dictionary = g5
			if str(g6.get("status", "")) != "active":
				continue
			var nd: Dictionary = g6.get("needs", {})
			var ac: Dictionary = g6.get("activity", {})
			print("PROVOZ guest %d %02d %s mood %.0f hunger %.0f thirst %.0f bladder %.0f hygiene %.0f fun %.0f energy %.0f | %s %s %s" % [day, h, str(g6.get("archetype", "")), float(g6.get("mood", 0.0)), float(nd.get("hunger", -1.0)), float(nd.get("thirst", -1.0)), float(nd.get("bladder", -1.0)), float(nd.get("hygiene", -1.0)), float(nd.get("fun", -1.0)), float(nd.get("energy", -1.0)), str(ac.get("kind", "")), str(ac.get("target_type", "")), "id%d start %d arrive %d end %d now %d" % [int(g6.get("id", 0)), int(ac.get("start", 0)), int(ac.get("arrive", 0)), int(ac.get("end", 0)), (day - 1) * 1440 + h * 60]])
		var k2 = get_tree().get_first_node_in_group("kitchens")
		if k2 != null:
			for key4 in st.biz["sites"]:
				if str(st.biz["sites"][key4].get("kind", "")) == "rest":
					var ks: Dictionary = k2.site(key4)
					print("PROVOZ kitchen %d %02d pass %d floor %d bufet %d places %s plates %s pot %s holds %s visitors %d trays cheese %d fries %d rawc %d rawf %d" % [day, h, k2.tickets(key4, "pass").size(), k2.tickets(key4, "floor").size(), k2.tickets(key4, "bufet").size(), str(k2.crew_places(key4)), str(k2.plates(key4)), str(ks["pot"]), "", preload("res://scripts/food/orders.gd").visitors(key4).size(), k2.prep(key4, "cheese"), k2.prep(key4, "fries"), k2.prep(key4, "cheese_raw"), k2.prep(key4, "chips_raw")])
	if _money and day == _start_day + _days - 1 and h == 11:
		_money_pictures()
		return
	if not _money and _shots_at.has("%d:%d" % [day - _start_day, h]):
		_pictures("d%d_%02d" % [day, h])
	if not _money and _pc_at.has("%d:%d" % [day - _start_day, h]):
		_pc_pictures("d%d_%02d" % [day, h])
	if h == 23:
		var biz: Dictionary = st.biz
		var low: Array = []
		for key in biz["sites"]:
			var s2: Dictionary = biz["sites"][key]
			var kind: String = str(s2.get("kind", ""))
			for g2 in s2.get("stock", {}):
				if BRT.is_low(kind, g2, int(s2["stock"][g2])):
					low.append("%s:%s=%d" % [kind, g2, int(s2["stock"][g2])])
		var sold: Array = []
		for key3 in biz["sites"]:
			var s3: Dictionary = biz["sites"][key3]
			sold.append("%s %d sold $%d lost %d" % [str(s3.get("kind", "")), int((s3["today"] as Dictionary).get("sold", 0)), int((s3["today"] as Dictionary).get("takings", 0)), int((s3["today"] as Dictionary).get("lost", 0))])
		print("PROVOZ day %d places %s" % [day, str(sold)])
		print("PROVOZ day %d sums %s low %s orders %d" % [day, str(_day_stats), str(low), (biz.get("orders", []) as Array).size()])
		print("PROVOZ money %d cash %d %s" % [day, int(st.money), str(BRT.camp_day(biz, 0))])
		_day_stats = {}
	if day >= _start_day + _days and h >= 7:
		_running = false
		Engine.time_scale = 1.0
		print("PROVOZ: done")
		get_tree().quit()


## The screen as it stands, and the plan on TAB.
func _pictures(tag: String) -> void:
	var was := _speed
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out_dir.path_join("hud_%s.png" % tag))
	_main.get("_pda").set("force_open", true)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out_dir.path_join("map_%s.png" % tag))
	_main.get("_pda").set("force_open", false)
	Engine.time_scale = was


var _shots_at := {"1:14": true, "2:10": true}
var _pc_at := {"2:12": true}


## The office PC's own screen, sat down at it: the first page of CampStat and its Log.
func _pc_pictures(tag: String) -> void:
	Engine.time_scale = 1.0
	var im = _main.get("_interior_manager")
	im.call("open_startup_crt_view")
	await get_tree().create_timer(9.0).timeout
	var bi = im.get("_building_interior")
	var crt = bi.get("_crt_ui")
	var app = null
	for i in 60:
		crt.open_app("camp_status")
		app = crt.app_of("camp_status")
		if app != null:
			break
		await get_tree().create_timer(0.5).timeout
	if app == null:
		print("PROVOZ no CampStat")
		bi.close_interior()
		Engine.time_scale = _speed
		return
	await get_tree().create_timer(1.0).timeout
	for page in ["today", "log"]:
		app.select_page(page)
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		crt.get_viewport().get_texture().get_image().save_png(_out_dir.path_join("pc_%s_%s.png" % [tag, page]))
	bi.close_interior()
	await get_tree().create_timer(1.0).timeout
	Engine.time_scale = _speed


func _pc_app(script_name: String) -> Control:
	for n in get_tree().root.find_children("*", "Control", true, false):
		var sc = n.get_script()
		if sc != null and str(sc.resource_path).ends_with(script_name) and (n as Control).is_visible_in_tree():
			return n
	return null


func _pc_shot(crt, name: String) -> void:
	await get_tree().create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	crt.get_viewport().get_texture().get_image().save_png(_out_dir.path_join("pc_%s.png" % name))


## Every page of Boss 98.
func _boss_shots(crt) -> void:
	CoreRoot.actions.biz_grant_licence("boss")
	EventBus.program_installed.emit("boss_app")
	await get_tree().create_timer(0.5).timeout
	crt.open_app("boss_app")
	await get_tree().create_timer(1.5).timeout
	var boss = crt.app_of("shops")
	if boss == null:
		print("PROVOZ no Boss 98")
		return
	for nav in ["overview", "order", "people", "books"]:
		boss.set("_nav", nav)
		boss.set("_sheet", [])
		boss.queue_redraw()
		await _pc_shot(crt, "boss_" + nav)
	boss.set("_nav", "order")
	boss.call("_click", "fill")
	boss.queue_redraw()
	await _pc_shot(crt, "boss_order_filled")
	print("PROVOZ fill ", boss.get("_order"))
	boss.set("_order", {})
	boss.set("_nav", "people")
	boss.set("_who", "hire")
	boss.queue_redraw()
	await _pc_shot(crt, "boss_hire")
	boss.set("_who", "crew")
	for e in boss.call("_everyone"):
		if str(e["at"]) == "staff":
			boss.set("_pick", str((e["p"] as Dictionary).get("slug", "")))
			break
	boss.queue_redraw()
	await _pc_shot(crt, "boss_people_staffroom")
	for period in ["today", "yesterday", "all"]:
		boss.set("_nav", "books")
		boss.set("_period", period)
		boss.queue_redraw()
		await _pc_shot(crt, "boss_books_" + period)
	for key in boss.call("_places"):
		boss.set("_nav", "place")
		boss.set("_place", key)
		var kind: String = boss.call("_kind_of", key)
		for sub in (["goods", "menu", "gear"] if kind != "staff" else ["goods"]):
			boss.set("_sub", sub)
			boss.queue_redraw()
			await _pc_shot(crt, "boss_place_%s_%s" % [kind, sub])
	# The hand on a place's card.
	for e2 in boss.call("_everyone"):
		if str(e2["at"]) != "staff":
			boss.set("_nav", "people")
			boss.set("_pick", str((e2["p"] as Dictionary).get("slug", "")))
			boss.queue_redraw()
			await _pc_shot(crt, "boss_people_hand")
			break


## A week of books made up (--part=boss): the pages without five minutes of real days.
func seed_books() -> void:
	var biz: Dictionary = CoreRoot.get_state().biz
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var sites: Dictionary = biz["sites"]
	for key in sites:
		var s: Dictionary = sites[key]
		var goods: Array = BRT.goods(str(s["kind"])).keys()
		var hist: Array = []
		for i in 6:
			var d: Dictionary = BRT.empty_day()
			d["sold"] = rng.randi_range(5, 40)
			d["takings"] = rng.randi_range(40, 300)
			d["cost"] = float(rng.randi_range(10, 90))
			d["wages"] = rng.randi_range(40, 90)
			d["van"] = 10 if i % 2 == 0 else 0
			var used := {}
			for g in goods.slice(0, 6):
				used[g] = rng.randi_range(2, 14)
			d["used"] = used
			hist.append(d)
		s["history"] = hist
		s["yesterday"] = hist[hist.size() - 1]
		s["today"]["sold"] = rng.randi_range(3, 20)
		s["today"]["takings"] = rng.randi_range(20, 120)
		s["today"]["cost"] = float(rng.randi_range(5, 30))
		s["all_orders"] = 40
		s["all_score"] = 3300
		s["zreport"] = {"grade": "B", "advice": "The wages ate the takings. Fewer hands, or more guests."}
		var first: String = str(goods[0])
		s["stock"][first] = 0
	var camp_hist: Array = []
	for i in 6:
		camp_hist.append({"lodging": rng.randi_range(300, 1300), "facilities": 90, "staff_wages": 180, "power": rng.randi_range(0, 200), "repairs": 0, "cash": 58000 + i * 900})
	biz["camp"] = {"today": {"lodging": 420}, "history": camp_hist, "staff_total": 1080}


func boss_pictures() -> void:
	Engine.time_scale = 1.0
	var im = _main.get("_interior_manager")
	im.call("open_startup_crt_view")
	await get_tree().create_timer(9.0).timeout
	var crt = im.get("_building_interior").get("_crt_ui")
	for i in 40:
		if crt.open_app("camp_status") != null:
			break
		await get_tree().create_timer(0.5).timeout
	# Not bought yet.
	var boss_open = crt.open_app("boss_app")
	await get_tree().create_timer(1.5).timeout
	await _pc_shot(crt, "boss_buy")
	await _boss_shots(crt)
	await _boss_clicks(crt.app_of("shops"))
	print("PROVOZ: done")
	get_tree().quit()


var _boss_fails := 0


## A click where the program drew the thing (the way the mouse comes in: its own _gui_input;
## not the real pointer). False when nothing with that id is on the page.
func _press(boss, id: String) -> bool:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	for h in boss.get("_hits"):
		if str(h[0]) == id:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.position = (h[1] as Rect2).get_center()
			ev.pressed = true
			boss.call("_gui_input", ev)
			var up := ev.duplicate()
			up.pressed = false
			boss.call("_gui_input", up)
			boss.queue_redraw()
			return true
	print("BOSS CLICK nothing to click: ", id)
	_boss_fails += 1
	return false


func _boss_is(ok: bool, what: String) -> void:
	if not ok:
		_boss_fails += 1
		print("BOSS CLICK failed: ", what)


## Every kind of thing on its pages, clicked, and what it did.
func _boss_clicks(boss) -> void:
	var a = CoreRoot.actions
	var biz: Dictionary = CoreRoot.get_state().biz
	boss.set("_order", {})
	for nav in ["order", "people", "books", "overview"]:
		await _press(boss, "nav:" + nav)
		_boss_is(str(boss.get("_nav")) == nav, "nav " + nav)
	await _press(boss, "nav:order")
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var plus := ""
	for h in boss.get("_hits"):
		if str(h[0]).begins_with("plus:"):
			plus = str(h[0])
			break
	await _press(boss, plus)
	_boss_is(not (boss.get("_order") as Dictionary).is_empty(), "a pack written in with +")
	await _press(boss, plus.replace("plus:", "minus:"))
	_boss_is((boss.get("_order") as Dictionary).is_empty(), "and taken off with -")
	await _press(boss, "fill")
	_boss_is(not (boss.get("_order") as Dictionary).is_empty(), "Fill up")
	var orders_before: int = (biz["orders"] as Array).size()
	await _press(boss, "send")
	_boss_is((biz["orders"] as Array).size() > orders_before and (boss.get("_order") as Dictionary).is_empty(), "Send")
	await _press(boss, "sheet_on")
	_boss_is(int(boss.get("_sheet_page")) == 1, "the sheet turns")
	# People.
	await _press(boss, "nav:people")
	await _press(boss, "who:hire")
	_boss_is(str(boss.get("_who")) == "hire", "who is asking")
	await _press(boss, "cand:0")
	_boss_is(int(boss.get("_candidate")) == 0, "one of them picked")
	var places: Array = boss.call("_biz_places")
	var bowl := ""
	for k in places:
		if boss.call("_kind_of", k) == "bowl":
			bowl = str(k)
	var before: int = (biz["sites"][bowl]["crew"] as Array).size()
	await _press(boss, "take:" + bowl)
	_boss_is((biz["sites"][bowl]["crew"] as Array).size() == before + 1, "taken on at the bowling alley")
	var hand: Dictionary = biz["sites"][bowl]["crew"][before]
	var slug := str(hand["slug"])
	_boss_is(str(boss.get("_who")) == "crew" and str(boss.get("_pick")) == slug, "and picked on the list")
	await _press(boss, "role:pins")
	_boss_is(str(biz["sites"][bowl]["crew"][before]["role"]) == "pins", "the post")
	await _press(boss, "late_shift")
	_boss_is(str(biz["sites"][bowl]["crew"][before]["shift"]) == "late", "the late shift")
	var pub := ""
	for k2 in places:
		if boss.call("_kind_of", k2) == "pub":
			pub = str(k2)
	await _press(boss, "move:" + pub)
	var moved := false
	for q in biz["sites"][pub]["crew"]:
		moved = moved or str(q["slug"]) == slug
	_boss_is(moved and (biz["sites"][bowl]["crew"] as Array).size() == before, "moved to the pub")
	# Accounts.
	await _press(boss, "nav:books")
	for period in ["today", "yesterday", "all", "week"]:
		await _press(boss, "period:" + period)
		_boss_is(str(boss.get("_period")) == period, "period " + period)
	# A place, through its row on Accounts.
	await _press(boss, "place:" + bowl)
	_boss_is(str(boss.get("_nav")) == "place" and str(boss.get("_place")) == bowl, "the bowling alley's page")
	await _press(boss, "sub:menu")
	if not BRT.menu_on("bowl", biz["sites"][bowl], "kofola"):
		_boss_is(a.biz_buy_menu(bowl, "kofola"), "buy the recipe before toggling it")
		boss.queue_redraw()
	var on_before: bool = BRT.menu_on("bowl", biz["sites"][bowl], "kofola")
	await _press(boss, "menu:kofola")
	_boss_is(BRT.menu_on("bowl", biz["sites"][bowl], "kofola") != on_before, "the menu")
	await _press(boss, "sub:goods")
	_boss_is(not (boss.get("_hits") as Array).any(func(h): return h[0] == "restock_set"), "no automatic purchasing before installation")
	_boss_is(a.biz_buy_autorestock(), "buy AutoRestock once for the camp")
	boss.queue_redraw()
	await _press(boss, "restock_set")
	_boss_is(not BRT.orders_itself(biz, biz["sites"][bowl]), "pause AutoRestock for one place")
	await _press(boss, "restock_set")
	_boss_is(BRT.orders_itself(biz, biz["sites"][bowl]), "resume AutoRestock")
	var late_before := bool(biz["sites"][bowl].get("late", false))
	await _press(boss, "late")
	_boss_is(bool(biz["sites"][bowl].get("late", false)) != late_before, "Open late")
	await _press(boss, "hire_here")
	_boss_is(str(boss.get("_nav")) == "people" and str(boss.get("_who")) == "hire", "Hire from the place")
	await _press(boss, "place:staff")
	_boss_is(str(boss.get("_place")) == "staff", "the staffroom's page")
	print("BOSS CLICKS: %s" % ("PASS" if _boss_fails == 0 else "%d FAILURE(S)" % _boss_fails))


## Every book and office program after a few real days (--money).
func _money_pictures() -> void:
	_running = false
	Engine.time_scale = 1.0
	var im = _main.get("_interior_manager")
	im.call("open_startup_crt_view")
	await get_tree().create_timer(9.0).timeout
	var bi = im.get("_building_interior")
	var crt = bi.get("_crt_ui")
	var app = null
	for i in 60:
		crt.open_app("camp_status")
		app = crt.app_of("camp_status")
		if app != null:
			break
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(1.0).timeout
	app.select_page("money")
	await _pc_shot(crt, "money_campstat")
	await _boss_shots(crt)
	bi.close_interior()
	await get_tree().create_timer(2.0).timeout
	# The books on the counters.
	var biz = im.get("business")
	var building := {"corn": "corn_stand", "pub": "pub", "rest": "restaurant", "vecerka": "vecerka"}
	var sites: Dictionary = CoreRoot.get_state().biz["sites"]
	for key in biz._live_sites():
		var kind := str((sites[key] as Dictionary).get("kind", ""))
		if not building.has(kind):
			continue
		var book: CanvasLayer = load("res://scripts/business/ledger_closeup.gd").new()
		add_child(book)
		book.layer = 98
		book.call("open_for", key, building[kind], "goods")
		await get_tree().create_timer(1.0).timeout
		for page2 in ["goods", "staff", "books"]:
			book.call("_clicked", "tab:" + page2)
			await get_tree().create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out_dir.path_join("book_%s_%s.png" % [kind, page2]))
		var hands: Array = (sites[key] as Dictionary).get("crew", [])
		if not hands.is_empty():
			book.call("_clicked", "tab:staff")
			book.call("_clicked", "crew:" + str((hands[0] as Dictionary).get("slug", "")))
			await get_tree().create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out_dir.path_join("book_%s_card.png" % kind))
		book.call("close_view")
		await get_tree().create_timer(0.8).timeout
	print("PROVOZ: done")
	get_tree().quit()


## The hand at the reception, looked at: from your place behind the counter and turned to
## the keys, at the desk yourself, from the camp through the window (--part=office).
func desk_scene() -> void:
	var g: Vector2i = _main.get("world_generator").gate_tile()
	var a = CoreRoot.actions
	EventBus.RequestDemolish.emit(Rect2i(g.x - 6, 4, 5, 5))
	EventBus.RequestBuild.emit("staffroom", Vector2i(g.x - 5, 5), 0)
	EventBus.RequestBuild.emit("tent_1", Vector2i(g.x - 2, 5), 0)
	CoreRoot.apply_changes({"money": 20000})


func desk_hand() -> void:
	var a = CoreRoot.actions
	var day: int = CoreRoot.get_day()
	var p := BRT.person("hanka", "staff", 0)
	p["jobs"] = STAFF.default_jobs()
	a.staff_hire(p, day - 1)
	a.staff_set_job("hanka", "desk", true)
	var sr = get_tree().get_first_node_in_group("staff_runtime")
	var now: float = _main.call("_now_abs_minutes_float")
	var at: Array = [0.0, 0.0, 0.0]
	var d: Vector3 = sr.call("_desk")
	if d != Vector3.INF:
		at = [d.x, d.y, d.z]
	a.staff_act("hanka", {"do": "work", "what": "desk", "room": "desk", "at": at, "t0": now, "t1": now + 9999.0, "each": 5.0, "last": now})
	print("PROVOZ desk hand ", _main.get("_interior_manager").get("_building_interior").get("_desk_room").desk_hand())


func look(deg: float) -> String:
	var bi = _main.get("_interior_manager").get("_building_interior")
	var look_ = bi.get("_look")
	look_.yaw_deg = deg
	return str(look_.yaw_deg)


## The staffroom's books and a stand's order page, Personal 98 (--part=books --lang=cs).
var _book: CanvasLayer


func books_camp() -> void:
	var g: Vector2i = _main.get("world_generator").gate_tile()
	var a = CoreRoot.actions
	EventBus.RequestDemolish.emit(Rect2i(g.x - 6, 4, 5, 5))
	EventBus.RequestBuild.emit("staffroom", Vector2i(g.x - 5, 5), 0)
	EventBus.RequestBuild.emit("corn_stand", Vector2i(g.x - 2, 5), 0)
	CoreRoot.apply_changes({"money": 20000})


func books_crew() -> void:
	var a = CoreRoot.actions
	var day: int = CoreRoot.get_day()
	for n in ["hanka", "mirek"]:
		var p := BRT.person(n, "staff", 0)
		p["jobs"] = STAFF.default_jobs()
		a.staff_add_gear("locker")
		a.staff_hire(p, day)
	a.staff_set_job("hanka", "desk", true)
	var biz = _main.get("_interior_manager").get("business")
	biz._process(2.0)
	for key in biz._live_sites():
		a.biz_hire(key, BRT.person("franta", "corn", 0), day)
	a.biz_grant_licence("boss")


func staff_book() -> void:
	_book = load("res://scripts/staff/staff_ledger.gd").new()
	add_child(_book)
	_book.layer = 98
	_book.call("open_view")


func staff_book_pick(slug: String) -> void:
	_book.call("_clicked", "crew:" + slug)


func staff_book_shut() -> void:
	_book.call("close_view")


func pick_hand() -> void:
	var boss = _pc_app("boss_app.gd")
	if boss != null:
		boss.set("_pick", "hanka")
		boss.queue_redraw()


func boss_licence() -> void:
	CoreRoot.actions.biz_grant_licence("boss")


func order_book() -> void:
	var biz = _main.get("_interior_manager").get("business")
	var key: String = biz._live_sites().keys()[0]
	_book = load("res://scripts/business/ledger_closeup.gd").new()
	add_child(_book)
	_book.layer = 98
	_book.call("open_for", key, "corn_stand", "order")


func order_book_card() -> void:
	_book.call("_clicked", "tab:staff")
	_book.call("_clicked", "crew:franta")


## Every kind of plate at once (--part=plates --lang=cs): the words as they fit.
func plates_camp() -> void:
	var g: Vector2i = _main.get("world_generator").gate_tile()
	EventBus.RequestDemolish.emit(Rect2i(g.x - 6, 4, 5, 5))
	EventBus.RequestDemolish.emit(Rect2i(g.x + 1, 4, 5, 5))
	EventBus.RequestBuild.emit("staffroom", Vector2i(g.x - 5, 5), 0)
	EventBus.RequestBuild.emit("corn_stand", Vector2i(g.x - 2, 5), 0)
	EventBus.RequestBuild.emit("tent_1", Vector2i(g.x + 2, 5), 0)
	EventBus.RequestBuild.emit("tent_1", Vector2i(g.x + 4, 5), 0)
	EventBus.RequestBuild.emit("toilet_block", Vector2i(g.x + 2, 7), 0)
	EventBus.RequestBuild.emit("lamp_post", Vector2i(g.x + 4, 7), 0)
	CoreRoot.apply_changes({"money": 20000})


func plates_state() -> void:
	var a = CoreRoot.actions
	var st = CoreRoot.get_state()
	var day: int = CoreRoot.get_day()
	var biz = _main.get("_interior_manager").get("business")
	biz._process(2.0)
	var key: String = biz._live_sites().keys()[0]
	var p1 := BRT.person("franta", "corn", 0)
	a.biz_hire(key, p1, day - 1)
	a.biz_crew_note(key, "franta", {"absent": day})
	var p2 := BRT.person("mirek", "staff", 0)
	p2["jobs"] = STAFF.default_jobs()
	a.staff_hire(p2, day - 1)
	a.staff_note("mirek", {"owed": 40})
	st.biz["gone"] = [{"slug": "hanka", "name": "Hanka", "day": day}]
	for i in 3:
		EmailManager.inbox.append({"type": "customer", "guest_name": "Novak %d" % i, "guests": 1, "nights": 1, "archetype": "quiet_guy", "from": "n@x", "subject": "s", "_delivered": true})
	_main.get("_billing").bills.append({"id": "E1", "amount": 123, "status": "unpaid", "due_day": day, "service_day": day - 1})
	for coord in st.grid.lamp_coords():
		CoreRoot.failure_system._trigger_failure("%d:%d" % [coord.x, coord.y], "lamp_post", coord)
		break
	# A lodging somebody is on the road to, not made up; a dirty toilet; a guest at the desk.
	var keys: Array = st.accommodation_states.keys()
	for k in keys:
		st.accommodation_states[k]["status"] = "dirty"
	for c in st.grid.cells:
		if str(st.grid.cells[c].get("type", "")) == "toilet_block":
			st.grid.cells[c]["maintenance"] = 0.3
	print("PROVOZ plates ", _plates())


## --part=badges: a hand out at a job seen from a few steps off, the picture of the job
## over their head (scripts/staff/job_badge.gd); "PROVOZ badge" says whose and which.
func badges_state() -> void:
	var a = CoreRoot.actions
	var day: int = CoreRoot.get_day()
	a.staff_add_gear("locker")
	a.staff_add_gear("locker")
	for slug in ["mirek", "zdenka", "hanka"]:
		var p := BRT.person(slug, "staff", 0)
		p["jobs"] = STAFF.default_jobs()
		a.staff_hire(p, day - 1)
	var st = CoreRoot.get_state()
	for coord in st.grid.lamp_coords():
		CoreRoot.failure_system._trigger_failure("%d:%d" % [coord.x, coord.y], "lamp_post", coord)
		break
	for k in st.accommodation_states.keys():
		st.accommodation_states[k]["status"] = "dirty"
	var de = _main.get("_day_events")
	if de != null:
		de.debug_start("litter")
		de.debug_start("raccoons")


## Park the clock while the actual doors, people and camera settle.
func bus_view(hour: float, along: float, across: float) -> void:
	var street := get_tree().get_first_node_in_group("road_south")
	var ts = _main.get("time_system")
	ts.game_hours_per_real_second = 0.000001
	ts.set_time_hours(hour)
	_main.call("_sync_runtime_state_from_systems", true)
	var player = _main.get("_player")
	_main.set("debug_camera", null)
	var eye: Vector3 = street.at_stop(along, across)
	var focus: Vector3 = street.at_stop(2.4, 2.85)
	player.global_position = eye + Vector3.UP * 0.2
	var d := focus - eye
	player.rotation.y = atan2(-d.x, -d.z)


func bus_report() -> void:
	var town = _main.get("_interior_manager").town_trip()
	var bus = town.bus_at("camp")
	var walkers = _main.get("_interior_manager").get("_hands_commute")
	print("STAFF STOP ", _main._time_of_day_string(), " waiting/walking ", walkers._figs.size(),
		" bus ", bus.destination if bus != null else "-", " open ", bus != null and bus.is_door_open())


func badge_view(n: int) -> String:
	var rt = get_tree().get_first_node_in_group("staff_runtime")
	if rt == null:
		return "no staff runtime"
	var figs: Dictionary = rt.get("_figs")
	var found: Array = []
	for slug in figs:
		var spr: Sprite3D = figs[slug]
		var b := spr.get_node_or_null("JobBadge") as Sprite3D if is_instance_valid(spr) else null
		if b != null and b.visible and spr.visible:
			found.append(slug)
	print("PROVOZ badge hands with a picture: ", found, " all: ", figs.keys(), " acts: ", rt.call("_acts"))
	if found.is_empty():
		return "none"
	var slug = found[n % found.size()]
	var spr: Sprite3D = figs[slug]
	var at: Vector3 = spr.global_position
	var feet := at.y - float(spr.texture.get_height()) * spr.pixel_size * 0.5
	var from := at + Vector3(2.6, 0.0, 2.0)
	var player = _main.get("_player")
	_main.set("debug_camera", null)
	player.global_position = Vector3(from.x, feet + 0.2, from.z)
	var d := at - from
	player.rotation.y = atan2(-d.x, -d.z)
	return "%s at %s" % [str(slug), str(at)]


func _ready() -> void:
	super._ready()
	if OS.get_cmdline_user_args().has("--part=bus"):
		_steps = [
			["wait_menu"], ["call", "_on_menu_new_camp", ["Provoz", 4242, false, true, {"threats": false, "weather": false, "events": false, "wear": false, "money": 100000}]], ["wait_gameplay"], ["wait", 2.0],
			["auto_checkin", false], ["auto_accept", false],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["eval", C + ".camp()"], ["wait", 12.0],
			["eval", C + ".bus_view(6.6, 9.0, 6.7)"], ["eval", C + ".staff()"], ["wait", 2.0],
		]
		for sample in [[6.743, 9.0, 6.7, "morning"], [6.756, -5.8, 3.85, "arrival"],
				[20.84, 8.0, 6.2, "early"], [23.72, 7.5, 6.7, "queue"],
				[23.78, 8.5, 6.7, "doors"], [23.84, 6.2, 5.95, "boarding"], [23.96, 7.5, 6.7, "gone"]]:
			_steps.append_array([["eval", C + ".bus_view(%f, %f, %f)" % sample.slice(0, 3)], ["wait", 2.2],
				["eval", C + ".bus_report()"], ["shot", "bus_" + sample[3]]])
		_steps.append(["eval", "get_tree().quit()"])
		return
	if OS.get_cmdline_user_args().has("--part=badges"):
		_steps = [
			["wait_menu"], ["call", "_on_menu_new_camp", ["Provoz", 4242, false, true, {"threats": false, "weather": false, "events": false, "wear": false, "money": 100000}]], ["wait_gameplay"], ["wait", 2.0],
			["auto_checkin", false], ["auto_accept", false],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["eval", C + ".plates_camp()"], ["wait", 6.0],
			["eval", C + ".badges_state()"], ["wait", 1.0],
			["eval", "Engine.set('time_scale', 12.0)"], ["wait", 40.0], ["eval", "Engine.set('time_scale', 1.0)"], ["wait", 0.5],
			["eval", C + ".badge_view(0)"], ["wait", 0.6], ["shot", "b1_badge"],
			["eval", C + ".badge_view(1)"], ["wait", 0.6], ["shot", "b2_badge"],
			["eval", C + ".badge_view(2)"], ["wait", 0.6], ["shot", "b3_badge"],
			["eval", "get_tree().quit()"],
		]
		return
	if OS.get_cmdline_user_args().has("--part=plates"):
		_steps = [
			["wait_menu"], ["call", "_on_menu_new_camp", ["Provoz", 4242, false, true, {"threats": false, "weather": false, "events": false, "wear": false, "money": 100000}]], ["wait_gameplay"], ["wait", 2.0],
			["auto_checkin", false], ["auto_accept", false],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["eval", C + ".plates_camp()"], ["wait", 6.0],
			["book", "Karel Benes", "quiet_guy", 1, 2, 90], ["wait", 1.0],
			["eval", C + ".plates_state()"], ["wait", 2.5], ["shot", "p1_plates"],
			["eval", "get_tree().quit()"],
		]
		return
	if OS.get_cmdline_user_args().has("--part=boss"):
		_steps = [
			["wait_menu"], ["call", "_on_menu_new_camp", ["Provoz", 4242, false, true, {"threats": false, "weather": false, "events": false, "wear": false, "money": 100000}]], ["wait_gameplay"], ["wait", 2.0],
			["auto_checkin", false], ["auto_accept", false],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["eval", C + ".camp()"], ["wait", 12.0], ["eval", C + ".staff()"], ["prep_all"], ["wait", 2.0],
			["eval", C + ".seed_books()"], ["wait", 0.5],
			["eval", C + ".boss_pictures()"],
			["wait", 1000000.0],
		]
		return
	if OS.get_cmdline_user_args().has("--part=books"):
		_steps = [
			["wait_menu"], ["call", "_on_menu_new_camp", ["Provoz", 4242, false, true, {"threats": false, "weather": false, "events": false, "wear": false, "money": 100000}]], ["wait_gameplay"], ["wait", 2.0],
			["auto_checkin", false], ["auto_accept", false],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["eval", C + ".books_camp()"], ["wait", 6.0], ["eval", C + ".books_crew()"], ["wait", 1.0],
			["eval", C + ".staff_book()"], ["wait", 1.0], ["eval", C + ".staff_book_pick('hanka')"], ["wait", 0.4], ["shot", "b1_staff_book"],
			["eval", C + ".staff_book_shut()"], ["wait", 0.8],
			["eval", C + ".order_book()"], ["wait", 1.0], ["shot", "b2_order_book"],
			["eval", C + ".order_book_card()"], ["wait", 0.6], ["shot", "b2b_card"], ["eval", C + ".staff_book_shut()"], ["wait", 0.8],
			["call_on", "_interior_manager", "open_startup_crt_view", []], ["wait", 7.0],
			["eval", C + ".boss_licence()"], ["signal", "program_installed", "boss_app"], ["wait", 1.0],
			["eval", "_interior_manager._building_interior._crt_ui.open_app('staff_app') != null"], ["wait", 2.0],
			["eval", C + ".pick_hand()"], ["wait", 0.6],
			["crt_screen", "b3_people"],
			["eval", "_interior_manager._building_interior._crt_ui.open_app('camp_status') != null"], ["wait", 2.0],
			["crt_screen", "b4_today"],
			["eval", "_interior_manager._building_interior._crt_ui.open_app('boss_order') != null"], ["wait", 1.5],
			["crt_screen", "b5_order_program"],
			["eval", "get_tree().quit()"],
		]
		return
	if OS.get_cmdline_user_args().has("--part=office"):
		_steps = [
			["wait_menu"], ["call", "_on_menu_new_camp", ["Provoz", 4242, false, true, {"threats": false, "weather": false, "events": false, "wear": false, "money": 100000}]], ["wait_gameplay"], ["wait", 2.0],
			["auto_checkin", false], ["auto_accept", false],
			["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
			["eval", C + ".desk_scene()"], ["wait", 6.0], ["prep_all"], ["wait", 1.0],
			["book", "Karel Benes", "quiet_guy", 1, 2, 0], ["wait", 2.0],
			["eval", C + ".desk_hand()"], ["wait", 1.0],
			["eval", "_interior_manager._building_interior.open_interior()"], ["wait", 2.5],
			["shot", "o1_as_you_come_in"],
			["eval", C + ".look(0.0)"], ["wait", 0.6], ["shot", "o2_straight"],
			["eval", C + ".look(-40.0)"], ["wait", 0.6], ["shot", "o3_right"],
			["eval", C + ".look(-70.0)"], ["wait", 0.6], ["shot", "o4_keys"],
			["book", "Jan Novak", "quiet_guy", 1, 1, 0], ["wait", 0.8],
			["eval", "_interior_manager._building_interior._desk_room.open()"], ["wait", 2.0], ["shot", "o5_at_the_desk_yourself"],
		]
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--days="):
			_days = int(a.substr(7))
		elif a.begins_with("--speed="):
			_speed = float(a.substr(8))
		elif a.begins_with("--hands="):
			_hands = a.substr(8)
		elif a.begins_with("--accept="):
			_accept = a.substr(9) == "1"
		elif a == "--verbose":
			_verbose = true
		elif a == "--money":
			_money = true
	_steps = [
		["wait_menu"], ["call", "_on_menu_new_camp", ["Provoz", 4242, false, true, {"threats": false, "weather": true, "events": true, "wear": true, "money": 100000}]], ["wait_gameplay"], ["wait", 2.0],
		["auto_checkin", false], ["auto_accept", _accept],
		["eval", "_interior_manager._building_interior.close_interior()"], ["wait", 1.0],
		["eval", C + ".camp()"], ["wait", 12.0], ["eval", C + ".staff()"], ["prep_all"], ["wait", 2.0],
		["player", 10, 9, 180.0],
		["eval", C + ".go()"],
		["wait", 1000000.0],
	]
