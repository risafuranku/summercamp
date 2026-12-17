extends "res://tools/coop_check.gd"

## Liblice for two (motel_view.gd, chapel_view.gd, town_trip.gd): a host and a joining copy.
## First both go into the Jednota, the pub and the kiosk in turn (jednota_view.gd,
## pub_view.gd, kiosk_view.gd) and each sees the other standing there.
## In the chapel the host lights two candles and the other sees them burn; at night both
## go in again and see as many flames on the stand (chapel_view._night_lit); in the evening
## the host is at the reception's counter when the other comes in, takes number four's key
## off the board (the other sees it go), goes off into the corridor; the other follows,
## sees the host there, the host goes in at four and the other after them (the door opens
## for whoever is with a warden inside). The host puts the set on and the other sees it
## on; the host lies down, the other sees them in the second bed, lies down too; a knock
## wakes both in the night (the host's night stops, the other's with it), both lie down
## again and wake in the room in the morning. Each side prints what it sees, tagged
## ["MOTEL <role> <tag>", hour, place, figures seen, sleepers, flames, key, event, keys on
## the board, the set on] for tools/motel_coop.py, and takes a picture.
##   godot --path godot res://tools/motel_coop.tscn -- --role=host --out=DIR

const BI := "_interior_manager._building_interior"
const TT := "_interior_manager.town_trip()"
const MOTEL_PORT := 24993


