class_name HorseLife
extends Node
## What makes the horse look alive on top of its clips: ears, eyes, breath, sweat, a restless tail, the odd
## snort, and the rider's pat. Reads a HorsePose; the mood fields may be missing, then the horse shows a
## plain interest in its work. Everything here is worked out in the horse's own space: metres, facing -Z.

const UPPER_NECK: Array[String] = ["DEF-neck_03", "DEF-neck_04", "DEF-neck_05", "DEF-head"]
const DOCK: Array[String] = ["DEF-tail_01", "DEF-tail_02", "DEF-tail_03"]
const ARM: Array[String] = ["Rider_upperarm_r", "Rider_lowerarm_r", "Rider_hand_r"]
const RIDER_BACK: Array[String] = ["Rider_spine_01", "Rider_spine_02", "Rider_spine_03"]
const LOWER_NECK := "DEF-neck_02"
## Where the hand lands, on the right of the neck in front of the withers.
const PAT_SPOT := Vector3(0.148, 1.58, -0.72)
## Where a stroke starts, behind the ears, measured on the bone in the middle of the neck.
const CREST_BONE := "DEF-neck_04"
const CREST_SPOT := Vector3(0.085, 1.82, -0.98)
const PAT_TIME := 1.7
## Seconds of hard work to a full sweat, and of rest until the breath is quiet again.
const SWEAT_TIME := 32.0
const RECOVERY := 22.0

## How wet the coat is and how hard the horse is working, both 0..1. Set them to start a scene mid-round.
var sweat := 0.0
var effort := 0.0

var _skeleton: Skeleton3D
var _space: Node3D
var _bones: Dictionary = {}
var _frames: Dictionary = {}  ## for each bone, turns the horse's axes into those of the bone's parent
var _lengths: Dictionary = {}  ## an ear's long axis, in the horse's space
var _given: Dictionary = {}
var _left: Dictionary = {}
var _pat_spot: Vector3
var _crest_spot: Vector3
var _ease := HorseAtEase.new()
var _coat: ShaderMaterial
var _time := 0.0
var _breath := 0.0
var _time_breath := 0.0
var _ears: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## back, out and twist, left then right
var _listen: Array[float] = [0.0, 0.0]
var _next_listen := 1.0
var _blink := 1.0
var _next_blink := 2.0
var _glance := 0.0
var _swish := 0.0
var _swish_side := 1.0
var _next_swish := 3.0
var _snort := 1.0
var _pat := PAT_TIME
var _was_patting := false
var _bends_already := false
var _known: Node
var _round: Node


## `space` is the node whose axes are the horse's own.
func setup(skeleton: Skeleton3D, space: Node3D) -> void:
	_skeleton = skeleton
	_space = space
	add_to_group(&"horse_life")
	var wanted: Array = UPPER_NECK + DOCK + ARM + RIDER_BACK + [LOWER_NECK, "DEF-jaw", "Rider_head"]
	for side: String in [".L", ".R"]:
		for part: String in ["ear_01", "ear_02", "eye", "lid_upper", "lid_lower", "nostril_dilator", "nostril_lift"]:
			wanted.append("DEF-" + part + side)
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		for each: String in wanted:
			if bone == each or bone.begins_with(each + "_"):
				_bones[each] = i
	var to_horse := _to_horse()
	for each: String in _bones:
		var parent := skeleton.get_bone_parent(_bones[each])
		_frames[each] = (to_horse.basis * skeleton.get_bone_global_rest(parent).basis).orthonormalized().inverse()
	for each: String in ["DEF-ear_01.L", "DEF-ear_01.R"]:
		_lengths[each] = (to_horse.basis * skeleton.get_bone_global_rest(_bones[each]).basis.y).normalized()
	_pat_spot = (to_horse * skeleton.get_bone_global_rest(_bones[LOWER_NECK])).affine_inverse() * PAT_SPOT
	_crest_spot = (to_horse * skeleton.get_bone_global_rest(_bones[CREST_BONE])).affine_inverse() * CREST_SPOT


func wear_coat(coat: ShaderMaterial) -> void:
	_coat = coat


## Blows out through the nose with a shake of the head.
func snort() -> void:
	_snort = 0.0


## The rider reaches down and tells the horse it was good.
func pat() -> void:
	_pat = 0.0
	_bends_already = false


## Call once a frame, after everything else has posed the skeleton.
func live(pose: HorsePose, delta: float) -> void:
	_time += delta
	_listen_for_news()
	var tension: float = _mood(pose, &"tension")
	var doubt: float = _mood(pose, &"doubt")
	_ease.live(pose, _mood(pose, &"stroke"), doubt, delta)
	if _ease.blow:
		snort()
	_work(pose, tension, delta)
	_breathe(pose, delta)
	_move_ears(pose, doubt, tension, delta)
	_look(pose, delta)
	_move_face(tension, delta)
	_move_tail(pose, doubt, tension, delta)
	if _ease.stroke > 0.0:
		_pat = PAT_TIME
		if _ease.began and _known:
			get_tree().call_group(&"arena_life", &"stroked")
		_stroke_neck()
	else:
		_pat_neck(_mood(pose, &"pat"), delta)


