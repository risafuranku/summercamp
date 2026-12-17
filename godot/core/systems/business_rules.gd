class_name BusinessRules
extends RefCounted

## The camp's businesses as businesses (playtest 18. 10.; reworked with the user 20. 10.,
## DESIGN.md §7b): the pub, the bistro, the Jednota and the corn stand each keep goods on
## their shelves, sell them to the guests who come in, run out, and are restocked by the
## delivery van from what you order. Goods go off: every delivery is a lot with the day it
## came, the oldest is used first, and what is past its days goes bad on the shelf and has
## to be thrown out. Hands are taken on one by one, each with a job (a role) and a shift,
## each a person with their own speed, honesty and temper and their own wage; a place
## whose front job is covered serves without you. Better gear (the only progression: the
## menu is whole from the first day) is bought for each place. A place can stay open in
## the evening, when the night is already on.
##
## Pure data and arithmetic. The state is GameState.biz (actions.gd biz_*), the running
## side scripts/business/business_runtime.gd and scripts/business/staff.gd, the paper desk
## ledger_closeup.gd and the office PC's program scripts/os98/apps/business_app.gd.
##
##   biz = {
##     "sites": {"x:y": {"kind", "stock": {good: n}, "lots": {good: [[n, day], ...]},
##               "spoiled": {good: n}, "gear": [id, ...], "crew": [person, ...],
##               "late": bool, "staff": bool (the front job covered now), "staff_name",
##               "since_day", "today": {...}, "yesterday": {...}, "history": [...],
##               "shift": {...} (this shift's orders and scores), "zreport": {...}}},
##     "orders": [{"key", "goods": {good: packs}, "cost", "due_day"}],
##     "licences": ["pub", ...],
##   }

## Building type -> business kind.
const KIND_OF := {"pub": "pub", "restaurant": "rest", "vecerka": "vecerka", "corn_stand": "corn", "bowling": "bowl"}

