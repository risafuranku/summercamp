extends Node

## The month's books (DESIGN.md §11.1). The camp is yours from day 1 (core/systems/
## season.gd: 19 September to 19 October 1998); at 08:00 on day 31 the district's man
## comes to see whether it is open and paying, and Vera comes out on the first bus for
## it (her last mail: "I will count them myself"). This node keeps what they will read:
## the till at the start, what came at night and how often you were hurt, the jobs left
## for the electrician, and the reviews. At 08:00 on day 31 main asks for the report
## (report()) and shows scripts/ui/week_report_screen.gd.
##
## The verdict is a plain grade of money, reviews and nights. The coda under it is the
## found-CD part: Vera counts the guests herself, and the count depends on what you let in.

const LANG := preload("res://scripts/lang.gd")
const RETURN_DAY := Season.RETURN_DAY
const RETURN_HOUR := 8.0

const ENEMY_NAMES := {
	"silent_man": "the Silent Man",
	"tourist": "the Tourist",
	"girl": "the Girl",
	"whistler": "the Whistler",
	"child": "the Extra Child",
	"basket": "the Basket Man",
	"stalker": "the Antlered Man",
}

var start_money := 0
## What stood in the camp the day it was yours, at what it costs to build (main._camp_value).
var start_built := 0
var closed := false          # the report has been shown; the camp runs on (endless)
var _nights: Dictionary = {} # night index (String) -> Array of enemy ids
var _hits := 0
var _damage := 0
var _jobs_left := 0
var _paged := false


func reset(money: int) -> void:
	start_money = money
	start_built = 0
	closed = false
	_nights.clear()
	_hits = 0
	_damage = 0
	_jobs_left = 0
	_paged = false


func note_enemy(enemy_id: String, night_index: int) -> void:
	var key := str(night_index)
	var list: Array = _nights.get(key, [])
	if not list.has(enemy_id):
		list.append(enemy_id)
	_nights[key] = list


## Nights on which anything came, so far.
func nights_visited() -> int:
	var n := 0
	for key in _nights.keys():
		if not (_nights[key] as Array).is_empty():
			n += 1
	return n


## Different kinds of thing that have come, so far.
func kinds_seen() -> int:
	var kinds := {}
	for key in _nights.keys():
		for id in _nights[key]:
			kinds[id] = true
	return kinds.size()


func note_hit(amount: int) -> void:
	_hits += 1
	_damage += maxi(0, amount)


## Night jobs still open at dawn: the electrician's or nobody's.
func note_jobs_left(count: int) -> void:
	_jobs_left += maxi(0, count)


## True once, on the morning of day 31 before the bus: the pager line.
func should_page(day: int, hours: float) -> bool:
	if closed or _paged or day < RETURN_DAY or hours < 6.5:
		return false
	_paged = true
	return true


func is_due(day: int, hours: float) -> bool:
	return not closed and (day > RETURN_DAY or (day == RETURN_DAY and hours >= RETURN_HOUR))


## Guests the camp has had: every one that left a review (not those who gave up at the
## gate) and those staying now.
static func hosted_count(state) -> int:
	if state == null:
		return 0
	var n := 0
	for r_any in state.guest_reviews:
		if r_any is Dictionary and not bool((r_any as Dictionary).get("gave_up", false)):
			n += 1
	return n + (state.guests as Array).size()


## Everything the report screen needs. `state` is the GameState, `built` what stands in the
## camp now at what it costs to build.
func report(state, built := 0) -> Dictionary:
	var money := int(state.money) if state != null else 0
	var reviews: Array = state.guest_reviews if state != null else []
	var hosted := hosted_count(state)
	var rated := 0
	var stars := 0.0
	var gave_up := 0
	var stormed := 0
	for r_any in reviews:
		if not (r_any is Dictionary):
			continue
		var r: Dictionary = r_any
		if bool(r.get("gave_up", false)):
			gave_up += 1
			continue
		if bool(r.get("stormed_off", false)):
			stormed += 1
		if r.has("rating"):
			rated += 1
			stars += float(r.get("rating", 0))
	var avg := stars / float(rated) if rated > 0 else 0.0

	var tally: Dictionary = {}
	var visited := 0
	for key in _nights.keys():
		var list: Array = _nights[key]
		if list.is_empty():
			continue
		visited += 1
		for id in list:
			tally[id] = int(tally.get(id, 0)) + 1
	var delta := money - start_money
	# Open and paying: money put into the camp is not money lost (a full camp that spent its
	# takings on cabins was graded under an empty one that never spent a crown).
	var put_in := maxi(0, built - start_built)
	var worth := delta + put_in
	var score := 0
	score += 2 if worth >= 4000 else (1 if worth >= 0 else -1)
	if rated > 0:
		score += 2 if avg >= 3.8 else (1 if avg >= 3.0 else (-1 if avg < 2.3 else 0))
	score -= 1 if gave_up + stormed >= 8 else 0
	score -= 1 if _hits >= 20 else 0
	score -= 1 if _jobs_left >= 10 else 0
	var grade := "good" if score >= 3 else ("poor" if score <= 0 else "fair")
	# Nobody ever stayed: that is no open camp, whatever is in the till.
	if hosted == 0:
		grade = "poor"

	return page({"grade": grade, "hosted": hosted, "avg": avg, "rated": rated, "gave_up": gave_up,
		"stormed": stormed, "visited": visited, "tally": tally, "start": start_money, "money": money,
		"put_in": put_in, "hits": _hits, "jobs": _jobs_left})