static func _mood(pose: HorsePose, field: StringName) -> float:
	var value: Variant = pose.get(field)
	return value if value is float else 0.0


## A good round ends with a pat. Only the horse being ridden listens: ghosts and menu horses do not.
func _listen_for_news() -> void:
	if not is_instance_valid(_known):
		var above: Node = _space.get_parent()
		while above and not above.is_in_group(&"player_horse"):
			above = above.get_parent()
		if above == null:
			return
		_known = above
	if not is_instance_valid(_round):
		_round = get_tree().get_first_node_in_group(&"round_state")
		if _round and _round.has_signal(&"round_finished"):
			_round.connect(&"round_finished", _on_round_finished)


func _on_round_finished(result: Dictionary) -> void:
	if result.get("faults", 0) <= 4 and not result.get("eliminated", false):
		get_tree().create_timer(0.8).timeout.connect(pat)


func _work(pose: HorsePose, tension: float, delta: float) -> void:
	const LOAD: Array[float] = [0.05, 0.0, 0.05, 0.25, 0.6, 1.0]
	var hard := maxf(LOAD[pose.gait] + 0.25 * float(pose.airborne), _mood(pose, &"effort"))
	effort = move_toward(effort, hard, delta / (18.0 if hard > effort else RECOVERY))
	sweat = clampf(sweat + delta * (effort + 0.6 * tension - 0.12) / SWEAT_TIME, 0.0, 1.0)


## At a canter one breath goes with each stride, whether the horse likes it or not. Otherwise it breathes
## as fast as it needs to.
func _breathe(pose: HorsePose, delta: float) -> void:
	var full := lerpf(0.35, 1.0, effort)
	if pose.gait >= HorsePose.Gait.CANTER and not pose.airborne:
		_breath = lerpf(_breath, 0.5 + 0.5 * cos(TAU * (pose.phase - 0.95)), 1.0 - exp(-20.0 * delta))
		_time_breath = 0.0
	elif pose.airborne:
		_breath = move_toward(_breath, 0.9, delta * 2.0)  # held over the fence
	else:
		_time_breath += delta * lerpf(0.22, 1.35, effort)
		_breath = lerpf(_breath, 0.5 - 0.5 * cos(TAU * _time_breath), 1.0 - exp(-14.0 * delta))
	if _coat:
		_coat.set_shader_parameter("breath", _breath * full)
		_coat.set_shader_parameter("sweat", sweat)


func _move_ears(pose: HorsePose, doubt: float, tension: float, delta: float) -> void:
	var mood: float = _mood(pose, &"ears")
	if absf(mood) < 0.02 and _mood(pose, &"effort") < 0.001:  # nobody has given it a mind
		mood = 0.35
		if pose.airborne or pose.jump_coming or pose.gather > 0.2:
			mood = 1.0
		elif pose.hit > 0.1 or pose.stumble > 0.2:
			mood = -0.5
		elif pose.gait == HorsePose.Gait.HALT:
			mood = 0.55
	mood = lerpf(mood, 0.05, _ease.calm)
	mood = lerpf(mood, 1.0, _ease.curious)
	# Now and then an ear turns back to the rider, more often when the horse is unsure.
	_next_listen -= delta
	if _next_listen < 0.0:
		var side := randi() % 2
		_listen[side] = 0.0 if _listen[side] > 0.5 else 1.0
		_next_listen = randf_range(0.5, 2.6) * lerpf(1.0, 0.45, maxf(doubt, tension))
	var attention: float = _mood(pose, &"attention")
	for side in 2:
		var hand := 1.0 if side == 0 else -1.0  # the left ear leans out to -X
		var pinned := clampf(-mood, 0.0, 1.0)
		var pricked := clampf(mood, 0.0, 1.0)
		var back := _listen[side] * (1.0 - pricked * 0.92) * (1.0 - pinned)
		if pose.airborne or pose.jump_coming:
			back = 0.0
		if absf(attention) > 0.15:  # one ear on the thing, the other on the rider
			back = 0.0 if signf(attention) == hand else maxf(back, 0.75)
		var wanted := Vector3(
				lerpf(0.24, -0.10, pricked) + 0.30 * back + 0.95 * pinned,
				lerpf(0.30, 0.02, pricked) + 0.12 * back - 0.05 * pinned
				+ (0.42 if side == 0 else 0.30) * _ease.calm * (1.0 - _ease.curious),
				lerpf(0.55, 0.0, pricked) + 1.55 * back + 0.15 * pinned)
		if absf(attention) > 0.15 and back == 0.0:
			wanted.z += clampf(absf(attention), 0.0, 1.0)
		_ears[side] = _ears[side].lerp(wanted, 1.0 - exp(-(13.0 if side == 0 else 11.0) * delta))
		var bone := "DEF-ear_01" + (".L" if side == 0 else ".R")
		var ear := _ears[side]
		var bob := 0.05 * sin(TAU * pose.phase) * float(pose.gait >= HorsePose.Gait.TROT)
		_add(bone, Basis(Vector3.RIGHT, ear.x + bob) * Basis(Vector3.BACK, ear.y * hand)
				* Basis(_lengths[bone], ear.z * hand))
		_add(bone.replace("_01", "_02"), Basis(Vector3.RIGHT, maxf(ear.x - 0.3, 0.0) * 0.9))