## Per kind: its name, the hand's base wage a day (half as much again since 24. 11. 2026,
## Richard: "just make what is there dearer"), the PC program, and its goods:
##   good -> {label, unit, price (what a guest pays), pack (units per delivery pack),
##            pack_cost, cap (shelf space), start (on the shelf when it is built),
##            life (days before it goes off on the shelf; 0 never)}
const KINDS := {
	"pub": {
		"name": "Pub", "wage": 45, "hand": ["Lojza", "Franta", "Mirek"],
		"goods": {
			"beer": {"label": "Beer", "unit": "pints", "price": 4, "pack": 50, "pack_cost": 60, "cap": 150, "start": 40},
			"rum": {"label": "Rum", "unit": "shots", "price": 3, "pack": 20, "pack_cost": 26, "cap": 60, "start": 10},
			"kofola": {"label": "Kofola", "unit": "glasses", "price": 2, "pack": 24, "pack_cost": 18, "cap": 72, "start": 12},
		},
		# What a visit takes, by the kind of guest (shares of a visit's appetite).
		"wants": {"beer": 0.7, "rum": 0.2, "kofola": 0.1},
	},
	"rest": {
		"name": "Bistro", "wage": 52, "hand": ["Mrs Dvorakova", "Pepa", "Hanka"],
		"goods": {
			"goulash": {"label": "Goulash", "unit": "portions", "price": 7, "pack": 20, "pack_cost": 70, "cap": 60, "start": 12},
			"cheese": {"label": "Cheese", "unit": "slices", "price": 8, "pack": 20, "pack_cost": 64, "cap": 60, "start": 10},
			"potatoes": {"label": "Potatoes", "unit": "portions", "price": 3, "pack": 30, "pack_cost": 30, "cap": 90, "start": 20},
			"dumplings": {"label": "Dumplings", "unit": "plates", "price": 0, "pack": 30, "pack_cost": 24, "cap": 90, "start": 15},
			# The grill, the bufet (bistro_rules: the sausage, the soup of the day, the big
			# drinks in glass bottles).
			"sausage": {"label": "Sausages", "unit": "sausages", "price": 6, "pack": 20, "pack_cost": 46, "cap": 60, "start": 10},
			"bread": {"label": "Rye bread", "unit": "slices", "price": 0, "pack": 40, "pack_cost": 10, "cap": 80, "start": 20},
			"soup": {"label": "Soup tins", "unit": "bowls", "price": 3, "pack": 30, "pack_cost": 24, "cap": 90, "start": 20},
			"kofola": {"label": "Kofola", "unit": "bottles", "price": 3, "pack": 20, "pack_cost": 20, "cap": 60, "start": 20},
			"malinovka": {"label": "Malinovka", "unit": "bottles", "price": 3, "pack": 20, "pack_cost": 18, "cap": 60, "start": 20},
			# Bought ready, half as dear again (the brief of 21. 10.: the cellar is optional):
			# they go onto the cellar's trays by themselves (kitchen._prepared).
			"chips_cut": {"label": "Cut chips (ready)", "unit": "portions", "price": 0, "pack": 30, "pack_cost": 45, "cap": 60, "start": 0},
			"cheese_breaded": {"label": "Breaded cheese (ready)", "unit": "slices", "price": 0, "pack": 20, "pack_cost": 96, "cap": 40, "start": 0},
		},
		"wants": {"goulash": 0.3, "cheese": 0.2, "potatoes": 0.15, "sausage": 0.15, "soup": 0.1, "kofola": 0.1},
	},
	"vecerka": {
		"name": "Jednota", "wage": 60, "hand": ["Mrs Novakova", "Zdenka", "Ivan"],
		# The village shop the guests love (DESIGN.md §7b, the Jednota): everything they
		# need, dear to build, stock and staff; it pays back in a fortnight of a busy camp
		# (jednota_rules.day_model, tools/jednota_check).
		"goods": {
			"bread": {"label": "Bread", "unit": "loaves", "price": 5, "pack": 20, "pack_cost": 46, "cap": 40, "start": 10},
			"roll": {"label": "Rolls", "unit": "rolls", "price": 2, "pack": 60, "pack_cost": 38, "cap": 120, "start": 40},
			"salami": {"label": "Salami", "unit": "sticks", "price": 8, "pack": 12, "pack_cost": 40, "cap": 36, "start": 6},
			"milk": {"label": "Milk", "unit": "bottles", "price": 4, "pack": 24, "pack_cost": 34, "cap": 48, "start": 12},
			"pickles": {"label": "Pickles", "unit": "jars", "price": 4, "pack": 12, "pack_cost": 26, "cap": 36, "start": 6},
			"beer": {"label": "Lesnak", "unit": "bottles", "price": 4, "pack": 20, "pack_cost": 28, "cap": 60, "start": 20},
			"icecream": {"label": "Ice cream", "unit": "bars", "price": 4, "pack": 24, "pack_cost": 30, "cap": 48, "start": 12},
			"sweets": {"label": "Sweets", "unit": "bars", "price": 3, "pack": 40, "pack_cost": 26, "cap": 80, "start": 20},
			"veg": {"label": "Fruit and veg", "unit": "heads", "price": 4, "pack": 20, "pack_cost": 24, "cap": 40, "start": 10},
			"soap": {"label": "Soap and paper", "unit": "packs", "price": 5, "pack": 12, "pack_cost": 22, "cap": 24, "start": 6},
			# The brief of 20. 10.: the fun (cards, magazines), the rum, the cigarettes behind
			# the till; the deli counter's salami, cheese and bread by the kilo.
			"cards": {"label": "Playing cards", "unit": "packs", "price": 4, "pack": 10, "pack_cost": 18, "cap": 20, "start": 6},
			"magazine": {"label": "Magazines", "unit": "copies", "price": 2, "pack": 20, "pack_cost": 16, "cap": 30, "start": 10},
			"rum": {"label": "Tuzemak", "unit": "bottles", "price": 9, "pack": 12, "pack_cost": 54, "cap": 24, "start": 6},
			"cigs": {"label": "Cigarettes", "unit": "packs", "price": 3, "pack": 40, "pack_cost": 70, "cap": 80, "start": 20},
			"deli_salami": {"label": "Salami (deli)", "unit": "kg", "price": 30, "pack": 4, "pack_cost": 48, "cap": 12, "start": 3},
			"deli_cheese": {"label": "Cheese (deli)", "unit": "kg", "price": 20, "pack": 4, "pack_cost": 34, "cap": 12, "start": 3},
			"deli_bread": {"label": "Bread (deli)", "unit": "kg", "price": 10, "pack": 6, "pack_cost": 18, "cap": 12, "start": 4},
		},
		"wants": {"bread": 0.08, "roll": 0.14, "salami": 0.06, "milk": 0.1, "pickles": 0.04, "beer": 0.12, "icecream": 0.1, "sweets": 0.08, "veg": 0.06, "soap": 0.05, "cards": 0.03, "magazine": 0.04, "rum": 0.04, "cigs": 0.06},
	},
	"corn": {
		"name": "Corn stand", "wage": 22, "hand": ["Pepicek", "Klara", "the Novak boy"],
		"goods": {
			"cobs": {"label": "Corn cobs", "unit": "cobs", "price": 2, "pack": 40, "pack_cost": 32, "cap": 80, "start": 20},
			"butter": {"label": "Butter", "unit": "knobs", "price": 0, "pack": 60, "pack_cost": 15, "cap": 120, "start": 30},
			# The small drinks (corn_rules.DRINKS): the barrel of iced tea in cups, the
			# lemonade in bags off the big bottles.
			"tea": {"label": "Iced tea", "unit": "cups", "price": 1, "pack": 60, "pack_cost": 12, "cap": 120, "start": 30},
			"limo": {"label": "Lemonade", "unit": "bags", "price": 1, "pack": 36, "pack_cost": 9, "cap": 72, "start": 18},
		},
		"wants": {"cobs": 0.7, "tea": 0.15, "limo": 0.15},
	},
	# The bowling alley (scripts/bowling/): the lanes and the shoes are no goods (a game and
	# a pair are paid at the counter, bowling.gd); the snack bar's are, and the spray the
	# shoes get before they go back on the shelf.
	"bowl": {
		"name": "Bowling", "wage": 48, "hand": ["the Novak boy", "Franta", "Ivan"],
		"goods": {
			"sausage": {"label": "Sausages", "unit": "sausages", "price": 5, "pack": 20, "pack_cost": 40, "cap": 60, "start": 20},
			"roll": {"label": "Rolls", "unit": "rolls", "price": 0, "pack": 40, "pack_cost": 14, "cap": 80, "start": 30},
			"pickled": {"label": "Utopenci", "unit": "jars", "price": 4, "pack": 12, "pack_cost": 22, "cap": 36, "start": 8},
			"crisps": {"label": "Crisps", "unit": "bags", "price": 2, "pack": 30, "pack_cost": 24, "cap": 60, "start": 20},
			"tatranka": {"label": "Tatranka", "unit": "bars", "price": 1, "pack": 40, "pack_cost": 16, "cap": 80, "start": 30},
			"kofola": {"label": "Kofola", "unit": "bottles", "price": 2, "pack": 20, "pack_cost": 18, "cap": 60, "start": 20},
			"beer": {"label": "Beer", "unit": "pints", "price": 3, "pack": 50, "pack_cost": 60, "cap": 100, "start": 40},
			"spray": {"label": "Shoe spray", "unit": "sprays", "price": 0, "pack": 40, "pack_cost": 12, "cap": 80, "start": 30},
		},
		"wants": {"beer": 0.35, "kofola": 0.2, "sausage": 0.2, "crisps": 0.15, "pickled": 0.05, "tatranka": 0.05},
	},
	# The staffroom's hands (core/systems/staff_rules.gd): no shelves, no building of this
	# kind (not in KIND_OF); here for the wage, the program and its licence.
	"staff": {
		"name": "Staffroom", "wage": 42, "hand": [],
		"goods": {},
		"wants": {},
	},
}
## What a dish or a drink takes off the shelf (the counter games' names).
const RECIPES := {
	"rest": {"goulash": {"goulash": 1, "dumplings": 1}, "smazak": {"cheese": 1, "potatoes": 1}, "fries": {"potatoes": 1},
		"sausage": {"sausage": 1, "bread": 1}, "soup": {"soup": 1}, "kofola": {"kofola": 1}, "malinovka": {"malinovka": 1}},
	"corn": {"cob": {"cobs": 1, "butter": 1}, "tea": {"tea": 1}, "limo": {"limo": 1}},
	"bowl": {"hotdog": {"sausage": 1, "roll": 1}, "pickled": {"pickled": 1}, "crisps": {"crisps": 1}, "tatranka": {"tatranka": 1},
		"kofola": {"kofola": 1}, "beer": {"beer": 1}},
}
## Boss 98, the one program for all of it (os98/apps/boss_app.gd): its licence, "boss" in
## biz.licences; a licence for one of the five programs before it counts (actions).
const BOSS_LICENCE := 180


static func licence_price(what: String) -> int:
	return BOSS_LICENCE if what == "boss" else 0


## The van: what one delivery costs on top of the goods, the day after you order.
const DELIVERY_FEE := 10
## A hand serves this share of who comes in (the rest gives up waiting).
const HAND_SERVES := 0.85


static func is_business(building_type: String) -> bool:
	return KIND_OF.has(building_type)


static func kind_of(building_type: String) -> String:
	return str(KIND_OF.get(building_type, ""))


static func info(kind: String) -> Dictionary:
	return KINDS.get(kind, {})


static func goods(kind: String) -> Dictionary:
	return (KINDS.get(kind, {}) as Dictionary).get("goods", {})