## The host scores the month once. The figures fit in one fact. Rebuild the human
## parts here so a Czech reader gets their own currency, nouns and Vera's count.
func page(figures: Dictionary) -> Dictionary:
	var grade := str(figures.grade)
	var hosted := int(figures.hosted)
	var visited := int(figures.visited)
	var tally: Dictionary = figures.tally
	var opened := int(figures.start)
	var money := int(figures.money)
	var delta := money - opened
	var hits := int(figures.hits)
	var jobs := int(figures.jobs)
	var came: Array = []
	for id in ["silent_man", "tourist", "girl", "whistler", "child", "basket", "stalker"]:
		if tally.has(id):
			var n := int(tally[id])
			came.append("%s%s" % [tr(str(ENEMY_NAMES[id])), (" x%d" % n) if n > 1 else ""])
	var nights := RETURN_DAY - 1

	var verdict := ""
	match grade:
		"good":
			verdict = "The books balance and the guests write nice things. The district has withdrawn the sale; Agrostroj can build their mill somewhere else. The winter is yours, if you want it."
		"fair":
			verdict = "We are down in places, but standing, and the district says a camp that is open is a camp that is open. The sale is off, for now. Stay on into the winter, if you can bear it."
		_:
			verdict = "I have read the reviews and the bank statement, and so has the district. They will recommend the sale. Agrostroj's men were here on Friday with their pegs and their tape. It was never your fault. Your bus is at ten."

	var coda := ""
	if visited == 0:
		coda = LANG.f("I counted them myself. %d in the book, %d at breakfast. I counted twice, because it is never right.", [hosted, hosted])
	elif tally.has("stalker"):
		coda = LANG.f("I counted them myself. %d in the book, %d at breakfast. One of them was standing by the fence, facing the office. He was your uncle's too.", [hosted, hosted + 1])
	else:
		coda = LANG.f("I counted them myself. %d in the book, %d at breakfast. It was like that when your uncle ran it.", [hosted, hosted + 1])

	var rows: Array = [
		["Takings", "%s$%d   (started with $%d, $%d in the till)" % ["+" if delta >= 0 else "-", absi(delta), opened, money]],
		["Put into the camp", "$%d" % int(figures.put_in)],
		["Guests hosted", "%d   reviews %s   turned away %d   stormed off %d" % [hosted, LANG.f("%.1f stars", float(figures.avg)) if int(figures.rated) > 0 else tr("none"), int(figures.gave_up), int(figures.stormed)]],
		["Nights", "%d   something came on %d   quiet %d" % [nights, mini(visited, nights), maxi(0, nights - visited)]],
		["What came", ", ".join(came) if not came.is_empty() else "nothing you could see"],
		["You were hurt", LANG.f("%d times", hits) if hits != 1 else tr("once")],
		["Left for morning", "%d night jobs" % jobs if jobs != 1 else "1 night job"],
	]
	return {"grade": grade, "rows": rows, "verdict": verdict, "coda": coda, "figures": figures}


func export_state() -> Dictionary:
	return {"start_money": start_money, "start_built": start_built, "closed": closed, "nights": _nights.duplicate(true),
		"hits": _hits, "damage": _damage, "jobs_left": _jobs_left, "paged": _paged}


func import_state(data: Dictionary) -> void:
	start_money = int(data.get("start_money", start_money))
	start_built = int(data.get("start_built", 0))
	closed = bool(data.get("closed", false))
	var n = data.get("nights", {})
	_nights = (n as Dictionary).duplicate(true) if n is Dictionary else {}
	_hits = int(data.get("hits", 0))
	_damage = int(data.get("damage", 0))
	_jobs_left = int(data.get("jobs_left", 0))
	_paged = bool(data.get("paged", false))
