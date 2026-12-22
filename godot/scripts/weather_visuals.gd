extends Node
## Weather, sky, celestial bodies, clouds and particles visual system.
## Extrahováno z main.gd. Main inicializuje přes setup() + setup_*() volání.

const SKY_TRANSITION_SHADER = preload("res://materials/sky_transition.gdshader")

# ── Time/Weather state constants (mirror main.gd) ─────────────────────────────
const TIME_DAY: int = 0
const TIME_EVENING: int = 1
const TIME_NIGHT: int = 2
const WEATHER_CLEAR: int = 0
const WEATHER_WINDY: int = 1
const WEATHER_FOG: int = 2
const WEATHER_LIGHT_RAIN: int = 3
const WEATHER_RAIN: int = 4
const WEATHER_STORM: int = 5
const WEATHER_EVENT: int = 6

# ── Sky texture paths ──────────────────────────────────────────────────────────
const SKY_TEX_CLEAR_PATHS := ["res://assets/textury/skybox/sky1.png"]
## Fog (and snow) under a flat grey overcast; it was the red sunset panorama, a red band
## behind the trees on a foggy morning (playtest 18. 10.).
const SKY_TEX_FOG_PATHS := ["res://assets/textury/skybox/sky3.png"]
const SKY_TEX_LIGHT_RAIN_PATHS := ["res://assets/textury/skybox/sky3.png"]
const SKY_TEX_RAIN_PATHS := [
	"res://assets/textury/skybox/rrsky4.png",
	"res://assets/textury/skybox/RRSKY_04.png"
]
const SKY_TEX_STORM_PATHS := [
	"res://assets/textury/skybox/RRSKY_05.png",
	"res://assets/textury/skybox/rrsky5.png"
]
const SKY_TEX_EVE_PATHS := [
	"res://assets/textury/skybox/skyeve.png",
	"res://assets/textury/skybox/skydusk.png"
]
const SKY_TEX_DUSK_PATHS := [
	"res://assets/textury/skybox/skydusk.png",
	"res://assets/textury/skybox/skyeve.png"
]
## A night under cloud: rain, fog, snow, the storm.
const SKY_TEX_NIGHT_PATHS := ["res://assets/textury/skybox/skynight.png"]
## A clear (or windy) night: the stars and the milky way (Grok, tools/artgen/night_sky.py;
## the inventory of 20. 10.: every night had the overcast sky, and the ten code-drawn
## stars on it hardly showed).
## (skyf_night: the same without the stars, tools/artgen/night_sky_clean.py: they are the sky
## shader's, points the size of the render's own pixel.)
const SKY_TEX_NIGHT_CLEAR_PATHS := ["res://assets/textury/skybox/skyf_night.png", "res://assets/textury/skybox/skystars.png"]
## A clear morning before the sun (Grok `sky_dawn`): the peach and rose glow low along the
## horizon; the clear night turns into it from 5:15 and it into the day by 7:15 (season
## hours; the dawn was the night fading straight into noon's sky: inventory 20. 10.).
## The finer skies first (tools/artgen/sky_fine.py: two renders round the sky, at their
## own pixel, redder and more violet; the user 20. 10.: the Grok skies were blocky and
## not red enough); the first Grok ones after them.
const SKY_TEX_DAWN_PATHS := ["res://assets/textury/skybox/skyf_dawn.png", "res://assets/textury/skybox/skydawn.png"]
## A clear evening (Grok): gold from 16:00 (`sky_golden`), the sun gone down at 18:15
## (`sky_sunset`), the blue hour round 19:00 (`sky_bluehour`), then the night (the brief's
## schedule, season hours; the Redneck evening and dusk skies before them were one flat
## red: inventory 20. 10.). The Redneck ones stay for the red anomaly, and as fallbacks.
const SKY_TEX_GOLDEN_PATHS := ["res://assets/textury/skybox/skyf_golden.png", "res://assets/textury/skybox/skygolden.png"]
const SKY_TEX_SUNSET_PATHS := ["res://assets/textury/skybox/skyf_sunset.png", "res://assets/textury/skybox/skysunset.png", "res://assets/textury/skybox/skyeve.png"]
## After the sun has gone, before the blue hour: the sunset's sky gone dark and blood red,
## as the Redneck dusk was (the user 20. 10.: the red after dark was darker, bloody).
const SKY_TEX_BLOOD_PATHS := ["res://assets/textury/skybox/skyf_blood.png", "res://assets/textury/skybox/skydusk.png"]
const SKY_TEX_BLUE_PATHS := ["res://assets/textury/skybox/skyf_blue.png", "res://assets/textury/skybox/skybluehour.png", "res://assets/textury/skybox/skydusk.png"]
## The late autumn, winter coming: more and more of the days without weather of their own
## go under a leaden lid instead of the blue (LATE_GREY_FROM .. LATE_GREY_FULL of the
## campaign, each day rolled once), its evening a dull red slit under the cloud, its
## night overcast; no dawn glow.
const SKY_TEX_LATE_DAY_PATHS := ["res://assets/textury/skybox/skyf_grey.png", "res://assets/textury/skybox/sky3.png"]
const SKY_TEX_LATE_EVE_PATHS := ["res://assets/textury/skybox/skyf_greyeve.png", "res://assets/textury/skybox/skyf_grey.png"]
const LATE_GREY_FROM: float = 0.5
const LATE_GREY_FULL: float = 0.8
const DAWN_SKY_START_HOUR: float = 5.25
const DAWN_SKY_FULL_HOUR: float = 6.0
const DAWN_SKY_END_HOUR: float = 7.25
## How far toward the dawn's light the ground has come when the day's fade starts (6:15):
## it has followed the sky up from DAWN_SKY_START_HOUR.
const PRE_DAWN: float = 0.86
## The sun and the clouds (Grok, tools/artgen/light_sprites.py spr_sun, night_sky.py clouds).
const SUN_TEX := "res://assets/textury/skybox/sun.png"
const CLOUD_TEX := "res://assets/textury/skybox/cloud_%d.png"
## The full moon (Grok, tools/artgen/night_sky.py; it was a code-drawn crescent).
const MOON_TEX := "res://assets/textury/skybox/moon.png"
const SKY_TEX_FALLBACK_PATHS := [
	"res://assets/textury/skybox/sky1.png",
	"res://assets/textury/skybox/skydusk.png",
	"res://assets/textury/skybox/skynight.png"
]

# ── Tunable constants ──────────────────────────────────────────────────────────
## The sky's clock blends are set in steps this fine (each new value re-renders the sky).
const SKY_BLEND_STEPS: float = 128.0
const SKY_PHASE_BLEND_HOURS: float = 0.5
const SKY_PHASE_HALF_BLEND_HOURS: float = SKY_PHASE_BLEND_HOURS * 0.5
const DAY_MID_HOUR: float = 6.5
## The golden light is full when the golden sky is (_sky_pair's keys).
const GOLDEN_FULL_HOUR: float = 17.0
## How much of that low sun gets through a cloudy evening, by the weather.
const LOW_SUN_SHUT := {WEATHER_FOG: 0.55, WEATHER_LIGHT_RAIN: 0.30, WEATHER_RAIN: 0.12, WEATHER_STORM: 0.12}
## How much of the evening's colour goes out of the shade while it snows.
const SNOW_SHADE_GREY := 0.38
## The haze under October's grey lid (times how light it is).
const LID_HAZE := Color(0.88, 0.99, 1.14)
const EVENING_MID_HOUR: float = 18.0
const DUSK_MID_HOUR: float = 19.0
const DAY_SKY_FADE_START_HOUR: float = DAY_MID_HOUR - SKY_PHASE_HALF_BLEND_HOURS
const EVENING_SKY_FADE_START_HOUR: float = EVENING_MID_HOUR - SKY_PHASE_HALF_BLEND_HOURS
const DUSK_SKY_FADE_START_HOUR: float = DUSK_MID_HOUR - SKY_PHASE_HALF_BLEND_HOURS
const NIGHT_SKY_FADE_START_HOUR: float = 19.5
const DAY_SKY_FADE_END_HOUR: float = DAY_MID_HOUR + SKY_PHASE_HALF_BLEND_HOURS
const NIGHT_SKY_FADE_END_HOUR: float = 21.25
const NIGHT_MID_HOUR: float = (NIGHT_SKY_FADE_START_HOUR + NIGHT_SKY_FADE_END_HOUR) * 0.5
const SUNRISE_HOUR: float = 6.5
const SUNSET_HOUR: float = 18.5
const SUN_HORIZON_FADE_START_Y: float = 0.02
const SUN_HORIZON_FADE_END_Y: float = -0.16
const SKY_PHASE_DAY: int = 0
const SKY_PHASE_EVENING: int = 1
const SKY_PHASE_DUSK: int = 2
const SKY_PHASE_NIGHT: int = 3
## The eight drifting clouds are now the layers of scripts/ambient/cloud_layers.gd.
const CLOUD_LAYER_COUNT: int = 0
const CLOUD_WORLD_HALF_EXTENT: float = 170.0
const CLOUD_ALTITUDE_MIN: float = 24.0
const CLOUD_ALTITUDE_MAX: float = 42.0
const CLOUD_DRIFT_BASE_UNITS_PER_SEC: float = 1.25
const GLOBAL_WORLD_COLOR_DARKEN: float = 0.74
const GLOBAL_WORLD_ENERGY_DARKEN: float = 0.66
const GLOBAL_WORLD_NIGHT_FACTOR_BOOST: float = 0.08
const GLOBAL_WORLD_RETRO_TINT_BOOST: float = 0.04
const GLOBAL_NIGHT_COLOR_DARKEN: float = 0.68
const GLOBAL_NIGHT_AMBIENT_COLOR_DARKEN: float = 0.62
const GLOBAL_NIGHT_FOG_COLOR_DARKEN: float = 0.70
const GLOBAL_NIGHT_SUN_COLOR_DARKEN: float = 0.64
const GLOBAL_NIGHT_AMBIENT_ENERGY_DARKEN: float = 0.78
const GLOBAL_NIGHT_SUN_ENERGY_DARKEN: float = 0.60
const GLOBAL_NIGHT_FACTOR_EXTRA: float = 0.04
const GLOBAL_POST_BARREL_MULTIPLIER: float = 1.95
const GLOBAL_POST_GRAIN_MULTIPLIER: float = 2.40
const SUN_SHADOW_MODE: int = 1
const SUN_SHADOW_SPLIT_1: float = 0.18
const SUN_SHADOW_SPLIT_2: float = 0.42
const SUN_SHADOW_SPLIT_3: float = 0.72
const SUN_SHADOW_MAX_DISTANCE: float = 140.0
const SUN_SHADOW_FADE_START: float = 0.58
const SUN_SHADOW_PANCAKE_SIZE: float = 28.0
## Two game minutes (~1.3 s at 1.5 game minutes a second, half a degree of the sun).
const SUN_STEP_HOURS: float = 2.0 / 60.0
## How high the sun is (its direction's y) when it has its whole strength: below, it goes out
## as it comes down to the horizon, and under it it lights nothing.
const SUN_FULL_HEIGHT: float = 0.04
## The sun's light never comes in flatter than this (its direction's height), the disc goes
## on down without it: along the ground the last hour lit nothing but the walls, now it lies
## in long red bars between the shadows till the disc is gone.
const SUN_LIGHT_MIN_HEIGHT: float = 0.15
const CELESTIAL_PATH_ALTITUDE_FACTOR: float = 0.84
const CELESTIAL_PATH_DEFAULT_HALF_SPAN: float = 56.0
const CELESTIAL_SPRITE_REFERENCE_DISTANCE: float = 36.0
## How far off they hang for an eye in a room.
const ROOM_SKY_DISTANCE: float = 320.0
const CELESTIAL_SPRITE_MIN_DISTANCE: float = 96.0
const CELESTIAL_SPRITE_MAP_DISTANCE_FACTOR: float = 2.4
const CELESTIAL_SPRITE_CAMERA_FAR_FACTOR: float = 0.92
## (The sun's picture is its disc in a haze: the disc a quarter of it.)
const SUN_SPRITE_BASE_SIZE: float = 8.0
const MOON_SPRITE_BASE_SIZE: float = 3.8

# ── Injected references (set via setup()) ─────────────────────────────────────
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _world_3d: Node3D
var _psx_post_mat: ShaderMaterial
var _player_getter: Callable
var _fallback_cam: Camera3D
var _audio_mgr: Node
var _grid_mgr: Node

# ── Runtime state (aktualizuje main každý frame přes update_state()) ───────────
var _time_state: int = TIME_DAY
var _time_of_day_hours: float = 9.0
var _weather_state: int = WEATHER_CLEAR

# ── Celestial nodes ────────────────────────────────────────────────────────────
var _celestial_root: Node3D
var _sun_sprite_3d: MeshInstance3D
var _moon_sprite_3d: MeshInstance3D
## How much of the moon the weather's cloud lets through, eased like the sky.
var _moon_weather_vis: float = 1.0
var _cloud_sprites: Array = []
var _cloud_world_positions: Array = []
var _cloud_world_drift_vectors: Array = []
var _cloud_phase_offsets: Array = []
var _cloud_speed_jitter: Array = []
var _cloud_alpha_jitter: Array = []
var _cloud_presence_threshold: Array = []
var _cloud_world_center: Vector3 = Vector3.ZERO
var _sun_direction_to_source: Vector3 = Vector3(0.0, 1.0, 0.0)
var _moon_direction_to_source: Vector3 = Vector3(0.0, -1.0, 0.0)
var _sky_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _sky_anim_time: float = 0.0

# ── Cloud targets ──────────────────────────────────────────────────────────────
var _cloud_density_target: float = 0.24
var _cloud_density_current: float = 0.24
var _cloud_alpha_target: float = 0.26
var _cloud_alpha_current: float = 0.26
var _cloud_speed_target: float = 0.20
var _cloud_speed_current: float = 0.20

# ── Cached base env values (před weather override) ────────────────────────────
var _base_sun_energy: float = 1.0
var _base_ambient_energy: float = 1.0
var _base_fog_enabled: bool = false
var _base_fog_density: float = 0.004
var _base_fog_sky_affect: float = 0.10
var _base_fog_light_color: Color = Color(0.76, 0.84, 0.90)
var _base_vhs_grain_strength: float = 0.006
var _base_horror_vignette_strength: float = 0.0
var _storm_flash_strength: float = 0.0
var _storm_flash_cooldown: float = 0.0

# ── Weather blend ──────────────────────────────────────────────────────────────
## Weather changes crossfade the fog/light/sky overlay instead of snapping, so the
## gameplay auto-cycle reads as weather moving in, not a switch being flipped.
## (24. 11.: 40 -> 70, "plynulý přechody počasí": about an hour and a half of game time.)
const WEATHER_BLEND_SECONDS := 70.0
const LIGHT_HZ := 20.0
var _light_wait := 0.0
var _weather_blend_target: int = -1
var _weather_blend_from: Dictionary = {}
var _weather_blend_now: Dictionary = {}
var _weather_blend_t: float = 1.0

