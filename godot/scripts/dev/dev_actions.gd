extends RefCounted

## What developer mode's panel does to the camp (docs/devmode.md), run where the camp is
## simulated: alone, or on the host for every warden (dev_mode.act sends a client's here as the
## co-op request "dev"). Each action is a name and its arguments, so the same call goes over the
## line. What only touches your own view (the gate, freelook, the magnifier) is dev_mode's.
##   switch     [rule, on]          a camp rule (main.CAMP_RULES: bookings, threats, weather,
##                                  events, wear, dev_money, dev_unhurt)
##   hours      [h]                 the clock on h hours, an hour at a time (each hour's rolls)
##   to_hour    [h]                 the clock on to the next h o'clock
##   night_or_day []                to 21:00 by day, to 07:00 by night
##   speed      [k]                 the clock k times as fast (1 the game's own)
##   weather    [index]             that weather now; with the weather switch off it stays
##   call       [kind, size, nights] a party at the barrier at once (guest_manager.dev_call_party)
##   send_away  [guest id]          a guest's party out through the gate now
##   event      [kind]              a day event now (day_events.debug_start)
##   tour       []                  the week's tour letter in CampMail now
##   sponsor    []                  the next sponsor's letter in CampMail now
##   applicants [n]                 n more people asking for work, every day (actions.dev_asking)
##   enemy      [id]                a night enemy: the clock on to the night first by day

const INSTANCE = preload("res://scripts/instance/instance.gd")
const BALANCE := preload("res://core/balance/balance_config.gd")
const SPONSOR := preload("res://core/systems/sponsor_rules.gd")
## The rules a switch may flip.
const SWITCHES := ["bookings", "threats", "weather", "events", "wear", "dev_money", "dev_unhurt", "dev_unlock"]
const KINDS := ["quiet_guy", "drunk", "cheap_chick", "tramp", "family", "picker"]
const EVENTS := ["litter", "raccoons", "delivery", "lost_kid", "noise", "tree"]
const ENEMIES := ["silent_man", "tourist", "girl", "whistler", "child", "basket", "stalker"]


static func run(main: Node, action: String, args: Array) -> void:
	match action:
		"switch":
			if args.size() >= 2 and SWITCHES.has(str(args[0])):
				switch(main, str(args[0]), bool(args[1]))
		"hours":
			step_hours(main, float(args[0]) if args.size() > 0 else 1.0)
		"to_hour":
			to_hour(main, float(args[0]) if args.size() > 0 else 7.0)
		"night_or_day":
			# (The old debug menu's N.) To 21:00 by day, to 07:00 by night.
			var h := fposmod(float(main.get("_time_of_day_hours")), 24.0)
			to_hour(main, 21.0 if h >= 7.0 and h < 21.0 else 7.0)
		"speed":
			speed(main, float(args[0]) if args.size() > 0 else 1.0)
		"weather":
			weather(main, int(args[0]) if args.size() > 0 else 0)
		"call":
			if args.size() >= 3 and KINDS.has(str(args[0])):
				call_party(main, str(args[0]), clampi(int(args[1]), 1, 15), clampi(int(args[2]), 1, 7))
		"send_away":
			var gm2 := INSTANCE.guests(main)
			if args.size() >= 1 and gm2 != null and gm2.has_method("dev_send_away"):
				gm2.dev_send_away(int(args[0]))
		"event":
			var de = main.get("_day_events")
			if args.size() >= 1 and EVENTS.has(str(args[0])) and de != null:
				de.debug_start(str(args[0]))
		"applicants":
			INSTANCE.core(main).actions.dev_asking(int(args[0]) if args.size() > 0 else 3)
		"sponsor":
			var em3 := INSTANCE.mail(main)
			var sid := SPONSOR.next_sponsor(INSTANCE.core(main).actions.sponsor_books(), int(INSTANCE.core(main).get_day()))
			if em3 != null and sid != "" and em3.offer_sponsor(int(INSTANCE.core(main).get_day()), int(floor(float(main.get("_time_of_day_hours")))), sid):
				em3.call("_deliver_due_mails", 1 << 30)
		"tour":
			var em := INSTANCE.mail(main)
			if em != null and em.has_method("offer_tour"):
				var h := int(floor(float(main.get("_time_of_day_hours"))))
				if em.offer_tour(int(INSTANCE.core(main).get_day()), h):
					em.call("_deliver_due_mails", 1 << 30)
		"enemy":
			if args.size() >= 1 and ENEMIES.has(str(args[0])):
				if not bool(INSTANCE.core(main).is_night()):
					to_hour(main, float(BALANCE.NIGHT_START_HOUR))
				main.call("debug_spawn_enemy", str(args[0]))


