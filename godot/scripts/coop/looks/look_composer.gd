extends RefCounted

## One warden put together from the wardrobe (warden_wardrobe.gd): any head on any top,
## over any trousers, in any boots, in every pose and from every side. Pictures in,
## pictures out: no nodes, and it runs on a worker thread (warden_looks.gd warm()).
##
## The top says how the body stands (its picture's size, the arms, what is in the hands).
## Under it, on their feet, go the trousers' own legs and the boots standing on them;
## sitting, kneeling and lying it is the top's own legs in the trousers' and the boots'
## shades. The head goes where the top had its own. The order and the places are the
## tool's (tools/artgen/warden_wardrobe.py compose(), which this has to match:
## tools/looks_check.gd).

const LOOK = preload("res://scripts/coop/looks/warden_look.gd")
const WARDROBE = preload("res://scripts/coop/looks/warden_wardrobe.gd")
## Room at the sides for a ponytail or a boot the top's picture has none for.
const MARGIN := 12
## The jacket's own cloth in the tops' atlases: what a jacket colour changes.
const CLOTH := 254
## Lying with the soles this way, the boots are as high as they were drawn.
const SOLES := ["bedfoot", "crawl_back", "crawl_front", "prone"]
const WIDE := 1024
const BASES := ["a", "b", "c", "d"]
const OPAQUE := 0xFF000000

var _d: Dictionary
var _v: Array = []
var _base: Array = []
var _names: Array = []
var _dye: Array
var _dyed: Dictionary = {}


## `color`: [name, hue in degrees (-1 as drawn), saturation, value] of the jacket.
func _init(model: int, color: Array) -> void:
	_d = WARDROBE.data()
	var p := LOOK.parts(WARDROBE.valid(model))
	for i in LOOK.COUNT:
		var v := WARDROBE.variant(i, p[i])
		_v.append(v)
		_base.append(str(v["base"]))
		_names.append("%s_%s" % [WARDROBE.KINDS[i], v["id"]])
	_dye = color


func _margin(k: int) -> int:
	# (In bed the picture is as long as the bed: remote_player.POSE_WIDTH.)
	return 0 if str(_d["keys"][k]) == "bed" else MARGIN


## Where the legs under this top come from in picture `k`: [the picture, how far they are
## moved x, y, whose picture says how high it is and where the ground is], or null when they
## are the top's own.
func _carried(k: int):
	var t: String = _base[LOOK.TOP]
	if _base[LOOK.PANTS] == t and _base[LOOK.BOOTS] == t:
		return null
	return _d["at"]["legs"][t][str(_base[LOOK.PANTS]) + str(_base[LOOK.BOOTS])][k]


## [width, height, where they stand x, y] by the legs that carry them.
func _stance(k: int) -> Array:
	var at = _carried(k)
	var own: Array = _d["frames"][_base[LOOK.TOP]][k]
	if at == null:
		return own
	var legs: Array = _d["frames"][BASES[int(at[3])]][k]
	return [own[0], legs[1], own[2], legs[3]]


## Where they stand in picture(k): under the middle of them, on the ground (under the
## picture's edge when both feet are off it).
func anchor(k: int) -> Vector2:
	var f := _stance(k)
	return Vector2(float(f[2]) + _margin(k), float(f[3]))


## Picture `k` (WARDROBE.key_index).
func picture(k: int) -> Image:
	var t: String = _base[LOOK.TOP]
	var f := _stance(k)
	var mg := _margin(k)
	var out := Image.create_empty(int(f[0]) + mg * 2, int(f[1]), false, Image.FORMAT_RGBA8)
	_legs(out, k, mg)
	var top: Dictionary = _v[LOOK.TOP]["sets"]
	var at: Array = _d["at"]["head"][t][_base[LOOK.HEAD]][k]
	var head = _v[LOOK.HEAD]["sets"]["own"][int(at[0])]
	var dx := int(at[1]) + mg
	var dy := int(at[2])
	if float(k) in (_d["behind"][t] as Array):
		# Bent so far that the back stands before the head.
		_put(out, LOOK.HEAD, head, dx, dy)
		_put_top(out, top["own"][k], mg)
		return out
	_put_top(out, top["own"][k], mg)
	_put(out, LOOK.HEAD, head, dx, dy)
	if head != null and _base[LOOK.HEAD] != t:
		_close(out, Rect2i(int(head[4]) + dx - 3, int(head[5]) + dy, int(head[2]) + 6, int(head[3]) + 3))
	_put_top(out, top["over"][k], mg)
	return out


