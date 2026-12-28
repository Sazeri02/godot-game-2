class_name AutoRider
extends Node
## Rides a course by itself through the same aids a player has. Used by the tests, and good enough
## for a demo ride behind the title screen. Add it anywhere in a scene that has a horse and a
## RoundState.

## 0 sits still and hopes, 1 sets up every stride.
@export_range(0.0, 1.0) var skill := 1.0

## Rides like a person on a keyboard: keys are down or up, and every decision comes this late.
@export var reaction := 0.0

var _late: Array[Vector3] = []
var _horse: HorseController
var _judge: RoundState


func _ready() -> void:
	process_physics_priority = -1  # Give the aids before the horse reads them.


func _physics_process(_delta: float) -> void:
	if _horse == null:
		_horse = get_tree().get_first_node_in_group(&"player_horse") as HorseController
		_judge = get_tree().get_first_node_in_group(&"round_state") as RoundState
		return
	var gait := 1 if _horse.asked_gait < HorsePose.Gait.CANTER else 0
	var target := _judge.next_fence() if _judge != null else null
	if target == null:
		target = get_tree().get_first_node_in_group(&"finish_line")
	if target == null:
		_horse.ride(0.0, 0.0, false, gait)
		return
	var aids := _meet_fence(target)
	var steer := _steer_to(target)
	if reaction > 0.0:
		_late.append(Vector3(_key(steer), _key(aids.x), aids.y))
		if _late.size() <= roundi(reaction * 60.0):
			_horse.ride(0.0, 0.0, false, gait)
			return
		var then: Vector3 = _late.pop_front()
		steer = then.x
		aids = Vector2(then.y, then.z)
	_horse.ride(steer, aids.x, aids.y > 0.0, gait)


func _key(value: float) -> float:
	return signf(value) if absf(value) > 0.35 else 0.0


## Aims at a point on the straight line into the fence, closer to it as the horse gets nearer.
func _steer_to(target: Node3D) -> float:
	var local := target.global_transform.affine_inverse() * _horse.global_position
	var out := clampf(local.z * 0.5 + absf(local.x) * 0.25, 1.5, 16.0)
	var aim := target.global_transform * Vector3(0, 0, out if local.z > 3.0 else -4.0)
	var to := aim - _horse.global_position
	var bearing := wrapf(atan2(-to.x, -to.z) - _horse.global_rotation.y, -PI, PI)
	return clampf(bearing * 2.2, -1.0, 1.0)


## Returns (pace, jump): lengthen or shorten so a push-off falls on the ideal spot.
func _meet_fence(target: Node3D) -> Vector2:
	var offs := _horse.coming_push_offs()
	if offs.is_empty() or _horse.approach.fence.node != target:
		return Vector2.ZERO
	var best := 0
	for i in offs.size():
		if absf(offs[i]) < absf(offs[best]):
			best = i
	var pace := 0.0
	if _horse.distance_to_takeoff > 1.0:
		pace = clampf(offs[best] / maxf(best, 1) / 0.25, -1.0, 1.0) * skill
	# Never so short that the horse stops for want of pace.
	if _horse.speed < _horse.tuning.min_jump_speed(_horse.approach.fence.height) + 0.35:
		pace = maxf(pace, 0.0)
	return Vector2(pace, 1.0 if best == 0 else 0.0)
