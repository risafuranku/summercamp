extends RefCounted

## The title's moving values by name (the counter sliding under the eye, a tape lifted by the
## pointer, a key left swinging): each goes to where it was last told on a spring, in the
## spring's exact motion, so it looks the same at 30, 60 or 144 frames and a new target takes
## the old speed along. The owner steps them and draws again only while step() says something
## moves; at rest nothing is worked out and nothing drawn.
##
##   var lift := springs.to("tape:back", 1.0 if lit else 0.0)
##   springs.kick("key:2", 0.0, 3.0)      # from rest, pushed
##   if springs.step(delta): redraw()

const NEAR := 0.0015

## name -> [value, speed, target, rate (rad/s), damping (1: no overshoot)]
var _all: Dictionary = {}
## Something was told to move since the last step.
var awake := false


## Where `id` is now, on its way to `target`. A name not seen before starts there.
func to(id: String, target: float, rate := 26.0, damping := 1.0) -> float:
	var s = _all.get(id)
	if s == null:
		_all[id] = [target, 0.0, target, rate, damping]
		return target
	if s[2] != target:
		awake = true
	s[2] = target
	s[3] = rate
	s[4] = damping
	return s[0]


## Put at `value` with `speed`, from there back to its target (0 if it never had one).
func kick(id: String, value: float, speed := 0.0, rate := 26.0, damping := 1.0) -> void:
	var s = _all.get(id)
	_all[id] = [value, speed, s[2] if s != null else 0.0, rate, damping]
	awake = true


func value(id: String, otherwise := 0.0) -> float:
	var s = _all.get(id)
	return s[0] if s != null else otherwise


## Every one straight to where it goes.
func finish() -> void:
	for id in _all:
		_all[id][0] = _all[id][2]
		_all[id][1] = 0.0


func clear() -> void:
	_all.clear()


## True while anything moves (the step that brings the last one to rest counts).
func step(dt: float) -> bool:
	var live := false
	for id in _all:
		var s: Array = _all[id]
		var x: float = s[0] - s[2]
		var v: float = s[1]
		if x == 0.0 and v == 0.0:
			continue
		live = true
		var w: float = s[3]
		var z: float = s[4]
		if z >= 1.0:
			var rate := v + x * w
			var decay := exp(-w * dt)
			x = (x + rate * dt) * decay
			v = (v - rate * w * dt) * decay
		else:
			var wd := w * sqrt(1.0 - z * z)
			var decay := exp(-z * w * dt)
			var b := (v + z * w * x) / wd
			var c := cos(wd * dt)
			var n := sin(wd * dt)
			v = decay * (v * c - (x * wd + z * w * b) * n)
			x = decay * (x * c + b * n)
		if absf(x) < NEAR and absf(v) < NEAR * w:
			x = 0.0
			v = 0.0
		s[0] = s[2] + x
		s[1] = v
	awake = false
	return live
