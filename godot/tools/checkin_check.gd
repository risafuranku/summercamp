extends SceneTree

## Headless check of the reception desk (scripts/reception/checkin_desk.gd):
##
##   godot --headless --path godot --script res://tools/checkin_check.gd
##
## With a fake key board and check-in call:
## - a booked guest's papers come across; the wrong key comes back; returning the
##   papers unstamped or unwritten bounces them; written, keyed and stamped CHECKED IN
##   they go, the register has the row and the check-in is called once;
## - a key for a room that is not made up comes back;
## - REFUSED and the papers back: refused is emitted, nothing written;
## - the stranger (no slip): written, keyed, stamped in -> stranger_admitted, his row red
##   the next day; stamped REFUSED -> stranger_refused;
## - the key board: every key gets a hook, labels move and swap, the hooks are saved,
##   a demolished lodging's label comes off.

## (Loaded at run time: the desk names the autoloads, which a --script run has not got when it
## compiles what it preloads.)
var DESK = null

var _failures: Array = []
var _calls: Array = []
var _events: Array = []
var _ready_keys := {"9:6": true, "11:6": false, "12:6": true}


func _initialize() -> void:
	DESK = load("res://scripts/reception/checkin_desk.gd")
	_run.call_deferred()


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)


# One fixed amount of game time. Forty idle frames can be less than a
# guest's step on a fast machine or more than an entire check-in on a busy one.
func _advance(desk, sec := 0.85, fps := 60) -> void:
	var frames := ceili(sec * fps)
	for i in frames:
		desk._process(sec / frames)


func _keys() -> Array:
	var out: Array = []
	for k in _ready_keys.keys():
		out.append({"key": k, "label": "Tent " + k, "kind": "tent", "ready": _ready_keys[k], "held": false})
	return out


func _guest(id: int, key: String) -> Dictionary:
	return {"id": id, "name": "Pepa", "party_size": 1, "stay_nights": 2, "rooms": [{"key": key, "label": "Tent " + key, "ready": _ready_keys[key]}],
		"sprite_path": "res://assets/textury/npc/host2.png", "card": {"surname": "NOVAK", "first": "JOSEF", "born": "1.1.1950", "number": "AB 123456", "town": "JIHLAVA", "valid": "1.1.2005"}}


func _move(desk, at: Vector2) -> void:
	desk.pointer = at
	desk.sample_pointer()


func _click(desk, at: Vector2) -> void:
	_move(desk, at)
	desk.press_at(at)
	desk.release_at(at + Vector2(1, 0))


func _clicks() -> void:
	var d = DESK.new()
	d.mode_3d = true
	_ready_keys["9:6"] = true
	d.key_board_provider = _keys
	d.check_in_call = func(id: int):
		_calls.append(id)
		return {"ok": true}
	root.add_child(d)
	d.set_process(false)
	d.open_desk(_guest(8, "9:6"), 3)
	_advance(d)
	var at := Vector2(265, 211)
	_move(d, at)
	_advance(d, 0.1)
	_expect(not d._prints.visible, "no flash crossing a card")
	_advance(d, 0.4)
	_expect(d._prints.visible and d._prints._paper == "card", "a still pointer reads the card")
	_click(d, at)
	_expect(d._paper_pos("card") == Vector2(222, 186), "the paper stays under the fingertip")
	_expect(d.carrying() and not d._prints.visible and d.held_picture() != null, "click lifts the card and folds its close look")
	_expect(d.put_down() and d.holding_nothing() and d._paper_pos("card") == Vector2(222, 186), "put back without writing")
	_click(d, at)
	_click(d, Vector2(95, 173))
	_expect(d.holding_nothing() and d._p.written_card, "two clicks write one paper")
	_move(d, Vector2(251, 157))
	d.press_at(Vector2(545, 376))
	_move(d, Vector2(157, 202))
	d.release_at(Vector2(354, 427))
	_expect(d.holding_nothing() and d._p.written_slip, "one drag still writes the other paper")
	_move(d, Vector2(157, 202))
	_advance(d, 0.45)
	_expect(d._prints.visible and d._prints._paper == "slip", "read the slip on the book")
	d.debug_do("stamp_in")
	var hook: Vector2 = d._key_pos("9:6")
	_expect(d._thing_at(hook + Vector2(1, 5)) == "", "no ghost key under the top of a closed desk")
	d.pointer_on_board = true
	_move(d, hook - Vector2(0, 7))
	_advance(d, 0.3)
	_expect(d._prints.visible and d._prints._paper == "key:9:6", "read the full tag on the key")
	_click(d, hook - Vector2(0, 7))
	d.pointer_on_board = false
	_expect(d.carrying() and d._drag == "key:9:6", "a key can be picked up with a click")
	_click(d, Vector2(205, 43))
	_expect(d._all_keys_given(), "another click hands it across")
	_click(d, Vector2(160, 191))
	_click(d, Vector2(200, 39))
	_click(d, Vector2(88, 179))
	_click(d, Vector2(188, 42))
	_advance(d)
	_expect(_calls.count(8) == 1 and d.current_guest_id() == -999, "the papers and key belong to group eight")
	d.queue_free()
	await process_frame


