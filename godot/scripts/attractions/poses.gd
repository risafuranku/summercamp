extends RefCounted

## Guest sprites in other poses than standing: <sprite>_<pose>.png beside the standing
## one (assets/textury/npc/host1_sit.png ...), generated from it (tools/artgen rows
## host*_sit, _drink, _eat, _kick, _bat, host_tramp_guitar). A seated sprite is a person
## on an invisible seat at knee height, feet at the bottom edge: put its node on the floor
## just in front of the bench or chair and they sit on it. The ones on their feet (a kick
## at the net, the bat at the table) are drawn at the standing sprite's own scale.

const SEATED_HEIGHT_M := 1.3
const POSES := ["sit", "drink", "eat", "guitar", "kick", "bat", "ball", "bowl"]
## On their feet (the bowling alley's two from behind: holding the ball, the follow-through).
const STANDING := ["kick", "bat", "ball", "bowl"]
## The family as its people (their own sprites, each walking on their own): the father,
## the boy by him, the mother, a second child; a smaller party is the first of them.
const FAMILY := ["res://assets/textury/npc/host_father.png", "res://assets/textury/npc/host_kid.png",
	"res://assets/textury/npc/host_mother.png", "res://assets/textury/npc/host_kid.png"]

static var _tex: Dictionary = {}


## How many figures a party is on screen: one each; the old family sprite was two people
## (a father and his boy), so while the family's own people are missing a family of four
## is two of those.
static func figure_count(archetype: String, party_size: int, most := 4) -> int:
	var n := maxi(1, party_size)
	if archetype == "family" and not family_split():
		n = int(ceil(float(n) / 2.0))
	return clampi(n, 1, most)


static func family_split() -> bool:
	return ResourceLoader.exists(FAMILY[0]) and ResourceLoader.exists(FAMILY[2])


## Member `i`'s own sprite: the family's people by their place in it, anyone else the
## party's sprite.
static func member_path(archetype: String, base_path: String, i: int) -> String:
	if archetype == "family" and family_split():
		return FAMILY[i % FAMILY.size()]
	return base_path


static func path_for(base_path: String, pose: String) -> String:
	if pose == "" or base_path == "":
		return base_path
	return base_path.replace(".png", "_%s.png" % pose)


static func has_pose(base_path: String, pose: String) -> bool:
	return ResourceLoader.exists(path_for(base_path, pose))


## Only mirror a single front view. On a directional figure the
## current camera sector already selects the picture and foot offset.
static func single_view(sprite: Sprite3D) -> bool:
	return not sprite.has_meta("doom") or not sprite.get_meta("doom").held()


## A kick or a bat is a single side view. Its right side is the
## viewer's right, not necessarily the pitch's local X.
static func face_screen(sprite: Sprite3D, at: Vector3) -> void:
	var cam := sprite.get_viewport().get_camera_3d() if sprite.is_inside_tree() else null
	if cam == null:
		return
	var across := (at - sprite.global_position).dot(cam.global_basis.x)
	if absf(across) > 0.05:
		sprite.flip_h = across < 0.0


## Show `sprite` in `pose` ("" = standing as created). Falls back to sitting (on their
## feet: to standing), then to standing, when the guest has no sprite for that pose.
static func set_pose(sprite: Sprite3D, base_path: String, pose: String) -> void:
	if sprite == null:
		return
	# A member with a sprite of their own (the family's people) is posed in theirs.
	if sprite.has_meta("own_path"):
		base_path = str(sprite.get_meta("own_path"))
	if base_path == "":
		base_path = str(sprite.get_meta("base_path", ""))
	if pose != "" and not has_pose(base_path, pose):
		pose = "" if pose in STANDING else ("sit" if has_pose(base_path, "sit") else "")
	var want := path_for(base_path, pose)
	if str(sprite.get_meta("pose_path", "")) == want:
		return
	# Seen from eight sides (scripts/figures/doom_figure.gd): standing is its pictures,
	# a pose its own picture from the front till it is drawn from the sides too.
	var fig = sprite.get_meta("doom") if sprite.has_meta("doom") else null
	if fig != null:
		if pose == "" or fig.has_anim(pose):
			if not fig.held():
				fig.restore()
			fig.set_anim("stand" if pose == "" else pose)
			sprite.set_meta("pose_path", want)
			return
		if not sprite.has_meta("stand_px"):
			sprite.set_meta("stand_px", sprite.pixel_size)
		fig.release()
		sprite.flip_h = false
	if not sprite.has_meta("stand_px"):
		sprite.set_meta("stand_px", sprite.pixel_size)
		sprite.set_meta("stand_tex", sprite.texture)
	var tex: Texture2D
	if pose == "":
		tex = sprite.get_meta("stand_tex") as Texture2D
	else:
		if not _tex.has(want):
			_tex[want] = load(want)
		tex = _tex[want]
	if tex == null:
		return
	sprite.texture = tex
	# A child sits as small as it stands (scale_k: its height against a grown-up's).
	sprite.pixel_size = float(sprite.get_meta("stand_px")) if pose == "" or pose in STANDING else SEATED_HEIGHT_M * float(sprite.get_meta("scale_k", 1.0)) / float(tex.get_height())
	sprite.offset = Vector2(0.0, tex.get_height() * 0.5)
	sprite.set_meta("pose_path", want)