## A party of `kind` at the barrier now: their booking letter written as the hour's roll writes
## one (names, the price a head), for `size` of them and `nights`. Their guest id, -1 without
## the beds.
static func call_party(main: Node, kind: String, size: int, nights: int) -> int:
	var em := INSTANCE.mail(main)
	var gm := INSTANCE.guests(main)
	if em == null or gm == null or not gm.has_method("dev_call_party"):
		return -1
	var mail: Dictionary = em.call("_build_customer_mail", kind, int(INSTANCE.core(main).get_day()), int(floor(float(main.get("_time_of_day_hours")))))
	var per := float(mail.get("daily_total", 80)) / float(maxi(1, int(mail.get("guests", 1))))
	mail["guests"] = size
	mail["party_size"] = size
	mail["nights"] = nights
	mail["stay_nights"] = nights
	mail["daily_total"] = int(round(per * float(size)))
	mail["guest_names"] = em.call("_build_guest_name_list", str(mail.get("guest_name", "Guest")), size, kind)
	mail["arrival_minutes"] = 0
	return int(gm.dev_call_party(mail))


## A camp rule flipped, and what hangs on it at once.
static func switch(main: Node, rule: String, on: bool) -> void:
	var rules: Dictionary = main.get("_camp_rules")
	rules[rule] = on
	if rule == "wear" and INSTANCE.core(main).failure_system != null:
		INSTANCE.core(main).failure_system.enabled = on


## The clock on as if the hours had gone by, an hour at a time: each hour's tick rolls the
## mail and the guests (playtest 14. 11.: a jump of fourteen hours in one skipped the hours'
## rolls, and a camp tried that way had no booking for days).
static func step_hours(main: Node, hours: float) -> void:
	var ts = main.get("time_system")
	if ts == null or not ts.has_method("step_time_hours"):
		return
	var left := hours
	while left > 0.0001:
		var step := minf(1.0, left)
		ts.step_time_hours(step)
		left -= step
		main.call("_sync_runtime_state_from_systems", left <= 0.0001)


static func to_hour(main: Node, hour: float) -> void:
	var now := fposmod(float(main.get("_time_of_day_hours")), 24.0)
	var ahead := fposmod(hour - now, 24.0)
	if ahead > 0.001:
		step_hours(main, ahead)


## The game's clock `k` times its own pace (the speed it had when first asked kept as 1).
static func speed(main: Node, k: float) -> void:
	var ts = main.get("time_system")
	if ts == null:
		return
	if not ts.has_meta("dev_pace"):
		ts.set_meta("dev_pace", float(ts.get("game_hours_per_real_second")))
	ts.set("game_hours_per_real_second", float(ts.get_meta("dev_pace")) * clampf(k, 0.25, 32.0))


## That weather now; the camp's weather switch off keeps it (main holds "fixed_weather").
static func weather(main: Node, index: int) -> void:
	var rules: Dictionary = main.get("_camp_rules")
	rules["fixed_weather"] = index
	var ws = main.get("weather_system")
	if ws != null and ws.has_method("set_weather"):
		ws.set_weather(index)
		main.call("_sync_runtime_state_from_systems")
