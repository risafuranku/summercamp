extends CharacterBody3D

## A foot came down (the bob's step, its sound): the feet you see looking down, the prints.
const INSTANCE = preload("res://scripts/instance/instance.gd")
signal foot_fell(left: bool)

const FAR_TREES := preload("res://scripts/ambient/far_trees.gd")
const PROFILES = preload("res://scripts/profiles.gd")
const WORLD_GEN = preload("res://scripts/world_generator.gd")
const PAD = preload("res://scripts/input/pad.gd")
const TORCH_BEAM = preload("res://scripts/torch_beam.gd")
## The doorway changes layers under a lit torch. Keep it within the light mask
## even while cameras skip it, so Godot can unpair the mesh at the next door.
const TORCH_LIGHT_MASK := 0xFFFFF | preload("res://scripts/one_world_room.gd").NO_EYE
const YAW_SENSITIVITY_FACTOR := 2.0
## Stamina: a full bar is ~7.5 s of sprinting (6 was too short: the user 20. 10., +25 %);
## it refills in ~9 s and, once empty, sprinting stays locked until it is back to
## STAMINA_UNLOCK.
const STAMINA_DRAIN_PER_SEC := 1.0 / 7.5
const STAMINA_REGEN_PER_SEC := 1.0 / 9.0
const STAMINA_UNLOCK := 0.25
## Flashlight battery: ~5 real minutes of light on a charge; the night lasts ~7.
## Off, it recovers slowly (a tired NiCd that "rests"). Below LOW it stutters.
const BATTERY_DRAIN_PER_SEC := 1.0 / 300.0
const BATTERY_REST_PER_SEC := 1.0 / 900.0
const BATTERY_LOW := 0.15

@export var move_speed: float = 3.9
@export var sprint_speed: float = 5.2
## Crouched and lying down (Ctrl; twice quickly: down on your belly).
@export var crouch_speed: float = 1.9
@export var crawl_speed: float = 0.85
## Set by main while you push through the corn (scripts/world_generator.gd corn tiles).
var terrain_speed_mult: float = 1.0
## Something has hold of you (the Silent Man's hands at your shoulder): you move at this.
var held_speed_mult: float = 1.0
## How badly hurt (0..1, scripts/ui/hurt_fx.gd): you limp and the view sways.
var hurt: float = 0.0
var _hurt_t := 0.0
@export var jump_velocity: float = 4.4
@export var gravity: float = 26.0
@export var mouse_sensitivity: float = 0.0012
@export var invert_vertical_look: bool = false
@export var vertical_look_sensitivity_multiplier: float = 0.85
## The eye (the user 21. 10.: "Build, but wider"): up into the crowns and the sky, down to
## your boots and under the table. Until then 24° up and 46° down, the eye itself only
## 0.72 of that in 1.4° steps (17.7° and 33.5°).
@export var vertical_look_limit_degrees: float = 68.0
@export var look_down_limit_degrees: float = 80.0
## Only for the look set from outside (a door walk, a scare turning your head): the mouse
## moves the eye at once.
@export var vertical_look_smoothing: float = 16.0
## Build's look up and down is a shift of the picture, not a turn: the verticals stay
## upright. The first part of every look is that shift, up to this much (degrees, eased
## in); beyond it the eye turns (to see your boots or the sky a shift would stretch the
## picture to nothing). See DESIGN §9c for where it breaks.
@export var build_shift_degrees: float = 12.0
## Quick on the ground (the user 21. 10.: "a spectator, a car, a tank"): full speed in under
## a tenth of a second, stopped in a tenth and a hand's breadth when you let go, turned
## back without a skid. Until then 11 and 8 (half a second and nearly a metre to stop).
@export var ground_acceleration: float = 46.0
@export var ground_deceleration: float = 34.0
## In the air you keep what you jumped with: a little push, hardly any brakes.
@export var air_acceleration: float = 3.0
@export var air_drag: float = 0.6
## The warden's own (Options, profiles.gd "body"): wider than the old 56°, still Build.
@export var camera_fov: float = 72.0
@export var camera_far: float = 1000.0
@export var camera_near: float = 0.08
## The bob goes by the ground you cover, not by the clock: a step every STRIDE metres (a
## longer one running), the head lowest as the foot comes down, with the step's sound.
## All of it smooth: the sprites and the hands step at twelve a second, the eye never.
## (It was 0.74 m: at the walk's 3.9 m/s more than five steps a second, more than a sprint;
## the user 4. 11.: "tak moc cupitá, chtělo by to delší thump thump kroky". 2.2 a second now.)
@export var stride_walk: float = 1.75
## A sprint's step is long and its cadence a runner's, 2.7 a second (it was 1.02 m: five a
## second, the head going up and down "linear and mad fast", playtest 25. 10.).
@export var stride_run: float = 1.9
@export var bob_vertical: float = 0.034
@export var bob_vertical_run: float = 0.04
@export var bob_horizontal: float = 0.022
@export var base_tilt_amount: float = 0.032
@export var rotation_tilt_amount: float = 0.0055
@export var tilt_smoothing: float = 9.0
@export var step_kick_strength: float = 0.012
@export var handheld_look_strength: float = 0.00022
@export var handheld_return: float = 10.0
@export var handheld_idle_strength: float = 0.012
## A torch with a narrow beam (playtest: "claustrophobic"): a hot spot that carries (it
## has to light the corn, playtest 17. 10.), a dim halo round it, and only a hand's
## breadth of fill, so the night is close on every side.
@export var flashlight_energy: float = 6.5
@export var flashlight_range: float = 20.0
@export var flashlight_angle: float = 19.0
@export var flashlight_attenuation: float = 0.5
@export var flashlight_fill_energy: float = 0.16
@export var flashlight_fill_range: float = 3.0
@export var flashlight_halo_energy: float = 0.9
@export var flashlight_halo_angle: float = 34.0
## How fast the beam catches up with where you look (it is held, not bolted to the eyes).
@export var flashlight_follow: float = 7.5
@export var flashlight_flicker_strength: float = 0.04
@export var flashlight_flicker_speed: float = 14.0
@export var footstep_motion_attack: float = 6.6
@export var footstep_motion_release: float = 4.3
@export var footstep_stride_min: float = 0.14
@export var footstep_stride_max: float = 1.22
@export var footstep_pitch_idle: float = 0.985
@export var footstep_pitch_run: float = 1.03
@export var footstep_pitch_response: float = 0.80
@export var footstep_pitch_deadzone: float = 0.16
@export var footstep_pitch_lerp_speed: float = 8.0
@export var footstep_pitch_return_speed: float = 14.0
@export var footstep_surface_blend_speed: float = 6.5
@export var footstep_loop_gain: float = 0.48

## One footstep at a time (ElevenLabs, sfx/steps/<surface>_a..d.mp3), on the step of the
## head bob, by what is under you: grass, the gravel of a path or the road, the planks of
## the jetty or a porch, mud when the ground is wet through, a puddle you step in (the
## rain's, scripts/ambient/ground_life.gd), snow once it lies. A thud when you land.
const STEP_DIR := "res://assets/sfx/steps/"
## You as you move (ElevenLabs, sfx/player/): your jacket's sleeves with every other step.
## (The keys on your belt rattled with nearly every step: gone, the user 4. 11.)
const FOLEY_DIR := "res://assets/sfx/player/"
const STEP_SURFACES := ["grass", "gravel", "wood", "mud", "snow", "puddle"]
const FOOTSTEP_GRASS_PATH := "res://assets/sfx/grassfootsteps.mp3"
const FOOTSTEP_GRAVEL_PATH := "res://assets/sfx/gravelfootsteps.mp3"
const FOOTSTEP_SILENT_DB := -80.0
const FOOTSTEP_MIN_AUDIBLE_SPEED := 0.14
const FOOTSTEP_MIN_AUDIBLE_RATIO := 0.06
const DAMAGE_TIER_SMALL: int = 0
const DAMAGE_TIER_MEDIUM: int = 1
const DAMAGE_TIER_LARGE: int = 2
const DAMAGE_TIER_MEGA: int = 3
const DAMAGE_TIER_LETHAL: int = 4
## (The hit's red is mostly hurt_fx.gd's stepped flash now; this tint is a breath of it.)
const DAMAGE_TIER_ALPHA := [0.06, 0.11, 0.17, 0.25, 0.5]
const DAMAGE_TIER_SHAKE := [0.010, 0.020, 0.032, 0.048, 0.070]
const DAMAGE_TIER_FOV_PUSH := [0.4, 0.9, 1.6, 2.5, 4.2]
const DAMAGE_TIER_HIT_KICK := [0.018, 0.032, 0.050, 0.072, 0.105]
const DEATH_FALL_DURATION: float = 0.96
const DEATH_FALL_HOLD_SEC: float = 1.08
## Per stance: the capsule's radius, height and middle (m above the body's origin), and
## how far the eye drops. Lying down you fit under a table or a low fence (0.6 m).
## Standing, the eye is 1.45 m over the ground (the body's origin is 0.35 under it): it was
## 1.2, and the other warden, drawn as tall as a guest, was looked at in the belly
## (playtest 21. 10.); crouched and lying it is where it was.
const STANCE_CAPSULE := [[0.35, 1.45, 1.075], [0.35, 0.8, 0.75], [0.3, 0.6, 0.65]]
const STANCE_DROP := [0.0, 0.75, 1.12]
## Ctrl pressed again within this (ms): down on your belly.
const CROUCH_DOUBLE_MS := 320
const FOOTSTEP_SURFACE_SAMPLE_OFFSETS: Array[Vector2] = [
	Vector2.ZERO,
	Vector2(0.24, 0.22),
	Vector2(-0.24, 0.22),
	Vector2(0.24, -0.22),
	Vector2(-0.24, -0.22)
]

