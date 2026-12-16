class_name GameActions
extends RefCounted

## Validates and executes actions that modify game state.
## Acts as a command pattern / transaction script.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const BALANCE_CONFIG = preload("res://core/balance/balance_config.gd")
const CONSTRUCTION = preload("res://core/systems/construction_rules.gd")
const PLOT = preload("res://core/systems/plot_rules.gd")
const GOAL_RULES = preload("res://core/systems/goal_rules.gd")
const SPONSOR_RULES = preload("res://core/systems/sponsor_rules.gd")

var _state
var _registry
## The CoreRoot that made it: its instance's events and guests (scripts/instance/instance.gd).
var owner_node: Node
var _warned_legacy_end_day: bool = false
# Cached because _get_building_cost() runs once per cell during demolish previews;
# an uncached find_child(recursive) there walks the whole scene tree per building.
var _economy_manager_cache: Node = null

func _init(state, registry) -> void:
	_state = state
	_registry = registry

func place_building(building_id: String, origin: Vector2i, footprint: Vector2i = Vector2i(1, 1), rotation: int = 0) -> bool:
	# 1. Validate Funds
	var cost = _get_building_cost(building_id)
	
	if _state.money < cost:
		return false

	# 2. Validate Space
	for y in range(footprint.y):
		for x in range(footprint.x):
			var tile = origin + Vector2i(x, y)
			if not _state.grid.is_cell_free(tile):
				return false
			# TODO: Check map bounds (requires map size access or simple check)
			# For now assuming caller (UI) checks bounds or we add map size to GridModel

	# 3. Execute
	_state.money -= cost
	note_camp("invest", int(cost))
	_occupy(building_id, origin, footprint, rotation)
	INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	return true


## A building's cells taken and the world told (building_placed).
func _occupy(building_id: String, origin: Vector2i, footprint: Vector2i, rotation: int) -> void:
	var instance_id = str(Time.get_ticks_msec()) + "_" + str(randi()) # Simple unique ID for now
	for y in range(footprint.y):
		for x in range(footprint.x):
			var tile = origin + Vector2i(x, y)
			_state.grid.occupy_cell(tile, building_id, instance_id, origin, footprint)
	INSTANCE.bus(owner_node).building_placed.emit(building_id, origin, footprint, rotation)


# ── the sandbox's land (core/systems/plot_rules.gd) ─────────────────────────────

## The camp's plot ([] the whole camp).
func plot_rect() -> Array:
	return (_state.plot.get("rect", []) as Array) if _state.plot is Dictionary else []


func set_plot(rect: Array) -> void:
	_state.plot = {"rect": rect.duplicate(), "bought": 0} if not rect.is_empty() else {}
	INSTANCE.bus(owner_node).plot_changed.emit()


## The strip along `side` bought (its price paid): false when there is none or no money.
func buy_plot_strip(side: String) -> bool:
	var grid: Vector2i = _state.grid.get_grid_size()
	var rect := plot_rect()
	if rect.is_empty() or PLOT.strip(rect, grid, side).size == Vector2i.ZERO:
		return false
	var bought := int(_state.plot.get("bought", 0))
	var cost := PLOT.price(bought)
	if not spend_money(cost):
		return false
	note_camp("invest", cost)
	var grown := PLOT.grow(rect, grid, side)
	_state.plot = {"rect": grown, "bought": bought + 1} if not grown.is_empty() else {}
	INSTANCE.bus(owner_node).plot_changed.emit()
	return true


# ── a camp's goals and score (core/systems/goal_rules.gd) ──────────────────────

func _goals() -> Dictionary:
	if not (_state.goals is Dictionary):
		_state.goals = {}
	for k in ["chosen", "done", "peak", "safe", "safe_best"]:
		if not _state.goals.has(k):
			_state.goals[k] = [] if k == "chosen" else ({} if k == "done" else 0)
	return _state.goals


## The goals a camp is made with (one to three of goal_rules.GOALS).
func set_goals(ids: Array) -> void:
	_state.goals = {}
	_goals()["chosen"] = GOAL_RULES.chosen(ids)


## The most guests at once so far.
func goals_note(peak: int) -> void:
	var g := _goals()
	g["peak"] = maxi(int(g["peak"]), peak)


## A night over: one more in a row without a lost guest, or the count from nought again.
func goals_night(lost_one: bool) -> void:
	var g := _goals()
	g["safe"] = 0 if lost_one else int(g["safe"]) + 1
	g["safe_best"] = maxi(int(g["safe_best"]), int(g["safe"]))


## Goal `id` met on `day` (false when it was met before).
func goal_done(id: String, day: int) -> bool:
	var g := _goals()
	if (g["done"] as Dictionary).has(id):
		return false
	g["done"][id] = day
	INSTANCE.bus(owner_node).state_changed.emit({"goals": id})
	return true


# ── a sandbox camp's offer of the week (core/systems/offer_rules.gd) ───────────

## The weeks that have had theirs: week (as text) -> kind.
func offers_done() -> Dictionary:
	if not (_state.offers is Dictionary):
		_state.offers = {}
	if not (_state.offers.get("done", null) is Dictionary):
		_state.offers["done"] = {}
	return _state.offers["done"]


## Week `week`'s offer sent.
func offer_done(week: int, kind: String) -> void:
	offers_done()[str(week)] = kind
	INSTANCE.bus(owner_node).state_changed.emit({"offers": kind})


# ── developer mode (scripts/dev/) ───────────────────────────────────────────────

## `n` more people ask for work today and every day after (the boss's hiring, the staffroom's,
## the places'): business_rules.asking.
func dev_asking(n: int) -> void:
	var b := _biz()
	b["dev_asking"] = clampi(int(b.get("dev_asking", 0)) + n, 0, 30)
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "dev_asking"})


# ── a sandbox camp's sponsors (core/systems/sponsor_rules.gd) ──────────────────

## The sponsors' books (state.offers["sponsors"]), every part there.
func sponsor_books() -> Dictionary:
	if not (_state.offers is Dictionary):
		_state.offers = {}
	var b := SPONSOR_RULES.books(_state.offers)
	_state.offers["sponsors"] = b
	return b


## A sponsor's offer accepted on `day`: its billboard is in Builder 98 now. False when that sponsor
## has a deal already.
func sponsor_deal(id: String, day: int) -> bool:
	var b := sponsor_books()
	for d in b["deals"]:
		if str((d as Dictionary).get("id", "")) == id:
			return false
	(b["deals"] as Array).append({"id": id, "day": day, "board": ""})
	INSTANCE.bus(owner_node).state_changed.emit({"sponsors": id})
	return true


## The billboards standing (their keys): deals given boards, deals whose board is gone ended.
func sponsor_boards(keys: Array) -> void:
	if SPONSOR_RULES.reconcile(sponsor_books(), keys):
		INSTANCE.bus(owner_node).state_changed.emit({"sponsors": "boards"})


## A party of `heads` saw the board at `key` on `day`.
func sponsor_seen(key: String, party: int, day: int, heads: int) -> void:
	SPONSOR_RULES.see(sponsor_books(), key, party, day, heads)


## Monday `day`: every standing board's week paid into the till; [sponsor, key, views, dollars] each.
func sponsor_week(day: int) -> Array:
	var paid := SPONSOR_RULES.week(sponsor_books(), day)
	var total := 0
	for p in paid:
		total += int(p[3])
	if total > 0:
		add_money(total)
		note_camp("sponsor", total)
	return paid


# ── building takes time (core/systems/construction_rules.gd) ────────────────────

## A building ordered in Builder 98 that takes the workers `hours`: paid now, its cells a
## site ("site") until the work is done (finish_site); GameState.sites keeps what it will be.
func place_site(building_id: String, origin: Vector2i, footprint: Vector2i, rotation: int, hours: float) -> bool:
	var cost = _get_building_cost(building_id)
	if _state.money < cost:
		return false
	for y in range(footprint.y):
		for x in range(footprint.x):
			if not _state.grid.is_cell_free(origin + Vector2i(x, y)):
				return false
	_state.money -= cost
	note_camp("invest", int(cost))
	_state.sites[CONSTRUCTION.key(origin)] = {"type": building_id, "rot": rotation, "fp": [footprint.x, footprint.y], "total": hours, "left": hours}
	_occupy(CONSTRUCTION.TYPE, origin, footprint, rotation)
	INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	return true