## Eyes first, then the head, then the top of the neck.
func _look(pose: HorsePose, delta: float) -> void:
	var to: float = _mood(pose, &"attention")
	if absf(to) < 0.02:
		to = clampf(pose.look, -1.2, 1.2) * 0.22
	_glance = lerpf(_glance, clampf(to, -1.3, 1.3), 1.0 - exp(-6.0 * delta))
	_add(LOWER_NECK, Basis(Vector3.RIGHT, -_ease.lower * 0.42))
	for i in UPPER_NECK.size():
		var share := (_glance * 0.55 + _ease.turn) / UPPER_NECK.size()
		# The neck comes down from its base; the head stays behind or pokes forward.
		var down := -_ease.lower * 0.16 if i < 3 else _ease.poke
		_add(UPPER_NECK[i], Basis(Vector3.UP, share) * Basis(Vector3.RIGHT, down)
				* Basis(Vector3.BACK, _ease.tilt * float(i == 3)) * _nod(i))
	for side: String in [".L", ".R"]:
		_add("DEF-eye" + side, Basis(Vector3.UP, clampf(_glance * 0.6, -0.35, 0.35)))


## A snort throws the nose out and down, then shakes it.
func _nod(i: int) -> Basis:
	if _snort >= 1.0:
		return Basis()
	var fade := sin(PI * _snort)
	return Basis(Vector3.RIGHT, -0.16 * fade * (1.0 if i > 1 else 0.3)) \
			* Basis(Vector3.BACK, 0.07 * fade * sin(_snort * 26.0))


func _move_face(tension: float, delta: float) -> void:
	_snort = minf(_snort + delta / 0.9, 1.0)
	_next_blink -= delta
	if _next_blink < 0.0:
		_blink = 0.0
		_next_blink = randf_range(1.8, 5.5)
	_blink = minf(_blink + delta / 0.24, 1.0)
	var shut := maxf(sin(PI * _blink), 0.42 * _ease.calm)
	for side: String in [".L", ".R"]:
		var hand := 1.0 if side == ".L" else -1.0
		_add("DEF-lid_upper" + side, Basis(Vector3.BACK, hand * (0.85 * shut - 0.10 * tension)))
		_add("DEF-lid_lower" + side, Basis(Vector3.BACK, hand * -0.25 * shut))
		var flare := (0.10 + 0.5 * effort) * _breath + 0.5 * _ease.curious * absf(sin(_time * 9.0)) + 0.7 * float(_snort < 1.0) * absf(sin(_snort * 20.0))
		var wide := Vector3(1.0 + 0.45 * flare, 1.0 + 0.15 * flare, 1.0 + 0.45 * flare)
		_skeleton.set_bone_pose_scale(_bones["DEF-nostril_dilator" + side], wide)
	# Mouthing the bit; an anxious horse grinds and gapes at it.
	var chew := maxf(0.0, sin(_time * 7.0)) * smoothstep(0.35, 0.8, sin(_time * 0.7) + 0.35 * tension)
	chew = maxf(chew, _ease.chew * (0.5 - 0.5 * cos(_time * 9.0)) * 2.6)
	_add("DEF-jaw", Basis(Vector3.RIGHT, -(0.018 + 0.05 * tension) * chew - 0.06 * tension
			- 0.05 * float(_snort < 1.0)))


## A wound up horse swishes, a worried one clamps its tail and holds it still.
func _move_tail(pose: HorsePose, doubt: float, tension: float, delta: float) -> void:
	_next_swish -= delta
	if _next_swish < 0.0 and _swish <= 0.0 and doubt < 0.4 and not pose.airborne:
		_swish = 1.0
		_swish_side = -_swish_side
		_next_swish = randf_range(5.0, 12.0) * lerpf(1.0, 0.12, tension)
	_swish = maxf(_swish - delta / 0.9, 0.0)
	var swing := sin((1.0 - _swish) * TAU) * sin(PI * _swish) * _swish_side * lerpf(0.35, 0.75, tension)
	for bone in DOCK:
		_add(bone, Basis(Vector3.UP, swing) * Basis(Vector3.RIGHT, -0.16 * doubt))


