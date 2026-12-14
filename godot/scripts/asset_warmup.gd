extends Node

## The loader reads assets while the game draws. Keep one reference after each
## successful request so a later load(path) finds the same resource in memory.
static var _held: Array = []
var _todo := PackedStringArray()
var _pending: Array[String] = []
var _batch := 16
var _optional := false


func _process(_delta: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var p: String = _pending[i]
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_held.append(ResourceLoader.load_threaded_get(p))
		_pending.remove_at(i)
	# Fallback art in the night lists may be absent. Bound even the lookups
	# during play. At boot the land can skip cached files in one go.
	var left := _batch if _optional else _todo.size()
	while left > 0 and _pending.size() < _batch and not _todo.is_empty():
		left -= 1
		var p := _todo[_todo.size() - 1]
		_todo.remove_at(_todo.size() - 1)
		if ResourceLoader.has_cached(p) or _pending.has(p) or (_optional and not ResourceLoader.exists(p)):
			continue
		if ResourceLoader.load_threaded_request(p) == OK:
			_pending.append(p)
	if _todo.is_empty() and _pending.is_empty():
		_finished()


func _finished() -> void:
	queue_free()


func _collect(dir: String) -> void:
	for e in ResourceLoader.list_directory(dir):
		if e.ends_with("/"):
			_collect(dir + e)
		elif e.get_extension().to_lower() in ["png", "jpg", "webp", "mp3", "ogg", "wav", "gd"]:
			_todo.append(dir + e)