## The workers' `hours` on every site; the keys ("x:y") of those whose work is now done.
func site_work(hours: float) -> Array:
	var done: Array = []
	if hours <= 0.0:
		return done
	for k in _state.sites:
		var s: Dictionary = _state.sites[k]
		s["left"] = maxf(0.0, float(s.get("left", 0.0)) - hours)
		if float(s["left"]) <= 0.0:
			done.append(k)
	return done


## The site at `origin` done: the building itself stands there (paid for with the order).
func finish_site(origin: Vector2i) -> bool:
	var k := CONSTRUCTION.key(origin)
	var s: Dictionary = _state.sites.get(k, {})
	if s.is_empty():
		return false
	# Off the books first: taken down, a site with no entry gives nothing back.
	_state.sites.erase(k)
	var fp_a: Array = s.get("fp", [1, 1])
	var fp := Vector2i(int(fp_a[0]), int(fp_a[1]))
	if str(_state.grid.get_cell_data(origin).get("type", "")) == CONSTRUCTION.TYPE:
		remove_building(origin)
	var type := str(s.get("type", ""))
	var rot := int(s.get("rot", 0))
	_occupy(type, origin, fp, rot)
	INSTANCE.bus(owner_node).site_finished.emit(type, origin, rot)
	return true


## An upgrade in place (tent_1 -> tent_2, cabin_1 -> cabin_2): same footprint, same
## instance, new type. Money is handled by the upgrade menu.
func retype_building(origin: Vector2i, new_type: String) -> bool:
	var data: Dictionary = _state.grid.get_cell_data(origin)
	if data.is_empty():
		return false
	var instance_id := str(data.get("id", ""))
	var root = data.get("root_coord", origin)
	var changed := false
	for c in _state.grid.cells:
		var cell_data: Dictionary = _state.grid.cells[c]
		var same: bool = (str(cell_data.get("id", "")) == instance_id) if instance_id != "" else (cell_data.get("root_coord", c) == root)
		if same:
			cell_data["type"] = new_type
			_state.grid.cells[c] = cell_data
			changed = true
	return changed


func remove_building(cell: Vector2i) -> bool:
	if _state.grid.is_cell_free(cell):
		return _remove_visual_tree(cell)
		
	var data = _state.grid.get_cell_data(cell)
	var instance_id = str(data.get("id", ""))
	var root = data.get("root_coord", cell)
	var type = data.get("type", "")
	
	var refund = _get_building_refund(type)
	# A site taken down before it was done: what it was to be is paid back as that would be.
	if str(type) == CONSTRUCTION.TYPE and root is Vector2i:
		var site: Dictionary = _state.sites.get(CONSTRUCTION.key(root), {})
		if not site.is_empty():
			refund = _get_building_refund(str(site.get("type", "")))
			_state.sites.erase(CONSTRUCTION.key(root))

	# GridModel has no instance_id -> cells reverse index, so sweep the whole grid to
	# collect every cell of this footprint. Fine at 20x20; add an index if the map grows.
	var cells_to_clear: Array = []
	for c in _state.grid.cells:
		var cell_data = _state.grid.cells[c] as Dictionary
		if instance_id != "":
			if str(cell_data.get("id", "")) == instance_id:
				cells_to_clear.append(c)
		else:
			# Legacy fallback for pre-refactor data that may miss instance IDs.
			if cell_data.get("root_coord", c) == root and str(cell_data.get("type", "")) == str(type):
				cells_to_clear.append(c)
			
	for c in cells_to_clear:
		_state.grid.free_cell(c)
	# (Its trouble goes with it: the night's job on a lamp bulldozed, its plate and mark, stayed
	# for good, over the checklist's.)
	if root is Vector2i:
		_state.failures.erase("%d:%d" % [root.x, root.y])
		
	_state.money += refund
	
	# Notify
	INSTANCE.bus(owner_node).building_removed.emit(root)
	INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	
	return true


func maintenance_shift(amount: float) -> bool:
	# Costs money, raises maintenance on every building by `amount` (capped at 1.0).
	var unique_buildings_count = 0 
	var visited_ids = {}
	
	# Count unique buildings for cost
	for coord in _state.grid.cells:
		var data = _state.grid.cells[coord]
		var id = data.get("id", "")
		if id != "" and not visited_ids.has(id):
			visited_ids[id] = true
			unique_buildings_count += 1
			
	if unique_buildings_count == 0:
		return false
		
	var cost_per_building = 20 # Arbitrary simple cost for now
	var total_cost = unique_buildings_count * cost_per_building
	
	if _state.money < total_cost:
		return false
		
	_state.money -= total_cost
	note_camp("repairs", int(total_cost))
	
	# Apply maintenance to ALL cells (simplifies lookup)
	for coord in _state.grid.cells:
		var data = _state.grid.cells[coord] as Dictionary
		if data.has("maintenance"):
			var current = float(data.get("maintenance", 1.0))
			data["maintenance"] = min(1.0, current + amount)
			_state.grid.cells[coord] = data
			
	INSTANCE.bus(owner_node).state_changed.emit({"maintenance" : "shifted"})
	INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	
	return true

## The fear the camp has worked up to tonight (core/systems/night_swell.gd).
func set_night_swell(value: float) -> void:
	_state.night_swell = clampf(value, 0.0, 1.0)


## The camp's own day in money, beside the places' (Richard 8. 11.: "some stats of profit and
## costs"): "lodging" (what the guests pay), "facilities" (the flat earnings), "power",
## "repairs", "ads", "invest" (what is put into the camp: buildings, upgrades, gear,
## licences). The other warden's goes to the host's book. Read by business_rules.camp_day.
func note_camp(what: String, amount: int) -> void:
	if amount == 0:
		return
	var b := _biz()
	var camp: Dictionary = b.get("camp", {}) if b.get("camp", {}) is Dictionary else {}
	var today: Dictionary = camp.get("today", {}) if camp.get("today", {}) is Dictionary else {}
	today[what] = int(today.get(what, 0)) + amount
	camp["today"] = today
	b["camp"] = camp
	_biz_tell("camp", [what, amount])


func spend_money(amount: int) -> bool:
	if _state.money < amount:
		return false
	_state.money -= amount
	INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	return true


func add_money(amount: int) -> void:
	_state.money += amount
	INSTANCE.bus(owner_node).money_changed.emit(_state.money)


# ── the businesses (core/systems/business_rules.gd) ──────────────────────────

const BIZ_RULES := preload("res://core/systems/business_rules.gd")


func _biz() -> Dictionary:
	if not (_state.biz is Dictionary) or _state.biz.is_empty():
		_state.biz = {"sites": {}, "orders": [], "licences": []}
	for k in ["sites", "orders", "licences"]:
		if not _state.biz.has(k):
			_state.biz[k] = {} if k == "sites" else []
	# The books' stamp: another camp's books, another stamp (saved with them), so what the
	# places keep in memory (the kitchen's pans, the shop's rack) goes with the camp.
	if int(_state.biz.get("stamp", 0)) == 0:
		_state.biz["stamp"] = 1 + randi() % 1000000000
	return _state.biz


## Co-op, the joining machine: every change to the businesses' books is told here too
## (main sends it to the host's camp, which keeps the books: kind, args). Money is not in
## it: that goes with the till.
var biz_remote: Callable


func _biz_tell(kind: String, args: Array) -> void:
	if biz_remote.is_valid():
		biz_remote.call(kind, args)