## Every picture of the figure seen from eight sides on one sheet, as doom_figure.gd reads
## it: {h, anims: {anim: [views [frames [x, y, w, h, ax, ay]]]}, "image"}.
func sheet() -> Dictionary:
	var anims := {}
	var cuts: Array = []
	var x := 0
	var y := 0
	var row := 0
	var keys: Array = _d["keys"]
	for k in keys.size():
		var part := str(keys[k]).split("/")
		if part.size() < 3:
			continue
		var pic := picture(k)
		var used := pic.get_used_rect()
		if x + used.size.x > WIDE:
			x = 0
			y += row
			row = 0
		var a := anchor(k)
		var views: Array = anims.get_or_add(part[0], [[], [], [], [], []])
		(views[int(part[1])] as Array).append([x, y, used.size.x, used.size.y, a.x - used.position.x, a.y - used.position.y])
		cuts.append([pic, used, Vector2i(x, y)])
		x += used.size.x
		row = maxi(row, used.size.y)
	var img := Image.create_empty(WIDE, y + row, false, Image.FORMAT_RGBA8)
	for c in cuts:
		img.blit_rect(c[0], c[1], c[2])
	return {"h": 128, "anims": anims, "image": img}


# ── the pieces ───────────────────────────────────────────────────────────────

func _put(out: Image, which: int, piece, dx: int, dy: int) -> void:
	if piece == null:
		return
	var src := WARDROBE.atlas(_names[which])
	out.blit_rect_mask(src, src, Rect2i(int(piece[0]), int(piece[1]), int(piece[2]), int(piece[3])), Vector2i(int(piece[4]) + dx, int(piece[5]) + dy))


## A piece of the top, its cloth in the jacket's colour.
func _put_top(out: Image, piece, dx: int) -> void:
	if piece == null:
		return
	if float(_dye[1]) < 0.0:
		_put(out, LOOK.TOP, piece, dx, 0)
		return
	var cut := _in_color(Rect2i(int(piece[0]), int(piece[1]), int(piece[2]), int(piece[3])))
	out.blit_rect_mask(cut, cut, Rect2i(Vector2i.ZERO, cut.get_size()), Vector2i(int(piece[4]) + dx, int(piece[5])))


## A piece of the top's atlas, its cloth in the jacket's colour.
func _in_color(rect: Rect2i) -> Image:
	var cut := WARDROBE.atlas(_names[LOOK.TOP]).get_region(rect)
	if float(_dye[1]) < 0.0:
		return cut
	var px := cut.get_data().to_int32_array()
	for i in px.size():
		var c := px[i]
		if (c >> 24) & 255 != CLOTH:
			continue
		var d = _dyed.get(c)
		if d == null:
			d = _dye_one(c)
			_dyed[c] = d
		px[i] = d
	return Image.create_from_data(cut.get_width(), cut.get_height(), false, Image.FORMAT_RGBA8, px.to_byte_array())


## A square of the jacket's cloth where it is even: a swatch of it in this colour.
func cloth() -> Image:
	var k := WARDROBE.key_index("stand")
	var piece: Array = _v[LOOK.TOP]["sets"]["own"][k]
	var s: Array = _v[LOOK.TOP]["swatch"]
	return _in_color(Rect2i(int(piece[0]) + int(s[0]) - int(piece[4]), int(piece[1]) + int(s[1]) - int(piece[5]), int(s[2]), int(s[3])))


## A shade of the cloth in the jacket's colour: the cloth's middle tone goes to the
## colour's, each shade keeping how much lighter or darker it was (evened out, the darkest
## no darker than a fold: near-black flecks would show on a light jacket).
func _dye_one(c: int) -> int:
	var was := Color8(c & 255, (c >> 8) & 255, (c >> 16) & 255)
	var mean: Array = _v[LOOK.TOP]["cloth"]
	var s := clampf(float(_dye[2]) * clampf(was.s / maxf(float(mean[0]), 0.01), 0.65, 1.3), 0.0, 1.0)
	var v := clampf(float(_dye[3]) * pow(clampf(was.v / maxf(float(mean[1]), 0.01), 0.42, 1.8), 0.8), 0.0, 1.0)
	var to := Color.from_hsv(float(_dye[1]) / 360.0, s, v)
	return to.r8 | to.g8 << 8 | to.b8 << 16 | OPAQUE


