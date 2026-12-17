extends Node

## Before wardens and camps (scripts/profiles.gd) every save was here; it is still the
## folder when no camp is active.
const SAVE_DIR := "user://saves"
const SAVE_FILE_SUFFIX := ".ccs2save.json"
const SAVE_VERSION := 2
const MAX_AUTOSAVES := 18
## The camp at its last few mornings (main writes one at each dawn and when a camp starts):
## where a death goes back to (the game over's "Back to the morning").
const MAX_MORNINGS := 3


## The active camp's saves (scripts/profiles.gd activate_camp); "" = none chosen.
var save_dir := ""
## Just the kind and date of each known position in this camp. The load
## menu still reads each save. Only the minute-by-minute rotation uses
## this index. A candidate for removal is always checked on disk as well.
var _rotation := {}


func _ready() -> void:
	pass


func set_save_dir(dir: String) -> void:
	if save_dir != dir:
		_rotation.clear()
	save_dir = dir


func _dir() -> String:
	return save_dir if save_dir != "" else SAVE_DIR


func _manifest_path() -> String:
	return _dir().path_join("manifest.json")


func has_saves() -> bool:
	return not list_saves().is_empty()


func list_saves(in_dir: String = "") -> Array[Dictionary]:
	var saves: Array[Dictionary] = []
	var folder := in_dir if in_dir != "" else _dir()
	# No camp chosen: nothing to continue or load (the old folder is the camps' now).
	if in_dir == "" and save_dir == "" and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://profiles")):
		return saves
	var dir := DirAccess.open(folder)
	if dir == null:
		return saves

	dir.list_dir_begin()
	while true:
		var file_name := dir.get_next()
		if file_name.is_empty():
			break
		if dir.current_is_dir():
			continue
		if not file_name.ends_with(SAVE_FILE_SUFFIX):
			continue
		var path := folder.path_join(file_name)
		var parsed := _read_json_file(path)
		if parsed.is_empty():
			continue
		var item := _extract_meta(parsed, path, file_name)
		saves.append(item)
		if folder == _dir():
			_remember(path, item)
	dir.list_dir_end()

	saves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("updated_unix", 0)) > int(b.get("updated_unix", 0))
	)
	return saves


func get_latest_save_path() -> String:
	var manifest := _read_json_file(_manifest_path())
	var candidate := str(manifest.get("latest_path", "")).strip_edges()
	if not candidate.is_empty() and FileAccess.file_exists(ProjectSettings.globalize_path(candidate)):
		return candidate
	var saves := list_saves()
	if saves.is_empty():
		return ""
	return str(saves[0].get("path", ""))


func read_save(path: String) -> Dictionary:
	var normalized := _normalize_path(path)
	if normalized.is_empty():
		return {}
	var parsed := _read_json_file(normalized)
	if parsed.is_empty():
		return {}
	if int(parsed.get("save_version", 0)) <= 0:
		parsed["save_version"] = SAVE_VERSION
	return parsed


func delete_save(path: String) -> bool:
	var normalized := _normalize_path(path)
	if normalized.is_empty():
		return false
	var manifest := _read_json_file(_manifest_path())
	var manifest_latest := str(manifest.get("latest_path", "")).strip_edges()
	var abs_path := ProjectSettings.globalize_path(normalized)
	if not FileAccess.file_exists(abs_path):
		return false
	var err := DirAccess.remove_absolute(abs_path)
	if err != OK:
		return false

	_rotation.erase(normalized)
	if manifest_latest == normalized:
		_write_manifest_latest("")
	return true


func write_save(snapshot: Dictionary, slot_name: String = "", kind: String = "manual") -> String:
	_ensure_save_dir()
	var timestamp := int(Time.get_unix_time_from_system())
	var seq := int(Time.get_ticks_usec() % 1000000)
	var safe_kind := _sanitize_name(kind)
	if safe_kind.is_empty():
		safe_kind = "manual"

	# Only the envelope and the metadata are written to here.
	var out := snapshot.duplicate()
	out["save_version"] = SAVE_VERSION

	var meta := {}
	if out.has("meta") and out["meta"] is Dictionary:
		meta = (out["meta"] as Dictionary).duplicate(true)
	meta["slot_name"] = slot_name.strip_edges() if not slot_name.strip_edges().is_empty() else _default_slot_name(safe_kind, timestamp)
	meta["kind"] = safe_kind
	meta["updated_unix"] = timestamp
	if not meta.has("created_unix"):
		meta["created_unix"] = timestamp
	out["meta"] = meta

	var file_name := "%s_%d_%d%s" % [safe_kind, timestamp, seq, SAVE_FILE_SUFFIX]
	var path := _dir().path_join(file_name)
	var json := JSON.stringify(out, "\t")
	if json.is_empty():
		return ""
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	var stored := file.store_string(json)
	file.flush()
	var err := file.get_error()
	file.close()
	if not stored or err != OK:
		return ""

	_write_manifest_latest(path)
	_remember(path, meta)
	if safe_kind == "autosave":
		_prune_kind("autosave", MAX_AUTOSAVES, path)
	elif safe_kind == "morning":
		_prune_kind("morning", MAX_MORNINGS, path)
	return path