## The record of the business at `key` ("x:y"); made, shelves stocked, the first time. An
## older save's record gets what it lacks (the lots dated today, its one hand as a person).
func biz_site(key: String, building_type: String) -> Dictionary:
	var sites: Dictionary = _biz()["sites"]
	var kind := BIZ_RULES.kind_of(building_type)
	# Another kind of place stands there now than the books knew: its own books.
	if sites.has(key) and kind != "" and str((sites[key] as Dictionary).get("kind", kind)) != kind:
		sites.erase(key)
	if not sites.has(key):
		if kind == "":
			return {}
		sites[key] = BIZ_RULES.new_site(kind, maxi(1, int(_state.day)))
	_biz_upgrade(sites[key])
	return sites[key]


## What an older record lacks (saves before 20. 10.).
func _biz_upgrade(site: Dictionary) -> void:
	# Books from before 24. 11. (the businesses step by step): what the place sold stays
	# bought, and an old pub keeps its games.
	if not site.has("menu_bought"):
		var k0 := str(site.get("kind", ""))
		site["menu_bought"] = BIZ_RULES.priced_lines(k0)
		if k0 == "pub":
			if not site.has("gear"):
				site["gear"] = []
			for g in BIZ_RULES.PUB_GAMES:
				if not (site["gear"] as Array).has(g):
					(site["gear"] as Array).append(g)
	if site.has("crew") and site.has("lots"):
		return
	var kind := str(site.get("kind", ""))
	var day := maxi(1, int(_state.day))
	if not site.has("lots"):
		var lots := {}
		for g in (site.get("stock", {}) as Dictionary):
			var n := int(site["stock"][g])
			lots[g] = [[n, day]] if n > 0 else []
		site["lots"] = lots
	for k in ["spoiled", "shift"]:
		if not site.has(k):
			site[k] = {} if k == "spoiled" else BIZ_RULES.empty_shift()
	# (Nothing goes off any more, the user 7. 11.: an old save's left-overs are just gone.)
	site["spoiled"] = {}
	for k in ["gear", "crew"]:
		if not site.has(k):
			site[k] = []
	if not site.has("late"):
		site["late"] = false
	# The one hand of the old books: a person at the front job, by day.
	if bool(site.get("staff", false)) and (site["crew"] as Array).is_empty():
		var name := str(site.get("staff_name", ""))
		var slug := ""
		for s in BIZ_RULES.PEOPLE:
			if str(BIZ_RULES.PEOPLE[s]["name"]) == name:
				slug = str(s)
		if slug != "":
			var p := BIZ_RULES.person(slug, kind)
			p["role"] = BIZ_RULES.front(kind)
			p["shift"] = "day"
			# (At work already: "since" is the day a hand starts, 4. 11.)
			p["since"] = mini(int(site.get("since_day", day)), day)
			site["crew"].append(p)
	for k in ["waste", "short"]:
		for d in ["today", "yesterday"]:
			if site.get(d, {}) is Dictionary and not (site[d] as Dictionary).has(k):
				site[d][k] = 0


## Sites whose building is gone go with it (their orders too, refunded).
## The warehouses' racks (biz["stores"]: the building's key -> {"racks": [a place's key or ""]}):
## rack `i` of `store` given to the place `site_key` ("" to none). Every place's racks counted
## again ("store_racks": business_rules.cap_of).
func biz_set_rack(store: String, i: int, site_key: String) -> void:
	var b := _biz()
	var stores: Dictionary = b.get("stores", {})
	var st: Dictionary = stores.get(store, {})
	var racks: Array = st.get("racks", [])
	while racks.size() < BIZ_RULES.STORE_RACKS:
		racks.append("")
	if i < 0 or i >= racks.size():
		return
	racks[i] = site_key
	st["racks"] = racks
	stores[store] = st
	b["stores"] = stores
	_count_store_racks()
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "racks"})
	_biz_tell("rack", [store, i, site_key])


## The warehouses standing now (their keys): the others' racks go.
func biz_store_prune(live: Array) -> void:
	var b := _biz()
	var stores: Dictionary = b.get("stores", {})
	var gone := false
	for k in stores.keys():
		if not live.has(k):
			stores.erase(k)
			gone = true
	b["stores"] = stores
	if gone:
		_count_store_racks()


## The racks of a warehouse ([a place's key or ""], STORE_RACKS of them).
func biz_store_racks(store: String) -> Array:
	var st: Dictionary = (_biz().get("stores", {}) as Dictionary).get(store, {})
	var racks: Array = (st.get("racks", []) as Array).duplicate()
	while racks.size() < BIZ_RULES.STORE_RACKS:
		racks.append("")
	return racks


func _count_store_racks() -> void:
	var b := _biz()
	var sites: Dictionary = b["sites"]
	for k in sites:
		(sites[k] as Dictionary)["store_racks"] = 0
	for s in (b.get("stores", {}) as Dictionary).values():
		for k in (s as Dictionary).get("racks", []):
			if sites.has(str(k)):
				sites[str(k)]["store_racks"] = int(sites[str(k)].get("store_racks", 0)) + 1


## A guest the night took (main._claim_turned_guests -> guest_manager.vanish_guest): kept on the
## camp's record for whoever asks after them.
func note_lost_guest(guest: Dictionary, day: int) -> void:
	_state.lost_guests.append({"name": str(guest.get("name", "")), "day": day, "archetype": str(guest.get("archetype", "")), "party": int(guest.get("party_size", 1))})
	INSTANCE.bus(owner_node).state_changed.emit({"lost_guests": _state.lost_guests.size()})


func biz_prune(live_keys: Array) -> void:
	var b := _biz()
	for key in (b["sites"] as Dictionary).keys():
		if not live_keys.has(key):
			b["sites"].erase(key)
	_count_store_racks()
	var keep: Array = []
	for o in b["orders"]:
		if live_keys.has(str(o.get("key", ""))):
			keep.append(o)
		else:
			add_money(int(o.get("cost", 0)))
	b["orders"] = keep


## Takes goods off the shelf for a sale (the oldest first); false (nothing taken) when
## there is not enough.
func biz_take(key: String, needs: Dictionary) -> bool:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty() or not BIZ_RULES.can_take(site["stock"], needs):
		return false
	_biz_upgrade(site)
	var cost := 0.0
	var used: Dictionary = site["today"].get("used", {}) if site["today"].get("used", {}) is Dictionary else {}
	for g in needs:
		site["stock"][g] = int(site["stock"].get(g, 0)) - int(needs[g])
		site["lots"][g] = BIZ_RULES.lots_take(site["lots"].get(g, []), int(needs[g]))
		cost += BIZ_RULES.unit_cost(str(site["kind"]), str(g)) * int(needs[g])
		used[g] = int(used.get(g, 0)) + int(needs[g])
	site["today"]["used"] = used
	# What the goods cost off the van, for the Z report.
	site["today"]["cost"] = float(site["today"].get("cost", 0.0)) + cost
	if site.get("shift", {}) is Dictionary:
		site["shift"]["cost"] = float(site["shift"].get("cost", 0.0)) + cost
	_biz_tell("take", [key, needs])
	return true


## A sale rung up: the money is the camp's, the day's books count it.
func biz_sale(key: String, amount: int, units: int, by_hand: bool, credit := true) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	var day: Dictionary = site["today"]
	day["sold"] = int(day["sold"]) + units
	day["takings"] = int(day["takings"]) + amount
	if by_hand:
		day["by_hand"] = int(day["by_hand"]) + 1
	if amount > 0 and credit:
		add_money(amount)
	_biz_tell("sale", [key, amount, units, by_hand])


## The bistro's kitchen as it stands (scripts/bistro/kitchen.gd: the trays, the pot, the
## plates), kept with the books for the save. The host's: the other machine's kitchen
## follows its own ops.
func biz_kitchen(key: String, data: Dictionary) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if not site.is_empty():
		site["kitchen"] = data.duplicate(true)


## The pub's tap as it stands (scripts/pub/taproom.gd: the keg on the line, the gas, the
## mugs), kept with the books for the save. The host's: the other machines follow its ops.
func biz_tap(key: String, data: Dictionary) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if not site.is_empty():
		site["tap"] = data.duplicate(true)


