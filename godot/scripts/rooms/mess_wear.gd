extends RefCounted

## A job in a room as it is worked (interior_tasks.gd has one for every job you hold): its
## picture loses its pixels under the tool, a share of them every half a stroke, those nearest
## the tool first, so what is left on the floor always says how much of the job is left, and
## where it went says where the hand was. A broom or a scraper pushes along what it does not
## take. A job with no picture of its own (the bed, a blocked bowl) only counts.
##
## Everything done to it is a list of small numbers (`steps`: where on the picture, which
## way), and the same list always makes the same picture: the other wardens' machines get
## the list and show the same half-swept floor (interior_manager.coop_room "ws").

## The work that takes the picture away bit by bit.
const WEARS := ["Scrubbing", "Sweeping", "Mopping", "Wiping", "Scraping", "Pulling"]
const PUSHES := ["Sweeping", "Scraping"]
const STEPS_A_STROKE := 2
## A step's place: a grid over the picture and a quarter of it round about; its way: one of
## sixteen. Two bytes in all.
const GRID := 63.0
const AROUND := 0.25
const WAYS := 16
## Half the tool's path, and how ragged the edge of what it takes is (shares of the picture's
## width).
const REACH := 0.2
const RAGGED := 0.13
const PUSH_PX := 3.0
## Bits that fly off at one step, at most.
const BITS := 7

static var _noise := PackedFloat32Array()
static var _pictures := {}       # texture's path -> Image, whole

var steps := PackedInt32Array()
## Steps the whole job takes.
var total := 1
var _pushes := false
var _layers: Array = []      # {mesh, w, h, left: PackedInt32Array, all, img, tex, was}
var _lines: Array = []       # Label3D: writing on a wall, scrubbed off as a whole
var _frame_node: Node3D
var _frame_size := Vector2(0.5, 0.5)
var _flat := true


## `meshes` the job's (its pictures: interior_prep.decal), `strokes` what it takes.
func setup(meshes: Array, verb: String, strokes: int) -> void:
	total = maxi(1, strokes * STEPS_A_STROKE)
	_pushes = verb in PUSHES
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi == null:
			continue
		if _frame_node == null:
			_frame_node = mi
		var quad := mi.mesh as QuadMesh
		if not verb in WEARS or quad == null or not (mi.material_override is StandardMaterial3D) or not mi.has_meta("base_material"):
			continue
		if _layers.is_empty():
			_frame_node = mi
			_frame_size = quad.size
			_flat = quad.orientation == PlaneMesh.FACE_Y
		_layers.append({"mesh": mi})
	if verb in WEARS and _frame_node != null and _layers.is_empty():
		_flat = false
		for c in _frame_node.get_parent().get_children():
			if c is Label3D:
				_lines.append(c)


## 0 untouched .. 1 done.
func share() -> float:
	return clampf(float(steps.size()) / float(total), 0.0, 1.0)


func has_picture() -> bool:
	return not _layers.is_empty()


func is_flat() -> bool:
	return _flat


## The picture the tool works on: where it lies (the plane the pointer is put on), its size.
func frame() -> Transform3D:
	return _frame_node.global_transform if _frame_node != null and is_instance_valid(_frame_node) and _frame_node.is_inside_tree() else Transform3D.IDENTITY


func frame_size() -> Vector2:
	return _frame_size


func frame_normal() -> Vector3:
	var b := frame().basis
	return (b.y if _flat else b.z).normalized()


## The step for the tool at `at` going `way` (both in the world).
func step_for(at: Vector3, way: Vector3) -> int:
	var f := frame()
	var p := _on_picture(f.affine_inverse() * at, _frame_size)
	var d := _way_on_picture(f.basis.inverse() * way)
	var ix := clampi(roundi((p.x + AROUND) / (1.0 + 2.0 * AROUND) * GRID), 0, int(GRID))
	var iy := clampi(roundi((p.y + AROUND) / (1.0 + 2.0 * AROUND) * GRID), 0, int(GRID))
	var w := posmod(roundi(d.angle() / TAU * float(WAYS)), WAYS)
	return ix | (iy << 6) | (w << 12)


## One more step. What it took: {at: [places in the world], colors, way}, for the bits that
## fly (mess_bits.gd); {} when the job has no picture.
func add(step: int) -> Dictionary:
	steps.append(step)
	return _apply(step, steps.size())