# ── Sky texture cache / transition ─────────────────────────────────────────────
var _sky_texture_cache: Dictionary = {}
var _sky_transition_material: ShaderMaterial
## The sky shown: [path a, path b, t] (_sky_pair), the pair it is fading from after a
## change of weather, how far that fade has come, and the weather it was made for.
var _sky_now: Array = []
var _sky_from: Array = []
var _sky_fade: float = 1.0
var _sky_weather: int = -1
## What the shader was last given (parameter -> value), so unchanged ones are not sent.
var _sky_sent: Dictionary = {}
var _rain_particles: GPUParticles3D
## The rain further off (bigger streaks, sheets of it in the fog), the drops hitting the
## ground round you, and the lightning bolt the storm's flashes come from.
var _rain_far: GPUParticles3D
var _rain_splash: GPUParticles3D
var _bolt: Sprite3D
var _bolt_t := -1.0
const RAIN_TEX := "res://assets/textury/world/rain_streak.png"
const RAIN_SHADER := preload("res://materials/rain_streak.gdshader")
const SPLASH_TEX := "res://assets/textury/world/rain_splash.png"
const BOLT_TEX := "res://assets/textury/world/lightning_bolt.png"
## The campaign day (core/systems/season.gd): the autumn shifts the light.
var season_day := 1
## The storm on its way, 0..1 (main: weather_system.storm_build(), the host's in co-op):
## the light goes heavy and a little yellow, a damp haze, the storm's sky and its cloud
## come over, the wind rises, far thunder (audio_manager) before it breaks.
var storm_build := 0.0
## How dark the storm's sky has come in, eased (the pre-storm sky shows from 0.35).
const PRE_STORM_SKY_FROM := 0.35
var _cloud_deck: Node


## Shot driver: the weather's look at once (its blend, sky, clouds), not over a minute.
func debug_settle() -> void:
	set_cloud_targets_from_weather()
	_cloud_density_current = _cloud_density_target
	_cloud_alpha_current = _cloud_alpha_target
	_cloud_speed_current = _cloud_speed_target
	_wind_base = 1.6 if _weather_state == WEATHER_STORM else _wind_base
	_weather_blend_t = 1.0
	apply_weather_profile(true)
	if _cloud_deck != null and is_instance_valid(_cloud_deck):
		_cloud_deck.call("settle")
## Extra fog on top of the weather's (the lake at night, scripts/lake/night_row.gd).
var fog_boost := 0.0
## More while you are inside a bank of fog (scripts/ambient/fog_walk.gd sets it).
var walk_fog_boost := 0.0


# ═══════════════════════════════════════════════════════════════════════════════
# SETUP
# ═══════════════════════════════════════════════════════════════════════════════

func setup(
	world_env: WorldEnvironment,
	sun_light: DirectionalLight3D,
	world_3d: Node3D,
	_psx_post_mat_unused: ShaderMaterial,
	player_getter: Callable,
	fallback_cam: Camera3D,
	audio_mgr: Node,
	grid_mgr: Node
) -> void:
	_world_env = world_env
	_sun = sun_light
	_world_3d = world_3d
	_psx_post_mat = null
	_player_getter = player_getter
	_fallback_cam = fallback_cam
	_audio_mgr = audio_mgr
	_grid_mgr = grid_mgr


## PSX post-process je dočasně vypnutý (no-op).
## Pokud je na containeru starý materiál, explicitně ho odstraníme.
func setup_psx_post_process(container: SubViewportContainer) -> void:
	_psx_post_mat = null
	if container != null:
		container.material = null


func setup_static_lighting() -> void:
	if _world_env.environment == null:
		_world_env.environment = Environment.new()
	var env = _world_env.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.66, 0.78, 0.90)
	_try_apply_skybox(env)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.84, 0.80)
	env.ambient_light_energy = 1.24
	env.fog_enabled = false
	env.fog_light_color = Color(0.66, 0.74, 0.82)
	env.fog_density = 0.005
	env.fog_sky_affect = 0.12
	env.volumetric_fog_enabled = false
	_sun.light_energy = 1.18
	_sun.light_color = Color(1.0, 0.95, 0.80)
	_sun.shadow_enabled = true
	_apply_sun_shadow_profile()


func setup_celestial_bodies() -> void:
	if _celestial_root != null and is_instance_valid(_celestial_root):
		return
	_celestial_root = Node3D.new()
	_celestial_root.name = "CelestialBodies"
	_world_3d.add_child(_celestial_root)
	_sky_rng.randomize()
	# The sun (Grok, skybox/sun.png: its white-hot disc and its haze in steps) added to the
	# sky like light, as the lamps' cones are; no distance shading, no fog (the weather's
	# cloud dims it, _sun_weather_multiplier). It was a disc drawn in code with a soft glow
	# and a cross of rays over it.
	_sun_sprite_3d = _create_pixel_celestial_sprite("PixelSun", load(SUN_TEX) as Texture2D, SUN_SPRITE_BASE_SIZE, 8)
	_sun_sprite_3d.set_meta("retro_skip", true)
	var sun_mat := _sun_sprite_3d.material_override as StandardMaterial3D
	sun_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sun_mat.disable_fog = true
	# The moon behind the clouds (they draw at 3), on its own material: no shading by
	# distance, no fog (it is in the sky, not 100 m off); the weather's cloud hides it.
	_moon_sprite_3d = _create_pixel_celestial_sprite("PixelMoon", load(MOON_TEX) as Texture2D, MOON_SPRITE_BASE_SIZE, 1)
	_moon_sprite_3d.set_meta("retro_skip", true)
	(_moon_sprite_3d.material_override as StandardMaterial3D).disable_fog = true
	_celestial_root.add_child(_sun_sprite_3d)
	_celestial_root.add_child(_moon_sprite_3d)
	_sun_sprite_3d.visible = true
	_moon_sprite_3d.visible = false
	_setup_cloud_layers()
	set_cloud_targets_from_weather()
	_cloud_density_current = _cloud_density_target
	_cloud_alpha_current = _cloud_alpha_target
	_cloud_speed_current = _cloud_speed_target


## Two crossed strips w x h, the streak's picture on each (its top at the top).
func _rain_streak_mesh(w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
		var a: Vector3 = axis * w * 0.5
		var up := Vector3(0, h * 0.5, 0)
		var corners := [[-a - up, Vector2(0, 1)], [a - up, Vector2(1, 1)], [a + up, Vector2(1, 0)], [-a - up, Vector2(0, 1)], [a + up, Vector2(1, 0)], [-a + up, Vector2(0, 0)]]
		for cv in corners:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(cv[1])
			st.add_vertex(cv[0])
	return st.commit()


## The rain (Grok streak, assets/textury/world/rain_streak.png): crossed strips that
## follow their velocity, so a storm's rain flies sideways. Dense round you, bigger and
## fainter further off, where the fog takes it into sheets. The streaks are lit by the
## sky, not shaded: rain catches whatever light there is.
func _rain_layer(node_name: String, amount: int, box: Vector3, w: float, h: float, life: float, fade_from := 0.6, fade_to := 2.2) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	_world_3d.add_child(p)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = Vector3(0.0, -1.0, 0.0)
	pm.spread = 0.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 20.0
	pm.initial_velocity_max = 24.0
	pm.particle_flag_align_y = true
	# Gone where a roof is over the room you are in (its GPUParticlesCollisionBox3D,
	# building_interior's "Dry"): the rain fell through the reception's ceiling.
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	# Unseen for its first steps: a drop born inside a room (the box it is born in reaches
	# from over the roofs down to your feet) meets the room's dry box only from its second
	# step on, a streak standing in the cabin for a step (X1 of 5. 11.).
	var born := clampf(0.075 / life, 0.01, 0.2)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 1))
	ramp.add_point(born, Color(1, 1, 1, 0))
	ramp.add_point(born + 0.01, Color(1, 1, 1, 1))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	var mesh := _rain_streak_mesh(w, h)
	# Unshaded, its picture and tint (`albedo`, set as the weather goes), and not a bar
	# across the lens: gone within a stride of the eye (the far layer's broad streaks within
	# ten metres: closer they were grey slabs across the view). Never inside a room: the
	# rooms' dry boxes cut it (materials/rain_streak.gdshader, _update_dry_boxes).
	var mat := ShaderMaterial.new()
	mat.shader = RAIN_SHADER
	mat.set_shader_parameter("albedo", Color(0.84, 0.88, 0.92, 0.5))
	mat.set_shader_parameter("fade_from", fade_from)
	mat.set_shader_parameter("fade_to", fade_to)
	if ResourceLoader.exists(RAIN_TEX):
		mat.set_shader_parameter("streak", load(RAIN_TEX))
	mesh.surface_set_material(0, mat)
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.amount = amount
	p.lifetime = life
	p.visibility_aabb = AABB(-box - Vector3(4, 14, 4), (box + Vector3(4, 14, 4)) * 2.0)
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func setup_weather_particles() -> void:
	if _world_3d.has_node("RainParticles"):
		_rain_particles = _world_3d.get_node("RainParticles")
		_rain_far = _world_3d.get_node_or_null("RainFar")
		_rain_splash = _world_3d.get_node_or_null("RainSplashes")
		_bolt = _world_3d.get_node_or_null("LightningBolt")
		return
	# (More of it from 25. 10.: the rain was thin; each weather takes its share. 24. 11.:
	# 16000, the storm takes all of them, the others their old count: RAIN_SHARE.)
	_rain_particles = _rain_layer("RainParticles", RAIN_NEAR_MAX, Vector3(12.0, 8.0, 12.0), 0.04, 1.0, 1.1, 1.2, 3.5)
	_rain_far = _rain_layer("RainFar", 5000, Vector3(34.0, 12.0, 34.0), 0.16, 2.2, 1.5, 10.0, 18.0)
	# The drops hitting the ground round you: a crown that grows and is gone.
	_rain_splash = GPUParticles3D.new()
	_rain_splash.name = "RainSplashes"
	_world_3d.add_child(_rain_splash)
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(9.0, 0.0, 9.0)
	spm.gravity = Vector3.ZERO
	spm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	# (Its first step unseen as the streaks': a crown born on a floor under a roof.)
	spm.initial_velocity_min = 0.0
	spm.initial_velocity_max = 0.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.45))
	curve.add_point(Vector2(0.5, 1.0))
	curve.add_point(Vector2(1.0, 1.15))
	var ct := CurveTexture.new()
	ct.curve = curve
	spm.scale_curve = ct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.2, Color(1, 1, 1, 0.0))
	ramp.add_point(0.23, Color(1, 1, 1, 0.9))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	spm.color_ramp = gt
	spm.scale_min = 0.7
	spm.scale_max = 1.2
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.16)
	quad.center_offset = Vector3(0, 0.08, 0)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	smat.billboard_keep_scale = true
	smat.vertex_color_use_as_albedo = true
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(SPLASH_TEX):
		smat.albedo_texture = load(SPLASH_TEX)
	quad.material = smat
	_rain_splash.process_material = spm
	_rain_splash.draw_pass_1 = quad
	_rain_splash.amount = 900
	_rain_splash.lifetime = 0.32
	_rain_splash.visibility_aabb = AABB(Vector3(-11, -1, -11), Vector3(22, 2, 22))
	_rain_splash.emitting = false
	_rain_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The bolt behind a storm's flash: far off, past the fog, there for a few steps.
	_bolt = Sprite3D.new()
	_bolt.name = "LightningBolt"
	if ResourceLoader.exists(BOLT_TEX):
		_bolt.texture = load(BOLT_TEX)
	_bolt.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_bolt.shaded = false
	_bolt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_bolt.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	_bolt.set_meta("retro_skip", true)
	_world_3d.add_child(_bolt)
	# The camp's own sounds where they come from (lamps, the generator, the lake, the trees
	# in the wind): scripts/ambient/world_sounds.gd.
	var ws = load("res://scripts/ambient/world_sounds.gd").new()
	ws.player_getter = _player_getter
	_world_3d.add_child(ws)
	# The still air: midges, spider silk, thistle down (scripts/ambient/air_life.gd).
	var air = load("res://scripts/ambient/air_life.gd").new()
	air.player_getter = _player_getter
	_world_3d.add_child(air)
	# Spider webs you can walk through and tear (scripts/ambient/spider_webs.gd).
	var webs = load("res://scripts/ambient/spider_webs.gd").new()
	webs.player_getter = _player_getter
	_world_3d.add_child(webs)
	# Fog banks you walk through (scripts/ambient/fog_walk.gd).
	var fog_walk = load("res://scripts/ambient/fog_walk.gd").new()
	fog_walk.player_getter = _player_getter
	_world_3d.add_child(fog_walk)
	# The lodgings lit at night while their guests are in (scripts/ambient/window_lights.gd).
	var wl = load("res://scripts/ambient/window_lights.gd").new()
	wl.player_getter = _player_getter
	_world_3d.add_child(wl)
	# Life far off by the hour: voices at the fire, children, a dog, a car, the village
	# bell (scripts/ambient/far_life.gd).
	var far = load("res://scripts/ambient/far_life.gd").new()
	far.player_getter = _player_getter
	_world_3d.add_child(far)
	# The clouds in layers over the world, by the weather and the wind
	# (scripts/ambient/cloud_layers.gd).
	var cl = load("res://scripts/ambient/cloud_layers.gd").new()
	cl.visuals = self
	_world_3d.add_child(cl)
	_cloud_deck = cl
	# What the wind carries in its gusts, and the gusts' sound
	# (scripts/ambient/wind_things.gd).
	var wt = load("res://scripts/ambient/wind_things.gd").new()
	wt.visuals = self
	_world_3d.add_child(wt)
	# Things you nudge with your foot: bottles, cans, buckets, cones
	# (scripts/ambient/nudge_props.gd).
	var nudge = load("res://scripts/ambient/nudge_props.gd").new()
	nudge.player_getter = _player_getter
	_world_3d.add_child(nudge)
	# The world answering your body: grass and ferns parting round every warden's feet,
	# bushes shaking, a low branch, leaves coming down, birds going up, splashes, wet and
	# muddy prints (scripts/ambient/body_world.gd); and what you pick up, carry and throw
	# (scripts/ambient/carry.gd).
	var bw = load("res://scripts/ambient/body_world.gd").new()
	bw.player_getter = _player_getter
	_world_3d.add_child(bw)
	var carry = load("res://scripts/ambient/carry.gd").new()
	carry.player_getter = _player_getter
	carry.nudge = nudge
	_world_3d.add_child(carry)
	# The country by the hour: the dawn chorus, birds, grasshoppers, a crow, ducks
	# (scripts/ambient/nature_life.gd).
	var nature = load("res://scripts/ambient/nature_life.gd").new()
	nature.player_getter = _player_getter
	_world_3d.add_child(nature)
	if _bolt.texture != null:
		# Through the fog: the material is the sprite's own; fog off on it.
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_texture = _bolt.texture
		bm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bm.disable_fog = true
		_bolt.material_override = bm


## A bolt where you can see it (in front, a little to one side), far off, as tall as the
## sky, flickering on and off for a few steps.
func _strike_bolt(strength: float) -> void:
	if _bolt == null or _bolt.texture == null or strength < 0.35:
		return
	var cam := _get_active_world_camera()
	if cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var dir := fwd.rotated(Vector3.UP, randf_range(-0.8, 0.8))
	var dist := randf_range(150.0, 260.0)
	var tall := randf_range(110.0, 150.0)
	_bolt.pixel_size = tall / float(_bolt.texture.get_height())
	_bolt.flip_h = randf() < 0.5
	_bolt.global_position = cam.global_position * Vector3(1, 0, 1) + dir * dist + Vector3(0, tall * 0.5 - 12.0, 0)
	_bolt_t = 0.0


