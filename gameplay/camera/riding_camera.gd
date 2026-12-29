class_name RidingCamera
extends Camera3D
## Follows the horse from behind the rider's shoulder. It answers the rein before the horse has
## turned, looks toward the next fence, and carries a trace of the stride, small enough that the
## player can still read distances.

@export var horse_path: NodePath = ^".."
@export var distance := 4.6
@export var height := 2.5
## Sits a little to the right, so the ground between the horse and the fence is not hidden.
@export var shoulder := 1.5
@export var aim := 0.55  ## how much of that it keeps in where it looks
@export var base_fov := 60.0
## Seconds to catch up with a change of direction, and with a change of height over a fence.
@export var turn_lag := 0.2
@export var rise_lag := 0.22
## Rises by this much in front of a fence, to see the ground before it.
@export var approach_rise := 1.0
## Sinks by this much in flight and follows only this share of the jump, so the horse is seen to
## climb against the sky.
@export var flight_drop := 1.15
@export var flight_follow := 0.3
## How much the view turns toward a next fence that is off to the side, 0..1, and its limit.
@export var next_interest := 0.4
@export var next_limit := 0.5
## How far the view leans toward the fence ahead, 0..1.
@export var fence_interest := 0.45
## Lean of the horizon in the tightest turn, in radians, and rise and fall with the canter, in m.
@export var bank := 0.05
@export var stride_sway := 0.045
## Drop and shake of the view at the heaviest landing, in metres, and the turf-level rush of a
## forward canter.
@export var landing_drop := 0.34
@export var shake := 0.05
@export var rush_drop := 0.3
## Time stretches by this much at the top of a perfect jump that meant something: a very big fence, or one
## the horse did not want to jump. 1 switches it off.
@export var hang_time := 0.68
@export var hang_from := 1.45  ## metres, the lowest fence that counts as very big
@export_flags_3d_physics var blockers := 1
@export_group("Against the clock")
## Low and close behind a hot horse, and looking well round the corner: the next fence has to be on the
## screen before the turn to it is ridden.
@export var hot_view := Vector3(3.35, 1.95, 1.0)
@export var hot_fov := 50.0
@export var hot_interest := 0.75
@export var hot_limit := 0.95
@export var hot_bank := 0.12
@export var hot_aim := 1.35  ## metres above the ground
## Going at a fence it sinks to this height, under the top rail, and in the air it stays there until the
## fence has to be passed. Then it goes over after her, this far above the rails, and comes down behind her.
@export var low_eye := 1.12
@export var over_rails := 0.42
@export var sinks_from := 15.0  ## metres before the fence
## Degrees of view that open up from a canter to flat out.
@export var hot_rush := 17.0
@export var board_room := 0.8  ## metres it keeps from the boards
@export var hot_near := 0.55  ## metres it closes up on her before a fence
## With nothing between the rider and her body the view rides along: it rises and falls with the canter, hangs
## back when she goes and closes up when she comes back, and tips with her in a turn.
@export var ridden_sway := 0.08
@export var ridden_lag := 0.055  ## metres for every m/s2
@export var ridden_bank := 0.3  ## share of her lean
@export var peck_drop := 0.55
@export var fall_distance := 2.9  ## metres it keeps from a rider on the ground
@export var fall_pace := 0.42  ## what time slows to as the rider leaves the saddle
@export_group("Partnership")
## A horse with opinions is ridden from closer in and further out to the side, or its rider would
## hide the head and ears that say what it thinks. x is distance, y height, z shoulder.
@export var bond_view := Vector3(3.7, 2.85, 2.35)
## How much closer the view comes when something worries it, in metres and degrees.
@export var bond_aim := 0.3  ## how far off its shoulder it looks, so the horse stays in the picture
@export var worry_step := 0.35
@export var worry_fov := 7.0
## Where it goes when the horse stands, in the horse's own space, and what it looks at: her head, her neck
## within reach of a thumb, and whatever she has stopped at.
@export var stand_spot := Vector3(2.9, 1.9, -2.1)
@export var stop_spot := Vector3(2.9, 2.0, 0.55)  ## the same in front of a fence, clear of its wing
@export var stand_target := Vector3(0.0, 1.45, -1.15)
@export var stand_after := 0.5  ## seconds
@export var stand_lag := 0.45