## A place's own record of something it keeps (the corn stand's pot, the Jednota's
## shelves and queue), with the books for the save.
func biz_keep(key: String, what: String, data) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if not site.is_empty():
		site[what] = data.duplicate(true) if (data is Dictionary or data is Array) else data


## Somebody went away unserved (out of stock, or nobody behind the counter).
func biz_lost(key: String) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if not site.is_empty():
		site["today"]["lost"] = int(site["today"]["lost"]) + 1
		if site.get("shift", {}) is Dictionary and not (site["shift"] as Dictionary).is_empty():
			site["shift"]["lost"] = int(site["shift"].get("lost", 0)) + 1
		_biz_tell("lost", [key])


## The van's fee for an order on the van of `due_day`: nothing when that van carries an
## order already (one van, one fee: the user 4. 11., "merge them all into one delivery").
func van_fee(due_day: int) -> int:
	for o in _biz()["orders"]:
		if int((o as Dictionary).get("due_day", 0)) == due_day:
			return 0
	return BIZ_RULES.DELIVERY_FEE


## An order for the van (goods: {good: packs}), paid now, delivered on `due_day`.
func biz_order(key: String, order: Dictionary, due_day: int) -> bool:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return false
	var clean := {}
	for g in order:
		if int(order[g]) > 0:
			clean[g] = int(order[g])
	if clean.is_empty():
		return false
	var fee_one := van_fee(due_day)
	var cost := BIZ_RULES.goods_cost(str(site["kind"]), clean) + fee_one
	if not spend_money(cost):
		return false
	site["today"]["van"] = int(site["today"].get("van", 0)) + fee_one
	_biz()["orders"].append({"key": key, "goods": clean, "cost": cost, "due_day": due_day})
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "ordered"})
	_biz_tell("order", [key, clean, cost, due_day])
	return true


## One order for every place at once (the office PC's program): {key: {good: packs}}, one
## van and one fee for the lot. False (nothing ordered) when the camp cannot pay it.
func biz_order_all(orders: Dictionary, due_day: int) -> bool:
	var lines: Array = []
	var total := 0
	for key in orders:
		var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
		if site.is_empty():
			continue
		var clean := {}
		for g in (orders[key] as Dictionary):
			if int(orders[key][g]) > 0:
				clean[g] = int(orders[key][g])
		if clean.is_empty():
			continue
		var cost := BIZ_RULES.goods_cost(str(site["kind"]), clean)
		lines.append([str(key), clean, cost])
		total += cost
	if lines.is_empty():
		return false
	var fee := van_fee(due_day)
	total += fee
	if not spend_money(total):
		return false
	# The van's fee goes on the first line (one van).
	lines[0][2] = int(lines[0][2]) + fee
	var first: Dictionary = (_biz()["sites"] as Dictionary).get(str(lines[0][0]), {})
	if not first.is_empty():
		first["today"]["van"] = int(first["today"].get("van", 0)) + fee
	for l in lines:
		_biz()["orders"].append({"key": str(l[0]), "goods": l[1], "cost": int(l[2]), "due_day": due_day})
		_biz_tell("order", [str(l[0]), l[1], int(l[2]), due_day])
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "ordered"})
	return true


## Co-op, the host: an order the other warden paid for at their end (the money came with
## their till).
func biz_add_order(key: String, goods: Dictionary, cost: int, due_day: int) -> void:
	if not (_biz()["sites"] as Dictionary).has(key):
		return
	_biz()["orders"].append({"key": key, "goods": goods, "cost": cost, "due_day": due_day})
	# (The other warden's order: what is over the goods is the van's fee.)
	var site: Dictionary = _biz()["sites"][key]
	var fee := cost - BIZ_RULES.goods_cost(str(site["kind"]), goods)
	if fee > 0:
		site["today"]["van"] = int(site["today"].get("van", 0)) + fee
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "ordered"})


## The van is unloaded: every order due by `day` goes on its shelves, a lot dated today.
## Returns how many.
func biz_receive(day: int) -> int:
	var b := _biz()
	var keep: Array = []
	var n := 0
	for o in b["orders"]:
		if int(o.get("due_day", 0)) > day:
			keep.append(o)
			continue
		var site: Dictionary = (b["sites"] as Dictionary).get(str(o.get("key", "")), {})
		if site.is_empty():
			continue
		_stock(site, o["goods"], day)
		n += 1
	b["orders"] = keep
	if n > 0:
		INSTANCE.bus(owner_node).state_changed.emit({"biz": "delivered"})
	return n


## Packs of goods ({good: packs}) onto a place's shelves as a lot dated `day`, as much as
## the shelves take.
func _stock(site: Dictionary, goods: Dictionary, day: int) -> void:
	_biz_upgrade(site)
	var kind := str(site["kind"])
	var g_all: Dictionary = BIZ_RULES.goods(kind)
	for g in goods:
		var pack := int((g_all.get(g, {}) as Dictionary).get("pack", 1))
		var cap := BIZ_RULES.cap_of(kind, str(g), site)
		var before := int(site["stock"].get(g, 0))
		var after := mini(cap, before + pack * int(goods[g]))
		site["stock"][g] = after
		if after > before:
			var lots: Array = site["lots"].get(g, [])
			lots.append([after - before, day])
			site["lots"][g] = lots


# ── the van's boxes (docs/businesses.md, Rozhodnutí 25. 11., kolo 2) ─────────────

## The wholesaler's van unloaded on the pallet by the barrier („Krabice u závory“): every
## order due by `day` is a box for its place in biz["boxes"] ({id, key, goods, by: who
## carries it, "" nobody}); its goods are on the shelves only once it is carried in
## (biz_box_in). Returns how many boxes.
func biz_unload(day: int) -> int:
	var b := _biz()
	var keep: Array = []
	var boxes: Array = b.get("boxes", [])
	var n := 0
	for o in b["orders"]:
		if int(o.get("due_day", 0)) > day:
			keep.append(o)
			continue
		if not (b["sites"] as Dictionary).has(str(o.get("key", ""))):
			continue
		var id := int(b.get("box_next", 1))
		b["box_next"] = id + 1
		boxes.append({"id": id, "key": str(o["key"]), "goods": (o["goods"] as Dictionary).duplicate(), "by": ""})
		n += 1
	b["orders"] = keep
	b["boxes"] = boxes
	if n > 0:
		INSTANCE.bus(owner_node).state_changed.emit({"biz": "unloaded"})
	return n


func biz_boxes() -> Array:
	return _biz().get("boxes", [])


## Box `id` taken up by `by` (a warden "p<peer>", a place's hand "s<slug>", from the game
## hour `t0` (absolute) when it is a hand's fetch: hands_commute draws the walk from it); ""
## puts it back on the pallet. False when somebody else has it already.
func biz_box_carry(id: int, by: String, t0 := -1.0) -> bool:
	for bx in biz_boxes():
		if int(bx["id"]) != id:
			continue
		if by != "" and str(bx.get("by", "")) != "" and str(bx["by"]) != by:
			return false
		bx["by"] = by
		if t0 >= 0.0:
			bx["t0"] = t0
			bx.erase("at")
		else:
			bx.erase("t0")
		_biz_tell("box_carry", [id, by, t0])
		INSTANCE.bus(owner_node).state_changed.emit({"biz": "box"})
		return true
	return false


## Box `id` set down by whoever had it: at `at` (lying there to be picked up), or back on the
## pallet (`on_pallet`).
func biz_box_down(id: int, at: Vector3, on_pallet := false) -> bool:
	for bx in biz_boxes():
		if int(bx["id"]) != id:
			continue
		bx["by"] = ""
		if on_pallet:
			bx.erase("at")
		else:
			bx["at"] = [at.x, at.y, at.z]
		_biz_tell("box_down", [id, at, on_pallet])
		INSTANCE.bus(owner_node).state_changed.emit({"biz": "box"})
		return true
	return false


