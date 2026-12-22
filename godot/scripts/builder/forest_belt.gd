extends RefCounted

## The forest round the camp on Builder's map: the ground goes on past the last tile (the
## lake as lake, the lane as a lane, the rest under trees) and into the dark, instead of the
## camp hanging in a black nothing. Meshes made once at one unit a tile, as the ground is
## (crt_map_panel._build_ground), and drawn scaled; the trees nearest the front edge keep a
## tile off it, so nothing of the camp stands behind them.

const PATH_TILES = preload("res://scripts/path_tiles.gd")
const RING := 15
## A tile of the lane over the whole gravel tile (the quad's corners: back, right, front, left).
const LANE_UV := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
const TREES_TO := 12
const SPRUCE := "res://assets/textury/builder/strom.png"
const BIRCH := "res://assets/textury/builder/iso_birch.png"
## A tree's square in tiles, and how much of it is over its foot (crt_map_panel's trees).
const TREE := 0.925
const TREE_UP := 0.58

static var _atlas: Texture2D

var _ground: ArrayMesh
var _plain: ArrayMesh
var _lane: ArrayMesh
var _behind: ArrayMesh
var _before: ArrayMesh
var _tex: Texture2D


func build(map, gm, dims: Vector2i, ground_tex: Texture2D) -> void:
	_tex = ground_tex
	if _atlas == null:
		_atlas = _both_trees()
	var tv := PackedVector2Array()
	var tc := PackedColorArray()
	var tu := PackedVector2Array()
	var lv := PackedVector2Array()
	var lc := PackedColorArray()
	var lu := PackedVector2Array()
	var cv := PackedVector2Array()
	var cc := PackedColorArray()
	var trees := [[PackedVector2Array(), PackedColorArray(), PackedVector2Array()], [PackedVector2Array(), PackedColorArray(), PackedVector2Array()]]
	# Row by row from the back, so the trees come out in drawing order.
	for sum in range(-2 * RING, dims.x + dims.y + 2 * RING - 1):
		for x in range(maxi(-RING, sum - dims.y - RING + 1), mini(dims.x + RING, sum + RING + 1)):
			var d := Vector2i(x, sum - x)
			var out := Vector2i(maxi(-d.x, d.x - dims.x + 1), maxi(-d.y, d.y - dims.y + 1))
			var far := maxi(out.x, out.y)
			if far <= 0:
				continue
			var kind := int(gm.get_tile_type(map._display_to_coord(d.clamp(Vector2i.ZERO, dims - Vector2i.ONE))))
			var h: float = map._hash01(d + Vector2i(131, 57))
			var h2: float = map._hash01(d * 3 + Vector2i(17, 211))
			var c := Vector2((d.x - d.y) * 0.5, (d.x + d.y) * 0.25)
			var quad := PackedVector2Array([c + Vector2(0, -0.25), c + Vector2(0.5, 0), c + Vector2(0, 0.25), c + Vector2(0, -0.25), c + Vector2(0, 0.25), c + Vector2(-0.5, 0)])
			var dim := pow(1.0 - float(far) / float(RING + 1), 1.4)
			if kind == map.grid_manager.TILE_RESERVED:
				# The lane goes on as a lane, in the gravel the camp's paths have.
				var gravel := 0.05 + 0.85 * dim
				map._add_quad(lv, lc, quad, Color(gravel, gravel, gravel))
				lu.append_array(LANE_UV)
			elif kind == map.grid_manager.TILE_LAKE or ground_tex == null:
				map._add_quad(cv, cc, quad, map.BG_COLOR.lerp(map.WATER if kind == map.grid_manager.TILE_LAKE else map.GROUND_A, 0.85 * dim))
			else:
				var shade: float = (0.05 + 0.75 * dim) * (0.94 + h * 0.12)
				map._add_quad(tv, tc, quad, Color(shade, shade, shade))
				for q in quad:
					tu.append(q / 2.5)
			if kind == map.grid_manager.TILE_LAKE or kind == map.grid_manager.TILE_RESERVED or far > TREES_TO or h > (0.55 if far == 1 else 0.9):
				continue
			var front := d.x >= dims.x or d.y >= dims.y
			if front and far == 1:
				continue
			var set: Array = trees[1 if front else 0]
			var size := TREE * (0.92 + 0.3 * h2)
			var at := c + Vector2((h2 - 0.5) * 0.4, (h - 0.45) * 0.2) - Vector2(size * 0.5, size * TREE_UP)
			var lit := 0.10 + 0.72 * pow(1.0 - float(far) / float(TREES_TO + 1), 1.2)
			map._add_quad(set[0], set[1], PackedVector2Array([at, at + Vector2(size, 0), at + Vector2(size, size), at, at + Vector2(size, size), at + Vector2(0, size)]), Color(lit * 0.94, lit, lit * 0.98))
			var u := 0.5 if h2 > 0.88 else 0.0
			for q in [Vector2(u, 0), Vector2(u + 0.5, 0), Vector2(u + 0.5, 1), Vector2(u, 0), Vector2(u + 0.5, 1), Vector2(u, 1)]:
				set[2].append(q)
	_ground = map._mesh_2d(tv, tc, tu)
	_plain = map._mesh_2d(cv, cc)
	_lane = map._mesh_2d(lv, lc, lu)
	_behind = map._mesh_2d(trees[0][0], trees[0][1], trees[0][2])
	_before = map._mesh_2d(trees[1][0], trees[1][1], trees[1][2])


## Both under the camp's transform (one unit a tile).
func draw_under(cv: CanvasItem) -> void:
	if _ground != null:
		cv.draw_mesh(_ground, _tex)
	if _plain != null:
		cv.draw_mesh(_plain, null)
	if _lane != null:
		cv.draw_mesh(_lane, PATH_TILES.texture(255))
	if _behind != null:
		cv.draw_mesh(_behind, _atlas)


func draw_over(cv: CanvasItem) -> void:
	if _before != null:
		cv.draw_mesh(_before, _atlas)


## The spruce and the birch in one picture: one mesh keeps them in drawing order.
static func _both_trees() -> Texture2D:
	var both: Image = null
	var i := 0
	for path in [SPRUCE, BIRCH]:
		var img: Image = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		if both == null:
			both = Image.create(img.get_width() * 2, img.get_height(), false, Image.FORMAT_RGBA8)
		elif img.get_size() != Vector2i(both.get_width() / 2, both.get_height()):
			img.resize(both.get_width() / 2, both.get_height(), Image.INTERPOLATE_NEAREST)
		both.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i * img.get_width(), 0))
		i += 1
	return ImageTexture.create_from_image(both)