## A new site's record, the shelves stocked to start with (one lot each, dated `day`).
static func new_site(kind: String, day := 1) -> Dictionary:
	var stock := {}
	var lots := {}
	for g in goods(kind):
		var n := int(goods(kind)[g]["start"])
		stock[g] = n
		lots[g] = [[n, day]] if n > 0 else []
	return {"kind": kind, "stock": stock, "lots": lots, "spoiled": {}, "gear": [], "crew": [], "late": false, "menu_bought": [],
		"staff": false, "staff_name": "", "since_day": 0, "today": empty_day(), "yesterday": empty_day(),
		"shift": empty_shift()}


static func empty_day() -> Dictionary:
	return {"sold": 0, "takings": 0, "lost": 0, "by_hand": 0, "waste": 0, "short": 0}


## A day of a place's books in money (Richard 8. 11.: "some stats of profit and costs"): what
## came in, what the goods cost off the van, the wages, the van's fee, what went missing from
## the till, and what is left. `day`: its today, yesterday or one of its history.
static func day_money(day: Dictionary) -> Dictionary:
	var takings := int(day.get("takings", 0))
	var goods_used := int(round(float(day.get("cost", 0.0))))
	var wages := int(day.get("wages", 0))
	var van := int(day.get("van", 0))
	var short := int(day.get("short_money", 0))
	return {"takings": takings, "goods": goods_used, "wages": wages, "van": van, "short": short, "profit": takings - goods_used - wages - van - short}


## Those added up.
static func sum_money(days: Array) -> Dictionary:
	var out := {"takings": 0, "goods": 0, "wages": 0, "van": 0, "short": 0, "profit": 0}
	for d in days:
		var m := day_money(d)
		for k in out:
			out[k] = int(out[k]) + int(m[k])
	return out


## Today's, with the wages the day's close will pay already in: the day's profit does not
## jump at night. `day`: today's number.
static func today_money(site: Dictionary, day: int) -> Dictionary:
	var d: Dictionary = (site.get("today", {}) as Dictionary).duplicate()
	var w := 0
	for p in site.get("crew", []):
		if shift_hours(site, p, day) == Vector2.ZERO:
			continue
		w += shift_pay(p) + int(p.get("owed", 0))
	d["wages"] = w
	return day_money(d)


## The week: the last closed days and today as it stands.
static func week_money(site: Dictionary, day: int) -> Dictionary:
	var out := sum_money((site.get("history", []) as Array).slice(-6))
	var t := today_money(site, day)
	for k in out:
		out[k] = int(out[k]) + int(t[k])
	return out


## The whole camp's day, `back` days ago (0 today, out of the books of `biz`): what came in
## (lodging, the facilities, the places' takings), what it cost to run (goods, wages, the van,
## what went missing, electricity, repairs, advertising), what is left, and what was put into
## the camp on top. Each place's own profit under "places": {key: profit}. With `day` (today's
## number) today counts the wages its close will pay.
static func camp_day(biz: Dictionary, back: int, day := -1) -> Dictionary:
	var out := {"lodging": 0, "facilities": 0, "sponsor": 0, "takings": 0, "goods": 0, "wages": 0, "staff_wages": 0, "van": 0, "short": 0, "power": 0, "repairs": 0, "ads": 0, "invest": 0}
	var camp: Dictionary = biz.get("camp", {}) if biz.get("camp", {}) is Dictionary else {}
	var rec: Dictionary = {}
	if back <= 0:
		rec = camp.get("today", {}) if camp.get("today", {}) is Dictionary else {}
	else:
		var hist: Array = camp.get("history", []) if camp.get("history", []) is Array else []
		if hist.size() >= back:
			rec = hist[hist.size() - back]
	for k in ["lodging", "facilities", "sponsor", "staff_wages", "power", "repairs", "ads", "invest"]:
		out[k] = int(rec.get(k, 0))
	out["cash"] = int(rec.get("cash", -1))
	if back <= 0 and day >= 0:
		var staff: Dictionary = biz.get("staff", {}) if biz.get("staff", {}) is Dictionary else {}
		var due := 0
		for p in staff.get("crew", []):
			if int(p.get("since", 0)) > day:
				continue
			due += int(p.get("wage", 25)) + int(p.get("owed", 0))
		out["staff_wages"] = due
	out["wages"] = int(out["staff_wages"])
	var places := {}
	var sites: Dictionary = biz.get("sites", {}) if biz.get("sites", {}) is Dictionary else {}
	for key in sites:
		var s: Dictionary = sites[key]
		var one: Dictionary = {}
		if back <= 0:
			one = s.get("today", {})
		else:
			var h: Array = s.get("history", []) if s.get("history", []) is Array else []
			if h.size() >= back:
				one = h[h.size() - back]
		var m := today_money(s, day) if back <= 0 and day >= 0 else day_money(one)
		for k2 in ["takings", "goods", "wages", "van", "short"]:
			out[k2] = int(out[k2]) + int(m[k2])
		places[str(key)] = int(m["profit"])
	out["places"] = places
	out["income"] = int(out["lodging"]) + int(out["facilities"]) + int(out["sponsor"]) + int(out["takings"])
	out["costs"] = int(out["goods"]) + int(out["wages"]) + int(out["van"]) + int(out["short"]) + int(out["power"]) + int(out["repairs"]) + int(out["ads"])
	out["profit"] = int(out["income"]) - int(out["costs"])
	return out


## A place's last days, closed ones first and today last: up to `n` of them.
static func last_days(site: Dictionary, n := 7) -> Array:
	var days: Array = (site.get("history", []) as Array).duplicate()
	days.append(site.get("today", {}))
	return days.slice(maxi(0, days.size() - n))


## How much of `good` goes in a day here: the closed days of the last week that used any
## (0: not known yet).
static func use_per_day(site: Dictionary, good: String) -> float:
	var total := 0
	var n := 0
	for d in (site.get("history", []) as Array).slice(-USE_DAYS):
		var used: Dictionary = (d as Dictionary).get("used", {}) if (d as Dictionary).get("used", {}) is Dictionary else {}
		if int(used.get(good, 0)) > 0:
			total += int(used[good])
			n += 1
	return float(total) / float(n) if n > 0 else 0.0


## Days the shelf lasts at that rate (-1: not known yet).
static func days_left(site: Dictionary, good: String) -> int:
	var use := use_per_day(site, good)
	if use <= 0.0:
		return -1
	return int(float((site.get("stock", {}) as Dictionary).get(good, 0)) / use)


## The cost of an order (goods: {good: packs}), the van's fee included.
static func order_cost(kind: String, order: Dictionary) -> int:
	var total := 0
	for g in order:
		var d: Dictionary = goods(kind).get(g, {})
		total += int(d.get("pack_cost", 0)) * int(order[g])
	return total + (DELIVERY_FEE if total > 0 else 0)


## The goods' cost of an order without the van (one van brings everything ordered for the
## camp the same day: the PC program's single order).
static func goods_cost(kind: String, order: Dictionary) -> int:
	return maxi(0, order_cost(kind, order) - (DELIVERY_FEE if not order.is_empty() else 0))


## How many packs of `good` still fit on the shelf, counting what is already ordered.
static func room_for(kind: String, good: String, stock: int, on_order_units: int) -> int:
	var d: Dictionary = goods(kind).get(good, {})
	var free: int = int(d.get("cap", 0)) - stock - on_order_units
	return maxi(0, free / maxi(1, int(d.get("pack", 1))))