## Box `id` carried into its place: its goods on the shelves (a lot of today's).
func biz_box_in(id: int) -> bool:
	var boxes := biz_boxes()
	for i in boxes.size():
		var bx: Dictionary = boxes[i]
		if int(bx["id"]) != id:
			continue
		var site: Dictionary = (_biz()["sites"] as Dictionary).get(str(bx["key"]), {})
		if not site.is_empty():
			_stock(site, bx["goods"], maxi(1, int(_state.day)))
		boxes.remove_at(i)
		_biz_tell("box_in", [id])
		INSTANCE.bus(owner_node).state_changed.emit({"biz": "delivered"})
		return true
	return false


## Goods that came with no order and no bill (the bistro cellar's machine): onto the shelf
## as a lot of today's, as much as the shelf takes. The books do not say from where.
func biz_gift(key: String, goods: Dictionary) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	_biz_upgrade(site)
	var kind := str(site["kind"])
	var day := maxi(1, int(_state.day))
	for g in goods:
		var before := int(site["stock"].get(g, 0))
		var after := mini(BIZ_RULES.cap_of(kind, str(g), site), before + int(goods[g]))
		if after <= before:
			continue
		site["stock"][g] = after
		var lots: Array = site["lots"].get(g, [])
		lots.append([after - before, day])
		site["lots"][g] = lots
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "gift"})
	_biz_tell("gift", [key, goods])


## The van went away without anybody signing: what was due comes a day later.
func biz_postpone(day: int) -> void:
	for o in _biz()["orders"]:
		if int(o.get("due_day", 0)) <= day:
			o["due_day"] = day + 1


## Goods thrown out whole from the shelf (a box dropped): off the stock, the oldest first,
## the books count them as waste. Returns the units.
func biz_waste(key: String, goods: Dictionary) -> int:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return 0
	_biz_upgrade(site)
	var n := 0
	for g in goods:
		var k := mini(int(goods[g]), int(site["stock"].get(g, 0)))
		if k <= 0:
			continue
		site["stock"][g] = int(site["stock"].get(g, 0)) - k
		site["lots"][g] = BIZ_RULES.lots_take(site["lots"].get(g, []), k)
		n += k
	if n <= 0:
		return 0
	site["today"]["waste"] = int(site["today"].get("waste", 0)) + n
	site["shift"]["waste"] = int(site["shift"].get("waste", 0)) + n
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "binned"})
	_biz_tell("waste", [key, goods])
	return n


## Gear for a place (the only progression), paid now.
func biz_buy_gear(key: String, id: String) -> bool:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return false
	_biz_upgrade(site)
	var g: Dictionary = BIZ_RULES.gear_list(str(site["kind"])).get(id, {})
	if g.is_empty() or (site["gear"] as Array).has(id):
		return false
	# Some come only after another (the bowling's Brnoswick after its Stavomat).
	var needs := str(g.get("needs", ""))
	if needs != "" and not (site["gear"] as Array).has(needs):
		return false
	if not spend_money(int(g["price"])):
		return false
	var tot: Dictionary = site.get("total", {}) if site.get("total", {}) is Dictionary else {}
	tot["gear"] = int(tot.get("gear", 0)) + int(g["price"])
	site["total"] = tot
	note_camp("invest", int(g["price"]))
	site["gear"].append(id)
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "gear"})
	_biz_tell("gear", [key, id])
	return true


## Co-op, the host: gear the other warden paid for at their end.
func biz_add_gear(key: String, id: String) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	_biz_upgrade(site)
	if not (site["gear"] as Array).has(id):
		site["gear"].append(id)
		INSTANCE.bus(owner_node).state_changed.emit({"biz": "gear"})


## Takes a person on (one of the day's applicants: BusinessRules.person) for a job and a
## shift ("day" or "late").
func biz_hire(key: String, person: Dictionary, day: int) -> bool:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty() or person.is_empty():
		return false
	_biz_upgrade(site)
	for p in site["crew"]:
		if str(p.get("slug", "")) == str(person.get("slug", "")):
			return false
	var p2 := person.duplicate(true)
	p2["since"] = day
	if not p2.has("role"):
		p2["role"] = _free_role(site)
	if not p2.has("shift"):
		p2["shift"] = "day"
	site["crew"].append(p2)
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "hired"})
	_biz_tell("hire", [key, p2, day])
	return true


## The first job nobody has (the front first), or the front again.
func _free_role(site: Dictionary) -> String:
	var taken := {}
	for p in site["crew"]:
		taken["%s/%s" % [str(p.get("role", "")), str(p.get("shift", "day"))]] = true
	for r in BIZ_RULES.ROLES.get(str(site["kind"]), []):
		if not taken.has("%s/day" % str(r[0])):
			return str(r[0])
	return BIZ_RULES.front(str(site["kind"]))


## Lets a person go (by their slug; "" the last taken on).
func biz_fire(key: String, slug := "") -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	_biz_upgrade(site)
	var crew: Array = site["crew"]
	for i in range(crew.size() - 1, -1, -1):
		if slug == "" or str(crew[i].get("slug", "")) == slug:
			crew.remove_at(i)
			break
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "fired"})
	_biz_tell("fire", [key, slug])


## A person's job and shift.
func biz_set_job(key: String, slug: String, role: String, shift: String) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	_biz_upgrade(site)
	for p in site["crew"]:
		if str(p.get("slug", "")) == slug:
			p["role"] = role
			p["shift"] = shift
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "job"})
	_biz_tell("job", [key, slug, role, shift])


## A crew member's record changed by the running side (absent today, owed, the photo of
## the one whose face will not hold still): `fields` merged in.
func biz_crew_note(key: String, slug: String, fields: Dictionary) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	for p in site.get("crew", []):
		if str(p.get("slug", "")) == slug:
			for f in fields:
				p[f] = fields[f]


## The place open in the evening (after 20:00, till 23:00) or not.
func biz_set_late(key: String, on: bool) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	var was := bool(site.get("late", false))
	site["late"] = on
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "late"})
	if on and not was:
		INSTANCE.bus(owner_node).biz_news.emit(key, "late")
	_biz_tell("late", [key, on])


## The pub's switch is on the wall of this building. Another pub may
## have it on. The host's books carry the setting to the other wardens.
func biz_set_pub_light(key: String, on: bool) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.get("kind") != "pub":
		return
	if on:
		site.erase("lights_off")
	else:
		site["lights_off"] = true
	_biz_tell("pub_light", [key, on])


## Only the host charges for this camp-wide extension. Simultaneous requests
## see the same purchase and cannot charge a second till.
func biz_buy_autorestock() -> bool:
	var b := _biz()
	if bool(b.get("autorestock", false)):
		return true
	if not biz_has_licence("boss") or _state.money < BIZ_RULES.AUTORESTOCK_PRICE:
		return false
	if biz_remote.is_valid():
		_biz_tell("restock_buy", [true])
		return true
	if not spend_money(BIZ_RULES.AUTORESTOCK_PRICE):
		return false
	b["autorestock"] = true
	note_camp("invest", BIZ_RULES.AUTORESTOCK_PRICE)
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "autorestock"})
	return true


func biz_set_restock(key: String, on: bool) -> void:
	var b := _biz()
	var site: Dictionary = b["sites"].get(key, {})
	if site.is_empty() or not bool(b.get("autorestock", false)):
		return
	if on:
		site.erase("restock_paused")
	else:
		site["restock_paused"] = true
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "autorestock"})
	_biz_tell("restock_set", [key, on])


## A line put on the menu for good (business_rules.MENU's price; 24. 11. "od základu"): the
## money, the place's books, the stations it opens. False when it cannot be had.
func biz_buy_menu(key: String, item: String) -> bool:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return false
	var kind := str(site["kind"])
	var price := BIZ_RULES.menu_price(kind, item)
	if price <= 0 or BIZ_RULES.menu_owned(kind, site, item):
		return false
	var needs := BIZ_RULES.menu_needs(kind, item)
	if needs != "" and not BIZ_RULES.menu_owned(kind, site, needs):
		return false
	if not spend_money(price):
		return false
	var tot: Dictionary = site.get("total", {}) if site.get("total", {}) is Dictionary else {}
	tot["gear"] = int(tot.get("gear", 0)) + price
	site["total"] = tot
	note_camp("invest", price)
	biz_add_menu(key, item)
	_biz_tell("menu_buy", [key, item])
	return true