func _update_bolt(delta: float) -> void:
	if _bolt == null or _bolt_t < 0.0:
		return
	_bolt_t += delta
	# On, off, on, gone: three steps of a sixteenth of a second.
	var step := int(_bolt_t * 16.0)
	_bolt.visible = step in [0, 2, 3]
	if step > 3:
		_bolt.visible = false
		_bolt_t = -1.0


# ═══════════════════════════════════════════════════════════════════════════════
# PUBLIC API — volá main každý frame nebo při změně stavu
# ═══════════════════════════════════════════════════════════════════════════════

## Uloží aktuální env/sun hodnoty jako base pro weather overlay.
## Volat z main po nastavení env/sun (uvnitř _apply_time_from_clock).
func cache_base_weather_values() -> void:
	var env = _world_env.environment
	if env == null:
		return
	_base_sun_energy = _sun.light_energy
	_base_ambient_energy = env.ambient_light_energy
	_base_fog_enabled = env.fog_enabled
	_base_fog_density = env.fog_density
	_base_fog_sky_affect = env.fog_sky_affect
	_base_fog_light_color = env.fog_light_color
	if _psx_post_mat != null:
		_base_vhs_grain_strength = float(_psx_post_mat.get_shader_parameter("vhs_grain_strength"))
		_base_horror_vignette_strength = float(_psx_post_mat.get_shader_parameter("horror_vignette_strength"))


## Aktualizuje runtime stav + přepočítá směry slunce/měsíce.
## Volat z main každý frame PŘED update_sky_runtime / update_celestial_bodies.
func update_state(time_state: int, hours: float, weather: int) -> void:
	_time_state = time_state
	_time_of_day_hours = hours
	_weather_state = weather
	if weather != _weather_blend_target:
		if _weather_blend_target >= 0 and not _weather_blend_now.is_empty():
			_weather_blend_from = _weather_blend_now.duplicate()
			_weather_blend_t = 0.0
		_weather_blend_target = weather
	_sun_direction_to_source = direction_to_source_from_hour(_season_hour(hours))
	_moon_direction_to_source = direction_to_source_from_hour(hours - 12.0)


## Animace oblohy, pohyb mraků, sky transition, particles. Volat z main _process.
func update_sky_runtime(delta: float) -> void:
	if delta <= 0.0:
		return
	_sky_anim_time += delta
	_update_sky_transition(delta)
	_moon_weather_vis = move_toward(_moon_weather_vis, _moon_weather_target(), delta / WEATHER_BLEND_SECONDS)
	_cloud_density_current = move_toward(_cloud_density_current, _cloud_density_target, delta * 0.36)
	_cloud_alpha_current = move_toward(_cloud_alpha_current, _cloud_alpha_target, delta * 0.42)
	_cloud_speed_current = move_toward(_cloud_speed_current, _cloud_speed_target, delta * 0.55)
	_update_cloud_world_motion(delta)
	_update_weather_particles(delta)


## Pozice slunce, měsíce, hvězd, mraků. Volat z main _process.
func update_celestial_bodies() -> void:
	if _sun_sprite_3d == null or _moon_sprite_3d == null:
		return
	var cam = _get_active_world_camera()
	if cam == null:
		return
	var cam_pos = cam.global_position
	var sun_dir = _sun_direction_to_source.normalized()
	if sun_dir.length_squared() < 0.001:
		sun_dir = Vector3(0.0, 1.0, 0.0)
	var moon_dir = _moon_direction_to_source.normalized()
	if moon_dir.length_squared() < 0.001:
		moon_dir = direction_to_source_from_hour(_time_of_day_hours - 12.0)
	# Past everything there is to stand in front of: 96 m off, out in the open a low sun stood
	# before the far woods.
	var sky_distance = cam.far * 0.8
	# In a room the camp's own eye is not what looks (one_world_room.camp_view): the room's sees
	# 600 m, the views out of a shop's windows 400. 800 m off the disc was past their far plane,
	# gone as you looked at it and back, cut, at the edge of the picture (the user 7. 11.: "the
	# sun's sprite in the sky went and came back", seen from the reception at sunset).
	var looking_from := cam.get_viewport() as SubViewport
	if looking_from != null and looking_from.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		sky_distance = minf(sky_distance, ROOM_SKY_DISTANCE)
	var sprite_scale = sky_distance / CELESTIAL_SPRITE_REFERENCE_DISTANCE
	_sun_sprite_3d.global_position = cam_pos + sun_dir * sky_distance
	_moon_sprite_3d.global_position = cam_pos + moon_dir * sky_distance
	# (Straight overhead no up would do: the disc looks down at you from another.)
	_sun_sprite_3d.look_at(cam_pos, Vector3.UP if absf(sun_dir.y) < 0.999 else Vector3.FORWARD)
	_moon_sprite_3d.look_at(cam_pos, Vector3.UP if absf(moon_dir.y) < 0.999 else Vector3.FORWARD)
	_set_sprite_size(_sun_sprite_3d, SUN_SPRITE_BASE_SIZE * sprite_scale)
	_set_sprite_size(_moon_sprite_3d, MOON_SPRITE_BASE_SIZE * sprite_scale)
	var sun_horizon_visibility = _sun_horizon_visibility(sun_dir.y)
	var moon_above_horizon = moon_dir.y > -0.03
	var sky_phase = _current_sky_phase()
	var sun_alpha = sun_horizon_visibility * _sun_weather_multiplier()
	if sky_phase == SKY_PHASE_NIGHT:
		sun_alpha = 0.0
	_sun_sprite_3d.visible = sun_alpha > 0.01
	_set_sprite_tint(_sun_sprite_3d, Color(1.0, 1.0, 1.0), sun_alpha)
	# Měsíc: postupný fade přes celé okno rozbřesku místo binárního přepínání
	var h_now = _season_hour(_time_of_day_hours)
	var moon_alpha: float
	if h_now >= NIGHT_SKY_FADE_END_HOUR or h_now <= DAY_SKY_FADE_START_HOUR:
		moon_alpha = 1.0
	elif h_now > DAY_SKY_FADE_START_HOUR and h_now <= DAY_SKY_FADE_END_HOUR:
		moon_alpha = 1.0 - (h_now - DAY_SKY_FADE_START_HOUR) / max(DAY_SKY_FADE_END_HOUR - DAY_SKY_FADE_START_HOUR, 0.001)
	elif h_now >= NIGHT_SKY_FADE_START_HOUR and h_now < NIGHT_SKY_FADE_END_HOUR:
		moon_alpha = (h_now - NIGHT_SKY_FADE_START_HOUR) / max(NIGHT_SKY_FADE_END_HOUR - NIGHT_SKY_FADE_START_HOUR, 0.001)
	else:
		moon_alpha = 0.0
	moon_alpha *= _moon_weather_vis
	_moon_sprite_3d.visible = moon_above_horizon and (moon_alpha > 0.001)
	if moon_above_horizon:
		_set_sprite_tint(_moon_sprite_3d, Color(1.0, 1.0, 1.0), moon_alpha)
	_update_cloud_layers(cam_pos)


## Storm flash efekt. Volat z main _process.
func update_weather_runtime(delta: float) -> void:
	if _weather_state != WEATHER_STORM:
		_flash_seq.clear()
		if _storm_flash_strength > 0.0 or _storm_flash_cooldown > 0.0:
			_storm_flash_strength = 0.0
			_storm_flash_cooldown = 0.0
			apply_weather_profile()
		return
	var should_refresh = false
	var synced_flash = 0.0
	var has_audio_flash_sync = false
	if _audio_mgr != null and _audio_mgr.has_method("consume_storm_flash_strength"):
		has_audio_flash_sync = true
		synced_flash = float(_audio_mgr.consume_storm_flash_strength())
	if synced_flash > 0.0:
		_strike_bolt(synced_flash)
		_flash_seq = _flash_pattern(synced_flash)
		_flash_acc = 1.0 / 12.0
	if not has_audio_flash_sync:
		_storm_flash_cooldown -= delta
		if _storm_flash_cooldown <= 0.0:
			_flash_seq = _flash_pattern(randf_range(0.40, 0.85))
			_flash_acc = 1.0 / 12.0
			_storm_flash_cooldown = randf_range(2.4, 5.0)
	# The flash in steps, twelve a second: the world lit up whole for a step or two, often
	# a second flicker, then dark again (it faded out smoothly like a lamp dimming).
	if not _flash_seq.is_empty():
		_flash_acc += delta
		while _flash_acc >= 1.0 / 12.0 and not _flash_seq.is_empty():
			_flash_acc -= 1.0 / 12.0
			_storm_flash_strength = float(_flash_seq.pop_front())
			should_refresh = true
	if should_refresh:
		apply_weather_profile()


var _flash_seq: Array = []
var _flash_acc := 0.0


## A lightning flash as its steps: full, full, a flicker down and up again (more often
## than not), out.
func _flash_pattern(s: float) -> Array:
	if randf() < 0.6:
		return [s, s, s * 0.3, s * 0.85, s * 0.2, 0.0]
	return [s, s * 0.45, 0.0]


## Kombinovaný per-frame visual update. Volat z main._process() po update_state().
var _wind_now := 0.15
## The way the wind blows now (the trees' shader has it too), for whatever drifts with it.
var wind_dir := Vector2(0.94, 0.34)
## The gust blowing now, 0..1 (scripts/ambient/wind_things.gd: what it carries, its sound).
var wind_gust := 0.0
## The wind in gusts (the user 21. 10.: "polishnout vitr huste"): the weather's steady
## wind, and every so often a gust on top of it, rising in a second, holding, dying away;
## its direction swings a little while it blows. Per weather: [the wait between gusts
## from, to (s), how strong from, to (0..1), how much wind a full gust adds].
const GUSTS := {
	WEATHER_CLEAR: [9.0, 24.0, 0.15, 0.45, 0.35],
	WEATHER_WINDY: [2.5, 8.0, 0.5, 1.0, 0.75],
	WEATHER_LIGHT_RAIN: [7.0, 16.0, 0.25, 0.55, 0.4],
	WEATHER_RAIN: [4.0, 11.0, 0.35, 0.75, 0.55],
	WEATHER_STORM: [0.6, 2.8, 0.75, 1.0, 1.4],
}
var _gust_t := -1.0
var _gust_len := 4.0
var _gust_peak := 0.0
var _gust_twist := 0.0
var _gust_wait := 6.0
var _wind_base := 0.15
var _wind_clock := preload("res://scripts/ambient/wind_clock.gd").new()


## Wind for the trees (global shader parameters, see materials/tree_wind.gdshader).
## Still on a clear day, a lean in the rain, a gale in a storm, and nothing at all
## when the weather is wrong.
func _update_wind(delta: float) -> void:
	var target := 0.15
	match _weather_state:
		WEATHER_WINDY: target = 0.75
		WEATHER_FOG: target = 0.04
		WEATHER_LIGHT_RAIN: target = 0.3
		WEATHER_RAIN: target = 0.5
		WEATHER_STORM: target = 2.0
		WEATHER_EVENT: target = 0.0
	# The wind rising before the storm: still at first (the calm before it), then in gusts.
	var b := storm_build if _weather_state != WEATHER_STORM and _weather_state != WEATHER_EVENT else 0.0
	if b > 0.0:
		target = lerpf(minf(target, 0.08), 1.05, smoothstep(0.3, 1.0, b))
	_wind_base = move_toward(_wind_base, target, delta * 0.25)
	# The gusts.
	var g: Array = GUSTS.get(_weather_state, [])
	if b > 0.3:
		var gs: Array = GUSTS[WEATHER_STORM]
		var k := smoothstep(0.3, 1.0, b)
		g = [lerpf(float(g[0]) if not g.is_empty() else 12.0, float(gs[0]), k), lerpf(float(g[1]) if not g.is_empty() else 24.0, float(gs[1]), k),
			lerpf(float(g[2]) if not g.is_empty() else 0.2, float(gs[2]), k), lerpf(float(g[3]) if not g.is_empty() else 0.4, float(gs[3]), k),
			lerpf(float(g[4]) if not g.is_empty() else 0.3, float(gs[4]), k)]
	if _gust_t >= 0.0:
		_gust_t += delta
		if _gust_t >= _gust_len:
			_gust_t = -1.0
	elif not g.is_empty():
		_gust_wait -= delta
		if _gust_wait <= 0.0:
			_gust_t = 0.0
			_gust_len = randf_range(2.5, 6.0)
			_gust_peak = randf_range(float(g[2]), float(g[3]))
			_gust_twist = randf_range(-0.35, 0.35)
			_gust_wait = randf_range(float(g[0]), float(g[1]))
	var env := 0.0
	if _gust_t >= 0.0:
		# Up in a quarter of it, then dying away slower than it came.
		var u := _gust_t / _gust_len
		env = smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.45, 1.0, u))
	wind_gust = env * _gust_peak
	var gain := float(g[4]) if not g.is_empty() else 0.0
	_wind_now = _wind_base + wind_gust * gain
	var dir := Vector2(0.94, 0.34).rotated(sin(_sky_anim_time * 0.05) * 0.35 + _gust_twist * wind_gust).normalized()
	wind_dir = dir
	RenderingServer.global_shader_parameter_set("wind_phase", _wind_clock.advance(delta, _wind_now))
	RenderingServer.global_shader_parameter_set("wind_strength", _wind_now)
	RenderingServer.global_shader_parameter_set("wind_dir", dir)


## The storm's push on a warden out in it, 0..1: the gusts of a storm, and of the wind before
## it as it builds (player_controller shakes the view with it, outdoors, under Options' bob).
func buffet() -> float:
	if _weather_state == WEATHER_STORM:
		return clampf(0.3 + wind_gust * 0.7, 0.0, 1.0)
	if storm_build > 0.5 and _weather_state != WEATHER_EVENT:
		return wind_gust * smoothstep(0.5, 1.0, storm_build) * 0.5
	if _weather_state == WEATHER_WINDY:
		return wind_gust * 0.25
	return 0.0


func update_frame(delta: float) -> void:
	_update_wind(delta)
	if _weather_blend_t < 1.0:
		_weather_blend_t = minf(1.0, _weather_blend_t + maxf(delta, 0.0) / WEATHER_BLEND_SECONDS)
	# The time's light and the weather's over the camp, LIGHT_HZ times a second: the clock goes
	# a minute and a quarter a second and a change of weather blends over 70 s, so a twentieth
	# of a second is nothing to see; every frame it was half a millisecond of each (2. 12.).
	# A lightning flash is its own (update_weather_runtime).
	_light_wait -= delta
	if _light_wait <= 0.0:
		_light_wait = 1.0 / LIGHT_HZ
		apply_time_from_clock(false)
	update_sky_runtime(delta)
	update_celestial_bodies()
	update_weather_runtime(delta)
	_update_bolt(delta)


