extends Node3D

## Three drivers. The first leaves the scene while the second is pumping.
## Walk away and come back, settle just that car, then close for the day.
const JOB := preload("res://scripts/town/pump_job.gd")
const LANG := preload("res://scripts/lang.gd")
var job := JOB.new()
var _errors := 0
var _out := ""
var _receipts: Array[int] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			LANG.apply(arg.trim_prefix("--lang="))
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.trim_prefix("--out=")
	await get_tree().process_frame
	add_child(job)
	job.setup([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], [], [[Vector3.RIGHT * 10], [Vector3.RIGHT * 10], [Vector3.RIGHT * 10]])
	job.start_shift()
	job.paid.connect(func(amount: int, _line: String): _receipts.append(amount))
	job.set_process(false)
	var first := _driver(0, "out")
	var second := _driver(1, "wait")
	var last := _driver(2, "wait")
	var wallet := int(CoreRoot.get_money())
	_expect(job.serve(1), "select second car")
	var pump = job._closeup
	pump.set_process(false)
	pump._process(0.5)
	pump._clicked("take:natural")
	pump._clicked("car")
	pump._pump_t = 1.0
	for tick in 30:
		pump._dispense(1.0 / 30.0)
	var partial: float = pump._litres
	_expect(is_equal_approx(partial, 3.2), "started filling")
	_back(pump)
	_expect(not pump._trigger and not pump._pumping and _receipts.is_empty(), "walking off stops flow without paying")
	_expect(job.serve(1), "back to second car")
	pump._process(1.5)
	_expect(pump._held == "natural" and pump._litres == partial and not pump._trigger, "same nozzle and litres on return")
	await _photo("return")
	job._process(0.01)
	_expect(first.state == "gone" and job._cars.size() == 2, "earlier driver leaves scene")
	pump._clicked("car")
	pump._pump_t = 1.0
	for tick in 140:
		pump._dispense(1.0 / 30.0)
		if pump._done_filling():
			break
	_expect(pump._done_filling(), "resumed through to green")
	pump._clicked("hang")
	pump._clicked("hang")
	pump._process(0.9)
	await _photo("paid")
	_expect(_receipts.size() == 1 and job.earned >= 5 and CoreRoot.get_money() == wallet + job.earned, "exact fill, one payment")
	_expect(second.state == "out" and last.state == "wait", "only the served car pulls out")
	_back(pump)
	_expect(not job.serve(1), "cannot collect twice")
	job._process(0.5)
	_expect(second.node.position == Vector3.ZERO and second.node.get_child_count() == 0, "driver has not started yet")
	job._process(1.0)
	_expect(second.node.position.x > 0.0 and second.node.position.x < 2.0, "departure uses only time since ignition")
	_expect(second.node.get_child_count() == 1 and second.node.get_child(0) is AudioStreamPlayer3D, "engine follows the departing car")
	_expect(job.serve(2), "serve final customer")
	_expect(not job.serve(2), "one nozzle per customer")
	if _out != "":
		# The previous driver's auto-close must not cancel this order.
		await get_tree().create_timer(1.75).timeout
		pump._process(0.5)
		_expect(job.is_open() and pump._held == "" and pump._litres == 0.0, "fresh pump stays open")
	var late := _driver(0, "in")
	_expect(job.end_shift().is_empty() and job.on and last.state == "wait", "stop arrivals, allow final handover")
	CoreRoot.actions.spend_money(int(CoreRoot.get_money()) - 3)
	pump._clicked("take:diesel")
	pump._pump_t = 1.0
	pump._dispense(0.1)
	pump._clicked("hang")
	_expect(_receipts.size() == 2 and _receipts.back() == -3 and CoreRoot.get_money() == 0, "fine limited to cash")
	_expect(pump._result.get("debit", -1) == 3 and not _receipts.is_empty() and job.earned == _receipts.front() - 3, "receipt and shift agree")
	_back(pump)
	_expect(not job.serve(2), "closed to new orders")
	job.end_shift()
	job._process(0.05)
	_expect(not job.waiting_at(0) and not job.serve(0) and late.state == "out", "no late customer stranded overnight")
	_expect(last.state == "out", "queue drained on closing")
	var visiting := _driver(2, "wait")
	visiting.self = true
	_expect(not job.serve(2), "self service is private")
	# Start the queued voices on the next audio tick before retiring the cars.
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().create_timer(0.12, true, false, true).timeout
	job.queue_free()
	# The dummy mixer also needs to release the engine and nozzle voices.
	await get_tree().create_timer(0.35, true, false, true).timeout
	print("PUMP CHECK: %s (%d errors)" % ["PASS" if _errors == 0 else "FAIL", _errors])
	get_tree().quit(0 if _errors == 0 else 1)


func _driver(slot: int, state: String) -> Dictionary:
	var node := Node3D.new()
	job.add_child(node)
	var driver := {"pump": slot, "state": state, "path": [], "i": 0, "node": node, "self": false,
		"order": {"fuel": "natural", "kind": "litres", "amount": 10, "tank": 28, "who": "Karel"}}
	job._cars.append(driver)
	return driver


func _back(pump) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	pump._input(event)
	pump._process(0.5)


func _photo(label: String) -> void:
	if _out != "":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out.path_join(label + ".png"))


func _expect(condition: bool, label: String) -> void:
	if not condition:
		print("PUMP miss ", label)
		_errors += 1