## The job as another warden has it (their `packed`). Only what is new is done to it; a list
## that went another way than ours is made again from the start. What the last step took, as
## `add`.
func take_over(theirs: PackedByteArray) -> Dictionary:
	var list := PackedInt32Array()
	for i in range(1, theirs.size() / 2):
		list.append(theirs.decode_u16(i * 2))
	if list == steps or list.is_empty():
		return {}
	total = maxi(1, theirs.decode_u16(0))
	var same := list.size() >= steps.size()
	if same:
		for i in steps.size():
			if steps[i] != list[i]:
				same = false
				break
	if not same:
		reset()
	var out := {}
	for i in range(steps.size(), list.size()):
		out = add(list[i])
	return out


## As the guests left it.
func reset() -> void:
	steps.clear()
	for l in _layers:
		var mi = l["mesh"]
		if l.has("was") and is_instance_valid(mi):
			var lit: bool = mi.material_override == mi.get_meta("hl_material")
			mi.set_meta("base_material", l["was"][0])
			mi.set_meta("hl_material", l["was"][1])
			mi.material_override = l["was"][1 if lit else 0]
		for k in ["img", "tex", "left", "was"]:
			l.erase(k)
	for c in _lines:
		if is_instance_valid(c):
			(c as Label3D).transparency = 0.0


## For the others' machines: how many steps the job takes, then the steps, two bytes each.
func packed() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(2 + steps.size() * 2)
	out.encode_u16(0, total)
	for i in steps.size():
		out.encode_u16(2 + i * 2, steps[i])
	return out


func _on_picture(local: Vector3, size: Vector2) -> Vector2:
	return Vector2(0.5 + local.x / size.x, (0.5 + local.z / size.y) if _flat else (0.5 - local.y / size.y))


func _way_on_picture(local: Vector3) -> Vector2:
	var d := Vector2(local.x, local.z if _flat else -local.y)
	return d.normalized() if d.length() > 0.0001 else Vector2.RIGHT


func _from_picture(uv: Vector2, size: Vector2) -> Vector3:
	var x := (uv.x - 0.5) * size.x
	return Vector3(x, 0.0, (uv.y - 0.5) * size.y) if _flat else Vector3(x, (0.5 - uv.y) * size.y, 0.0)


func _apply(step: int, count: int) -> Dictionary:
	var part := clampf(float(count) / float(total), 0.0, 1.0)
	for c in _lines:
		if is_instance_valid(c):
			(c as Label3D).transparency = snappedf(part, 0.2)
	if _layers.is_empty():
		return {}
	var uv := Vector2(float(step & 63), float((step >> 6) & 63)) / GRID * (1.0 + 2.0 * AROUND) - Vector2(AROUND, AROUND)
	var way := Vector2.from_angle(float((step >> 12) & 15) / float(WAYS) * TAU)
	var f := frame()
	var at := f * _from_picture(uv, _frame_size)
	var way3: Vector3 = f.basis * (Vector3(way.x, 0.0, way.y) if _flat else Vector3(way.x, -way.y, 0.0))
	var out := {"at": PackedVector3Array(), "colors": PackedColorArray(), "way": way3.normalized(), "tool": at}
	for l in _layers:
		var mi = l["mesh"]
		if not is_instance_valid(mi) or not (mi as Node3D).is_inside_tree() or not _open(l):
			continue
		var g: Transform3D = (mi as Node3D).global_transform
		var size: Vector2 = ((mi as MeshInstance3D).mesh as QuadMesh).size
		var px := _on_picture(g.affine_inverse() * at, size) * Vector2(l["w"], l["h"])
		_wear(l, px, _way_on_picture(g.basis.inverse() * way3), roundi(float(l["all"]) * (1.0 - part)), count, out)
	return out


## A mess's picture as pixels, kept: it comes back from the graphics card, which waits for it,
## so interior_prep.decal asks as the room is made up and not at the first stroke.
static func picture_of(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id())
	if not _pictures.has(key):
		var img := tex.get_image()
		if img != null:
			img = img.duplicate() as Image
			if img.is_compressed():
				img.decompress()
			img.clear_mipmaps()
			img.convert(Image.FORMAT_RGBA8)
		_pictures[key] = img
	return _pictures[key]