## What one visit takes off the shelf: {good: units} by the guest kind's appetite (pub:
## a drunk drinks four), the kind's wants deciding which goods.
static func basket(kind: String, appetite: int, roll: float) -> Dictionary:
	var out := {}
	var wants: Dictionary = (KINDS.get(kind, {}) as Dictionary).get("wants", {})
	for i in maxi(1, appetite):
		var r := fmod(roll * float(i + 1) * 7.31, 1.0)
		var acc := 0.0
		for g in wants:
			acc += float(wants[g])
			if r <= acc:
				out[g] = int(out.get(g, 0)) + 1
				break
	return out


## The money a basket brings (the goods' prices; a dish's sides are in the main price).
static func basket_price(kind: String, b: Dictionary) -> int:
	var total := 0
	for g in b:
		total += int((goods(kind).get(g, {}) as Dictionary).get("price", 0)) * int(b[g])
	return total


## Units a basket needs from the shelf, the bistro's sides added (goulash comes with
## dumplings), the stand's butter on every cob.
static func needs_for(kind: String, b: Dictionary) -> Dictionary:
	var out := b.duplicate()
	if kind == "rest" and out.has("goulash"):
		out["dumplings"] = int(out.get("dumplings", 0)) + int(out["goulash"])
	if kind == "corn" and out.has("cobs"):
		out["butter"] = int(out.get("butter", 0)) + int(out["cobs"])
	if kind == "bowl" and out.has("sausage"):
		out["roll"] = int(out.get("roll", 0)) + int(out["sausage"])
	return out


static func can_take(stock: Dictionary, needs: Dictionary) -> bool:
	for g in needs:
		if int(stock.get(g, 0)) < int(needs[g]):
			return false
	return true


## Low when below a pack's worth (the desk and the program show it red).
static func is_low(kind: String, good: String, n: int) -> bool:
	return n < int((goods(kind).get(good, {}) as Dictionary).get("pack", 1)) / 2


## A good this place keeps on its shelves (the ready-made extras nobody has to: none on the
## shelf to start with).
static func kept(kind: String, good: String) -> bool:
	return int((goods(kind).get(good, {}) as Dictionary).get("start", 0)) > 0


## How many days the books look back for what a good uses; how many days' worth a full order
## brings in (or a pack, if that is more).
const USE_DAYS := 5
const COVER_DAYS := 3.0


## What brings a good up to a few days' use, in packs, never more than the shelf holds.
static func packs_to_fill(kind: String, good: String, site: Dictionary, coming: int) -> int:
	var d: Dictionary = goods(kind).get(good, {})
	var pack := maxi(1, int(d.get("pack", 1)))
	var have := int((site.get("stock", {}) as Dictionary).get(good, 0)) + coming
	var want := maxi(pack, int(ceil(use_per_day(site, good) * COVER_DAYS)))
	# Racks of its own in the warehouse: kept full, that is what they are for.
	if store_racks(site) > 0:
		want = cap_of(kind, good, site)
	var room := (cap_of(kind, good, site) - have) / pack
	return clampi(int(ceil(float(want - have) / float(pack))), 0, maxi(0, room))


## The whole shelf brought up (the book's FILL and the program's): {good: packs}, what is not
## kept, not on the menu or plentiful left out.
static func fill_order(kind: String, site: Dictionary, coming: Dictionary) -> Dictionary:
	var out := {}
	for g in goods(kind):
		if not kept(kind, g) or not used_on_menu(kind, site, g):
			continue
		var n := packs_to_fill(kind, str(g), site, int(coming.get(g, 0)))
		if n > 0:
			out[g] = n
	return out


## Units paid for which have not reached the shelf yet. Moving a crate
## off the van or picking it up never frees space on that shelf.
static func incoming(biz: Dictionary, key: String, good: String, where := "") -> int:
	var site: Dictionary = biz.get("sites", {}).get(key, {})
	if site.is_empty():
		return 0
	var packs := 0
	for source in ["orders", "boxes"]:
		if where != "" and source != where:
			continue
		for line in biz.get(source, []):
			if str(line.get("key", "")) == key:
				packs += int(line["goods"].get(good, 0))
	if packs == 0:
		return 0
	return packs * int(goods(str(site["kind"])).get(good, {}).get("pack", 1))


static func packs_free(site: Dictionary, good: String, coming: int) -> int:
	if site.is_empty():
		return 0
	var kind := str(site["kind"])
	var pack := int(goods(kind).get(good, {}).get("pack", 0))
	if pack < 1:
		return 0
	var have := int(site.get("stock", {}).get(good, 0)) + coming
	return maxi(0, (cap_of(kind, good, site) - have) / pack)


## A draft can stay open through a delivery, an order by the other
## warden or the next half-hour pass of AutoRestock. Keep untouched
## lines and only trim what no longer fits. Never charge for a trim.
static func fit_order(biz: Dictionary, key: String, draft: Dictionary) -> Dictionary:
	var site: Dictionary = biz.get("sites", {}).get(key, {})
	var fitted := {}
	for good in draft:
		var free := packs_free(site, str(good), incoming(biz, key, str(good)))
		var count := mini(int(draft[good]), free)
		if count > 0:
			fitted[good] = count
	return fitted


## AutoRestock is a camp-wide Boss 98 extension. The retired "auto_order"
## field in older saves never constitutes a purchase.
const AUTORESTOCK_PRICE := 300


static func orders_itself(biz: Dictionary, site: Dictionary) -> bool:
	return bool(biz.get("autorestock", false)) and not bool(site.get("restock_paused", false))


## Shared inputs are needed if any active recipe still consumes them.
static func used_on_menu(kind: String, site: Dictionary, good: String) -> bool:
	var ingredient := false
	for dish in RECIPES.get(kind, {}):
		if RECIPES[kind][dish].has(good):
			ingredient = true
			if menu_on(kind, site, dish):
				return true
	return not ingredient and menu_on(kind, site, good)


## What goes on the next van then: every good kept here running low and not on its way
## ({good: units coming}): {good: packs}, two of what is gone altogether, never more than
## the shelf holds.
static func restock(kind: String, stock: Dictionary, coming: Dictionary, site := {}) -> Dictionary:
	var out := {}
	var gd := goods(kind)
	for g in gd:
		if not kept(kind, g) or int(coming.get(g, 0)) > 0 or not used_on_menu(kind, site, g):
			continue
		var n := int(stock.get(g, 0))
		if not is_low(kind, g, n):
			continue
		var d: Dictionary = gd[g]
		var pack := maxi(1, int(d.get("pack", 1)))
		var room := (cap_of(kind, str(g), site) - n) / pack
		if room <= 0:
			continue
		out[g] = mini(2 if n <= 0 else 1, room)
		# As much as a few days go through here, when the books know.
		if not site.is_empty() and use_per_day(site, str(g)) > 0.0:
			out[g] = maxi(1, packs_to_fill(kind, str(g), site, 0))
	return out


