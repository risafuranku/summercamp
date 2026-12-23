extends RefCounted

## What a warden is made of, as the one number that is kept with the warden (profiles.gd),
## sent to the others (coop.gd, "m") and asked for everywhere (warden_looks.gd, `model`):
## the head, the top, the trousers and the boots, each from the wardrobe
## (warden_wardrobe.gd) on its own.
##
## 0..3 is a whole warden as they were drawn (Pepa, Ondra, Jana, Bara: the four parts of
## one), so the profiles and the machines from before the parts read the same. Any other
## mix is MIXED with six bits a part.

const HEAD := 0
const TOP := 1
const PANTS := 2
const BOOTS := 3
const COUNT := 4
## The wardens drawn whole.
const WHOLE := 4
const MIXED := 1 << 24
const BITS := 6
const MASK := (1 << BITS) - 1


## The number of these four (head, top, trousers, boots).
static func of(head: int, top: int, pants: int, boots: int) -> int:
	if head == top and head == pants and head == boots and head < WHOLE:
		return head
	return MIXED | (head & MASK) | (top & MASK) << BITS | (pants & MASK) << (BITS * 2) | (boots & MASK) << (BITS * 3)


## The four of this number, in the order above.
static func parts(model: int) -> PackedInt32Array:
	if model & MIXED == 0 or model < 0:
		var w := posmod(model, WHOLE)
		return PackedInt32Array([w, w, w, w])
	return PackedInt32Array([model & MASK, (model >> BITS) & MASK, (model >> (BITS * 2)) & MASK, (model >> (BITS * 3)) & MASK])


static func part(model: int, which: int) -> int:
	return parts(model)[which]


## The same warden with one part changed.
static func with(model: int, which: int, index: int) -> int:
	var p := parts(model)
	p[which] = index
	return of(p[0], p[1], p[2], p[3])
