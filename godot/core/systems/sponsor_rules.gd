extends RefCounted

## A sandbox camp's sponsors (Richard 25. 11. and 1. 12., docs/DESIGN.md "Round 5"): an offer in
## CampMail; accepted, a billboard is in Builder 98 for nothing, anywhere on the land (2x1). Every
## Monday the sponsor pays for the week's views: the guests who really saw it („aby se nepodvádělo,
## že ho dáš pryč do lesa“). Guests staying near it lose a little mood (it spoils the view).
## Pure: the books are `state.offers["sponsors"]`:
##   {"deals": [{"id": sponsor, "day": accepted, "board": "x:y" or "", "earned": dollars so far}],
##    "views": {"x:y": guests this week}, "seen": {"x:y": {party id: day}},
##    "paid": [[day, sponsor, "x:y", views, dollars], ...] the last PAID_KEPT Mondays' collections,
##    "paid_day": the last Monday paid (a week is never paid twice: a load on a Monday)}
## (the agency's page shows the leases and the collections: browser_app "{{billboards}}").
## (scripts/camp/sponsor_ledger.gd counts, actions write.)

## [id, the company, its poster] (Grok, approved 1. 12.).
const SPONSORS := [
	["lemonade", "Slunko Lemonade", "res://assets/textury/camp/sponsor_lemonade.png"],
	["beer", "Lesna Brewery", "res://assets/textury/camp/sponsor_beer.png"],
	["petrol", "Hlubocany Petrol", "res://assets/textury/camp/sponsor_petrol.png"],
	["insurance", "Jistota Insurance", "res://assets/textury/camp/sponsor_insurance.png"],
	["dairy", "Hlubocany Dairy", "res://assets/textury/camp/sponsor_dairy.png"],
]
const TYPE := "billboard"
## A guest sees it within this many tiles of its tiles (once a day a party, every head of it).
const VIEW_TILES := 5.0
## Staying this near it costs mood, this much a game hour.
const MOOD_TILES := 3.0
const MOOD_PER_HOUR := 1.5
## Dollars a head that saw it, paid each Monday.
const PER_VIEW := 2
## Collections kept for the agency's page.
const PAID_KEPT := 30


static func sponsor(id: String) -> Array:
	for s in SPONSORS:
		if str(s[0]) == id:
			return s
	return []


## The books, with every part there.
static func books(offers: Dictionary) -> Dictionary:
	var b: Dictionary = offers.get("sponsors", {}) if offers.get("sponsors", {}) is Dictionary else {}
	for k in ["deals", "views", "seen", "paid"]:
		if not b.has(k):
			b[k] = [] if k == "deals" or k == "paid" else {}
	return b


## Deals accepted whose billboard is not built yet.
static func unplaced(b: Dictionary) -> int:
	var n := 0
	for d in b.get("deals", []):
		if str((d as Dictionary).get("board", "")) == "":
			n += 1
	return n


## The sponsor of the board at `key`: its deal's, or the one it is about to take (the oldest deal
## without a board); "" none.
static func of_board(b: Dictionary, key: String) -> String:
	for d in b.get("deals", []):
		if str((d as Dictionary).get("board", "")) == key:
			return str(d["id"])
	for d in b.get("deals", []):
		if str((d as Dictionary).get("board", "")) == "":
			return str(d["id"])
	return ""


## The sponsor a week's offer comes from: the ones without a deal first, in turn by the week.
static func next_sponsor(b: Dictionary, week: int) -> String:
	var taken := {}
	for d in b.get("deals", []):
		taken[str((d as Dictionary).get("id", ""))] = true
	var free: Array = []
	for s in SPONSORS:
		if not taken.has(str(s[0])):
			free.append(str(s[0]))
	if free.is_empty():
		return ""
	return str(free[week % free.size()])


## A party between tiles `from` and `to` (its last place and where it is going) sees a board at
## `at`: the nearest point of that way within VIEW_TILES.
static func sees(from: Vector2i, to: Vector2i, at: Vector2) -> bool:
	return _to_way(Vector2(from), Vector2(to), at) <= VIEW_TILES


## A party staying at `tile` is near enough to have its view spoilt.
static func spoilt(tile: Vector2i, at: Vector2) -> bool:
	return Vector2(tile).distance_to(at) <= MOOD_TILES


static func pay(views: int) -> int:
	return maxi(0, views) * PER_VIEW


## The boards standing (their keys) and the deals made one: a board without a deal takes the
## oldest deal still without a board; a deal whose board is gone ends (its sponsor pays no more).
## Whether anything changed.
static func reconcile(b: Dictionary, boards: Array) -> bool:
	var changed := false
	var deals: Array = b["deals"]
	for i in range(deals.size() - 1, -1, -1):
		var k := str((deals[i] as Dictionary).get("board", ""))
		if k != "" and not boards.has(k):
			deals.remove_at(i)
			(b["views"] as Dictionary).erase(k)
			(b["seen"] as Dictionary).erase(k)
			changed = true
	for k in boards:
		var has := false
		for d in deals:
			if str((d as Dictionary).get("board", "")) == str(k):
				has = true
		if has:
			continue
		for d in deals:
			if str((d as Dictionary).get("board", "")) == "":
				d["board"] = str(k)
				changed = true
				break
	return changed


## A party saw the board at `key`: once a day a party, every head of it. False when it had today.
static func see(b: Dictionary, key: String, party: int, day: int, heads: int) -> bool:
	var seen: Dictionary = (b["seen"] as Dictionary).get(key, {})
	if int(seen.get(str(party), -1)) == day:
		return false
	seen[str(party)] = day
	b["seen"][key] = seen
	b["views"][key] = int((b["views"] as Dictionary).get(key, 0)) + maxi(1, heads)
	return true


## Monday `day`: each standing board's week, [sponsor, key, views, dollars], its count from nought
## again, the collection kept (`paid`) and added to its deal's `earned`.
static func week(b: Dictionary, day: int) -> Array:
	var out: Array = []
	for d in b["deals"]:
		var k := str((d as Dictionary).get("board", ""))
		if k == "":
			continue
		var v := int((b["views"] as Dictionary).get(k, 0))
		out.append([str(d["id"]), k, v, pay(v)])
		d["earned"] = int((d as Dictionary).get("earned", 0)) + pay(v)
		(b["paid"] as Array).append([day, str(d["id"]), k, v, pay(v)])
		b["views"][k] = 0
	while (b["paid"] as Array).size() > PAID_KEPT:
		(b["paid"] as Array).pop_front()
	b["seen"] = {}
	b["paid_day"] = day
	return out


## Monday `day` is to be paid: a Monday (days 8, 15...) after the last one paid.
static func payday(b: Dictionary, day: int) -> bool:
	return day > 1 and (day - 1) % 7 == 0 and day > int(b.get("paid_day", 0))


static func _to_way(a: Vector2, b: Vector2, p: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return a.distance_to(p)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return (a + ab * t).distance_to(p)