var _pitch: float = 0.0
var _pitch_target: float = 0.0
var _head: Node3D
var _camera: Camera3D
var _base_head_pos: Vector3 = Vector3(0.0, 1.8, 0.0)
## The bob as it is drawn (head offset), and the Build shift now (radians).
var _bob_offset: Vector3 = Vector3.ZERO
## The sprint's weight in the view: a foot's kick to the nod spring (radians a second),
## the spring's stiffness and damping (soft, a little under critical: it settles, it does
## not ring), the roll over the bearing foot (radians).
const RUN_NOD_KICK := 0.075
## Every foot that comes down, at a walk too (the user 4. 11.: "the walk is floaty, I want to
## feel the steps; GREED's are good": GREED's PlayerHeadBob): the head dips and nods, nose
## down, on a quick spring kicked by the step, and rolls over the foot that bears it. Its
## numbers: a dip of 0.26 m/s and a nod of 0.13 rad/s per footfall at full strength (a walk's
## is 0.7 of it), the nod's spring at 15 rad/s, a little under-damped; the roll 0.6 deg.
const STEP_DIP := 0.26
const STEP_NOD := 0.13
const STEP_NOD_W := 15.0
const STEP_NOD_ZETA := 0.55
const WALK_ROLL := 0.0105
var _step_nod := 0.0
var _step_nod_v := 0.0
const RUN_NOD_K := 70.0
const RUN_NOD_DAMP := 13.0
const RUN_ROLL := 0.009
var _run_k := 0.0
var _run_nod := 0.0
var _run_nod_v := 0.0
var _run_roll := 0.0
## A way the body is moved along from outside (a tween: into a tent on your knees and out):
## the head's gait on it (walk_path.gait_offset), set every frame by whoever moves it, zero
## after. The steps' own bob is the controls' and stands still then.
var gait_pos := Vector3.ZERO
var gait_rot := Vector3.ZERO
var _shift := 0.0
## Steps taken (whole = a foot down), counted in physics by the ground covered; the two
## latest physics values, so the frame between them draws the step smoothly.
var _step_phase := 0.0
var _step_prev := 0.0
var _step_cur := 0.0
## How much the body is walking (0 still .. 1 a sprint), eased: the bob's size.
var _walk_amp := 0.0
## The head on a spring (m, m/s): a foot coming down, a landing, stopping dead.
var _spring_y := 0.0
var _spring_v := 0.0
## The body where physics last put it and the time before: the head is drawn between them
## (frames are capped at 50, physics runs at 60: without it a double step every fifth
## frame, a judder whenever you move).
var _phys_prev := Vector3.INF
## The body was put somewhere outside physics since the last physics step.
var _moved_outside := false
var _phys_cur := Vector3.INF
var _yaw_last := INF
var _yaw_rate := 0.0
var _was_moving := 0.0
var _mouse_impact: Vector2 = Vector2.ZERO
var _current_tilt: float = 0.0
var _idle_noise_time: float = 0.0
## The wind's push on the view in a storm (weather_visuals.buffet), eased, and its own clock.
var _buffet := 0.0
var _buffet_t := 0.0
## Its most, radians: a gust shoves the head this much at full storm (roll, pitch).
const BUFFET_ROLL := 0.022
const BUFFET_PITCH := 0.012
## 0 standing, 1 crouched, 2 lying on your belly (crawling).
var stance := 0
## The head's drop for the stance now (m), eased to it.
var _stance_drop := 0.0
var _crouch_tap_ms := -100000
var _crouch_held := false
var _shapes: Array = []          # CapsuleShape3D per stance
var _collider: CollisionShape3D
## The warden's own view settings (Options): fov, mouse_x, mouse_y, bob, lean, crouch_toggle.
var view := {}
var _view_t := 0.0
var _flashlight: SpotLight3D
var _flashlight_fill: OmniLight3D
var _flashlight_halo: SpotLight3D
var _beam_q := Quaternion.IDENTITY
var _beam_ready := false
## The switch under your thumb (F, in the camp and in a room alike). Nothing turns it on or off
## but you (playtest 14. 11.: "let the player shine it ANY time, by day too, never switch it on
## or off by itself"), save a cell gone flat in the night.
var torch_switch := false
## Dusk to dawn (main): only then is the cell spent; by day the torch has no end.
var _night := false
## The torch can be lit at all (main, every frame: not behind the title screen).
var torch_usable := true
## The torch is in the bag (scripts/ui/inventory.gd): thrown on the ground, it is dark.
var torch_carried := true
## A bottle in the right hand (scripts/town/pockets.gd): the torch is in your pocket.
var hand_busy := false
var _flashlight_active: bool = false
## In a room (main, every frame): the body waits at the door and the torch is the room's eye's
## to hold (hold_torch), not lit at the body (playtest 14. 11.: "another torch by the door
## shining into the reception").
var in_room := false
var _flashlight_flicker_time: float = 0.0
var stamina: float = 1.0
## 0..1: how far the torch is lowered while you run (the beam dips, the hand drops).
var sprint_lower := 0.0
var _stamina_locked: bool = false
var flashlight_battery: float = 1.0
## Extra drain multiplier enemies may push for a frame (the Girl eats light).
var flashlight_drain_boost: float = 0.0
## Set by a night thing that makes the torch die in your hand for a moment (girl_brain.gd);
## held till it sets it back to 0.
var flashlight_stutter: float = 0.0
## The torch dead in your hand till `_torch_dark_until` (game clock, s), then catching
## again, flickering, till `_torch_back_until` (torch_blackout(): the Silent Man's glasses
## throw your light back and the bulb goes, playtest 25. 10.). No beam while dark: nothing
## is lit by it.
var _torch_fail_at := -1.0
var _torch_dark_until := -1.0
var _torch_back_until := -1.0
## The bulb shorting out in your hand (torch_blackout).
const TORCH_SHORT := preload("res://assets/sfx/player/torch_short.mp3")
## How long it fights: surges and drops, in steps twelve a second, each the light's share.
const TORCH_FAIL := [2.3, 0.15, 1.7, 0.0, 2.6, 0.05, 1.1, 0.0, 0.5, 0.0]
const TORCH_ON := preload("res://assets/sfx/player/torch_on.mp3")
const TORCH_OFF := preload("res://assets/sfx/player/torch_off.mp3")
const TORCH_CLICK_DB := -9.0
var _torch_snd: AudioStreamPlayer
var _grid_manager: Node
var _steps: Dictionary = {}          # surface -> [AudioStream]
var _ground_life: Node               # the puddles (scripts/ambient/ground_life.gd)
var _lake: Node                      # the camp's lake (scripts/camp_lake.gd)
var _foley: Dictionary = {}
var _foley_player: AudioStreamPlayer
var _foley_step := 0
## How much what is under you lets you go (looked at four times a second).
const SURFACE_SPEED := {"snow": 0.86, "mud": 0.92, "puddle": 0.94}
var _surface_speed := 1.0
var _surface_t := 0.0
var _step_players: Array = []
## Your own steps louder while something listens for you (nightmare_fx set_hush: the Whistler).
var step_boost_db := 0.0
var _step_next := 0
var _step_last := -1
var _was_on_floor := true
var _fall_speed := 0.0
var _land_stream: AudioStream
var _footstep_grass_player: AudioStreamPlayer
var _footstep_gravel_player: AudioStreamPlayer
var _footstep_motion_ratio: float = 0.0
var _footstep_surface_mix: float = 0.0
var _footstep_target_surface_mix: float = 0.0
var _footstep_pitch_scale: float = 1.0
var _damage_rng := RandomNumberGenerator.new()
var _damage_overlay_layer: CanvasLayer
var _damage_overlay_tint: ColorRect
var _damage_overlay_noise: TextureRect
var _damage_overlay_alpha: float = 0.0
var _damage_overlay_decay_speed: float = 0.0
var _damage_shake_intensity: float = 0.0
var _damage_shake_decay_speed: float = 9.0
var _damage_fov_push: float = 0.0
var _damage_flicker_time: float = 0.0
var _death_fall_active: bool = false
var _death_fall_tween: Tween
var controls_enabled: bool = true
## Sat on something (a bench in Lesna: town_trip.gd): the mouse still looks round, the
## feet stay where they are.
var seated: bool = false
## The mouse moves your hand, not your eye (a gesture of work: scripts/ui/gesture.gd),
## while anyone holds it (lock_look); what it moved meanwhile is in `gesture_motion`.
var look_locked := false
var _look_locks := {}
var gesture_motion := Vector2.ZERO
## Something heavy in your arms (scripts/ambient/carry.gd): you go at this.
var carry_speed_mult := 1.0
## The PDA held up (scripts/pda/pda.gd): you walk slower.
var pda_speed_mult := 1.0
## Your boots (0..1): mud caked on from the mud (it wears off on the grass, step by step),
## wet through from a puddle, the lake's edge or the snow (dries in a minute or two). The
## feet you see looking down show it (ui/body_view.gd), and so do the prints you leave.
var boots_mud := 0.0
var boots_wet := 0.0
## The surface the last foot came down on (player_controller._surface_under).
var last_step_surface := "grass"

func _ready() -> void:
	name = "Player"
	add_to_group("player")
	_damage_rng.randomize()
	ensure_runtime_setup()
	INSTANCE.input(self).set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func ensure_runtime_setup() -> void:
	_ensure_input_actions()
	_ensure_body()
	_ensure_camera()
	_ensure_body_view()
	_ensure_damage_overlay()
	_remove_barrel_overlay_if_present()
	_ensure_footstep_audio()
	reset_damage_feedback_state()


func _ensure_body() -> void:
	var collider = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collider == null:
		collider = CollisionShape3D.new()
		var capsule = CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = STANCE_CAPSULE[0][1]
		collider.shape = capsule
		collider.position = Vector3(0.0, STANCE_CAPSULE[0][2], 0.0)
		add_child(collider)
	_collider = collider
	if _shapes.is_empty():
		# Standing, crouched, lying: the capsule's bottom stays where it was (0.35 up).
		for dims in STANCE_CAPSULE:
			var cap := CapsuleShape3D.new()
			cap.radius = dims[0]
			cap.height = dims[1]
			_shapes.append(cap)

	_head = get_node_or_null("Head") as Node3D
	if _head == null:
		_head = Node3D.new()
		_head.name = "Head"
		_head.position = _base_head_pos
		add_child(_head)
	else:
		_base_head_pos = _head.position


func _ensure_camera() -> void:
	if _head == null:
		return

	var camera = _head.get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		_head.add_child(camera)
	_camera = camera
	camera.fov = camera_fov
	camera.far = camera_far
	# What a room built in the camp's world shows only to its own eye (its front door, its
	# rain on the glass): building_interior.INVIEW_HIDE_LAYER.
	camera.cull_mask &= ~(1 << 17)
	camera.near = camera_near
	camera.current = true
	_ensure_flashlight()
	# Your breath in the cold, panting when you are spent (scripts/ambient/player_breath.gd).
	if camera.get_node_or_null("PlayerBreath") == null:
		var breath = load("res://scripts/ambient/player_breath.gd").new()
		breath.player = self
		camera.add_child(breath)


## Your legs and boots looking down, the hands when you crawl, your shadow (ui/body_view.gd).
func _ensure_body_view() -> void:
	if get_node_or_null("BodyView") != null:
		return
	var bv: Node = load("res://scripts/ui/body_view.gd").new()
	bv.set("player", self)
	add_child(bv)


func _remove_barrel_overlay_if_present() -> void:
	var layer = get_node_or_null("BarrelLayer")
	if layer != null:
		layer.queue_free()