func _ready() -> void:
	super._ready()
	var into_town := [
		["eval", BI + "._exit_crt_view()"], ["wait", 1.0], ["eval", BI + ".close_interior()"], ["wait", 1.0],
		["eval", TT + "._ensure_town()"], ["wait", 2.0],
		["eval", TT + "._put_player(" + TT + "._town.arrive_spot())"], ["wait", 2.0],
	]
	if _role == "client":
		into_town.append_array([["eval", TT + "._put_player(" + TT + "._town.arrive_spot().translated_local(Vector3(0, 0, -3.2)))"], ["wait", 1.0]])
	# The shops: the host goes in first, the other follows, both look, both come out.
	var shops := []
	for p in ["jednota", "pub", "kiosk"]:
		if _role == "host":
			shops.append_array([
				["eval", TT + "._open_room('" + p + "')"], ["wait", 2.0], ["coop_signal", "host_" + p], ["coop_wait_file", "client_" + p],
				["wait", 2.0], ["motel_see", p + "_mate"], ["shot", "host_" + p],
				["coop_signal", "host_saw_" + p], ["coop_wait_file", "client_saw_" + p],
				["eval", TT + "._room.close()"], ["wait", 1.0],
			])
		else:
			shops.append_array([
				["coop_wait_file", "host_" + p], ["eval", TT + "._open_room('" + p + "')"], ["wait", 2.0], ["coop_signal", "client_" + p],
				["coop_wait_file", "host_saw_" + p], ["wait", 0.5], ["motel_see", p + "_mate"], ["shot", "client_" + p],
				["coop_signal", "client_saw_" + p], ["eval", TT + "._room.close()"], ["wait", 1.0],
			])
	if _role == "host":
		_steps = [["wait_menu"], ["coop_port"], ["coop_look", 0, 0], ["call", "_on_menu_coop_host", []], ["wait_gameplay"], ["wait", 2.0],
			["eval", "debug_jump_to(1, 10.0)"]]
		_steps.append_array(into_town)
		_steps.append_array([
			["coop_signal", "host_up"], ["coop_wait_file", "client_in_town"],
			["wait", 1.0], ["coop_face_partner"], ["wait", 0.6], ["motel_see", "street"], ["shot", "host_street"],
			["eval", TT + "._open_timetable('town')"], ["wait", 1.0], ["coop_signal", "host_reading"],
			["coop_wait_file", "client_saw_stop"], ["eval", TT + "._timetable.close_view()"], ["wait", 0.5],
		])
		_steps.append_array(shops)
		_steps.append_array([
			["eval", TT + "._open_room('chapel')"], ["wait", 2.0], ["coop_signal", "host_chapel"], ["coop_wait_file", "client_chapel"],
			["eval", TT + "._room._clicked('candles')"], ["wait", 3.0], ["eval", TT + "._room._clicked('candles')"], ["wait", 1.5],
			["motel_see", "candles_lit"], ["coop_signal", "host_lit"], ["coop_wait_file", "client_saw_candles"],
			["eval", TT + "._room.close()"], ["wait", 1.0],
			["eval", "debug_jump_to(1, 19.6)"], ["wait", 2.0],
			# At night: the stand as lit for both.
			["eval", TT + "._open_room('chapel')"], ["wait", 2.0], ["coop_signal", "host_night_chapel"],
			["coop_wait_file", "client_night_chapel"], ["wait", 1.0], ["motel_see", "night_chapel"], ["shot", "host_night_chapel"],
			["coop_signal", "host_saw_night"], ["coop_wait_file", "client_saw_night"],
			["eval", TT + "._room.close()"], ["wait", 1.0],
		])
		_steps.append_array([
			["eval", TT + "._open_room('motel')"], ["wait", 2.0], ["coop_signal", "host_lobby"], ["coop_wait_file", "client_lobby"],
			["wait", 1.5], ["motel_see", "lobby_mate"], ["shot", "host_lobby"],
			["eval", TT + "._room._clicked('key4')"], ["wait", 3.5], ["eval", TT + "._room._clicked('key4')"], ["wait", 1.5],
			["motel_see", "booked"], ["coop_signal", "host_booked"], ["coop_wait_file", "client_saw_booked"],
			["eval", TT + "._room._clicked('hall')"], ["wait", 6.0], ["motel_see", "hall_host"], ["coop_signal", "host_hall"],
			["coop_wait_file", "client_hall"], ["wait", 1.0],
			["eval", TT + "._room._clicked('door4')"], ["wait", 16.0], ["motel_see", "in_four"], ["coop_signal", "host_in4"],
			["coop_wait_file", "client_in4"], ["wait", 2.5],
			["motel_see", "mate_in_room"], ["shot", "host_mate"],
			["eval", TT + "._room._clicked('tv')"], ["wait", 5.0], ["motel_see", "set_on"], ["coop_signal", "host_tv"],
			["coop_wait_file", "client_tv"],
			["eval", TT + "._room._clicked('curtain0')"], ["wait", 5.0], ["shade", "drawn"], ["coop_signal", "host_drawn"],
			["coop_wait_file", "client_opened"], ["wait", 1.0], ["shade", "open"],
			# Something wakes them in the night (motel_night.gd: here the first step, a knock).
			["eval", TT + ".set('debug_force_wake', 'knock')"],
			["eval", TT + "._room._clicked('bed')"], ["wait", 2.5], ["motel_see", "lying_alone"], ["shot", "host_lying"],
			["coop_signal", "host_bed"],
			["coop_wait_file", "client_bed"], ["wait", 7.0], ["motel_see", "woken"], ["shot", "host_woken"],
			["coop_signal", "host_woken"], ["coop_wait_file", "client_woken"],
			["eval", TT + ".set('debug_quiet', true)"], ["eval", TT + "._room._clicked('bed')"], ["wait", 1.0], ["coop_signal", "host_bed2"],
			["coop_wait", "morning"], ["wait", 1.5], ["motel_see", "morning"], ["shot", "host_morning"],
			["coop_signal", "host_done"], ["wait", 2.0], ["eval", "get_tree().quit()"],
		])
	else:
		_steps = [["wait_menu"], ["coop_port"], ["coop_look", CLIENT_LOOK[0], CLIENT_LOOK[1]],
			["coop_wait_file", "host_up"], ["coop_join", "127.0.0.1"], ["wait_gameplay"], ["wait", 3.0]]
		_steps.append_array(into_town)
		_steps.append_array([
			["coop_signal", "client_in_town"], ["coop_wait_file", "host_reading"],
			["coop_face_partner"], ["wait", 1.0], ["motel_see", "reading"], ["shot", "client_reading"],
			["coop_signal", "client_saw_stop"],
		])
		_steps.append_array(shops)
		_steps.append_array([
			["coop_wait_file", "host_chapel"],
			["eval", TT + "._open_room('chapel')"], ["wait", 2.0], ["coop_signal", "client_chapel"],
			["coop_wait_file", "host_lit"], ["wait", 2.5],
			["eval", TT + "._room.set('_base_rot', Vector3(-0.17, -1.66, 0))"], ["wait", 0.8],
			["motel_see", "candles"], ["shot", "client_candles"], ["coop_signal", "client_saw_candles"],
			["eval", TT + "._room.close()"], ["wait", 1.0],
			["coop_wait_file", "host_night_chapel"], ["eval", TT + "._open_room('chapel')"], ["wait", 2.0],
			["coop_signal", "client_night_chapel"], ["coop_wait_file", "host_saw_night"],
			["motel_see", "night_chapel"], ["shot", "client_night_chapel"], ["coop_signal", "client_saw_night"],
			["eval", TT + "._room.close()"], ["wait", 1.0],
			["coop_wait_file", "host_lobby"], ["eval", TT + "._open_room('motel')"], ["wait", 2.0], ["coop_signal", "client_lobby"],
			["wait", 1.5], ["motel_see", "lobby_mate"], ["shot", "client_lobby"],
			["coop_wait_file", "host_booked"], ["wait", 1.0], ["motel_see", "board"], ["shot", "client_board"], ["coop_signal", "client_saw_booked"],
			["coop_wait_file", "host_hall"], ["wait", 0.5], ["motel_see", "host_gone"],
			["eval", TT + "._room._clicked('hall')"], ["wait", 7.0], ["motel_see", "hall_mate"], ["shot", "client_hall"], ["coop_signal", "client_hall"],
			["coop_wait_file", "host_in4"], ["wait", 1.0],
			["eval", TT + "._room._clicked('door4')"], ["wait", 16.0], ["motel_see", "in_four"], ["coop_signal", "client_in4"],
			["coop_wait_file", "host_tv"], ["wait", 1.5], ["motel_see", "set_on"], ["shot", "client_tv"], ["coop_signal", "client_tv"],
			["coop_wait_file", "host_drawn"], ["wait", 1.0], ["shade", "drawn"], ["shot", "client_drawn"],
			["eval", TT + "._room._clicked('curtain0')"], ["wait", 5.0], ["shade", "open"], ["coop_signal", "client_opened"],
			["coop_wait_file", "host_bed"], ["wait", 3.0],
			["look_at_bed"], ["wait", 4.5],
			["motel_see", "mate_asleep"], ["shot", "client_mate_asleep"],
			["eval", TT + "._room._clicked('bed')"], ["wait", 2.0], ["coop_signal", "client_bed"],
			["coop_wait_file", "host_woken"], ["wait", 1.0], ["motel_see", "woken"], ["shot", "client_woken"], ["coop_signal", "client_woken"],
			["coop_wait_file", "host_bed2"], ["eval", TT + "._room._clicked('bed')"], ["wait", 1.0],
			["coop_wait", "morning"], ["wait", 1.5], ["motel_see", "morning"], ["shot", "client_morning"],
			["coop_wait_file", "host_done"], ["wait", 1.0], ["eval", "get_tree().quit()"],
		])


