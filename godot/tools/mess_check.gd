extends Node

## Headless check of a job in a room as it is worked (scripts/rooms/mess_wear.gd):
##
##   godot --headless --path godot res://tools/mess_check.tscn
##
## Every kind of mess (core/systems/mess_rules.gd) built and worked with a hand going over it:
## its picture only ever loses pixels, some at every step, and nothing of it is left when the
## job is done; the pixels go where the tool is first; another warden's machine given the list
## (at once, or in pieces) shows the same picture to the pixel, and one that went its own way
## is brought back to it; left alone the shared picture on the disk stays whole.

const PREP := preload("res://scripts/interior_prep.gd")
const RULES := preload("res://core/systems/mess_rules.gd")
const WEAR := preload("res://scripts/rooms/mess_wear.gd")
const GESTURE := preload("res://scripts/ui/gesture.gd")
const BLANKET := preload("res://scripts/rooms/blanket_mesh.gd")

var _f: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var pictures := 0
	var i := 0
	for kind in RULES.MESS:
		i += 1
		var verb := str(RULES.MESS[kind]["verb"])
		var mine := _build(kind, i)
		var theirs := _build(kind, i)
		await get_tree().process_frame
		var strokes: int = GESTURE.strokes_for(float(RULES.MESS[kind]["seconds"]))
		var a := WEAR.new()
		var b := WEAR.new()
		a.setup(mine, verb, strokes)
		b.setup(theirs, verb, strokes)
		if a.total != strokes * WEAR.STEPS_A_STROKE:
			_f.append("%s takes %d steps" % [kind, a.total])
		if a.has_picture():
			pictures += 1
		var had := _pixels(a)
		var first := had
		for n in a.total:
			var at := a.frame() * Vector3(sin(n * 1.9) * a.frame_size().x * 0.4, 0.0, cos(n * 1.1) * a.frame_size().y * 0.3)
			var step := a.step_for(at, a.frame().basis.x * signf(cos(n * 1.9)))
			var took := a.add(step)
			if a.has_picture():
				var now := _pixels(a)
				if now >= had:
					_f.append("%s: step %d of %d takes nothing (%d pixels)" % [kind, n + 1, a.total, now])
				if (took.get("at", PackedVector3Array()) as PackedVector3Array).is_empty() or (took["at"] as PackedVector3Array).size() != (took["colors"] as PackedColorArray).size():
					_f.append("%s: nothing flies off step %d" % [kind, n + 1])
				had = now
			# Told every third step, as the state goes out.
			if n % 3 == 2:
				b.take_over(a.packed())
		if a.share() < 1.0:
			_f.append("%s: %.2f done after all its steps" % [kind, a.share()])
		if a.has_picture() and had > 0:
			_f.append("%s: %d of %d pixels left when it is done" % [kind, had, first])
		# Half done, the same on both, whatever the other did before.
		a.reset()
		if a.has_picture() and _pixels(a) != first:
			_f.append("%s: left alone it has %d pixels, not %d" % [kind, _pixels(a), first])
		for n in a.total / 2:
			a.add((n * 7) % 64 | ((n * 13) % 64) << 6 | (n % 16) << 12)
		b.reset()
		b.add(63 | 63 << 6)
		b.take_over(a.packed())
		if a.steps != b.steps or _image(a) != _image(b):
			_f.append("%s: the other warden sees another picture" % kind)
		if not b.take_over(a.packed()).is_empty():
			_f.append("%s: told the same again it is worked again" % kind)
		for m in mine + theirs:
			if is_instance_valid(m):
				(m as Node).get_parent().queue_free()
	if pictures < 15:
		_f.append("only %d kinds of mess have a picture to wear" % pictures)
	_near()
	_cloth()
	for line in _f:
		print("MESS FAIL %s" % line)
	print("MESS CHECK: %s (%d kinds, %d with a picture)" % ["PASS" if _f.is_empty() else "FAIL", i, pictures])
	get_tree().quit(0 if _f.is_empty() else 1)


## The left half worked: it is the left half that goes.
func _near() -> void:
	var mine := _build("blood", 5)
	var a := WEAR.new()
	a.setup(mine, "Mopping", 6)
	for n in 5:
		a.add(a.step_for(a.frame() * Vector3(-a.frame_size().x * 0.35, 0.0, (float(n) - 2.0) * 0.1), a.frame().basis.z))
	var img: Image = a._layers[0]["img"]
	var half := [0, 0]
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				half[0 if x < img.get_width() / 2 else 1] += 1
	if half[0] * 2 > half[1]:
		_f.append("worked on its left, %d pixels are left there and %d on the right" % half)


func _cloth() -> void:
	var box: AABB = BLANKET.make(Vector3(0.9, 0.05, 1.3)).get_aabb()
	if absf(box.size.x - 0.9) > 0.08 or absf(box.size.z - 1.3) > 0.06 or box.position.y > -0.08 or box.end.y > 0.03:
		_f.append("the blanket is %s" % box)


func _build(kind: String, salt: int) -> Array:
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(salt * 3.0, 0.0, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var vertical := kind in ["graffiti", "handprints", "shower_mould", "cobwebs", "slit", "smashed"]
	var made: Dictionary = PREP.build_mess(root, Vector3(0.0, 0.04, 0.0), kind, rng, 0.4, vertical)
	return _meshes(made.get("root", root))


func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out += _meshes(c)
	return out


## The job's pictures as they are now, one after another (from its own list: without a screen
## a texture does not give back what was drawn into it).
func _image(job) -> PackedByteArray:
	var out := PackedByteArray()
	for l in job._layers:
		var img: Image = l.get("img")
		if img == null:
			img = ((l["mesh"] as MeshInstance3D).get_meta("base_material") as StandardMaterial3D).albedo_texture.get_image().duplicate()
			if img.is_compressed():
				img.decompress()
			img.clear_mipmaps()
			img.convert(Image.FORMAT_RGBA8)
		out += img.get_data()
	return out


func _pixels(job) -> int:
	var d := _image(job)
	var n := 0
	for i in range(3, d.size(), 4):
		if d[i] > 127:
			n += 1
	return n
