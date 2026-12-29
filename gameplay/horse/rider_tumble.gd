class_name RiderTumble
extends RefCounted
## A rider who has come off. Joints held together by sticks, thrown with the speed the horse had, that fall,
## roll and come to rest, and then sit up. Drives the Rider_ bones after everything else has posed them.

const JOINTS: Array[String] = ["Rider_pelvis", "Rider_spine_03", "Rider_head", "Rider_upperarm_l", "Rider_upperarm_r",
	"Rider_lowerarm_l", "Rider_lowerarm_r", "Rider_hand_l", "Rider_hand_r", "Rider_thigh_l", "Rider_thigh_r",
	"Rider_calf_l", "Rider_calf_r", "Rider_foot_l", "Rider_foot_r"]
const TRUNK: Array[int] = [0, 1, 3, 4, 9, 10]
const STICKS: Array = [[1, 2], [3, 2], [4, 2], [3, 5], [5, 7], [4, 6], [6, 8], [9, 11], [11, 13], [10, 12], [12, 14]]
## Pairs that may come no closer than this, in metres, so nobody folds up like a letter.
const KEEP_OFF: Array = [[11, 1, 0.34], [12, 1, 0.34], [13, 9, 0.42], [14, 10, 0.42], [7, 1, 0.2], [8, 1, 0.2], [11, 12, 0.14], [13, 14, 0.14],
	[7, 3, 0.26], [8, 4, 0.26]]
## Thickness of the body at each joint.
const THICK: Array[float] = [0.13, 0.13, 0.13, 0.09, 0.09, 0.05, 0.05, 0.04, 0.04, 0.1, 0.1, 0.07, 0.07, 0.07, 0.07]
## Bones that turn with the joint at their end: [bone, its joint, the next joint].
const LIMBS: Array = [["Rider_neck_01", 1, 2], ["Rider_upperarm_l", 3, 5], ["Rider_upperarm_r", 4, 6], ["Rider_lowerarm_l", 5, 7],
	["Rider_lowerarm_r", 6, 8], ["Rider_thigh_l", 9, 11], ["Rider_thigh_r", 10, 12], ["Rider_calf_l", 11, 13], ["Rider_calf_r", 12, 14]]
const STEP := 1.0 / 120.0
const SITS_UP_AFTER := 1.5

var age := 0.0
## Boards she may roll up against but not through, facing the ring.
var walls: Array[Plane] = []

var _skeleton: Skeleton3D
var _at := PackedVector3Array()
var _was := PackedVector3Array()
var _sticks: Array = []
var _bones: Dictionary = {}
var _poses: Dictionary = {}  ## bone -> its own pose at the moment of the fall
var _turns: Dictionary = {}  ## bone -> its rotation in the world
var _aims: Dictionary = {}
var _trunk := Basis()
var _pelvis := Quaternion()
var _ground := 0.0
var _left := 0.0
var _down := 0.0  ## seconds since the body first met the ground


## `velocity` in the world, `spin` in radians a second about the middle of the body.
func start(skeleton: Skeleton3D, velocity: Vector3, spin: Vector3, ground: float) -> void:
	_skeleton = skeleton
	_ground = ground
	for i in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(i)
		if name.begins_with("Rider_"):
			_bones[name] = i
			_poses[name] = skeleton.get_bone_pose(i)
	var middle := Vector3.ZERO
	for joint in JOINTS:
		var place: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(_bones[joint])).origin
		_at.append(place)
		middle += place / JOINTS.size()
	for i in _at.size():
		_was.append(_at[i] - (velocity + spin.cross(_at[i] - middle)) * STEP)
	for a in TRUNK.size():
		for b in range(a + 1, TRUNK.size()):
			_sticks.append([TRUNK[a], TRUNK[b], _at[TRUNK[a]].distance_to(_at[TRUNK[b]])])
	for stick: Array in STICKS:
		_sticks.append([stick[0], stick[1], _at[stick[0]].distance_to(_at[stick[1]])])
	_trunk = _frame()
	_pelvis = _world_turn("Rider_pelvis")
	for limb: Array in LIMBS:
		_turns[limb[0]] = _world_turn(limb[0])
		_aims[limb[0]] = (_at[limb[2]] - _base(limb)).normalized()


## Where the rider is, for whoever is looking.
func place() -> Vector3:
	return (_at[0] + _at[1]) * 0.5


func has_landed() -> bool:
	return _down > 0.0


func apply(delta: float) -> void:
	age += delta
	_left = minf(_left + delta, 0.1)
	while _left >= STEP:
		_left -= STEP
		_step()
	_pose()