## Weather vizuální overlay (fog, sky darkening, grain, sun mult).
## Volat z main po cache_base_weather_values().
func apply_weather_profile(force_sky_snap: bool = false, base_profile: Dictionary = {}) -> void:
	var env = _world_env.environment
	if env == null:
		return
	_apply_weather_skybox(force_sky_snap)
	set_cloud_targets_from_weather()

	# Into the night and out of it by degrees: as a switch the whole picture jumped in one frame
	# (a clear evening's light fell by two fifths at 19:30, and in the rain the fog's colour
	# went over with it).
	var night_k := _weather_night_k()
	var dusk_k := _weather_dusk_k() * (1.0 - night_k)
	var night: bool = night_k >= 0.5
	var target := _weather_params(_weather_state, false)
	if night_k > 0.0:
		target = _lerp_weather_params(target, _weather_params(_weather_state, true), night_k)
	if force_sky_snap or _weather_blend_from.is_empty():
		_weather_blend_t = 1.0
	var w := target
	if _weather_blend_t < 1.0:
		w = _lerp_weather_params(_weather_blend_from, target, smoothstep(0.0, 1.0, _weather_blend_t))
	if storm_build > 0.0 and _weather_state != WEATHER_STORM and _weather_state != WEATHER_EVENT:
		w = _lerp_weather_params(w, _lerp_weather_params(_pre_storm_params(w, false), _pre_storm_params(w, true), night_k), smoothstep(0.0, 1.0, storm_build))
	_weather_blend_now = w

	var fog_enabled: bool = _base_fog_enabled or float(w["fog_mix"]) > 0.001
	var fog_density: float = lerpf(_base_fog_density, maxf(_base_fog_density, float(w["fog_density"])), float(w["fog_mix"]))
	var fog_sky_affect: float = lerpf(_base_fog_sky_affect, maxf(_base_fog_sky_affect, float(w["fog_sky_affect"])), float(w["fog_mix"]))
	fog_sky_affect = lerpf(fog_sky_affect, minf(fog_sky_affect, float(w["night_sky_affect_cap"])), night_k)
	var fog_color: Color = _base_fog_light_color.lerp(w["fog_color"], float(w["fog_mix"]))
	var sun_multiplier: float = float(w["sun"])
	var ambient_multiplier: float = float(w["ambient"])
	var sky_desaturation: float = float(w["desat"])
	var sky_darkening: float = float(w["dark"])
	var grain_boost: float = float(w["grain"])
	var vignette_boost: float = float(w["vignette"])

	ambient_multiplier *= lerpf(1.0, 0.88, dusk_k)
	sky_darkening = min(0.92, sky_darkening + 0.08 * dusk_k)

	var flash = _storm_flash_strength if _weather_state == WEATHER_STORM else 0.0
	if base_profile.is_empty():
		base_profile = sample_time_profile(_time_of_day_hours)
	var sky_color: Color = base_profile["sky_color"]
	var sky_luma = (sky_color.r * 0.2126) + (sky_color.g * 0.7152) + (sky_color.b * 0.0722)
	var sky_gray = Color(sky_luma, sky_luma, sky_luma, sky_color.a)
	var weather_sky = sky_color.lerp(sky_gray, clampf(sky_desaturation, 0.0, 1.0))
	var dark_target = Color(0.06, 0.07, 0.09, sky_color.a).lerp(Color(0.035, 0.042, 0.060, sky_color.a), night_k)
	weather_sky = weather_sky.lerp(dark_target, clampf(sky_darkening, 0.0, 0.999))
	weather_sky = weather_sky.lerp(w["tint"], float(w["tint_mix"]))
	env.background_color = weather_sky
	var ambient_col: Color = base_profile["ambient_color"]
	var ambient_luma = (ambient_col.r * 0.2126) + (ambient_col.g * 0.7152) + (ambient_col.b * 0.0722)
	var ambient_gray = Color(ambient_luma, ambient_luma, ambient_luma, ambient_col.a)
	env.ambient_light_color = ambient_col.lerp(ambient_gray, clampf(sky_desaturation * 0.75 + float(w["shade_grey"]), 0.0, 1.0)).lerp(w["tint"], float(w["tint_mix"]) * 0.5)
	env.fog_enabled = fog_enabled
	env.fog_density = fog_density + fog_boost + walk_fog_boost
	env.fog_sky_affect = fog_sky_affect
	env.fog_light_color = fog_color.lerp(Color(0.90, 0.92, 1.0), flash * 0.85)
	_sun.light_energy = (_base_sun_energy * sun_multiplier) + (0.9 * flash)
	env.ambient_light_energy = (_base_ambient_energy * ambient_multiplier) + (0.35 * flash)
	if _psx_post_mat != null:
		_psx_post_mat.set_shader_parameter("vhs_grain_strength", _base_vhs_grain_strength + grain_boost + (0.003 * flash))
		_psx_post_mat.set_shader_parameter("horror_vignette_strength", _base_horror_vignette_strength + vignette_boost + (0.03 * flash))


## How far into the night's overlay the hour is, 0 to 1: full by the time the sky is half way
## through its own fade (eased, so the end of the ramp shows no corner).
func _weather_night_k() -> float:
	return smoothstep(0.0, 1.0, minf(1.0, _night_overlay_factor(_season_hour(_time_of_day_hours)) * 2.0))


func _weather_dusk_k() -> float:
	return smoothstep(DUSK_SKY_FADE_START_HOUR, DUSK_SKY_FADE_START_HOUR + 0.4, _season_hour(_time_of_day_hours))


## 0 by day, 1 once the sun is low and strong (the golden hour on).
func _low_sun_k() -> float:
	return smoothstep(15.0, GOLDEN_FULL_HOUR, _season_hour(_time_of_day_hours))


func _weather_evening_k() -> float:
	return smoothstep(EVENING_SKY_FADE_START_HOUR, EVENING_SKY_FADE_START_HOUR + 0.5, _season_hour(_time_of_day_hours))


## Overlay parameters for one weather state. `fog_mix` 0 keeps the time-of-day fog,
## 1 uses this weather's fog. Night variants darken and keep fog off the night sky.
func _weather_params(state: int, night: bool) -> Dictionary:
	var p := {
		"fog_mix": 0.0, "fog_density": 0.0, "fog_sky_affect": 0.0, "fog_color": _base_fog_light_color,
		"sun": 1.0, "ambient": 1.0, "desat": 0.0, "dark": 0.0, "grain": 0.0, "vignette": 0.0,
		"tint": Color(0, 0, 0, 1), "tint_mix": 0.0, "night_sky_affect_cap": 0.14, "shade_grey": 0.0,
	}
	match state:
		WEATHER_WINDY:
			p.merge({"fog_mix": 1.0, "fog_density": 0.0065, "fog_sky_affect": 0.12, "fog_color": _weather_fog_color(0.16),
				"sun": 0.90, "ambient": 0.88, "desat": 0.14, "dark": 0.10, "grain": 0.0007}, true)
		WEATHER_FOG:
			p.merge({"fog_mix": 1.0, "fog_density": 0.016, "fog_sky_affect": 0.28, "fog_color": _weather_fog_color(0.54),
				"sun": 0.70, "ambient": 0.84, "desat": 0.34, "dark": 0.22, "grain": 0.0012}, true)
		WEATHER_LIGHT_RAIN:
			p.merge({"fog_mix": 1.0, "fog_density": 0.015, "fog_sky_affect": 0.22, "fog_color": _weather_fog_color(0.68),
				"sun": 0.56, "ambient": 0.72, "desat": 0.46, "dark": 0.34, "grain": 0.0023}, true)
		WEATHER_RAIN:
			p.merge({"fog_mix": 1.0, "fog_density": 0.026, "fog_sky_affect": 0.32, "fog_color": _weather_fog_color(0.84),
				"sun": 0.34, "ambient": 0.54, "desat": 0.68, "dark": 0.56, "grain": 0.0054, "vignette": 0.015}, true)
		WEATHER_STORM:
			p.merge({"fog_mix": 1.0, "fog_density": 0.036, "fog_sky_affect": 0.40, "fog_color": _weather_fog_color(0.93),
				"sun": 0.18, "ambient": 0.34, "desat": 0.88, "dark": 0.72, "grain": 0.0076, "vignette": 0.055}, true)
		WEATHER_EVENT:
			# The anomaly: a low red haze that has no business being there.
			p.merge({"fog_mix": 1.0, "fog_density": 0.022, "fog_sky_affect": 0.30, "fog_color": Color(0.42, 0.07, 0.05),
				"sun": 0.45, "ambient": 0.60, "desat": 0.55, "dark": 0.40, "grain": 0.0060, "vignette": 0.05,
				"tint": Color(0.36, 0.04, 0.03, 1.0), "tint_mix": 0.42, "night_sky_affect_cap": 0.24}, true)
	# The late grey days: a clear day's crisp shadows under a leaden sky.
	var lid := _late_grey_day() and state in [WEATHER_CLEAR, WEATHER_WINDY]
	if lid:
		p["sun"] = float(p["sun"]) * 0.5
		p["ambient"] = float(p["ambient"]) * 0.92
		# No gold in the haze when there is none in the sky.
		p["fog_mix"] = 1.0
		p["fog_density"] = maxf(float(p["fog_density"]), _base_fog_density)
		p["fog_sky_affect"] = maxf(float(p["fog_sky_affect"]), _base_fog_sky_affect)
		p["fog_color"] = _base_fog_light_color.lerp(LID_HAZE * _base_fog_light_color.get_luminance(), 0.75)
	# The evening's low sun is the strongest light of the day: behind cloud almost none of
	# it comes through (red bars lay across the path in the pouring rain).
	if lid or LOW_SUN_SHUT.has(state):
		p["sun"] = float(p["sun"]) * lerpf(1.0, 0.45 if lid else float(LOW_SUN_SHUT[state]), _low_sun_k())
	# Snow takes the shade's and the haze's colour whole: under a shut sky the evening's
	# violet lay on it as a flat bright blue, and the rose haze turned the white woods pink.
	if state in [WEATHER_LIGHT_RAIN, WEATHER_RAIN, WEATHER_STORM] and Season.precip_is_snow(season_day, _time_of_day_hours):
		var haze: Color = p["fog_color"]
		p["fog_color"] = haze.lerp(LID_HAZE * haze.get_luminance(), 0.85 * _low_sun_k())
		p["shade_grey"] = SNOW_SHADE_GREY * _low_sun_k()
	if night:
		p["sun"] = float(p["sun"]) * 0.58
		p["ambient"] = float(p["ambient"]) * 0.52
		p["dark"] = minf(0.94, float(p["dark"]) + 0.18)
		p["desat"] = minf(1.0, float(p["desat"]) + 0.10)
		match state:
			WEATHER_LIGHT_RAIN:
				p["ambient"] = float(p["ambient"]) * 0.90
				p["dark"] = minf(0.95, float(p["dark"]) + 0.06)
				p["night_sky_affect_cap"] = 0.12
			WEATHER_RAIN:
				p["ambient"] = float(p["ambient"]) * 0.82
				p["sun"] = float(p["sun"]) * 0.88
				p["dark"] = minf(0.96, float(p["dark"]) + 0.10)
				p["night_sky_affect_cap"] = 0.11
			WEATHER_STORM:
				p["ambient"] = float(p["ambient"]) * 0.74
				p["sun"] = float(p["sun"]) * 0.78
				p["dark"] = minf(0.97, float(p["dark"]) + 0.14)
				p["fog_density"] = maxf(float(p["fog_density"]), 0.042)
				p["night_sky_affect_cap"] = 0.10
				p["vignette"] = float(p["vignette"]) + 0.06
	return p


## The hour before the storm, from what the weather is now: the light heavy and dull with
## a sick yellow in it, a damp haze over the land, the sky darker than the rain's.
func _pre_storm_params(w: Dictionary, night: bool) -> Dictionary:
	var p := w.duplicate()
	p["fog_mix"] = 1.0
	p["fog_density"] = maxf(float(w["fog_density"]), 0.014)
	p["fog_sky_affect"] = maxf(float(w["fog_sky_affect"]), 0.26)
	p["fog_color"] = (w["fog_color"] as Color).lerp(Color(0.40, 0.39, 0.33), 0.6)
	p["sun"] = minf(float(w["sun"]), 0.40 * (0.6 if night else 1.0))
	p["ambient"] = minf(float(w["ambient"]), 0.58 * (0.6 if night else 1.0))
	p["desat"] = maxf(float(w["desat"]), 0.42)
	p["dark"] = maxf(float(w["dark"]), 0.62 if not night else 0.85)
	p["grain"] = maxf(float(w["grain"]), 0.004)
	p["vignette"] = maxf(float(w["vignette"]), 0.03)
	p["tint"] = Color(0.36, 0.35, 0.18, 1.0)
	p["tint_mix"] = maxf(float(w["tint_mix"]), 0.0 if night else 0.14)
	return p