## The layer's picture made its own, to be worn (the first time it is touched).
func _open(l: Dictionary) -> bool:
	if l.has("img"):
		return true
	var mi := l["mesh"] as MeshInstance3D
	var base := mi.get_meta("base_material") as StandardMaterial3D
	var hl := mi.get_meta("hl_material") as StandardMaterial3D
	if base == null or hl == null or base.albedo_texture == null:
		return false
	var whole := picture_of(base.albedo_texture)
	if whole == null:
		return false
	var img := whole.duplicate() as Image
	l["img"] = img
	l["tex"] = ImageTexture.create_from_image(img)
	l["w"] = img.get_width()
	l["h"] = img.get_height()
	var data := img.get_data()
	var left := PackedInt32Array()
	for i in img.get_width() * img.get_height():
		if data[i * 4 + 3] > 127:
			left.append(i)
	l["left"] = left
	l["all"] = left.size()
	l["was"] = [base, hl]
	var b2 := base.duplicate() as StandardMaterial3D
	var h2 := hl.duplicate() as StandardMaterial3D
	b2.albedo_texture = l["tex"]
	h2.albedo_texture = l["tex"]
	h2.emission_texture = l["tex"]
	var lit: bool = mi.material_override == hl
	mi.set_meta("base_material", b2)
	mi.set_meta("hl_material", h2)
	mi.material_override = h2 if lit else b2
	return true


## The layer down to `keep` pixels: those by the tool's path go (the edge ragged), and a
## broom's path moves what it did not take along.
func _wear(l: Dictionary, at: Vector2, way: Vector2, keep: int, salt: int, out: Dictionary) -> void:
	var left: PackedInt32Array = l["left"]
	var n := left.size()
	var take := n - keep
	if take <= 0:
		return
	if _noise.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 98
		for i in 256:
			_noise.append(rng.randf())
	var w: int = l["w"]
	var h: int = l["h"]
	var img: Image = l["img"]
	var reach := REACH * float(w)
	var ragged := pow(RAGGED * float(w), 2.0)
	var far := PackedFloat32Array()
	far.resize(n)
	for i in n:
		var p := left[i]
		var rx := float(p % w) - at.x
		var ry := float(p / w) - at.y
		var along := maxf(0.0, absf(rx * way.x + ry * way.y) - reach)
		var across := rx * way.y - ry * way.x
		far[i] = across * across + along * along + _noise[(p * 37 + salt * 11) & 255] * ragged
	var order := far.duplicate()
	order.sort()
	var limit := order[take - 1]
	var push := Vector2i((way * PUSH_PX).round()) if _pushes else Vector2i.ZERO
	var push_far := limit + pow(0.16 * float(w), 2.0)
	var stay := PackedInt32Array()
	var moved := PackedInt32Array()
	var moved_c := PackedColorArray()
	var every := maxi(1, take / BITS)
	var gone := 0
	var mesh := l["mesh"] as MeshInstance3D
	var size := (mesh.mesh as QuadMesh).size
	for i in n:
		var p := left[i]
		if far[i] <= limit:
			if gone % every == every - 1 and (out["at"] as PackedVector3Array).size() < BITS:
				var uv := Vector2((float(p % w) + 0.5) / float(w), (float(p / w) + 0.5) / float(h))
				out["at"].append(mesh.global_transform * _from_picture(uv, size))
				out["colors"].append(img.get_pixel(p % w, p / w))
			gone += 1
			img.set_pixel(p % w, p / w, Color(0, 0, 0, 0))
		elif _pushes and far[i] <= push_far:
			moved.append(p)
			moved_c.append(img.get_pixel(p % w, p / w))
			img.set_pixel(p % w, p / w, Color(0, 0, 0, 0))
		else:
			stay.append(p)
	if not moved.is_empty():
		var taken := PackedByteArray()
		taken.resize(w * h)
		for p in stay:
			taken[p] = 1
		for i in moved.size():
			var p := moved[i]
			var to := p
			# As far along as there is room for it, or where it was, or anywhere beside.
			for k in [1.0, 0.67, 0.34, 0.0]:
				var x := p % w + roundi(float(push.x) * k)
				var y := p / w + roundi(float(push.y) * k)
				if x >= 0 and y >= 0 and x < w and y < h and taken[y * w + x] == 0:
					to = y * w + x
					break
			if taken[to] != 0:
				continue
			taken[to] = 1
			stay.append(to)
			img.set_pixel(to % w, to / w, moved_c[i])
	l["left"] = stay
	(l["tex"] as ImageTexture).update(img)
