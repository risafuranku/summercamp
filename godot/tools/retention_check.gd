extends SceneTree

## Exercise the same writer and retention policy as a long game, in a new
## test folder. Optional --sample=... is a save from a test camp.
const STORE = preload("res://scripts/save_manager.gd")
var failures: Array[String] = []


func _init() -> void:
	var store := STORE.new()
	var folder := "user://retention_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	store.set_save_dir(folder)
	var data := {"state": {"guests": [], "money": 1200}, "runtime": {"day_index": 1}}
	for i in 160:
		data.state.guests.append({"name": "Jana", "room": i, "stay": [i, i + 1, i + 2], "rating": 4})
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sample="):
			data = JSON.parse_string(FileAccess.get_file_as_string(arg.trim_prefix("--sample=")))
	var before := JSON.stringify(data)
	var manual := store.write_save(data, "Leave this one", "manual")
	var unchanged := FileAccess.get_file_as_string(manual)
	# A renamed manual file must stay even with a misleading file name.
	var renamed := folder.path_join("autosave_1_10" + STORE.SAVE_FILE_SUFFIX)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(manual), ProjectSettings.globalize_path(renamed))
	var last := ""
	var start := Time.get_ticks_usec()
	for day in 5:
		var morning := data.duplicate()
		morning.runtime = {"day_index": day + 1}
		store.write_save(morning, "Morning", "morning")
	var laps := []
	for i in STORE.MAX_AUTOSAVES + 12:
		var now := Time.get_ticks_usec()
		last = store.write_save(data, "Auto %d" % i, "autosave")
		if i >= STORE.MAX_AUTOSAVES:
			laps.append((Time.get_ticks_usec() - now) * 0.001)
		if last.is_empty() or not FileAccess.file_exists(last) or store.get_latest_save_path() != last:
			failures.append("last auto was lost")
	var total := (Time.get_ticks_usec() - start) * 0.001
	laps.sort()
	print("RETENTION bytes %d full folder p50 %.2f ms worst %.2f ms, 35 saves %.2f ms" % [
		unchanged.length(), laps[laps.size() / 2], laps[-1], total])
	var counts := {"manual": 0, "autosave": 0, "morning": 0}
	for item in store.list_saves():
		counts[item.kind] += 1
	if counts.manual != 2 or counts.autosave != STORE.MAX_AUTOSAVES or counts.morning != STORE.MAX_MORNINGS:
		failures.append("wrong limits " + str(counts))
	if FileAccess.get_file_as_string(manual) != unchanged or FileAccess.get_file_as_string(renamed) != unchanged:
		failures.append("manual changed")
	if JSON.stringify(data) != before:
		failures.append("writer changed the caller's data")
	store.set_save_dir(folder + "/other")
	var other := store.write_save(data, "Other", "autosave")
	if store.list_saves().size() != 1 or store.get_latest_save_path() != other:
		failures.append("mixed camps")
	# The directory's rotation index still thinks this is the oldest
	# automatic save. Replace it within the same timestamp tick.
	var replaced := store._dir().path_join("autosave_1_11" + STORE.SAVE_FILE_SUFFIX)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(manual), ProjectSettings.globalize_path(replaced))
	store._remember(replaced, {"kind": "autosave", "updated_unix": 1})
	store._prune_kind("autosave", 1, other)
	if FileAccess.get_file_as_string(replaced) != unchanged:
		failures.append("rotation trusted an outdated index")
	store.set_save_dir(folder)
	if not store.delete_save(manual) or store.list_saves().size() != 1 + STORE.MAX_AUTOSAVES + STORE.MAX_MORNINGS:
		failures.append("manual deletion")
	store.free()
	for why in failures:
		print("RETENTION ", why)
	print("RETENTION CHECK: ", "PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)
