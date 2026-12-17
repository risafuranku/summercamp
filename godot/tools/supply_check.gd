extends Control

## Two live order sheets and the half-hour AutoRestock pass. Use the
## real OS panel, the counter book and the van. Pictures with --out=DIR.
const SHELL := preload("res://scripts/os98/os_shell.gd")
const BOOK := preload("res://scripts/business/ledger_closeup.gd")
const RULES := preload("res://core/systems/business_rules.gd")
const BUSINESS := preload("res://scripts/business/business_runtime.gd")
const LANG := preload("res://scripts/lang.gd")
const PUB := "4:4"
const SHOP := "8:8"

var _vp: SubViewport
var _shell
var _out := ""
var _errors := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			LANG.apply(arg.trim_prefix("--lang="))
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.trim_prefix("--out=")
	await _frames()
	var state = CoreRoot.get_state()
	state.money = 5000
	state.biz = {}
	state.grid.cells.clear()
	var actions = CoreRoot.actions
	for p in [[4, "pub"], [8, "vecerka"]]:
		var tile := Vector2i(p[0], p[0])
		state.grid.occupy_cell(tile, str(p[1]), "%s_%d_%d" % [p[1], p[0], p[0]], tile)
		actions.biz_site("%d:%d" % [p[0], p[0]], p[1])
	var site: Dictionary = BUSINESS.site(PUB)
	var shop: Dictionary = BUSINESS.site(SHOP)
	site.stock.beer = 0
	shop.stock.bread = 0
	_expect(actions.biz_buy_licence("boss"), "licence")
	var business := BUSINESS.new()
	add_child(business)
	business.set_process(false)
	var box := SubViewportContainer.new()
	box.size = Vector2(640, 480)
	add_child(box)
	_vp = SubViewport.new()
	_vp.size = Vector2i(640, 480)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(_vp)
	_shell = SHELL.new()
	_shell.size = Vector2(640, 480)
	_vp.add_child(_shell)
	_shell.setup(null, null, null, self)
	_shell.open_panel()
	for i in 48:
		if _shell.is_desktop_ready():
			break
		await get_tree().create_timer(0.25).timeout
	_shell.close_message_boxes()
	_shell.open_app("boss_app")
	await _frames()
	var boss = _shell.app_of("shops")
	_expect(boss != null and _shell.is_desktop_ready(), "Boss 98 opens")
	if boss != null:
		boss._buy_licence()
		await get_tree().create_timer(0.7).timeout
		_shell.close_message_boxes()
		_shell.open_app("boss_app")
		await _frames(4)
		boss._show_order()
		boss.queue_redraw()
		await _frames(5)
		if _out != "":
			for i in 60:
				if not boss._sheet.is_empty() and not boss._hits.is_empty():
					break
				await get_tree().process_frame
		await _orders(boss, business, state, actions, site)
	_shell.close_panel()
	_shell.queue_free()
	await get_tree().create_timer(0.35).timeout
	await _frames()
	print("SUPPLY CHECK: %s (%d errors)" % ["PASS" if _errors == 0 else "FAIL", _errors])
	get_tree().quit(int(_errors != 0))