## The lots of a good, oldest first, with `n` taken off the oldest: returns the lots left.
static func lots_take(lots: Array, n: int) -> Array:
	var out: Array = []
	var left := n
	for lot in lots:
		var have := int(lot[0])
		if left > 0:
			var used := mini(have, left)
			have -= used
			left -= used
		if have > 0:
			out.append([have, int(lot[1])])
	return out


## The dishes and drinks a place can make now from its shelves (the menu board crosses
## out the rest in chalk): {dish: bool}.
static func menu(kind: String, stock: Dictionary) -> Dictionary:
	var out := {}
	match kind:
		"rest":
			out["goulash"] = int(stock.get("goulash", 0)) > 0 and int(stock.get("dumplings", 0)) > 0
			var chips := int(stock.get("potatoes", 0)) + int(stock.get("chips_cut", 0))
			out["smazak"] = int(stock.get("cheese", 0)) + int(stock.get("cheese_breaded", 0)) > 0 and chips > 0
			out["fries"] = chips > 0
			out["sausage"] = int(stock.get("sausage", 0)) > 0 and int(stock.get("bread", 0)) > 0
			out["soup"] = int(stock.get("soup", 0)) > 0
			out["kofola"] = int(stock.get("kofola", 0)) > 0 or int(stock.get("malinovka", 0)) > 0
		"pub":
			out["beer"] = int(stock.get("beer", 0)) > 0
			out["rum"] = int(stock.get("rum", 0)) > 0
			out["kofola"] = int(stock.get("kofola", 0)) > 0
		"corn":
			out["cob"] = int(stock.get("cobs", 0)) > 0
			out["tea"] = int(stock.get("tea", 0)) > 0
			out["limo"] = int(stock.get("limo", 0)) > 0
		"vecerka":
			for g in goods(kind):
				out[g] = int(stock.get(g, 0)) > 0
		"bowl":
			out["hotdog"] = int(stock.get("sausage", 0)) > 0 and int(stock.get("roll", 0)) > 0
			for g in ["pickled", "crisps", "tatranka", "kofola", "beer"]:
				out[g] = int(stock.get(g, 0)) > 0
	return out


# ── gear: the only progression ───────────────────────────────────────────────

## What each place can buy to work better, Papa's way (DESIGN.md §7b): a short list a
## place, bought in the books or on the PC, seen in the room once it stands there.
##   id -> {label, price, what (one line, what it does)}
const GEAR := {
	"rest": {
		"basket2": {"label": "Second fryer basket", "price": 180, "what": "Two baskets of chips in the oil at once."},
		"pan": {"label": "Heavy pan", "price": 160, "what": "A fourth place in the pan; slices burn later."},
		"washer": {"label": "Dishwasher", "price": 340, "what": "The dirty plates in, clean ones out a while later."},
		"pot": {"label": "Big pot", "price": 150, "what": "Holds twenty portions and catches slower."},
		"lamp": {"label": "Heat lamp", "price": 110, "what": "Fried food on the shelf keeps hot: no stars lost."},
		"clock": {"label": "Ticket clock", "price": 90, "what": "The guests see the order is up: they wait longer."},
	},
	"pub": {
		# The games (24. 11., "od základu": the pub starts with the beer alone).
		"darts": {"label": "Dartboard", "price": 140, "what": "A board on the wall and a box of darts: the guests play for a round."},
		"cards": {"label": "Card table", "price": 110, "what": "A table, a pack and an ashtray: oko bere for the house."},
		"slot": {"label": "LUCKY 7 machine", "price": 320, "what": "A one-armed bandit in the corner. Now and then it pays out."},
		"tap2": {"label": "Second tap", "price": 260, "what": "A second spout on the line: the beer comes faster, a hand draws two at once."},
		"glasswasher": {"label": "Glass washer", "price": 220, "what": "The mugs come out clean by themselves."},
		"coupler": {"label": "Quick coupler", "price": 90, "what": "A keg changed in a moment."},
	},
	"corn": {
		"pot": {"label": "Bigger pot", "price": 80, "what": "Six cobs boil at once."},
		"butter": {"label": "Butter warmer", "price": 60, "what": "Soft butter: a cob buttered in one stroke."},
		"table": {"label": "Husking table", "price": 70, "what": "The husks come off in fewer pulls."},
		"tray": {"label": "Cob tray", "price": 50, "what": "Three more cobs wait beside the board."},
	},
	"vecerka": {
		"till2": {"label": "Second till", "price": 420, "what": "Two queues at once (it needs a second hand)."},
		"pallet": {"label": "Pallet truck", "price": 260, "what": "A delivery unloaded in half the time."},
		"racks": {"label": "More shelves", "price": 300, "what": "A third more on every shelf."},
	},
	"bowl": {
		"machine": {"label": "Stavomat S-12", "price": 900, "what": "A pinsetting machine: sets the pins on all four lanes by itself. Now and then something gets caught in its gears down in the cellar, and everything stops."},
		"brnoswick": {"label": "Brnoswick A-2", "price": 2400, "what": "A pinsetting machine like the American ones. Quicker than the Stavomat, and it never jams.", "needs": "machine"},
		"scoreboard": {"label": "Score screens", "price": 380, "what": "The scores up on screens over the lanes: the guests like it."},
		"dryer": {"label": "Shoe dryer", "price": 160, "what": "The shoes come back dry and fresh: no spraying at the counter."},
	},
}


static func gear_list(kind: String) -> Dictionary:
	return GEAR.get(kind, {})


static func has_gear(site: Dictionary, id: String) -> bool:
	return (site.get("gear", []) as Array).has(id)


## The gear a piece needs in first ("" none: the Brnoswick replaces the Stavomat).
static func gear_needs(kind: String, id: String) -> String:
	return str((gear_list(kind).get(id, {}) as Dictionary).get("needs", ""))


## The camp's warehouse (playtest 14. 11.: "every place has its own stock, the corn stand only
## ever one box; a warehouse of racks, each given to a place, its goods seen there"): its racks
## (STORE_RACKS a building) each hold RACK_PACKS more packs of every good of the place it is
## given to (the place's "store_racks", actions.biz_set_rack).
const STORE_RACKS := 4
const RACK_PACKS := 3


## Shelf space with the gear in (the Jednota's extra shelves) and the warehouse's racks given
## to the place.
static func cap_of(kind: String, good: String, site: Dictionary) -> int:
	var d: Dictionary = goods(kind).get(good, {})
	var cap := int(d.get("cap", 0))
	if kind == "vecerka" and has_gear(site, "racks"):
		cap = int(cap * 1.34)
	cap += store_racks(site) * RACK_PACKS * maxi(1, int(d.get("pack", 1)))
	return cap


## The place's shelf alone (cap_of less the warehouse's racks): what stands at the place; more
## than this waits on its racks in the warehouse.
static func own_cap(kind: String, good: String, site: Dictionary) -> int:
	var d: Dictionary = goods(kind).get(good, {})
	return cap_of(kind, good, site) - store_racks(site) * RACK_PACKS * maxi(1, int(d.get("pack", 1)))