func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return

	if event is InputEventMouseMotion and INSTANCE.input(self).get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if look_locked:
			# The mouse is the hand's now (a gesture of work, ui/gesture.gd).
			gesture_motion += event.relative
			return
		var invert := invert_vertical_look
		# Options' mouse sensitivity (the machine's), then the warden's own X and Y.
		var sens := 1.0
		if GameSettings != null:
			invert = invert != GameSettings.get_invert_mouse_y()
			sens = GameSettings.get_mouse_sensitivity()
		# Yaw used to be applied twice by accident; the doubled speed is what the game
		# was tuned with, so it is kept as an explicit factor. No acceleration, no easing:
		# the eye goes where the mouse goes, this frame.
		rotate_y(-event.relative.x * mouse_sensitivity * sens * YAW_SENSITIVITY_FACTOR * float(view.get("mouse_x", 1.0)))
		var pitch_input = -event.relative.y
		if invert:
			pitch_input = -pitch_input
		var d: float = pitch_input * mouse_sensitivity * sens * vertical_look_sensitivity_multiplier * float(view.get("mouse_y", 1.0))
		var lim := look_limits()
		_pitch_target = clampf(_pitch_target + d, -lim.x, lim.y)
		_pitch = clampf(_pitch + d, -lim.x, lim.y)
		_mouse_impact += Vector2(0.0, -event.relative.x) * handheld_look_strength
		_mouse_impact.y = clamp(_mouse_impact.y, -0.08, 0.08)

	if event.is_action_pressed("toggle_flashlight"):
		toggle_flashlight()
	if event.is_action("move_crouch") and not event.is_echo():
		_crouch_key(event.is_pressed())

	# Esc is the pause menu (main.gd), which releases and recaptures the mouse.
	# A click recaptures it if something else (alt-tab, a closed window) let it go.
	var click := event as InputEventMouseButton
	if click != null and click.pressed and INSTANCE.input(self).get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		INSTANCE.input(self).set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _physics_process(delta: float) -> void:
	# Put somewhere since the last step (a door walk's tween moves it between them): nothing
	# drawn between the two (_after_physics).
	if _phys_cur != Vector3.INF and global_position.distance_squared_to(_phys_cur) > 1e-10:
		_moved_outside = true
	if seated:
		velocity = Vector3.ZERO
		_update_flashlight_battery(delta)
		_after_physics(delta)
		return
	if collision_mask == 0:
		# Walked by a tween with collisions off (through a doorway, off a porch:
		# interior_manager._walk_body / _walk_up_first): no gravity, no keys, or the body
		# sinks through the floor while it waits there (a door's beat before the step;
		# main gives the keys back every frame no room is open).
		velocity = Vector3.ZERO
		_update_flashlight_battery(delta)
		_after_physics(delta)
		return
	if not controls_enabled:
		velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, ground_deceleration * delta)
		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		_update_flashlight_battery(delta)
		_after_physics(delta)
		return

	var input_vec = INSTANCE.input(self).get_vector("move_left", "move_right", "move_forward", "move_backward")
	var local_dir = Vector3(input_vec.x, 0.0, input_vec.y)
	var move_dir = (global_transform.basis * local_dir).normalized()
	var wants_sprint = INSTANCE.input(self).is_action_pressed("move_sprint") and input_vec.length_squared() > 0.01
	# A sprint gets you up off your knees (if there is room over you).
	if wants_sprint and stance != 0 and is_on_floor():
		_set_stance(0)
	var sprinting = wants_sprint and stance == 0 and not _stamina_locked and stamina > 0.0
	sprint_lower = move_toward(sprint_lower, 1.0 if sprinting else 0.0, delta * 3.0)
	_update_stamina(delta, sprinting)
	# What you walk in slows you (snow, mud, a puddle), and so does being out of breath.
	_surface_t -= delta
	if _surface_t <= 0.0:
		_surface_t = 0.25
		_surface_speed = float(SURFACE_SPEED.get(_surface_under(), 1.0)) if is_on_floor() else _surface_speed
	var winded := 0.9 if _stamina_locked else 1.0
	# Hurt: slower, and on the worst of it no running.
	winded *= lerpf(1.0, 0.78, hurt)
	if hurt > 0.85:
		sprinting = false
	var base_speed: float = sprint_speed if sprinting else move_speed
	if stance == 1:
		base_speed = crouch_speed
	elif stance == 2:
		base_speed = crawl_speed
	var current_speed: float = base_speed * terrain_speed_mult * held_speed_mult * _surface_speed * winded * carry_speed_mult * pda_speed_mult
	var target: Vector2 = Vector2(move_dir.x, move_dir.z) * current_speed
	var hv := Vector2(velocity.x, velocity.z)
	if is_on_floor():
		# On your feet: at once where you mean to go (a turn back too: no skid); let go
		# and you stand, a hand's breadth on.
		if move_dir.length_squared() > 0.001:
			hv = hv.move_toward(target, ground_acceleration * delta)
		else:
			hv = hv.move_toward(Vector2.ZERO, ground_deceleration * delta)
	elif move_dir.length_squared() > 0.001:
		# In the air a little push only (it never brakes you to a stop mid-jump).
		var pushed := hv.move_toward(target, air_acceleration * delta)
		hv = pushed if pushed.length() <= maxf(hv.length(), current_speed) else pushed.normalized() * maxf(hv.length(), current_speed)
	else:
		hv = hv.move_toward(Vector2.ZERO, air_drag * delta)
	velocity.x = hv.x
	velocity.z = hv.y

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif INSTANCE.input(self).is_action_just_pressed("move_jump"):
		if stance != 0:
			# Space gets you up first.
			_set_stance(0)
			velocity.y = 0.0
		else:
			velocity.y = jump_velocity
	else:
		velocity.y = 0.0

	move_and_slide()
	_hold_off_branches(delta)
	_hold_off_far_trees()
	_update_flashlight_battery(delta)
	_after_physics(delta)


## A spruce's lower branches hold you off (world_generator.spruce_reach): only its trunk
## is solid, so a walk into one put your eyes in its needles (4. 11.). Its skirt's reach at
## your eyes (and a hand lower) and a little more: you stop at the tips as at a wall; stood
## up under one you are eased out. Crouched you still get in under it. (A tall one's lowest
## rim is over your head: its boughs hang past it, and it let you walk in up to the trunk.)
const BRANCH_MARGIN := 0.14
## Your eyes under this over the tree's foot: you have ducked under its boughs.
const BRANCH_DUCK := 1.1
const BRANCH_EASE := 3.5
var _branch_q: PhysicsShapeQueryParameters3D


## Past the fence the trees have no bodies (ambient/far_trees.gd): you stop at their trunks all
## the same, and slide round them.
func _hold_off_far_trees() -> void:
	var out: Vector2 = FAR_TREES.way_out(global_position, 0.36)
	if out == Vector2.ZERO:
		return
	move_and_collide(Vector3(out.x, 0.0, out.y))
	var n := out.normalized()
	var hv := Vector2(velocity.x, velocity.z)
	var inward := hv.dot(-n)
	if inward > 0.0:
		hv += n * inward
		velocity.x = hv.x
		velocity.z = hv.y


func _hold_off_branches(delta: float) -> void:
	if _camera == null or not is_inside_tree():
		return
	if _branch_q == null:
		var ball := SphereShape3D.new()
		ball.radius = 3.4
		_branch_q = PhysicsShapeQueryParameters3D.new()
		_branch_q.shape = ball
		_branch_q.exclude = [get_rid()]
	var eye_y := global_position.y + _base_head_pos.y - _stance_drop
	_branch_q.collision_mask = collision_mask
	_branch_q.transform = Transform3D(Basis.IDENTITY, Vector3(global_position.x, eye_y - 0.6, global_position.z))
	for hit in get_world_3d().direct_space_state.intersect_shape(_branch_q, 12):
		var tree = hit.get("collider")
		if not (tree is StaticBody3D) or int((tree as Node).get_meta("tree_kind", -1)) != WORLD_GEN.TREE_KIND_SPRUCE:
			continue
		var b: Basis = (tree as Node3D).global_transform.basis
		var base: Vector3 = (tree as Node3D).global_position
		var reach := 0.0
		for dy in [0.0, -0.18]:
			var over: float = eye_y + dy - base.y
			reach = maxf(reach, WORLD_GEN.spruce_reach(over / maxf(b.y.length(), 0.01), over < BRANCH_DUCK))
		if reach <= 0.0:
			continue
		reach = reach * b.x.length() + BRANCH_MARGIN
		var flat := Vector2(global_position.x - base.x, global_position.z - base.z)
		var d := flat.length()
		if d >= reach:
			continue
		var out := flat / d if d > 0.001 else Vector2(1.0, 0.0)
		var hv := Vector2(velocity.x, velocity.z)
		var push := minf(reach - d, maxf(BRANCH_EASE * delta, hv.length() * delta + 0.002))
		move_and_collide(Vector3(out.x, 0.0, out.y) * push)
		var inward := hv.dot(-out)
		if inward > 0.0:
			hv += out * inward
			velocity.x = hv.x
			velocity.z = hv.y


## After every physics step: where the body is now (the head is drawn between this and
## the last), the steps it took on the ground, the landing.
func _after_physics(delta: float) -> void:
	_phys_prev = _phys_cur if _phys_cur != Vector3.INF and not _moved_outside else global_position
	_phys_cur = global_position
	_moved_outside = false
	_step_prev = _step_cur
	var moved := Vector2(_phys_cur.x - _phys_prev.x, _phys_cur.z - _phys_prev.z).length()
	if moved > 1.5:
		# Put somewhere (a door, a teleport): no walk, no glide.
		_phys_prev = _phys_cur
		moved = 0.0
	var speed := Vector2(velocity.x, velocity.z).length()
	# One stop belongs to one physics tick. Sampling this on every redraw
	# quadrupled the dip at 144 Hz, even refresh_head() kicked it again.
	if not controls_enabled or seated or collision_mask == 0 or not is_on_floor():
		_was_moving = 0.0
	elif speed < 0.3:
		if _was_moving > 1.5:
			var load_ratio := clampf((_was_moving - 1.5) / maxf(0.1, sprint_speed - 1.5), 0.0, 1.0)
			_spring_v -= lerpf(0.06, 0.46, load_ratio) * float(view.get("bob", 1.0))
		_was_moving = 0.0
	else:
		_was_moving = lerpf(_was_moving, speed, 1.0 - exp(-12.0 * delta))
	if is_on_floor() and speed > FOOTSTEP_MIN_AUDIBLE_SPEED and controls_enabled and not seated:
		var run := clampf((speed - move_speed) / maxf(0.1, sprint_speed - move_speed), 0.0, 1.0)
		var stride := lerpf(stride_walk, stride_run, run) * (0.7 if stance != 0 else 1.0)
		var before := floorf(_step_cur)
		_step_cur += moved / stride
		if floorf(_step_cur) > before:
			_foot_down(clampf(speed / sprint_speed, 0.0, 1.2))
	elif speed < 0.05:
		# Standing: the stride ends on the nearest foot, so the next step starts clean.
		var settle := roundf(_step_cur * 2.0) * 0.5
		_step_cur = move_toward(_step_cur, settle, delta * 2.0)
	_check_landing()
	boots_wet = maxf(0.0, boots_wet - delta / 90.0)
	_update_damage_visuals(delta)


