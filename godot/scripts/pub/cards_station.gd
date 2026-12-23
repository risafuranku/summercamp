extends "res://scripts/pub/pub_station.gd"

## Cards at the second table (the brief of 20. 10.: the pub's fun): oko bere with the
## Czech pack (pub_fun.gd), against whoever is in the pub, two dollars a game. The table's
## top is the station (pub_layout SURFACES "cards"); the cards are the pub's Grok cards
## (pub/card_<rank>.png, card_back.png).
##   the pack    a click: DEAL a game (two dollars on the table), then a card for you a
##               click; STAND (the frame) and the guest draws to seventeen
## Over twenty-one and you have lost; two aces (oko) beat everything. Win and the camp has
## their two dollars (the pub's takings); lose and they have yours, and like you better.

const FUN := preload("res://core/systems/pub_fun.gd")
## The pack on the right, so the hand on it is clear of the cards that lie there.
const PACK_AT := Vector2(490, 190)
const PACK := Rect2(430, 120, 120, 140)
const PACK_CARDS := 7
const MINE_AT := Vector2(150, 270)
const THEIRS_AT := Vector2(170, 92)
const CARD_STEP := 62.0
const CARD_M := 0.09

## The game: {seed, mine: [ranks], theirs: [ranks], drawn (cards off the pack), who,
## guest_id, over: -1 lost, 0 draw, 1 won, -2 going on} ({} none).
var _game: Dictionary = {}
var _mine_spr: Array = []
var _theirs_spr: Array = []
## How many of each hand's cards lie there by now, when the next may go off the pack, when
## each of theirs came (it is turned over once it lies), what is said once they all do.
var _dealt := {"mine": 0, "theirs": 0}
var _next_t := 0.0
var _came: Array = []
var _verdict := Callable()
## Whom the game has called over to the table.
var _called := -1
const DEAL_SEC := 0.2
const FACE_DOWN_SEC := 0.3
var _rng := RandomNumberGenerator.new()


func has_rail() -> bool:
	return false


func _build() -> void:
	super._build()
	_rng.randomize()
	for i in PACK_CARDS:
		# (Not quite squared up.)
		put(sprite(PUB_TEX + "card_back.png", CARD_M, true), PACK_AT + Vector2([0, 3, -2, 2, 0, -3, 1][i], -1.5 * i), 0.006 + 0.004 * i)
	for i in 6:
		var a := sprite(PUB_TEX + "card_back.png", CARD_M, true)
		a.visible = false
		_mine_spr.append(a)
		var b := sprite(PUB_TEX + "card_back.png", CARD_M, true)
		b.visible = false
		_theirs_spr.append(b)


func _show() -> void:
	var mine: Array = _game.get("mine", [])
	var theirs: Array = _game.get("theirs", [])
	var done := int(_game.get("over", -2)) != -2
	if int(_game.get("guest_id", -1)) != _called:
		_called = int(_game.get("guest_id", -1))
		var life := _life()
		if life != null and _called >= 0:
			life.call_to_cards(_called)
	_deal_out("mine", mine.size(), _mine_spr)
	_deal_out("theirs", theirs.size(), _theirs_spr)
	for i in mini(int(_dealt["mine"]), _mine_spr.size()):
		var s: Sprite3D = _mine_spr[i]
		retex(s, PUB_TEX + "card_%s.png" % str(mine[i]), CARD_M)
		put(s, MINE_AT + Vector2(CARD_STEP * i, 0), 0.006 + 0.001 * i)
	for i in mini(int(_dealt["theirs"]), _theirs_spr.size()):
		var s2: Sprite3D = _theirs_spr[i]
		# The first on its face at once, the rest turned over as you see how they did.
		var up: bool = i == 0 or (done and _t - float(_came[i]) > FACE_DOWN_SEC)
		var k := turning("their%d" % i, 1 if up else 0)
		put(s2, THEIRS_AT + Vector2(CARD_STEP * i, 0), 0.006 + 0.001 * i)
		roll(s2, k, 0.03)
		retex(s2, PUB_TEX + ("card_%s.png" % str(theirs[i]) if up and k >= 0.5 or i == 0 else "card_back.png"), CARD_M)


## The cards of a hand off the pack one after another.
func _deal_out(whose: String, n: int, sprites: Array) -> void:
	var there := int(_dealt[whose])
	if n < there:
		there = 0
		for i in sprites.size():
			turning("their%d" % i, -1)
	if there < mini(n, sprites.size()) and _t >= _next_t:
		_next_t = _t + DEAL_SEC
		hop_from(sprites[there], local_at(PACK_AT, 0.03))
		_came.resize(sprites.size())
		if whose == "theirs":
			_came[there] = _t
			if there > 0:
				sfx("card_deal", -10.0, _rng.randf_range(0.95, 1.05))
		there += 1
	_dealt[whose] = there
	for i in sprites.size():
		(sprites[i] as Sprite3D).visible = i < there


func _tick(_delta: float) -> void:
	if not _verdict.is_valid():
		return
	var last := int(_dealt["theirs"]) - 1
	if int(_dealt["theirs"]) >= mini((_game.get("theirs", []) as Array).size(), _theirs_spr.size()) and int(_dealt["mine"]) >= mini((_game.get("mine", []) as Array).size(), _mine_spr.size()) \
			and _t >= _next_t and (last <= 0 or _t - float(_came[last]) > FACE_DOWN_SEC + TURN_SEC):
		var tell := _verdict
		_verdict = Callable()
		tell.call()