var _horse: HorseController
var _was_at := Vector3.ZERO
var _yaw := 0.0
var _look_yaw := 0.0
var _ground := 0.0
var _pull := 0.0
var _sink := 0.0
var _dip := BodyMotion.Spring.new(11.0, 0.42)
var _trauma := 0.0  ## how much of the shake is left
var _clock := 0.0
var _hanging := false
var _normal_scale := 1.0
var _normal_ticks := 60
var _focus := 0.0
var _roll := 0.0
var _aim_height := 1.1
var _sway := 0.0
var _stood := 0.0  ## seconds the horse has been standing
var _beside := 0.0  ## 0..1, how far the view has come round to its head
var _over: Node3D  ## the fence it still has to get over itself
var _over_depth := 0.0
var _over_top := 0.0
var _eye := 0.0  ## its own height, when it rides low
var _fall := 0.0  ## and how fast that changes
var _watching := -1.0  ## seconds since the rider came off, or -1
var _from_here := false  ## she stopped and stands in the way: look over her, not through her
var _drift := Vector3.ZERO  ## the speed it still has when it lets the horse go
var _last := Vector3.ZERO
var _seen := Vector3.ZERO  ## what it looks at
var _worry := 0.0  ## 0..1, how much the view leans in to see what the horse thinks


func _ready() -> void:
	_horse = get_node(horse_path) as HorseController
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if Bond.current != null:
		distance = bond_view.x
		height = bond_view.y
		shoulder = bond_view.z
		aim = bond_aim
	if _horse.hot:
		distance = hot_view.x
		height = hot_view.y
		shoulder = hot_view.z
		base_fov = hot_fov
		next_interest = hot_interest
		next_limit = hot_limit
		bank = hot_bank
		approach_rise = 0.6
		_aim_height = hot_aim
		rush_drop = 0.4
	if _horse.is_ridden():
		stride_sway = ridden_sway
	_horse.landed.connect(func(impact: float) -> void:
		_dip.speed -= landing_drop * impact * 24.0
		_trauma = maxf(_trauma, 0.45 * impact))
	_horse.took_off.connect(func(fence: Node3D, quality: StringName) -> void:
		_dip.speed += 1.2
		_over = fence
		_over_top = _horse.jumping_height()
		_over_depth = _horse.jumping_spread()
		if quality == &"perfect" and _matters():
			_start_hanging())
	_horse.rail_knocked.connect(func(_fence: Node3D) -> void: _trauma = maxf(_trauma, 0.4 + 0.6 * _horse.hit_strength))
	_horse.refused.connect(func(_fence: Node3D, _reason: StringName) -> void: _trauma = maxf(_trauma, 0.8))
	_horse.stumbled.connect(func(strength: float) -> void:
		_trauma = maxf(_trauma, strength)
		if _horse.body != null:
			_dip.speed -= peck_drop * strength * 11.0)
	_horse.rider_fell.connect(func(how: StringName) -> void:
		_watching = 0.0
		_from_here = how == &"stopped"
		_trauma = 0.7
		_stop_hanging()
		if _horse.is_physics_processing():
			_start_hanging())
	snap()
	make_current()


## Jump straight to the resting position, for spawns and cuts.
func snap() -> void:
	_yaw = _horse.global_rotation.y
	_look_yaw = 0.0
	_ground = _horse.global_position.y
	_pull = 0.0
	_over = null
	_eye = height
	_fall = 0.0
	_was_at = _horse.global_position
	_stood = 0.0
	_beside = 0.0
	_watching = -1.0
	_place(0.0, _horse.global_transform)
	_last = global_position
	_drift = Vector3.ZERO