## The same line had, as another warden's machine bought it (no money here: theirs paid).
func biz_add_menu(key: String, item: String) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	var bought: Array = (site.get("menu_bought", []) as Array).duplicate()
	var sw := BIZ_RULES.menu_switch(str(site["kind"]), item)
	if not bought.has(sw):
		bought.append(sw)
	site["menu_bought"] = bought
	# (Bought means on: a line bought and still ticked off would be money for nothing.)
	(site.get("menu_off", []) as Array).erase(sw)
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "menu"})
	INSTANCE.bus(owner_node).biz_news.emit(key, "menu:" + sw)


## The books' MENU page: `item` on or off the menu (business_rules.MENU; the place's own
## item never goes off). The guests order only what is on.
func biz_set_menu(key: String, item: String, on: bool) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	var off: Array = (site.get("menu_off", []) as Array).duplicate()
	off.erase(item)
	if not on:
		off.append(item)
	site["menu_off"] = off
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "menu"})
	_biz_tell("menu", [key, item, on])


## Who covers the front job now (business_runtime works it out each second): `staff`
## true when somebody does (the place serves without you), and their name.
func biz_staffed(key: String, on: bool, name: String) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	site["staff"] = on
	site["staff_name"] = name


## An order rung out (Papa's): its score into this shift's tally. rec: {score, tip,
## what (the dish), who (the guest), hand (a hand served it)}.
func biz_score(key: String, rec: Dictionary) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	_biz_upgrade(site)
	var sh: Dictionary = site["shift"]
	sh["orders"] = int(sh.get("orders", 0)) + 1
	sh["score"] = int(sh.get("score", 0)) + int(rec.get("score", 0))
	sh["tips"] = int(sh.get("tips", 0)) + int(rec.get("tip", 0))
	sh["stars"] = int(sh.get("stars", 0)) + int(BIZ_RULES.reward(int(rec.get("score", 0)), 0)["stars"])
	if bool(rec.get("hand", false)):
		sh["by_hands"] = int(sh.get("by_hands", 0)) + 1
	var best: Dictionary = sh.get("best", {})
	if best.is_empty() or int(rec.get("score", 0)) > int(best.get("score", -1)):
		sh["best"] = rec.duplicate()
	var worst: Dictionary = sh.get("worst", {})
	if worst.is_empty() or int(rec.get("score", 0)) < int(worst.get("score", 101)):
		sh["worst"] = rec.duplicate()
	# The place's running average, for the books.
	site["all_orders"] = int(site.get("all_orders", 0)) + 1
	site["all_score"] = int(site.get("all_score", 0)) + int(rec.get("score", 0))
	_biz_tell("score", [key, rec])


## The shift ends: its tally becomes the Z report (wages and waste in it), a new one
## starts. Returns the report.
func biz_close_shift(key: String, wages: int, day: int, late: bool) -> Dictionary:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return {}
	_biz_upgrade(site)
	var z: Dictionary = (site["shift"] as Dictionary).duplicate(true)
	z["wages"] = wages
	z["day"] = day
	z["late"] = late
	z["takings"] = int(site["today"].get("takings", 0))
	z["kind"] = str(site["kind"])
	var grade := BIZ_RULES.day_grade(z)
	z["grade"] = str(grade["grade"])
	z["advice"] = str(grade["advice"])
	site["zreport"] = z
	site["zreport_read"] = false
	site["shift"] = BIZ_RULES.empty_shift()
	return z


## Somebody's hand in the till or on the shelf (a dishonest hand): money or goods short.
func biz_short(key: String, money: int, good := "", n := 0) -> void:
	var site: Dictionary = (_biz()["sites"] as Dictionary).get(key, {})
	if site.is_empty():
		return
	if money > 0:
		_state.money -= money
		site["today"]["short_money"] = int(site["today"].get("short_money", 0)) + money
		INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	if good != "" and n > 0 and int(site["stock"].get(good, 0)) >= n:
		site["stock"][good] = int(site["stock"][good]) - n
		site["lots"][good] = BIZ_RULES.lots_take(site["lots"].get(good, []), n)
	site["today"]["short"] = int(site["today"].get("short", 0)) + money + n


## Somebody who walked out over their pay, for the plate on the right: today only.
func _note_gone(p: Dictionary) -> void:
	var gone: Array = _biz().get("gone", [])
	gone.append({"slug": str(p.get("slug", "")), "name": str(p.get("name", "")), "day": int(_state.day)})
	_biz()["gone"] = gone.slice(maxi(0, gone.size() - 6))


## The day ends: the hands who came in are paid for their shift (a late one costs more);
## whoever the camp cannot pay is owed it, and after two days unpaid they leave. Today's
## books become yesterday's. Returns {wages, left: [names]}.
func biz_close_day(day := -1) -> Dictionary:
	var wages := 0
	var left: Array = []
	for key in (_biz()["sites"] as Dictionary).keys():
		var site: Dictionary = _biz()["sites"][key]
		_biz_upgrade(site)
		var crew: Array = site["crew"]
		var site_wages := 0
		for i in range(crew.size() - 1, -1, -1):
			var p: Dictionary = crew[i]
			# (Away, or taken on for a later day: no shift worked.)
			if day >= 0 and (int(p.get("absent", -1)) == day or int(p.get("since", 0)) > day):
				continue
			var due := BIZ_RULES.shift_pay(p) + int(p.get("owed", 0))
			if _state.money >= due:
				_state.money -= due
				wages += due
				site_wages += due
				p["owed"] = 0
				p["unpaid"] = 0
			else:
				p["owed"] = due
				p["unpaid"] = int(p.get("unpaid", 0)) + 1
				if int(p["unpaid"]) >= 2:
					left.append(str(p.get("name", "A hand")))
					_note_gone(p)
					crew.remove_at(i)
		# The last week, for the books and the office programs; the place's whole run.
		site["today"]["wages"] = site_wages
		var total: Dictionary = site.get("total", {}) if site.get("total", {}) is Dictionary else {}
		var closed := BIZ_RULES.day_money(site["today"])
		for k in closed:
			total[k] = int(total.get(k, 0)) + int(closed[k])
		total["days"] = int(total.get("days", 0)) + 1
		site["total"] = total
		var history: Array = site.get("history", [])
		history.append(site["today"])
		while history.size() > 7:
			history.pop_front()
		site["history"] = history
		site["yesterday"] = site["today"]
		site["today"] = BIZ_RULES.empty_day()
	# The staffroom's hands (staff_rules.gd): paid the same way, the day they came in.
	var st := _staff()
	var screw: Array = st["crew"]
	var staff_wages := 0
	for i in range(screw.size() - 1, -1, -1):
		var p: Dictionary = screw[i]
		if day >= 0 and (int(p.get("absent", -1)) == day or int(p.get("since", 0)) > day):
			continue
		var due := STAFF_RULES.wage_of(p) + int(p.get("owed", 0))
		if _state.money >= due:
			_state.money -= due
			wages += due
			staff_wages += due
			p["owed"] = 0
			p["unpaid"] = 0
		else:
			p["owed"] = due
			p["unpaid"] = int(p.get("unpaid", 0)) + 1
			if int(p["unpaid"]) >= 2:
				left.append(str(p.get("name", "A hand")))
				_note_gone(p)
				(st["act"] as Dictionary).erase(str(p.get("slug", "")))
				screw.remove_at(i)
	st["done_y"] = int(st.get("done_n", 0))
	st["done_n"] = 0
	if wages > 0:
		INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	# The camp's own day goes in its book (the places' went in theirs above).
	var camp: Dictionary = _biz().get("camp", {}) if _biz().get("camp", {}) is Dictionary else {}
	camp["staff_total"] = int(camp.get("staff_total", 0)) + staff_wages
	var cday: Dictionary = camp.get("today", {}) if camp.get("today", {}) is Dictionary else {}
	cday["staff_wages"] = staff_wages
	cday["cash"] = _state.money
	var chist: Array = camp.get("history", []) if camp.get("history", []) is Array else []
	chist.append(cday)
	while chist.size() > 7:
		chist.pop_front()
	camp["history"] = chist
	camp["today"] = {}
	_biz()["camp"] = camp
	return {"wages": wages, "left": left}