## Lets go with the right hand and runs it down the crest, slowly, as often as the horse wants it.
func _stroke_neck() -> void:
	var there := smoothstep(0.0, 1.0, _ease.stroke)
	var forward := there * lerpf(0.55, 1.0, _ease.slide)
	for bone in RIDER_BACK:
		_add(bone, Basis(Vector3.RIGHT, -0.17 * forward) * Basis(Vector3.UP, 0.09 * there))
	_add("Rider_head", Basis(Vector3.RIGHT, 0.10 * there))
	var low := _skeleton.get_bone_global_pose(_bones[LOWER_NECK]) * _pat_spot
	var high := _skeleton.get_bone_global_pose(_bones[CREST_BONE]) * _crest_spot
	# With her head still up the ears are out of reach: the hand goes higher as the neck comes down.
	var spot := low.lerp(high, _ease.slide * lerpf(0.42, 0.58, smoothstep(0.2, 0.9, _ease.calm)))
	var high_head := 1.0 - smoothstep(0.2, 1.0, _ease.calm) * 0.6
	spot += _to_horse().affine_inverse().basis * (Vector3(0.035, 0.015, 0.0) * _ease.lift
			+ Vector3(0.03, -0.07, 0.17) * high_head)
	_reach(ARM, spot, there)


## Lets go with the right hand, claps the neck three times and takes the rein again.
func _pat_neck(asked: float, delta: float) -> void:
	if asked > 0.5 and not _was_patting:
		pat()
		_bends_already = true  # BodyMotion folds the rider when the pat comes with the pose
	_was_patting = asked > 0.5
	_pat = minf(_pat + delta, PAT_TIME)
	if _pat >= PAT_TIME:
		return
	var there := smoothstep(0.0, 0.35, _pat) * (1.0 - smoothstep(PAT_TIME - 0.4, PAT_TIME, _pat))
	var bend := 0.35 * there if _bends_already else there
	for bone in RIDER_BACK:
		_add(bone, Basis(Vector3.RIGHT, -0.13 * bend) * Basis(Vector3.UP, 0.07 * there))
	_add("Rider_head", Basis(Vector3.RIGHT, 0.12 * there))
	var clap := 0.5 - 0.5 * cos(TAU * clampf((_pat - 0.35) / 0.95, 0.0, 1.0) * 3.0)
	var from_horse := _to_horse().affine_inverse()
	var spot := _skeleton.get_bone_global_pose(_bones[LOWER_NECK]) * _pat_spot
	spot += from_horse.basis * Vector3(0.02 + 0.07 * clap, 0.05 * clap, 0.0)
	_reach(ARM, spot, there)


## Bends a three-jointed limb so that its last joint comes `share` of the way to `spot`.
func _reach(limb: Array[String], spot: Vector3, share: float) -> void:
	var a := _skeleton.get_bone_global_pose(_bones[limb[0]]).origin
	var b := _skeleton.get_bone_global_pose(_bones[limb[1]]).origin
	var c := _skeleton.get_bone_global_pose(_bones[limb[2]]).origin
	var target := c.lerp(spot, share)
	var upper := a.distance_to(b)
	var under := b.distance_to(c)
	var far := clampf(a.distance_to(target), absf(upper - under) * 1.01, (upper + under) * 0.995)
	var axis := (a - b).cross(c - b).normalized()
	var bend := Quaternion(axis, acos(clampf((upper * upper + under * under - far * far)
			/ (2.0 * upper * under), -1.0, 1.0)) - (a - b).angle_to(c - b))
	var hand := b + bend * (c - b)
	var swing := Quaternion((hand - a).normalized(), (target - a).normalized())
	_turn(_bones[limb[0]], swing)
	_turn(_bones[limb[1]], swing * bend * swing.inverse())


func _turn(bone: int, turn: Quaternion) -> void:
	var now := _skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(bone, parent.inverse() * turn * now)


## Turns a bone about the horse's axes, as they lie in the bone's parent, on top of whatever posed it.
func _add(each: String, turn: Basis) -> void:
	var bone: int = _bones[each]
	var now := _skeleton.get_bone_pose_rotation(bone)
	if _left.has(each) and now.is_equal_approx(_left[each]):
		now = _given[each]  # nothing has posed it since last time
	_given[each] = now
	var frame: Basis = _frames[each]
	_skeleton.set_bone_pose_rotation(bone, (frame * turn * frame.inverse()).get_rotation_quaternion() * now)
	_left[each] = _skeleton.get_bone_pose_rotation(bone)


func _to_horse() -> Transform3D:
	return _space.global_transform.affine_inverse() * _skeleton.global_transform