func _process(delta: float) -> void:
	_hang()
	var at := _horse.get_global_transform_interpolated()
	if _watching >= 0.0:
		if _horse.state == HorseController.State.FALLEN:
			_watch_the_fall(delta)
			return
		_stop_hanging()
		snap()
		return
	if at.origin.distance_to(_was_at) > 4.0:
		snap()
		return
	_was_at = at.origin
	_place(delta, at)
	if delta > 0.0:
		_drift = _drift.lerp((global_position - _last) / delta, _ease(0.1, delta))
		_seen = global_position - global_basis.z * 5.0
	_last = global_position


## The horse goes on without anybody. The view stays with the one on the ground: it runs out its speed, down
## near the sand, and keeps its distance.
func _watch_the_fall(delta: float) -> void:
	_watching += delta
	_trauma = move_toward(_trauma, 0.0, delta * 1.8)
	_clock += delta
	var who := _horse.rider_place()
	_drift *= exp(-(6.0 if _from_here else 1.7) * delta)
	var spot := global_position + _drift * delta
	var off := (spot - who) * Vector3(1, 0, 1)
	if off.length() < fall_distance:
		spot += off.normalized() * (fall_distance - off.length()) * _ease(0.12, delta)
	elif off.length() > fall_distance + 0.8 and not _from_here:
		spot -= off.normalized() * (off.length() - fall_distance - 0.8) * _ease(0.28, delta)
	if _from_here:
		# Out to the side of her quarters.
		var beside := _horse.global_transform.affine_inverse() * spot
		beside.x = lerpf(beside.x, 1.7, _ease(0.45, delta))
		beside.z = lerpf(beside.z, 2.3, _ease(0.3, delta))
		spot = _horse.global_transform * beside
	spot.y = lerpf(spot.y, _horse.global_position.y + 3.1 if _from_here else who.y * 0.25 + 0.75, _ease(0.35, delta))
	if not _from_here:
		# Round the horse, not through her.
		var by := _horse.global_transform.affine_inverse() * spot
		if absf(by.z) < 2.3 and absf(by.x) < 1.5 and by.y < 2.6:
			var side := signf((_horse.global_transform.affine_inverse() * who).x)
			by.x = lerpf(by.x, 1.5 * (side if side != 0.0 else 1.0), _ease(0.07, delta))
			by.y = lerpf(by.y, 2.6, _ease(0.12, delta))
			spot = _horse.global_transform * by
	for wall in _horse.boards:
		spot += wall.normal * maxf(0.9 - wall.distance_to(spot), 0.0)
	global_position = _clear_of_walls(who + Vector3.UP * 0.4, spot)
	_seen = _seen.lerp(who + Vector3.UP * 0.12, _ease(0.1, delta))
	if global_position.distance_to(_seen) > 0.3:
		look_at(_seen, Vector3.UP)
	_roll = lerpf(_roll, 0.0, _ease(0.4, delta))
	_jolt()
	fov = lerpf(fov, 46.0, _ease(0.5, delta))