func _closing() -> void:
	_verdict = Callable()


## Who you play: who sits across the table, else the first in the pub, who comes over ({}
## nobody).
func _opponent() -> Dictionary:
	var vis: Array = ORDERS_visitors()
	var life := _life()
	var there: int = life.cards_guest() if life != null else -1
	for v in vis:
		if int(v["id"]) == there:
			return v
	return vis[0] if not vis.is_empty() else {}


## The guests of the room this table is in (scripts/food/service_life.gd).
func _life() -> Node:
	for n in get_tree().get_nodes_in_group("service_life"):
		if n.get_parent() == get_parent():
			return n
	return null


func ORDERS_visitors() -> Array:
	return load("res://scripts/food/orders.gd").visitors(building_key)


func _spots() -> Array:
	if _game.is_empty() or int(_game.get("over", -2)) != -2:
		var who := _opponent()
		if who.is_empty():
			return [{"id": "pack", "rect": PACK, "verb": "Nobody in to play with"}]
		return [{"id": "pack", "rect": PACK, "verb": "Deal a game of oko bere with %s: $%d" % [ORDERS_first(str(who["name"])), FUN.STAKE]}]
	return [{"id": "pack", "rect": PACK, "verb": "A card for you (%d)" % FUN.count(_game["mine"])}]


func hand_tool() -> String:
	return "open"


func _press(id: String) -> void:
	if id != "pack":
		return
	if _game.is_empty() or int(_game.get("over", -2)) != -2:
		_deal()
	else:
		_draw_mine()


func _deal() -> void:
	var who := _opponent()
	if who.is_empty():
		say("", "Nobody in to play with.")
		return
	var seed := _rng.randi()
	var pack := FUN.pack(seed)
	_game = {"seed": seed, "pack": pack, "drawn": 2, "mine": [pack[0]], "theirs": [pack[1]], "who": str(who["name"]), "guest_id": int(who["id"]), "over": -2}
	sfx("card_deal", -8.0)
	say(ORDERS_first(str(who["name"])), "Two dollars, then. Your card.")


func _draw_mine() -> void:
	var pack: Array = _game["pack"]
	(_game["mine"] as Array).append(pack[int(_game["drawn"])])
	_game["drawn"] = int(_game["drawn"]) + 1
	sfx("card_deal", -8.0, _rng.randf_range(0.95, 1.05))
	var n := FUN.count(_game["mine"])
	if FUN.is_oko(_game["mine"]):
		_stand()
	elif n > 21:
		_end()
	elif n == 21:
		_stand()


## You stand: the guest draws to seventeen, and the game is decided.
func _stand() -> void:
	var pack: Array = _game["pack"]
	if FUN.count(_game["mine"]) <= 21:
		while FUN.count(_game["theirs"]) < FUN.DEALER_STANDS and int(_game["drawn"]) < pack.size():
			(_game["theirs"] as Array).append(pack[int(_game["drawn"])])
			_game["drawn"] = int(_game["drawn"]) + 1
	_end()


func _end() -> void:
	var r := FUN.result(_game["mine"], _game["theirs"])
	_game["over"] = r
	taproom.cards_done(building_key, int(_game["guest_id"]), r)
	# Said when the cards are on the table.
	_verdict = _tell.bind(r)


func _tell(r: int) -> void:
	var who := ORDERS_first(str(_game["who"]))
	match r:
		1:
			pop("+$%d" % FUN.STAKE, PACK_AT + Vector2(0, -40), RETRO_UI.C_AMBER_LIGHT)
			say(who, "Oko! Lucky devil." if FUN.is_oko(_game["mine"]) else "%d. You win, curse you." % FUN.count(_game["mine"]))
		-1:
			pop("-$%d" % FUN.STAKE, PACK_AT + Vector2(0, -40), RETRO_UI.C_RED)
			say(who, "Over. Thank you kindly." if FUN.count(_game["mine"]) > 21 else "%d beats %d. Mine." % [FUN.count(_game["theirs"]), FUN.count(_game["mine"])])
		_:
			say(who, "The same. Keep your money.")


func bar_buttons() -> Array:
	if not _game.is_empty() and int(_game.get("over", -2)) == -2:
		return [{"id": "stand", "label": "STAND"}]
	return []


func bar_button(id: String) -> void:
	if id == "stand" and not _game.is_empty() and int(_game.get("over", -2)) == -2:
		_stand()


## (A game's score and stake, not counts: the words.)
func bar_counts() -> Array:
	return []


func bar_text() -> String:
	if _game.is_empty():
		return "OKO BERE  $%d" % FUN.STAKE
	return "YOU %d" % FUN.count(_game["mine"]) + ("   %s %d" % [ORDERS_first(str(_game["who"])).to_upper(), FUN.count(_game["theirs"])] if int(_game.get("over", -2)) != -2 else "")


# ── debug (tools/pub_check.gd) ───────────────────────────────────────────────

func debug_click(id: String) -> void:
	_press(id)
	_release(id)


func debug_game(mine: Array, theirs: Array) -> int:
	var who := _opponent()
	_game = {"seed": 1, "pack": [], "drawn": 0, "mine": mine, "theirs": theirs, "who": str(who.get("name", "Nobody")), "guest_id": int(who.get("id", -1)), "over": -2}
	_end()
	return int(_game["over"])


## The others see your hand and the guest's on the table (station3d coop_view).
func _coop_vars() -> Array:
	return ["_game"]
