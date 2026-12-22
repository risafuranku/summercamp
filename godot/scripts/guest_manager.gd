extends Node
## GuestManager -- bookings, arrivals, rooms and stays.
##
## Accepting a booking reserves beds and puts the party on the road: it reaches the
## barrier at the gate an hour or so later ("expected"), then waits there ("waiting")
## until every room it was given is prepared (core/systems/room_rules.gd). Only then is
## it let in ("active" / "sleep" at night): the stay countdown and the income start at
## check-in. A party left standing at the barrier too long gives up and goes, with a
## review. When the last guests leave a room it needs preparing again.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const BALANCE_CONFIG = preload("res://core/balance/balance_config.gd")
const GUEST_LIFE_SCRIPT = preload("res://scripts/guest_life.gd")
const GUEST_NEEDS = preload("res://core/systems/guest_needs_system.gd")
const ROOM_RULES = preload("res://core/systems/room_rules.gd")
const MESS_RULES = preload("res://core/systems/mess_rules.gd")
const MAINT_RULES = preload("res://core/systems/maintenance_rules.gd")
const GUEST_NAMES = preload("res://scripts/guest_names.gd")

const STATUS_ACTIVE := "active"
const STATUS_SLEEP := "sleep"
## Booked, on the way (beds reserved, not on site yet).
const STATUS_EXPECTED := "expected"
## At the barrier, waiting for a room to be ready.
const STATUS_WAITING := "waiting"

## Game minutes from accepting a booking to the party reaching the barrier.
const ARRIVAL_DELAY_MIN := 60
const ARRIVAL_DELAY_MAX := 110
## A party that comes on the 380 (a tour: email_manager.offer_tour, `by_bus`): from the camp's
## stop up to the barrier on foot.
const BUS_WALK_MIN := 4
const BUS_TIMES := preload("res://scripts/town/bus_timetable.gd")
## Parties only turn up at the gate between these hours (minute of day). A booking
## accepted in the evening arrives the next morning.
const ARRIVAL_WINDOW_FROM := 8 * 60
const ARRIVAL_WINDOW_TO := 19 * 60 + 30
## How long a party waits at the barrier before it grumbles, and before it leaves.
## (Raised 21. 10.: the guests had too little patience.)
const GATE_COMPLAIN_MINUTES := 75
const GATE_GIVE_UP_MINUTES := 240

const MINUTES_PER_DAY := 1440.0
const MAX_GUEST_REVIEW_HISTORY := 48
const MAX_GUEST_TRANSACTION_HISTORY := 96

const ARCHETYPE_QUIET_GUY := "quiet_guy"
const ARCHETYPE_DRUNK := "drunk"
const ARCHETYPE_CHEAP_CHICK := "cheap_chick"
const ARCHETYPE_TRAMP := "tramp"
const ARCHETYPE_FAMILY := "family"
const ARCHETYPE_PICKER := "picker"
const ARCHETYPE_ALIASES := {
	"tramps": ARCHETYPE_TRAMP,
	"family": ARCHETYPE_FAMILY,
	"picker": ARCHETYPE_PICKER,
	"mushroom_picker": ARCHETYPE_PICKER,
	"quietguy": ARCHETYPE_QUIET_GUY,
	"quiet_guy": ARCHETYPE_QUIET_GUY,
	"quiet guy": ARCHETYPE_QUIET_GUY,
	"drunk": ARCHETYPE_DRUNK,
	"cheapchick": ARCHETYPE_CHEAP_CHICK,
	"cheap_chick": ARCHETYPE_CHEAP_CHICK,
	"cheap chick": ARCHETYPE_CHEAP_CHICK,
}
const SAVE_CODEC = preload("res://scripts/save_codec.gd")
const GUEST_SPRITE_PATHS := {
	ARCHETYPE_QUIET_GUY: "res://assets/textury/npc/host1.png",
	ARCHETYPE_DRUNK: "res://assets/textury/npc/host2.png",
	ARCHETYPE_CHEAP_CHICK: "res://assets/textury/npc/host3.png",
	ARCHETYPE_TRAMP: "res://assets/textury/npc/host_tramp.png",
	ARCHETYPE_FAMILY: "res://assets/textury/npc/host_family.png",
	ARCHETYPE_PICKER: "res://assets/textury/npc/host_pensioner.png",
}

## One guest of a kind is safe; from the second the woods start listening (playtest
## 2026-10-09: "two full cabins and nothing happens"). Tiny at 2, small from 3, medium
## from 7, large from 11, guaranteed at 15, then the curve repeats.
const LIMINAL_FORECAST_SAFE_COUNT := 1
const LIMINAL_FORECAST_STEP_GUESTS := 4
const LIMINAL_FORECAST_FIRST_STAGE_OFFSET := 2
const LIMINAL_FORECAST_GUARANTEED_OFFSET := 14
const LIMINAL_FORECAST_LOOP_GUESTS := LIMINAL_FORECAST_STEP_GUESTS * 4

const LIMINAL_CHANCE_TIER_NONE := "none"
const LIMINAL_CHANCE_TIER_TINY := "tiny"
const LIMINAL_CHANCE_TIER_SMALL := "small"
const LIMINAL_CHANCE_TIER_MEDIUM := "medium"
const LIMINAL_CHANCE_TIER_LARGE := "large"

const LIMINAL_ARCHETYPE_ORDER := [
	ARCHETYPE_QUIET_GUY,
	ARCHETYPE_DRUNK,
	ARCHETYPE_CHEAP_CHICK,
	ARCHETYPE_TRAMP,
	ARCHETYPE_FAMILY,
	ARCHETYPE_PICKER,
]

const LIMINAL_ARCHETYPE_LABELS := {
	ARCHETYPE_QUIET_GUY: "Quiet Guy",
	ARCHETYPE_DRUNK: "Drunk",
	ARCHETYPE_CHEAP_CHICK: "Cheap Chick",
	ARCHETYPE_TRAMP: "Tramps",
	ARCHETYPE_FAMILY: "Family",
	ARCHETYPE_PICKER: "Mushroom Pickers",
}

const LIMINAL_CHANCE_RANGES := {
	LIMINAL_CHANCE_TIER_TINY: Vector2(0.12, 0.18),
	LIMINAL_CHANCE_TIER_SMALL: Vector2(0.20, 0.32),
	LIMINAL_CHANCE_TIER_MEDIUM: Vector2(0.36, 0.56),
	LIMINAL_CHANCE_TIER_LARGE: Vector2(0.62, 0.86),
}

const LIMINAL_HUD_EXPECTED_THRESHOLDS := [0.10, 0.30, 0.58, 0.95]

const DEFAULT_DAILY_INCOME_BY_ARCHETYPE := {
	ARCHETYPE_QUIET_GUY: 70,
	ARCHETYPE_DRUNK: 120,
	ARCHETYPE_CHEAP_CHICK: 190,
	ARCHETYPE_TRAMP: 55,
	ARCHETYPE_FAMILY: 150,
	ARCHETYPE_PICKER: 90,
}

const DEFAULT_TROUBLE_TIME_BY_ARCHETYPE := {
	ARCHETYPE_QUIET_GUY: "22:40",
	ARCHETYPE_DRUNK: "00:30",
	ARCHETYPE_CHEAP_CHICK: "02:20",
	ARCHETYPE_TRAMP: "23:30",
	ARCHETYPE_FAMILY: "01:30",
	ARCHETYPE_PICKER: "04:10",
}

const REVIEW_POSITIVE := [
	"Great stay. Quiet enough and staff was helpful.",
	"Everything worked and the camp felt organized.",
	"Would book again, smooth check-in and solid facilities.",
]

const REVIEW_NEUTRAL := [
	"Stay was fine overall. Nothing major to report.",
	"Average experience, some noise but manageable.",
	"Could be cleaner, but service was acceptable.",
]

const REVIEW_NEGATIVE := [
	"Rough stay. Noise and issues during the night.",
	"Service needs improvement before we return.",
	"Not ideal this time. Camp felt chaotic.",
]

var _rng := RandomNumberGenerator.new()
var _last_tick_signature: String = ""
var _last_guest_overview: Dictionary = {}
var _last_known_day: int = 1
var _last_known_hour: int = 9
var _last_known_minute: int = 0
var _last_income_abs_minute: int = -1
var _life = GUEST_LIFE_SCRIPT.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_guest_state_defaults()
	_last_known_day = max(1, INSTANCE.core(self).get_day())
	_last_income_abs_minute = -1

	if INSTANCE.bus(self).has_signal("customer_booking_confirmed"):
		var confirm_cb := Callable(self, "_on_customer_booking_confirmed")
		if not INSTANCE.bus(self).customer_booking_confirmed.is_connected(confirm_cb):
			INSTANCE.bus(self).customer_booking_confirmed.connect(confirm_cb)

	if INSTANCE.bus(self).has_signal("time_tick"):
		var tick_cb := Callable(self, "_on_time_tick")
		if not INSTANCE.bus(self).time_tick.is_connected(tick_cb):
			INSTANCE.bus(self).time_tick.connect(tick_cb)

	_ensure_guest_lodging_assignments()
	_sync_accommodation_states_from_guests(false)
	_emit_guest_overview_state(true)


func export_runtime_state() -> Dictionary:
	return {
		"last_tick_signature": str(_last_tick_signature),
		"last_known_day": max(1, int(_last_known_day)),
		"last_known_hour": clampi(int(_last_known_hour), 0, 23),
		"last_known_minute": clampi(int(_last_known_minute), 0, 59),
		"last_income_abs_minute": int(_last_income_abs_minute),
	}


func import_runtime_state(data: Dictionary) -> void:
	_ensure_guest_state_defaults()
	if data.is_empty():
		reset_runtime_state()
		return

	_last_known_day = max(1, int(data.get("last_known_day", INSTANCE.core(self).get_day())))
	_last_known_hour = clampi(int(data.get("last_known_hour", 9)), 0, 23)
	_last_known_minute = clampi(int(data.get("last_known_minute", 0)), 0, 59)
	var fallback_abs := _absolute_minutes(_last_known_day, _last_known_hour, _last_known_minute)
	_last_income_abs_minute = int(data.get("last_income_abs_minute", fallback_abs))
	if _last_income_abs_minute < 0:
		_last_income_abs_minute = fallback_abs
	_last_tick_signature = str(data.get("last_tick_signature", _runtime_signature()))
	if _last_tick_signature.is_empty():
		_last_tick_signature = _runtime_signature()

	_ensure_guest_lodging_assignments()
	_sync_accommodation_states_from_guests(false)
	_emit_guest_overview_state(true)


func reset_runtime_state() -> void:
	_life = GUEST_LIFE_SCRIPT.new()
	_ensure_guest_state_defaults()
	_last_tick_signature = ""
	_last_guest_overview.clear()
	_last_known_day = max(1, INSTANCE.core(self).get_day())
	_last_known_hour = 9
	_last_known_minute = 0
	_last_income_abs_minute = -1
	_ensure_guest_lodging_assignments()
	_sync_accommodation_states_from_guests(false)
	_emit_guest_overview_state(true)


func _runtime_signature() -> String:
	return "%d:%02d:%02d" % [_last_known_day, _last_known_hour, _last_known_minute]


func _on_time_tick(hour: int, minute: int) -> void:
	_last_known_day = max(1, INSTANCE.core(self).get_day())
	_last_known_hour = clampi(hour, 0, 23)
	_last_known_minute = clampi(minute, 0, 59)
	# Co-op: the guests live on the host's machine; this one only shows them (its
	# state.guests comes with the host's camp pulse, main.coop_apply_pulse).
	if not INSTANCE.coop(self).sim_here():
		return

	var signature = _runtime_signature()
	if signature == _last_tick_signature:
		return
	var first_tick = _last_tick_signature.is_empty()
	_last_tick_signature = signature

	_ensure_guest_state_defaults()
	var now_abs = _absolute_minutes(_last_known_day, _last_known_hour, _last_known_minute)
	if first_tick or _last_income_abs_minute < 0:
		_last_income_abs_minute = now_abs
	var elapsed_minutes = now_abs - _last_income_abs_minute
	if elapsed_minutes < 0:
		elapsed_minutes = 0
	var changed := false
	changed = _update_arrivals(now_abs) or changed
	changed = _update_stay_states(_last_known_day, _last_known_hour, _last_known_minute) or changed
	if elapsed_minutes > 0:
		changed = _process_income_minutes(elapsed_minutes) or changed
	changed = _ensure_guest_lodging_assignments() or changed
	changed = _advance_guest_life(now_abs) or changed
	changed = _sync_accommodation_states_from_guests() or changed
	_last_income_abs_minute = now_abs
	_emit_guest_overview_state(changed)


# ── guest life (needs / mood / activities) ────────────────────────────────────

func _advance_guest_life(now_abs: int) -> bool:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return false
	_life.refresh_world(state, INSTANCE.core(self).registry)
	_life.set_dull(_dull_places())
	var weirdness := clampf(float(state.hrotfaktor), 0.0, 1.0)
	var changed: bool = _life.advance_all(state, now_abs, Callable(self, "_is_night_abs"), weirdness)
	for event in _life.take_events():
		match str(event.get("type", "")):
			"left":
				_process_storm_off(int(event.get("guest_id", -1)))
				changed = true
			"bushes":
				if INSTANCE.core(self).has_method("apply_changes"):
					INSTANCE.core(self).apply_changes({"karma": float(state.karma) - 0.25})
			"visit":
				# The toilets and showers get dirty with use (cleaned inside).
				var used := str(event.get("facility", ""))
				if MAINT_RULES.soils(used) and INSTANCE.core(self).actions != null:
					INSTANCE.core(self).actions.soil_building(_life._parse_key(str(event.get("key", ""))), float(MAINT_RULES.SOILED_BY_USE[used]))
			"storm_off":
				if INSTANCE.bus(self).has_signal("guest_state_changed"):
					INSTANCE.bus(self).guest_state_changed.emit(int(event.get("guest_id", -1)), STATUS_ACTIVE, "storming_off")
	return changed


func _is_night_abs(abs_minute: int) -> bool:
	var minute_of_day := posmod(abs_minute, 1440)
	return _is_night_time(int(minute_of_day / 60), minute_of_day % 60)