func _run_step(step: Array) -> void:
	match str(step[0]):
		# A port of its own: another check running beside it would be its host.
		"coop_port":
			Coop.port = MOTEL_PORT
		"coop_join":
			_main.call("_on_menu_coop_join", "%s:%d" % [str(step[1]), MOTEL_PORT])
		"shot":
			if DisplayServer.get_name() != "headless":
				super._run_step(step)
		"shade":
			var room = _main._interior_manager.town_trip().get("_room")
			if room != null and room.place == "motel_room":
				var v = room._view
				print("MOTEL_SHADE %s %.3f %.3f" % [step[1], v.windows[0].curtain_open(), v.lights.day0.light_energy])
		"look_at_bed":
			var room = _main._interior_manager.town_trip().get("_room")
			if room != null and room.walker != null:
				room.walker.go("bedfoot", Callable(), Vector3(-0.46, -2.57, 0))
		"motel_see":
			var trip = _main._interior_manager.town_trip()
			var room = trip.get("_room")
			var place := ""
			var figs := 0
			var sleepers := 0
			var flames := 0
			if str(step[1]) in ["street", "reading"]:
				for id in Coop.others():
					var f := Coop.figure_of(id)
					if not is_instance_valid(f) or not f.is_visible_in_tree() or f.global_position.distance_to(_main._player.global_position) > 8.0:
						continue
					if str(step[1]) == "reading" and not Coop.state_of(id).get("at_stop", false):
						continue
					figs += 1
			elif room != null and room.is_open():
				place = str(room.place)
				figs = _town_mate_count()
				for f in room._mates.values():
					if not is_instance_valid(f) or not f.is_visible_in_tree():
						continue
					var cam: Camera3D = room._cam
					var body: Vector3 = f.global_position + Vector3.UP
					var local := cam.to_local(body)
					var in_view := cam.is_position_in_frustum(body)
					if DisplayServer.get_name() == "headless":
						# The dummy driver has a square viewport. Both windows here run at 16:9.
						var hh := -local.z * tan(deg_to_rad(cam.fov) * 0.5)
						in_view = absf(local.x) < hh * 16.0 / 9.0 and absf(local.y) < hh
					print("MOTEL camera %s offset %s in_view %s" % [step[1], local, in_view])
					if place in ["jednota", "pub", "kiosk"]:
						if local.length() > 5.0 or not in_view:
							figs = 0
					elif str(step[1]) in ["hall_mate", "lobby_mate", "mate_in_room"] and cam.global_position.distance_to(f.global_position + Vector3.UP * 1.6) < 0.65:
						figs = 0
				var v = room.get("_view")
				if v != null:
					if v.get("_sleepers") != null:
						for sl in (v.get("_sleepers") as Dictionary).values():
							if not is_instance_valid(sl) or not sl.is_visible_in_tree() or sl.texture == null:
								continue
							var pillow: Vector3 = sl.global_position + sl.global_basis.y * 0.36
							if room._cam.is_position_in_frustum(pillow):
								sleepers += 1
					if v.get("flames") != null:
						flames = (v.get("flames") as Array).size()
			var key: bool = trip._has_motel_key()
			var ev := ""
			var board := 0
			var tv := false
			if room != null and room.is_open() and room.get("_view") != null and room.get("_view").get("event") != null:
				ev = str(room.get("_view").get("event"))
				tv = bool(room.get("_view").get("tv_on"))
				var keys: Dictionary = (room.get("_view").get("parts") as Dictionary).get("keys", {})
				for k in keys.values():
					if k != null and is_instance_valid(k) and (k as Node3D).visible:
						board += 1
			print("MOTEL_TAG [\"MOTEL %s %s\", %.2f, \"%s\", %d, %d, %d, %s, \"%s\", %d, %s]" % [_role, str(step[1]), float(_main.get("_time_of_day_hours")), place, figs, sleepers, flames, str(key).to_lower(), ev, board, str(tv).to_lower()])
		_:
			super._run_step(step)
