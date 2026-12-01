extends Node

## Headless check for a sandbox camp's sponsors (core/systems/sponsor_rules.gd,
## scripts/camp/sponsor_ledger.gd, email_manager.offer_sponsor; Richard 1. 12.: paid for the views
## „aby se nepodvádělo, že ho dáš pryč do lesa“, „Ruší náladu kolem“): the sponsors in turn, the
## letter and its acceptance (the deal, the yes in Sent Items, once), a board given its deal and
## the deal ended with the board, views on the way past (once a day a party) and none for a board
## in the woods, mood lost staying by it, Monday's pay into the till and the sponsor's letter.
## This node stands for main (the ledger asks it whether the game runs).
##
##   godot --headless --path godot res://tools/sponsor_check.tscn

const RULES := preload("res://core/systems/sponsor_rules.gd")
const LEDGER := preload("res://scripts/camp/sponsor_ledger.gd")

var _gameplay_started := true
var _menu_mode := false
var _time_of_day_hours := 10.0
var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	var st = CoreRoot.get_state()
	st.offers = {}
	st.grid.init_dimensions(40, 40, 4.0)
	st.grid.cells.clear()
	st.guests.clear()
	EmailManager.reset_runtime(true)
	var act = CoreRoot.actions

	# The rules.
	var b := RULES.books({})
	_expect(RULES.next_sponsor(b, 0) == "lemonade" and RULES.next_sponsor(b, 1) == "beer", "the sponsors in turn")
	_expect(RULES.sees(Vector2i(0, 0), Vector2i(10, 0), Vector2(5, 3)) and not RULES.sees(Vector2i(0, 0), Vector2i(10, 0), Vector2(5, 9)), "seen from a way passing it, not from afar")
	_expect(RULES.pay(40) == 40 * RULES.PER_VIEW, "the pay a view")

	# The letter and its acceptance.
	_expect(EmailManager.offer_sponsor(3, 10, "beer"), "the brewery's letter")
	EmailManager._deliver_due_mails(1 << 30)
	var mail: Dictionary = EmailManager.inbox.back() if not EmailManager.inbox.is_empty() else {}
	_expect(str(mail.get("offer", "")) == "sponsor|beer" and (mail.get("offer_links", []) as Array).size() == 1 and str(mail.get("body", "")).contains("Yes, put our billboard up"), "its letter with the line that accepts it")
	_expect(EmailManager.accept_offer(mail) and not EmailManager.accept_offer(mail), "accepted once")
	b = act.sponsor_books()
	_expect((b["deals"] as Array).size() == 1 and RULES.unplaced(b) == 1 and EmailManager.sent.size() == 1, "a deal waiting for its board, the yes in Sent Items (%s)" % [b])
	_expect(RULES.of_board(b, "20:20") == "beer", "a board about to stand is the brewery's")

	# A board by the path and one in the woods (a second deal for it).
	act.sponsor_deal("dairy", 3)
	_board(Vector2i(20, 20))
	_board(Vector2i(2, 36))
	var ledger = LEDGER.new()
	ledger.main = self
	add_child(ledger)
	ledger.tick(3, 5)
	b = act.sponsor_books()
	var by_key := {}
	for d in b["deals"]:
		by_key[str(d["board"])] = str(d["id"])
	_expect(by_key.get("20:20", "") == "beer" and by_key.get("2:36", "") == "dairy", "each board its deal (%s)" % [b["deals"]])

	# Guests: a family walking past the path's board, a quiet guy staying by it, pickers far off.
	st.guests = [
		{"id": 1, "status": "active", "party_size": 4, "mood": 70.0, "tile": "14:21", "activity": {"from": "14:21", "to": "28:21"}},
		{"id": 2, "status": "active", "party_size": 1, "mood": 70.0, "tile": "21:22", "activity": {"from": "21:22", "to": "21:22"}},
		{"id": 3, "status": "active", "party_size": 3, "mood": 70.0, "tile": "30:5", "activity": {"from": "30:5", "to": "32:8"}},
	] as Array[Dictionary]
	ledger.tick(3, 60)
	ledger.tick(3, 60)
	b = act.sponsor_books()
	_expect(int(b["views"].get("20:20", 0)) == 5 and int(b["views"].get("2:36", 0)) == 0, "views: five by the path (once a day), none in the woods (%s)" % [b["views"]])
	_expect(float(st.guests[1]["mood"]) < 70.0 and float(st.guests[0]["mood"]) == 70.0, "the one staying by it lost mood, the passers-by not (%s %s)" % [st.guests[1]["mood"], st.guests[0]["mood"]])
	ledger.tick(4, 5)
	b = act.sponsor_books()
	_expect(int(b["views"].get("20:20", 0)) == 10, "the next day seen again (%s)" % [b["views"]])

	# Monday: paid, a letter, the count from nought.
	var money := int(CoreRoot.get_money())
	var letters := EmailManager.inbox.size()
	ledger.tick(8, 5)
	b = act.sponsor_books()
	_expect(int(CoreRoot.get_money()) - money == RULES.pay(10) and EmailManager.inbox.size() == letters + 2, "Monday: $%d paid, two letters (%d, %d)" % [RULES.pay(10), int(CoreRoot.get_money()) - money, EmailManager.inbox.size() - letters])
	_expect(int(b["views"].get("20:20", -1)) == 5, "the week's count from nought, Monday's own views on it (%s)" % [b["views"]])
	var paid: Array = b["paid"]
	var brewery := {}
	for d in b["deals"]:
		if str(d["id"]) == "beer":
			brewery = d
	_expect(paid.size() == 2 and int(paid[0][0]) == 8 and int(brewery.get("earned", 0)) == RULES.pay(10), "the collections kept, the brewery's earnings (%s, %s)" % [paid, brewery])

	# Monday again (a load on it): not paid twice.
	var again := int(CoreRoot.get_money())
	ledger.tick(8, 5)
	_expect(int(CoreRoot.get_money()) == again and not RULES.payday(act.sponsor_books(), 8) and RULES.payday(act.sponsor_books(), 15), "a week is never paid twice")

	# The board pulled down: its deal ends.
	for c in [Vector2i(20, 20), Vector2i(21, 20)]:
		st.grid.cells.erase(c)
	ledger.tick(8, 5)
	b = act.sponsor_books()
	_expect((b["deals"] as Array).size() == 1 and str(b["deals"][0]["id"]) == "dairy", "the brewery's deal ended with its board (%s)" % [b["deals"]])
	ledger.free()

	if _failures.is_empty():
		print("SPONSOR CHECK: PASS")
	else:
		print("SPONSOR CHECK: FAIL")
		for f in _failures:
			print("  - " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _board(o: Vector2i) -> void:
	for c in [o, o + Vector2i(1, 0)]:
		CoreRoot.get_state().grid.occupy_cell(c, "billboard", "bb%d_%d" % [o.x, o.y], o, Vector2i(2, 1))


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