## A foot comes down: its sound (by what is under it) and the head's dip with it.
func _foot_down(motion: float) -> void:
	# The step lands: the head drops and nods on its springs (a walk 0.7 of a run's), and a
	# run's heavier nod on its own spring on top (_update_head).
	var strength := clampf(0.5 + 0.5 * motion / 0.5, 0.5, 1.2) * (0.6 if stance != 0 else 1.0)
	var bob := float(view.get("bob", 1.0))
	_spring_v -= (step_kick_strength * (0.6 + motion) * 4.0 + STEP_DIP * strength * 0.6) * bob
	_step_nod_v -= STEP_NOD * strength * bob
	_run_nod_v -= RUN_NOD_KICK * _run_k
	_play_step(motion)
	match last_step_surface:
		"mud":
			boots_mud = minf(1.0, boots_mud + 0.1)
			boots_wet = minf(1.0, boots_wet + 0.05)
		"puddle":
			boots_wet = 1.0
		"snow":
			boots_wet = minf(1.0, boots_wet + 0.08)
		"wood", "gravel":
			boots_mud = maxf(0.0, boots_mud - 0.02)
		_:
			boots_mud = maxf(0.0, boots_mud - 0.008)
	foot_fell.emit(int(floorf(_step_cur)) % 2 == 0)


## Every frame (the eye is never moved in steps): the head between the last two physics
## positions, the bob, the lean, the stance, the look and its Build shift, the torch.
func _process(delta: float) -> void:
	_view_t -= delta
	if _view_t <= 0.0:
		_view_t = 0.5
		view = PROFILES.profile_body()
	if not _death_fall_active:
		_update_head_motion(delta)
	_update_flashlight_effect(delta)
	_apply_projection()


func _ensure_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_backward", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("move_jump", KEY_SPACE)
	_add_key_action("move_sprint", KEY_SHIFT)
	# Crouch (held or toggled: Options); twice quickly down on your belly, a place you
	# stay in until Ctrl or Space gets you up (a long hold would clash with holding it to
	# stay crouched).
	_add_key_action("move_crouch", KEY_CTRL)
	_add_key_action("toggle_flashlight", KEY_F) # yours alone, day and night
	_add_key_action("toggle_interior_light", KEY_L)


func _add_key_action(action_name: String, keycode: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	for event in InputMap.action_get_events(action_name):
		if event is InputEventKey and event.physical_keycode == keycode:
			return

	var key_event = InputEventKey.new()
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action_name, key_event)


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if not controls_enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		_force_footstep_silence(true)


## Work by a gesture (maintenance_controller, day_events): the mouse is the hand's while
## `who` holds it. take_gesture_motion() hands over what it moved since the last call.
func lock_look(who: String, on: bool) -> void:
	if on:
		_look_locks[who] = true
	else:
		_look_locks.erase(who)
	look_locked = not _look_locks.is_empty()
	if not look_locked:
		gesture_motion = Vector2.ZERO


func take_gesture_motion() -> Vector2:
	var m := gesture_motion
	gesture_motion = Vector2.ZERO
	return m


## Up (y) and down (x) as far as the eye goes, in radians. Up stops while the picture's
## top edge is still under the zenith (2° short): the sky panorama and the cloud deck
## pinch to a star there (seen in the first shots looking 68° up). So the wider the FOV,
## the less far up (72°: 57°, 90°: 47°); the crowns and the sky are always in it.
func look_limits() -> Vector2:
	var h := deg_to_rad(float(view.get("fov", camera_fov)) + 4.0) * 0.5
	var s := deg_to_rad(build_shift_degrees)
	var up := deg_to_rad(88.0) - atan(tan(h) + tan(s)) + s
	return Vector2(deg_to_rad(look_down_limit_degrees), clampf(up, deg_to_rad(30.0), deg_to_rad(vertical_look_limit_degrees)))


## Where you really look (the middle of the picture: the eye's turn and Build's shift).
func look_basis() -> Basis:
	if _camera == null:
		return global_basis
	return _camera.global_basis.orthonormalized() * Basis(Vector3.RIGHT, _shift)


## Ctrl: down and up. Held (the default) you are crouched while it is down; toggled, a
## press goes down and the next up. Twice quickly: on your belly, until Ctrl or Space.
func _crouch_key(pressed: bool) -> void:
	if not controls_enabled or seated:
		return
	var toggle := bool(view.get("crouch_toggle", false))
	var now := Time.get_ticks_msec()
	if pressed:
		_crouch_held = true
		if now - _crouch_tap_ms < CROUCH_DOUBLE_MS and stance != 2:
			_set_stance(2)
			_crouch_tap_ms = -100000
			return
		_crouch_tap_ms = now
		if stance == 2:
			_set_stance(1)
		elif toggle and stance == 1:
			_set_stance(0)
		else:
			_set_stance(1)
	else:
		_crouch_held = false
		if not toggle and stance == 1:
			_set_stance(0)


## To a stance, if there is room for it (getting up under a table you stay down). `sec` > 0:
## the head goes there in that time on an S-curve (up off the knees on the way out of a tent),
## not as a key press puts it.
func set_stance(s: int, sec := 0.0) -> void:
	var was := stance
	var drop := _stance_drop
	var kick := _spring_v
	_set_stance(s)
	if sec > 0.0 and stance != was:
		_spring_v = kick
		_drop_ease = [drop, sec, 0.0]


## The head drawn now from where the body and its steps are (a walk handed on from a room:
## its first frame in the camp is this one, already drawn before the walk began).
func refresh_head() -> void:
	if not _death_fall_active:
		_update_head_motion(0.0)


## A stance change on a curve: [drop at the start, seconds, seconds gone]; [] none.
var _drop_ease: Array = []


func _set_stance(s: int) -> void:
	s = clampi(s, 0, 2)
	if s == stance:
		return
	if s < stance and not _room_for(s):
		return
	stance = s
	if _collider != null and _shapes.size() == 3:
		_collider.shape = _shapes[s]
		_collider.position = Vector3(0.0, float(STANCE_CAPSULE[s][2]), 0.0)
	# Going down: a little give in the knees.
	_spring_v -= 0.25 if s > 0 else -0.1


func _room_for(s: int) -> bool:
	if not is_inside_tree() or _shapes.size() < 3:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shapes[s]
	q.transform = Transform3D(Basis(), global_position + Vector3(0.0, float(STANCE_CAPSULE[s][2]) + 0.02, 0.0))
	q.exclude = [get_rid()]
	q.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func set_grid_manager(grid_manager: Node) -> void:
	_grid_manager = grid_manager


## Dusk to dawn (main): the cell is spent while the torch is lit. At the night's end it is full
## and stays so through the day (the HUD's gauge turns into the day's: hud_manager).
func set_torch_night(night: bool) -> void:
	if night == _night:
		return
	_night = night
	if not night:
		flashlight_battery = 1.0


func is_torch_night() -> bool:
	return _night


## The switch under your thumb.
func torch_click(on: bool) -> void:
	if _torch_snd == null:
		_torch_snd = AudioStreamPlayer.new()
		_torch_snd.name = "TorchClick"
		_torch_snd.volume_db = TORCH_CLICK_DB
		add_child(_torch_snd)
	_torch_snd.stream = TORCH_ON if on else TORCH_OFF
	_torch_snd.pitch_scale = randf_range(0.97, 1.03)
	_torch_snd.play()


func is_flashlight_active() -> bool:
	return _flashlight_active


## The torch shorts out: a moment of surging and crackling (it was a plain switch off, as
## if you had done it yourself: the user 5. 11.), dead for `seconds`, then it catches again
## over `back` seconds, flickering.
func torch_blackout(seconds: float, back := 1.1) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _torch_back_until:
		return
	_torch_fail_at = now
	_torch_dark_until = now + float(TORCH_FAIL.size()) / 12.0 + seconds
	_torch_back_until = _torch_dark_until + back
	var p := AudioStreamPlayer.new()
	p.stream = TORCH_SHORT
	p.volume_db = -6.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	# The kick of it in the hand.
	_mouse_impact += Vector2(randf_range(-0.012, 0.012), 0.012)


## The torch dead in your hand now, or still catching (torch_blackout): it lights nothing
## for the night's things till it is steady again.
func torch_dark() -> bool:
	return Time.get_ticks_msec() / 1000.0 < _torch_back_until


## F: the torch on or off, in the camp or in a room (interior_torch.gd passes it on).
func toggle_flashlight() -> void:
	if not torch_carried:
		return
	if not torch_switch and flashlight_battery <= 0.02:
		# A flat cell: the switch goes, nothing comes.
		torch_click(true)
		return
	torch_switch = not torch_switch
	_refresh_flashlight_state()
	torch_click(torch_switch)


## A room's eye holds the torch (interior_torch.gd, every frame the room is open and the switch
## is on): these same lights at `xf` in the world. The rooms stand in the camp's own world, so its
## beam goes on out of their windows (playtest 14. 11.: the room's own beam, a second torch,
## lit the room only and was lost on the glass).
var _held_xf := Transform3D()
var _held_frame := -10


func hold_torch(xf: Transform3D) -> void:
	_held_xf = xf
	_held_frame = Engine.get_process_frames()


func _torch_held() -> bool:
	return Engine.get_process_frames() - _held_frame <= 1


func play_damage_feedback(tier: int, _damage_amount: int, fatal: bool = false) -> void:
	var clamped_tier = clampi(tier, DAMAGE_TIER_SMALL, DAMAGE_TIER_LETHAL)
	_damage_overlay_alpha = maxf(_damage_overlay_alpha, float(DAMAGE_TIER_ALPHA[clamped_tier]))
	_damage_overlay_decay_speed = lerpf(1.2, 0.20, float(clamped_tier) / float(DAMAGE_TIER_LETHAL))
	_damage_shake_intensity = maxf(_damage_shake_intensity, float(DAMAGE_TIER_SHAKE[clamped_tier]))
	_damage_shake_decay_speed = lerpf(8.2, 1.2, float(clamped_tier) / float(DAMAGE_TIER_LETHAL))
	_damage_fov_push = maxf(_damage_fov_push, float(DAMAGE_TIER_FOV_PUSH[clamped_tier]))
	_damage_flicker_time = 0.0

	var kick = float(DAMAGE_TIER_HIT_KICK[clamped_tier])
	_mouse_impact.x += _damage_rng.randf_range(-kick, kick)
	_mouse_impact.y += _damage_rng.randf_range(-kick, kick)
	_mouse_impact.x = clampf(_mouse_impact.x, -0.18, 0.18)
	_mouse_impact.y = clampf(_mouse_impact.y, -0.16, 0.16)
	_current_tilt += _damage_rng.randf_range(-kick * 0.8, kick * 0.8)
	_current_tilt = clampf(_current_tilt, -0.16, 0.16)

	if fatal:
		_damage_overlay_alpha = maxf(_damage_overlay_alpha, 0.82)
		_damage_overlay_decay_speed = 0.14
		_damage_shake_intensity = maxf(_damage_shake_intensity, 0.075)
		_damage_shake_decay_speed = 0.85
		_damage_fov_push = maxf(_damage_fov_push, 4.8)

	_sync_damage_overlay_visual()
	# The hit in the hands too (a pad): a small one a knock, the worst the heavy motor long.
	var k := float(clamped_tier) / float(DAMAGE_TIER_LETHAL)
	_rumble(0.3 + 0.5 * k, 0.15 + 0.85 * k if not fatal else 1.0, 0.14 + 0.32 * k if not fatal else 0.7)


