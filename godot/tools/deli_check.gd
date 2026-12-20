extends "res://tools/cashier_check.gd"

## Same real shop and queue, this time at the deli. Screens with --out=DIR.
func _ready() -> void:
	_station = "deli"
	await super._ready()


func _round(shop) -> void:
	var counter = _room._stations.get("deli")
	if counter == null:
		_expect(false, "counter opens")
		return
	if DisplayServer.get_name() == "headless":
		counter.camera.fov = 98
	_expect(shop.debug_deli_order(KEY, "salami", 150), "the first parcel")
	_expect(shop.debug_deli_order(KEY, "bread", 500), "the second parcel")
	counter._rng.seed = 98
	await get_tree().create_timer(2.35).timeout
	_expect(shop.tickets(KEY).is_empty(), "the cashier cannot charge for a partial basket")
	if counter.tickets().size() != 2:
		_expect(false, "two slips")
		return
	var first: Dictionary = counter.current()
	var visit := str(first.visit)
	var bread: Dictionary = counter.tickets()[1]
	var book: Dictionary = CoreRoot.get_state().biz.sites[KEY]
	CoreRoot.actions.biz_take(KEY, {"deli_salami": int(book.stock.deli_salami) - 1})
	var start := int(book.stock.deli_salami)
	var salami := RULES.DELI.keys().find("salami")
	shop.cut_slice(KEY, "salami", 866.0)
	var short_cell: Dictionary = counter.bar_counts()[salami]
	_expect(short_cell.n == "134 g" and short_cell.warn, "the ordered weight is unavailable even with the last open stick")
	_expect(counter.current().id == bread.id, "guide the warden to the oldest possible order")
	_expect(counter.picked_ticket() == bread.id, "selected clip follows the suggested order")
	await get_tree().create_timer(0.35).timeout
	await _photo("short_stock")
	counter.rail_clicked(visit)
	counter.debug_click("cut")
	_expect(counter.current().id == first.id and counter.grams() == 0.0 and counter.next_hint().is_empty(), "a short order stays selectable without trapping the knife")
	await get_tree().create_timer(0.25).timeout
	await _photo("shortage")
	counter.rail_clicked(visit)
	shop.put_back_slices(KEY, "salami", 866.0)
	_expect(counter.current().id == first.id, "the first order is possible again")
	var board := _at(counter, counter.BOARD_AT)
	var paper := _at(counter, counter.PAPER.get_center())
	var scale := _at(counter, counter.PLATE_AT)
	print("DELI ready ", first, " ", bread)
	var at_scale := false
	for person in _room._life._people.values():
		if str(person.visit) == visit:
			var face = _room._life._fig(person.sprite)
			print("DELI queue ", person.state, " spot ", person.get("queue", -1), " sector ", face._sector if face != null else -1)
			at_scale = person.state == "seat" and person.get("queue", -1) == _room._life.queue_spots.size() and face != null and face._sector == 0
	_expect(at_scale, "customer faces the scale before paying")
	await get_tree().create_timer(0.3).timeout
	await _photo("order")
	await _click(counter, board, "cut")
	var one: float = counter.grams()
	_expect(one > 0.0 and one < 35.0, "one slice on tap")
	await _photo("one")
	await _click(counter, paper, "wrap")
	_expect(not counter.serve_ready(), "a short parcel can be corrected")
	if counter.serve_ready():
		counter.serve_now()
	_expect(not bool(counter._on.get("wrapped", false)), "the rejected parcel comes back open")
	await _photo("short")
	if counter._on.get("wrapped", false):
		counter.bar_button("bin")
	await _click(counter, board, "cut", 2.85)
	var got: float = counter.grams()
	print("DELI held ", got, " g, remainder ", shop.site(KEY).cut)
	var cell: Dictionary = counter.bar_counts()[salami]
	_expect(cell.n == "%d g" % roundi(1000.0 - got) and not cell.warn, "opened stock shown in grams even without any sealed kilos")
	_expect(got >= 142.5 and got <= 157.5, "a held cut stops at the requested weight")
	await _photo("weighed")
	if got < 135.0:
		counter.debug_cut_to_want()
	counter.rail_clicked(str(bread.id))
	await get_tree().process_frame
	_expect(str(counter.current().id) == visit, "a new slip cannot take the old slices")
	counter.rail_clicked(visit)
	await _click(counter, scale, "off")
	await _click(counter, board, "cut", 1.15)
	got = counter.grams()
	_expect(absf(float(shop.site(KEY).cut.salami) + got - 1000.0) < 0.001, "a returned slice is accounted for")
	_expect(start - int(book.stock.deli_salami) == 1, "just one opened stick")
	await _click(counter, paper, "wrap")
	_expect(counter.serve_ready(), "wrap to serve")
	counter.bar_button("unwrap")
	_expect(not counter.serve_ready() and is_equal_approx(got, counter.grams()), "unwrap without a new cut")
	await _click(counter, paper, "wrap")
	await _photo("wrapped")
	counter.serve_now()
	await get_tree().create_timer(0.36).timeout
	_expect(counter.tickets().size() == 1 and not counter.serve_ready(), "the parcel is handed over once")
	var sale: Dictionary = shop.site(KEY).picked[visit]
	var item := str(sale["items"][-1])
	_expect(item == RULES.parcel("salami", roundi(got)), "parcel in the right basket")
	print("DELI basket ", item, " costs ", RULES.item_price(item))
	_expect(shop.tickets(KEY).size() == 1 and str(shop.tickets(KEY)[0].visit) == visit, "only the first guest may pay")
	_expect(not shop.deli_serve(KEY, first, got, true).get("ok", false), "no second parcel for a served slip")
	_expect(RULES.deli_price("salami", 100.2) == RULES.item_price(RULES.parcel("salami", 100)), "till and counter round to the same gram")
	await _photo("sold")
	if counter.tickets().size() == 1:
		await _click(counter, board, "cut", 2.7)
		var weight: float = counter.grams()
		_expect(weight >= 475.0 and weight <= 525.0, "bread stops in the target range as well")
		await _photo("bread")
		await _click(counter, paper, "wrap")
		_expect(counter.serve_ready(), "the second parcel")
		counter.serve_now()
		_expect(counter.tickets().is_empty(), "both orders finished")
	_expect(shop.tickets(KEY).size() == 2, "both can pay now")
	counter.debug_mouse_free()