# ── the staffroom's hands (core/systems/staff_rules.gd) ─────────────────────────

const STAFF_RULES = preload("res://core/systems/staff_rules.gd")


## biz.staff, made the first time it is asked for.
func _staff() -> Dictionary:
	var b := _biz()
	if not (b.get("staff") is Dictionary):
		b["staff"] = {}
	var st: Dictionary = b["staff"]
	for k in ["crew", "log"]:
		if not (st.get(k) is Array):
			st[k] = []
	for k in ["gear", "act"]:
		if not (st.get(k) is Dictionary):
			st[k] = {}
	return st


func staff_state() -> Dictionary:
	return _staff()


## Takes a person on at the staffroom (one of today's applicants): not without a free
## locker. All jobs ticked on.
func staff_hire(person: Dictionary, day: int) -> bool:
	var st := _staff()
	if person.is_empty() or not STAFF_RULES.can_hire(st):
		return false
	for p in st["crew"]:
		if str(p.get("slug", "")) == str(person.get("slug", "")):
			return false
	var p2 := person.duplicate(true)
	p2["since"] = day
	if not (p2.get("jobs") is Dictionary):
		p2["jobs"] = STAFF_RULES.default_jobs()
	st["crew"].append(p2)
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "staff_hired"})
	_biz_tell("s_hire", [p2, day])
	return true


func staff_fire(slug: String) -> void:
	var st := _staff()
	var crew: Array = st["crew"]
	for i in range(crew.size() - 1, -1, -1):
		if str(crew[i].get("slug", "")) == slug:
			crew.remove_at(i)
	(st["act"] as Dictionary).erase(slug)
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "staff_fired"})
	_biz_tell("s_fire", [slug])


## A job of one hand ticked on or off.
func staff_set_job(slug: String, job: String, on: bool) -> void:
	for p in _staff()["crew"]:
		if str(p.get("slug", "")) == slug:
			if not (p.get("jobs") is Dictionary):
				p["jobs"] = STAFF_RULES.default_jobs()
			p["jobs"][job] = on
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "staff_job"})
	_biz_tell("s_job", [slug, job, on])


## One more locker or mattress for the boiler room, paid now.
func staff_buy_gear(id: String) -> bool:
	var st := _staff()
	var price := STAFF_RULES.gear_price(st, id)
	if price <= 0 or not spend_money(price):
		return false
	note_camp("invest", price)
	st["gear"][id] = STAFF_RULES.gear_count(st, id) + 1
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "staff_gear"})
	_biz_tell("s_gear", [id])
	return true


## Co-op, the host: what the other warden bought at their end (paid there).
func staff_add_gear(id: String) -> void:
	var st := _staff()
	if STAFF_RULES.gear_price(st, id) > 0:
		st["gear"][id] = STAFF_RULES.gear_count(st, id) + 1
		INSTANCE.bus(owner_node).state_changed.emit({"biz": "staff_gear"})


## Where a hand is and what they are at (the running side, on the machine that runs the
## camp; the other one draws it from the pulse).
func staff_act(slug: String, act: Dictionary) -> void:
	var st := _staff()
	if act.is_empty():
		(st["act"] as Dictionary).erase(slug)
	else:
		st["act"][slug] = act


## A line in the staffroom's day book (what was done, by whom, when).
func staff_log(text: String, minute: int) -> void:
	var st := _staff()
	var log: Array = st["log"]
	log.append({"day": int(_state.day), "t": minute, "text": text})
	while log.size() > 24:
		log.pop_front()
	st["done_n"] = int(st.get("done_n", 0)) + 1


## A hand's record changed by the running side (absent today, the bed they took).
func staff_note(slug: String, fields: Dictionary) -> void:
	for p in _staff()["crew"]:
		if str(p.get("slug", "")) == slug:
			for f in fields:
				p[f] = fields[f]


## A program for the office PC, bought on the web.
func biz_buy_licence(kind: String) -> bool:
	var b := _biz()
	if (b["licences"] as Array).has(kind):
		return true
	if not spend_money(BIZ_RULES.licence_price(kind)):
		return false
	note_camp("invest", BIZ_RULES.licence_price(kind))
	b["licences"].append(kind)
	# Co-op: the books are the host's (bought on the other machine it was lost with the
	# host's next books: playtest 21. 10.); the money goes there with the till.
	_biz_tell("licence", [kind])
	return true


## The other warden bought it (their money came with their till).
func biz_grant_licence(kind: String) -> void:
	if not (_biz()["licences"] as Array).has(kind):
		_biz()["licences"].append(kind)


func biz_has_licence(kind: String) -> bool:
	var have: Array = _biz()["licences"]
	# (Boss 98: any licence for the five programs before it counts.)
	return have.has(kind) or (kind == "boss" and not have.is_empty())


## A first-aid cabinet emptied (scripts/aid_cabinet.gd: the store's, the staffroom's):
## `morning` the camp's day whose morning stocked it; it stays empty till the next.
func aid_used(id: String, morning: int) -> void:
	var aid = _biz().get("aid", {})
	if not (aid is Dictionary):
		aid = {}
	(aid as Dictionary)[id] = morning
	_biz()["aid"] = aid
	INSTANCE.bus(owner_node).state_changed.emit({"biz": "aid"})
	_biz_tell("aid", [id, morning])


func end_day(income: int) -> void:
	if not _warned_legacy_end_day:
		_warned_legacy_end_day = true
		push_warning("GameActions.end_day() is legacy and bypasses canonical day_tick flow. Prefer INSTANCE.bus(owner_node).day_tick path.")
	_state.day += 1
	_state.money += income
	
	INSTANCE.bus(owner_node).day_advanced.emit(_state.day, income)
	INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	INSTANCE.bus(owner_node).state_changed.emit({"day": _state.day, "money": _state.money})


## UI Helper: Calculates consequences of demolishing a rectangle.
func get_demolish_summary(rect: Rect2i) -> Dictionary:
	var targets = []
	var seen_ids = {}
	var seen_tree_roots = {}
	var refund_total = 0
	var blocked_main = 0
	
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			var coord = Vector2i(x, y)
			if _state.grid.cells.has(coord):
				var data = _state.grid.cells[coord]
				var inst_id = data.get("id", "")
				if inst_id != "" and not seen_ids.has(inst_id):
					var type = data.get("type", "")
					if type == "main_building":
						blocked_main += 1
					else:
						seen_ids[inst_id] = true
						targets.append({"origin": data.get("root_coord", coord), "type": type})
						refund_total += _get_building_refund(type)

			var tree_root = _resolve_visual_occupant_root(_state.grid.get_occupant(coord))
			if tree_root == null or not tree_root.is_in_group("trees"):
				continue
			var tree_id = int(tree_root.get_instance_id())
			if seen_tree_roots.has(tree_id):
				continue
			seen_tree_roots[tree_id] = true
			targets.append({"origin": coord, "type": "tree"})
				
	var area = rect.size.x * rect.size.y
	var fee = area * 4 # DEMOLISH_FEE_PER_TILE from map panel
	
	return {
		"area_tiles": area,
		"target_count": targets.size(),
		"blocked_main": blocked_main,
		"refund_total": refund_total,
		"fee_total": fee,
		"net_total": refund_total - fee,
		"targets": targets
	}

## Services (or, if broken, repairs) the building at `coord`, paying `cost`. Restores
## condition to 100% on every cell of the building and clears its failure.
## Returns false, changing nothing, if there is no building or not enough money.
## Set round a call by the staffroom's hands: it goes on without you, no sound of a job
## done at your ear, no line (maintenance_controller).
var quiet_service := false