## Something heavy landing near (the god cursor's drops): the view shakes, nothing hurts.
func ground_shake(amount: float) -> void:
	if amount <= 0.0:
		return
	_damage_shake_intensity = maxf(_damage_shake_intensity, amount)
	_damage_shake_decay_speed = 0.9
	_rumble(0.0, clampf(amount * 12.0, 0.0, 0.8), 0.35)


func _rumble(weak: float, strong: float, sec: float) -> void:
	var pad := PAD.node()
	if pad != null:
		pad.rumble(weak, strong, sec)


func play_death_fall() -> float:
	if _death_fall_active:
		return DEATH_FALL_DURATION + DEATH_FALL_HOLD_SEC
	_death_fall_active = true
	_force_footstep_silence(true)
	if _death_fall_tween != null and is_instance_valid(_death_fall_tween):
		_death_fall_tween.kill()

	play_damage_feedback(DAMAGE_TIER_LETHAL, 999, true)
	_mouse_impact = Vector2.ZERO
	_current_tilt = 0.0
	_pitch = 0.0
	_pitch_target = 0.0

	if _head != null:
		_death_fall_tween = create_tween()
		_death_fall_tween.set_parallel(true)
		_death_fall_tween.set_trans(Tween.TRANS_CUBIC)
		_death_fall_tween.set_ease(Tween.EASE_IN)
		var head_target_pos = _base_head_pos + Vector3(-0.20, -1.30, 0.58)
		var head_target_rot = Vector3(deg_to_rad(83.0), deg_to_rad(-8.0), deg_to_rad(-68.0))
		_death_fall_tween.tween_property(_head, "position", head_target_pos, DEATH_FALL_DURATION)
		_death_fall_tween.tween_property(_head, "rotation", head_target_rot, DEATH_FALL_DURATION)
		_death_fall_tween.tween_property(self, "rotation:z", deg_to_rad(-14.0), DEATH_FALL_DURATION)
		if _camera != null:
			_death_fall_tween.tween_property(_camera, "fov", camera_fov + 14.0, DEATH_FALL_DURATION)

	return DEATH_FALL_DURATION + DEATH_FALL_HOLD_SEC


func reset_damage_feedback_state(clear_overlay: bool = false) -> void:
	if _death_fall_tween != null and is_instance_valid(_death_fall_tween):
		_death_fall_tween.kill()
	_death_fall_tween = null
	_death_fall_active = false
	_damage_overlay_alpha = 0.0
	_damage_overlay_decay_speed = 0.0
	_damage_shake_intensity = 0.0
	_damage_shake_decay_speed = 9.0
	_damage_fov_push = 0.0
	_damage_flicker_time = 0.0
	_mouse_impact = Vector2.ZERO
	_current_tilt = 0.0
	_pitch = 0.0
	_pitch_target = 0.0

	_shift = 0.0
	_was_moving = 0.0
	_walk_amp = 0.0
	_run_k = 0.0
	_run_roll = 0.0
	_run_nod = 0.0
	_run_nod_v = 0.0
	_yaw_rate = 0.0
	_yaw_last = INF
	_phys_prev = Vector3.INF
	_phys_cur = Vector3.INF
	_spring_y = 0.0
	_step_nod = 0.0
	_step_nod_v = 0.0
	_spring_v = 0.0
	if _head != null:
		_head.position = _base_head_pos
		_head.rotation = Vector3.ZERO
	if _camera != null:
		_camera.fov = camera_fov
		_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	rotation.z = 0.0

	if clear_overlay:
		if _damage_overlay_layer != null and is_instance_valid(_damage_overlay_layer):
			_damage_overlay_layer.queue_free()
		_damage_overlay_layer = null
		_damage_overlay_tint = null
		_damage_overlay_noise = null
		return

	_sync_damage_overlay_visual()


func _ensure_damage_overlay() -> void:
	if _damage_overlay_layer == null or not is_instance_valid(_damage_overlay_layer):
		_damage_overlay_layer = CanvasLayer.new()
		_damage_overlay_layer.name = "DamageOverlayLayer"
		_damage_overlay_layer.layer = 160
		add_child(_damage_overlay_layer)

	var root := _damage_overlay_layer.get_node_or_null("Root") as Control
	if root == null:
		root = Control.new()
		root.name = "Root"
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_damage_overlay_layer.add_child(root)

	_damage_overlay_tint = root.get_node_or_null("DamageTint") as ColorRect
	if _damage_overlay_tint == null:
		_damage_overlay_tint = ColorRect.new()
		_damage_overlay_tint.name = "DamageTint"
		_damage_overlay_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
		_damage_overlay_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_damage_overlay_tint.color = Color(0.58, 0.03, 0.03, 0.0)
		root.add_child(_damage_overlay_tint)

	_damage_overlay_noise = root.get_node_or_null("DamageNoise") as TextureRect
	if _damage_overlay_noise == null:
		_damage_overlay_noise = TextureRect.new()
		_damage_overlay_noise.name = "DamageNoise"
		_damage_overlay_noise.set_anchors_preset(Control.PRESET_FULL_RECT)
		_damage_overlay_noise.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_damage_overlay_noise.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_damage_overlay_noise.stretch_mode = TextureRect.STRETCH_TILE
		_damage_overlay_noise.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_damage_overlay_noise.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_damage_overlay_noise.texture = _build_damage_noise_texture()
		_damage_overlay_noise.modulate = Color(0.76, 0.08, 0.08, 0.0)
		root.add_child(_damage_overlay_noise)

	_sync_damage_overlay_visual()


func _build_damage_noise_texture() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var local_rng := RandomNumberGenerator.new()
	local_rng.randomize()
	for y in range(64):
		for x in range(64):
			var edge = absf(float(x - 32)) / 32.0 + absf(float(y - 32)) / 32.0
			var chance = clampf(0.22 + (edge * 0.32), 0.0, 0.86)
			if local_rng.randf() > chance:
				continue
			var dark = local_rng.randf_range(0.10, 0.32)
			var alpha = local_rng.randf_range(0.12, 0.86)
			img.set_pixel(x, y, Color(0.66 - dark, 0.04, 0.04, alpha))
	return ImageTexture.create_from_image(img)


func _update_damage_visuals(delta: float) -> void:
	if _damage_overlay_alpha > 0.0:
		_damage_overlay_alpha = move_toward(_damage_overlay_alpha, 0.0, maxf(0.02, _damage_overlay_decay_speed) * delta)
	if _damage_shake_intensity > 0.0:
		_damage_shake_intensity = move_toward(_damage_shake_intensity, 0.0, maxf(0.1, _damage_shake_decay_speed) * delta)
	if _damage_fov_push > 0.0:
		_damage_fov_push = move_toward(_damage_fov_push, 0.0, 4.8 * delta)

	if _damage_overlay_alpha > 0.001:
		_damage_flicker_time += delta * (7.0 + (_damage_shake_intensity * 120.0))
		if _damage_overlay_noise != null:
			var flicker = 0.62 + (sin(_damage_flicker_time * 2.6) * 0.18) + (sin(_damage_flicker_time * 5.1) * 0.12)
			_damage_overlay_noise.modulate.a = clampf(_damage_overlay_alpha * flicker, 0.0, 1.0)
			_damage_overlay_noise.position = Vector2(
				sin(_damage_flicker_time * 1.7) * 18.0,
				cos(_damage_flicker_time * 2.3) * 12.0
			)
	else:
		_damage_flicker_time = 0.0

	if _death_fall_active and _damage_overlay_alpha < 0.18:
		_damage_overlay_alpha = 0.18

	_sync_damage_overlay_visual()


func _sync_damage_overlay_visual() -> void:
	if _damage_overlay_layer == null or not is_instance_valid(_damage_overlay_layer):
		return
	if _damage_overlay_tint != null:
		_damage_overlay_tint.color = Color(0.58, 0.03, 0.03, clampf(_damage_overlay_alpha, 0.0, 1.0))
	if _damage_overlay_noise != null and _damage_overlay_alpha <= 0.001:
		_damage_overlay_noise.modulate.a = 0.0