## A guest party that stormed off reaches the gate: no settlement, one-star review.
func _process_storm_off(guest_id: int) -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return
	for i in range(state.guests.size() - 1, -1, -1):
		var g_any = state.guests[i]
		if not (g_any is Dictionary):
			continue
		var guest: Dictionary = g_any
		if int(guest.get("id", -1)) != guest_id:
			continue
		var review = _build_review_for_guest(guest, max(1, _last_known_day))
		review["stormed_off"] = true
		state.guest_reviews.append(review)
		_trim_array_history(state.guest_reviews, MAX_GUEST_REVIEW_HISTORY)
		if INSTANCE.bus(self).has_signal("guest_review_posted"):
			INSTANCE.bus(self).guest_review_posted.emit(review)
		if INSTANCE.core(self).has_method("apply_changes"):
			INSTANCE.core(self).apply_changes({"karma": float(state.karma) - 2.0})
		if INSTANCE.bus(self).has_signal("guest_state_changed"):
			INSTANCE.bus(self).guest_state_changed.emit(guest_id, str(guest.get("status", STATUS_ACTIVE)), "departed")
		state.guests.remove_at(i)
		_ensure_guest_lodging_assignments()
		_sync_accommodation_states_from_guests()
		return


## The places open but not what they should be now (guest_life.set_dull): the bonfires out
## in the evening with nothing split to light them (playtest 14. 11.).
func _dull_places() -> Dictionary:
	var out := {}
	if not is_inside_tree():
		return out
	for f in get_tree().get_nodes_in_group("campfire"):
		if f.has_method("cold_evening") and bool(f.call("cold_evening")):
			var key := str(f.call("site_key"))
			if key != "":
				out[key] = true
	return out


## Main tells us when the grid power is cut (unpaid bill) so powered facilities close.
func set_camp_power_available(available: bool) -> void:
	_life.set_power_available(available)


## The reception's radio out through the PA poles now, or not (scripts/audio/pa_horns.gd,
## when it changes): the guests near a pole, and the light sleepers after ten.
func set_camp_pa_on(on: bool) -> void:
	_life.set_pa_on(on)


## A place's news just went out of the PA's horns (pa_horns.gd): guests in reach go to it.
func pa_pull(key: String) -> void:
	var now := _absolute_minutes(maxi(1, _last_known_day), _last_known_hour, _last_known_minute)
	_life.pa_pull(key, now)


## Rain closes outdoor attractions (BuildingDef.requires "dry").
func set_camp_weather(weather_state: int) -> void:
	_life.set_weather(weather_state)


## Something frightening happened near `tile` (an enemy, a scream). Guests nearby lose
## safety for `minutes`. Called by the enemy brains through main.
func report_threat(tile: Vector2i, strength: float, minutes: int = 30) -> void:
	var now_abs = _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	_life.report_threat(tile, strength, now_abs + max(1, minutes))


## Per-party snapshot for visual agents, GuestRack and the HUD.
func get_guest_life_snapshot() -> Array:
	var state = INSTANCE.core(self).get_state()
	var out: Array = []
	if state == null:
		return out
	var now_abs = _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for g_any in state.guests:
		if not (g_any is Dictionary):
			continue
		var g: Dictionary = g_any
		var g_status := str(g.get("status", STATUS_ACTIVE))
		if g_status == STATUS_EXPECTED:
			continue
		var needs: Dictionary = g.get("needs", {}) if g.get("needs", {}) is Dictionary else {}
		var mood := float(g.get("mood", 60.0))
		var activity: Dictionary = (g.get("activity", {}) as Dictionary).duplicate() if g.get("activity", {}) is Dictionary else {}
		if g_status == STATUS_WAITING:
			var gate_key := "%d:%d" % [_life.gate_coord().x, _life.gate_coord().y]
			var since := int(g.get("gate_since_abs", now_abs))
			activity = {"kind": "wait_gate", "from": gate_key, "to": gate_key, "start": since, "arrive": since, "end": now_abs + 600, "queue_index": int(g.get("gate_queue_index", 0))}
		out.append({
			"id": int(g.get("id", -1)),
			"name": str(g.get("name", "Guest")),
			"archetype": _normalize_archetype(str(g.get("archetype", ARCHETYPE_QUIET_GUY))),
			"party_size": max(1, int(g.get("party_size", g.get("beds_used", 1)))),
			"status": str(g.get("status", STATUS_ACTIVE)),
			"mood": mood,
			"mood_label": GUEST_NEEDS.mood_label(mood),
			"needs": needs.duplicate(),
			"worst_need": GUEST_NEEDS.worst_need(needs) if not needs.is_empty() else {},
			"activity": activity,
			"tile": str(g.get("tile", "")),
			"thought": str(g.get("thought", "")),
			"thought_age": now_abs - int(g.get("thought_abs", now_abs - 9999)),
			"lodging": _life.lodging_coord(g),
			"sprite_path": _sprite_path_for_archetype(str(g.get("archetype", ""))),
			"storming_off": bool(g.get("storming_off", false)),
			"now_abs": now_abs,
		})
	return out


## Camp-wide mood numbers for the HUD and the status apps.
func get_camp_mood_summary() -> Dictionary:
	var state = INSTANCE.core(self).get_state()
	var total := 0.0
	var count := 0
	var unhappy := 0
	var worst_counts: Dictionary = {}
	if state != null:
		for g_any in state.guests:
			if not (g_any is Dictionary):
				continue
			var g: Dictionary = g_any
			if not _is_checked_in(str(g.get("status", STATUS_ACTIVE))):
				continue
			var mood := float(g.get("mood", 60.0))
			var party: int = max(1, int(g.get("party_size", g.get("beds_used", 1))))
			total += mood * party
			count += party
			if mood < GUEST_NEEDS.UNHAPPY_MOOD:
				unhappy += party
			var needs: Dictionary = g.get("needs", {}) if g.get("needs", {}) is Dictionary else {}
			if not needs.is_empty():
				var worst = GUEST_NEEDS.worst_need(needs)
				if float(worst.get("value", 100.0)) < GUEST_NEEDS.SEEK_THRESHOLD:
					var need := str(worst.get("need", ""))
					worst_counts[need] = int(worst_counts.get(need, 0)) + party
	var avg := total / float(count) if count > 0 else 0.0
	var top_need := ""
	var top_count := 0
	for need in worst_counts.keys():
		if int(worst_counts[need]) > top_count:
			top_count = int(worst_counts[need])
			top_need = str(need)
	return {
		"guests": count,
		"avg_mood": avg,
		"mood_label": GUEST_NEEDS.mood_label(avg) if count > 0 else "Empty",
		"unhappy": unhappy,
		"top_need": top_need,
		"top_need_label": str(GUEST_NEEDS.NEED_LABELS.get(top_need, "")),
		"top_need_count": top_count,
		"thoughts": _life.get_thought_log(),
	}


func get_facility_status() -> Array:
	return _life.get_facilities().duplicate(true)


func get_gate_coord() -> Vector2i:
	return _life.gate_coord()


func can_accept_booking(mail: Dictionary) -> bool:
	if mail.is_empty():
		return false
	var requested_beds = max(1, int(mail.get("guests", mail.get("party_size", 1))))
	var metrics = get_bed_metrics()
	var free_beds = max(0, int(metrics.get("free", 0)))
	return requested_beds <= free_beds


func _on_customer_booking_confirmed(mail: Dictionary) -> void:
	if mail.is_empty():
		return
	if not can_accept_booking(mail):
		return

	_ensure_guest_state_defaults()
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return

	var now_day = max(1, _last_known_day)
	var now_abs = _absolute_minutes(now_day, _last_known_hour, _last_known_minute)

	var stay_nights = max(1, int(mail.get("nights", mail.get("stay_nights", 1))))
	var beds_used = max(1, int(mail.get("guests", mail.get("party_size", 1))))
	var archetype = _normalize_archetype(str(mail.get("archetype", ARCHETYPE_QUIET_GUY)))
	var difficulty = clampi(int(mail.get("difficulty", _default_difficulty_for_archetype(archetype))), 1, 5)

	var daily_income = int(mail.get("daily_total", 0))
	if daily_income <= 0:
		daily_income = _estimate_daily_income(archetype, beds_used)

	var booking_name = str(mail.get("guest_name", _extract_sender_name(mail))).strip_edges()
	if booking_name.is_empty():
		booking_name = _extract_sender_name(mail)

	var night_trouble_time = str(mail.get("night_trouble_time", _default_trouble_time_for_archetype(archetype))).strip_edges()
	var night_trouble_minute = _parse_time_to_minutes(night_trouble_time, _parse_time_to_minutes(_default_trouble_time_for_archetype(archetype), 0))

	var guest_id = int(state.next_guest_id)
	state.next_guest_id += 1

	var arrival_abs := expected_arrival(mail)
	var guest := {
		"id": guest_id,
		"name": booking_name,
		"status": STATUS_EXPECTED,
		"archetype": archetype,
		"booking_difficulty": difficulty,
		"beds_used": beds_used,
		"party_size": beds_used,
		"stay_nights": stay_nights,
		"booked_abs": now_abs,
		"arrival_abs": arrival_abs,
		"daily_income": daily_income,
		"income_fraction": 0.0,
		"income_paid_total": 0,
		"expected_total_payout": daily_income * stay_nights,
		"night_trouble_minute_of_day": night_trouble_minute,
		"night_trouble_last_night_id": -999999,
		"mail_subject": str(mail.get("subject", "")),
		"mail_from": str(mail.get("from", "")),
		"lodging_slots": [],
	}

	state.guests.append(guest)
	_ensure_guest_lodging_assignments()
	_sync_accommodation_states_from_guests(false)
	var created_guest = _get_guest_by_id(guest_id)
	if created_guest.is_empty():
		created_guest = guest
	if INSTANCE.bus(self).has_signal("guest_created"):
		INSTANCE.bus(self).guest_created.emit(created_guest.duplicate(true))

	_emit_guest_overview_state(true)


## When a party stands at the barrier if its booking is accepted now (minutes from day 1):
## the hour in its letter, or, answered too late for that, an hour or two from now; never at
## night. The same for the booking form and for the booking itself.
func expected_arrival(mail: Dictionary) -> int:
	var now_abs := _absolute_minutes(maxi(1, _last_known_day), _last_known_hour, _last_known_minute)
	if bool(mail.get("by_bus", false)):
		return bus_run(now_abs) + BUS_WALK_MIN
	# Each party its own spread, the same one every time it is asked.
	var spread := posmod(int(mail.get("_runtime_id", 0)) * 37, 90)
	var at := now_abs + ARRIVAL_DELAY_MIN + spread % (ARRIVAL_DELAY_MAX - ARRIVAL_DELAY_MIN)
	if mail.has("arrival_minutes"):
		at = now_abs + int(mail["arrival_minutes"])
	elif int(mail.get("arrival_abs", 0)) >= now_abs + ARRIVAL_DELAY_MIN:
		at = int(mail["arrival_abs"])
	return daytime_arrival(at, spread)


# ── arrivals: the road, the barrier, check-in ─────────────────────────────────

## Expected parties reach the barrier; waiting ones are let in once their rooms are
## ready, or give up after GATE_GIVE_UP_MINUTES.
func _update_arrivals(now_abs: int) -> bool:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return false
	var changed := false
	for i in range(state.guests.size() - 1, -1, -1):
		var g_any = state.guests[i]
		if not (g_any is Dictionary):
			continue
		var guest: Dictionary = g_any
		var status := str(guest.get("status", STATUS_ACTIVE))
		if status == STATUS_EXPECTED and now_abs >= int(guest.get("arrival_abs", now_abs)):
			guest["status"] = STATUS_WAITING
			guest["gate_since_abs"] = now_abs
			status = STATUS_WAITING
			changed = true
			if INSTANCE.bus(self).has_signal("guest_at_gate"):
				INSTANCE.bus(self).guest_at_gate.emit(_arrival_row(guest, now_abs))
		if status != STATUS_WAITING:
			continue
		# They wait for the player to come and check them in (request_check_in).
		var waited := now_abs - int(guest.get("gate_since_abs", now_abs))
		if waited >= GATE_GIVE_UP_MINUTES:
			_give_up_at_gate(i, guest, now_abs)
			changed = true
			continue
		if waited >= GATE_COMPLAIN_MINUTES and not bool(guest.get("gate_complained", false)):
			guest["gate_complained"] = true
			guest["thought"] = "We have been standing at this desk for ages. Is anyone even here?"
			guest["thought_abs"] = now_abs
		state.guests[i] = guest
	# First at the desk, first in line (counted down the list the newest stood at the front).
	var line: Array = state.guests.filter(func(g): return g is Dictionary and str(g.get("status", "")) == STATUS_WAITING)
	line.sort_custom(func(a, b):
		var sa := int(a.get("gate_since_abs", now_abs))
		var sb := int(b.get("gate_since_abs", now_abs))
		return sa < sb if sa != sb else int(a.get("id", 0)) < int(b.get("id", 0)))
	for k in line.size():
		(line[k] as Dictionary)["gate_queue_index"] = k
	return changed


## Every lodging of this party made up (the hand at the desk asks).
func rooms_ready(guest: Dictionary) -> bool:
	return _rooms_ready_for(guest)


func _rooms_ready_for(guest: Dictionary) -> bool:
	var state = INSTANCE.core(self).get_state()
	var slots: Array = guest.get("lodging_slots", []) if guest.get("lodging_slots", []) is Array else []
	if slots.is_empty():
		return false
	for slot_any in slots:
		var key := str((slot_any as Dictionary).get("accommodation_key", "")) if slot_any is Dictionary else ""
		var acc: Dictionary = state.accommodation_states.get(key, {}) if state != null else {}
		if ROOM_RULES.normalize_status(str(acc.get("status", ""))) != ROOM_RULES.STATUS_READY:
			return false
	return true