func _legs(out: Image, k: int, mg: int) -> void:
	var t: String = _base[LOOK.TOP]
	var p: String = _base[LOOK.PANTS]
	var q: String = _base[LOOK.BOOTS]
	var pants: Dictionary = _v[LOOK.PANTS]["sets"]
	var boots: Dictionary = _v[LOOK.BOOTS]["sets"]
	var at = _carried(k)
	if p == t and q == t:
		_put(out, LOOK.PANTS, pants["own"][k], mg, 0)
		_put(out, LOOK.BOOTS, boots["own"][k], mg, 0)
		return
	if at != null:
		var kp := int(at[0])
		_put(out, LOOK.PANTS, pants[q][kp], int(at[1]) + mg, int(at[2]))
		_put(out, LOOK.BOOTS, boots[p][kp], int(at[1]) + mg, int(at[2]))
		return
	# (Behind the counter and at the desk no legs show.)
	if _d["legs"][t][k] != null:
		_paint_legs(out, k, mg, _d["legs"][t][k])


## The top's own legs in others' cloth: each pixel is so far up the leg from where the
## boots began, and so light among its part's shades.
func _paint_legs(out: Image, k: int, mg: int, piece: Array) -> void:
	var t: String = _base[LOOK.TOP]
	var w := int(piece[2])
	var h := int(piece[3])
	var ox := int(piece[4])
	var oy := int(piece[5])
	var la := WARDROBE.atlas("legs").get_region(Rect2i(int(piece[0]), int(piece[1]), w, h)).get_data()
	var cut := 100
	if not str(_d["keys"][k]) in SOLES:
		cut += int(_d["boot_h"][_base[LOOK.BOOTS]]) - int(_d["boot_h"][t])
	var ramp_p := _ramp(LOOK.PANTS)
	var ramp_b := _ramp(LOOK.BOOTS)
	var own_p := _own(LOOK.PANTS, k, w, h, ox, oy) if _base[LOOK.PANTS] == t else PackedInt32Array()
	var own_b := _own(LOOK.BOOTS, k, w, h, ox, oy) if _base[LOOK.BOOTS] == t else PackedInt32Array()
	var px := PackedInt32Array()
	px.resize(w * h)
	for i in px.size():
		var f := la[i * 2 + 1]
		if f == 0:
			continue
		var boot := f <= cut
		var own := own_b if boot else own_p
		var c := own[i] if not own.is_empty() else 0
		px[i] = c if c != 0 else (ramp_b if boot else ramp_p)[la[i * 2]]
	var pic := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px.to_byte_array())
	out.blit_rect_mask(pic, pic, Rect2i(0, 0, w, h), Vector2i(ox + mg, oy))


func _ramp(which: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for hex in _v[which]["ramp"]:
		var c := Color(str(hex))
		out.append(c.r8 | c.g8 << 8 | c.b8 << 16 | OPAQUE)
	return out


## That part's own pixels of picture `k`, laid out like a piece of w x h at (ox, oy).
func _own(which: int, k: int, w: int, h: int, ox: int, oy: int) -> PackedInt32Array:
	var piece = _v[which]["sets"]["own"][k]
	if piece == null:
		return PackedInt32Array()
	var pic := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	_put(pic, which, [piece[0], piece[1], piece[2], piece[3], int(piece[4]) - ox, int(piece[5]) - oy], 0, 0)
	return pic.get_data().to_int32_array()


## Between a head and a collar drawn for another: a see-through pixel that something closes
## round on all four sides, near, is the dark inside of the collar.
func _close(out: Image, box: Rect2i) -> void:
	var w := out.get_width()
	var h := out.get_height()
	box = box.intersection(Rect2i(0, 0, w, h))
	var px := out.get_data().to_int32_array()
	var was := px.duplicate()
	var any := false
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * w + x
			if was[i] != 0:
				continue
			var n := 1
			while n <= 5 and x - n >= 0 and was[i - n] == 0:
				n += 1
			if n > 5 or x - n < 0:
				continue
			n = 1
			while n <= 5 and x + n < w and was[i + n] == 0:
				n += 1
			if n > 5 or x + n >= w:
				continue
			n = 1
			while n <= 6 and y - n >= 0 and was[i - n * w] == 0:
				n += 1
			if n > 6 or y - n < 0:
				continue
			n = 1
			while n <= 6 and y + n < h and was[i + n * w] == 0:
				n += 1
			if n > 6 or y + n >= h:
				continue
			var c := was[i + n * w]
			px[i] = (c & 255) >> 1 | ((c >> 8) & 255) >> 1 << 8 | ((c >> 16) & 255) >> 1 << 16 | OPAQUE
			any = true
	if any:
		out.set_data(w, h, false, Image.FORMAT_RGBA8, px.to_byte_array())
