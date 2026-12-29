class_name BodyMotion
extends RefCounted
## Half a tonne of horse on four springs, laid over the clips. The trunk sinks into a landing, sits
## down for the push-off and rocks against the pace; the legs fold to keep the hooves where the clip
## put them; the rider's back gives with it all. Everything is worked out in the visual's own space:
## metres, facing -Z, positive pitch is nose up.

## Upper joint, middle joint and the joint below, whose place must not move, for each leg.
const LEGS: Array[Array] = [
	["DEF-humerus.L", "DEF-radius.L", "DEF-metacarpus.L"], ["DEF-humerus.R", "DEF-radius.R", "DEF-metacarpus.R"],
	["DEF-femur.L", "DEF-tibia.L", "DEF-metatarsus.L"], ["DEF-femur.R", "DEF-tibia.R", "DEF-metatarsus.R"]]
const ROOT := "GLTF_created_0_rootJoint"
const BACK: Array[String] = ["Rider_spine_01", "Rider_spine_02", "Rider_spine_03"]
const HEAD: Array[String] = ["Rider_neck_01", "Rider_head"]
const NECK: Array[String] = ["DEF-neck_01", "DEF-neck_02", "DEF-neck_03", "DEF-neck_04"]
const PIVOT := Vector3(0.0, 1.2, 0.25)


## A damped spring that settles on `target`.
class Spring:
	var value := 0.0
	var speed := 0.0
	var target := 0.0
	var stiffness: float  ## how fast it swings, in rad/s
	var damping: float  ## 1 never overshoots

	func _init(rate: float, damp: float) -> void:
		stiffness = rate
		damping = damp

	func step(delta: float) -> void:
		speed += ((target - value) * stiffness * stiffness - 2.0 * damping * stiffness * speed) * delta
		value += speed * delta


var heave := Spring.new(15.0, 0.5)  ## metres above or below where the clip has the trunk
var pitch := Spring.new(12.0, 0.55)
var rider := Spring.new(11.0, 0.45)  ## the rider's back, positive is folded forward
var neck := Spring.new(9.0, 0.5)  ## positive reaches down and forward

var _skeleton: Skeleton3D
var _bones: Dictionary = {}
var _planted := 1.0
var _root_rest: Transform3D  ## no clip moves the root, so it always starts from here