## Something happened in the camp that guests noticed (scripts/day_events.gd): moves
## the mood of every guest in, or only of the given archetypes, and gives them `thought`.
func apply_camp_event(mood_delta: float, thought: String, archetypes: Array = []) -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for i in state.guests.size():
		var g_any = state.guests[i]
		if not (g_any is Dictionary) or str(g_any.get("status", "")) != STATUS_ACTIVE:
			continue
		var guest: Dictionary = g_any
		if not archetypes.is_empty() and not archetypes.has(str(guest.get("archetype", ""))):
			continue
		guest["mood"] = clampf(float(guest.get("mood", 60.0)) + mood_delta, 0.0, 100.0)
		if not thought.is_empty():
			guest["thought"] = thought
			guest["thought_abs"] = now_abs
		state.guests[i] = guest
	_emit_guest_overview_state(true)


## Something happened to one party (e.g. lost in the corn at night): their mood moves
## and they think `thought`. Checked-in guests only.
func apply_guest_event(guest_id: int, mood_delta: float, thought: String) -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for i in state.guests.size():
		var g_any = state.guests[i]
		if not (g_any is Dictionary) or int(g_any.get("id", -1)) != guest_id:
			continue
		var guest: Dictionary = g_any
		guest["mood"] = clampf(float(guest.get("mood", 60.0)) + mood_delta, 0.0, 100.0)
		if not thought.is_empty():
			guest["thought"] = thought
			guest["thought_abs"] = now_abs
		state.guests[i] = guest
	_emit_guest_overview_state(true)


## A meal or a drink at the camp's businesses the guest will write about (DESIGN.md
## §7b: the businesses' ratings reach Goggle through the reviews): the best and the worst
## of the stay are kept, with their scores (scripts/food/orders.gd note_meal).
func note_meal(guest_id: int, line: String, score: int) -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null or line == "":
		return
	for i in state.guests.size():
		var g_any = state.guests[i]
		if not (g_any is Dictionary) or int(g_any.get("id", -1)) != guest_id:
			continue
		var guest: Dictionary = g_any
		var best: Dictionary = guest.get("meal_best", {}) if guest.get("meal_best", {}) is Dictionary else {}
		var worst: Dictionary = guest.get("meal_worst", {}) if guest.get("meal_worst", {}) is Dictionary else {}
		if best.is_empty() or score > int(best.get("score", -1)):
			guest["meal_best"] = {"line": line, "score": score}
		if worst.is_empty() or score < int(worst.get("score", 101)):
			guest["meal_worst"] = {"line": line, "score": score}
		state.guests[i] = guest
		return


## The meal they write about: the worst when it was bad, the best when it was good.
func _review_meal(guest: Dictionary, rating: int) -> String:
	var best: Dictionary = guest.get("meal_best", {}) if guest.get("meal_best", {}) is Dictionary else {}
	var worst: Dictionary = guest.get("meal_worst", {}) if guest.get("meal_worst", {}) is Dictionary else {}
	if rating <= 3 and not worst.is_empty() and int(worst.get("score", 100)) < 60:
		return str(worst.get("line", ""))
	if rating >= 3 and not best.is_empty() and int(best.get("score", 0)) >= 85:
		return str(best.get("line", ""))
	return ""


## The player at the barrier, pressing E on a waiting party. Lets them in when every
## room they booked is made up. {ok, reason: "not_waiting" | "room_not_ready", rooms}
func request_check_in(guest_id: int) -> Dictionary:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return {"ok": false, "reason": "not_waiting"}
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for i in state.guests.size():
		var g_any = state.guests[i]
		if not (g_any is Dictionary) or int(g_any.get("id", -2)) != guest_id:
			continue
		var guest: Dictionary = g_any
		if str(guest.get("status", "")) != STATUS_WAITING:
			return {"ok": false, "reason": "not_waiting"}
		var row := _arrival_row(guest, now_abs)
		if not _rooms_ready_for(guest):
			guest["thought"] = "Not ready? We booked this weeks ago."
			guest["thought_abs"] = now_abs
			state.guests[i] = guest
			return {"ok": false, "reason": "room_not_ready", "rooms": row.get("rooms", [])}
		_check_in(guest, now_abs)
		state.guests[i] = guest
		_ensure_guest_lodging_assignments()
		_sync_accommodation_states_from_guests()
		_emit_guest_overview_state(true)
		return {"ok": true, "rooms": row.get("rooms", [])}
	return {"ok": false, "reason": "not_waiting"}


## The barrier goes up: the stay starts now, the walk in starts from the gate. Time at
## the barrier is remembered in the mood they arrive with.
func _check_in(guest: Dictionary, now_abs: int) -> void:
	var waited := now_abs - int(guest.get("gate_since_abs", now_abs))
	var parts := _from_absolute_minutes(now_abs)
	guest["status"] = STATUS_ACTIVE
	guest["checkin_day"] = int(parts.get("day", _last_known_day))
	guest["checkin_minute_of_day"] = int(parts.get("minute_of_day", 0))
	var checkout_abs: int = now_abs + maxi(1, int(guest.get("stay_nights", 1))) * 1440
	var out_parts := _from_absolute_minutes(checkout_abs)
	guest["checkout_abs_minute"] = checkout_abs
	guest["checkout_day"] = int(out_parts.get("day", 1))
	guest["checkout_minute_of_day"] = int(out_parts.get("minute_of_day", 0))
	guest["waited_at_gate"] = waited
	_life.refresh_world(INSTANCE.core(self).get_state(), INSTANCE.core(self).registry)
	_life.init_guest(guest, now_abs)
	guest["mood"] = clampf(float(guest.get("mood", 68.0)) - float(waited) / 5.0, 25.0, 100.0)
	# What they make of the lodging they were given (GuestNeedsSystem.LODGING_TASTE): a
	# word about it, and the first impression on the mood (the comfort does the rest).
	var arch := str(guest.get("archetype", ""))
	var lodging := _life.lodging_type(guest)
	if not lodging.is_empty():
		var taste := GuestNeedsSystem.lodging_taste(arch, lodging)
		guest["mood"] = clampf(float(guest["mood"]) + taste * 0.25, 5.0, 100.0)
		_life._say(guest, GuestNeedsSystem.lodging_thought(arch, lodging), now_abs)
	if INSTANCE.bus(self).has_signal("guest_checked_in"):
		INSTANCE.bus(self).guest_checked_in.emit(guest.duplicate(true))


func _give_up_at_gate(index: int, guest: Dictionary, now_abs: int) -> void:
	var state = INSTANCE.core(self).get_state()
	var review := {
		"guest_id": int(guest.get("id", -1)),
		"name": str(guest.get("name", "Guest")),
		"archetype": str(guest.get("archetype", "")),
		"day": max(1, _last_known_day),
		"rating": 1,
		"mood": 10.0,
		"text": "Booked, drove all the way, stood at reception for two hours. Nobody came to the desk. Never again.",
		"gave_up": true,
	}
	state.guest_reviews.append(review)
	_trim_array_history(state.guest_reviews, MAX_GUEST_REVIEW_HISTORY)
	if INSTANCE.bus(self).has_signal("guest_review_posted"):
		INSTANCE.bus(self).guest_review_posted.emit(review)
	if INSTANCE.core(self).has_method("apply_changes"):
		INSTANCE.core(self).apply_changes({"karma": float(state.karma) - 2.0})
	if INSTANCE.bus(self).has_signal("guest_gave_up"):
		INSTANCE.bus(self).guest_gave_up.emit(_arrival_row(guest, now_abs))
	if INSTANCE.bus(self).has_signal("guest_state_changed"):
		INSTANCE.bus(self).guest_state_changed.emit(int(guest.get("id", -1)), STATUS_WAITING, "departed")
	state.guests.remove_at(index)
	_ensure_guest_lodging_assignments()
	_sync_accommodation_states_from_guests()


# ── the reception desk (scripts/reception/checkin_desk.gd) ────────────────────

const CARD_SURNAMES := ["NOVAK", "SVOBODA", "DVORAK", "CERNY", "PROCHAZKA", "KUCERA", "VESELY", "HORAK", "NEMEC", "POKORNY", "MAREK", "POSPISIL", "HAJEK", "JELINEK", "KRAL", "RUZICKA", "BENES", "FIALA", "SEDLACEK", "DOLEZAL"]
const CARD_TOWNS := ["JIHLAVA", "TABOR", "PRAHA 4", "BRNO", "PISEK", "HLUBOCANY", "C. BUDEJOVICE", "TREBIC", "HAVLICKUV BROD", "PELHRIMOV", "KOLIN", "PLZEN"]
## Booking names are what people sign mail with; the card has the full name.
const CARD_FIRST := {"pepa": "JOSEF", "mirek": "MIROSLAV", "honza": "JAN", "franta": "FRANTISEK", "jirka": "JIRI", "tonda": "ANTONIN", "standa": "STANISLAV", "lada": "LADISLAV", "vasek": "VACLAV", "kristyna": "KRISTYNA", "jana": "JANA", "petra": "PETRA", "lucka": "LUCIE", "mila": "MILOSLAV", "karel": "KAREL", "zdenek": "ZDENEK", "ota": "OTAKAR", "vera": "VERA", "kuba": "JAKUB", "jarda": "JAROSLAV", "misa": "MICHAL", "bara": "BARBORA"}


## The parties at reception, first in the queue first, with what the desk needs: the
## booking (name, party, nights, rooms and whether each is made up), the identity card
## (the same every time for the same guest) and the sprite.
func get_desk_queue() -> Array:
	var state = INSTANCE.core(self).get_state()
	var out: Array = []
	if state == null:
		return out
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for g_any in state.guests:
		if not (g_any is Dictionary) or str((g_any as Dictionary).get("status", "")) != STATUS_WAITING:
			continue
		var g: Dictionary = g_any
		var row := _arrival_row(g, now_abs)
		row["queue_index"] = int(g.get("gate_queue_index", 0))
		row["stay_nights"] = maxi(1, int(g.get("stay_nights", 1)))
		row["sprite_path"] = _sprite_path_for_archetype(str(g.get("archetype", "")))
		row["card"] = desk_card_for(int(g.get("id", 0)), str(g.get("name", "Guest")))
		out.append(row)
	out.sort_custom(func(a, b): return int(a["queue_index"]) < int(b["queue_index"]))
	return out