func _run() -> void:
	var desk = DESK.new()
	desk.key_board_provider = _keys
	desk.check_in_call = func(id: int):
		_calls.append(id)
		return {"ok": true}
	desk.next_guest_provider = func(): return {}
	desk.checked_in.connect(func(id): _events.append("in:%d" % id))
	desk.refused.connect(func(id): _events.append("refused:%d" % id))
	desk.stranger_admitted.connect(func(): _events.append("stranger_in"))
	desk.stranger_refused.connect(func(): _events.append("stranger_out"))
	root.add_child(desk)
	desk.set_process(false)
	await process_frame

	# A booked guest.
	desk.open_desk(_guest(1, "9:6"), 1)
	_advance(desk)
	_expect(desk.current_guest_id() == 1, "the guest is at the counter")
	desk.debug_do("wrong_key")
	_expect((desk._p["keys_given"] as Array).is_empty(), "the wrong key comes back")
	desk.debug_do("give")
	_expect(_calls.is_empty() and desk._p.get("card_on_desk", false), "unstamped papers bounce back")
	desk.debug_do("stamp_in")
	desk.debug_do("give")
	_expect(_calls.is_empty(), "papers bounce while nobody is written in")
	desk.debug_do("write")
	desk.debug_do("give")
	_expect(_calls.is_empty(), "papers bounce without the key")
	desk.debug_do("key")
	desk.debug_do("give")
	_advance(desk)
	_expect(_calls == [1], "the check-in is called once")
	_expect(_events.has("in:1"), "checked_in is emitted")
	_expect(desk.history().size() == 1 and str(desk.history()[0]["name"]) == "NOVAK J.", "the register has the row")

	# A room that is not made up.
	desk.open_desk(_guest(2, "11:6"), 1)
	_advance(desk)
	desk.debug_do("key")
	_expect((desk._p["keys_given"] as Array).is_empty(), "the key of an unready room comes back")
	desk.debug_do("stamp_out")
	desk.debug_do("give")
	_advance(desk)
	_expect(_events.has("refused:2"), "REFUSED sends them off")
	_expect(desk.history().size() == 1, "a refused guest is not written in")

	# The stranger.
	var s := {"id": -77, "stranger": true, "name": "", "party_size": 1, "stay_nights": 1, "rooms": [], "sprite_path": "res://assets/textury/npc/host1.png",
		"card": {"surname": "NOVAK", "first": "JOSEF", "born": "21.7.1984", "number": "AA 000003", "town": "CERNE JEZERO", "valid": "21.7.1984"}}
	desk.open_desk(s, 2)
	_advance(desk)
	_expect(not bool(desk._p.get("has_slip", true)), "the stranger has no booking slip")
	desk.debug_do("write")
	desk._drop_key("12:6", Vector2(200, 50))
	desk.debug_do("stamp_in")
	desk.debug_do("give")
	_advance(desk)
	_expect(_events.has("stranger_in"), "letting the stranger in is heard")
	_expect(bool(desk.history().back()["red"]), "his row is marked")
	desk.open_desk(s, 3)
	_advance(desk)
	desk.debug_do("stamp_out")
	desk.debug_do("give")
	_advance(desk, 0.1)
	_expect(_events.has("stranger_out"), "refusing the stranger is heard")
	_expect(desk.current_guest_id() == -999, "he is not there any more")

	# One frame just shy of the far end of the animation. Processing must
	# not stop there and leave the room waiting for the door forever.
	desk.open_desk(_guest(3, "9:6"), 3)
	_advance(desk, 0.85, 144)
	desk.debug_do("stamp_out")
	desk.debug_do("give")
	_advance(desk, 0.3124, 60)
	_expect(_events.count("refused:3") == 0, "the guest is still walking")
	_advance(desk, 0.2, 60)
	_expect(_events.count("refused:3") == 1 and desk.current_guest_id() == -999, "one short step still reaches the door")

	# Close the book the instant the last paper crosses the desk.
	desk.open_desk(_guest(4, "9:6"), 3)
	_advance(desk)
	for action in ["write", "key", "stamp_in", "give"]:
		desk.debug_do(action)
	desk.close_desk()
	_advance(desk, 1.0, 30)
	_expect(_calls.count(4) == 1 and _events.count("in:4") == 1, "closing keeps the completed check-in")
	_expect(desk.current_guest_id() == -999 and not desk._progress.has(4), "guest four gone with their papers")
	desk.open_desk(_guest(5, "12:6"), 3)
	_advance(desk)
	_expect(desk.current_guest_id() == 5 and not desk._p["written_card"], "next group has fresh papers")
	desk.debug_do("stamp_out")
	desk.debug_do("give")
	desk.close_desk()
	_advance(desk, 1.0, 144)
	_expect(_events.count("refused:5") == 1 and not _events.has("in:5"), "closing keeps a refusal with its own group")

	desk.open_desk(_guest(6, "9:6"), 3)
	_advance(desk)
	desk.debug_do("write")
	desk.close_desk()
	_advance(desk)
	desk.open_desk(_guest(6, "9:6"), 3)
	_advance(desk)
	_expect(desk._p["written_card"] and desk._p["written_slip"], "unfinished lines survive shutting the book")
	for action in ["key", "stamp_in", "give", "give"]:
		desk.debug_do(action)
	desk.open_desk(_guest(7, "12:6"), 3)
	_advance(desk)
	_expect(_calls.count(6) == 1 and _events.count("in:6") == 1, "an immediate next guest and a repeated give keep one check-in")
	_expect(desk.current_guest_id() == 7 and desk._leave_then == "", "a new group cannot inherit the last decision")

	# The key board: a hook each, labels moved (swapping), saved, and a demolished
	# lodging's label coming off.
	desk._refresh_keys()
	_expect(desk._slots.size() == _ready_keys.size(), "every key has a hook")
	var first := str(desk._keys[0]["key"])
	var second := str(desk._keys[1]["key"])
	var a := int(desk._slots[first])
	var b := int(desk._slots[second])
	desk._stick_label(first, desk._hook_pos(b))
	_expect(int(desk._slots[first]) == b and int(desk._slots[second]) == a, "a label stuck on another swaps them")
	desk._stick_label(first, desk._hook_pos(20))
	_expect(int(desk._slots[first]) == 20, "a label goes on a free hook")
	var saved: Dictionary = desk.export_state()
	desk.import_state({})
	_expect(desk._slots.is_empty(), "a fresh desk has no labels")
	desk.import_state(saved)
	_expect(int(desk._slots.get(first, -1)) == 20, "the hooks are saved with the game")
	_ready_keys.erase(second)
	desk._refresh_keys()
	_expect(not desk._slots.has(second), "a demolished lodging's label comes off")

	desk.queue_free()
	await process_frame
	await _clicks()
	await process_frame
	if _failures.is_empty():
		print("CHECKIN CHECK: PASS")
	else:
		print("CHECKIN CHECK: %d FAILURE(S)" % _failures.size())
		for f in _failures:
			print("  - " + f)
	quit(0 if _failures.is_empty() else 1)