## Where a low view has to be right now: down behind her quarters, and up in time for whatever she has just
## jumped. It falls like anything else does, so it lands after her.
func _low_eye(delta: float, horse: Transform3D) -> float:
	var near := 0.0
	var fence := _horse.approach
	if fence != null and _horse.speed > 3.0:
		near = 1.0 - smoothstep(4.0, sinks_from, fence.distance)
	if _horse.pose.airborne:
		near = 1.0
	var wanted := lerpf(height, low_eye, near)
	if is_instance_valid(_over):
		var at := _over.global_transform.affine_inverse() * global_position
		if at.z < -_over_depth - 0.5 or at.z > 9.0 or absf(at.x) > 4.0:
			_over = null
		else:
			var up := 1.0 - smoothstep(0.35, 2.6, at.z)
			wanted = maxf(wanted, lerpf(low_eye, _over.global_position.y + _over_top + over_rails, up))
	if delta <= 0.0:
		_eye = wanted
		return _eye
	if wanted > _eye:
		_eye = lerpf(_eye, wanted, _ease(0.09, delta))
		_fall = 0.0
	else:
		_fall += 9.0 * delta
		var next := maxf(_eye - _fall * delta, lerpf(_eye, wanted, _ease(0.12, delta)))
		if next <= wanted + 0.03 and _fall > 1.5:
			_dip.speed -= 1.1
			_fall = 0.0
		_eye = maxf(next, wanted)
	return _eye + horse.origin.y * (0.0 if _horse.pose.airborne else 1.0)


## Low and close behind a horse that is going somewhere.
func _chase(delta: float, horse: Transform3D, heading: float) -> void:
	var pose := _horse.pose
	var fence := _horse.approach
	var near := 0.0
	var wanted := pose.turn * 0.34 + clampf(pose.look * next_interest, -next_limit, next_limit)
	if fence != null and fence.distance > 1.5:
		near = 1.0 - smoothstep(5.0, 24.0, fence.distance)
		var to_fence := fence.fence.node.global_position - horse.origin
		var bearing := wrapf(atan2(-to_fence.x, -to_fence.z) - heading, -PI, PI)
		wanted = lerpf(wanted, clampf(bearing, -0.6, 0.6), near * 0.6)
	if InputMap.has_action(&"look_left"):
		wanted += Input.get_axis(&"look_right", &"look_left") * 1.2
	_look_yaw = lerpf(_look_yaw, wanted, _ease(0.2, delta))
	_focus = lerpf(_focus, near, _ease(0.35, delta))
	var fast := clampf((pose.speed - 4.5) / 5.0, 0.0, 1.2)
	_roll = lerpf(_roll, pose.lean * ridden_bank * 1.4, _ease(0.2, delta))
	var riding := pose.gait >= HorsePose.Gait.CANTER and not pose.airborne
	_sway = lerpf(_sway, sin(pose.phase * TAU - 2.6) * stride_sway * (0.8 + 0.6 * fast) if riding else 0.0, _ease(0.05, delta))
	_worry = lerpf(_worry, clampf(pose.doubt * 3.0, 0.0, 1.0) if not pose.airborne else 0.0, _ease(0.4, delta))
	var back := distance - hot_near * _focus - worry_step * _worry + 0.3 * fast + 0.35 * _pull + _sway * 1.5
	if not pose.airborne:
		back += clampf(pose.surge * ridden_lag * 1.6, -0.5, 0.5)
	var behind := Basis(Vector3.UP, _yaw + _look_yaw * 0.45)
	var eye := _low_eye(delta, horse) + clampf(_dip.value, -0.55, 0.3) + _sway
	var pivot := Vector3(horse.origin.x, _ground + 1.6, horse.origin.z)
	var spot := Vector3(horse.origin.x, maxf(eye, 0.45), horse.origin.z) + behind * Vector3(shoulder, 0.0, back)
	# The boards are lower than the lens. Over them is where people lean.
	for wall in _horse.boards_near():
		spot += wall.normal * maxf(board_room - wall.distance_to(spot), 0.0)
	global_position = _clear_of_walls(pivot, spot)
	var view := Basis(Vector3.UP, _yaw + _look_yaw)
	# In the air it looks up at her, on the ground along her neck at what is coming.
	var up := _ground + _aim_height + 0.45 * _pull + clampf(_dip.value, -0.55, 0.3) * 0.35
	var target := Vector3(horse.origin.x, up, horse.origin.z) + view * Vector3(shoulder * aim, 0, -5.0)
	_come_round(delta, horse, target)
	fov = lerpf(fov, base_fov + hot_rush * fast - 4.0 * _focus * (1.0 - _pull) - worry_fov * _worry, _ease(0.3, delta))


