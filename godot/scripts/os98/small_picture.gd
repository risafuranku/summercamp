extends RefCounted

## A picture made small once and well, for the PC's programs: cut to what is drawn in it,
## fitted into `h` high and `w_max` wide (0: any), hard edges. Drawn 1:1 it stays pixel
## art; the big ones scaled down on every draw were mush.

static var _done: Dictionary = {}


static func of(path: String, h: int, w_max := 0) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return from(load(path), h, w_max)


static func from(tex: Texture2D, h: int, w_max := 0) -> Texture2D:
	if tex == null:
		return null
	var key := "%d|%d|%d" % [tex.get_instance_id(), h, w_max]
	if _done.has(key):
		return _done[key][0]
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.clear_mipmaps()
	var used := img.get_used_rect()
	if used.has_area():
		img = img.get_region(used)
	var k := float(h) / img.get_height()
	if w_max > 0:
		k = minf(k, float(w_max) / img.get_width())
	img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS if k < 1.0 else Image.INTERPOLATE_NEAREST)
	# Hard edges, as much ink left as there was: a thin thing (a flagpole) made small is faint
	# all over and a fixed cut took all of it.
	var inks := PackedFloat32Array()
	var ink := 0.0
	for y in img.get_height():
		for x in img.get_width():
			var a := img.get_pixel(x, y).a
			if a > 0.05:
				inks.append(a)
				ink += a
	inks.sort()
	var cut := clampf(inks[clampi(inks.size() - ceili(ink), 0, inks.size() - 1)], 0.12, 0.45) if not inks.is_empty() else 0.45
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c, 1.0) if c.a >= cut else Color(0, 0, 0, 0))
	var out := ImageTexture.create_from_image(img)
	# (With the big one: its id is the key, and must not go to another picture.)
	_done[key] = [out, tex]
	return out
