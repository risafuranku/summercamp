extends Control

## The camp in miniature on Builder's palette (RCT's map window): what the map shows is
## outlined on it, a press or a drag takes the map there. The map draws it, as it stands
## (crt_map_panel.draw_minimap), or the 3D view its own (map3d.draw_minimap).

const T = preload("res://scripts/os98/os_theme.gd")

var map: Control
var _seen: Variant = null
var _held := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true


func _view() -> Object:
	return map.map3d if map._in_3d() else map


func _inner() -> Rect2:
	return Rect2(Vector2(3, 3), size - Vector2(6, 6))


## Drawn again only when what it shows has moved.
func _process(_delta: float) -> void:
	if map == null or not is_visible_in_tree():
		return
	var now: Variant = _view().minimap_state()
	if now != _seen:
		_seen = now
		queue_redraw()


func _draw() -> void:
	draw_style_box(T.box("well", Color8(20, 27, 17), Vector4.ZERO), Rect2(Vector2.ZERO, size))
	if map != null:
		_view().draw_minimap(self, _inner())


func _gui_input(e: InputEvent) -> void:
	if map == null:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_held = e.pressed
		if _held:
			map._play("click", -14.0)
	elif not (e is InputEventMouseMotion and _held):
		return
	if _held:
		_view().minimap_go(e.position, _inner())
	accept_event()
