extends RefCounted

## What is happening in the camp now, for a developer (docs/devmode.md): a record's state
## (dev_record.gd: its zaznam.md and stav.json) and what the magnifier shows. Read only, from the
## camp's books and main's live bits, on whichever machine asks (a co-op client's books are the
## host's, from the pulse).

const INSTANCE = preload("res://scripts/instance/instance.gd")
const WEATHER := ["clear", "windy", "fog", "light rain", "rain", "storm", "event"]
## Lines of the game's own log (user://logs/godot.log) at the end of a record: errors show there.
const LOG_LINES := 40


static func gather(main: Node) -> Dictionary:
	var core = INSTANCE.core(main)
	var st = core.get_state()
	var out := {}
	var h := float(main.get("_time_of_day_hours"))
	out["time"] = {"day": int(core.get_day()), "clock": "%02d:%02d" % [int(h) % 24, int(fposmod(h, 1.0) * 60.0)], "night": bool(core.is_night()),
		"weather": WEATHER[clampi(int(main.get("_weather_state")), 0, WEATHER.size() - 1)]}
	out["camp"] = {"sandbox": bool(main.get("_sandbox")), "rules": (main.get("_camp_rules") as Dictionary).duplicate(), "money": int(core.get_money()),
		"save": str(main.get("_active_save_path"))}
	var player := main.get("_player") as Node3D
	var warden := {}
	if player != null:
		warden["at"] = _v(player.global_position)
		warden["facing_deg"] = int(round(rad_to_deg(player.rotation.y)))
		warden["health"] = int(main.get("_player_health"))
		var grid = main.get("grid_manager")
		if grid != null:
			var c: Vector2i = grid.world_to_grid(player.global_position)
			warden["tile"] = [c.x, c.y]
			var cell: Dictionary = st.grid.cells.get(c, {})
			if not cell.is_empty():
				warden["on"] = str(cell.get("type", ""))
	warden["in_room"] = main.has_method("_is_any_interior_open") and bool(main.call("_is_any_interior_open"))
	var dev = main.get("_dev_mode")
	if dev != null:
		warden["freelook"] = dev.freelook != null and dev.freelook.is_open()
		warden["builder"] = dev.builder != null and dev.builder.is_open()
	out["warden"] = warden
	var coop = INSTANCE.coop(main)
	var wardens: Array = []
	for id in coop.wardens.keys() if coop.get("wardens") is Dictionary else []:
		wardens.append(str(coop.name_of(id)))
	out["coop"] = {"role": "client" if coop.is_client() else ("host" if coop.is_host() else "alone"), "others": wardens}
	var guests: Array = []
	var by_status := {}
	var snap: Array = INSTANCE.guests(main).get_guest_life_snapshot() if INSTANCE.guests(main) != null and INSTANCE.guests(main).has_method("get_guest_life_snapshot") else []
	for g in snap:
		if not (g is Dictionary):
			continue
		var s := str(g.get("status", ""))
		by_status[s] = int(by_status.get(s, 0)) + int(g.get("party_size", 1))
		var act: Dictionary = g.get("activity", {})
		var worst: Dictionary = g.get("worst_need", {})
		guests.append({"id": int(g.get("id", -1)), "name": str(g.get("name", "")), "kind": str(g.get("archetype", "")), "size": int(g.get("party_size", 1)),
			"status": s, "mood": int(round(float(g.get("mood", 0.0)))), "doing": str(act.get("kind", "")), "at": str(act.get("to", "")),
			"worst_need": "%s %d" % [str(worst["need"]), int(worst.get("value", 0))] if worst.has("need") else "", "thought": str(g.get("thought", ""))})
	out["guests"] = {"by_status": by_status, "parties": guests}
	var places: Array = []
	var sites: Dictionary = (st.biz as Dictionary).get("sites", {}) if st.biz is Dictionary else {}
	for key in sites:
		var s2: Dictionary = sites[key]
		places.append({"at": str(key), "type": str(s2.get("type", "")), "crew": (s2.get("crew", []) as Array).size()})
	out["places"] = places
	var enemies: Array = []
	for b in main.get("_enemy_brains") if main.get("_enemy_brains") is Array else []:
		if b != null and is_instance_valid(b) and b.has_method("get_enemy_id"):
			enemies.append(str(b.get_enemy_id()))
	out["night"] = {"enemies": enemies, "director": str(main.call("debug_director_line")) if main.has_method("debug_director_line") and main.get("_director") != null else ""}
	var hud = main.get("_hud_manager")
	var feed: Array = []
	if hud != null and hud.get("feed_log") is Array:
		for f in (hud.get("feed_log") as Array).slice(-12):
			feed.append(str((f as Dictionary).get("text", "")))
	out["messages"] = feed
	out["perf"] = main.call("debug_perf") if main.has_method("debug_perf") else []
	out["log"] = log_tail(LOG_LINES)
	return out