static func store_racks(site: Dictionary) -> int:
	return int(site.get("store_racks", 0))


# ── the hands ────────────────────────────────────────────────────────────────

## The jobs of each place, in the order they matter (the first is the front: with it
## covered the place serves without you).
const ROLES := {
	"rest": [["pass", "Pass"], ["floor", "Floor"], ["stove", "Stove"], ["cellar", "Cellar"], ["sink", "Sink"], ["grill", "Grill"], ["bufet", "Soup"]],
	"pub": [["tap", "Tap"], ["bar", "Back bar"], ["wash", "Washer"], ["cellar", "Cellar"]],
	"corn": [["counter", "Counter"], ["husk", "Husking"], ["drinks", "Drinks"]],
	"vecerka": [["till", "Till"], ["shelves", "Shelves"], ["store", "Storeroom"], ["deli", "Deli counter"], ["till2", "Second till"]],
	"bowl": [["desk", "Counter"], ["pins", "Pinsetter"], ["bufet", "Snack bar"]],
}


static func front(kind: String) -> String:
	var r: Array = ROLES.get(kind, [])
	return str(r[0][0]) if not r.is_empty() else ""


static func role_label(kind: String, role: String) -> String:
	for r in ROLES.get(kind, []):
		if str(r[0]) == role:
			return str(r[1])
	return role.capitalize()


## The people who come asking for work: slug (their ID photo, their sprites) -> {name,
## asks (the places they ask at), sex}. The last two nobody quite remembers.
const PEOPLE := {
	"dvorakova": {"name": "Mrs Dvorakova", "asks": ["rest", "vecerka", "staff"]},
	"pepa": {"name": "Pepa", "asks": ["rest", "pub"]},
	"hanka": {"name": "Hanka", "asks": ["rest", "pub", "vecerka", "staff", "bowl"]},
	"lojza": {"name": "Lojza", "asks": ["pub"]},
	"franta": {"name": "Franta", "asks": ["pub", "corn", "bowl"]},
	"mirek": {"name": "Mirek", "asks": ["pub", "rest", "vecerka", "staff"]},
	"novakova": {"name": "Mrs Novakova", "asks": ["vecerka"]},
	"zdenka": {"name": "Zdenka", "asks": ["vecerka", "rest", "staff"]},
	"ivan": {"name": "Ivan", "asks": ["vecerka", "pub", "staff", "bowl"]},
	"pepicek": {"name": "Pepicek", "asks": ["corn", "vecerka"]},
	"klara": {"name": "Klara", "asks": ["corn", "rest"]},
	"novak_boy": {"name": "the Novak boy", "asks": ["corn", "bowl"]},
	"jaromir": {"name": "Jaromir", "asks": ["rest", "pub", "vecerka", "staff", "bowl"], "strange": "night"},
	"marta": {"name": "Marta", "asks": ["vecerka", "rest", "corn", "staff"], "strange": "unseen"},
}
## The speeds: seconds a hand takes over one piece of work, and how often it goes wrong.
const SPEED_SEC := [9.0, 6.0, 4.0]
const SPEED_SLIP := [0.14, 0.08, 0.05]
const SPEED_WORD := ["Takes their time.", "Steady.", "Quick on their feet."]
const TEMPER_WORD := {"warm": "Talks to everybody.", "flat": "Keeps to themselves.", "sour": "Not much of a smile."}
## What a hand's temper does to the mood of the guest they serve (business_runtime
## .hand_mood): a warm one is worth a word, a sour one costs it.
const TEMPER_MOOD := {"warm": 0.4, "flat": 0.0, "sour": -0.6}
## A late shift costs this much more than a day.
const LATE_PAY := 1.5
## Opening: the day shift to 20:00, the late one to 23:00.
const OPEN_HOUR := 7
const DAY_CLOSE := 20
const LATE_CLOSE := 23


## The same half-open interval governs the counter, pay, diary and both bus rides.
## A replacement starting tomorrow cannot relieve anyone tonight.
static func shift_hours(site: Dictionary, p: Dictionary, day: int) -> Vector2:
	if day >= 0 and int(p.get("since", 0)) > day:
		return Vector2.ZERO
	var late := bool(site.get("late", false))
	if str(p.get("shift", "day")) == "late":
		return Vector2(DAY_CLOSE, LATE_CLOSE) if late else Vector2.ZERO
	if late:
		for q in site.get("crew", []):
			if str(q.get("shift", "day")) == "late" and (day < 0 or int(q.get("since", 0)) <= day):
				return Vector2(OPEN_HOUR, DAY_CLOSE)
	return Vector2(OPEN_HOUR, LATE_CLOSE if late else DAY_CLOSE)



## A person's ways, the same in a camp every time (seeded by the camp): {speed 0..2,
## honest, temper, strange, wage}.
static func traits(slug: String, kind: String, seed := 0) -> Dictionary:
	var p: Dictionary = PEOPLE.get(slug, {})
	var h := absi(hash("%s|%d" % [slug, seed]))
	var strange := str(p.get("strange", ""))
	var speed := h % 3
	var honest := (h / 3) % 4 != 0
	var temper: String = ["warm", "flat", "sour"][(h / 12) % 3]
	if strange != "":
		# The two nobody remembers work well, never steal and want next to nothing.
		speed = 2
		honest = true
		temper = "warm"
	return {"speed": speed, "honest": honest, "temper": temper, "strange": strange, "wage": wage(kind, speed, honest, temper, strange)}


## What they ask a day: the place's wage, more for the quick and the pleasant, less for
## the slow and the sour; a thief asks a little less (a tell for the careful).
static func wage(kind: String, speed: int, honest: bool, temper: String, strange := "") -> int:
	var w := int((KINDS.get(kind, {}) as Dictionary).get("wage", 25))
	w += (speed - 1) * 8
	w += {"warm": 4, "flat": 0, "sour": -4}.get(temper, 0)
	if not honest:
		w -= 3
	if strange != "":
		w = int(round(w * 0.55))
	return maxi(8, w)