func _jolt() -> void:
	rotate_object_local(Vector3.BACK, _roll)
	if _trauma > 0.0:
		var jolt := _trauma * _trauma * shake
		rotate_object_local(Vector3.RIGHT, jolt * sin(_clock * 61.0))
		rotate_object_local(Vector3.BACK, jolt * 0.7 * sin(_clock * 47.0 + 1.0))


func _place(delta: float, horse: Transform3D) -> void:
	var heading := horse.basis.get_euler().y
	var pose := _horse.pose
	_yaw = lerp_angle(_yaw, heading, _ease(turn_lag, delta))
	_ground = lerpf(_ground, horse.origin.y * (flight_follow if pose.airborne else 1.0), _ease(rise_lag, delta))
	_pull = lerpf(_pull, 1.0 if pose.airborne else 0.0, _ease(0.25, delta))
	# Down for the climb, then up again in time to pass over the fence behind the horse.
	var climbing := pose.airborne and pose.flight < 0.5
	_sink = lerpf(_sink, 1.0 if climbing else (-0.35 if pose.airborne or pose.since_landing < 0.35 else 0.0),
			_ease(0.17, delta))
	_dip.step(minf(delta, 1.0 / 30.0))
	_trauma = move_toward(_trauma, 0.0, delta * 1.8)
	if not pose.airborne:
		_trauma = maxf(_trauma, minf(absf(_horse.slide) * 1.6, 0.6))
	_clock += delta
	if _horse.hot:
		_chase(delta, horse, heading)
		_jolt()
		return

	# Look where the ride is going: into the bend, then toward the fence.
	# Before that, toward the next fence, so the player knows where to turn while still in the air.
	var wanted := pose.turn * 0.3 + clampf(pose.look * next_interest, -next_limit, next_limit)
	var fence := _horse.approach
	var near := 0.0
	if fence != null and fence.distance > 1.5:
		near = clampf(1.0 - fence.distance / 26.0, 0.0, 1.0) * fence_interest
		var to_fence := fence.fence.node.global_position - horse.origin
		var bearing := wrapf(atan2(-to_fence.x, -to_fence.z) - heading, -PI, PI)
		wanted = lerpf(wanted, clampf(bearing, -0.6, 0.6), near)
	if InputMap.has_action(&"look_left"):
		wanted += Input.get_axis(&"look_right", &"look_left") * 1.2
	_look_yaw = lerpf(_look_yaw, wanted, _ease(0.22, delta))
	_focus = lerpf(_focus, near, _ease(0.35, delta))

	var fast := clampf((pose.speed - 5.0) / 3.5, 0.0, 1.35)
	_roll = lerpf(_roll, pose.lean * ridden_bank if _horse.body != null else pose.turn * bank, _ease(0.3, delta))
	var riding := pose.gait >= HorsePose.Gait.CANTER and not pose.airborne
	_sway = lerpf(_sway, sin(pose.phase * TAU - 2.6) * stride_sway if riding else 0.0, _ease(0.05, delta))
	_worry = lerpf(_worry, clampf(pose.doubt * 3.0, 0.0, 1.0) if not pose.airborne else 0.0, _ease(0.4, delta))
	var back := distance - worry_step * _worry + 0.35 * fast + 0.7 * _pull + _sway * 1.6
	if _horse.body != null and not pose.airborne:
		back += clampf(pose.surge * ridden_lag, -0.35, 0.35)
	var behind := Basis(Vector3.UP, _yaw + _look_yaw * 0.35)
	var pivot := Vector3(horse.origin.x, _ground + 1.7, horse.origin.z)
	var spot := pivot + behind * Vector3(shoulder, height - 1.7 - flight_drop * _sink + approach_rise * _focus / fence_interest + clampf(_dip.value, -0.6, 0.3) + _sway
			- rush_drop * fast * (1.0 - _focus / fence_interest), back)
	global_position = _clear_of_walls(pivot, spot)

	# Aim well ahead of the horse so the ground before the fence stays in view.
	var view := Basis(Vector3.UP, _yaw + _look_yaw)
	var target := Vector3(horse.origin.x, _ground + _aim_height, horse.origin.z) + view * Vector3(shoulder * aim, 0, -5.0)
	_come_round(delta, horse, target)
	_jolt()
	fov = lerpf(fov, base_fov + 11.0 * fast - 3.0 * _focus - worry_fov * _worry + 2.0 * _pull, _ease(0.4, delta))