func _lerp_weather_params(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key in b.keys():
		var bv = b[key]
		var av = a.get(key, bv)
		if bv is Color:
			out[key] = (av as Color).lerp(bv, t)
		else:
			out[key] = lerpf(float(av), float(bv), t)
	return out


func set_cloud_targets_from_weather() -> void:
	match _weather_state:
		WEATHER_WINDY:
			_cloud_density_target = 0.52; _cloud_alpha_target = 0.40; _cloud_speed_target = 0.64
		WEATHER_FOG:
			_cloud_density_target = 0.56; _cloud_alpha_target = 0.48; _cloud_speed_target = 0.14
		WEATHER_LIGHT_RAIN:
			_cloud_density_target = 0.66; _cloud_alpha_target = 0.50; _cloud_speed_target = 0.34
		WEATHER_RAIN:
			_cloud_density_target = 0.94; _cloud_alpha_target = 0.72; _cloud_speed_target = 0.60
		WEATHER_STORM:
			_cloud_density_target = 1.00; _cloud_alpha_target = 0.86; _cloud_speed_target = 0.82
		_:
			_cloud_density_target = 0.20; _cloud_alpha_target = 0.22; _cloud_speed_target = 0.22
	# The storm's cloud coming over before it breaks.
	if storm_build > 0.0 and _weather_state != WEATHER_STORM:
		var b := smoothstep(0.0, 0.85, storm_build)
		_cloud_density_target = lerpf(_cloud_density_target, 1.0, b)
		_cloud_alpha_target = lerpf(_cloud_alpha_target, 0.86, b)
		_cloud_speed_target = lerpf(_cloud_speed_target, 0.82, b)


## Vrací faktor 0..1 jak moc je vidět denní světlo (pro interiory).
func compute_daylight_factor() -> float:
	var sun_height_factor = clampf((_sun_direction_to_source.y + 0.08) / 1.08, 0.0, 1.0)
	var sun_energy_factor = clampf(_sun.light_energy / 1.70, 0.0, 1.0)
	var weather_factor = 1.0
	match _weather_state:
		WEATHER_WINDY: weather_factor = 0.92
		WEATHER_FOG: weather_factor = 0.82
		WEATHER_LIGHT_RAIN: weather_factor = 0.72
		WEATHER_RAIN: weather_factor = 0.58
		WEATHER_STORM: weather_factor = 0.40
		_: weather_factor = 1.0
	return clampf(((sun_height_factor * 0.70) + (sun_energy_factor * 0.30)) * weather_factor, 0.0, 1.0)


## Aplikuje time profile na environment, sun a PSX post materiál.
## Přesunuto z main._apply_time_from_clock(). Volat po update_state().
func apply_time_from_clock(force_sky_snap: bool = false) -> void:
	if _world_env == null:
		return
	var env = _world_env.environment
	if env == null:
		return
	var profile = sample_time_profile(_time_of_day_hours)
	if profile.is_empty():
		return
	var sky_color: Color = profile["sky_color"]
	var ambient_color: Color = profile["ambient_color"]
	var ambient_energy: float = profile["ambient_energy"]
	var fog_color: Color = profile["fog_color"]
	var fog_density: float = profile["fog_density"]
	var fog_sky_affect: float = profile["fog_sky_affect"]
	var sun_color: Color = profile["sun_color"]
	var sun_energy: float = profile["sun_energy"]
	var night_factor: float = profile["night_factor"]
	var retro_tint: Vector3 = profile["retro_tint"]
	var retro_tint_strength: float = profile["retro_tint_strength"]
	var grain_strength: float = profile["grain_strength"]
	var dither_strength: float = profile["dither_strength"]
	var barrel_distortion: float = profile["barrel_distortion"]
	env.background_color = sky_color
	env.ambient_light_color = ambient_color
	env.ambient_light_energy = ambient_energy
	env.fog_enabled = fog_density > 0.0001
	env.fog_light_color = fog_color
	env.fog_density = fog_density # The weather pass adds each local fog boost once.
	env.fog_sky_affect = fog_sky_affect
	env.fog_sun_scatter = profile["fog_sun_scatter"]
	if _sun != null:
		# The sun turns in steps of SUN_STEP_HOURS: turned a little every frame, every
		# shadow in the camp crawled (playtest 18. 10.: "the shadows jiggle a lot").
		# (By the sky's clock, the disc's: in October the disc had set an hour before its light.)
		var h := _season_hour(_time_of_day_hours)
		var sun_hour := floorf(h / SUN_STEP_HOURS) * SUN_STEP_HOURS
		var sun_source_dir = direction_to_source_from_hour(sun_hour)
		if sun_source_dir.y > 0.0 and sun_source_dir.y < SUN_LIGHT_MIN_HEIGHT:
			sun_source_dir = Vector3(signf(sun_source_dir.x) * sqrt(1.0 - SUN_LIGHT_MIN_HEIGHT * SUN_LIGHT_MIN_HEIGHT), SUN_LIGHT_MIN_HEIGHT, 0.0)
		var light_forward = -sun_source_dir
		var look_up = Vector3.UP
		if abs(light_forward.dot(look_up)) > 0.98:
			look_up = Vector3.FORWARD
		_sun.look_at(_sun.global_position + light_forward, look_up)
		# Set is set (the user 5. 11.: "about 18:50 the paths began flashing red"): it went on
		# in deep red from under the world till 19:20, along every path and stalk, the shadow
		# map's noise on all of them, more of it at each step of the sun.
		var above := smoothstep(0.0, SUN_FULL_HEIGHT, _sun_direction_to_source.y)
		_sun.light_energy = sun_energy * above
		_sun.light_color = sun_color
		var shadows_time_window = _is_hour_in_window(h, DAY_SKY_FADE_START_HOUR, NIGHT_SKY_FADE_START_HOUR)
		_sun.shadow_enabled = shadows_time_window and above > 0.0
	if _psx_post_mat != null:
		_psx_post_mat.set_shader_parameter("night_factor", night_factor)
		_psx_post_mat.set_shader_parameter("virtual_height", lerpf(132.0, 164.0, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("pixel_size", 1.0)
		_psx_post_mat.set_shader_parameter("color_steps", lerpf(3.2, 4.4, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("dither_strength", dither_strength * 1.45)
		_psx_post_mat.set_shader_parameter("scanline_strength", lerpf(0.075, 0.055, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("vhs_jitter_strength", lerpf(0.085, 0.050, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("vhs_grain_strength", (grain_strength * GLOBAL_POST_GRAIN_MULTIPLIER) + 0.004)
		_psx_post_mat.set_shader_parameter("vignette_strength", lerpf(0.11, 0.065, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("upscale_softness", lerpf(0.04, 0.02, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("contrast_strength", lerpf(0.88, 0.93, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("retro_tint", retro_tint)
		_psx_post_mat.set_shader_parameter("retro_tint_strength", retro_tint_strength)
		_psx_post_mat.set_shader_parameter("night_black_lift", lerpf(0.006, 0.0, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("texel_space_quantize", lerpf(0.70, 0.54, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("ordered_dither_strength", lerpf(0.080, 0.060, 1.0 - night_factor))
		_psx_post_mat.set_shader_parameter("dot_matrix_strength", 0.0)
		_psx_post_mat.set_shader_parameter("horror_vignette_strength", 0.02 + (night_factor * 0.06))
		_psx_post_mat.set_shader_parameter("barrel_distortion", barrel_distortion * GLOBAL_POST_BARREL_MULTIPLIER)
	cache_base_weather_values()
	apply_weather_profile(force_sky_snap, profile)


## The clock as the light sees it: as the autumn goes on the evening comes earlier and
## the morning later (Season.evening_earlier / morning_later), so 17:30 in October looks
## like 18:40 in September. Monotonic, back on the real hour by midnight and noon.
func _season_hour(hour: float) -> float:
	var h := _normalized_hour(hour)
	var eve := Season.evening_earlier(season_day)
	var morn := Season.morning_later(season_day)
	var k_eve := 0.0
	if h >= 12.0 and h < 17.0:
		k_eve = (h - 12.0) / 5.0
	elif h >= 17.0 and h < 22.0:
		k_eve = 1.0
	elif h >= 22.0:
		k_eve = 1.0 - (h - 22.0) / 2.0
	var k_morn := 0.0
	if h >= 3.0 and h < 7.0:
		k_morn = (h - 3.0) / 4.0
	elif h >= 7.0 and h < 11.0:
		k_morn = 1.0 - (h - 7.0) / 4.0
	return _normalized_hour(h + eve * k_eve - morn * k_morn)


## Fixed light at each time of day. Build these once per world. Weather and
## the season modify only the sampled result, never these reference values.
var _night_profile = _make_time_profile(
	Color(0.090, 0.110, 0.170),
	# Enough sky in the haze to separate tree lines. Near ground still needs a torch.
	Color(0.18, 0.26, 0.46),
	0.86,
	Color(0.14, 0.23, 0.46),
	0.0120,
	0.22,
	Color(0.44, 0.50, 0.62),
	0.12,
	0.74,
	Vector3(0.78, 0.84, 0.96),
	0.12,
	0.0102,
	0.058,
	0.074
)

var _dawn_profile = _make_time_profile(
	Color(0.52, 0.62, 0.70),
	# The east glows before the disc clears the pines. The sky already
	# lights the path in front of you, the hollows still hold the mist.
	Color(0.63, 0.68, 0.80),
	1.15,
	Color(0.76, 0.73, 0.80),
	0.0114,
	0.22,
	Color(1.0, 0.74, 0.48),
	1.15,
	0.36,
	Vector3(0.94, 0.91, 0.85),
	0.10,
	0.0096,
	0.050,
	0.072
)

var _hot_day_profile = _make_time_profile(
	Color(0.54, 0.79, 0.95),
	# Sky light in the shade, warmer direct light on the boards and grass.
	Color(0.75, 0.81, 0.87),
	2.12,
	Color(0.82, 0.87, 0.92),
	0.0026,
	0.05,
	Color(1.0, 0.96, 0.82),
	3.10,
	0.03,
	Vector3(1.0, 0.98, 0.90),
	0.02,
	0.0050,
	0.034,
	0.054
)

# The golden hour (17:00-17:45): a low, strong, golden sun against the blue shade, long
# shadows over the meadow, the haze gold toward the sun.
var _late_day_profile = _make_time_profile(
	Color(0.78, 0.70, 0.52),
	Color(0.52, 0.60, 0.80),
	1.24,
	Color(0.98, 0.76, 0.50),
	0.0056,
	0.06,
	Color(1.0, 0.80, 0.45),
	3.7,
	0.10,
	Vector3(1.0, 0.93, 0.76),
	0.06,
	0.0064,
	0.040,
	0.062,
	0.20
)

# The sunset (18:15): the sun's last light in long red bars across the camp, the shade
# violet from the sky, the haze rose and burning where the sun goes down.
var _evening_profile = _make_time_profile(
	Color(0.94, 0.44, 0.22),
	Color(0.42, 0.33, 0.69),
	1.30,
	Color(0.74, 0.30, 0.38),
	0.0088,
	# Over the sky only a little (it washed the red salmon: the user 20. 10.).
	0.05,
	Color(1.0, 0.38, 0.14),
	4.4,
	0.34,
	Vector3(1.0, 0.86, 0.80),
	0.08,
	0.0082,
	0.048,
	0.071,
	0.20
)

# The blue hour (19:00): the camp violet and blue, tree line behind tree line in the haze,
# the last red only low in the west's sky.
var _dusk_profile = _make_time_profile(
	Color(0.16, 0.18, 0.40),
	# Indirect blue light from the open sky, even with the sun below the trees.
	Color(0.30, 0.30, 0.66),
	1.16,
	Color(0.36, 0.20, 0.52),
	0.0125,
	0.06,
	Color(0.90, 0.30, 0.22),
	0.08,
	0.52,
	Vector3(0.82, 0.85, 1.0),
	0.12,
	0.0108,
	0.058,
	0.078
)

var _pre_dawn := _lerp_time_profile(_night_profile, _dawn_profile, PRE_DAWN)


func sample_time_profile(hour: float) -> Dictionary:
	var real_h := _normalized_hour(hour)
	var h = _season_hour(hour)

	# The ground comes up with the dawn sky (24. 11., the environment pass: at 6:15 the sky was
	# pink and the camp under it black as midnight): from the dawn sky's first light the night
	# eases toward the dawn's, PRE_DAWN of the way by the day's fade, then on as before.
	var profile = _night_profile
	if h < DAWN_SKY_START_HOUR:
		profile = _night_profile
	elif h < DAY_SKY_FADE_START_HOUR:
		profile = _lerp_time_profile(_night_profile, _pre_dawn, smoothstep(DAWN_SKY_START_HOUR, DAY_SKY_FADE_START_HOUR, h))
	elif h < DAY_SKY_FADE_END_HOUR:
		var t_day = (h - DAY_SKY_FADE_START_HOUR) / SKY_PHASE_BLEND_HOURS
		profile = _lerp_time_profile(_pre_dawn, _dawn_profile, t_day)
	elif h < 10.5:
		var t_morning = (h - DAY_SKY_FADE_END_HOUR) / max(10.5 - DAY_SKY_FADE_END_HOUR, 0.001)
		profile = _lerp_time_profile(_dawn_profile, _hot_day_profile, t_morning)
	elif h < GOLDEN_FULL_HOUR:
		# Late: most of the gold in the last hour (straight, the woods stood brown in gold
		# haze under a blue sky at four).
		var t_day_heat = (h - 10.5) / (GOLDEN_FULL_HOUR - 10.5)
		profile = _lerp_time_profile(_hot_day_profile, _late_day_profile, t_day_heat * t_day_heat * t_day_heat)
	elif h < EVENING_SKY_FADE_START_HOUR:
		# Keep late-day stable until evening transition start.
		# Avoids a visible brightness reset exactly at EVENING_SKY_FADE_START_HOUR.
		profile = _late_day_profile
	elif h < (EVENING_MID_HOUR + SKY_PHASE_HALF_BLEND_HOURS):
		var t_evening = (h - EVENING_SKY_FADE_START_HOUR) / SKY_PHASE_BLEND_HOURS
		profile = _lerp_time_profile(_late_day_profile, _evening_profile, t_evening)
	elif h < DUSK_SKY_FADE_START_HOUR:
		profile = _evening_profile
	elif h < (DUSK_MID_HOUR + SKY_PHASE_HALF_BLEND_HOURS):
		var t_dusk = (h - DUSK_SKY_FADE_START_HOUR) / SKY_PHASE_BLEND_HOURS
		profile = _lerp_time_profile(_evening_profile, _dusk_profile, t_dusk)
	elif h < NIGHT_SKY_FADE_START_HOUR:
		profile = _dusk_profile
	elif h < NIGHT_SKY_FADE_END_HOUR:
		var t_night = (h - NIGHT_SKY_FADE_START_HOUR) / max(NIGHT_SKY_FADE_END_HOUR - NIGHT_SKY_FADE_START_HOUR, 0.001)
		profile = _lerp_time_profile(_dusk_profile, _night_profile, t_night)
	else:
		profile = _night_profile

	var sky_color: Color = profile["sky_color"]
	var ambient_color: Color = profile["ambient_color"]
	var ambient_energy: float = profile["ambient_energy"]
	var fog_color: Color = profile["fog_color"]
	var fog_density: float = profile["fog_density"]
	var fog_sky_affect: float = profile["fog_sky_affect"]
	var sun_color: Color = profile["sun_color"]
	var sun_energy: float = profile["sun_energy"]
	var night_factor: float = profile["night_factor"]
	var retro_tint: Vector3 = profile["retro_tint"]
	var retro_tint_strength: float = profile["retro_tint_strength"]
	var grain_strength: float = profile["grain_strength"]
	var dither_strength: float = profile["dither_strength"]
	var barrel_distortion: float = profile["barrel_distortion"]

	sky_color = _scale_color_rgb(sky_color, GLOBAL_WORLD_COLOR_DARKEN)
	ambient_color = _scale_color_rgb(ambient_color, GLOBAL_WORLD_COLOR_DARKEN)
	fog_color = _scale_color_rgb(fog_color, GLOBAL_WORLD_COLOR_DARKEN)
	sun_color = _scale_color_rgb(sun_color, GLOBAL_WORLD_COLOR_DARKEN)
	ambient_energy *= GLOBAL_WORLD_ENERGY_DARKEN
	sun_energy *= GLOBAL_WORLD_ENERGY_DARKEN
	night_factor = clampf(night_factor + GLOBAL_WORLD_NIGHT_FACTOR_BOOST, 0.0, 1.0)
	retro_tint_strength = clampf(retro_tint_strength + GLOBAL_WORLD_RETRO_TINT_BOOST, 0.0, 0.30)

	# The end of summer: long gold afternoons. October: greyer, thinner sun.
	var gold := Season.golden(season_day) * clampf(1.0 - absf(real_h - 18.0) / 2.5, 0.0, 1.0)
	if gold > 0.0:
		sun_color = sun_color.lerp(Color(sun_color.r * 1.10, sun_color.g * 0.86, sun_color.b * 0.55), gold * 0.7)
		sun_energy *= 1.0 + 0.22 * gold
		sky_color = sky_color.lerp(Color(1.0, 0.80, 0.46), gold * 0.3)
		ambient_color = ambient_color.lerp(Color(0.78, 0.63, 0.58), gold * 0.14)
	var grey := clampf((Season.progress(season_day) - 0.45) / 0.55, 0.0, 1.0)
	if grey > 0.0:
		var sl := sky_color.r * 0.3 + sky_color.g * 0.59 + sky_color.b * 0.11
		sky_color = sky_color.lerp(Color(sl, sl, sl * 1.04), 0.35 * grey)
		sun_energy *= 1.0 - 0.22 * grey
		ambient_color = ambient_color.lerp(Color(0.62, 0.66, 0.72), 0.2 * grey)

	var night_overlay = _night_overlay_factor(h)
	if night_overlay > 0.0001:
		sky_color = _scale_color_rgb(sky_color, lerpf(1.0, GLOBAL_NIGHT_COLOR_DARKEN, night_overlay))
		ambient_color = _scale_color_rgb(ambient_color, lerpf(1.0, GLOBAL_NIGHT_AMBIENT_COLOR_DARKEN, night_overlay))
		fog_color = _scale_color_rgb(fog_color, lerpf(1.0, GLOBAL_NIGHT_FOG_COLOR_DARKEN, night_overlay))
		sun_color = _scale_color_rgb(sun_color, lerpf(1.0, GLOBAL_NIGHT_SUN_COLOR_DARKEN, night_overlay))
		ambient_energy *= lerpf(1.0, GLOBAL_NIGHT_AMBIENT_ENERGY_DARKEN, night_overlay)
		sun_energy *= lerpf(1.0, GLOBAL_NIGHT_SUN_ENERGY_DARKEN, night_overlay)
		night_factor = clampf(night_factor + (GLOBAL_NIGHT_FACTOR_EXTRA * night_overlay), 0.0, 1.0)
		retro_tint_strength = clampf(retro_tint_strength + (0.06 * night_overlay), 0.0, 0.36)

	return _make_time_profile(
		sky_color,
		ambient_color,
		ambient_energy,
		fog_color,
		fog_density,
		fog_sky_affect,
		sun_color,
		sun_energy,
		night_factor,
		retro_tint,
		retro_tint_strength,
		grain_strength,
		dither_strength,
		barrel_distortion,
		profile["fog_sun_scatter"]
	)


func _make_time_profile(
	sky_color: Color,
	ambient_color: Color,
	ambient_energy: float,
	fog_color: Color,
	fog_density: float,
	fog_sky_affect: float,
	sun_color: Color,
	sun_energy: float,
	night_factor: float,
	retro_tint: Vector3,
	retro_tint_strength: float,
	grain_strength: float,
	dither_strength: float,
	barrel_distortion: float,
	# How much of the sun's own colour the haze takes toward it.
	fog_sun_scatter: float = 0.0
) -> Dictionary:
	return {
		"sky_color": sky_color,
		"ambient_color": ambient_color,
		"ambient_energy": ambient_energy,
		"fog_color": fog_color,
		"fog_density": fog_density,
		"fog_sky_affect": fog_sky_affect,
		"sun_color": sun_color,
		"sun_energy": sun_energy,
		"night_factor": night_factor,
		"retro_tint": retro_tint,
		"retro_tint_strength": retro_tint_strength,
		"grain_strength": grain_strength,
		"dither_strength": dither_strength,
		"barrel_distortion": barrel_distortion,
		"fog_sun_scatter": fog_sun_scatter,
	}


func _lerp_time_profile(from_profile: Dictionary, to_profile: Dictionary, t: float) -> Dictionary:
	var blend = clampf(t, 0.0, 1.0)
	var from_sky: Color = from_profile["sky_color"]
	var to_sky: Color = to_profile["sky_color"]
	var from_ambient: Color = from_profile["ambient_color"]
	var to_ambient: Color = to_profile["ambient_color"]
	var from_fog: Color = from_profile["fog_color"]
	var to_fog: Color = to_profile["fog_color"]
	var from_sun: Color = from_profile["sun_color"]
	var to_sun: Color = to_profile["sun_color"]
	var from_tint: Vector3 = from_profile["retro_tint"]
	var to_tint: Vector3 = to_profile["retro_tint"]
	return _make_time_profile(
		from_sky.lerp(to_sky, blend),
		from_ambient.lerp(to_ambient, blend),
		lerpf(float(from_profile["ambient_energy"]), float(to_profile["ambient_energy"]), blend),
		from_fog.lerp(to_fog, blend),
		lerpf(float(from_profile["fog_density"]), float(to_profile["fog_density"]), blend),
		lerpf(float(from_profile["fog_sky_affect"]), float(to_profile["fog_sky_affect"]), blend),
		from_sun.lerp(to_sun, blend),
		lerpf(float(from_profile["sun_energy"]), float(to_profile["sun_energy"]), blend),
		lerpf(float(from_profile["night_factor"]), float(to_profile["night_factor"]), blend),
		from_tint.lerp(to_tint, blend),
		lerpf(float(from_profile["retro_tint_strength"]), float(to_profile["retro_tint_strength"]), blend),
		lerpf(float(from_profile["grain_strength"]), float(to_profile["grain_strength"]), blend),
		lerpf(float(from_profile["dither_strength"]), float(to_profile["dither_strength"]), blend),
		lerpf(float(from_profile["barrel_distortion"]), float(to_profile["barrel_distortion"]), blend),
		lerpf(float(from_profile["fog_sun_scatter"]), float(to_profile["fog_sun_scatter"]), blend)
	)


## Public utility — main volá pro positioning sun DirectionalLight3D.
func direction_to_source_from_hour(hour: float) -> Vector3:
	var h = _normalized_hour(hour)
	var center = _get_celestial_map_center_world()
	var half_span = _get_celestial_path_half_span()
	var max_altitude = half_span * 0.92
	# Map and compass: east is +X. Use the same arc for the disc and the shadows.
	var source_pos = Vector3(center.x + half_span, 0.0, center.z)

	if _is_hour_in_window(h, SUNRISE_HOUR, SUNSET_HOUR):
		var day_mid = (SUNRISE_HOUR + SUNSET_HOUR) * 0.5
		if h <= day_mid:
			var t_rise = inverse_lerp(SUNRISE_HOUR, day_mid, h)
			source_pos = Vector3(
				lerpf(center.x + half_span, center.x, t_rise),
				lerpf(0.0, max_altitude, t_rise),
				center.z
			)
		else:
			var t_set = inverse_lerp(day_mid, SUNSET_HOUR, h)
			source_pos = Vector3(
				lerpf(center.x, center.x - half_span, t_set),
				lerpf(max_altitude, 0.0, t_set),
				center.z
			)
	else:
		var night_span = (24.0 - SUNSET_HOUR) + SUNRISE_HOUR
		var night_progress = _hour_distance_forward(SUNSET_HOUR, h) / max(night_span, 0.001)
		night_progress = clampf(night_progress, 0.0, 1.0)
		if night_progress <= 0.5:
			var t_night_fall = night_progress / 0.5
			source_pos = Vector3(
				lerpf(center.x - half_span, center.x, t_night_fall),
				lerpf(0.0, -max_altitude * 0.88, t_night_fall),
				center.z
			)
		else:
			var t_night_rise = (night_progress - 0.5) / 0.5
			source_pos = Vector3(
				lerpf(center.x, center.x + half_span, t_night_rise),
				lerpf(-max_altitude * 0.88, 0.0, t_night_rise),
				center.z
			)

	var dir = source_pos - center
	if dir.length_squared() < 0.001:
		return Vector3(0.0, 1.0, 0.0) if source_pos.y >= 0.0 else Vector3(0.0, -1.0, 0.0)
	return dir.normalized()


func _normalized_hour(hour: float) -> float:
	var h = fposmod(hour, 24.0)
	if h < 0.0:
		h += 24.0
	return h


func _is_hour_in_window(hour: float, start_hour: float, end_hour: float) -> bool:
	var h = _normalized_hour(hour)
	var start = _normalized_hour(start_hour)
	var end = _normalized_hour(end_hour)
	if is_equal_approx(start, end):
		return true
	if start < end:
		return h >= start and h < end
	return h >= start or h < end


func _hour_distance_forward(start_hour: float, end_hour: float) -> float:
	var start = _normalized_hour(start_hour)
	var end = _normalized_hour(end_hour)
	var delta = end - start
	if delta < 0.0:
		delta += 24.0
	return delta


func _night_overlay_factor(hour: float) -> float:
	var h = _normalized_hour(hour)
	# Full night darkness plateau.
	if h >= NIGHT_SKY_FADE_END_HOUR or h < DAWN_SKY_START_HOUR:
		return 1.0
	# The dawn sky's first light: it lifts as the sky does (sample_time_profile's PRE_DAWN).
	if h < DAY_SKY_FADE_START_HOUR:
		return 1.0 - PRE_DAWN * smoothstep(DAWN_SKY_START_HOUR, DAY_SKY_FADE_START_HOUR, h)
	# Evening -> night ramp.
	if h >= NIGHT_SKY_FADE_START_HOUR and h < NIGHT_SKY_FADE_END_HOUR:
		return clampf(
			(h - NIGHT_SKY_FADE_START_HOUR) / max(NIGHT_SKY_FADE_END_HOUR - NIGHT_SKY_FADE_START_HOUR, 0.001),
			0.0,
			1.0
		)
	# Night -> day ramp (from where the dawn's first light left it).
	if h >= DAY_SKY_FADE_START_HOUR and h < DAY_SKY_FADE_END_HOUR:
		return clampf(
			(1.0 - PRE_DAWN) * (1.0 - ((h - DAY_SKY_FADE_START_HOUR) / max(DAY_SKY_FADE_END_HOUR - DAY_SKY_FADE_START_HOUR, 0.001))),
			0.0,
			1.0
		)
	return 0.0


func _current_sky_phase() -> int:
	var h = _season_hour(_time_of_day_hours)
	if h >= NIGHT_SKY_FADE_START_HOUR or h < DAY_SKY_FADE_START_HOUR:
		return SKY_PHASE_NIGHT
	if h >= DUSK_SKY_FADE_START_HOUR:
		return SKY_PHASE_DUSK
	if h >= EVENING_SKY_FADE_START_HOUR:
		return SKY_PHASE_EVENING
	return SKY_PHASE_DAY


# ═══════════════════════════════════════════════════════════════════════════════
# PRIVATE HELPERS
# ═══════════════════════════════════════════════════════════════════════════════

func _scale_color_rgb(color: Color, factor: float) -> Color:
	var f = clampf(factor, 0.0, 1.0)
	return Color(color.r * f, color.g * f, color.b * f, color.a)


func _apply_sun_shadow_profile() -> void:
	var overrides := {
		"directional_shadow_mode": SUN_SHADOW_MODE,
		"directional_shadow_blend_splits": true,
		"directional_shadow_split_1": SUN_SHADOW_SPLIT_1,
		"directional_shadow_split_2": SUN_SHADOW_SPLIT_2,
		"directional_shadow_split_3": SUN_SHADOW_SPLIT_3,
		"directional_shadow_max_distance": SUN_SHADOW_MAX_DISTANCE,
		"directional_shadow_fade_start": SUN_SHADOW_FADE_START,
		"directional_shadow_pancake_size": SUN_SHADOW_PANCAKE_SIZE,
		"shadow_bias": 0.05, "shadow_normal_bias": 0.90, "shadow_blur": 1.0
	}
	for property_name in overrides.keys():
		_set_object_property_if_exists(_sun, property_name, overrides[property_name])


func _set_object_property_if_exists(target: Object, property_name: String, value: Variant) -> bool:
	if target == null:
		return false
	for property_info in target.get_property_list():
		if String(property_info.get("name", "")) == property_name:
			target.set(property_name, value)
			return true
	return false


func _try_apply_skybox(env: Environment) -> void:
	if env != null:
		_apply_weather_skybox(true)


func _sky_path(paths: Array) -> String:
	var p := _first_existing_path(paths)
	return p if p != "" else _first_existing_path(SKY_TEX_FALLBACK_PATHS)


## A weather's own sky ("" for clear and windy: those follow the day's skies).
func _weather_sky_path() -> String:
	var wet := _weather_state == WEATHER_LIGHT_RAIN or _weather_state == WEATHER_RAIN or _weather_state == WEATHER_STORM
	# Snow comes out of a flat white sky.
	if _weather_state == WEATHER_FOG or (wet and Season.precip_is_snow(season_day, _time_of_day_hours)):
		return _sky_path(SKY_TEX_FOG_PATHS)
	if _storm_sky():
		return _sky_path(SKY_TEX_STORM_PATHS)
	match _weather_state:
		WEATHER_LIGHT_RAIN: return _sky_path(SKY_TEX_LIGHT_RAIN_PATHS)
		WEATHER_RAIN: return _sky_path(SKY_TEX_RAIN_PATHS)
	return ""


## The storm's sky: in it, and over the last of the hour before it.
func _storm_sky() -> bool:
	return _weather_state == WEATHER_STORM or (storm_build >= PRE_STORM_SKY_FROM and _weather_state != WEATHER_EVENT)


## The sky for this hour and weather: two panoramas and how far from the first to the
## second. Clear and windy days go day -> evening -> dusk -> night with the clock, each
## blend over its own stretch of hours (a 60 s cross-fade per phase overran the next one,
## 40 s of game hour apart, and the evening sky jumped twice: playtest 18. 10.); a
## weather's own sky stands all day and turns to night with the clock as well.
func _sky_pair() -> Array:
	if _weather_state == WEATHER_EVENT:
		var red := _sky_path(SKY_TEX_DUSK_PATHS)
		return [red, red, 0.0]
	var h := _season_hour(_time_of_day_hours)
	var own := _weather_sky_path()
	var grey := own == "" and _late_grey_day()
	# The stars when the sky is clear; under a weather's own sky (or the late grey) its
	# cloud by night too.
	var night := _sky_path(SKY_TEX_NIGHT_CLEAR_PATHS if own == "" and not grey else SKY_TEX_NIGHT_PATHS)
	var day := own if own != "" else _sky_path(SKY_TEX_LATE_DAY_PATHS if grey else SKY_TEX_CLEAR_PATHS)
	var dawn := _first_existing_path(SKY_TEX_DAWN_PATHS) if own == "" and not grey else ""
	if dawn != "" and h < DAWN_SKY_END_HOUR:
		if h < DAWN_SKY_START_HOUR:
			return [night, night, 0.0]
		if h < DAWN_SKY_FULL_HOUR:
			return [night, dawn, _sky_fade_t(h, DAWN_SKY_START_HOUR, DAWN_SKY_FULL_HOUR)]
		if h < DAY_SKY_FADE_START_HOUR:
			return [dawn, dawn, 0.0]
		return [dawn, day, _sky_fade_t(h, DAY_SKY_FADE_START_HOUR, DAWN_SKY_END_HOUR)]
	if h < DAY_SKY_FADE_START_HOUR:
		return [night, night, 0.0]
	if h < DAY_SKY_FADE_END_HOUR:
		return [night, day, _sky_fade_t(h, DAY_SKY_FADE_START_HOUR, DAY_SKY_FADE_END_HOUR)]
	if own != "":
		if h < NIGHT_SKY_FADE_START_HOUR:
			return [day, day, 0.0]
		if h < NIGHT_MID_HOUR:
			return [day, night, _sky_fade_t(h, NIGHT_SKY_FADE_START_HOUR, NIGHT_MID_HOUR)]
		return [night, night, 0.0]
	# The clear evening: each key the sky at that hour, faded from one to the next.
	var golden := _first_existing_path(SKY_TEX_GOLDEN_PATHS) if not grey else day
	if golden == "":
		golden = day
	var sunset := _sky_path(SKY_TEX_LATE_EVE_PATHS if grey else SKY_TEX_SUNSET_PATHS)
	var blood := _sky_path(SKY_TEX_LATE_EVE_PATHS if grey else SKY_TEX_BLOOD_PATHS)
	var blue := _sky_path(SKY_TEX_LATE_EVE_PATHS if grey else SKY_TEX_BLUE_PATHS)
	var keys: Array = [[16.0, day], [17.0, golden], [17.75, golden], [18.25, sunset], [18.45, sunset],
		[18.85, blood], [19.25, blood], [19.6, blue], [NIGHT_MID_HOUR, night]]
	if h < float(keys[0][0]):
		return [day, day, 0.0]
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if h < float(b[0]):
			if a[1] == b[1]:
				return [a[1], a[1], 0.0]
			return [a[1], b[1], _sky_fade_t(h, float(a[0]), float(b[0]))]
	return [night, night, 0.0]


## A late autumn day under the grey lid instead of the blue: none before LATE_GREY_FROM
## of the campaign, all from LATE_GREY_FULL, in between each day rolled once (by its
## number: the same all day, and for both players).
func _late_grey_day() -> bool:
	var odds := clampf((Season.progress(season_day) - LATE_GREY_FROM) / (LATE_GREY_FULL - LATE_GREY_FROM), 0.0, 1.0)
	if odds <= 0.0:
		return false
	return float(posmod(season_day * 7919 + 13, 100)) / 100.0 < odds


func _sky_fade_t(h: float, from_h: float, to_h: float) -> float:
	return smoothstep(0.0, 1.0, clampf((h - from_h) / maxf(to_h - from_h, 0.001), 0.0, 1.0))


func _first_existing_path(paths: Array) -> String:
	for path in paths:
		if _resource_or_file_exists(str(path)):
			return path
	return ""


func _resource_or_file_exists(path: String) -> bool:
	if path == "": return false
	if ResourceLoader.exists(path): return true
	if path.begins_with("res://") or path.begins_with("user://"):
		return FileAccess.file_exists(ProjectSettings.globalize_path(path))
	return FileAccess.file_exists(path)


func _load_cached_sky_texture(path: String) -> Texture2D:
	if path == "": return null
	if _sky_texture_cache.has(path):
		var cached = _sky_texture_cache[path] as Texture2D
		if cached != null: return cached
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var image = Image.new()
		var image_err = image.load(ProjectSettings.globalize_path(path))
		if image_err == OK and not image.is_empty():
			tex = ImageTexture.create_from_image(image)
	if tex != null:
		_sky_texture_cache[path] = tex
	return tex


## Every frame (apply_weather_profile): the pair for the clock; a change of weather fades
## from the old pair over WEATHER_BLEND_SECONDS, like the fog and the light.
func _apply_weather_skybox(force: bool = false) -> void:
	var pair := _sky_pair()
	if force or _sky_now.is_empty():
		_sky_fade = 1.0
		_sky_from = []
		_moon_weather_vis = _moon_weather_target()
	elif _sky_weather != _weather_state * 10 + int(_storm_sky()) + 100 * int(_late_grey_day()):
		# Changed again while still fading: carry on from whichever was more on screen.
		if _sky_fade >= 0.5 or _sky_from.is_empty():
			_sky_from = _sky_now.duplicate()
		_sky_fade = 0.0
	_sky_weather = _weather_state * 10 + int(_storm_sky()) + 100 * int(_late_grey_day())
	_sky_now = pair
	_push_sky()


func _update_sky_transition(delta: float) -> void:
	if _sky_fade >= 1.0:
		return
	_sky_fade = minf(1.0, _sky_fade + delta / WEATHER_BLEND_SECONDS)
	if _sky_fade >= 1.0:
		_sky_from = []
	_push_sky()


func _push_sky() -> void:
	var env = _world_env.environment if _world_env != null else null
	if env == null or _sky_now.is_empty():
		return
	if _sky_transition_material == null:
		_sky_transition_material = ShaderMaterial.new()
		_sky_transition_material.shader = SKY_TRANSITION_SHADER
		_sky_sent.clear()
	if env.sky == null or env.sky.sky_material != _sky_transition_material:
		var sky := Sky.new()
		sky.sky_material = _sky_transition_material
		env.sky = sky
	env.background_mode = Environment.BG_SKY
	var fading := _sky_fade < 1.0 and not _sky_from.is_empty()
	var from: Array = _sky_from if fading else _sky_now
	var blend := smoothstep(0.0, 1.0, _sky_fade) if fading else 1.0
	_sky_param("from_a", _load_cached_sky_texture(str(from[0])))
	_sky_param("from_b", _load_cached_sky_texture(str(from[1])))
	_sky_param("from_t", roundf(float(from[2]) * SKY_BLEND_STEPS) / SKY_BLEND_STEPS)
	_sky_param("to_a", _load_cached_sky_texture(str(_sky_now[0])))
	_sky_param("to_b", _load_cached_sky_texture(str(_sky_now[1])))
	_sky_param("to_t", roundf(float(_sky_now[2]) * SKY_BLEND_STEPS) / SKY_BLEND_STEPS)
	_sky_param("blend", roundf(blend * SKY_BLEND_STEPS) / SKY_BLEND_STEPS)
	_sky_param("stars", roundf(_starry(from, _sky_now, blend) * SKY_BLEND_STEPS) / SKY_BLEND_STEPS)
	var light := lerpf(_afterglow(from), _afterglow(_sky_now), blend)
	_sky_param("afterglow", roundf(light * SKY_BLEND_STEPS) / SKY_BLEND_STEPS)
	_sky_param("pixel_rad", _sky_pixel_rad())


## Only the clear dawn and sunset panoramas take the directional light.
## Follow their actual weights, including a change of weather mid-sunset.
func _afterglow(pair: Array) -> float:
	return lerpf(_sky_heat(pair[0]), _sky_heat(pair[1]), float(pair[2]))


func _sky_heat(path: String) -> float:
	if path in SKY_TEX_DAWN_PATHS:
		return 0.72
	if path == SKY_TEX_BLOOD_PATHS[0]:
		return -1.0
	if path == SKY_TEX_SUNSET_PATHS[0] or path == SKY_TEX_SUNSET_PATHS[1]:
		return -0.75
	return 0.0


## How much of what is shown is the clear night (it alone has stars).
func _starry(from: Array, to: Array, blend: float) -> float:
	var night := _sky_path(SKY_TEX_NIGHT_CLEAR_PATHS)
	var a := (1.0 - float(from[2])) * (1.0 if str(from[0]) == night else 0.0) + float(from[2]) * (1.0 if str(from[1]) == night else 0.0)
	var b := (1.0 - float(to[2])) * (1.0 if str(to[0]) == night else 0.0) + float(to[2]) * (1.0 if str(to[1]) == night else 0.0)
	return lerpf(a, b, blend)


## A pixel of the render on the sky (radians), for a star to be one of them. Its lines the
## camp's world view's; the lens a walker's.
func _sky_pixel_rad() -> float:
	var vp := _world_3d.get_viewport() if _world_3d != null and _world_3d.is_inside_tree() else get_viewport()
	var lines := float(vp.get_visible_rect().size.y) if vp != null else 360.0
	var cam := _get_active_world_camera()
	var fov := float(cam.fov) if cam != null else 75.0
	return roundf(2.0 * tan(deg_to_rad(fov) * 0.5) / maxf(lines, 120.0) * 20000.0) / 20000.0


func _sky_param(param: String, value: Variant) -> void:
	if _sky_sent.has(param) and _sky_sent[param] == value:
		return
	_sky_sent[param] = value
	_sky_transition_material.set_shader_parameter(param, value)


func _get_active_world_camera() -> Camera3D:
	# The camera that is looking (the bus's, the car's, a scene's): the sun and the moon go
	# with it. With the player's own they stayed round the camp while the bus drove off,
	# and the moon sank into the ground behind it (the user 20. 10.).
	# (The world's own viewport: the game draws it in a SubViewport.)
	# Builder 98's 3D view over the land has an eye of its own: the sun and the moon go
	# round the whole map from it (playtest 25. 10.: from up there they circled the camp,
	# a sprite a hundred metres from the warden at the PC).
	for b in get_tree().get_nodes_in_group("builder_3d"):
		var bc: Camera3D = b.sky_camera() if b.has_method("sky_camera") else null
		if bc != null:
			return bc
	var vp := _world_3d.get_viewport() if _world_3d != null and _world_3d.is_inside_tree() else get_viewport()
	var live := vp.get_camera_3d() if vp != null else null
	if live != null and is_instance_valid(live) and live.is_inside_tree():
		return live
	if _player_getter.is_valid():
		var player = _player_getter.call()
		if player != null:
			var cam = player.get_node_or_null("Head/Camera3D") as Camera3D
			if cam != null: return cam
	return _fallback_cam


func _get_celestial_map_center_world() -> Vector3:
	if _grid_mgr != null and _grid_mgr.has_method("get_map_center_world"):
		return _grid_mgr.get_map_center_world()
	return Vector3.ZERO


func _get_celestial_path_half_span() -> float:
	if _grid_mgr != null and _grid_mgr.has_method("get_map_size_world"):
		var map_size = _grid_mgr.get_map_size_world()
		if map_size is Vector2:
			return max((map_size as Vector2).x * 0.5, 1.0)
	return CELESTIAL_PATH_DEFAULT_HALF_SPAN


func _create_pixel_celestial_sprite(
	node_name: String, texture: Texture2D, size: float,
	render_priority: int = 0, always_on_top: bool = false
) -> MeshInstance3D:
	var sprite = MeshInstance3D.new()
	sprite.name = node_name
	var quad = QuadMesh.new()
	quad.size = Vector2(size, size)
	sprite.mesh = quad
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = always_on_top
	mat.render_priority = render_priority
	sprite.material_override = mat
	return sprite


func _setup_cloud_layers() -> void:
	_cloud_sprites.clear(); _cloud_world_positions.clear()
	_cloud_world_drift_vectors.clear(); _cloud_phase_offsets.clear()
	_cloud_speed_jitter.clear(); _cloud_alpha_jitter.clear(); _cloud_presence_threshold.clear()
	# No sprite clouds: the sky's clouds are cloud_layers.gd's deck, thick, warped and in
	# three dimensions; flat sprites over it clashed (the user 21. 10.).
	if true: return
	if _celestial_root == null: return
	var origin = Vector3.ZERO
	var cam = _get_active_world_camera()
	if cam != null: origin = cam.global_position
	origin.y = 0.0
	_cloud_world_center = origin
	for i in range(CLOUD_LAYER_COUNT):
		# The clouds (Grok, skybox/cloud_0..3.png, ragged and grey like the sky's own; they
		# were blobs drawn in code), as wide as the size, as tall as their picture says.
		var cloud_tex := load(CLOUD_TEX % (i % 4)) as Texture2D
		var cloud_w := _sky_rng.randf_range(6.2, 10.4)
		var cloud = _create_pixel_celestial_sprite("PixelCloud%02d" % i, cloud_tex, cloud_w, 3)
		if cloud_tex != null:
			(cloud.mesh as QuadMesh).size = Vector2(cloud_w, cloud_w * float(cloud_tex.get_height()) / float(cloud_tex.get_width()))
		_celestial_root.add_child(cloud)
		cloud.visible = false
		_cloud_sprites.append(cloud)
		_cloud_world_positions.append(Vector3(
			_sky_rng.randf_range(origin.x - CLOUD_WORLD_HALF_EXTENT, origin.x + CLOUD_WORLD_HALF_EXTENT),
			_sky_rng.randf_range(CLOUD_ALTITUDE_MIN, CLOUD_ALTITUDE_MAX),
			_sky_rng.randf_range(origin.z - CLOUD_WORLD_HALF_EXTENT, origin.z + CLOUD_WORLD_HALF_EXTENT)
		))
		var yaw = deg_to_rad(_sky_rng.randf_range(-180.0, 180.0))
		var drift = Vector3(cos(yaw), 0.0, sin(yaw)).normalized()
		if drift.length_squared() < 0.001: drift = Vector3(1.0, 0.0, 0.0)
		_cloud_world_drift_vectors.append(drift)
		_cloud_phase_offsets.append(_sky_rng.randf_range(0.0, TAU))
		_cloud_speed_jitter.append(_sky_rng.randf_range(0.65, 1.35))
		_cloud_alpha_jitter.append(_sky_rng.randf_range(0.74, 1.16))
		_cloud_presence_threshold.append(_sky_rng.randf())


## The moon through the weather: a clear sky shows it, the wind's cloud mostly, the rest hide it.
func _moon_weather_target() -> float:
	if _late_grey_day():
		return 0.0
	match _weather_state:
		WEATHER_CLEAR: return 1.0
		WEATHER_WINDY: return 0.85
	return 0.0


## How much of the sun the weather's cloud lets through (a pale disc in the fog, none in
## the rain).
func _sun_weather_multiplier() -> float:
	# Under October's lid: a pale place in it, no disc.
	if _late_grey_day() and _weather_state in [WEATHER_CLEAR, WEATHER_WINDY]:
		return 0.15
	match _weather_state:
		WEATHER_WINDY: return 0.85
		WEATHER_FOG: return 0.3
		WEATHER_LIGHT_RAIN: return 0.1
		WEATHER_RAIN, WEATHER_STORM, WEATHER_EVENT: return 0.0
		_: return 1.0


func _sun_horizon_visibility(sun_height: float) -> float:
	var fade_span = max(SUN_HORIZON_FADE_START_Y - SUN_HORIZON_FADE_END_Y, 0.001)
	var t = clampf((sun_height - SUN_HORIZON_FADE_END_Y) / fade_span, 0.0, 1.0)
	return t * t * (3.0 - (2.0 * t))


func _update_cloud_layers(cam_pos: Vector3) -> void:
	if _cloud_sprites.is_empty(): return
	var active_density = clampf(_cloud_density_current, 0.0, 1.0)
	var alpha_base = clampf(_cloud_alpha_current, 0.0, 1.0)
	var dp = _cloud_daylight_profile()
	var tint = _cloud_tint_for_time_weather().lerp(dp["tint"] as Color, 0.42)
	var flash_tint = tint.lerp(Color(0.92, 0.95, 1.0), _storm_flash_strength * 0.35)
	var time_alpha_mul = dp["alpha_mul"] as float
	var night_k := _weather_night_k()
	time_alpha_mul *= lerpf(lerpf(lerpf(1.0, 0.94, _weather_evening_k()), 0.90, _weather_dusk_k()), 0.86, night_k)
	var denom = max(1.0, float(_cloud_sprites.size() - 1))
	for i in range(_cloud_sprites.size()):
		var cloud = _cloud_sprites[i] as MeshInstance3D
		if cloud == null: continue
		if i >= _cloud_world_positions.size(): cloud.visible = false; continue
		var presence = 1.0
		if i < _cloud_presence_threshold.size(): presence = float(_cloud_presence_threshold[i])
		if presence > (active_density + 0.03): cloud.visible = false; continue
		var phase = float(_cloud_phase_offsets[i]) if i < _cloud_phase_offsets.size() else 0.0
		var alpha_j = float(_cloud_alpha_jitter[i]) if i < _cloud_alpha_jitter.size() else 1.0
		var base_pos = _cloud_world_positions[i] as Vector3
		var bob = sin((_sky_anim_time * 0.18 * max(_cloud_speed_current, 0.05)) + phase) * 1.25
		cloud.global_position = Vector3(
			base_pos.x,
			clampf(base_pos.y + bob, CLOUD_ALTITUDE_MIN - 1.5, CLOUD_ALTITUDE_MAX + 1.5),
			base_pos.z)
		cloud.look_at(cam_pos, Vector3.UP)
		var alpha = clampf(alpha_base * alpha_j * time_alpha_mul * (0.86 + 0.14 * (float(i) / denom)), 0.0, 0.90)
		cloud.visible = alpha > 0.02
		_set_sprite_tint(cloud, flash_tint, alpha)


func _wrap_world_xz(pos: Vector3, center: Vector3, half_extent: float) -> Vector3:
	var span = half_extent * 2.0
	if span <= 0.0: return pos
	var w = pos
	w.x = center.x + fposmod((w.x - center.x) + half_extent, span) - half_extent
	w.z = center.z + fposmod((w.z - center.z) + half_extent, span) - half_extent
	return w


func _update_cloud_world_motion(delta: float) -> void:
	if _cloud_world_positions.is_empty(): return
	var base_speed = CLOUD_DRIFT_BASE_UNITS_PER_SEC * max(_cloud_speed_current, 0.04)
	for i in range(_cloud_world_positions.size()):
		var pos = _cloud_world_positions[i] as Vector3
		var drift = Vector3(1.0, 0.0, 0.0)
		if i < _cloud_world_drift_vectors.size():
			drift = (_cloud_world_drift_vectors[i] as Vector3).normalized()
		if drift.length_squared() < 0.001: drift = Vector3(1.0, 0.0, 0.0)
		var jitter = float(_cloud_speed_jitter[i]) if i < _cloud_speed_jitter.size() else 1.0
		pos += drift * (base_speed * jitter * delta)
		pos.y = clampf(pos.y, CLOUD_ALTITUDE_MIN, CLOUD_ALTITUDE_MAX)
		_cloud_world_positions[i] = _wrap_world_xz(pos, _cloud_world_center, CLOUD_WORLD_HALF_EXTENT)


func _cloud_daylight_profile() -> Dictionary:
	var sun_height = clampf(_sun_direction_to_source.y, -1.0, 1.0)
	var daylight_factor = clampf((sun_height + 0.08) / 1.08, 0.0, 1.0)
	var sunset_band = clampf(1.0 - abs(sun_height) * 4.0, 0.0, 1.0)
	var tint = Color(0.62, 0.70, 0.86).lerp(Color(1.0, 0.98, 0.94), daylight_factor)
	tint = tint.lerp(Color(1.0, 0.72, 0.50), sunset_band * daylight_factor)
	return {"tint": tint, "alpha_mul": lerpf(0.74, 1.06, daylight_factor)}


func _cloud_tint_for_time_weather() -> Color:
	var time_tint = Color(0.94, 0.95, 0.94).lerp(Color(0.98, 0.76, 0.60), _weather_evening_k())
	time_tint = time_tint.lerp(Color(0.84, 0.42, 0.40), _weather_dusk_k()).lerp(Color(0.52, 0.58, 0.72), _weather_night_k())
	var dark_mix = 0.0
	match _weather_state:
		WEATHER_WINDY: dark_mix = 0.10
		WEATHER_FOG: dark_mix = 0.16
		WEATHER_LIGHT_RAIN: dark_mix = 0.26
		WEATHER_RAIN: dark_mix = 0.50
		WEATHER_STORM: dark_mix = 0.68
	if _weather_state != WEATHER_EVENT:
		dark_mix = maxf(dark_mix, 0.68 * smoothstep(0.1, 0.9, storm_build))
	return time_tint.lerp(Color(0.24, 0.27, 0.32), dark_mix)


func _set_sprite_tint(sprite: MeshInstance3D, tint: Color, alpha: float) -> void:
	if sprite == null: return
	var mat = sprite.material_override as StandardMaterial3D
	if mat == null: return
	mat.albedo_color = Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0))


func _set_sprite_size(sprite: MeshInstance3D, size: float) -> void:
	if sprite == null: return
	var quad = sprite.mesh as QuadMesh
	if quad == null: return
	quad.size = Vector2(max(size, 0.1), max(size, 0.1))


func _weather_fog_color(dark_mix: float) -> Color:
	# Plain wet greys: with even a breath of blue the palette dithered the far forest into
	# bright blue in the rain, the storm and the snow (weather pass 21. 10.).
	var weather_tint = Color(0.38, 0.40, 0.43)
	match _weather_state:
		WEATHER_WINDY: weather_tint = Color(0.47, 0.48, 0.51)
		WEATHER_FOG: weather_tint = Color(0.65, 0.65, 0.65)
		WEATHER_LIGHT_RAIN: weather_tint = Color(0.55, 0.55, 0.55)
		WEATHER_RAIN: weather_tint = Color(0.47, 0.47, 0.47)
		WEATHER_STORM: weather_tint = Color(0.34, 0.34, 0.34)
	var night_tint: Color = weather_tint.lerp(Color(0.14, 0.18, 0.24), 0.65)
	match _weather_state:
		WEATHER_LIGHT_RAIN: night_tint = Color(0.09, 0.11, 0.16)
		WEATHER_RAIN: night_tint = Color(0.06, 0.08, 0.12)
		WEATHER_STORM: night_tint = Color(0.03, 0.04, 0.07)
	# A wet evening goes violet (it went brown).
	weather_tint = weather_tint.lerp(Color(0.40, 0.36, 0.52), 0.45 * _weather_evening_k())
	weather_tint = weather_tint.lerp(night_tint, _weather_night_k())
	# The weather's fog is lit no brighter than the hour's own fog: at its daytime grey it
	# glowed over a dark red evening and a black night (playtest 18. 10.).
	var lb := _base_fog_light_color.get_luminance()
	var lt := weather_tint.get_luminance()
	if lt > lb and lt > 0.001:
		var k := lb / lt
		weather_tint = Color(weather_tint.r * k, weather_tint.g * k, weather_tint.b * k)
	return _base_fog_light_color.lerp(weather_tint, clampf(dark_mix, 0.0, 1.0))


func _rain_weather_wind() -> Vector2:
	var base = Vector2.ZERO
	var sway_s = 0.0; var gust_s = 0.0
	match _weather_state:
		WEATHER_LIGHT_RAIN: base = Vector2(0.12, 0.05); sway_s = 0.04; gust_s = 0.03
		WEATHER_RAIN:       base = Vector2(0.22, 0.10); sway_s = 0.07; gust_s = 0.06
		WEATHER_STORM:      base = Vector2(1.4, 0.55); sway_s = 0.3; gust_s = 0.5
		_: return Vector2.ZERO
	var sway = Vector2(sin((_sky_anim_time * 0.42) + 0.9), cos((_sky_anim_time * 0.35) - 0.6)) * sway_s
	var gust = Vector2(sin((_sky_anim_time * 1.45) + 2.1), sin((_sky_anim_time * 1.12) - 0.7)) * gust_s
	return base + sway + gust


func _rain_tilt_strength_bounds() -> Vector2:
	match _weather_state:
		WEATHER_LIGHT_RAIN: return Vector2(0.20, 0.38)
		WEATHER_RAIN:       return Vector2(0.38, 0.70)
		WEATHER_STORM:      return Vector2(1.2, 2.2)
		_: return Vector2.ZERO


var _dry_t := 0.0


## The rooms' dry boxes (group "dry_box": one_world_room.dry, the reception's) drawn now,
## the nearest eight, handed to the streaks' shader: no streak inside a room.
func _update_dry_boxes(delta: float) -> void:
	_dry_t -= delta
	if _dry_t > 0.0 or _world_3d == null or not _world_3d.is_inside_tree():
		return
	_dry_t = 0.25
	var at: Vector3 = _rain_particles.global_position if _rain_particles != null else Vector3.ZERO
	var boxes: Array = []
	for n in _world_3d.get_tree().get_nodes_in_group("dry_box"):
		var d := n as GPUParticlesCollisionBox3D
		if d == null or not d.is_inside_tree() or not d.is_visible_in_tree():
			continue
		boxes.append([d.global_position.distance_squared_to(at), d])
	boxes.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var inv: Array = []
	for i in mini(boxes.size(), 8):
		var d := boxes[i][1] as GPUParticlesCollisionBox3D
		var x := d.global_transform * Transform3D(Basis.from_scale(d.size), Vector3.ZERO)
		inv.append(Projection(x.affine_inverse()))
	while inv.size() < 8:
		inv.append(Projection.IDENTITY)
	for layer in [_rain_particles, _rain_far]:
		if layer == null:
			continue
		var mesh = layer.draw_pass_1 as Mesh
		var m = mesh.surface_get_material(0) as ShaderMaterial if mesh != null else null
		if m != null:
			m.set_shader_parameter("dry_count", mini(boxes.size(), 8))
			m.set_shader_parameter("dry_inv", inv)


## The rain as it is now, going over to what the weather wants in RAIN_EASE_SEC (a drizzle
## turning to rain came down all at once, the user 4. 11.): how much, how fast, how clear,
## how long the drops; 0 much is none.
const RAIN_EASE_SEC := 40.0
## The near layer's drops (all of them the storm's); a drizzle's and a rain's counts stay what
## they were at 10000 (RAIN_SHARE scales their share of the bigger pool).
const RAIN_NEAR_MAX := 16000
const RAIN_SHARE := 10000.0 / 16000.0
var _rain_now := {"i": 0.0, "speed": 7.0, "alpha": 0.0, "drop": 0.38}


func _update_weather_particles(_delta: float) -> void:
	if _rain_particles == null: return
	var center_node: Node3D = null
	if _player_getter.is_valid(): center_node = _player_getter.call() as Node3D
	if center_node == null: center_node = _fallback_cam
	if center_node != null:
		var c := center_node.global_position
		_rain_particles.global_position = c + Vector3(0.0, 9.0, 0.0)
		if _rain_far != null:
			_rain_far.global_position = c + Vector3(0.0, 12.0, 0.0)
		if _rain_splash != null:
			# The camp (and the road) lie at y 0.
			_rain_splash.global_position = Vector3(c.x, 0.02, c.z)
	var is_raining = (_weather_state == WEATHER_LIGHT_RAIN
		or _weather_state == WEATHER_RAIN or _weather_state == WEATHER_STORM)
	# When it comes down as snow, scripts/season_look.gd lets it snow instead.
	if is_raining and Season.precip_is_snow(season_day, _time_of_day_hours):
		is_raining = false
	var rain_on := is_raining or float(_rain_now["i"]) > 0.02
	for layer in [_rain_particles, _rain_far, _rain_splash]:
		if layer != null:
			layer.emitting = rain_on
	if not rain_on:
		_rain_now["i"] = 0.0
		_rain_now["alpha"] = 0.0
		return

	# How much of it, how fast, how long the drops, how clear: a drizzle (fine short drops
	# drifting down slowly: at full length and slow they stood in the grass like sticks),
	# rain, a storm that comes in gusts (sheets of it, then less).
	var intensity := 0.4 * RAIN_SHARE
	var rain_speed := 7.0
	var alpha := 0.26
	var drop := 0.38
	# (Playtest 25. 10.: "the rain more intense; the storm really intense".)
	if _weather_state == WEATHER_RAIN:
		intensity = 0.75 * RAIN_SHARE; rain_speed = 24.0; alpha = 0.52; drop = 1.1
	elif _weather_state == WEATHER_STORM:
		# The sheets come with the wind's gusts (_update_wind), a slow swell under them.
		var swell := maxf(0.0, sin(_sky_anim_time * 0.7) * sin(_sky_anim_time * 0.23 + 1.0))
		var gust := maxf(wind_gust, swell * 0.6)
		# (24. 11.: "lítá málo vody": all the drops, longer, faster, sheets in the gusts.)
		intensity = 0.82 + 0.18 * gust; rain_speed = 34.0 + 12.0 * gust; alpha = 0.68; drop = 1.5
	if not is_raining:
		# Fewer and fainter, falling as they fell: going over to a drizzle's pace as it stopped,
		# the last drops hung long and slow, sticks all over the meadow for half a minute.
		intensity = 0.0; alpha = 0.0
		rain_speed = float(_rain_now["speed"]); drop = float(_rain_now["drop"])
	# Over to it slowly (a storm's gusts come at once: they are the storm's own).
	var ease := clampf(maxf(_delta, 0.0) / RAIN_EASE_SEC, 0.0, 1.0)
	var gusting := _weather_state == WEATHER_STORM and absf(float(_rain_now["i"]) - intensity) < 0.25
	for pair in [["i", intensity, 1.0], ["speed", rain_speed, 30.0], ["alpha", alpha, 0.6], ["drop", drop, 1.0]]:
		var key: String = pair[0]
		var want: float = pair[1]
		_rain_now[key] = want if gusting else move_toward(float(_rain_now[key]), want, ease * float(pair[2]))
	intensity = float(_rain_now["i"]); rain_speed = float(_rain_now["speed"]); alpha = float(_rain_now["alpha"]); drop = float(_rain_now["drop"])

	var daylight = clampf(compute_daylight_factor(), 0.0, 1.0)
	# Grey water, as grey as the wet fog (both a little blue, the palette made it blue); in
	# the dark as dark as the night round it (the drops are drawn unlit: at 0.35 grey they
	# shone out of the black, playtest 21. 10.).
	var tint = Color(0.085, 0.09, 0.11).lerp(Color(0.85, 0.86, 0.88), smoothstep(0.0, 0.7, daylight))
	if _world_env != null and _world_env.environment != null:
		tint = tint.lerp(_world_env.environment.ambient_light_color, 0.25)
	for pair in [[_rain_particles, 1.0], [_rain_far, 0.55]]:
		var layer: GPUParticles3D = pair[0]
		if layer == null:
			continue
		var draw_mesh = layer.draw_pass_1 as Mesh
		var rain_mat = draw_mesh.surface_get_material(0) as ShaderMaterial if draw_mesh != null else null
		if rain_mat != null:
			rain_mat.set_shader_parameter("albedo", Color(tint.r, tint.g, tint.b, alpha * float(pair[1])))
	_update_dry_boxes(_delta)
	if _rain_splash != null:
		var sm := (_rain_splash.draw_pass_1 as QuadMesh).material as StandardMaterial3D
		if sm != null:
			# Water catching the light: paler than the wet ground under it (as grey as the
			# streaks it did not show on it).
			var bright: Color = tint * 1.35
			sm.albedo_color = Color(bright.r, bright.g, bright.b, minf(1.0, alpha * 1.8))
		_rain_splash.amount_ratio = intensity

	var wind = _rain_weather_wind()
	var tilt_bounds = _rain_tilt_strength_bounds()
	var tilted_wind = wind
	var wind_len = tilted_wind.length()
	if wind_len > 0.001:
		if wind_len < tilt_bounds.x: tilted_wind = tilted_wind.normalized() * tilt_bounds.x
		elif wind_len > tilt_bounds.y: tilted_wind = tilted_wind.normalized() * tilt_bounds.y
	elif tilt_bounds.x > 0.0:
		tilted_wind = Vector2(0.94, 0.34).normalized() * tilt_bounds.x
	var spread_t = 0.0
	if tilt_bounds.y > tilt_bounds.x:
		spread_t = clampf((tilted_wind.length() - tilt_bounds.x) / (tilt_bounds.y - tilt_bounds.x), 0.0, 1.0)
	for layer in [_rain_particles, _rain_far]:
		if layer == null:
			continue
		layer.amount_ratio = intensity
		var p_mat = layer.process_material as ParticleProcessMaterial
		if p_mat != null:
			p_mat.initial_velocity_min = rain_speed * 0.9
			p_mat.initial_velocity_max = rain_speed * 1.1
			p_mat.scale_min = drop
			p_mat.scale_max = drop
			p_mat.direction = Vector3(tilted_wind.x, -1.0, tilted_wind.y).normalized()
			p_mat.spread = lerpf(0.8, 2.6, spread_t)