func _update_head_motion(delta: float) -> void:
	if _head == null:
		return
	if _death_fall_active:
		return
	var k_look := 1.0 - exp(-vertical_look_smoothing * delta)
	_pitch = lerpf(_pitch, _pitch_target, k_look)

	# Between the last two physics steps (frames at 50, physics at 60): the body's place
	# and the steps' count as they are at this frame's moment.
	var frac := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var interp := Vector3.ZERO
	var phase := _step_cur
	if _phys_cur != Vector3.INF and global_position.distance_squared_to(_phys_cur) < 1e-10:
		interp = _phys_prev.lerp(_phys_cur, frac) - _phys_cur
		phase = lerpf(_step_prev, _step_cur, frac)
	else:
		# Moved outside physics (a door walk's tween, a seat): that is where it is, and the
		# next physics step draws nothing between (the walk out of a tent shook: every frame
		# after a physics step was drawn a part of a frame behind, playtest 14. 11.).
		_phys_prev = global_position
		_phys_cur = global_position
		_moved_outside = true

	var speed := Vector2(velocity.x, velocity.z).length()
	var grounded := is_on_floor()
	var bob_k := float(view.get("bob", 1.0))
	var target_amp := clampf(speed / maxf(sprint_speed, 0.001), 0.0, 1.2) if grounded and speed > FOOTSTEP_MIN_AUDIBLE_SPEED and controls_enabled else 0.0
	_walk_amp = lerpf(_walk_amp, target_amp, 1.0 - exp(-(9.0 if target_amp > _walk_amp else 6.0) * delta))
	# A run's bob is bigger; lying down there is hardly one.
	var run := clampf((speed - move_speed) / maxf(0.1, sprint_speed - move_speed), 0.0, 1.0)
	var amp_y := lerpf(bob_vertical, bob_vertical_run, run) * (0.55 if stance == 1 else (0.25 if stance == 2 else 1.0))
	var walk := clampf(_walk_amp / 0.75, 0.0, 1.0) * bob_k
	# The head is lowest as a foot comes down (a whole step), highest between them;
	# side to side once every two steps, over the foot that bears it.
	var fr := phase - floorf(phase)
	var bob_y := -amp_y * (0.5 + 0.5 * cos(TAU * fr)) * walk
	var bob_x := sin(PI * phase) * bob_horizontal * lerpf(1.0, 1.25, run) * walk
	# A sprint carries the body's weight into the view (playtest 25. 10.): every foot that
	# lands kicks the head's nod spring (_foot_down), soft and heavy, so it dips and comes
	# back up on its own instead of jerking; the head rolls over the foot that bears it,
	# once every two steps. (Not a fast wobble on top: "like being shaken, up and down,
	# linear and mad fast" was the first try of it.) All of it under Options' bob.
	_run_k = run * walk
	# The roll over the bearing foot at a walk too (GREED's), a run's on top.
	_run_roll = sin(PI * phase) * (RUN_ROLL * _run_k + WALK_ROLL * walk)
	# The head's springs (the run's nod, the step's nod, the body's: a foot down, a landing,
	# a stance) in small steps and at most a tenth of a second a frame: a long frame threw
	# them whole (a hitch jolted the head to its stops; at a fast clock the speeds ran off to
	# infinity and the view went NaN, 4. 11. tools/soak_check).
	var ns := clampi(ceili(minf(delta, 0.1) / 0.01), 1, 10)
	var nh := minf(delta, 0.1) / float(ns)
	for _i in ns:
		_run_nod_v += (-RUN_NOD_K * _run_nod - RUN_NOD_DAMP * _run_nod_v) * nh
		_run_nod = clampf(_run_nod + _run_nod_v * nh, -0.06, 0.03)
		_step_nod_v += (-STEP_NOD_W * STEP_NOD_W * _step_nod - 2.0 * STEP_NOD_ZETA * STEP_NOD_W * _step_nod_v) * nh
		_step_nod = clampf(_step_nod + _step_nod_v * nh, -0.05, 0.02)
		_spring_v += (-170.0 * _spring_y - 17.0 * _spring_v) * nh
		_spring_y = clampf(_spring_y + _spring_v * nh, -0.22, 0.08)
	if not (is_finite(_spring_v) and is_finite(_run_nod_v) and is_finite(_step_nod_v)):
		_spring_v = 0.0
		_spring_y = 0.0
		_run_nod_v = 0.0
		_run_nod = 0.0
		_step_nod_v = 0.0
		_step_nod = 0.0

	_idle_noise_time += delta * (1.8 + (_walk_amp * 2.2))
	var idle_roll = sin(_idle_noise_time * 1.7) * handheld_idle_strength
	var idle_pitch = cos(_idle_noise_time * 1.3) * handheld_idle_strength * 0.65

	# The steps are one at a time now (_foot_down); the old loops stay silent.
	_force_footstep_silence(true)

	_mouse_impact = _mouse_impact.move_toward(Vector2.ZERO, handheld_return * delta)
	_bob_offset = Vector3(bob_x, bob_y, 0.0)
	if not _drop_ease.is_empty():
		_drop_ease[2] = float(_drop_ease[2]) + delta
		var k := clampf(float(_drop_ease[2]) / maxf(0.01, float(_drop_ease[1])), 0.0, 1.0)
		_stance_drop = lerpf(float(_drop_ease[0]), float(STANCE_DROP[stance]), k * k * (3.0 - 2.0 * k))
		if k >= 1.0:
			_drop_ease = []
	else:
		_stance_drop = lerpf(_stance_drop, float(STANCE_DROP[stance]), 1.0 - exp(-7.0 * delta))
	var damage_pos_jitter := Vector3.ZERO
	var damage_rot_jitter := Vector2.ZERO
	if _damage_shake_intensity > 0.0001:
		damage_pos_jitter = Vector3(
			_damage_rng.randf_range(-0.20, 0.20),
			_damage_rng.randf_range(-0.24, 0.18),
			_damage_rng.randf_range(-0.12, 0.12)
		) * _damage_shake_intensity
		damage_rot_jitter = Vector2(
			_damage_rng.randf_range(-0.9, 0.9),
			_damage_rng.randf_range(-0.8, 0.8)
		) * _damage_shake_intensity
	# The interpolation is in the world; the head is the body's child (turned with it).
	var interp_local := global_basis.inverse() * interp
	_head.position = _base_head_pos + interp_local + _bob_offset + Vector3(0.0, _spring_y * bob_k - _stance_drop, 0.0) + damage_pos_jitter + gait_pos * bob_k

	# The look: Build's shift of the picture for the first part (eased in), the eye's turn
	# for the rest; together they are exactly where the mouse put it (_apply_projection).
	var shift_max := deg_to_rad(build_shift_degrees)
	_shift = shift_max * tanh(_pitch / shift_max) if shift_max > 0.0001 else 0.0
	var visual_pitch := _pitch - _shift
	var jitter_roll = sin(_idle_noise_time * 2.4) * handheld_idle_strength * 0.4
	var jitter_pitch = cos(_idle_noise_time * 2.1) * handheld_idle_strength * 0.4
	var buff := _wind_buffet(delta) * bob_k
	_head.rotation.x = visual_pitch + _mouse_impact.x + idle_pitch + jitter_pitch + damage_rot_jitter.x + _run_nod + _step_nod + buff.x

	# The lean (Options "Lean"): into a sidestep, and a little into a quick turn.
	var yaw := rotation.y
	if _yaw_last != INF and delta > 0.0:
		_yaw_rate = lerpf(_yaw_rate, wrapf(yaw - _yaw_last, -PI, PI) / delta, 1.0 - exp(-14.0 * delta))
	_yaw_last = yaw
	var lean_k := float(view.get("lean", 1.0))
	var strafe = INSTANCE.input(self).get_axis("move_right", "move_left") * base_tilt_amount * clampf(_walk_amp * 1.6, 0.0, 1.0) if controls_enabled else 0.0
	var turn := clampf(_yaw_rate * rotation_tilt_amount, -0.045, 0.045)
	_current_tilt = lerpf(_current_tilt, (strafe + turn) * lean_k, 1.0 - exp(-tilt_smoothing * delta))
	# Hurt: the view sways and droops, and limps with the steps.
	_hurt_t += delta
	var hurt_roll := (sin(_hurt_t * 0.9) * 0.035 + sin(_hurt_t * 2.3) * 0.01) * hurt
	_head.rotation.x += (-0.035 - 0.02 * sin(_hurt_t * 0.6) - 0.025 * absf(_bob_offset.y) * 10.0) * hurt
	_head.rotation.z = _mouse_impact.y + idle_roll + jitter_roll + _current_tilt + damage_rot_jitter.y + hurt_roll + _run_roll + gait_rot.z * bob_k + buff.y
	_head.rotation.x += gait_rot.x * bob_k
	_head.rotation.y = gait_rot.y * bob_k
	if _camera != null:
		# A little wider in a run.
		var fov_base := float(view.get("fov", camera_fov))
		var target_fov := fov_base + _damage_fov_push + sprint_lower * 4.0
		_camera.fov = lerpf(_camera.fov, target_fov, 1.0 - exp(-9.0 * delta))


## The storm leaning on you (Richard 24. 11.: "kamera shake"): out in it the gusts push the
## head about, slow swaying shoves on a couple of overlaid waves, never a jitter; nothing in a
## room or the menu. (pitch, roll) in radians.
func _wind_buffet(delta: float) -> Vector2:
	var want := 0.0
	var scene := INSTANCE.main_of(self)
	# (`== true`: a harness's scene has no `_menu_mode`, and bool(null) is an error.)
	if scene != null and scene.get("_menu_mode") != true and not (scene.has_method("_is_any_interior_open") and scene.call("_is_any_interior_open") == true):
		var wv = scene.get("_weather_visuals")
		if wv != null and wv.has_method("buffet"):
			want = float(wv.call("buffet"))
	_buffet = lerpf(_buffet, want, 1.0 - exp(-(2.5 if want > _buffet else 1.2) * delta))
	if _buffet < 0.002:
		return Vector2.ZERO
	_buffet_t += delta * (0.8 + _buffet * 1.6)
	var roll := (sin(_buffet_t * 1.3) * 0.6 + sin(_buffet_t * 3.1 + 1.7) * 0.3 + sin(_buffet_t * 5.3 + 0.4) * 0.1) * BUFFET_ROLL
	var pitch := (sin(_buffet_t * 1.7 + 2.2) * 0.65 + sin(_buffet_t * 4.1 + 0.9) * 0.35) * BUFFET_PITCH
	return Vector2(pitch, roll) * _buffet


## The camera's picture: with Build's shift a frustum moved up or down (the verticals stay
## upright), else the plain perspective. Kept the same size as the FOV says.
func _apply_projection() -> void:
	if _camera == null:
		return
	if _death_fall_active or absf(_shift) < 0.0005:
		if _camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
			_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	var n := _camera.near
	_camera.projection = Camera3D.PROJECTION_FRUSTUM
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.size = 2.0 * n * tan(deg_to_rad(_camera.fov) * 0.5)
	_camera.frustum_offset = Vector2(0.0, n * tan(_shift))


func _ensure_flashlight() -> void:
	if _head == null:
		return

	# Remove legacy ground fill if it exists from a previous run.
	var old_ground_fill = _head.get_node_or_null("FlashlightGroundFill")
	if old_ground_fill != null:
		old_ground_fill.queue_free()

	# Tight cone SpotLight3D — the actual flashlight beam.
	_flashlight = _head.get_node_or_null("Flashlight") as SpotLight3D
	if _flashlight == null:
		_flashlight = SpotLight3D.new()
		_flashlight.name = "Flashlight"
		_head.add_child(_flashlight)
	_flashlight.position = Vector3(0.18, -0.08, -0.22)
	_flashlight.rotation = Vector3(deg_to_rad(-25.0), 0.0, 0.0)
	_flashlight.light_energy = flashlight_energy
	_flashlight.light_cull_mask = TORCH_LIGHT_MASK
	_flashlight.spot_range = flashlight_range
	_flashlight.spot_attenuation = flashlight_attenuation
	# The old bulb's beam: its picture, its yellow, its cone (scripts/torch_beam.gd).
	TORCH_BEAM.dress(_flashlight)

	# The dim halo round the hot spot.
	_flashlight_halo = _head.get_node_or_null("FlashlightHalo") as SpotLight3D
	if _flashlight_halo == null:
		_flashlight_halo = SpotLight3D.new()
		_flashlight_halo.name = "FlashlightHalo"
		_head.add_child(_flashlight_halo)
	_flashlight_halo.light_color = TORCH_BEAM.HALO_COLOR
	_flashlight_halo.light_energy = flashlight_halo_energy
	_flashlight_halo.light_cull_mask = TORCH_LIGHT_MASK
	_flashlight_halo.spot_range = flashlight_range * 0.65
	_flashlight_halo.spot_angle = flashlight_halo_angle
	_flashlight_halo.spot_attenuation = 1.6
	_flashlight_halo.shadow_enabled = false

	# Tiny near-player fill so the immediate area isn't pitch black.
	_flashlight_fill = _head.get_node_or_null("FlashlightFill") as OmniLight3D
	if _flashlight_fill == null:
		_flashlight_fill = OmniLight3D.new()
		_flashlight_fill.name = "FlashlightFill"
		_head.add_child(_flashlight_fill)
	_flashlight_fill.position = FILL_AT
	_flashlight_fill.light_color = Color(1.0, 0.94, 0.82)
	_flashlight_fill.light_energy = flashlight_fill_energy
	_flashlight_fill.light_cull_mask = TORCH_LIGHT_MASK
	_flashlight_fill.omni_range = flashlight_fill_range
	_flashlight_fill.omni_attenuation = 2.2
	_flashlight_fill.shadow_enabled = false

	_refresh_flashlight_state()