func _orders(boss, business, state, actions, site: Dictionary) -> void:
	print("SUPPLY order rows ", boss._sheet.size(), " screen ", boss.size)
	await _photo("sheet")
	await _hit(boss, "filter:1")
	_expect(boss._stock_groups()[boss.LOW].size() == 2, "short beer and bread first")
	for i in 3:
		await _hit(boss, "plus:4:4:beer")
	await _hit(boss, "plus:8:8:bread")
	print("SUPPLY written ", boss._order)
	_expect(boss._order.get(PUB, {}).get("beer") == 3, "three kegs written in")
	await _hit(boss, "filter:2")
	if _out != "":
		for h in boss._hits:
			if h[0] == "stock:4:4:beer":
				var motion := InputEventMouseMotion.new()
				motion.position = (h[1] as Rect2).get_center()
				boss._gui_input(motion)
				await _frames()
				break
	await _photo("draft")
	var book := BOOK.new()
	add_child(book)
	book.open_for(PUB, "pub", "goods")
	await get_tree().create_timer(0.45).timeout
	for i in 3:
		book._clicked("plus:beer")
	await _photo("counter", true)
	_expect(actions.biz_buy_autorestock(), "install extension")
	actions.biz_set_restock(SHOP, false)
	business._watch_goods(state.biz.sites)
	var charged: int = state.money
	var van: int = BUSINESS.van_day()
	print("SUPPLY auto ", state.biz.orders, " cash ", charged)
	_expect(BUSINESS.on_order(PUB, "beer") == 100 and BUSINESS.on_order(SHOP, "bread") == 0, "automatic order and paused shop")
	book._clicked("stamp")
	_expect(state.money == charged and book._order.get("beer") == 1, "stamp reviews changed stock without charging")
	await get_tree().create_timer(0.9).timeout
	await _photo("revised", true)
	book.close_view()
	book.queue_free()
	await _frames(4)
	await _hit(boss, "send")
	print("SUPPLY review ", boss._order, " paid ", charged - state.money)
	_expect(state.money == charged and boss._order.get(PUB, {}).get("beer") == 1 and boss._order.get(SHOP, {}).get("bread") == 1, "review stale draft and preserve other sites")
	await _photo("review")
	await _hit(boss, "send")
	var cost := RULES.goods_cost("pub", {"beer": 1}) + RULES.goods_cost("vecerka", {"bread": 1})
	_expect(charged - int(state.money) == cost and actions.van_fee(van) == 0, "confirmed price, no second fee")
	_expect(BUSINESS.on_order(PUB, "beer") == 150, "only as many as fit")
	_expect(boss._stock_groups()[boss.VAN].size() == 2 and boss._sheet_filter == boss.VAN, "the submitted items stay visible")
	await _photo("sent")
	actions.biz_unload(van)
	boss.queue_redraw()
	await _frames()
	await _hit(boss, "filter:4")
	_expect(boss._stock_groups()[boss.BOXES].size() == 2 and boss._stock_groups()[boss.VAN].is_empty(), "van unloaded into boxes")
	await _photo("gate")
	var now: int = state.money
	_expect(not actions.biz_order(PUB, {"beer": 1}, van + 1), "boxes reserve their shelf")
	_expect(state.money == now, "no money taken for excess stock")
	for parcel in actions.biz_boxes().duplicate():
		actions.biz_box_in(int(parcel.id))
	_expect(int(site.stock.beer) == 150 and BUSINESS.on_order(PUB, "beer") == 0, "every paid keg fits")
	boss.queue_redraw()
	await _frames()
	_expect(boss._stock_groups()[boss.BOXES].is_empty(), "no more boxes")
	await _photo("done")
	await _hit(boss, "place:8:8")
	await _photo("store")
	await _hit(boss, "restock_set")
	_expect(RULES.orders_itself(state.biz, state.biz.sites[SHOP]), "enable the second site")
	await _photo("enabled")
	var shop_book := BOOK.new()
	add_child(shop_book)
	shop_book.open_for(SHOP, "vecerka", "goods")
	shop_book._clicked("fill")
	await get_tree().create_timer(0.65).timeout
	await _photo("shop_book", true)
	# A reply arrives while the paper is open. Do not lose the handwritten
	# lines or stamp the order when the other warden emptied the till.
	var sent: Array = []
	actions.biz_remote = func(kind: String, data: Array): sent.append([kind, data])
	var draft: Dictionary = shop_book._order.duplicate(true)
	var balance: int = state.money
	shop_book._clicked("stamp")
	shop_book._clicked("send")
	shop_book._clicked("minus:milk")
	_expect(sent.size() == 1 and shop_book._order == draft and state.money == balance, "hold one order while awaiting reply")
	actions.biz_van_reply(false, 0, van)
	await _frames()
	_expect(shop_book._order == draft and shop_book._stamp_t < 0.0, "a refusal keeps the pencil marks")
	await _photo("declined", true)
	shop_book._clicked("send")
	actions.biz_van_reply(true, RULES.goods_cost("vecerka", draft), van)
	_expect(sent.size() == 2 and shop_book._order.is_empty() and shop_book._stamp_t >= 0.0, "stamp only after acceptance")
	shop_book.close_view()
	shop_book.queue_free()
	await _frames()
	boss._show_order()
	boss._bump(SHOP, "milk", 1)
	boss._click("send")
	boss._click("clear")
	_expect(sent.size() == 3 and not boss._order.is_empty(), "computer waits for receipt")
	actions.biz_van_reply(false, 0, van)
	_expect(boss._order == {SHOP: {"milk": 1}}, "refused PC order stays editable")
	boss._click("send")
	actions.biz_van_reply(true, RULES.goods_cost("vecerka", {"milk": 1}), van)
	_expect(sent.size() == 4 and boss._order.is_empty() and state.money == balance, "PC only books the reply")
	actions.biz_remote = Callable()


func _hit(boss, id: String) -> void:
	if DisplayServer.get_name() == "headless":
		boss._click(id)
	else:
		var found := false
		for h in boss._hits:
			if h[0] != id:
				continue
			var at := (h[1] as Rect2).get_center()
			_expect(boss._hit_at(at) == id, "unobstructed button " + id)
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.position = at
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				boss._gui_input(e)
			found = true
			break
		_expect(found, "missing " + id)
	await _frames()


func _photo(label: String, counter := false) -> void:
	if _out != "":
		await RenderingServer.frame_post_draw
		var vp := get_viewport() if counter else _vp
		vp.get_texture().get_image().save_png(_out.path_join(label + ".png"))


func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		print("SUPPLY miss ", label)
		_errors += 1
