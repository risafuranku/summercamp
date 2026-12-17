extends Control

## Two prints of the actual papers, at the same resolution as the register.
## The desk, the close look and the hand-over all sample the same ink. Draw
## on arrival and when stamped, never read the whole desk back from the GPU.
const DWELL := 0.26
const RISE := 0.09

var _prints := {}
var _desk
var _key := {}
var _paper := ""
var _wait := 0.0
var _left := true
var _home := Vector2.ZERO
var _k := 1


func setup(desk, surface: SubViewport) -> void:
	_desk = desk
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hide()
	for paper in ["card", "slip"]:
		var sheet := SubViewport.new()
		sheet.size = Vector2i(desk.CARD_SIZE if paper == "card" else desk.SLIP_SIZE)
		sheet.transparent_bg = true
		sheet.disable_3d = true
		sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
		sheet.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		surface.add_child(sheet)
		var ink := Control.new()
		ink.size = Vector2(sheet.size)
		ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ink.draw.connect(desk.print_paper.bind(ink, paper, Vector2.ZERO))
		sheet.add_child(ink)
		_prints[paper] = sheet


func print_again(has_slip: bool) -> void:
	rest()
	for paper in _prints:
		if paper == "slip" and not has_slip:
			continue
		var vp: SubViewport = _prints[paper]
		vp.get_child(0).queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func picture(paper: String) -> Texture2D:
	return (_prints[paper] as SubViewport).get_texture()


func rest() -> void:
	hide()
	_wait = 0.0
	_paper = ""
	_key = {}


func follow(what: String, on_right: bool, delta: float) -> void:
	var key := what.begins_with("key:")
	if not key and not _prints.has(what):
		if _paper != "":
			rest()
		return
	if what != _paper:
		rest()
		if key:
			var i: int = _desk._key_index(what.trim_prefix("key:"))
			if i < 0:
				return
			_key = _desk._keys[i].duplicate()
			_key["short"] = _key["label"]
		_paper = what
		_left = on_right
	var delay := 0.105 if key else DWELL
	_wait += minf(delta, 0.1)
	if _wait < delay:
		return
	if not visible:
		resize()
		show()
		queue_redraw()
	var t := minf(1.0, (_wait - delay) / RISE)
	position = _home + Vector2(0, roundf(5 * _k * (1.0 - t) * (1.0 - t)))


func resize() -> void:
	if _paper.is_empty():
		return
	var plane := get_viewport().get_visible_rect().size
	var paper_size := picture(_paper).get_size() if _key.is_empty() else Vector2(68, 34)
	_k = maxi(1, floori(minf(plane.x / 307.0, plane.y / 166.0)))
	size = paper_size * _k
	var pad := 6.0 * _k
	if _key.is_empty():
		_home = Vector2(pad if _left else plane.x - size.x - pad, pad).floor()
	else:
		_home = Vector2(plane.x * 0.5 - size.x * 0.5, pad).floor()
	queue_redraw()


func _draw() -> void:
	if _paper.is_empty():
		return
	if not _key.is_empty():
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _k)
		var hook := Vector2(34, 11)
		_desk._draw_label(self, hook, _key, true)
		_desk._draw_key(self, hook, _key, true)
		draw_set_transform(Vector2.ZERO)
		return
	draw_rect(Rect2(Vector2(2, 3) * _k, size), Color(0, 0, 0, 0.42))
	draw_texture_rect(picture(_paper), Rect2(Vector2.ZERO, size), false)