func service_building(coord: Vector2i, cost: int) -> bool:
	if not _state.grid.cells.has(coord):
		return false
	var root: Vector2i = _state.grid.cells[coord].get("root_coord", coord)
	if not _state.grid.cells.has(root):
		return false
	if _state.money < cost:
		return false
	var inst_id := str(_state.grid.cells[root].get("id", ""))
	var type := str(_state.grid.cells[root].get("type", ""))
	var key := "%d:%d" % [root.x, root.y]
	var was_broken: bool = _state.failures.has(key)
	_state.money -= maxi(0, cost)
	note_camp("repairs", maxi(0, cost))
	_state.failures.erase(key)
	# A lamp on a path: its bulb is the path cell's lamp_maintenance.
	if type == "path" and bool(_state.grid.cells[root].get("lamp", false)):
		var lamp_cell: Dictionary = _state.grid.cells[root]
		lamp_cell["lamp_maintenance"] = 1.0
		_state.grid.cells[root] = lamp_cell
		INSTANCE.bus(owner_node).money_changed.emit(_state.money)
		INSTANCE.bus(owner_node).state_changed.emit({"maintenance": "serviced", "failures": "repaired" if was_broken else ""})
		INSTANCE.bus(owner_node).building_serviced.emit(root, "lamp_post", was_broken, cost)
		return true
	for c in _state.grid.cells:
		var cell_data = _state.grid.cells[c] as Dictionary
		if str(cell_data.get("id", "")) == inst_id:
			cell_data["maintenance"] = 1.0
			cell_data.erase("maint_l")
			cell_data.erase("maint_r")
			_state.grid.cells[c] = cell_data
	INSTANCE.bus(owner_node).money_changed.emit(_state.money)
	INSTANCE.bus(owner_node).state_changed.emit({"maintenance": "serviced", "failures": "repaired" if was_broken else ""})
	INSTANCE.bus(owner_node).building_serviced.emit(root, type, was_broken, cost)
	return true


## A guest used a toilet or shower block: it is a little dirtier (MaintenanceRules
## SOILED_BY_USE). Its condition is the cells' "maintenance", which cleaning it inside
## (service_building) puts back to 1.
func soil_building(coord: Vector2i, amount: float) -> void:
	if amount <= 0.0 or not _state.grid.cells.has(coord):
		return
	var root: Vector2i = _state.grid.cells[coord].get("root_coord", coord)
	var inst_id := str(_state.grid.cells.get(root, {}).get("id", ""))
	if inst_id.is_empty():
		return
	# One half of it at a time, the one they used (MaintenanceRules.SIDES): twice the dirt
	# there, so the block as a whole goes as it did.
	var side := "l" if randi() % 2 == 0 else "r"
	for c in _state.grid.cells:
		var cell_data = _state.grid.cells[c] as Dictionary
		if str(cell_data.get("id", "")) == inst_id:
			var whole := float(cell_data.get("maintenance", 1.0))
			var l := float(cell_data.get("maint_l", whole))
			var r := float(cell_data.get("maint_r", whole))
			if side == "l":
				l = maxf(0.0, l - amount * 2.0)
			else:
				r = maxf(0.0, r - amount * 2.0)
			cell_data["maint_l"] = l
			cell_data["maint_r"] = r
			cell_data["maintenance"] = minf(l, r)
			_state.grid.cells[c] = cell_data
	INSTANCE.bus(owner_node).state_changed.emit({"maintenance": "soiled"})


## One half of a toilet or shower block cleaned inside (its list done there): that half is
## clean, the block as clean as its other half. Free (the supplies are paid with the whole).
func service_side(coord: Vector2i, side: String) -> void:
	if not _state.grid.cells.has(coord) or not side in ["l", "r"]:
		return
	var root: Vector2i = _state.grid.cells[coord].get("root_coord", coord)
	var inst_id := str(_state.grid.cells.get(root, {}).get("id", ""))
	if inst_id.is_empty():
		return
	for c in _state.grid.cells:
		var cell_data = _state.grid.cells[c] as Dictionary
		if str(cell_data.get("id", "")) == inst_id:
			var whole := float(cell_data.get("maintenance", 1.0))
			cell_data["maint_l"] = float(cell_data.get("maint_l", whole))
			cell_data["maint_r"] = float(cell_data.get("maint_r", whole))
			cell_data["maint_" + side] = 1.0
			cell_data["maintenance"] = minf(float(cell_data["maint_l"]), float(cell_data["maint_r"]))
			_state.grid.cells[c] = cell_data
	INSTANCE.bus(owner_node).state_changed.emit({"maintenance": "serviced"})


## Takes the wear off a building that no longer wears (old saves, from before only the
## lamps did): full condition, no breakdown, nothing charged or announced.
func clear_wear(coord: Vector2i) -> void:
	if not _state.grid.cells.has(coord):
		return
	var root: Vector2i = _state.grid.cells[coord].get("root_coord", coord)
	var inst_id := str(_state.grid.cells.get(root, {}).get("id", ""))
	_state.failures.erase("%d:%d" % [root.x, root.y])
	for c in _state.grid.cells:
		var cell_data = _state.grid.cells[c] as Dictionary
		if inst_id != "" and str(cell_data.get("id", "")) == inst_id:
			cell_data["maintenance"] = 1.0
			_state.grid.cells[c] = cell_data
	INSTANCE.bus(owner_node).state_changed.emit({"maintenance": "cleared"})


func repair_building(coord: Vector2i, amount: float) -> bool:
	var key = "%d:%d" % [coord.x, coord.y]
	if not _state.failures.has(key):
		return false
		
	var failure = _state.failures[key]
	failure.repair_progress = min(1.0, failure.repair_progress + amount)
	
	if failure.repair_progress >= 1.0:
		_state.failures.erase(key)
		# Restore maintenance to full on success
		if _state.grid.cells.has(coord):
			var inst_id = str(_state.grid.cells[coord].get("id", ""))
			for c in _state.grid.cells:
				var cell_data = _state.grid.cells[c] as Dictionary
				if str(cell_data.get("id", "")) == inst_id:
					cell_data["maintenance"] = 1.0
					_state.grid.cells[c] = cell_data
					
		INSTANCE.bus(owner_node).state_changed.emit({"failures": "repaired"})
	else:
		INSTANCE.bus(owner_node).state_changed.emit({"failures": "progress"})
		
	return true


func _get_building_cost(building_id: String) -> int:
	if _registry != null:
		var def = _registry.get_def(building_id)
		if def != null:
			return int(def.cost)
	if building_id == "path":
		return 10

	var econ = _find_economy_manager()
	if econ != null and econ.has_method("get_cost"):
		return int(econ.get_cost(building_id))
	return 0


func _get_building_refund(building_id: String) -> int:
	var cost = _get_building_cost(building_id)
	if cost <= 0:
		return 0
	return int(cost * BALANCE_CONFIG.REFUND_RATIO)


func _find_economy_manager() -> Node:
	if _economy_manager_cache != null and is_instance_valid(_economy_manager_cache):
		return _economy_manager_cache
	var main_loop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var scene_tree = main_loop as SceneTree
		if scene_tree.root != null:
			_economy_manager_cache = scene_tree.root.find_child("EconomyManager", true, false)
	return _economy_manager_cache


func _remove_visual_tree(cell: Vector2i) -> bool:
	var tree_root = _resolve_visual_occupant_root(_state.grid.get_occupant(cell))
	if tree_root == null or not tree_root.is_in_group("trees"):
		return false

	var coords_to_clear: Array = []
	for coord in _state.grid.occupants:
		if _state.grid.occupants[coord] == tree_root:
			coords_to_clear.append(coord)

	if coords_to_clear.is_empty():
		coords_to_clear.append(cell)

	for coord in coords_to_clear:
		_state.grid.set_tile_occupied(coord, false, null)

	tree_root.queue_free()
	return true


func _resolve_visual_occupant_root(occupant: Variant) -> Node:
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
