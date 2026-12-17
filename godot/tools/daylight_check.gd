extends Node

## One compass for world and map. Wait for neither a particular weather roll
## nor the time of day to check the light, moving through a bank, and autumn.
const SKY = preload("res://scripts/weather_visuals.gd")
const GROUND = preload("res://scripts/ambient/ground_life.gd")
const FOG = preload("res://scripts/ambient/fog_walk.gd")
const GUIDE = preload("res://scripts/pda/field_guide.gd")

var failures: Array[String] = []


func _ready() -> void:
	var sky := SKY.new()
	var east := rad_to_deg(GUIDE.bearing(sky.direction_to_source_from_hour(SKY.SUNRISE_HOUR)))
	var west := rad_to_deg(GUIDE.bearing(sky.direction_to_source_from_hour(SKY.SUNSET_HOUR)))
	if absf(east - 90.0) > 0.01 or absf(west + 90.0) > 0.01:
		failures.append("sky disagrees with compass")
	for day in [1, 15, 30]:
		sky.season_day = day
		var previous := 0.0
		for minute in 1440:
			var h := float(minute) / 60.0
			var light: Dictionary = sky.sample_time_profile(h)
			var ambient: float = light.ambient_energy * light.ambient_color.get_luminance()
			if minute > 0 and absf(ambient - previous) > 0.04:
				failures.append("ambient step on day %d at %.3f" % [day, h])
				break
			previous = ambient
		var dawn := sky._season_hour(6.5)
		if day == 30 and dawn >= 6.5:
			failures.append("October mist lifts too soon")
	for weather in [0, 1, 3, 4, 5]:
		if GROUND._low_mist(13.0, weather) != 0.0 or FOG._bank_amount(13.0, weather) != 0.0:
			failures.append("banks by day")
	if FOG._bank_amount(6.0, 4) != 0.0 or FOG._bank_amount(13.0, 2) != 1.0 or FOG._bank_amount(22.0, 6) != 1.0:
		failures.append("rain / fog / event")
	var ground := GROUND.new()
	var sp := Sprite3D.new()
	add_child(sp)
	ground._mist.append({"sprite": sp, "off": Vector3(20, 0, 0), "drift": 0.4})
	ground._mist_amount = 1.0
	ground._step_mist(Vector3.ZERO, Vector2.RIGHT, Color.WHITE, 0.5)
	ground._step_mist(Vector3(2, 1, 0), Vector2.RIGHT, Color.WHITE, 0.5)
	if not sp.visible or absf(sp.global_position.x - 20.4) > 0.001:
		failures.append("mist followed player")
	ground._mist_amount = 0.0
	ground._step_mist(Vector3.ZERO, Vector2.RIGHT, Color.WHITE, 0.1)
	if sp.visible or ground._mist_centre != Vector3.INF:
		failures.append("low mist stayed up")
	ground.free()
	sky.free()
	for why in failures:
		push_error("DAYLIGHT " + why)
	print("DAYLIGHT rise %.0f set %.0f: " % [east, west] + ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)