## The identity card a booked guest hands over: full name, born, number, town, valid
## until. Seeded by the guest's id.
static func desk_card_for(guest_id: int, booking_name: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (guest_id + 13)
	var words := booking_name.strip_edges().split(" ", false)
	var first_key := GUEST_NAMES.plain(words[0]).to_lower() if not words.is_empty() else "guest"
	var first := str(CARD_FIRST.get(first_key, first_key.to_upper()))
	var surname: String = CARD_SURNAMES[rng.randi_range(0, CARD_SURNAMES.size() - 1)]
	if words.size() == 2 and GUEST_NAMES.is_surname(words[1]):
		# Signed with the whole name: the card says the same.
		surname = GUEST_NAMES.plain(words[1]).to_upper()
	elif first.ends_with("A") and not first in ["JOSEF"]:
		surname = (surname.trim_suffix("Y") + "A") if surname.ends_with("Y") else surname + "OVA"
	var born_year := rng.randi_range(1938, 1979)
	var issued := rng.randi_range(1993, 1997)
	return {
		"surname": surname,
		"first": first,
		"born": "%d.%d.%d" % [rng.randi_range(1, 28), rng.randi_range(1, 12), born_year],
		"number": "%s%s %06d" % [char(65 + rng.randi_range(0, 25)), char(65 + rng.randi_range(0, 25)), rng.randi_range(0, 999999)],
		"town": CARD_TOWNS[rng.randi_range(0, CARD_TOWNS.size() - 1)],
		"valid": "%d.%d.%d" % [rng.randi_range(1, 28), rng.randi_range(1, 12), issued + 10],
		"photo": "",
	}


## A frost night: whoever slept under canvas (tents, caravans) froze. Returns how many
## parties it hit. `low` is the night's low in degrees C.
func apply_cold_night(low: int) -> int:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return 0
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	var hit := 0
	for i in state.guests.size():
		var g_any = state.guests[i]
		if not (g_any is Dictionary) or not str((g_any as Dictionary).get("status", "")) in [STATUS_ACTIVE, STATUS_SLEEP]:
			continue
		var guest: Dictionary = g_any
		var cold := false
		var in_caravan := false
		for slot_any in (guest.get("lodging_slots", []) if guest.get("lodging_slots", []) is Array else []):
			var key := str((slot_any as Dictionary).get("accommodation_key", "")) if slot_any is Dictionary else ""
			var acc: Dictionary = state.accommodation_states.get(key, {})
			var bt := str(acc.get("building_type", ""))
			# The Lv3 caravan has its gas heater (GuestNeedsSystem.frost_proof).
			if not GUEST_NEEDS.frost_proof(bt):
				cold = true
				in_caravan = bt.begins_with("caravan")
		if not cold:
			continue
		guest["mood"] = clampf(float(guest.get("mood", 60.0)) - (8.0 + 2.0 * float(maxi(0, -low))), 0.0, 100.0)
		if in_caravan:
			guest["thought"] = "The caravan was an icebox. The water in the kettle froze." if low < -2 else "Cold in that caravan last night. The walls are paper."
		else:
			guest["thought"] = "We froze in that tent all night. There was ice on the zip." if low < -2 else "It was cold in the tent last night. Really cold."
		guest["thought_abs"] = now_abs
		state.guests[i] = guest
		hit += 1
	if hit > 0:
		_emit_guest_overview_state(true)
	return hit


## The key board behind the counter: every lodging, whether it is made up, and whether
## its key is out (someone checked in holds it).
func get_key_board() -> Array:
	var state = INSTANCE.core(self).get_state()
	var out: Array = []
	if state == null:
		return out
	_ensure_guest_lodging_assignments()
	var held := {}
	for g_any in state.guests:
		if not (g_any is Dictionary):
			continue
		var g: Dictionary = g_any
		if not str(g.get("status", "")) in [STATUS_ACTIVE, STATUS_SLEEP]:
			continue
		for slot_any in (g.get("lodging_slots", []) if g.get("lodging_slots", []) is Array else []):
			if slot_any is Dictionary:
				held[str((slot_any as Dictionary).get("accommodation_key", ""))] = true
	var accs := get_accommodation_states()
	var keys: Array = accs.keys()
	# Tents, then cabins, then caravans, each in number order: T1 T2 C1 C2 C3 V1.
	var order := {"tent": 0, "cabin": 1, "caravan": 2}
	keys.sort_custom(func(a, b):
		var ka := int(order.get(lodging_kind(str((accs[a] as Dictionary).get("building_type", ""))), 3))
		var kb := int(order.get(lodging_kind(str((accs[b] as Dictionary).get("building_type", ""))), 3))
		if ka != kb:
			return ka < kb
		return int((accs[a] as Dictionary).get("no", 0)) < int((accs[b] as Dictionary).get("no", 0)))
	for key_any in keys:
		var key := str(key_any)
		var acc: Dictionary = accs[key]
		var kind := lodging_kind(str(acc.get("building_type", "")))
		out.append({
			"key": key,
			"label": room_label(key),
			"short": room_short(key),
			"kind": kind,
			"ready": ROOM_RULES.normalize_status(str(acc.get("status", ""))) == ROOM_RULES.STATUS_READY,
			"held": held.has(key),
		})
	return out


## Turned away at the desk (stamped REFUSED): they go home and say so.
func refuse_at_desk(guest_id: int) -> bool:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return false
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for i in state.guests.size():
		var g_any = state.guests[i]
		if not (g_any is Dictionary) or int((g_any as Dictionary).get("id", -2)) != guest_id:
			continue
		var guest: Dictionary = g_any
		if str(guest.get("status", "")) != STATUS_WAITING:
			return false
		var review := {
			"guest_id": guest_id,
			"name": str(guest.get("name", "Guest")),
			"archetype": str(guest.get("archetype", "")),
			"day": max(1, _last_known_day),
			"rating": 1,
			"mood": 8.0,
			"text": "We had a booking. The man at the desk stamped our papers REFUSED and gave them back without a word.",
			"gave_up": true,
		}
		state.guest_reviews.append(review)
		_trim_array_history(state.guest_reviews, MAX_GUEST_REVIEW_HISTORY)
		if INSTANCE.bus(self).has_signal("guest_review_posted"):
			INSTANCE.bus(self).guest_review_posted.emit(review)
		if INSTANCE.core(self).has_method("apply_changes"):
			INSTANCE.core(self).apply_changes({"karma": float(state.karma) - 3.0})
		if INSTANCE.bus(self).has_signal("guest_gave_up"):
			INSTANCE.bus(self).guest_gave_up.emit(_arrival_row(guest, now_abs))
		if INSTANCE.bus(self).has_signal("guest_state_changed"):
			INSTANCE.bus(self).guest_state_changed.emit(guest_id, STATUS_WAITING, "departed")
		state.guests.remove_at(i)
		_ensure_guest_lodging_assignments()
		_sync_accommodation_states_from_guests()
		_emit_guest_overview_state(true)
		return true
	return false


## Parties on the way or at the barrier, those at the barrier first, for the HUD and
## the terminal.
func get_arrivals() -> Array:
	var state = INSTANCE.core(self).get_state()
	var out: Array = []
	if state == null:
		return out
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for g_any in state.guests:
		if g_any is Dictionary and str((g_any as Dictionary).get("status", "")) in [STATUS_EXPECTED, STATUS_WAITING]:
			out.append(_arrival_row(g_any, now_abs))
	out.sort_custom(func(a, b): return int(a["sort"]) < int(b["sort"]))
	return out


func _arrival_row(guest: Dictionary, now_abs: int) -> Dictionary:
	var state = INSTANCE.core(self).get_state()
	var status := str(guest.get("status", ""))
	var rooms: Array = []
	var slots: Array = guest.get("lodging_slots", []) if guest.get("lodging_slots", []) is Array else []
	var seen := {}
	for slot_any in slots:
		var key := str((slot_any as Dictionary).get("accommodation_key", "")) if slot_any is Dictionary else ""
		if key.is_empty() or seen.has(key):
			continue
		seen[key] = true
		var acc: Dictionary = state.accommodation_states.get(key, {}) if state != null else {}
		rooms.append({
			"key": key,
			"label": room_label(key),
			"ready": ROOM_RULES.normalize_status(str(acc.get("status", ""))) == ROOM_RULES.STATUS_READY,
		})
	var at_gate := status == STATUS_WAITING
	var since := int(guest.get("gate_since_abs", now_abs))
	var arrival := int(guest.get("arrival_abs", now_abs))
	return {
		"id": int(guest.get("id", -1)),
		"name": str(guest.get("name", "Guest")),
		"party_size": maxi(1, int(guest.get("party_size", 1))),
		"archetype": str(guest.get("archetype", "")),
		"at_gate": at_gate,
		"minutes": (now_abs - since) if at_gate else maxi(0, arrival - now_abs),
		"patience_left": maxi(0, GATE_GIVE_UP_MINUTES - (now_abs - since)) if at_gate else GATE_GIVE_UP_MINUTES,
		"rooms": rooms,
		"sort": (since - 100000) if at_gate else arrival,
	}


# ── rooms: preparation ─────────────────────────────────────────────────────────

## "Tent 4:7", "Cabin 12:3".
## "Cabin 2", "Tent 1", "Caravan 3": every lodging is numbered within its kind in the
## order it was built (the lowest free number; a new one takes a demolished one's).
func room_label(key: String) -> String:
	var state = INSTANCE.core(self).get_state()
	var acc: Dictionary = state.accommodation_states.get(key, {}) if state != null else {}
	var kind := lodging_kind(str(acc.get("building_type", "")))
	var no := int(acc.get("no", 0))
	if no <= 0:
		return "%s %s" % [kind.capitalize() if not kind.is_empty() else "Room", key]
	return "%s %d" % [kind.capitalize() if not kind.is_empty() else "Room", no]


## tent / cabin / caravan (names and numbers; the rooms' jobs use ROOM_RULES.kind_for).
static func lodging_kind(building_type: String) -> String:
	var t := building_type.to_lower()
	if t.begins_with("tent"):
		return "tent"
	if t.begins_with("cabin"):
		return "cabin"
	if t.begins_with("caravan"):
		return "caravan"
	return ""


## The short name on a key fob and the plan: T1, C2, V3.
func room_short(key: String) -> String:
	var state = INSTANCE.core(self).get_state()
	var acc: Dictionary = state.accommodation_states.get(key, {}) if state != null else {}
	var kind := lodging_kind(str(acc.get("building_type", "")))
	var letter := {"tent": "T", "cabin": "C", "caravan": "V"}.get(kind, "R") as String
	var no := int(acc.get("no", 0))
	return "%s%d" % [letter, no] if no > 0 else key


## The mushroom granny ate in this room in the night (scripts/enemies/basket_brain.gd):
## the mess is hers (mess_rules "carnage"). With guests still in it, it is theirs when
## they have gone.
func make_room_carnage(key: String) -> void:
	_sync_accommodation_states_from_guests()
	var state = INSTANCE.core(self).get_state()
	if state == null or not state.accommodation_states.has(key):
		return
	var acc: Dictionary = state.accommodation_states[key]
	var mess: Dictionary = (acc.get("mess", {}) as Dictionary).duplicate() if acc.get("mess", {}) is Dictionary else {}
	if int(acc.get("occupied", 0)) > 0:
		mess["carnage_pending"] = true
	else:
		acc["status"] = ROOM_RULES.STATUS_DIRTY
		acc["prep_done"] = []
		mess = {"seed": _rng.randi(), "level": 4, "archetypes": mess.get("archetypes", []) if mess.get("archetypes", []) is Array else [], "carnage": true}
	acc["mess"] = mess
	state.accommodation_states[key] = acc
	if INSTANCE.bus(self).has_signal("accommodation_state_changed"):
		INSTANCE.bus(self).accommodation_state_changed.emit(key, str(acc.get("status", "")), int(acc.get("occupied", 0)))


## They lived through the night she came into their lodging: in the morning they storm
## off, one star, in their own words (`review_text`, one whole line for the catalogue).
func shaken_leave(guest_id: int, review_text: String, thought: String) -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return
	for i in state.guests.size():
		var g_any = state.guests[i]
		if not (g_any is Dictionary) or int(g_any.get("id", -1)) != guest_id:
			continue
		var guest: Dictionary = g_any
		guest["mood"] = 0.0
		guest["review_text"] = review_text
		guest["unhappy_minutes"] = maxi(int(guest.get("unhappy_minutes", 0)), GUEST_NEEDS.STORM_OFF_MINUTES)
		if not thought.is_empty():
			guest["thought"] = thought
			guest["thought_abs"] = _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
		state.guests[i] = guest
		return


## The camp's old cabin at the start (scripts/camp/ruined_cabin.gd): shut since last summer, every
## mess at its worst; the bed has to be made up like any room.
func make_room_derelict(key: String) -> void:
	_sync_accommodation_states_from_guests()
	var state = INSTANCE.core(self).get_state()
	if state == null or not state.accommodation_states.has(key):
		return
	var acc: Dictionary = state.accommodation_states[key]
	acc["status"] = ROOM_RULES.STATUS_DIRTY
	acc["prep_done"] = []
	acc["mess"] = {"seed": absi(("old|%s" % key).hash()), "level": 4, "archetypes": ["drunk", "tramp"], "derelict": true}
	state.accommodation_states[key] = acc


func room_number(key: String) -> int:
	var state = INSTANCE.core(self).get_state()
	var acc: Dictionary = state.accommodation_states.get(key, {}) if state != null else {}
	return int(acc.get("no", 0))


## Gives every lodging without a number the lowest free one of its kind.
func _number_lodgings(accs: Dictionary) -> void:
	var used := {}
	var missing: Array = []
	for key in accs.keys():
		var acc: Dictionary = accs[key]
		var kind := lodging_kind(str(acc.get("building_type", "")))
		var no := int(acc.get("no", 0))
		if not used.has(kind):
			used[kind] = {}
		if no > 0 and not (used[kind] as Dictionary).has(no):
			(used[kind] as Dictionary)[no] = true
		else:
			acc["no"] = 0
			missing.append(key)
	# Stable for the same camp: the ones built first (lower in the grid) first.
	missing.sort_custom(func(a, b):
		var ca := SAVE_CODEC.coord_from_key(str(a))
		var cb := SAVE_CODEC.coord_from_key(str(b))
		return ca.y < cb.y or (ca.y == cb.y and ca.x < cb.x))
	for key in missing:
		var acc: Dictionary = accs[key]
		var kind := lodging_kind(str(acc.get("building_type", "")))
		var n := 1
		while (used[kind] as Dictionary).has(n):
			n += 1
		(used[kind] as Dictionary)[n] = true
		acc["no"] = n


## Refresh all occupancy counts, numbers and normalized statuses once for
## a list reading state.accommodation_states. Do not reassign any beds.
func refresh_room_states() -> void:
	_sync_accommodation_states_from_guests(false)


## Everything an interior needs to show a room's state.
func get_room_state(key: String) -> Dictionary:
	refresh_room_states()
	var state = INSTANCE.core(self).get_state()
	var acc: Dictionary = state.accommodation_states.get(key, {}) if state != null else {}
	return room_details(acc)


## A room in an already synchronized list (get_accommodation_states or
## get_guestrack_overview_data). Build the same detail as the interior
## without re-reading every building and guest for every row of the plan.
func room_details(acc: Dictionary) -> Dictionary:
	if acc.is_empty():
		return {}
	var key := str(acc["key"])
	var building_type := str(acc.get("building_type", ""))
	var done: Array = acc.get("prep_done", []) if acc.get("prep_done", []) is Array else []
	var mess: Dictionary = acc.get("mess", {}) if acc.get("mess", {}) is Dictionary else {}
	return {
		"key": key,
		"label": room_label(key),
		"building_type": building_type,
		"status": ROOM_RULES.normalize_status(str(acc.get("status", ""))),
		"done": done.duplicate(),
		"mess_seed": int(mess.get("seed", 0)),
		"mess_level": int(mess.get("level", 1)),
		"tasks": ROOM_RULES.tasks_for(building_type, mess),
		"remaining": ROOM_RULES.remaining(building_type, done, mess),
		"occupied": int(acc.get("occupied", 0)) > 0,
	}


## A preparation task finished inside the interior. Returns true if it changed anything.
func complete_room_task(key: String, task_id: String) -> bool:
	_sync_accommodation_states_from_guests(false)
	var state = INSTANCE.core(self).get_state()
	if state == null or not state.accommodation_states.has(key):
		return false
	var acc: Dictionary = state.accommodation_states[key]
	var building_type := str(acc.get("building_type", ""))
	var mess: Dictionary = acc.get("mess", {}) if acc.get("mess", {}) is Dictionary else {}
	if ROOM_RULES.task(building_type, task_id, mess).is_empty():
		return false
	var done: Array = (acc.get("prep_done", []) as Array).duplicate() if acc.get("prep_done", []) is Array else []
	if done.has(task_id):
		return false
	done.append(task_id)
	acc["prep_done"] = done
	state.accommodation_states[key] = acc
	if INSTANCE.bus(self).has_signal("room_task_done"):
		INSTANCE.bus(self).room_task_done.emit(key, task_id)
	if ROOM_RULES.all_done(building_type, done, mess) and ROOM_RULES.normalize_status(str(acc.get("status", ""))) != ROOM_RULES.STATUS_READY:
		acc["status"] = ROOM_RULES.STATUS_READY
		state.accommodation_states[key] = acc
		if INSTANCE.bus(self).has_signal("room_prepared"):
			INSTANCE.bus(self).room_prepared.emit(key)
		if INSTANCE.bus(self).has_signal("accommodation_state_changed"):
			INSTANCE.bus(self).accommodation_state_changed.emit(key, ROOM_RULES.STATUS_READY, (acc.get("guest_ids", []) as Array).size())
		# Someone may be waiting at the barrier for exactly this room.
		_update_arrivals(_absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute))
	_emit_guest_overview_state(true)
	return true


