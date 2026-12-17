extends RefCounted

## Wind travels at the current speed only for this frame. Multiplying a
## changing speed by TIME instead made a gust jump minutes into the future.
## xy = seconds and wind travel. zw = the same pair on the last 12 Hz tick.
## All the shader rates are tenths of a radian, so ten turns join exactly.
const PERIOD := 10.0 * TAU
const STEP := 1.0 / 12.0

var _time := 0.0
var _travel := 0.0
var _since_tick := 0.0
var _pose := Vector4.ZERO


func advance(delta: float, strength: float) -> Vector4:
	_time = fposmod(_time + delta, PERIOD)
	_travel = fposmod(_travel + delta * strength, PERIOD)
	_pose.x = _time
	_pose.y = _travel
	_since_tick += delta
	if _since_tick >= STEP:
		_since_tick = fposmod(_since_tick, STEP)
		_pose.z = _time - _since_tick
		_pose.w = _travel - _since_tick * strength
	return _pose