func _refresh_flashlight_state() -> void:
	# In a room it is lit only in the room's eye's hand (hold_torch), never at the body by the door.
	var lit := torch_switch and torch_usable and torch_carried and not hand_busy and flashlight_battery > 0.0
	_flashlight_active = lit and (not in_room or _torch_held())
	if _flashlight != null:
		_flashlight.visible = _flashlight_active
		_flashlight.light_energy = flashlight_energy if _flashlight_active else 0.0
	if _flashlight_fill != null:
		_flashlight_fill.visible = _flashlight_active
		_flashlight_fill.light_energy = flashlight_fill_energy if _flashlight_active else 0.0
	if _flashlight_halo != null:
		_flashlight_halo.visible = _flashlight_active
		_flashlight_halo.light_energy = flashlight_halo_energy if _flashlight_active else 0.0


func _update_stamina(delta: float, sprinting: bool) -> void:
	if sprinting:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN_PER_SEC * delta)
		if stamina <= 0.0:
			_stamina_locked = true
	else:
		stamina = minf(1.0, stamina + STAMINA_REGEN_PER_SEC * delta)
		if _stamina_locked and stamina >= STAMINA_UNLOCK:
			_stamina_locked = false


## Restores the battery (sleeping, a new day).
func recharge_flashlight() -> void:
	flashlight_battery = 1.0


func get_stamina_ratio() -> float:
	return stamina


func get_flashlight_battery() -> float:
	return flashlight_battery


func _update_flashlight_battery(delta: float) -> void:
	if not _night:
		flashlight_battery = 1.0
	elif _flashlight_active:
		flashlight_battery = maxf(0.0, flashlight_battery - BATTERY_DRAIN_PER_SEC * (1.0 + flashlight_drain_boost) * delta)
		if flashlight_battery <= 0.0:
			# Flat: it goes out, and so does the switch (dawn does not light it again).
			torch_switch = false
			_refresh_flashlight_state()
	else:
		flashlight_battery = minf(1.0, flashlight_battery + BATTERY_REST_PER_SEC * delta)
	flashlight_drain_boost = 0.0


## Where the beam really points (enemies test against it, not against the eyes):
## {origin, dir, range, half_angle} or {} when it is off.
func get_flashlight_aim() -> Dictionary:
	if _flashlight == null or not _flashlight_active or torch_dark():
		return {}
	return {"origin": _flashlight.global_position, "dir": -_flashlight.global_basis.z, "range": flashlight_range + 2.0, "half_angle": flashlight_angle + 4.0}


## How far the beam trails the view, in radians (yaw, pitch): the torch hand on screen
## follows it.
func get_beam_lag() -> Vector2:
	if _camera == null or not _beam_ready:
		return Vector2.ZERO
	var local := (look_basis().inverse() * (Basis(_beam_q) * Vector3.FORWARD)).normalized()
	return Vector2(atan2(local.x, -local.z), asin(clampf(local.y, -1.0, 1.0)))


## The torch in your hand: it aims a little below the crosshair and a little right of it,
## out of the torch you see in your hand (scripts/ui/torch_hand.gd, the lens a bit right
## of the middle), catches up with a turn a beat late, swings with your step and dips
## while you run.
## The fill light's place at the head (in a room's eye's hand it goes with the beam).
const FILL_AT := Vector3(0.0, -0.05, -0.1)
const BEAM_YAW_DEG := -6.0
const BEAM_PITCH_DEG := -7.0
const BEAM_RUN_DIP_DEG := -8.0


func _aim_beam(delta: float) -> void:
	if _camera == null or _flashlight == null:
		return
	if in_room and _torch_held():
		# In the room's eye's hand: its beam, its fill at the hand (hold_torch).
		_beam_q = _held_xf.basis.get_rotation_quaternion()
		_beam_ready = true
		_flashlight.global_transform = _held_xf
		if _flashlight_halo != null:
			_flashlight_halo.global_transform = _held_xf
		if _flashlight_fill != null:
			_flashlight_fill.global_position = _held_xf.origin
		return
	if _flashlight_fill != null:
		_flashlight_fill.position = FILL_AT
	# Where you look: the eye's turn and Build's shift of the picture (look_basis).
	var target := look_basis() * Basis(Vector3.UP, deg_to_rad(BEAM_YAW_DEG)) * Basis(Vector3.RIGHT, deg_to_rad(BEAM_PITCH_DEG + BEAM_RUN_DIP_DEG * sprint_lower))
	target = target * Basis(Vector3.UP, _bob_offset.x * 1.1) * Basis(Vector3.RIGHT, -_bob_offset.y * 0.8)
	var tq := target.orthonormalized().get_rotation_quaternion()
	if not _beam_ready:
		_beam_q = tq
		_beam_ready = true
	_beam_q = _beam_q.slerp(tq, clampf(1.0 - exp(-flashlight_follow * delta), 0.0, 1.0)).normalized()
	var hand := _camera.global_transform * Vector3(0.2, -0.17, -0.22)
	var xf := Transform3D(Basis(_beam_q), hand)
	_flashlight.global_transform = xf
	if _flashlight_halo != null:
		_flashlight_halo.global_transform = xf


## Stepping in over a sill the torch goes down (interior_manager._walk_up_first): at arm's length
## from the walls it burnt them white (the user 7. 11.). Bring it back once the room's eye
## holds the torch, or when the player regains control outside.
var torch_fade := 1.0


func _update_flashlight_effect(delta: float) -> void:
	_refresh_flashlight_state()
	_aim_beam(delta)
	if _flashlight == null or not _flashlight_active:
		return
	# _flashlight_active in a room already requires hold_torch(). Movement stays locked there.
	if torch_fade < 1.0 and (controls_enabled or in_room):
		torch_fade = move_toward(torch_fade, 1.0, delta * 3.0)

	_flashlight_flicker_time += delta * flashlight_flicker_speed
	var flicker = 1.0
	flicker += sin(_flashlight_flicker_time * 1.0) * flashlight_flicker_strength
	flicker += sin(_flashlight_flicker_time * 2.3) * flashlight_flicker_strength * 0.45
	flicker = clamp(flicker, 0.88, 1.12)
	if flashlight_battery < BATTERY_LOW:
		# A dying cell: dim, with hard dropouts that get longer as it empties.
		var dying := 1.0 - flashlight_battery / BATTERY_LOW
		flicker *= lerpf(1.0, 0.45, dying)
		if fmod(_flashlight_flicker_time * 3.1, 1.0) < 0.12 + dying * 0.35:
			flicker *= 0.08

	if flashlight_stutter > 0.0:
		flicker *= 0.04 if fmod(_flashlight_flicker_time * 9.0, 1.0) < 0.85 else 0.4
	var now := Time.get_ticks_msec() / 1000.0
	var fighting := int((now - _torch_fail_at) * 12.0)
	if _torch_fail_at >= 0.0 and fighting < TORCH_FAIL.size():
		flicker = float(TORCH_FAIL[maxi(fighting, 0)])
	elif now < _torch_dark_until:
		flicker = 0.0
	elif now < _torch_back_until:
		# Catching again: off, a stab of light, off, longer on, in steps twelve a second.
		var k := (now - _torch_dark_until) / maxf(0.01, _torch_back_until - _torch_dark_until)
		var step := int(now * 12.0)
		var on := ((step * 7 + 3) % 10) < int(2.0 + k * 8.0)
		flicker *= (0.3 + 0.7 * k) if on else 0.0
	flicker *= torch_fade
	_flashlight.light_energy = flashlight_energy * flicker
	if _flashlight_halo != null:
		_flashlight_halo.light_energy = flashlight_halo_energy * flicker
	if _flashlight_fill != null:
		# (Dead is dead: the fill went on lighting your feet.)
		_flashlight_fill.light_energy = flashlight_fill_energy * (0.95 + ((flicker - 1.0) * 0.3)) if flicker > 0.02 else 0.0


func _ensure_footstep_audio() -> void:
	if _footstep_grass_player == null:
		_footstep_grass_player = AudioStreamPlayer.new()
		_footstep_grass_player.name = "FootstepGrassLoop"
		_footstep_grass_player.volume_db = FOOTSTEP_SILENT_DB
		add_child(_footstep_grass_player)
	if _footstep_gravel_player == null:
		_footstep_gravel_player = AudioStreamPlayer.new()
		_footstep_gravel_player.name = "FootstepGravelLoop"
		_footstep_gravel_player.volume_db = FOOTSTEP_SILENT_DB
		add_child(_footstep_gravel_player)

	_footstep_grass_player.stream = _load_footstep_loop_stream(FOOTSTEP_GRASS_PATH)
	_footstep_gravel_player.stream = _load_footstep_loop_stream(FOOTSTEP_GRAVEL_PATH)
	_ensure_footstep_loops_running()
	_apply_surface_loop_volumes(0.0, _footstep_surface_mix)


func _load_footstep_loop_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream = load(path) as AudioStream
	if stream == null:
		return null
	_set_stream_looping(stream, true)
	return stream


func _set_stream_looping(stream: AudioStream, should_loop: bool) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = should_loop
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if should_loop else AudioStreamWAV.LOOP_DISABLED


func _ensure_footstep_loops_running() -> void:
	if _footstep_grass_player == null or _footstep_gravel_player == null:
		return
	# Called once from setup before the player is in the tree; the per-frame update
	# (_update_footstep_loop) starts the loops as soon as it is.
	if not _footstep_grass_player.is_inside_tree():
		return
	var sync_pos := 0.0
	if _footstep_grass_player.playing:
		sync_pos = _footstep_grass_player.get_playback_position()
	elif _footstep_gravel_player.playing:
		sync_pos = _footstep_gravel_player.get_playback_position()

	if _footstep_grass_player.stream != null and not _footstep_grass_player.playing:
		_footstep_grass_player.play(sync_pos)
	if _footstep_gravel_player.stream != null and not _footstep_gravel_player.playing:
		_footstep_gravel_player.play(sync_pos)


