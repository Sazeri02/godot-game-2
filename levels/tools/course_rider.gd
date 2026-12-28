## Gameplay's automatic rider, steering along the course's track so it can get
## round turns. It times its takeoffs exactly as AutoRider does.
extends AutoRider

const LOOK_AHEAD := 5.0

var track: Curve3D
var _along := 0.0


func _steer_to(_target: Node3D) -> float:
	# Only look a little forward, or a crossing track would pull the rider over.
	var best := _along
	var nearest := INF
	for i in 24:
		var offset := _along + i * 0.5
		var gap := track.sample_baked(offset).distance_squared_to(_horse.global_position * Vector3(1, 0, 1))
		if gap < nearest:
			nearest = gap
			best = offset
	_along = best
	var to := track.sample_baked(_along + LOOK_AHEAD) - _horse.global_position
	var bearing := wrapf(atan2(-to.x, -to.z) - _horse.global_rotation.y, -PI, PI)
	return clampf(bearing * 2.2, -1.0, 1.0)