## The three asking at `kind`'s place today (decided by the day and the place, the same on
## every machine): [{slug, name, speed, honest, temper, strange, wage, refs}]. Those
## already working there do not ask again; the strange ones turn up now and then.
static func applicants(kind: String, key: String, day: int, taken: Array, seed := 0, asking := ASKING) -> Array:
	var pool: Array = []
	var odd: Array = []
	for slug in PEOPLE:
		if taken.has(slug) or not (PEOPLE[slug]["asks"] as Array).has(kind):
			continue
		if str(PEOPLE[slug].get("strange", "")) != "":
			odd.append(slug)
		else:
			pool.append(slug)
	pool.sort()
	# Anybody not in work asks when those who ask for this kind of work are few (the
	# staffroom's list was empty, playtest 21. 10.; "hardly anybody applied for any job",
	# the user 4. 11.): the work wanted first, then the rest.
	if pool.size() < asking:
		var more: Array = []
		for slug in PEOPLE:
			if not taken.has(slug) and not pool.has(slug) and str(PEOPLE[slug].get("strange", "")) == "":
				more.append(slug)
		more.sort()
		pool.append_array(more)
	var out: Array = []
	var h := absi(hash("%s|%s|%d|%d" % [kind, key, day, seed]))
	for i in mini(asking, pool.size()):
		var j := (h / (i * 7 + 1) + i * 5) % pool.size()
		var slug: String = pool[j]
		pool.remove_at(j)
		out.append(person(slug, kind, seed))
	# Every fourth day or so one of the two nobody quite remembers is among them.
	if not odd.is_empty() and (h / 97) % 4 == 0:
		var s2: String = odd[(h / 389) % odd.size()]
		if out.size() >= asking:
			out[asking - 1] = person(s2, kind, seed)
		else:
			out.append(person(s2, kind, seed))
	return out


## How many ask a day at a place (three, the user 4. 11.: "hardly anybody applies").
const ASKING := 5


## How many ask today: ASKING, and a developer camp's more (biz "dev_asking": scripts/dev/,
## Richard 1. 12. „spawni zaměstnance jakoby do náběru“).
static func asking(biz: Dictionary) -> int:
	return ASKING + maxi(0, int(biz.get("dev_asking", 0)))


static func person(slug: String, kind: String, seed := 0) -> Dictionary:
	var t := traits(slug, kind, seed)
	t["slug"] = slug
	t["name"] = str((PEOPLE.get(slug, {}) as Dictionary).get("name", slug.capitalize()))
	t["refs"] = refs(slug, t)
	return t


## What their references say (the honesty is never said; a thief's papers are thin).
static func refs(slug: String, t: Dictionary) -> Array:
	var out: Array = [SPEED_WORD[clampi(int(t["speed"]), 0, 2)], str(TEMPER_WORD.get(str(t["temper"]), ""))]
	match str(t.get("strange", "")):
		"night":
			out.append("Has worked here before.")
		"unseen":
			out.append("References: (left blank)")
		_:
			if not bool(t["honest"]):
				out.append(["Between jobs.", "Left the last place in a hurry.", "Can start today. Today."][absi(hash(slug)) % 3])
			else:
				out.append(["Six years at the JZD canteen.", "References from the Lesna pub.", "Worked the season at Pelhrimov."][absi(hash(slug)) % 3])
	return out


## The pay for a shift: a late one costs more.
static func shift_pay(p: Dictionary) -> int:
	var w := int(p.get("wage", 0))
	return int(round(w * LATE_PAY)) if str(p.get("shift", "day")) == "late" else w


# ── how an order went down (Papa's) ──────────────────────────────────────────

## An order's score 0..100 from its parts (each 0..1, or -1 when it has none): the wait,
## the build (the right things and counts), the cooking (golden, hot, not burnt).
static func score(wait: float, build: float, cook := -1.0) -> int:
	var parts: Array = [[wait, 0.3], [build, 0.35], [cook, 0.35]]
	var total := 0.0
	var weight := 0.0
	for p in parts:
		if float(p[0]) < 0.0:
			continue
		total += clampf(float(p[0]), 0.0, 1.0) * float(p[1])
		weight += float(p[1])
	return int(round(100.0 * total / maxf(0.001, weight)))


## The tip and the stars a score earns, and the guest's mood after it.
static func reward(score_pts: int, price: int) -> Dictionary:
	var stars := 1 + (1 if score_pts >= 65 else 0) + (1 if score_pts >= 88 else 0)
	var tip := 0
	if score_pts >= 95:
		tip = maxi(2, int(round(price * 0.5)))
	elif score_pts >= 80:
		tip = maxi(1, int(round(price * 0.3)))
	elif score_pts >= 65:
		tip = 1
	var mood := -2.0 + score_pts / 100.0 * 5.0
	return {"stars": stars, "tip": tip, "mood": mood}


## A fresh shift's tally: orders, the score summed, tips, the best and the worst order.
static func empty_shift() -> Dictionary:
	return {"orders": 0, "score": 0, "tips": 0, "stars": 0, "cost": 0.0, "best": {}, "worst": {}, "waste": 0, "lost": 0, "by_hands": 0, "opened": -1}


## What one unit of a good costs off the van (its pack's price over the pack).
static func unit_cost(kind: String, good: String) -> float:
	var d: Dictionary = goods(kind).get(good, {})
	return float(d.get("pack_cost", 0)) / float(maxi(1, int(d.get("pack", 1))))


## The shift's mark on the Z report (the brief of 20. 10.: "the grade of the day and what
## to do better, short and spurring on"): A to E from how the orders went, how many were
## served of those who came, and whether it paid; and the one thing to mend first.
static func day_grade(z: Dictionary) -> Dictionary:
	var n := int(z.get("orders", 0))
	var lost := int(z.get("lost", 0))
	if n <= 0 and lost <= 0:
		return {"grade": "-", "advice": "Nobody came. Open in the evening rush."}
	var avg := float(z.get("score", 0)) / float(maxi(1, n))
	var served := float(n) / float(maxi(1, n + lost))
	var profit := int(z.get("takings", 0)) - int(z.get("wages", 0)) - int(round(float(z.get("cost", 0.0))))
	var pts := avg * 0.55 + served * 45.0 - (8.0 if profit < 0 else 0.0)
	var grade := "E"
	for g in [["A", 86.0], ["B", 74.0], ["C", 62.0], ["D", 50.0]]:
		if pts >= float(g[1]):
			grade = str(g[0])
			break
	var advice := "A good shift. Same again tomorrow."
	if served < 0.75:
		advice = "Too many went away unserved. Another pair of hands for the rush."
	elif avg < 60.0:
		var worst: Dictionary = z.get("worst", {})
		advice = "The orders went out poor. Mind the %s." % str(worst.get("what", "orders")).to_lower() if not worst.is_empty() else "The orders went out poor."
	elif int(z.get("waste", 0)) > 6:
		advice = "Too much ended up in the bin."
	elif profit < 0:
		advice = "The wages ate the takings. Fewer hands, or more guests."
	elif grade == "A":
		advice = "The best in the district. Keep it so."
	return {"grade": grade, "advice": advice}


# ── Papa's frame (the brief of 21. 10.) ──────────────────────────────────────

