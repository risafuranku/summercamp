extends "res://scripts/pda/apps/list_app.gd"

## Messages: what came over the air, the newest first, when it came at the right. They only tell:
## what has to be done is on the board (tasks_app.gd), a message about it leads to the same
## place while it lasts. A message and its job are one thing to read (mark_read).

const KEEP := 40
var messages: Array = []
var _serial := 0


func add(text: String, kind: int, group: String, at: String, link := "", icon := "inbox") -> void:
	_serial += 1
	var m := {"text": text, "kind": kind, "group": group, "at": at, "read": false, "link": link, "icon": icon, "id": "log%d" % _serial}
	if group != "" and not messages.is_empty() and messages[0].group == group and messages[0].link == link and not messages[0].read:
		messages.pop_front()
	messages.push_front(m)
	if messages.size() > KEEP:
		messages.pop_back()


## Those the board does not already count: a message about a job not seen yet is that job's.
func unread() -> int:
	return messages.filter(func(m): return not m.read and os.guide.live_entry(m.link).get("read", true)).size()


func empty() -> String:
	return os.tr("No messages.")


func opened() -> void:
	super.opened()
	# Back from the map: to the message that led there.
	var led := str(os.guide.target.get("message", ""))
	if led != "" and os.from == "map":
		seek(led)
		return
	for m in messages:
		if not m.read:
			seek(str(m.id))
			return
	seek(led)


func rows() -> Array:
	var out: Array = []
	for m in messages:
		var entry: Dictionary = os.guide.resolve(m.link)
		var goes: bool = not entry.is_empty() and entry.pos.is_finite()
		out.append({"id": m.id, "icon": m.icon, "title": m.text, "right": m.at, "unread": not m.read,
			"goes": goes, "on": goes and m.id == os.guide.target.get("message", ""), "tall": 5})
	return out


func seen(row: Dictionary) -> void:
	for m in messages:
		if m.id == row.id:
			m.read = true
			var live: Dictionary = os.guide.live_entry(m.link)
			if not live.is_empty():
				live.read = true
			return


## The plan and the board acknowledge the job and every message about it.
func mark_read(entry: Dictionary) -> void:
	entry.read = true
	if entry.get("id", "") == "":
		return
	for m in messages:
		if not m.read and os.guide.live_entry(m.link).get("id", "") == entry.id:
			m.read = true


func choose(id: String) -> void:
	for m in messages:
		if m.id != id:
			continue
		var entry: Dictionary = os.guide.resolve(m.link)
		if not entry.is_empty() and entry.pos.is_finite():
			os.guide.pin(entry, id)
			os.open_app("map")
		return