func _update_stay_states(day: int, hour: int, minute: int) -> bool:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return false

	var changed := false
	var now_abs = _absolute_minutes(day, hour, minute)
	var minute_of_day = hour * 60 + minute

	for i in range(state.guests.size() - 1, -1, -1):
		var guest_any = state.guests[i]
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		var status = str(guest.get("status", STATUS_ACTIVE)).to_lower().strip_edges()
		if status == STATUS_EXPECTED or status == STATUS_WAITING:
			continue
		if status != STATUS_ACTIVE and status != STATUS_SLEEP:
			guest["status"] = STATUS_ACTIVE
			status = STATUS_ACTIVE
			changed = true

		var target_status = STATUS_SLEEP if _is_night_time(hour, minute) else STATUS_ACTIVE
		if status != target_status:
			if _set_guest_status(guest, target_status, day, minute_of_day):
				changed = true

		if _maybe_trigger_night_trouble(guest, day, hour, minute):
			changed = true

		var checkout_abs = int(guest.get("checkout_abs_minute", now_abs + 1))
		if now_abs >= checkout_abs:
			_process_guest_departure(guest, day, hour, minute)
			state.guests.remove_at(i)
			changed = true
			continue

		state.guests[i] = guest

	return changed


func _process_income_minutes(elapsed_minutes: int) -> bool:
	if elapsed_minutes <= 0:
		return false
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return false

	var total_income := 0
	var any_change := false

	for i in range(state.guests.size()):
		var guest_any = state.guests[i]
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		var status = str(guest.get("status", STATUS_ACTIVE)).to_lower().strip_edges()
		if status != STATUS_ACTIVE and status != STATUS_SLEEP:
			continue

		var daily_income = max(1, int(guest.get("daily_income", 1)))
		var fraction = float(guest.get("income_fraction", 0.0))
		# By mood: an unhappy guest pays less (GuestNeedsSystem.pay_share).
		var share := GUEST_NEEDS.pay_share(float(guest.get("mood", 100.0)))
		var payout_float = fraction + (float(daily_income) * share * float(elapsed_minutes) / MINUTES_PER_DAY)
		var payout = int(floor(payout_float))
		guest["income_fraction"] = payout_float - float(payout)
		if payout > 0:
			guest["income_paid_total"] = int(guest.get("income_paid_total", 0)) + payout
			total_income += payout
			if INSTANCE.bus(self).has_signal("guest_payment_received"):
				INSTANCE.bus(self).guest_payment_received.emit(payout, int(guest.get("id", -1)))

		state.guests[i] = guest
		any_change = true

	if total_income > 0:
		if INSTANCE.core(self).actions != null and INSTANCE.core(self).actions.has_method("add_money"):
			INSTANCE.core(self).actions.add_money(total_income)
			INSTANCE.core(self).actions.note_camp("lodging", total_income)
		elif CoreRoot != null and INSTANCE.core(self).has_method("apply_changes") and INSTANCE.core(self).has_method("get_money"):
			INSTANCE.core(self).apply_changes({"money": INSTANCE.core(self).get_money() + total_income})

	return any_change


## Test nights (scripts/debug/test_camps.gd build_camp): a party booked and let in at once, rooms and the
## barrier skipped. Returns the guest id (-1 when there is no bed for them).
func debug_check_in_party(guest_name: String, archetype: String, count: int, nights: int) -> int:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return -1
	var before := int(state.next_guest_id)
	_on_customer_booking_confirmed({"guest_name": guest_name, "archetype": archetype, "guests": count, "nights": nights, "from": "%s <guest@mail>" % guest_name, "arrival_minutes": 0})
	if int(state.next_guest_id) == before:
		return -1
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for i in state.guests.size():
		var g = state.guests[i]
		if g is Dictionary and int((g as Dictionary).get("id", -1)) == before:
			_check_in(g, now_abs)
			state.guests[i] = g
	_ensure_guest_lodging_assignments()
	_sync_accommodation_states_from_guests()
	_emit_guest_overview_state(true)
	return before


## A sponsor's billboard spoils the view of a party staying near it (scripts/camp/sponsor_ledger.gd,
## docs/DESIGN.md "Round 5": „Ruší náladu kolem“): `amount` of mood off, the thought now and then.
func spoil_mood(guest_id: int, amount: float, thought := "") -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return
	for i in state.guests.size():
		var g = state.guests[i]
		if not (g is Dictionary) or int((g as Dictionary).get("id", -1)) != guest_id:
			continue
		g["mood"] = clampf(float(g.get("mood", 60.0)) - amount, 0.0, 100.0)
		if thought != "" and str(g.get("thought", "")) != thought and _rng.randf() < 0.15:
			g["thought"] = thought
			g["thought_abs"] = _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
		state.guests[i] = g
		return


## Developer mode (scripts/dev/dev_actions.gd "call"): the booking `mail` made and its party at
## the barrier at once, waiting for their check-in like any arrival. Its id, -1 without the beds.
func dev_call_party(mail: Dictionary) -> int:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return -1
	var before := int(state.next_guest_id)
	_on_customer_booking_confirmed(mail)
	if int(state.next_guest_id) == before:
		return -1
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for i in state.guests.size():
		var g = state.guests[i]
		if g is Dictionary and int((g as Dictionary).get("id", -1)) == before:
			g["arrival_abs"] = now_abs
			state.guests[i] = g
	return before


## Developer mode ("send_away"): a party out now. One in the camp checks out at once (and walks
## out by the gate as any leaving party); one at the barrier or on its way is gone, no review.
func dev_send_away(guest_id: int) -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return
	var now_abs := _absolute_minutes(max(1, _last_known_day), _last_known_hour, _last_known_minute)
	for i in state.guests.size():
		var g = state.guests[i]
		if not (g is Dictionary) or int((g as Dictionary).get("id", -1)) != guest_id:
			continue
		var status := str((g as Dictionary).get("status", ""))
		if status == STATUS_EXPECTED or status == STATUS_WAITING:
			if INSTANCE.bus(self).has_signal("guest_state_changed"):
				INSTANCE.bus(self).guest_state_changed.emit(guest_id, status, "departed")
			state.guests.remove_at(i)
			_ensure_guest_lodging_assignments()
			_sync_accommodation_states_from_guests()
		else:
			g["checkout_abs_minute"] = now_abs
			state.guests[i] = g
		_emit_guest_overview_state(true)
		return


## Test camps (scripts/debug/test_camps.gd start_businesses): every guest in the camp hungry and thirsty
## somewhere between `lo` and `hi` (SEEK_THRESHOLD is 62), so the businesses fill up.
func debug_want_food(lo: float, hi: float) -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 2110
	for i in state.guests.size():
		var g = state.guests[i]
		if not (g is Dictionary) or str((g as Dictionary).get("status", "")) != "active":
			continue
		var needs: Dictionary = ((g as Dictionary).get("needs", {}) as Dictionary).duplicate() if (g as Dictionary).get("needs", {}) is Dictionary else {}
		needs["hunger"] = rng.randf_range(lo, hi)
		needs["thirst"] = rng.randf_range(lo, hi)
		g["needs"] = needs
		state.guests[i] = g


## A guest the night took (night_roll.claim_turned_guests): gone by morning, without paying,
## without a word in the guest book. Announced as a departure first, so their things go to
## the lost and found like anyone's. True if they were here.
func vanish_guest(guest_id: int) -> bool:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return false
	for i in state.guests.size():
		var g = state.guests[i]
		if g is Dictionary and int((g as Dictionary).get("id", -1)) == guest_id:
			INSTANCE.core(self).actions.note_lost_guest(g, int(state.day))
			if INSTANCE.bus(self).has_signal("guest_state_changed"):
				INSTANCE.bus(self).guest_state_changed.emit(guest_id, str(g.get("status", STATUS_ACTIVE)), "departed")
			state.guests.remove_at(i)
			_ensure_guest_lodging_assignments()
			_sync_accommodation_states_from_guests()
			return true
	return false


func _process_guest_departure(guest: Dictionary, day: int, _hour: int, _minute: int) -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return

	var expected_total = max(0, int(guest.get("expected_total_payout", 0)))
	if expected_total <= 0:
		var fallback_daily = max(1, int(guest.get("daily_income", 1)))
		expected_total = fallback_daily * max(1, int(guest.get("stay_nights", 1)))
	var already_paid = max(0, int(guest.get("income_paid_total", 0)))
	var settlement = max(0, expected_total - already_paid)

	if settlement > 0:
		if INSTANCE.core(self).actions != null and INSTANCE.core(self).actions.has_method("add_money"):
			INSTANCE.core(self).actions.add_money(settlement)
		elif CoreRoot != null and INSTANCE.core(self).has_method("apply_changes") and INSTANCE.core(self).has_method("get_money"):
			INSTANCE.core(self).apply_changes({"money": INSTANCE.core(self).get_money() + settlement})
		if INSTANCE.bus(self).has_signal("guest_payment_received"):
			INSTANCE.bus(self).guest_payment_received.emit(settlement, int(guest.get("id", -1)))

	var tx = {
		"guest_id": int(guest.get("id", -1)),
		"name": str(guest.get("name", "Guest")),
		"day": day,
		"amount": settlement,
		"type": "guest_checkout_settlement",
	}
	state.guest_transactions.append(tx)
	_trim_array_history(state.guest_transactions, MAX_GUEST_TRANSACTION_HISTORY)

	var review = _build_review_for_guest(guest, day)
	state.guest_reviews.append(review)
	_trim_array_history(state.guest_reviews, MAX_GUEST_REVIEW_HISTORY)
	if INSTANCE.bus(self).has_signal("guest_review_posted"):
		INSTANCE.bus(self).guest_review_posted.emit(review)

	if INSTANCE.bus(self).has_signal("guest_state_changed"):
		INSTANCE.bus(self).guest_state_changed.emit(int(guest.get("id", -1)), str(guest.get("status", STATUS_ACTIVE)), "departed")


func _set_guest_status(guest: Dictionary, new_status: String, day: int, minute_of_day: int) -> bool:
	var old_status = str(guest.get("status", ""))
	if old_status == new_status:
		return false
	guest["status"] = new_status
	guest["last_state_day"] = day
	guest["last_state_minute_of_day"] = minute_of_day
	if INSTANCE.bus(self).has_signal("guest_state_changed"):
		INSTANCE.bus(self).guest_state_changed.emit(int(guest.get("id", -1)), old_status, new_status)
	return true


func _maybe_trigger_night_trouble(guest: Dictionary, day: int, hour: int, minute: int) -> bool:
	var night_id = _current_night_id(day, hour, minute)
	if night_id < 1:
		return false

	var trouble_minute = int(guest.get("night_trouble_minute_of_day", -1))
	if trouble_minute < 0:
		return false

	var last_night_id = int(guest.get("night_trouble_last_night_id", -999999))
	if last_night_id == night_id:
		return false

	var trigger_abs = _absolute_minutes_for_night_event(night_id, trouble_minute)
	var now_abs = _absolute_minutes(day, hour, minute)
	if now_abs < trigger_abs:
		return false

	guest["night_trouble_last_night_id"] = night_id
	_life.start_night_out(guest, now_abs)

	var state = INSTANCE.core(self).get_state()
	if state != null and CoreRoot != null and INSTANCE.core(self).has_method("apply_changes"):
		var difficulty = clampi(int(guest.get("booking_difficulty", 1)), 1, 5)
		var sat_penalty = 0.35 + float(difficulty) * 0.30
		var karma_penalty = 0.18 + float(difficulty) * 0.16
		var hrot_boost = 0.03 + float(difficulty) * 0.03
		INSTANCE.core(self).apply_changes({
			"satisfaction": clampf(float(state.satisfaction) - sat_penalty, 0.0, 100.0),
			"karma": float(state.karma) - karma_penalty,
			"hrotfaktor": clampf(float(state.hrotfaktor) + hrot_boost, 0.0, 1.0),
		})
	return true


func _current_night_id(day: int, hour: int, minute: int) -> int:
	var now_minute = hour * 60 + minute
	var night_start = int(float(BALANCE_CONFIG.NIGHT_START_HOUR) * 60.0)
	var day_start = int(float(BALANCE_CONFIG.DAY_START_HOUR) * 60.0)
	if now_minute >= night_start:
		return day
	if now_minute < day_start:
		return day - 1
	return -1


func _absolute_minutes_for_night_event(night_id: int, minute_of_day: int) -> int:
	var night_start = int(float(BALANCE_CONFIG.NIGHT_START_HOUR) * 60.0)
	if minute_of_day >= night_start:
		return _absolute_minutes_from_day_minute(night_id, minute_of_day)
	return _absolute_minutes_from_day_minute(night_id + 1, minute_of_day)


func _estimate_daily_income(archetype: String, beds_used: int) -> int:
	var canonical = _normalize_archetype(archetype)
	var base = int(DEFAULT_DAILY_INCOME_BY_ARCHETYPE.get(canonical, DEFAULT_DAILY_INCOME_BY_ARCHETYPE[ARCHETYPE_QUIET_GUY]))
	return max(30, base * max(1, beds_used))


func _default_difficulty_for_archetype(archetype: String) -> int:
	match _normalize_archetype(archetype):
		ARCHETYPE_DRUNK:
			return 3
		ARCHETYPE_CHEAP_CHICK:
			return 5
		ARCHETYPE_TRAMP:
			return 2
		ARCHETYPE_FAMILY:
			return 4
		ARCHETYPE_PICKER:
			return 3
		_:
			return 1


func _default_trouble_time_for_archetype(archetype: String) -> String:
	var canonical = _normalize_archetype(archetype)
	return str(DEFAULT_TROUBLE_TIME_BY_ARCHETYPE.get(canonical, DEFAULT_TROUBLE_TIME_BY_ARCHETYPE[ARCHETYPE_QUIET_GUY]))


func _ensure_guest_state_defaults() -> void:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return
	if state.guests == null:
		state.guests = []
	if state.accommodation_states == null:
		state.accommodation_states = {}
	if state.guest_reviews == null:
		state.guest_reviews = []
	if state.guest_transactions == null:
		state.guest_transactions = []
	if int(state.next_guest_id) <= 0:
		state.next_guest_id = 1


