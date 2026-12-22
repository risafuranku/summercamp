extends "res://scripts/pda/apps/list_app.gd"

## Tasks: the camp's one live board (field_guide.gd `live`), what waits for the warden first, who
## is on the way after it, what somebody already sees to last. Until 22. 12. the notifications
## had it too, as a tab of theirs. In the story camp Vera's step stands over it. A tap takes the
## job on the plan, the compass leads there; done, by anybody, it is gone.

const GROUPS := [["now", "To do"], ["coming", "On the way"], ["taken", "In hand"]]


## The place of each job in the list, set when the app comes up: a list that sorts itself as
## you walk cannot be tapped. What came since stands on top.
var _rank := {}


func unread() -> int:
	return os.guide.live.values().filter(func(e): return not e.read).size()


func empty() -> String:
	return os.tr("Nothing waits for you.")


## Back from the plan: on the job it led to. Else on the first not seen yet.
func opened() -> void:
	super.opened()
	_rank_jobs()
	var led := str(os.guide.target.get("id", ""))
	if led == "" or os.from != "map":
		for e in os.guide.live.values():
			if not e.read:
				seek(str(e.id))
				return
	seek(led)


## What runs out of time first, the rest from the nearest.
func _rank_jobs() -> void:
	var order: Array = []
	for e in os.guide.live.values():
		var far: float = float(os.metres_to(e.pos)) if e.pos.is_finite() else 0.0
		order.append([float(e.left) if e.left >= 0.0 else 2.0 + far, str(e.id)])
	order.sort()
	_rank.clear()
	for i in order.size():
		_rank[order[i][1]] = i


func rows() -> Array:
	var out: Array = []
	var vera := _checklist()
	if not vera.is_empty():
		out.append(vera)
	var aim := str(os.guide.target.get("id", ""))
	for g in GROUPS:
		var some: Array = os.guide.live.values().filter(func(e): return e.group == g[0])
		if some.is_empty():
			continue
		some.sort_custom(func(a, b): return int(_rank.get(a.id, -1)) < int(_rank.get(b.id, -1)))
		out.append({"head": os.tr(str(g[1])), "n": some.size()})
		for e in some:
			var goes: bool = e.pos.is_finite()
			var right := str(e.when)
			if right == "" and goes:
				right = "%d m" % os.metres_to(e.pos)
			out.append({"id": e.id, "icon": e.icon, "title": e.title, "note": e.note, "right": right,
				"left": e.left, "unread": not e.read, "goes": goes, "on": aim != "" and aim == str(e.id)})
	return out


func _checklist() -> Dictionary:
	var hud = os.main.get("_hud_manager") if os.main != null else null
	var step: Dictionary = hud.get("_objective") if hud != null and hud.get("_objective") is Dictionary else {}
	if str(step.get("text", "")) == "":
		return {}
	return {"id": "vera", "icon": "flag", "title": os.tr(str(step.text)), "note": os.tr(str(step.get("hint", ""))),
		"right": os.tr(str(step.get("progress", ""))), "tall": 4}


func seen(row: Dictionary) -> void:
	os.app_node("inbox").mark_read(os.guide.live.get(row.id, {}))


func choose(id: String) -> void:
	var entry: Dictionary = os.guide.live.get(id, {})
	if not entry.is_empty() and entry.pos.is_finite():
		os.guide.pin(entry)
		os.open_app("map")
