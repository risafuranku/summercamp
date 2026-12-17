extends Node3D

## A hard stop after a sprint. Use a real grounded body, feed its controller
## the same velocity history at 60 Hz and sample only the eye at different rates.
## An extra redraw, including refresh_head() on a room handoff, is not a step.
const PLAYER = preload("res://scripts/player_controller.gd")
var failures: Array[String] = []


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(30, 1, 30)
	shape.shape = floor_box
	floor_body.add_child(shape)
	add_child(floor_body)
	await get_tree().physics_frame
	var dips: Array[float] = []
	for hz in [30, 60, 144]:
		dips.append(_measure(hz, false, 1.0))
	var still := _measure(60, true, 1.0)
	var disabled := _measure(60, false, 0.0)
	if dips.min() < 0.25 or dips.max() > 2.5 or dips.max() - dips.min() > 0.15:
		failures.append("stop changed with display rate")
	if absf(still - dips[1]) > 0.03 or disabled > 0.001:
		failures.append("redrawing or disabling bob added motion")
	for problem in failures:
		print("STRIDE FAIL ", problem)
	await get_tree().process_frame
	print("STRIDE CHECK: ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)


func _measure(hz: int, redraw: bool, bob: float) -> float:
	var p = PLAYER.new()
	add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	p.view = {"bob": bob, "lean": 1.0}
	p.position = Vector3(0, 0.7, 0)
	for i in 12:
		p.velocity = Vector3.DOWN * 8.0
		p.move_and_slide()
	if not p.is_on_floor():
		failures.append("no ground")
	var tick := 0
	var dip := 0.0
	for frame in range(1, hz * 2 + 1):
		while (tick + 1) * hz <= frame * 60:
			p.velocity = Vector3.FORWARD * p.sprint_speed if tick < 60 else Vector3.ZERO
			p._after_physics(1.0 / 60.0)
			tick += 1
		if redraw and frame == hz + 1:
			for i in 4:
				p.refresh_head()
		p._update_head_motion(1.0 / float(hz))
		if frame > hz:
			dip = maxf(dip, -p._spring_y * 100.0)
	if absf(p._spring_y) > 0.0001:
		failures.append("did not settle")
	print("STRIDE %3d Hz redraw=%s bob=%.1f dip=%.3f cm" % [hz, redraw, bob, dip])
	p.queue_free()
	return dip
