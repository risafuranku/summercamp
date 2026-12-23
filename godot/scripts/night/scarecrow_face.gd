extends RefCounted

## The scarecrow has you (corn_scarecrow.gd), in steps as every strike of the night: the
## sacking face comes in over your shoulder from the side, stops, and does nothing at all.
## Then it has a mouth, sewn shut. Then the straw hits you and it is dark. The boy's face
## (boy_face.gd) twitches and shrieks; this one is quiet and keeps still.

const FACE := "res://assets/textury/npc/scarecrow_face.png"
const FACE_SEWN := "res://assets/textury/npc/scarecrow_face_sewn.png"
## How long it is (s), when it stands still, when the mouth is there, when it hits.
const LEN := 1.75
const STILL_AT := 0.25
const SEWN_AT := 0.75
const HIT_AT := 1.1
const FPS := 12.0


## The face `t` s in, `side` the shoulder it comes over (-1 left, 1 right): {"on", "sewn",
## "scale" (1 = the screen's height), "off" (shares of the screen), "rot", "shake",
## "dark" (0-1 over it)}.
static func step(t: float, side := 1.0) -> Dictionary:
	if t < 0.0 or t >= LEN:
		return {"on": false}
	var st := floorf(t * FPS) / FPS
	if st < STILL_AT:
		var k := floorf(st * FPS + 1.0) / (STILL_AT * FPS)
		return _pose(false, 0.92, side * 0.62 * (1.0 - k), side * 0.3 * (1.0 - k), 0.0, 0.0)
	if st < HIT_AT:
		return _pose(st >= SEWN_AT, 0.92, 0.0, 0.0, 0.0, 0.0)
	var k := (st - HIT_AT) / (LEN - HIT_AT)
	return _pose(true, 1.9, 0.0, -side * 0.09, 0.05 * (1.0 - k), minf(1.0, 0.25 + k * 1.4))


static func _pose(sewn: bool, scale: float, x: float, rot: float, shake: float, dark: float) -> Dictionary:
	# The picture ends at its collar: its lower edge stays under the screen's.
	var drop := maxf(0.0, (1.0 - scale) * 0.5) + (0.05 if rot != 0.0 or shake > 0.0 else 0.0)
	return {"on": true, "sewn": sewn, "scale": scale, "off": Vector2(x, drop), "rot": rot, "shake": shake, "dark": dark}
