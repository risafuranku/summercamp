extends RefCounted

## The wardens' looks, as everybody who draws a warden asks for them (the WARDENS page in
## the menu, the other wardens in co-op, the bus, the motel, the map): a warden's number
## (`model`: head, top, trousers and boots in one, looks/warden_look.gd; 0..3 the four as
## they were drawn), the jacket's colour, and the pose. What there is to wear is
## looks/warden_wardrobe.gd, the putting together looks/look_composer.gd; here are the
## colours and the finished textures, made once and kept.
##
## A single picture is put together when it is asked for (a few milliseconds). A warden who
## is going to walk about needs a hundred: warm() has them made on a worker thread, ready()
## says when, and until then whoever draws them keeps what they had (remote_player.gd), so
## nothing jerks when somebody joins or changes their boots.

const LOOK = preload("res://scripts/coop/looks/warden_look.gd")
const WARDROBE = preload("res://scripts/coop/looks/warden_wardrobe.gd")
const COMPOSER = preload("res://scripts/coop/looks/look_composer.gd")
## The wardens as they were drawn, warden_a..d.png: what the wardrobe is made from, and the
## pictures the attractions name their poses by (attractions/warden_play.gd).
const DIR := "res://assets/textury/npc/"
const LETTERS := ["a", "b", "c", "d"]
## Jacket colours: name, and the colour of the jacket's middle tone (hue, sat, value);
## hue -1 for the jacket's own (the colour it was drawn in).
const COLORS := [
	["Own", -1.0, 0.0, 0.0],
	["Forest", 115.0, 0.36, 0.32],
	["Rust", 8.0, 0.58, 0.46],
	["Navy", 222.0, 0.48, 0.34],
	["Mustard", 42.0, 0.6, 0.52],
	["Orange", 22.0, 0.72, 0.6],
	["Slate", 210.0, 0.12, 0.4],
	["Plum", 295.0, 0.3, 0.32],
	["Sky", 196.0, 0.38, 0.52],
]
## How many whole wardens (about 3 MB each) and single pictures are kept; past that the one
## unused longest goes (whoever still draws it keeps theirs).
const KEEP_WHOLE := 8
const KEEP_PICTURES := 160

static var _pictures: Dictionary = {}
static var _whole: Dictionary = {}
static var _cloth: Dictionary = {}
static var _jobs: Dictionary = {}
static var _made: Dictionary = {}
static var _lock := Mutex.new()


## The wardens drawn whole (a new warden starts as one of them).
static func count() -> int:
	return LETTERS.size()


static func color_count() -> int:
	return COLORS.size()


static func color_name(color: int) -> String:
	return str(COLORS[posmod(color, COLORS.size())][0])


## A number from a file or another machine, with every part one there is.
static func valid(model: int) -> int:
	return WARDROBE.valid(model)


## What a warden is called when their machine sends no name (theirs is the player's,
## scripts/profiles.gd): by the head.
static func default_name(model: int) -> String:
	return str(WARDROBE.variant(LOOK.HEAD, LOOK.part(model, LOOK.HEAD)).get("who", ""))


static func has_pose(_model: int, pose: String) -> bool:
	return WARDROBE.key_index(pose) >= 0


## Warden `model` in jacket `color` in `pose`: a pose's name, or one picture of the figure
## seen from eight sides ("walk/2/0": the animation, the view, the frame). A pose not drawn
## is standing. The texture's meta "feet" is where they stand in it.
static func texture(model: int, color: int, pose: String = "stand") -> Texture2D:
	var k := WARDROBE.key_index(pose)
	if k < 0:
		k = WARDROBE.key_index("stand")
	if k < 0:
		return null
	model = valid(model)
	color = posmod(color, COLORS.size())
	var whole: Dictionary = _whole.get("%d|%d" % [model, color], {})
	if whole.has("poses") and (whole["poses"] as Dictionary).has(k):
		return whole["poses"][k]
	var key := "%d|%d|%d" % [model, color, k]
	var tex: Texture2D = _pictures.get(key)
	if tex != null:
		_pictures.erase(key)
	else:
		tex = _one(COMPOSER.new(model, COLORS[color]), k)
	_pictures[key] = tex
	while _pictures.size() > KEEP_PICTURES:
		_pictures.erase(_pictures.keys()[0])
	return tex


