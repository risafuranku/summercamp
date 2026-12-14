extends "res://scripts/asset_warmup.gd"

## A guest can bring a particular enemy at night. Start reading its art and
## sounds as soon as the guest appears in the forecast. This never rolls the
## night or creates a brain. A late check-in still has the normal load path.
const FIGURE = preload("res://scripts/figures/doom_figure.gd")

var _asked := {}


func _ready() -> void:
	name = "NightWarmup"
	_batch = 3
	_optional = true
	set_process(false)


func forecast(rows: Array, scripts: Dictionary) -> void:
	for row in rows:
		var kind := str(row.get("archetype", ""))
		if int(row.get("count", 0)) <= 0 or _asked.has(kind) or not scripts.has(kind):
			continue
		_asked[kind] = true
		var constants: Dictionary = scripts[kind].get_script_constant_map()
		_assets(constants)
		# Some paths are assembled at runtime by the brains and doom_figure.
		match kind:
			"quiet_guy":
				_atlas("silent_s1")
			"drunk":
				_atlas("ph")
				for pose in constants.ANIM:
					_todo.append_array(scripts[kind].animation_frames(pose))
			"tramp":
				_atlas(constants.SET)
			"picker":
				for id in constants.SETS:
					_atlas(id)
	if not _todo.is_empty():
		set_process(true)


## Read the same constants as the enemies, including lists of poses and sounds.
func _assets(value: Variant) -> void:
	if value is Dictionary:
		_assets(value.values())
	elif value is Array:
		for v in value:
			_assets(v)
	elif value is String:
		var file: String = value
		if file.begins_with("res://assets/") and file.get_extension() in ["png", "mp3", "ogg", "wav", "webp"]:
			_todo.append(file)
			if file.contains("/sm_") and file.ends_with(".png"):
				_todo.append(file.replace("/sm_", "/sm2_"))


func _atlas(id: String) -> void:
	_todo.append(FIGURE.SETS_DIR + id + ".png")
	_todo.append(FIGURE.SETS_DIR + id + ".json")


func _finished() -> void:
	set_process(false)
