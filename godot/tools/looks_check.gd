extends Node

## The wardens' wardrobe (scripts/coop/looks/): every part has every picture, any mix goes
## together in every pose and from every side, a whole warden is still who they were, an old
## profile keeps its look, and a look goes from machine to machine as one number.
##   godot --headless --path godot res://tools/looks_check.tscn [-- --dump=DIR --looks=0-1-2-3,...]
## With --dump every picture of those looks is written out (tools/artgen/warden_pack.py
## match DIR holds them against what the tool puts together itself).

const LOOK = preload("res://scripts/coop/looks/warden_look.gd")
const WARDROBE = preload("res://scripts/coop/looks/warden_wardrobe.gd")
const COMPOSER = preload("res://scripts/coop/looks/look_composer.gd")
const LOOKS = preload("res://scripts/coop/warden_looks.gd")
const REMOTE_PLAYER = preload("res://scripts/coop/remote_player.gd")
const PROFILES = preload("res://scripts/profiles.gd")
const LANG = preload("res://scripts/lang.gd")
const RETRO_UI = preload("res://scripts/ui/retro_ui.gd")
const PAGE = preload("res://scripts/ui/title/page_warden.gd")

const LETTERS := LOOKS.LETTERS

var _fails := 0
var _checked := 0


func _ready() -> void:
	await get_tree().process_frame
	var dump := ""
	var looks := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dump="):
			dump = a.trim_prefix("--dump=")
		elif a.begins_with("--looks="):
			looks = a.trim_prefix("--looks=")
	if dump != "":
		_dump(dump, looks)
		get_tree().quit(0)
		return
	_numbers()
	_parts()
	_names()
	_mixes()
	_whole()
	_profile()
	await _worn()
	_hello()
	print("LOOKS CHECK: %s (%d checks, %d failures)" % ["OK" if _fails == 0 else "FAILED", _checked, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	_checked += 1
	if not ok:
		_fails += 1
		if _fails < 40:
			print("FAIL ", what)


func _keys() -> Array:
	return WARDROBE.data()["keys"]


## Four numbers in one and back; the old four stay what they were.
func _numbers() -> void:
	for w in LOOK.WHOLE:
		_expect(LOOK.parts(w) == PackedInt32Array([w, w, w, w]), "whole warden %d" % w)
		_expect(LOOK.of(w, w, w, w) == w, "a whole warden is written as before (%d)" % w)
		_expect(LOOKS.valid(w) == w, "whole warden %d is valid" % w)
	for i in 200:
		var p := PackedInt32Array([randi() % WARDROBE.count(0), randi() % WARDROBE.count(1), randi() % WARDROBE.count(2), randi() % WARDROBE.count(3)])
		var m := LOOK.of(p[0], p[1], p[2], p[3])
		_expect(LOOK.parts(m) == p, "there and back %s" % str(p))
		_expect(LOOKS.valid(m) == m, "valid %s" % str(p))
		# Through JSON (the profile) it comes back as a float.
		_expect(int(JSON.parse_string(JSON.stringify({"m": m}))["m"]) == m, "through a file %s" % str(p))
	var far := LOOK.of(60, 61, 62, 63)
	var q := LOOK.parts(LOOKS.valid(far))
	for i in 4:
		_expect(q[i] < WARDROBE.count(i), "a part we do not have becomes one we have")


## Every variant has every picture its base is seen in.
func _parts() -> void:
	var keys := _keys()
	for which in LOOK.COUNT:
		_expect(WARDROBE.count(which) >= 4, "%s: %d variants" % [WARDROBE.KINDS[which], WARDROBE.count(which)])
		var names := {}
		for v in WARDROBE.variants(which):
			names[str(v["name"])] = true
			var img := WARDROBE.atlas("%s_%s" % [WARDROBE.KINDS[which], v["id"]])
			_expect(img != null, "the atlas of %s %s" % [WARDROBE.KINDS[which], v["id"]])
			if img == null:
				continue
			var own: Array = v["sets"]["own"]
			_expect(own.size() == keys.size(), "%s %s: %d pictures" % [WARDROBE.KINDS[which], v["id"], own.size()])
			for k in keys.size():
				# (From behind on all fours the head is the top of the hair; nobody's boots
				# show behind the counter.)
				if own[k] == null:
					var hidden: bool = which == LOOK.BOOTS or which == LOOK.PANTS
					_expect(hidden and str(keys[k]) in ["write", "write_side", "write_back", "desk", "desk_side", "tap", "pour", "wash", "cook", "till", "row", "bed"], "%s %s has no %s" % [WARDROBE.KINDS[which], v["id"], keys[k]])
				else:
					var r := Rect2i(int(own[k][0]), int(own[k][1]), int(own[k][2]), int(own[k][3]))
					_expect(Rect2i(Vector2i.ZERO, img.get_size()).encloses(r), "%s %s %s is off its atlas" % [WARDROBE.KINDS[which], v["id"], keys[k]])
		_expect(names.size() == WARDROBE.count(which), "%s: every variant has its own name" % WARDROBE.KINDS[which])


## Every name fits its tape on the warden's page, in both languages.
func _names() -> void:
	var was := LANG.current
	for code in LANG.LANGS:
		LANG.apply(code)
		for which in LOOK.COUNT:
			for v in WARDROBE.variants(which):
				var said := tr(str(v["name"]))
				var wide: float = RETRO_UI.FONT_BIG.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				_expect(wide <= PAGE.NAME_W, "%s: \"%s\" is %d px wide" % [code, said, wide])
	LANG.apply(was)


## Mixes in every picture: one figure, as high as the top's, nothing cut off from it.
func _mixes() -> void:
	var keys := _keys()
	var tried: Array = []
	for i in maxi(8, WARDROBE.count(0)):
		tried.append([i % WARDROBE.count(0), (i * 3 + 1) % WARDROBE.count(1), (i * 5 + 2) % WARDROBE.count(2), (i * 7 + 3) % WARDROBE.count(3)])
	# (The rod's line and the shackle of a pail stand off the figure as they were drawn.)
	var drawn := {}
	for w in LOOK.WHOLE:
		var c0 := COMPOSER.new(w, LOOKS.COLORS[0])
		for k in keys.size():
			drawn["%d %d" % [w, k]] = _loose(c0.picture(k))
	var most := 0
	var t0 := Time.get_ticks_usec()
	for p in tried:
		var c := COMPOSER.new(LOOK.of(p[0], p[1], p[2], p[3]), LOOKS.COLORS[p[0] % LOOKS.COLORS.size()])
		for k in keys.size():
			var img := c.picture(k)
			var used := img.get_used_rect()
			_expect(used.size.y >= img.get_height() - 5, "%s %s: %d of %d high" % [str(p), keys[k], used.size.y, img.get_height()])
			var loose: int = maxi(0, _loose(img) - int(drawn["%d %d" % [LETTERS.find(str(WARDROBE.variant(1, p[1])["base"])), k]]))
			most = maxi(most, loose)
			_expect(loose <= 24, "%s %s: %d pixels off the figure" % [str(p), keys[k], loose])
	print("  %d looks, %.1f ms a picture with its check, at most %d px loose" % [tried.size(), float(Time.get_ticks_usec() - t0) / 1000.0 / float(tried.size() * keys.size()), most])
	t0 = Time.get_ticks_usec()
	COMPOSER.new(LOOK.of(3, 2, 1, 0), LOOKS.COLORS[4]).sheet()
	print("  a whole sheet in a new colour: %.0f ms" % (float(Time.get_ticks_usec() - t0) / 1000.0))


## Pixels that do not hang together with the biggest piece (a bucket stands by itself:
## only small ones count).
func _loose(img: Image) -> int:
	var w := img.get_width()
	var h := img.get_height()
	var px := img.get_data().to_int32_array()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var loose := 0
	for start in px.size():
		if px[start] == 0 or seen[start] == 1:
			continue
		var todo := PackedInt32Array([start])
		seen[start] = 1
		var n := 0
		while not todo.is_empty():
			var i := todo[todo.size() - 1]
			todo.resize(todo.size() - 1)
			n += 1
			var x := i % w
			for d in [-w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1]:
				var j: int = i + d
				if j < 0 or j >= px.size() or absi(j % w - x) > 1 or seen[j] == 1 or px[j] == 0:
					continue
				seen[j] = 1
				todo.append(j)
		if n < 60:
			loose += n
	return loose


## The four as they were drawn: standing, pixel for pixel but for the edges tidied
## (warden_wardrobe.py _edges): the darkest purple in the cloth's own dark, a step on the
## trousers' side made even.
func _whole() -> void:
	for w in LOOK.WHOLE:
		var was := (load(LOOKS.DIR + "warden_%s.png" % LOOKS.LETTERS[w]) as Texture2D).get_image().duplicate() as Image
		was.convert(Image.FORMAT_RGBA8)
		var now := LOOKS.texture(w, 0, "stand").get_image()
		_expect(was.get_size() == now.get_size(), "warden %d stands %s, was %s" % [w, str(now.get_size()), str(was.get_size())])
		if was.get_size() != now.get_size():
			continue
		var off := 0
		var darks := 0
		var steps := 0
		for y in was.get_height():
			for x in was.get_width():
				var a := was.get_pixel(x, y)
				var b := now.get_pixel(x, y)
				if (a.a > 0.5) != (b.a > 0.5):
					steps += 1
				elif a.a > 0.5 and absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.02:
					if a.get_luminance() < 0.25 and absf(a.get_luminance() - b.get_luminance()) < 0.03:
						darks += 1
					else:
						off += 1
		_expect(off == 0, "warden %d has %d pixels of another colour" % [w, off])
		_expect(steps <= 12 and darks <= 130, "warden %d: %d edge pixels moved, %d darks tidied" % [w, steps, darks])
	for pose in ["stand", "row", "sit", "bed", "walk/2/1", "run/2/0"]:
		_expect(LOOKS.has_pose(0, pose), "the pose %s" % pose)
	_expect(not LOOKS.has_pose(0, "no_such_pose"), "a pose not drawn")


## A warden from before the parts, and one in a mix, through profile.json.
func _profile() -> void:
	var was := PROFILES.profile_id
	var old := PROFILES.create_profile("Looks old", 2, 3)
	var look := PROFILES.profile_look(old)
	_expect(int(look["m"]) == 2 and int(look["c"]) == 3, "an old profile's look")
	_expect(LOOK.parts(LOOKS.valid(int(look["m"]))) == PackedInt32Array([2, 2, 2, 2]), "an old profile wears all of one warden")
	_expect(LANG.feminine, "Jana is a woman to the Czech")
	var mix := LOOK.of(1, 2, 3, 0)
	PROFILES.set_profile_look(old, mix, 5)
	look = PROFILES.profile_look(old)
	_expect(int(look["m"]) == mix and int(look["c"]) == 5, "a mix in the profile: %s" % str(look))
	_expect(not LANG.feminine, "Ondra's head over Jana's top is a man")
	PROFILES.delete_profile(old)
	PROFILES.profile_id = was


## The other warden puts it on: away from the frame, in every pose.
func _worn() -> void:
	var rp := REMOTE_PLAYER.new()
	add_child(rp)
	var mix := LOOK.of(3, 1, 0, 2)
	var t0 := Time.get_ticks_usec()
	rp.setup(mix, 4, true)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var frames := 0
	while not LOOKS.ready(mix, 4) and frames < 2000:
		frames += 1
		await get_tree().process_frame
	await get_tree().process_frame
	_expect(LOOKS.ready(mix, 4), "a look is made on its thread")
	print("  meeting a warden held the frame %.1f ms; dressed after %.0f ms" % [ms, float(Time.get_ticks_usec() - t0) / 1000.0])
	_expect(rp._doom != null and rp._sprite.texture != null, "the other warden is dressed")
	for pose in ["stand", "sweep", "sit", "row", "crouch", "prone", "bed", "bedfoot", "fish", "guitar", "climb", "write"]:
		rp.show_at(Vector3.ZERO, pose)
		_expect(rp._sprite.texture != null, "the other warden in %s" % pose)
		_expect(rp._sprite.pixel_size > 0.005 and rp._sprite.pixel_size < 0.03, "%s: %f m a pixel" % [pose, rp._sprite.pixel_size])
	rp.queue_free()


## A mix over the line: sent, met, and called by its head when it has no name.
func _hello() -> void:
	var mix := LOOK.of(2, 0, 1, 3)
	Coop.set_my_look(mix, 6)
	var l: Dictionary = Coop.my_look()
	_expect(int(l["m"]) == mix and int(l["c"]) == 6, "my look on the line: %s" % str(l))
	var back: Dictionary = bytes_to_var(var_to_bytes(l))
	_expect(LOOK.parts(LOOKS.valid(int(back["m"]))) == PackedInt32Array([2, 0, 1, 3]), "the same on the other side")
	_expect(LOOKS.default_name(mix) == "Jana", "no name: %s" % LOOKS.default_name(mix))


func _dump(dir: String, looks: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var keys := _keys()
	for s in looks.split(",", false):
		var p := s.split("-")
		var c := COMPOSER.new(LOOK.of(int(p[0]), int(p[1]), int(p[2]), int(p[3])), LOOKS.COLORS[int(p[4]) if p.size() > 4 else 0])
		for k in keys.size():
			c.picture(k).save_png(dir.path_join("%s %s.png" % [s, str(keys[k]).replace("/", "_")]))
	print("dumped")