## The menu of each place (the books' MENU page): what can be switched off so the guests
## do not order it ([id, label, the place's own: never off]). Nothing to unlock: only
## switches. The tickets of each place leave out what is off.
const MENU := {
	"corn": [["cob", "Corn on the cob", false], ["tea", "Iced tea", false], ["limo", "Lemonade in a bag", false]],
	# (24. 11., "od základu": the fourth is what it costs to put on the menu, bought in the
	# books or in Boss 98; 0, or the place's own line, is there from the start.)
	"pub": [["beer", "Draught beer", true, 0], ["kofola", "Kofola", false, 80], ["rum", "Rum", false, 120], ["zelena", "Zelena", false, 120], ["slivovice", "Slivovice", false, 140]],
	# The bistro from one dish (24. 11.: "Klobása z grilu"): the grill and the pass, then the
	# rest in the order of how much there is to it.
	"rest": [["sausage", "Grilled sausage", true, 0], ["soup", "Soup of the day", false, 150], ["drinks", "Bottled drinks", false, 90],
		["goulash", "Goulash and dumplings", false, 300], ["fries", "Chips", false, 360], ["smazak", "Fried cheese", false, 240]],
	"vecerka": [["bread", "Bread and rolls", true], ["salami", "Salami", false], ["milk", "Milk", false], ["pickles", "Pickles", false], ["beer", "Beer", false], ["icecream", "Ice cream", false],
		["sweets", "Sweets", false], ["veg", "Fruit and veg", false], ["soap", "Soap and paper", false], ["cards", "Playing cards", false], ["magazine", "Magazines", false],
		["rum", "Tuzemak", false], ["cigs", "Cigarettes", false], ["deli", "The deli counter", false]],
	# The bowling from its lanes (24. 11.); the bar's things bought one by one.
	"bowl": [["games", "Lanes and shoes", true, 0], ["kofola", "Kofola", false, 80], ["crisps", "Crisps", false, 60], ["tatranka", "Tatranka", false, 60],
		["hotdog", "Hot dog", false, 160], ["pickled", "Utopenec", false, 90], ["beer", "Draught beer", false, 220]],
}
## What a menu switch covers when it is not the item's own name (the Jednota's bread is the
## rolls too, its deli all three cuts; the pub's beer is all three pours).
const MENU_COVERS := {
	"vecerka": {"roll": "bread", "deli_salami": "deli", "deli_cheese": "deli", "deli_bread": "deli"},
	"pub": {"hladinka": "beer", "snyt": "beer", "mliko": "beer"},
	"rest": {"kofola": "drinks", "malinovka": "drinks"},
	"bowl": {"sausage": "hotdog", "roll": "hotdog"},
}


## Every line of a place's menu that has to be bought (a price over 0), for an old place's
## books that had them all (actions._biz_upgrade).
static func priced_lines(kind: String) -> Array:
	var out: Array = []
	for row in MENU.get(kind, []):
		if not bool(row[2]) and row.size() > 3 and int(row[3]) > 0:
			out.append(str(row[0]))
	return out


## The pub's games bought as gear since 24. 11.; an older pub had them from the start.
const PUB_GAMES := ["darts", "cards", "slot"]


## What must be on the menu before a line can be bought (the fried cheese comes with chips).
const MENU_NEEDS := {"rest": {"smazak": "fries"}}


## The menu line a dish, drink or good falls under (MENU_COVERS), and its row ([] when none).
static func menu_switch(kind: String, item: String) -> String:
	return str((MENU_COVERS.get(kind, {}) as Dictionary).get(item, item))


static func menu_row(kind: String, item: String) -> Array:
	var sw := menu_switch(kind, item)
	for row in MENU.get(kind, []):
		if str(row[0]) == sw:
			return row
	return []


## What putting the line on the menu costs (0: there from the start).
static func menu_price(kind: String, item: String) -> int:
	var row := menu_row(kind, item)
	if row.is_empty() or bool(row[2]) or row.size() < 4:
		return 0
	return int(row[3])


static func menu_needs(kind: String, item: String) -> String:
	return str((MENU_NEEDS.get(kind, {}) as Dictionary).get(menu_switch(kind, item), ""))


## Whether the place has the line at all: from the start, or bought. A place whose books are
## older than 24. 11. (no "menu_bought") keeps everything it had.
static func menu_owned(kind: String, site: Dictionary, item: String) -> bool:
	if menu_price(kind, item) == 0 or not site.has("menu_bought"):
		return true
	return (site["menu_bought"] as Array).has(menu_switch(kind, item))


## Whether `item` (a dish, a drink, a good) is on the menu of a place (`site`: its books): had
## (menu_owned) and not ticked off.
static func menu_on(kind: String, site: Dictionary, item: String) -> bool:
	var sw := menu_switch(kind, item)
	if not menu_owned(kind, site, sw):
		return false
	for row in MENU.get(kind, []):
		if str(row[0]) == sw and bool(row[2]):
			return true
	return not (site.get("menu_off", []) as Array).has(sw)


## A station the place has the use of now (its `gear` bought; of its `menu` lines at least one
## had and on): a shut one has no tab, cannot be stepped up to and stands empty.
static func station_open(kind: String, site: Dictionary, st: Dictionary) -> bool:
	if st.has("gear") and not has_gear(site, str(st["gear"])):
		return false
	var items: Array = st.get("menu", [])
	if items.is_empty() or kind == "":
		return true
	for it in items:
		if menu_on(kind, site, str(it)):
			return true
	return false


## Nothing ticked on the menu (the user 9. 11.: "let me not sell corn at the stand; selling
## nothing the stand is shut, no light, nobody comes"; only a place with no line it must keep).
static func sells_nothing(kind: String, site: Dictionary) -> bool:
	var rows: Array = MENU.get(kind, [])
	if rows.is_empty():
		return false
	for row in rows:
		if menu_on(kind, site, str(row[0])):
			return false
	return true


## Last orders this long (game minutes) before a place shuts: the bell, and nobody new
## orders; who already ordered waits to the end of their patience, past the closing hour.
const LAST_ORDERS_MIN := 30


## The minute of the day of last orders: the day shift's, or the late shift's.
static func last_orders_at(late: bool) -> int:
	return (LATE_CLOSE if late else DAY_CLOSE) * 60 - LAST_ORDERS_MIN


## A run of good orders (Papa's combo): from three in a row, a little on top of the tip,
## more the longer the run (the money the stand gets for a cob is two dollars: a dollar).
const COMBO_FROM := 3


static func combo_bonus(combo: int, price: int) -> int:
	if combo < COMBO_FROM:
		return 0
	return maxi(1, int(round(float(price) * 0.1 * float(mini(combo - COMBO_FROM + 1, 5)))))


## The shift's mark so far (the frame shows it all the time): A to E from the orders served
## and who went away unserved, and the average stars. {grade, stars (0..3), orders}.
static func shift_mark(shift: Dictionary) -> Dictionary:
	var n := int(shift.get("orders", 0))
	var lost := int(shift.get("lost", 0))
	if n <= 0 and lost <= 0:
		return {"grade": "-", "stars": 0.0, "orders": 0}
	var avg := float(shift.get("score", 0)) / float(maxi(1, n))
	var served := float(n) / float(maxi(1, n + lost))
	var pts := avg * 0.55 + served * 45.0
	var grade := "E"
	for g in [["A", 86.0], ["B", 74.0], ["C", 62.0], ["D", 50.0]]:
		if pts >= float(g[1]):
			grade = str(g[0])
			break
	return {"grade": grade, "stars": float(shift.get("stars", 0)) / float(maxi(1, n)), "orders": n}