func _load_steps() -> void:
	if not _steps.is_empty():
		return
	for surf in STEP_SURFACES:
		var set: Array = []
		for v in ["a", "b", "c", "d"]:
			var path := "%s%s_%s.mp3" % [STEP_DIR, surf, v]
			if ResourceLoader.exists(path):
				set.append(load(path))
		_steps[surf] = set
	if ResourceLoader.exists(STEP_DIR + "land.mp3"):
		_land_stream = load(STEP_DIR + "land.mp3")
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.name = "Step%d" % i
		add_child(p)
		_step_players.append(p)
	for f in ["jacket_a", "jacket_b", "jacket_c"]:
		var fp: String = FOLEY_DIR + str(f) + ".mp3"
		if ResourceLoader.exists(fp):
			_foley[f] = load(fp)
	_foley_player = AudioStreamPlayer.new()
	_foley_player.name = "Foley"
	add_child(_foley_player)


## What you are standing on: the boards of a porch or the jetty, else a puddle, the snow,
## the ground under them.
func _surface_under() -> String:
	var ground := _ground_under()
	if ground == "wood":
		return ground
	var main := INSTANCE.main_of(self) if is_inside_tree() else null
	if main != null and (_ground_life == null or not is_instance_valid(_ground_life)):
		_ground_life = main.find_child("GroundLife", true, false)
	var gl := _ground_life
	if gl != null and gl.has_method("puddle_at") and bool(gl.puddle_at(global_position)):
		return "puddle"
	# In the lake's shallows (camp_lake.gd lets you wade a stride in): the water's splash.
	if main != null and (_lake == null or not is_instance_valid(_lake)):
		_lake = main.find_child("CampLake", true, false)
	if _lake != null and _lake.has_method("in_water") and bool(_lake.in_water(global_position)):
		return "puddle"
	if main != null and main.get("_day_index") != null and main.get("_time_of_day_hours") != null:
		if Season.snow_cover(int(main.get("_day_index")), float(main.get("_time_of_day_hours"))) >= 0.2:
			return "snow"
	return ground


func _ground_under() -> String:
	if _sample_gravel_surface_mix() > 0.5:
		return "gravel"
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.4, global_position + Vector3.DOWN * 0.8)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var n := hit["collider"] as Node
			while n != null and not (n is Window):
				var nm := String(n.name).to_lower()
				if n.has_meta("surface"):
					return str(n.get_meta("surface"))
				if n.is_in_group("paths") or n.is_in_group("road_south") or nm.contains("road") or nm.contains("path"):
					return "gravel"
				if nm.contains("jetty") or nm.contains("pier") or nm.contains("porch") or nm.contains("deck"):
					return "wood"
				# Up on a building (a porch, a step): its boards.
				if n.has_meta("building_type") and (hit["position"] as Vector3).y > 0.08:
					return "wood"
				n = n.get_parent()
	var main := INSTANCE.main_of(self) if is_inside_tree() else null
	var sl = main.get("_season_look") if main != null else null
	if sl != null and float(sl.get("wet")) > 0.45:
		return "mud"
	return "grass"


func _play_step(motion: float) -> void:
	_load_steps()
	last_step_surface = _surface_under()
	var set: Array = _steps.get(last_step_surface, [])
	if set.is_empty():
		set = _steps.get("grass", [])
	if set.is_empty() or _step_players.is_empty():
		return
	var k := randi() % set.size()
	if k == _step_last and set.size() > 1:
		k = (k + 1) % set.size()
	_step_last = k
	var p: AudioStreamPlayer = _step_players[_step_next]
	_step_next = (_step_next + 1) % _step_players.size()
	p.stream = set[k]
	var run := clampf(motion, 0.0, 1.0)
	# Crouched you tread softly, lying down you hardly make a sound (noise_level()).
	p.volume_db = lerpf(-15.0, -8.0, run) + randf_range(-1.5, 1.0) + [0.0, -7.0, -12.0][stance] + step_boost_db
	p.pitch_scale = lerpf(0.97, 1.06, run) * randf_range(0.93, 1.07)
	p.play()
	_play_foley(run)


func _play_foley(run: float) -> void:
	_foley_step += 1
	if _foley_player == null or _foley.is_empty():
		return
	var key := ""
	if _foley_step % 2 == 0:
		key = "jacket_c" if run > 0.6 else ("jacket_a" if _foley_step % 4 == 0 else "jacket_b")
	if key == "" or not _foley.has(key):
		return
	_foley_player.stream = _foley[key]
	_foley_player.volume_db = lerpf(-25.0, -19.0, run) + randf_range(-2.0, 1.0)
	_foley_player.pitch_scale = randf_range(0.94, 1.06)
	_foley_player.play()


## A thud when you come down (from a jump, a step down).
func _check_landing() -> void:
	var on := is_on_floor()
	if not on:
		_fall_speed = maxf(_fall_speed, -velocity.y)
	elif not _was_on_floor and _fall_speed > 2.2:
		_load_steps()
		if _land_stream != null and not _step_players.is_empty():
			var p: AudioStreamPlayer = _step_players[_step_next]
			_step_next = (_step_next + 1) % _step_players.size()
			p.stream = _land_stream
			p.volume_db = clampf(-14.0 + _fall_speed * 1.2, -14.0, -4.0)
			p.pitch_scale = randf_range(0.94, 1.04)
			p.play()
		# The knees take it: the head goes down and comes back, the harder the further.
		_spring_v -= clampf(_fall_speed * 0.09, 0.15, 0.9) * float(view.get("bob", 1.0))
	if on:
		_fall_speed = 0.0
	_was_on_floor = on


func _update_footstep_loop(delta: float, motion_ratio: float, is_grounded: bool) -> void:
	if _footstep_grass_player == null or _footstep_gravel_player == null:
		return

	var movement_ratio = clamp(motion_ratio, 0.0, 1.0)
	if movement_ratio < FOOTSTEP_MIN_AUDIBLE_RATIO:
		movement_ratio = 0.0
	if not is_grounded:
		movement_ratio = move_toward(movement_ratio, 0.0, delta * 8.0)
	if movement_ratio <= 0.0:
		_force_footstep_silence(true)
		return

	_ensure_footstep_loops_running()

	_footstep_target_surface_mix = _sample_gravel_surface_mix()
	_footstep_surface_mix = move_toward(
		_footstep_surface_mix,
		_footstep_target_surface_mix,
		max(0.01, footstep_surface_blend_speed) * delta
	)

	var normalized_pitch_ratio = clamp(
		(movement_ratio - footstep_pitch_deadzone) / max(0.001, 1.0 - footstep_pitch_deadzone),
		0.0,
		1.0
	)
	var pitch_t = pow(normalized_pitch_ratio, max(0.01, footstep_pitch_response))
	var target_pitch_scale = 1.0 if normalized_pitch_ratio <= 0.0 else lerp(footstep_pitch_idle, footstep_pitch_run, pitch_t)
	var pitch_step_speed = footstep_pitch_return_speed if target_pitch_scale < _footstep_pitch_scale else footstep_pitch_lerp_speed
	_footstep_pitch_scale = move_toward(
		_footstep_pitch_scale,
		target_pitch_scale,
		max(0.01, pitch_step_speed) * delta
	)
	_footstep_grass_player.pitch_scale = _footstep_pitch_scale
	_footstep_gravel_player.pitch_scale = _footstep_pitch_scale

	var loudness = pow(movement_ratio, 0.78)
	var linear_gain = clamp(footstep_loop_gain * loudness, 0.0, 1.0)
	_apply_surface_loop_volumes(linear_gain, _footstep_surface_mix)


func _apply_surface_loop_volumes(base_gain_linear: float, gravel_mix: float) -> void:
	if _footstep_grass_player == null or _footstep_gravel_player == null:
		return
	var mix = clamp(gravel_mix, 0.0, 1.0)
	var grass_weight = cos(mix * PI * 0.5)
	var gravel_weight = sin(mix * PI * 0.5)
	_set_loop_volume_linear(_footstep_grass_player, base_gain_linear * grass_weight)
	_set_loop_volume_linear(_footstep_gravel_player, base_gain_linear * gravel_weight)


func _set_loop_volume_linear(player: AudioStreamPlayer, linear_gain: float) -> void:
	if player == null:
		return
	if linear_gain <= 0.00005:
		player.volume_db = FOOTSTEP_SILENT_DB
		return
	player.volume_db = clamp(linear_to_db(linear_gain), FOOTSTEP_SILENT_DB, 2.0)


func _force_footstep_silence(stop_playback: bool = false) -> void:
	if _footstep_grass_player != null:
		_footstep_grass_player.volume_db = FOOTSTEP_SILENT_DB
		if stop_playback and _footstep_grass_player.playing:
			_footstep_grass_player.stop()
	if _footstep_gravel_player != null:
		_footstep_gravel_player.volume_db = FOOTSTEP_SILENT_DB
		if stop_playback and _footstep_gravel_player.playing:
			_footstep_gravel_player.stop()


func _sample_gravel_surface_mix() -> float:
	if _grid_manager == null:
		return 0.0
	var gravel_samples = 0
	var sample_count = FOOTSTEP_SURFACE_SAMPLE_OFFSETS.size()
	if sample_count <= 0:
		return 0.0
	for offset in FOOTSTEP_SURFACE_SAMPLE_OFFSETS:
		var sample_pos = global_position + Vector3(offset.x, 0.0, offset.y)
		if _is_gravel_surface_at_world(sample_pos):
			gravel_samples += 1
	return float(gravel_samples) / float(sample_count)


func _is_gravel_surface_at_world(world_pos: Vector3) -> bool:
	if _grid_manager == null:
		return false
	if not _grid_manager.has_method("world_to_grid"):
		return false
	if not _grid_manager.has_method("is_in_bounds"):
		return false
	if not _grid_manager.has_method("get_tile"):
		return false

	var coord = _grid_manager.world_to_grid(world_pos)
	if not _grid_manager.is_in_bounds(coord):
		return false
	var tile = _grid_manager.get_tile(coord)
	return _tile_is_path_surface(tile)


func _tile_is_path_surface(tile) -> bool:
	if tile == null:
		return false
	if not bool(tile.occupied):
		return false
	var occupant = tile.occupant
	if occupant == null:
		return false
	if occupant is Node and (occupant as Node).is_in_group("paths"):
		return true
	if occupant is Object and occupant.has_meta("building_type"):
		return str(occupant.get_meta("building_type", "")) == "path"
	return false