## Beside a horse that stands, behind one that goes. Only for a partnership: nobody else needs to see its face.
func _come_round(delta: float, horse: Transform3D, target: Vector3) -> void:
	var standing := _horse.bond != null and absf(_horse.speed) < 0.3 and _horse.accepts_input
	_stood = _stood + delta if standing else 0.0
	var wanted := float(standing and _stood > stand_after)
	_beside = lerpf(_beside, wanted, _ease(stand_lag, delta))
	if _beside < 0.001:
		look_at(target, Vector3.UP)
		return
	var share := smoothstep(0.0, 1.0, _beside)
	var level := Transform3D(Basis(Vector3.UP, horse.basis.get_euler().y), horse.origin)
	var pivot := level * Vector3(0.0, 1.5, -0.6)
	# Round her, not through her.
	var from := global_position - pivot
	var to := level * (stop_spot if _horse.has_stopped() else stand_spot) - pivot
	var turned := from.normalized().slerp(to.normalized(), share) * lerpf(from.length(), to.length(), share)
	global_position = _clear_of_walls(pivot, pivot + turned)
	look_at(target.lerp(level * stand_target, share), Vector3.UP)


func _matters() -> bool:
	if _horse.bond != null:
		return _horse.bond.was_worried()
	return _horse.jumping_height() >= hang_from


## A perfect jump gets a breath of extra air. The round's clock slows with everything else, so it
## costs nobody any time.
func _start_hanging() -> void:
	if hang_time >= 1.0 or _hanging or not _horse.is_physics_processing():
		return
	_hanging = true
	_normal_scale = Engine.time_scale
	_normal_ticks = Engine.physics_ticks_per_second


func _hang() -> void:
	if not _hanging:
		return
	if _watching >= 0.0:
		if _watching > 0.85 or not _horse.is_physics_processing():
			_stop_hanging()
		else:
			_stretch(lerpf(fall_pace, 1.0, smoothstep(0.35, 0.85, _watching)))
		return
	var pose := _horse.pose
	if not pose.airborne or not _horse.is_physics_processing():
		_stop_hanging()
		return
	_stretch(lerpf(1.0, hang_time, smoothstep(0.0, 1.0, sin(pose.flight * PI))))


## Fewer ticks a second, each as long as ever, so the ride itself is unchanged.
func _stretch(pace: float) -> void:
	var ticks := maxi(roundi(_normal_ticks * pace), 1)
	Engine.time_scale = _normal_scale * ticks / _normal_ticks
	Engine.physics_ticks_per_second = ticks


func _stop_hanging() -> void:
	if _hanging:
		_hanging = false
		_stretch(1.0)


func _exit_tree() -> void:
	_stop_hanging()


func _clear_of_walls(from: Vector3, to: Vector3) -> Vector3:
	if not is_inside_tree() or get_world_3d() == null:
		return to
	var query := PhysicsRayQueryParameters3D.create(from, to, blockers, [_horse.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return to if hit.is_empty() else (hit["position"] as Vector3).lerp(from, 0.08)


## Frame-rate independent smoothing. A delta of 0 means "go there now".
func _ease(lag: float, delta: float) -> float:
	return 1.0 if delta <= 0.0 else 1.0 - exp(-delta / lag)