func get_bed_metrics() -> Dictionary:
	_ensure_guest_state_defaults()
	var state = INSTANCE.core(self).get_state()
	if state == null or state.grid == null:
		return {
			"capacity": 0,
			"occupied": 0,
			"free": 0,
			"occupied_ratio": 0.0,
		}

	var seen_entries: Dictionary = {}
	var capacity_total := 0
	for coord_any in state.grid.cells.keys():
		if not (coord_any is Vector2i):
			continue
		var coord: Vector2i = coord_any
		var data_any = state.grid.cells[coord_any]
		if not (data_any is Dictionary):
			continue
		var data: Dictionary = data_any
		var building_type = str(data.get("type", "")).strip_edges()
		if building_type.is_empty():
			continue
		var cap = _capacity_for_building_type(building_type)
		if cap <= 0:
			continue
		var root_any = data.get("root_coord", coord)
		var root_coord = root_any if root_any is Vector2i else coord
		# The old cabin at the start (scripts/camp/ruined_cabin.gd) is not let until it is
		# patched up: nobody books a camp that has been shut since last summer.
		if bool((state.failures.get(_coord_key(root_coord), {}) as Dictionary).get("derelict", false)):
			continue
		var instance_id = str(data.get("id", "")).strip_edges()
		var unique_key = "id:%s" % instance_id if not instance_id.is_empty() else "root:%s:%s" % [_coord_key(root_coord), building_type]
		if seen_entries.has(unique_key):
			continue
		seen_entries[unique_key] = true
		capacity_total += cap

	var occupied_beds := 0
	for guest_any in state.guests:
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		var status = str(guest.get("status", STATUS_ACTIVE)).to_lower().strip_edges()
		if not _is_guest_in_stay_status(status):
			continue
		occupied_beds += max(1, int(guest.get("beds_used", guest.get("party_size", 1))))

	occupied_beds = clampi(occupied_beds, 0, capacity_total)
	# The ones really here: checked in at the desk (the HUD's count, the user 4. 11.: "a guest
	# is a guest only after the check-in"). The rest of the beds are only held for them.
	var in_camp := 0
	for guest_any in state.guests:
		if guest_any is Dictionary and _is_checked_in(str((guest_any as Dictionary).get("status", STATUS_ACTIVE)).to_lower().strip_edges()):
			in_camp += max(1, int((guest_any as Dictionary).get("beds_used", (guest_any as Dictionary).get("party_size", 1))))
	var ratio = 0.0 if capacity_total <= 0 else clampf(float(occupied_beds) / float(capacity_total), 0.0, 1.0)
	# Free means the beds in lodgings nobody has: a cabin with one party in it is theirs.
	var held := {}
	for guest_any in state.guests:
		if guest_any is Dictionary and _is_guest_in_stay_status(str((guest_any as Dictionary).get("status", STATUS_ACTIVE)).to_lower().strip_edges()):
			for slot_any in ((guest_any as Dictionary).get("lodging_slots", []) if (guest_any as Dictionary).get("lodging_slots", []) is Array else []):
				if slot_any is Dictionary:
					held[str((slot_any as Dictionary).get("accommodation_key", ""))] = true
	var free_units := 0
	var accs := _collect_current_accommodations()
	for key in accs.keys():
		if not held.has(str(key)):
			free_units += max(1, int((accs[key] as Dictionary).get("capacity", 1)))
	return {
		"capacity": capacity_total,
		"occupied": occupied_beds,
		"in_camp": mini(in_camp, capacity_total),
		"free": max(0, mini(free_units, capacity_total - occupied_beds)),
		"occupied_ratio": ratio,
	}


## Beds for a housing type, read from the canonical BuildingDef (tent_2 = 2, caravan = 6...).
## The old hard-coded "tent = 1, cabin = 2" ignored upgrades entirely.
func _capacity_for_building_type(building_type: String) -> int:
	var t = building_type.to_lower().strip_edges()
	if t == "tent":
		t = "tent_1"
	if CoreRoot != null and INSTANCE.core(self).registry != null:
		var def = INSTANCE.core(self).registry.get_def(StringName(t))
		if def != null and str(def.category) == "housing":
			return maxi(0, int(def.capacity))
	if t.begins_with("tent"):
		return 1
	if t.begins_with("cabin"):
		return 2
	return 0


func _emit_guest_overview_state(force: bool = false) -> void:
	var overview = _build_guest_overview()
	if not force and overview == _last_guest_overview:
		return
	_last_guest_overview = overview
	if INSTANCE.bus(self).has_signal("state_changed"):
		INSTANCE.bus(self).state_changed.emit({"guests": overview})


func _build_guest_overview() -> Dictionary:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return {}

	var active_count := 0
	var sleeping_count := 0
	for guest_any in state.guests:
		if not (guest_any is Dictionary):
			continue
		var status = str((guest_any as Dictionary).get("status", STATUS_ACTIVE)).to_lower().strip_edges()
		if status == STATUS_SLEEP:
			sleeping_count += 1
		else:
			active_count += 1

	var beds = get_bed_metrics()
	return {
		"total": int(state.guests.size()),
		"active": active_count,
		"sleep": sleeping_count,
		"capacity": int(beds.get("capacity", 0)),
		"occupied": int(beds.get("occupied", 0)),
		"free": int(beds.get("free", 0)),
		"reviews": int(state.guest_reviews.size()),
	}


## `extra`: as if one more party of that kind had been booked (the booking form).
func get_liminal_forecast_data(extra := "", extra_party := 1) -> Dictionary:
	_ensure_guest_state_defaults()
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return {
			"ok": false,
			"error": "Liminal forecast unavailable.",
		}

	var archetype_counts = _collect_active_archetype_counts()
	if extra != "":
		var kind := _normalize_archetype(extra)
		archetype_counts[kind] = int(archetype_counts.get(kind, 0)) + _liminal_weight(extra_party)
	var entries: Array = []
	var expected_total := 0.0
	var guaranteed_total := 0
	var pressure_archetype_count := 0

	for archetype in LIMINAL_ARCHETYPE_ORDER:
		var count = int(archetype_counts.get(archetype, 0))
		var entry = _evaluate_liminal_archetype_pressure(archetype, count)
		entries.append(entry)
		expected_total += float(entry.get("expected_spawns", 0.0))
		guaranteed_total += int(entry.get("guaranteed_spawns", 0))
		if int(entry.get("over_safe", 0)) > 0:
			pressure_archetype_count += 1

	var hud_level = _resolve_liminal_hud_level(expected_total)
	return {
		"ok": true,
		"safe_count": LIMINAL_FORECAST_SAFE_COUNT,
		"step_size": LIMINAL_FORECAST_STEP_GUESTS,
		"loop_size": LIMINAL_FORECAST_LOOP_GUESTS,
		"totals": {
			"guests": int(state.guests.size()),
			"expected_spawns": expected_total,
			"guaranteed_spawns": guaranteed_total,
			"pressure_archetypes": pressure_archetype_count,
		},
		"archetypes": entries,
		"hud_level": hud_level,
	}


## What accepting a booking would do to liminal pressure for its archetype.
##
## This is the game's central trade (DESIGN.md): income now, spawn odds tonight.
## CampMail shows it at the moment of decision so the player is taking a known risk
## rather than being ambushed by one.
func get_liminal_booking_impact(archetype: String, party_size: int) -> Dictionary:
	_ensure_guest_state_defaults()
	var normalized := _normalize_archetype(archetype)
	var counts := _collect_active_archetype_counts()
	var current := int(counts.get(normalized, 0))
	var after := current + (_liminal_weight(party_size) if party_size > 0 else 0)
	return {
		"archetype": normalized,
		"label": str(LIMINAL_ARCHETYPE_LABELS.get(normalized, normalized)),
		"safe_count": LIMINAL_FORECAST_SAFE_COUNT,
		"current_count": current,
		"after_count": after,
		"current": _evaluate_liminal_archetype_pressure(normalized, current),
		"after": _evaluate_liminal_archetype_pressure(normalized, after),
	}


## What a party weighs in the night's count of its kind: a party is one, however many they
## are. The night's roll, the status bar's lamps and the booking form all count by this.
static func _liminal_weight(_party_size: int) -> int:
	return 1


func _collect_active_archetype_counts() -> Dictionary:
	var counts := {}
	for archetype in LIMINAL_ARCHETYPE_ORDER:
		counts[archetype] = 0

	var state = INSTANCE.core(self).get_state()
	if state == null:
		return counts

	for guest_any in state.guests:
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		var status = str(guest.get("status", STATUS_ACTIVE)).to_lower().strip_edges()
		# Those still on the road will be here tonight: they count.
		if not _is_guest_in_stay_status(status):
			continue
		var archetype = _normalize_archetype(str(guest.get("archetype", ARCHETYPE_QUIET_GUY)))
		var weight := _liminal_weight(int(guest.get("party_size", 1)))
		# Unhappy guests count double: a miserable camp is what the woods listen for.
		if float(guest.get("mood", 60.0)) < GUEST_NEEDS.UNHAPPY_MOOD:
			weight *= 2
		counts[archetype] = int(counts.get(archetype, 0)) + weight
	return counts


func _evaluate_liminal_archetype_pressure(archetype: String, count: int) -> Dictionary:
	var safe_count = LIMINAL_FORECAST_SAFE_COUNT
	var over_safe = max(0, count - safe_count)
	var guaranteed_spawns := 0
	var guaranteed_threshold = safe_count + LIMINAL_FORECAST_GUARANTEED_OFFSET
	if count >= guaranteed_threshold:
		guaranteed_spawns = 1 + int(floor(float(count - guaranteed_threshold) / float(LIMINAL_FORECAST_LOOP_GUESTS)))

	var next_small_at = safe_count + LIMINAL_FORECAST_FIRST_STAGE_OFFSET + (guaranteed_spawns * LIMINAL_FORECAST_LOOP_GUESTS)
	var next_medium_at = next_small_at + LIMINAL_FORECAST_STEP_GUESTS
	var next_large_at = next_small_at + (LIMINAL_FORECAST_STEP_GUESTS * 2)
	var next_guaranteed_at = next_small_at + (LIMINAL_FORECAST_STEP_GUESTS * 3)

	var chance_tier = LIMINAL_CHANCE_TIER_NONE
	var chance_probability := 0.0
	if count < next_small_at:
		if guaranteed_spawns == 0 and over_safe > 0:
			chance_tier = LIMINAL_CHANCE_TIER_TINY
			chance_probability = _sample_liminal_tier_probability(LIMINAL_CHANCE_TIER_TINY, count - (safe_count + 1), max(1, LIMINAL_FORECAST_FIRST_STAGE_OFFSET - 2))
	elif count < next_medium_at:
		chance_tier = LIMINAL_CHANCE_TIER_SMALL
		chance_probability = _sample_liminal_tier_probability(LIMINAL_CHANCE_TIER_SMALL, count - next_small_at, LIMINAL_FORECAST_STEP_GUESTS - 1)
	elif count < next_large_at:
		chance_tier = LIMINAL_CHANCE_TIER_MEDIUM
		chance_probability = _sample_liminal_tier_probability(LIMINAL_CHANCE_TIER_MEDIUM, count - next_medium_at, LIMINAL_FORECAST_STEP_GUESTS - 1)
	elif count < next_guaranteed_at:
		chance_tier = LIMINAL_CHANCE_TIER_LARGE
		chance_probability = _sample_liminal_tier_probability(LIMINAL_CHANCE_TIER_LARGE, count - next_large_at, LIMINAL_FORECAST_STEP_GUESTS - 1)

	var expected_spawns = float(guaranteed_spawns) + chance_probability
	return {
		"archetype": archetype,
		"label": str(LIMINAL_ARCHETYPE_LABELS.get(archetype, archetype)),
		"count": count,
		"safe_count": safe_count,
		"over_safe": over_safe,
		"guaranteed_spawns": guaranteed_spawns,
		"chance_tier": chance_tier,
		"chance_probability": chance_probability,
		"expected_spawns": expected_spawns,
		"next_thresholds": {
			"small_at": next_small_at,
			"medium_at": next_medium_at,
			"large_at": next_large_at,
			"guaranteed_at": next_guaranteed_at,
		},
	}


func _sample_liminal_tier_probability(tier: String, stage_offset: int, stage_span: int) -> float:
	var range_any = LIMINAL_CHANCE_RANGES.get(tier, Vector2.ZERO)
	var chance_range: Vector2 = range_any if range_any is Vector2 else Vector2.ZERO
	var t = clampf(float(stage_offset) / float(max(1, stage_span)), 0.0, 1.0)
	return clampf(lerpf(chance_range.x, chance_range.y, t), 0.0, 1.0)


func _resolve_liminal_hud_level(expected_spawns: float) -> int:
	var value = maxf(0.0, expected_spawns)
	if value < float(LIMINAL_HUD_EXPECTED_THRESHOLDS[0]):
		return 0
	if value < float(LIMINAL_HUD_EXPECTED_THRESHOLDS[1]):
		return 1
	if value < float(LIMINAL_HUD_EXPECTED_THRESHOLDS[2]):
		return 2
	if value < float(LIMINAL_HUD_EXPECTED_THRESHOLDS[3]):
		return 3
	return 4


func get_guestrack_overview_data() -> Dictionary:
	_ensure_guest_state_defaults()
	_ensure_guest_lodging_assignments()
	_sync_accommodation_states_from_guests(false)
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return {
			"ok": false,
			"error": "GuestRack unavailable.",
		}

	var day = max(1, _last_known_day)
	var hour = clampi(_last_known_hour, 0, 23)
	var minute = clampi(_last_known_minute, 0, 59)
	var now_abs = _absolute_minutes(day, hour, minute)
	var overview = _build_guest_overview()
	var guests: Array = []

	for guest_any in state.guests:
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		var checkout_abs = int(guest.get("checkout_abs_minute", now_abs))
		var remain = max(0, checkout_abs - now_abs)
		guests.append({
			"id": int(guest.get("id", -1)),
			"name": str(guest.get("name", "Guest")),
			"archetype": _normalize_archetype(str(guest.get("archetype", ARCHETYPE_QUIET_GUY))),
			"status": str(guest.get("status", STATUS_ACTIVE)),
			"beds_used": max(1, int(guest.get("beds_used", 1))),
			"daily_income": max(1, int(guest.get("daily_income", 1))),
			"checkout_abs_minute": checkout_abs,
			"remaining_minutes": remain,
			"remaining_label": _format_duration(remain),
		})

	guests.sort_custom(func(a, b):
		var da = a if a is Dictionary else {}
		var db = b if b is Dictionary else {}
		var checkout_a = int(da.get("checkout_abs_minute", 0))
		var checkout_b = int(db.get("checkout_abs_minute", 0))
		if checkout_a == checkout_b:
			return int(da.get("id", 0)) < int(db.get("id", 0))
		return checkout_a < checkout_b
	)

	return {
		"ok": true,
		"day": day,
		"hour": hour,
		"minute": minute,
		"overview": overview,
		"guests": guests,
		"liminal_forecast": get_liminal_forecast_data(),
	}


