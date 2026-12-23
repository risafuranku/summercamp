extends RefCounted

## One warden as the jobs of the night reach them (the corn: scripts/corn_hunt.gd,
## corn_scarecrow.gd): this machine's own, or another's through their stand-in on the host
## (scripts/coop/coop_night.gd). What they see, their screen, a sound at their ear and a
## hit go to the one it is meant for and to nobody else.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const NIGHTMARE_FX = preload("res://scripts/night/nightmare_fx.gd")
const REMOTE_FX = preload("res://scripts/coop/remote_fx.gd")

## peer -> remote_fx.gd, one a machine.
static var _remote: Dictionary = {}

var main: Node
var body: Node3D
## The machine they sit at (0: this one).
var peer := 0


func _init(p_main: Node, p_body: Node3D) -> void:
	main = p_main
	body = p_body
	peer = int(body.get_meta("coop_id", 0)) if body != null else 0


## Every warden out in the night now, this machine's own first.
static func all(p_main: Node) -> Array:
	var script: GDScript = load("res://scripts/night/night_warden.gd")
	var out: Array = []
	var me = p_main.get("_player") if p_main != null else null
	if me != null and is_instance_valid(me):
		out.append(script.new(p_main, me))
	var coop = p_main.get("_coop_night") if p_main != null else null
	if coop != null and is_instance_valid(coop):
		for b in coop.stand_ins_out():
			out.append(script.new(p_main, b))
	return out


## The one of `wardens` nearest to `at`, or null.
static func nearest(wardens: Array, at: Vector3) -> RefCounted:
	var best: RefCounted = null
	var best_d := INF
	for w in wardens:
		var d: float = w.at().distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = w
	return best


func at() -> Vector3:
	return body.global_position


func same(other: RefCounted) -> bool:
	return other != null and other.body == body


func eye() -> Camera3D:
	if peer != 0:
		return body.get_node_or_null("Head/Camera3D") as Camera3D
	return main.call("_get_player_camera") as Camera3D if main.has_method("_get_player_camera") else null


func torch_on() -> bool:
	return body.has_method("is_flashlight_active") and bool(body.call("is_flashlight_active"))


## On their screen and nothing solid in between.
func sees(point: Vector3) -> bool:
	var cam := eye()
	if cam == null or not cam.is_inside_tree():
		return false
	var p := cam.global_transform.affine_inverse() * point
	if p.z > -0.05:
		return false
	var up := tan(deg_to_rad(cam.fov * 0.5))
	var screen := cam.get_viewport().get_visible_rect().size
	var across := up * screen.x / maxf(1.0, screen.y)
	if absf(p.y) > -p.z * up or absf(p.x) > -p.z * across:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, point)
	var skip: Array[RID] = []
	for b in [body, main.get("_player")]:
		if b is CollisionObject3D and is_instance_valid(b):
			skip.append((b as CollisionObject3D).get_rid())
	q.exclude = skip
	return cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## The night's screen in front of them (nightmare_fx.gd, or the same calls sent over).
func fx():
	if peer != 0:
		var r = _remote.get(peer)
		if r == null or not is_instance_valid(r):
			r = REMOTE_FX.new(peer)
			_remote[peer] = r
			if main != null and main.is_inside_tree():
				main.add_child(r)
		return r
	var world: Node = main.get("_world_3d")
	return NIGHTMARE_FX.get_for(world) if world != null else null


## At their ear, no direction to it.
func hear(path: String, db: float, pitch := 1.0) -> void:
	if not ResourceLoader.exists(path):
		return
	if peer != 0:
		fx().play_2d(path, db, pitch)
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = db
	p.pitch_scale = pitch
	main.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func hurt(amount: int) -> void:
	if peer != 0:
		INSTANCE.coop(main).send_night_event("hurt", [amount], peer)
	elif main.has_method("damage_player"):
		main.damage_player(amount)


## Somebody with them says something (the guest on their sleeve).
func told(who: String, line: String, mood: float) -> void:
	if peer != 0:
		INSTANCE.coop(main).send_night_event("quote", [who, line, mood], peer)
		return
	var hud = main.get("_hud_manager")
	if hud != null and hud.has_method("show_quote"):
		hud.show_quote(who, line, mood)
