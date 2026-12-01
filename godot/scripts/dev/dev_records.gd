extends RefCounted

## Where developer mode's records are kept and how one is written (docs/devmode.md Records): a
## folder a record, named by its time and warden, with zaznam.md (the note, then the game's state
## in plain lines), stav.json, snimek.<ext> (with the pen) and snimek_cisty.<ext>. Run from the
## working copy: the repo's zaznamy/ (gitignored); a built game: user://zaznamy/; a test: the
## folder in SUMMERCAMP_ZAZNAMY.

const STATE = preload("res://scripts/dev/dev_state.gd")
const CZ := {"á": "a", "č": "c", "ď": "d", "é": "e", "ě": "e", "í": "i", "ň": "n", "ó": "o", "ř": "r", "š": "s", "ť": "t", "ú": "u", "ů": "u", "ý": "y", "ž": "z"}


static func root() -> String:
	# (Tests write theirs elsewhere: never into the warden's own records.)
	if OS.get_environment("SUMMERCAMP_ZAZNAMY") != "":
		return OS.get_environment("SUMMERCAMP_ZAZNAMY")
	if OS.has_feature("template"):
		return OS.get_user_data_dir().path_join("zaznamy")
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path().path_join("zaznamy")


## A record written; its folder. `drawn` and `clean` are the pictures' bytes in `ext`.
static func write(warden: String, note: String, state: Dictionary, drawn: PackedByteArray, clean: PackedByteArray, ext := "png") -> String:
	var d := Time.get_datetime_dict_from_system()
	var stamp := "%04d-%02d-%02d_%02d-%02d-%02d" % [d.year, d.month, d.day, d.hour, d.minute, d.second]
	var when := "%d. %d. %04d %02d:%02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute, d.second]
	var folder := root().path_join("%s_%s" % [stamp, slug(warden)])
	var n := 2
	while DirAccess.dir_exists_absolute(folder):
		folder = root().path_join("%s_%s-%d" % [stamp, slug(warden), n])
		n += 1
	DirAccess.make_dir_recursive_absolute(folder)
	_put(folder.path_join("zaznam.md"), STATE.markdown(when, warden, note, state, ext).to_utf8_buffer())
	_put(folder.path_join("stav.json"), JSON.stringify({"note": note, "warden": warden, "when": when, "state": state}, "\t").to_utf8_buffer())
	_put(folder.path_join("snimek." + ext), drawn)
	_put(folder.path_join("snimek_cisty." + ext), clean)
	return folder


## A warden's name for a folder: lower case, Czech letters plain, the rest dashes.
static func slug(name: String) -> String:
	var out := ""
	for ch in name.to_lower():
		var c: String = CZ.get(ch, ch)
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "-"
	while out.contains("--"):
		out = out.replace("--", "-")
	out = out.trim_prefix("-").trim_suffix("-")
	return out if out != "" else "warden"


static func _put(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)