func get_guestrack_text() -> String:
	var data = get_guestrack_overview_data()
	if not bool(data.get("ok", false)):
		return str(data.get("error", "GuestRack unavailable."))

	var day = int(data.get("day", 1))
	var hour = clampi(int(data.get("hour", 0)), 0, 23)
	var minute = clampi(int(data.get("minute", 0)), 0, 59)
	var overview_any = data.get("overview", {})
	var overview: Dictionary = overview_any if overview_any is Dictionary else {}

	var lines: Array[String] = []
	lines.append("GuestRack v0.3 (instant check-in mode)")
	lines.append("Day %d  %02d:%02d" % [day, hour, minute])
	lines.append("Beds capacity:%d  occupied:%d  free:%d" % [
		int(overview.get("capacity", 0)),
		int(overview.get("occupied", 0)),
		int(overview.get("free", 0)),
	])
	lines.append("----------------------------------------")

	var guests_any = data.get("guests", [])
	var guests_sorted: Array = guests_any if guests_any is Array else []
	if guests_sorted.is_empty():
		lines.append("No active stays.")
		return "\n".join(lines)

	for guest_any in guests_sorted:
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		lines.append(
			"#%d %s | %s | beds:%d | income/day:$%d | left:%s" % [
				int(guest.get("id", -1)),
				str(guest.get("name", "Guest")),
				str(guest.get("archetype", ARCHETYPE_QUIET_GUY)),
				max(1, int(guest.get("beds_used", 1))),
				max(1, int(guest.get("daily_income", 1))),
				str(guest.get("remaining_label", "0m")),
			]
		)

	return "\n".join(lines)


func get_recent_reviews(limit: int = 6) -> Array:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return []
	var max_items = max(0, limit)
	var out: Array = []
	for i in range(state.guest_reviews.size() - 1, -1, -1):
		out.append(state.guest_reviews[i])
		if out.size() >= max_items:
			break
	return out


func get_accommodation_guest_visuals_by_coord(coord: Vector2i) -> Array:
	_ensure_guest_state_defaults()
	_ensure_guest_lodging_assignments()
	var accommodations = _collect_current_accommodations()
	var slot_lookup = _build_guest_slot_lookup(accommodations)
	var acc_key = _coord_key(coord)
	if not slot_lookup.has(acc_key):
		return []
	var entries_any = slot_lookup[acc_key]
	var entries: Array = entries_any if entries_any is Array else []
	var present: Array = []
	for e in entries:
		if e is Dictionary and bool((e as Dictionary).get("checked_in", true)):
			present.append((e as Dictionary).duplicate(true))
	return present


func get_accommodation_states() -> Dictionary:
	_ensure_guest_lodging_assignments()
	_sync_accommodation_states_from_guests(false)
	var state = INSTANCE.core(self).get_state()
	if state == null or not (state.accommodation_states is Dictionary):
		return {}
	return (state.accommodation_states as Dictionary).duplicate(true)


## Holds beds: checked in, or booked and on the way / at the barrier.
func _is_guest_in_stay_status(status: String) -> bool:
	return status == STATUS_ACTIVE or status == STATUS_SLEEP or status == STATUS_EXPECTED or status == STATUS_WAITING


## Physically in the camp (checked in).
func _is_checked_in(status: String) -> bool:
	return status == STATUS_ACTIVE or status == STATUS_SLEEP


func _normalize_archetype(raw: String) -> String:
	var normalized = raw.to_lower().strip_edges()
	if normalized.is_empty():
		return ARCHETYPE_QUIET_GUY
	normalized = normalized.replace("-", "_")
	if ARCHETYPE_ALIASES.has(normalized):
		return str(ARCHETYPE_ALIASES[normalized])
	if LIMINAL_ARCHETYPE_ORDER.has(normalized):
		return normalized
	return ARCHETYPE_QUIET_GUY


## The picture of a kind of guest, for the programs that show who comes.
func sprite_path(archetype: String) -> String:
	return _sprite_path_for_archetype(archetype)


func _sprite_path_for_archetype(archetype: String) -> String:
	var canonical = _normalize_archetype(archetype)
	return str(GUEST_SPRITE_PATHS.get(canonical, GUEST_SPRITE_PATHS[ARCHETYPE_QUIET_GUY]))


func _canonical_accommodation_building_type(building_type: String) -> String:
	var normalized = building_type.strip_edges().to_lower()
	if normalized == "tent":
		return "tent_1"
	if normalized == "cabin":
		return "cabin_1"
	return normalized


func _collect_current_accommodations() -> Dictionary:
	var out: Dictionary = {}
	var state = INSTANCE.core(self).get_state()
	if state == null or state.grid == null:
		return out

	var seen_roots: Dictionary = {}
	for coord_any in state.grid.cells.keys():
		if not (coord_any is Vector2i):
			continue
		var coord: Vector2i = coord_any
		var data_any = state.grid.cells[coord_any]
		if not (data_any is Dictionary):
			continue
		var data: Dictionary = data_any
		var building_type = _canonical_accommodation_building_type(str(data.get("type", "")))
		var cap = _capacity_for_building_type(building_type)
		if cap <= 0:
			continue
		var root_any = data.get("root_coord", coord)
		var root_coord = root_any if root_any is Vector2i else coord
		var key = _coord_key(root_coord)
		if seen_roots.has(key):
			continue
		seen_roots[key] = true
		out[key] = {
			"key": key,
			"coord": root_coord,
			"building_type": building_type,
			"capacity": cap,
		}
	return out


func _get_guest_by_id(guest_id: int) -> Dictionary:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return {}
	for guest_any in state.guests:
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		if int(guest.get("id", -1)) == guest_id:
			return guest
	return {}


func _ensure_guest_lodging_assignments() -> bool:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return false

	var accommodations = _collect_current_accommodations()
	var occupancy: Dictionary = {}
	var changed := false

	# Pass 1: keep currently valid, non-overlapping slots.
	for i in range(state.guests.size()):
		var guest_any = state.guests[i]
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		var status = str(guest.get("status", STATUS_ACTIVE)).to_lower().strip_edges()
		var current_slots_any = guest.get("lodging_slots", [])
		var current_slots: Array = current_slots_any if current_slots_any is Array else []
		var filtered_slots: Array = []

		if _is_guest_in_stay_status(status):
			var desired = max(1, int(guest.get("beds_used", guest.get("party_size", 1))))
			for slot_any in current_slots:
				if not (slot_any is Dictionary):
					continue
				var slot = _normalize_guest_slot(slot_any as Dictionary, accommodations)
				if slot.is_empty():
					continue
				var acc_key = str(slot.get("accommodation_key", ""))
				var slot_index = int(slot.get("slot_index", -1))
				if _is_slot_taken(occupancy, acc_key, slot_index):
					continue
				# A lodging is let whole to one party (you pay for the cabin, not a bed in it).
				var owner := _owner_of(occupancy, acc_key)
				if owner >= 0 and owner != int(guest.get("id", -1)):
					continue
				_mark_slot_taken(occupancy, acc_key, slot_index, int(guest.get("id", -1)))
				filtered_slots.append(slot)
				if filtered_slots.size() >= desired:
					break
		if current_slots != filtered_slots:
			guest["lodging_slots"] = filtered_slots
			state.guests[i] = guest
			changed = true
		else:
			state.guests[i] = guest

	# Pass 2: allocate missing slots while keeping current placements stable.
	for i in range(state.guests.size()):
		var guest_any = state.guests[i]
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		var status = str(guest.get("status", STATUS_ACTIVE)).to_lower().strip_edges()
		if not _is_guest_in_stay_status(status):
			continue

		var desired = max(1, int(guest.get("beds_used", guest.get("party_size", 1))))
		var slots_any = guest.get("lodging_slots", [])
		var slots: Array = slots_any if slots_any is Array else []
		var missing = max(0, desired - slots.size())
		if missing <= 0:
			continue

		var preferred_keys: Array = []
		for slot_any in slots:
			if slot_any is Dictionary:
				var key = str((slot_any as Dictionary).get("accommodation_key", "")).strip_edges()
				if not key.is_empty() and not preferred_keys.has(key):
					preferred_keys.append(key)

		var added_slots = _allocate_free_lodging_slots(missing, accommodations, occupancy, preferred_keys, int(guest.get("id", -1)))
		if added_slots.is_empty():
			continue
		slots.append_array(added_slots)
		guest["lodging_slots"] = slots
		state.guests[i] = guest
		changed = true

	return changed


func _allocate_free_lodging_slots(
	count: int,
	accommodations: Dictionary,
	occupancy: Dictionary,
	preferred_keys: Array = [],
	owner_id: int = -1
) -> Array:
	var wanted = max(0, count)
	if wanted <= 0 or accommodations.is_empty():
		return []

	var preferred_lookup: Dictionary = {}
	for key_any in preferred_keys:
		var key = str(key_any)
		if not key.is_empty():
			preferred_lookup[key] = true

	var candidates: Array = []
	for key_any in accommodations.keys():
		var key = str(key_any)
		var acc_any = accommodations[key]
		if not (acc_any is Dictionary):
			continue
		var acc: Dictionary = acc_any
		var cap = max(1, int(acc.get("capacity", 1)))
		var used = _used_slots_for_key(occupancy, key)
		var free = max(0, cap - used)
		if free <= 0:
			continue
		# Somebody else's lodging is not free, however many beds stand empty in it.
		var owner := _owner_of(occupancy, key)
		if owner >= 0 and owner != owner_id:
			continue
		candidates.append({
			"key": key,
			"coord": acc.get("coord", Vector2i.ZERO),
			"building_type": str(acc.get("building_type", "")),
			"capacity": cap,
			"used": used,
			"free": free,
			"preferred": 1 if preferred_lookup.has(key) else 0,
		})

	candidates.sort_custom(func(a, b):
		var da = a if a is Dictionary else {}
		var db = b if b is Dictionary else {}
		var preferred_a = int(da.get("preferred", 0))
		var preferred_b = int(db.get("preferred", 0))
		if preferred_a != preferred_b:
			return preferred_a > preferred_b
		# The lodging that fits the party best: the smallest that takes them all, else the
		# biggest (they will need more than one). Nobody gets a four-bed cabin alone
		# while a tent stands empty.
		var fit_a: bool = int(da.get("free", 0)) >= wanted
		var fit_b: bool = int(db.get("free", 0)) >= wanted
		if fit_a != fit_b:
			return fit_a
		var free_a = int(da.get("free", 0))
		var free_b = int(db.get("free", 0))
		if free_a != free_b:
			return free_a < free_b if fit_a else free_a > free_b
		var cap_a = int(da.get("capacity", 0))
		var cap_b = int(db.get("capacity", 0))
		if cap_a != cap_b:
			return cap_a > cap_b
		return str(da.get("key", "")) < str(db.get("key", ""))
	)

	var out: Array = []
	for candidate_any in candidates:
		if not (candidate_any is Dictionary):
			continue
		var candidate: Dictionary = candidate_any
		var key = str(candidate.get("key", ""))
		var cap = max(1, int(candidate.get("capacity", 1)))
		for slot_index in range(cap):
			if _is_slot_taken(occupancy, key, slot_index):
				continue
			_mark_slot_taken(occupancy, key, slot_index, owner_id)
			out.append({
				"accommodation_key": key,
				"coord": candidate.get("coord", Vector2i.ZERO),
				"building_type": str(candidate.get("building_type", "")),
				"slot_index": slot_index,
			})
			if out.size() >= wanted:
				return out
	return out


func _is_slot_taken(occupancy: Dictionary, acc_key: String, slot_index: int) -> bool:
	if not occupancy.has(acc_key):
		return false
	var slots_any = occupancy[acc_key]
	if not (slots_any is Dictionary):
		return false
	return (slots_any as Dictionary).has(slot_index)


func _mark_slot_taken(occupancy: Dictionary, acc_key: String, slot_index: int, owner_id: int = -1) -> void:
	if not occupancy.has(acc_key) or not (occupancy[acc_key] is Dictionary):
		occupancy[acc_key] = {}
	var slots: Dictionary = occupancy[acc_key]
	slots[slot_index] = true
	if owner_id >= 0 and not slots.has("owner"):
		slots["owner"] = owner_id
	occupancy[acc_key] = slots


## The party a lodging is let to (-1: nobody).
func _owner_of(occupancy: Dictionary, acc_key: String) -> int:
	var slots_any = occupancy.get(acc_key, {})
	return int((slots_any as Dictionary).get("owner", -1)) if slots_any is Dictionary else -1


func _used_slots_for_key(occupancy: Dictionary, acc_key: String) -> int:
	if not occupancy.has(acc_key):
		return 0
	var slots_any = occupancy[acc_key]
	if not (slots_any is Dictionary):
		return 0
	var n := 0
	for k in (slots_any as Dictionary).keys():
		if k is int:
			n += 1
	return n