func setup(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	var wanted: Array = [ROOT] + BACK + HEAD + NECK
	for leg in LEGS:
		wanted.append_array(leg)
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		for each: String in wanted:
			if bone == each or bone.begins_with(each + "_"):
				_bones[each] = i
	_root_rest = skeleton.get_bone_pose(_bones[ROOT])


## The forelegs take the weight first, so the front goes down before the back.
func land(impact: float, stumble: float) -> void:
	heave.speed -= 1.0 + 3.4 * impact + 1.2 * stumble
	pitch.speed -= 1.0 * impact + 3.6 * stumble
	rider.speed += 3.2 * impact + 6.0 * stumble
	neck.speed += 1.2 * impact + 9.0 * stumble


## The hind legs fire: the front is already up, the rider goes with it.
func push_off(power: float) -> void:
	heave.speed += 0.9 * power
	pitch.speed += 0.5 * power
	rider.speed += 1.4 * power


## A leg hit a rail.
func knock(strength: float) -> void:
	pitch.speed -= 1.2 * strength
	rider.speed += 1.4 * strength


## The horse says no: head up, haunches down, and the rider keeps going.
func balk() -> void:
	heave.speed -= 1.6
	neck.speed -= 3.5
	rider.speed += 5.0


func apply(pose: HorsePose, to_visual: Transform3D, delta: float) -> void:
	_follow(pose)
	var left := minf(delta, 0.1)
	while left > 0.0:
		var step := minf(left, 1.0 / 90.0)
		for spring: Spring in [heave, pitch, rider, neck]:
			spring.step(step)
		left -= step
	_planted = lerpf(_planted, 0.0 if pose.airborne else 1.0, 1.0 - exp(-22.0 * delta))
	_move_trunk(to_visual)
	_move_backs(to_visual)


## Where the springs want to be for what the horse is doing.
func _follow(pose: HorsePose) -> void:
	heave.target = 0.0
	pitch.target = 0.0
	rider.target = 0.0
	neck.target = 0.0
	if pose.airborne:
		return
	var braking := clampf(-pose.surge / 5.0, 0.0, 1.0)
	var driving := clampf(pose.surge / 3.0, 0.0, 1.0)
	var sitting := maxf(pose.gather * 0.6, 1.0 if pose.jump_coming else 0.0)
	# Stopping and collecting go through the hindquarters: they sink and the front comes up.
	heave.target = -0.035 * braking - 0.055 * sitting - 0.025 * absf(pose.turn) * float(pose.gait >= HorsePose.Gait.CANTER)
	pitch.target = 0.05 * braking + 0.015 * driving + 0.055 * sitting
	rider.target = 0.10 * driving - 0.12 * braking
	neck.target = 0.06 * driving - 0.05 * braking
	# Backing off: weight behind, head up, and the rider sits up with it. A horse that has made up its mind
	# to go lets the neck out again, and the jump raises the head by itself.
	var unsure := pose.doubt * (0.25 if pose.jump_coming else 1.0)
	heave.target -= 0.08 * unsure
	pitch.target += 0.12 * unsure
	neck.target -= unsure * (0.85 + 0.35 * sin(pose.phase * TAU))
	rider.target -= 0.08 * unsure
	# A hand on it while it stands: the neck comes down, a little more each time.
	neck.target += 0.28 * pose.stroke
	# Wound up: a higher, shorter neck.
	neck.target -= 0.16 * maxf(pose.tension - 0.25, 0.0)
	# A pat takes the rider's shoulders down over the neck for a moment.
	rider.target += 0.32 * sin(PI * clampf(pose.pat, 0.0, 1.0))
	if pose.refusing:
		heave.target = -0.13 * braking
		pitch.target = 0.15 * braking
		neck.target = -0.22 * braking
		rider.target = 0.5 * braking
		return
	if pose.gait >= HorsePose.Gait.CANTER:
		# A shade more swing than the clip has, and more again in a collected canter.
		var swing := remap(clampf(pose.speed, 4.5, 8.0), 4.5, 8.0, 0.017, 0.008)
		pitch.target += swing * cos((pose.phase - 0.34) * TAU)
		heave.target += 0.006 * cos((pose.phase - 0.58) * TAU)
		# A forward canter is ridden off the horse's back, a gallop folded over a stretched neck.
		var forward := clampf((pose.speed - 6.0) / 3.5, 0.0, 1.0)
		rider.target += 0.42 * forward
		neck.target += 0.18 * forward * forward
		if pose.carried > 0.0 or pose.ahead != 0.0:
			# Light in front: the withers rise with every stride and the neck comes up and arches. Flat, she runs
			# downhill with her nose out. The rider's own weight is where the rider has put it.
			pitch.target += 0.045 * (pose.carried - 0.4) + 0.016 * pose.carried * cos((pose.phase - 0.34) * TAU)
			heave.target += 0.014 * pose.carried * cos((pose.phase - 0.58) * TAU)
			neck.target -= 0.22 * (pose.carried - 0.35)
			rider.target += 1.3 * pose.ahead
		# Sent on or sat up on, whatever the speed is so far: the rider's back says what was asked.
		rider.target += 0.2 * maxf(pose.seat, 0.0) * (1.0 - forward) - (0.42 * forward + 0.24) * maxf(-pose.seat, 0.0)
		neck.target += 0.08 * maxf(pose.seat, 0.0) - 0.2 * maxf(-pose.seat, 0.0)


## A bad one: down on her knees, nose along the ground, and up again.
func pitch_on_her_nose(strength: float) -> void:
	heave.speed -= 4.6 * strength
	pitch.speed -= 5.2 * strength
	neck.speed += 6.0 * strength
	rider.speed += 7.0 * strength


func _move_trunk(to_visual: Transform3D) -> void:
	var places: Array[Transform3D] = []
	for leg in LEGS:
		places.append(_skeleton.get_bone_global_pose(_bones[leg[2]]))
	var move := Transform3D(Basis(), PIVOT + Vector3.UP * clampf(heave.value, -0.34, 0.1)) \
			* Transform3D(Basis(Vector3.RIGHT, clampf(pitch.value, -0.38, 0.2)), Vector3.ZERO) \
			* Transform3D(Basis(), -PIVOT)
	var root: int = _bones[ROOT]
	var moved := to_visual.affine_inverse() * move * to_visual * _root_rest
	_skeleton.set_bone_pose_position(root, moved.origin)
	_skeleton.set_bone_pose_rotation(root, moved.basis.get_rotation_quaternion())
	if _planted < 0.01:
		return
	for i in LEGS.size():
		_plant(LEGS[i], places[i])


## Folds or opens a leg so that its lower joint comes back to `place`.
func _plant(leg: Array, place: Transform3D) -> void:
	var a := _skeleton.get_bone_global_pose(_bones[leg[0]]).origin
	var b := _skeleton.get_bone_global_pose(_bones[leg[1]]).origin
	var lower := _skeleton.get_bone_global_pose(_bones[leg[2]])
	var c := lower.origin
	var target := c.lerp(place.origin, _planted)
	var upper := a.distance_to(b)
	var under := b.distance_to(c)
	var reach := clampf(a.distance_to(target), absf(upper - under) + 0.01, (upper + under) * 0.998)
	var axis := (a - b).cross(c - b)
	if axis.length() < 0.0001:
		return
	axis = axis.normalized()
	var now := (a - b).angle_to(c - b)
	var then := acos(clampf((upper * upper + under * under - reach * reach) / (2.0 * upper * under), -1.0, 1.0))
	var bend := Quaternion(axis, then - now)
	var foot := b + bend * (c - b)
	var swing := Quaternion((foot - a).normalized(), (target - a).normalized())
	_turn(_bones[leg[0]], swing)
	_turn(_bones[leg[1]], swing * bend * swing.inverse())
	# The foot keeps the angle the clip gave it.
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(_bones[leg[2]])).basis
	var angle := lower.basis.get_rotation_quaternion().slerp(place.basis.get_rotation_quaternion(), _planted)
	_skeleton.set_bone_pose_rotation(_bones[leg[2]], parent.get_rotation_quaternion().inverse() * angle)


func _move_backs(to_visual: Transform3D) -> void:
	var side := (to_visual.basis.inverse() * Vector3.RIGHT).normalized()
	# The rider keeps some of the trunk's rocking out of the shoulders, and the head nearly level.
	var fold := clampf(rider.value + pitch.value * 0.6, -0.3, 0.55)
	for bone in BACK:
		_turn(_bones[bone], Quaternion(side, -fold / BACK.size()))
	for bone in HEAD:
		_turn(_bones[bone], Quaternion(side, fold * 0.75 / HEAD.size()))
	var reach := clampf(neck.value - pitch.value * 0.5, -0.5, 0.5)
	for bone in NECK:
		_turn(_bones[bone], Quaternion(side, -reach / NECK.size()))


## Turns a bone, and all below it, about its own joint. `turn` is in the skeleton's space.
func _turn(bone: int, turn: Quaternion) -> void:
	var now := _skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(bone, parent.inverse() * turn * now)