func _step() -> void:
	var touching := 0
	for i in _at.size():
		var moved := (_at[i] - _was[i]).limit_length(14.0 * STEP)
		_was[i] = _at[i]
		if _at[i].y <= _ground + THICK[i] + 0.004:
			# Sand holds. A body rolls on, but it does not slide far.
			moved.x *= 0.965
			moved.z *= 0.965
			moved.y = maxf(moved.y, 0.0) * 0.4
			touching += 1
		_at[i] += moved * 0.9994 + Vector3.DOWN * 9.81 * STEP * STEP
	if touching > 0:
		_down += STEP
	if _down > SITS_UP_AFTER:
		_sit_up(minf((_down - SITS_UP_AFTER) / 0.8, 1.0))
	elif _down > 0.5:
		# The last of the roll goes out of the body.
		for i in _at.size():
			_was[i] = _was[i].lerp(_at[i], 0.03)
	for round_ in 6:
		for stick: Array in _sticks:
			var a: int = stick[0]
			var b: int = stick[1]
			var apart := _at[b] - _at[a]
			var length := maxf(apart.length(), 0.001)
			var share: Vector3 = apart * (0.5 * (length - float(stick[2])) / length)
			_at[a] += share
			_at[b] -= share
		for pair: Array in KEEP_OFF:
			var apart := _at[pair[1]] - _at[pair[0]]
			var length := maxf(apart.length(), 0.001)
			if length < pair[2]:
				var share: Vector3 = apart * (0.5 * (length - float(pair[2])) / length)
				_at[pair[0]] += share
				_at[pair[1]] -= share
		for i in _at.size():
			_at[i].y = maxf(_at[i].y, _ground + THICK[i])
			for wall in walls:
				var clear := wall.distance_to(_at[i]) - THICK[i]
				if clear < 0.0:
					_at[i] -= wall.normal * clear


## Unhurt: up on the seat of the breeches, knees drawn in, to see where the horse has got to.
func _sit_up(part: float) -> void:
	var feet := (_at[13] + _at[14]) * 0.5 - _at[0]
	feet.y = 0.0
	var ahead := feet.normalized() if feet.length() > 0.1 else Vector3.FORWARD
	var side := ahead.cross(Vector3.UP)
	if side.dot(_at[4] - _at[3]) < 0.0:
		side = -side
	var seat := Vector3(_at[0].x, _ground + 0.14, _at[0].z)
	var goals := {1: seat + Vector3.UP * 0.32 - ahead * 0.1, 2: seat + Vector3.UP * 0.66 - ahead * 0.02,
		11: seat + ahead * 0.36 + Vector3.UP * 0.3 - side * 0.12, 12: seat + ahead * 0.36 + Vector3.UP * 0.3 + side * 0.12}
	for i: int in goals:
		_at[i] = _at[i].lerp(goals[i], 0.05 * part)
	for i in _at.size():
		_was[i] = _was[i].lerp(_at[i], 0.12)


func _pose() -> void:
	var now := _frame()
	var turned := (now * _trunk.inverse()).orthonormalized().get_rotation_quaternion()
	_trunk = now
	_pelvis = (turned * _pelvis).normalized()
	for bone: String in _poses:
		_skeleton.set_bone_pose(_bones[bone], _poses[bone])
	var to_skeleton := _skeleton.global_transform.affine_inverse()
	var straight := _skeleton.global_basis.get_rotation_quaternion().inverse()
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(_bones["Rider_pelvis"]))
	_skeleton.set_bone_pose_position(_bones["Rider_pelvis"], parent.affine_inverse() * (to_skeleton * _at[0]))
	_turn("Rider_pelvis", straight * _pelvis)
	for limb: Array in LIMBS:
		var bone: String = limb[0]
		var aim := (_at[limb[2]] - _base(limb)).normalized()
		var carried: Vector3 = turned * _aims[bone]
		_turns[bone] = (_arc(carried, aim) * turned * _turns[bone]).normalized()
		_aims[bone] = aim
		_turn(bone, straight * _turns[bone])


func _arc(from: Vector3, to: Vector3) -> Quaternion:
	if from.dot(to) < -0.9999:
		return Quaternion(from.cross(Vector3.UP if absf(from.y) < 0.9 else Vector3.RIGHT).normalized(), PI)
	return Quaternion(from, to)


## The neck has no joint of its own: it starts where the shoulders are.
func _base(limb: Array) -> Vector3:
	return (_at[3] + _at[4]) * 0.5 if limb[1] == 1 else _at[limb[1]]


func _frame() -> Basis:
	var up := (_at[1] - _at[0]).normalized()
	var side := _at[3] - _at[4]
	side = (side - up * side.dot(up)).normalized()
	return Basis(side, up, side.cross(up))


func _world_turn(bone: String) -> Quaternion:
	return (_skeleton.global_basis.get_rotation_quaternion()
			* _skeleton.get_bone_global_pose(_bones[bone]).basis.get_rotation_quaternion()).normalized()


func _turn(bone: String, to: Quaternion) -> void:
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(_bones[bone])).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(_bones[bone], (parent.inverse() * to).normalized())