## The latest morning save of the camp's whose day is `day` or before (a morning of a later
## day is another run's: a save from before was loaded); "" when there is none.
func morning_for(day: int) -> String:
	for item in list_saves():
		if str(item.get("kind", "")) == "morning" and int(item.get("day", 0)) <= day:
			return str(item.get("path", ""))
	return ""


func _extract_meta(parsed: Dictionary, path: String, file_name: String) -> Dictionary:
	var meta := {}
	if parsed.has("meta") and parsed["meta"] is Dictionary:
		meta = (parsed["meta"] as Dictionary).duplicate(true)

	var updated_unix := int(meta.get("updated_unix", 0))
	if updated_unix <= 0:
		updated_unix = int(FileAccess.get_modified_time(path))

	var created_unix := int(meta.get("created_unix", updated_unix))
	var slot_name := str(meta.get("slot_name", file_name))
	var kind := str(meta.get("kind", "manual"))

	# Camp summary for the load list (the whole file is parsed here anyway).
	var state: Dictionary = parsed.get("state", {}) if parsed.get("state", {}) is Dictionary else {}
	var runtime: Dictionary = parsed.get("runtime", {}) if parsed.get("runtime", {}) is Dictionary else {}
	var guests_any = state.get("guests", [])
	return {
		"path": path,
		"file_name": file_name,
		"slot_name": slot_name,
		"kind": kind,
		"created_unix": created_unix,
		"updated_unix": updated_unix,
		"day": int(runtime.get("day_index", state.get("day", 1))),
		"time_hours": float(runtime.get("time_of_day_hours", 9.0)),
		"money": int(state.get("money", 0)),
		"guests": (guests_any as Array).size() if guests_any is Array else 0,
		# Hosted as a co-op camp (main.gd: the CO-OP page's Host last camp).
		"coop": bool(parsed.get("coop", false)),
	}


## The newest save of a camp hosted for two, or {}.
func latest_coop_save() -> Dictionary:
	for item in list_saves():
		if bool(item.get("coop", false)):
			return item
	return {}


func _remember(path: String, meta: Dictionary) -> void:
	_rotation[path] = {
		"path": path,
		"stamp": FileAccess.get_modified_time(path),
		"kind": meta.kind,
		"updated": meta.updated_unix,
	}


## Rotate just this kind. Read unknown and externally changed files once.
## Newest is already in the manifest, even on a clock that went backwards.
func _prune_kind(kind: String, keep: int, newest: String) -> void:
	if save_dir == "" and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://profiles")):
		return
	var folder := _dir()
	var older: Array[Dictionary] = []
	for name in DirAccess.get_files_at(folder):
		if not name.ends_with(SAVE_FILE_SUFFIX):
			continue
		var path := folder.path_join(name)
		if path == newest:
			continue
		if not _rotation.has(path) or _rotation[path].stamp != FileAccess.get_modified_time(path):
			var parsed := _read_json_file(path)
			if parsed.is_empty():
				_rotation.erase(path)
				continue
			_remember(path, _extract_meta(parsed, path, name))
		if _rotation[path].kind == kind:
			older.append(_rotation[path])
	if older.size() < keep:
		return
	older.sort_custom(func(a, b): return a.updated > b.updated)
	for i in range(keep - 1, older.size()):
		var path: String = older[i].path
		# Timestamps have second precision. A manual save could have
		# replaced this file within that same second.
		var parsed := _read_json_file(path)
		_rotation.erase(path)
		if parsed.is_empty():
			continue
		var item := _extract_meta(parsed, path, path.get_file())
		if item.kind == kind and item.updated_unix == older[i].updated:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _read_json_file(path: String) -> Dictionary:
	var normalized := _normalize_path(path)
	if normalized.is_empty():
		return {}
	var abs_path := ProjectSettings.globalize_path(normalized)
	if not FileAccess.file_exists(abs_path):
		return {}
	var file := FileAccess.open(normalized, FileAccess.READ)
	if file == null:
		return {}
	var txt := file.get_as_text()
	file.close()
	if txt.strip_edges().is_empty():
		return {}
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _write_manifest_latest(path: String) -> void:
	_ensure_save_dir()
	var payload := {"latest_path": path}
	var file := FileAccess.open(_manifest_path(), FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.flush()
	file.close()


func _normalize_path(path: String) -> String:
	var p := path.strip_edges()
	if p.is_empty():
		return ""
	if p.begins_with("user://"):
		return p
	return _dir().path_join(p)


func _default_slot_name(kind: String, timestamp: int) -> String:
	var dt := Time.get_datetime_dict_from_unix_time(timestamp)
	var date_txt := "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 1970)),
		int(dt.get("month", 1)),
		int(dt.get("day", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0))
	]
	return "%s %s" % [kind.capitalize(), date_txt]


func _sanitize_name(raw: String) -> String:
	var src := raw.strip_edges().to_lower()
	if src.is_empty():
		return ""
	var out := ""
	for i in src.length():
		var ch := src.substr(i, 1)
		var is_alnum := (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")
		out += ch if is_alnum else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.strip_edges()


func _ensure_save_dir() -> void:
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(_dir())):
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir()))
