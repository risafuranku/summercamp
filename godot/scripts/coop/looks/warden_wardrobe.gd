extends RefCounted

## The wardens' wardrobe: every head, top, pair of trousers and pair of boots there is, and
## where its pictures are. Data only (assets/textury/npc/looks/, made by
## tools/artgen/warden_pack.py from tools/artgen/parts/wardrobe.json): a new variant is a
## line there and its pictures, nothing here. look_composer.gd puts them together.
##
## Every variant is drawn over one of the four wardens (its base: a..d), and where the parts
## of two bases meet is worked out once for the bases, in "at".

const LOOK = preload("res://scripts/coop/looks/warden_look.gd")
const DIR := "res://assets/textury/npc/looks/"
const KINDS := ["head", "top", "pants", "boots"]
## Atlases kept open; a look being put together reads five.
const OPEN := 14

static var _data: Dictionary = {}
static var _key_at: Dictionary = {}
static var _open: Dictionary = {}
static var _lock := Mutex.new()


## The whole table: {keys, parts, frames, boot_h, legs, at, behind} (warden_pack.py).
static func data() -> Dictionary:
	_lock.lock()
	if _data.is_empty():
		var j = load(DIR + "wardrobe.json")
		var d: Dictionary = (j as JSON).data if j is JSON else {}
		var at := {}
		var keys: Array = d.get("keys", [])
		for i in keys.size():
			at[str(keys[i])] = i
			# "sit" is the front of the set's "sit/0/0".
			if str(keys[i]).ends_with("/0/0"):
				at[str(keys[i]).get_slice("/", 0)] = i
		_key_at = at
		_data = d
	_lock.unlock()
	return _data


## How many variants of a part there are (LOOK.HEAD...).
static func count(which: int) -> int:
	return variants(which).size()


static func variants(which: int) -> Array:
	return (data().get("parts", {}) as Dictionary).get(KINDS[which], [])


## One variant: {id, base, name, sets, ...}.
static func variant(which: int, index: int) -> Dictionary:
	var v := variants(which)
	return v[posmod(index, v.size())] if not v.is_empty() else {}


## Its name, in English (the page puts it through tr()).
static func part_name(which: int, index: int) -> String:
	return str(variant(which, index).get("name", ""))


## Whether whoever has this head is a woman (what the Czech calls them: lang.gd).
static func she(model: int) -> bool:
	return bool(variant(LOOK.HEAD, LOOK.part(model, LOOK.HEAD)).get("she", false))


## The number with every part one there is (from another machine, an old file).
static func valid(model: int) -> int:
	var p := LOOK.parts(model)
	return LOOK.of(posmod(p[0], maxi(1, count(0))), posmod(p[1], maxi(1, count(1))), posmod(p[2], maxi(1, count(2))), posmod(p[3], maxi(1, count(3))))


## The index of a picture ("row", "walk/2/0"; "sit" is its front), -1 when it is not drawn.
static func key_index(pose: String) -> int:
	data()
	return int(_key_at.get(pose, -1))


## The atlas of a variant, or "legs", as an Image. Read once, a few kept.
static func atlas(name: String) -> Image:
	_lock.lock()
	var img: Image = _open.get(name)
	if img != null:
		# To the end: the one unused longest goes first.
		_open.erase(name)
	else:
		img = load(DIR + name + ".png") as Image
	_open[name] = img
	while _open.size() > OPEN:
		_open.erase(_open.keys()[0])
	_lock.unlock()
	return img