static func _one(composer: COMPOSER, k: int) -> Texture2D:
	var img := composer.picture(k)
	var feet := composer.anchor(k)
	# As wide as the top's own picture, unless something stands out of it (a ponytail):
	# then as much on both sides, the middle stays the middle.
	var used := img.get_used_rect()
	var spare := mini(used.position.x, img.get_width() - used.end.x)
	var cut := 0 if k == WARDROBE.key_index("bed") else mini(spare, COMPOSER.MARGIN)
	if cut > 0:
		img = img.get_region(Rect2i(cut, 0, img.get_width() - cut * 2, img.get_height()))
		feet.x -= cut
	var tex := ImageTexture.create_from_image(img)
	tex.set_meta("feet", feet)
	return tex


## A swatch of this warden's jacket in `color` (its own cloth, a square 16 px at most).
static func cloth(model: int, color: int) -> Texture2D:
	color = posmod(color, COLORS.size())
	var top := LOOK.part(valid(model), LOOK.TOP)
	var key := "%d|%d" % [top, color]
	if not _cloth.has(key):
		_cloth[key] = ImageTexture.create_from_image(COMPOSER.new(LOOK.of(0, top, 0, 0), COLORS[color]).cloth())
	return _cloth[key]


# ── a whole warden ───────────────────────────────────────────────────────────

## Have every picture of this warden made, away from the frame.
static func warm(model: int, color: int) -> void:
	model = valid(model)
	color = posmod(color, COLORS.size())
	var key := "%d|%d" % [model, color]
	if _whole.has(key) or _jobs.has(key):
		return
	_jobs[key] = WorkerThreadPool.add_task(_make.bind(key, model, color), false, "a warden's look")


## Whether all of this warden is there to be drawn without a wait.
static func ready(model: int, color: int) -> bool:
	return not _take("%d|%d" % [valid(model), posmod(color, COLORS.size())], false).is_empty()


## The warden seen from eight sides (scripts/figures/doom_figure.gd), "tex" the sheet in
## this jacket; made here and now when nobody warmed it.
static func figure_set(model: int, color: int) -> Dictionary:
	model = valid(model)
	color = posmod(color, COLORS.size())
	warm(model, color)
	return _take("%d|%d" % [model, color], true).get("set", {})


static func _take(key: String, wait: bool) -> Dictionary:
	if _whole.has(key):
		var w: Dictionary = _whole[key]
		_whole.erase(key)
		_whole[key] = w
		return w
	if not _jobs.has(key) or not (wait or WorkerThreadPool.is_task_completed(_jobs[key])):
		return {}
	WorkerThreadPool.wait_for_task_completion(_jobs[key])
	_jobs.erase(key)
	_lock.lock()
	var made: Dictionary = _made.get(key, {})
	_made.erase(key)
	_lock.unlock()
	if not made.is_empty():
		_whole[key] = made
		while _whole.size() > KEEP_WHOLE:
			_whole.erase(_whole.keys()[0])
	return made


static func _make(key: String, model: int, color: int) -> void:
	var keys: Array = WARDROBE.data().get("keys", [])
	if keys.is_empty():
		return
	var composer := COMPOSER.new(model, COLORS[color])
	var set := composer.sheet()
	set["tex"] = ImageTexture.create_from_image(set["image"])
	set.erase("image")
	set["name"] = "warden " + key
	var poses := {}
	for k in keys.size():
		# The sides are on the sheet; a pose's front is asked for on its own too.
		if not "/" in str(keys[k]) or str(keys[k]).ends_with("/0/0"):
			poses[k] = _one(composer, k)
	_lock.lock()
	_made[key] = {"set": set, "poses": poses}
	_lock.unlock()