## The last `n` lines of the game's log.
static func log_tail(n: int) -> Array:
	var f := FileAccess.open("user://logs/godot.log", FileAccess.READ)
	if f == null:
		return []
	var lines := f.get_as_text().split("\n")
	var out: Array = []
	for l in lines.slice(maxi(0, lines.size() - n - 1)):
		if l.strip_edges() != "":
			out.append(l)
	return out


## A record's zaznam.md: the note first, word for word, then the state in plain lines.
static func markdown(when: String, warden: String, note: String, s: Dictionary, ext := "png") -> String:
	var t: Dictionary = s.get("time", {})
	var w: Dictionary = s.get("warden", {})
	var c: Dictionary = s.get("camp", {})
	var g: Dictionary = s.get("guests", {})
	var lines: Array = []
	lines.append("# Záznam %s (%s)" % [when, warden])
	lines.append("")
	lines.append("> " + (note.strip_edges() if note.strip_edges() != "" else "(bez poznámky)"))
	lines.append("")
	lines.append("Obrázky: `snimek.%s` (s tužkou), `snimek_cisty.%s`. Stav strojově: `stav.json`." % [ext, ext])
	lines.append("")
	lines.append("## Stav hry")
	lines.append("- Den %d, %s, %s, %s" % [int(t.get("day", 1)), str(t.get("clock", "")), "noc" if bool(t.get("night", false)) else "den", str(t.get("weather", ""))])
	lines.append("- Správce: %s, dlaždice %s (%s), otočený %s°, zdraví %s%s%s%s" % [str(w.get("at", "")), str(w.get("tile", "")), str(w.get("on", "venku")),
		str(w.get("facing_deg", "")), str(w.get("health", "")), ", v místnosti" if bool(w.get("in_room", false)) else "",
		", freelook" if bool(w.get("freelook", false)) else "", ", Builder" if bool(w.get("builder", false)) else ""])
	var co: Dictionary = s.get("coop", {})
	lines.append("- Hra: %s, %s, pokladna %d, co-op %s %s" % ["sandbox" if bool(c.get("sandbox", false)) else "příběh", "vývojářský kemp" if bool((c.get("rules", {}) as Dictionary).get("dev", false)) else "běžný kemp",
		int(c.get("money", 0)), str(co.get("role", "")), str(co.get("others", []))])
	lines.append("- Pravidla: %s" % str(c.get("rules", {})))
	lines.append("- Hosté podle stavu: %s" % str(g.get("by_status", {})))
	for p in (g.get("parties", []) as Array).slice(0, 20):
		var pd: Dictionary = p
		lines.append("  - #%d %s (%s x%d): %s, nálada %d, dělá %s %s, nejhorší potřeba %s%s" % [int(pd["id"]), str(pd["name"]), str(pd["kind"]), int(pd["size"]),
			str(pd["status"]), int(pd["mood"]), str(pd["doing"]), str(pd["at"]), str(pd["worst_need"]), ("; \"%s\"" % str(pd["thought"])) if str(pd["thought"]) != "" else ""])
	for pl in s.get("places", []):
		lines.append("- Podnik %s na %s, pomocníků %d" % [str(pl["type"]), str(pl["at"]), int(pl["crew"])])
	var n: Dictionary = s.get("night", {})
	lines.append("- Noc: nepřátelé %s; režie: %s" % [str(n.get("enemies", [])), str(n.get("director", ""))])
	lines.append("- Výkon (fps, ms process, ms physics, draw calls): %s" % str(s.get("perf", [])))
	lines.append("")
	lines.append("## Poslední hlášky")
	for m in s.get("messages", []):
		lines.append("- " + str(m))
	lines.append("")
	lines.append("## Konec logu hry")
	lines.append("```")
	for l in s.get("log", []):
		lines.append(str(l))
	lines.append("```")
	return "\n".join(lines) + "\n"


static func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
