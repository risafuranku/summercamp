extends RefCounted

## News of work done in the camp (a lodging made up, a party checked in, a thing mended, a
## night's job or the day's trouble sorted). The warden who did it has just seen it and is not
## told; the other wardens read it on their PDA, and everybody does when one of the hands did
## it (Richard 23. 12. 2026: „nedávej upozornění tomu, kdo uklidil ubikaci, že je ubikace
## uklizená, to samý s ubytováním apod“).
##
## The host tells: the camp runs there and it knows who asked (coop.gd `sender`). What goes to
## the others is what happened, each machine writes the line in its own language.

const INSTANCE = preload("res://scripts/instance/instance.gd")

## Who did it, when it was no warden (one of the hands, the van, the clock), and the host's id.
const NOBODY := 0
const HOST := 1

var main: Node
## Up while one of the hands is at it (scripts/staff/staff_runtime.gd).
var by_hands := false


func _init(host: Node) -> void:
	main = host


## The warden whose doing is running just now (theirs, or their request on the host).
func doer() -> int:
	if by_hands:
		return NOBODY
	var coop = INSTANCE.coop(main)
	if coop.sender != 0:
		return coop.sender
	return main.multiplayer.get_unique_id() if coop.is_client() else HOST


## Whether that is the warden at this machine.
func mine(who: int) -> bool:
	return who == (main.multiplayer.get_unique_id() if INSTANCE.coop(main).is_client() else HOST)


## `what` is done ("room" [key], "guests" [their name], "mended" [type, broken before, cost],
## "job" [its title], "found" and "came_alone" [who was lost in the corn]), by `who` (whoever's
## doing is running, when not given).
func tell(what: String, data: Array, who := -1) -> void:
	var coop = INSTANCE.coop(main)
	if coop.is_client():
		return
	var by := doer() if who < 0 else who
	hear(what, data, by)
	if coop.has_partner():
		coop.send_fact("work_done", [what, data, by])


## Each its own message ("room:17:4"): two cabins made up while you were away are two lines.
func hear(what: String, data: Array, by: int) -> void:
	if not mine(by) and main._hud_manager != null:
		main._hud_manager.push_pager(_line(what, data), 3 if what == "came_alone" else 1, "%s:%s" % [what, data[0]])


func _line(what: String, data: Array) -> String:
	match what:
		"room":
			return "%s is ready." % INSTANCE.guests(main).room_label(str(data[0]))
		"guests":
			return "%s checked in." % str(data[0])
		"mended":
			return ("%s repaired. -$%d" if bool(data[1]) else "%s serviced. -$%d") % [_thing(str(data[0])), int(data[2])]
		"job":
			return "%s: sorted." % main.tr(str(data[0]))
		"found":
			return "%s is back in the camp, shaking. (mood +15)" % str(data[0])
		"came_alone":
			return "At first light %s walked out of the corn alone. They won't say what they saw." % str(data[0])
	return ""


func _thing(type: String) -> String:
	var def = INSTANCE.core(main).registry.get_def(StringName(type))
	return str(def.display_name).split(" (")[0] if def != null else type.capitalize()