func _normalize_guest_slot(slot: Dictionary, accommodations: Dictionary) -> Dictionary:
	var acc_key = str(slot.get("accommodation_key", "")).strip_edges()
	var coord_any = slot.get("coord", null)
	var coord = coord_any if coord_any is Vector2i else Vector2i.ZERO
	if acc_key.is_empty() and coord_any is Vector2i:
		acc_key = _coord_key(coord)
	if acc_key.is_empty():
		return {}
	if not accommodations.has(acc_key):
		return {}
	var acc_any = accommodations[acc_key]
	if not (acc_any is Dictionary):
		return {}
	var acc: Dictionary = acc_any
	var cap = max(1, int(acc.get("capacity", 1)))
	var slot_index = int(slot.get("slot_index", 0))
	if slot_index < 0 or slot_index >= cap:
		return {}
	return {
		"accommodation_key": acc_key,
		"coord": acc.get("coord", Vector2i.ZERO),
		"building_type": str(acc.get("building_type", "")),
		"slot_index": slot_index,
	}


func _build_guest_slot_lookup(accommodations: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return out

	var used_slots: Dictionary = {}
	for guest_any in state.guests:
		if not (guest_any is Dictionary):
			continue
		var guest: Dictionary = guest_any
		var status = str(guest.get("status", STATUS_ACTIVE)).to_lower().strip_edges()
		if not _is_guest_in_stay_status(status):
			continue
		var guest_id = int(guest.get("id", -1))
		var archetype = _normalize_archetype(str(guest.get("archetype", ARCHETYPE_QUIET_GUY)))
		var sprite_path = _sprite_path_for_archetype(archetype)
		var guest_name = str(guest.get("name", "Guest"))
		var slots_any = guest.get("lodging_slots", [])
		var slots: Array = slots_any if slots_any is Array else []
		for slot_any in slots:
			if not (slot_any is Dictionary):
				continue
			var normalized = _normalize_guest_slot(slot_any as Dictionary, accommodations)
			if normalized.is_empty():
				continue
			var acc_key = str(normalized.get("accommodation_key", ""))
			var slot_index = int(normalized.get("slot_index", -1))
			if _is_slot_taken(used_slots, acc_key, slot_index):
				continue
			_mark_slot_taken(used_slots, acc_key, slot_index)
			if not out.has(acc_key):
				out[acc_key] = []
			var list_any = out[acc_key]
			var list: Array = list_any if list_any is Array else []
			list.append({
				"guest_id": guest_id,
				"guest_name": guest_name,
				"archetype": archetype,
				"sprite_path": sprite_path,
				"slot_index": slot_index,
				"checked_in": _is_checked_in(status),
			})
			out[acc_key] = list

	for key_any in out.keys():
		var key = str(key_any)
		var entries_any = out[key]
		if not (entries_any is Array):
			continue
		var entries: Array = entries_any
		entries.sort_custom(func(a, b):
			var da = a if a is Dictionary else {}
			var db = b if b is Dictionary else {}
			var slot_a = int(da.get("slot_index", 0))
			var slot_b = int(db.get("slot_index", 0))
			if slot_a == slot_b:
				return int(da.get("guest_id", 0)) < int(db.get("guest_id", 0))
			return slot_a < slot_b
		)
		out[key] = entries

	return out


## Who is sleeping in a room, as the mess they will leave: the worst archetype's level,
## bigger parties, long stays and unhappy guests make it worse.
func _mess_hint_for(slots: Array, guests_by_id: Dictionary, prev_hint: Dictionary) -> Dictionary:
	var archetypes: Array = []
	var party := 0
	var nights := 0
	var unhappy := false
	for slot_any in slots:
		if not (slot_any is Dictionary) or not bool((slot_any as Dictionary).get("checked_in", false)):
			continue
		var g: Dictionary = guests_by_id.get(int((slot_any as Dictionary).get("guest_id", -1)), {})
		if g.is_empty():
			continue
		var arch := str(g.get("archetype", ""))
		if not archetypes.has(arch):
			archetypes.append(arch)
		party = maxi(party, int(g.get("party_size", 1)))
		nights = maxi(nights, int(g.get("stay_nights", 1)))
		unhappy = unhappy or float(g.get("mood", 60.0)) < 40.0
	if archetypes.is_empty():
		return prev_hint
	return {"level": MESS_RULES.level_for(archetypes, party, nights, unhappy), "archetypes": archetypes}


func _sync_accommodation_states_from_guests(emit_signals: bool = true) -> bool:
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return false
	if state.accommodation_states == null or not (state.accommodation_states is Dictionary):
		state.accommodation_states = {}

	var previous: Dictionary = state.accommodation_states
	var accommodations = _collect_current_accommodations()
	var slot_lookup = _build_guest_slot_lookup(accommodations)
	var next: Dictionary = {}
	var guests_by_id := {}
	for g_any in state.guests:
		if g_any is Dictionary:
			guests_by_id[int((g_any as Dictionary).get("id", -1))] = g_any

	for key_any in accommodations.keys():
		var key = str(key_any)
		var acc_any = accommodations[key]
		if not (acc_any is Dictionary):
			continue
		var acc: Dictionary = acc_any
		var prev_any = previous.get(key, {})
		var prev: Dictionary = prev_any if prev_any is Dictionary else {}
		var slots_any = slot_lookup.get(key, [])
		var slots: Array = slots_any if slots_any is Array else []
		var guest_ids: Array = []
		var occupied := 0
		for slot_any in slots:
			if slot_any is Dictionary:
				guest_ids.append(int((slot_any as Dictionary).get("guest_id", -1)))
				if bool((slot_any as Dictionary).get("checked_in", false)):
					occupied += 1
		# New rooms start unprepared; a room the last guests just left needs doing again.
		var status := ROOM_RULES.normalize_status(str(prev.get("status", ROOM_RULES.STATUS_UNPREPARED)))
		var done: Array = (prev.get("prep_done", []) as Array).duplicate() if prev.get("prep_done", []) is Array else []
		var btype := str(acc.get("building_type", ""))
		# The mess the next cleaning finds (core/systems/mess_rules.gd). A new room has
		# the builders' leftovers; while guests are in, remember who they are.
		var mess: Dictionary = (prev.get("mess", {}) as Dictionary).duplicate() if prev.get("mess", {}) is Dictionary else {}
		if mess.is_empty():
			mess = {"seed": absi(("%s|%s" % [key, btype]).hash()), "level": 0, "fresh": true}
		var hint: Dictionary = (prev.get("mess_hint", {}) as Dictionary).duplicate() if prev.get("mess_hint", {}) is Dictionary else {}
		if occupied > 0:
			hint = _mess_hint_for(slots, guests_by_id, hint)
		if int(prev.get("occupied", 0)) > 0 and occupied == 0:
			status = ROOM_RULES.STATUS_DIRTY
			done = []
			var gore := bool(mess.get("carnage_pending", false))
			mess = {"seed": _rng.randi(), "level": int(hint.get("level", 1)), "archetypes": hint.get("archetypes", [])}
			if gore:
				mess["carnage"] = true
				mess["level"] = 4
			hint = {}
		# An upgrade replaces the furniture: an empty room has to be made up again.
		elif not prev.is_empty() and str(prev.get("building_type", "")) != btype and occupied == 0:
			status = ROOM_RULES.STATUS_UNPREPARED
			done = []
			mess = {"seed": _rng.randi(), "level": 0, "fresh": true}
		next[key] = {
			"key": key,
			"coord": acc.get("coord", Vector2i.ZERO),
			"root_coord": acc.get("coord", Vector2i.ZERO),
			"building_type": str(acc.get("building_type", "")),
			"capacity": int(acc.get("capacity", 1)),
			"status": status,
			"prep_done": done,
			"mess": mess,
			"mess_hint": hint,
			"occupied": occupied,
			"guest_ids": guest_ids,
			"guest_slots": slots.duplicate(true),
			"no": int(prev.get("no", 0)),
		}
	_number_lodgings(next)

	var changed := false
	var changed_keys: Array = []
	for key_any in next.keys():
		var key = str(key_any)
		if not previous.has(key) or previous[key] != next[key]:
			changed = true
			changed_keys.append(key)
	for key_any in previous.keys():
		var key = str(key_any)
		if not next.has(key):
			changed = true
			changed_keys.append(key)

	state.accommodation_states = next

	if emit_signals and changed and INSTANCE.bus(self).has_signal("accommodation_state_changed"):
		for key_any in changed_keys:
			var key = str(key_any)
			if next.has(key):
				var acc_any = next[key]
				if acc_any is Dictionary:
					var acc: Dictionary = acc_any
					var guest_ids_any = acc.get("guest_ids", [])
					var guest_ids: Array = guest_ids_any if guest_ids_any is Array else []
					INSTANCE.bus(self).accommodation_state_changed.emit(key, str(acc.get("status", ROOM_RULES.STATUS_UNPREPARED)), guest_ids.size())
			else:
				INSTANCE.bus(self).accommodation_state_changed.emit(key, "removed", 0)

	return changed


func _build_review_for_guest(guest: Dictionary, day: int) -> Dictionary:
	var sat = 50.0
	var state = INSTANCE.core(self).get_state()
	if state != null:
		sat = float(state.satisfaction)
	# The guest's own mood over the stay drives the stars; camp-wide satisfaction
	# (service coverage) nudges it. A storm-off is always one star.
	var mood := float(guest.get("mood", sat))
	var rating := GUEST_NEEDS.review_stars(mood, sat)
	if bool(guest.get("storming_off", false)):
		rating = 1

	var text_pool = REVIEW_NEUTRAL
	if rating >= 4:
		text_pool = REVIEW_POSITIVE
	elif rating <= 2:
		text_pool = REVIEW_NEGATIVE
	var review_text = text_pool[_rng.randi_range(0, text_pool.size() - 1)]
	var complaint := _review_complaint(guest)
	if not complaint.is_empty() and rating <= 3:
		review_text = "%s %s" % [review_text, complaint]
	var meal := _review_meal(guest, rating)
	if meal != "":
		review_text = "%s %s" % [review_text, meal]
	# Their own words (GuestManager.shaken_leave): nothing to add to them.
	if str(guest.get("review_text", "")) != "":
		review_text = str(guest["review_text"])

	return {
		"guest_id": int(guest.get("id", -1)),
		"name": str(guest.get("name", "Guest")),
		"rating": rating,
		"text": review_text,
		"day": day,
		"stay_nights": int(guest.get("stay_nights", 1)),
		"mood": mood,
		"archetype": str(guest.get("archetype", "")),
	}


func _review_complaint(guest: Dictionary) -> String:
	var needs: Dictionary = guest.get("needs", {})
	if needs.is_empty():
		return ""
	var worst = GUEST_NEEDS.worst_need(needs)
	match str(worst.get("need", "")):
		"hunger":
			return "Nowhere decent to eat."
		"bladder":
			return "The toilet situation was a disgrace."
		"hygiene":
			return "Showers? What showers?"
		"fun":
			return "Nothing to do all day."
		"energy":
			return "Could not sleep in that bed."
		"safety":
			return "Something was out there at night. Not joking."
	return ""


func _extract_sender_name(mail: Dictionary) -> String:
	var sender = str(mail.get("from", "Guest"))
	var name_only = sender
	if sender.contains("<"):
		name_only = sender.split("<")[0]
	name_only = name_only.strip_edges()
	if name_only.is_empty():
		name_only = "Guest"
	return name_only


func _parse_time_to_minutes(raw: String, fallback_minutes: int) -> int:
	var normalized = raw.strip_edges()
	if normalized.is_empty():
		return fallback_minutes
	var parts = normalized.split(":")
	if parts.size() < 2:
		return fallback_minutes
	var h = clampi(int(parts[0]), 0, 23)
	var m = clampi(int(parts[1]), 0, 59)
	return h * 60 + m


## `abs_minute` moved into the arrival window: unchanged by day, otherwise the next
## morning at 08:00 + `morning_jitter` minutes.
## The 380's run a party booked at `now_abs` comes on (absolute minutes at the camp's stop):
## the first an hour or more off, in the arrival hours.
static func bus_run(now_abs: int) -> int:
	return BUS_TIMES.next_camp_arrival(now_abs + ARRIVAL_DELAY_MIN, ARRIVAL_WINDOW_FROM, ARRIVAL_WINDOW_TO)


static func daytime_arrival(abs_minute: int, morning_jitter: int = 0) -> int:
	var mod := posmod(abs_minute, 1440)
	if mod >= ARRIVAL_WINDOW_FROM and mod <= ARRIVAL_WINDOW_TO:
		return abs_minute
	var day_start := abs_minute - mod
	if mod > ARRIVAL_WINDOW_TO:
		day_start += 1440
	return day_start + ARRIVAL_WINDOW_FROM + maxi(0, morning_jitter)


func _is_night_time(hour: int, minute: int) -> bool:
	var t = float(hour) + (float(minute) / 60.0)
	return t >= float(BALANCE_CONFIG.NIGHT_START_HOUR) or t < float(BALANCE_CONFIG.DAY_START_HOUR)


func _absolute_minutes(day: int, hour: int, minute: int) -> int:
	return _absolute_minutes_from_day_minute(day, hour * 60 + minute)


func _absolute_minutes_from_day_minute(day: int, minute_of_day: int) -> int:
	var d = max(1, day)
	return (d - 1) * 1440 + clampi(minute_of_day, 0, 1439)


func _from_absolute_minutes(total_minutes: int) -> Dictionary:
	var safe = max(0, total_minutes)
	var day = int(floor(float(safe) / 1440.0)) + 1
	var minute_of_day = safe % 1440
	return {
		"day": day,
		"minute_of_day": minute_of_day,
		"hour": int(floor(float(minute_of_day) / 60.0)),
		"minute": int(minute_of_day % 60),
	}


func _format_duration(total_minutes: int) -> String:
	var value = max(0, total_minutes)
	var days = int(floor(float(value) / 1440.0))
	var hours = int(floor(float(value % 1440) / 60.0))
	var minutes = int(value % 60)
	if days > 0:
		return "%dd %02dh %02dm" % [days, hours, minutes]
	if hours > 0:
		return "%02dh %02dm" % [hours, minutes]
	return "%dm" % minutes


func _coord_key(coord: Vector2i) -> String:
	return "%d:%d" % [coord.x, coord.y]


func _trim_array_history(target: Array, limit: int) -> void:
	var max_len = max(0, limit)
	while target.size() > max_len:
		target.remove_at(0)
