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
@export var hot_view := Vector3(3.5, 2.35, 1.15)
@export var hot_fov := 66.0
@export var hot_interest := 0.75
@export var hot_limit := 0.95
@export var hot_bank := 0.12
@export var hot_aim := 0.65  ## metres above the ground: more turf, less sky
## With nothing between the rider and her body the view rides along: it rises and falls with the canter, hangs
## back when she goes and closes up when she comes back, and tips with her in a turn.
@export var ridden_sway := 0.08
@export var ridden_lag := 0.055  ## metres for every m/s2
@export var ridden_bank := 0.3  ## share of her lean
@export var peck_drop := 0.55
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
	_horse.took_off.connect(func(_fence: Node3D, quality: StringName) -> void:
		_dip.speed += 1.2
		if quality == &"perfect" and _matters():
			_start_hanging())
	_horse.rail_knocked.connect(func(_fence: Node3D) -> void: _trauma = maxf(_trauma, 0.4 + 0.6 * _horse.hit_strength))
	_horse.refused.connect(func(_fence: Node3D, _reason: StringName) -> void: _trauma = maxf(_trauma, 0.8))
	_horse.stumbled.connect(func(strength: float) -> void:
		_trauma = maxf(_trauma, strength)
		if _horse.body != null:
			_dip.speed -= peck_drop * strength * 11.0)
	snap()
	make_current()


## Jump straight to the resting position, for spawns and cuts.
func snap() -> void:
	_yaw = _horse.global_rotation.y
	_look_yaw = 0.0
	_ground = _horse.global_position.y
	_pull = 0.0
	_was_at = _horse.global_position
	_stood = 0.0
	_beside = 0.0
	_place(0.0, _horse.global_transform)


func _process(delta: float) -> void:
	_hang()
	var at := _horse.get_global_transform_interpolated()
	if at.origin.distance_to(_was_at) > 4.0:
		snap()
		return
	_was_at = at.origin
	_place(delta, at)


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
	rotate_object_local(Vector3.BACK, _roll)
	if _trauma > 0.0:
		var jolt := _trauma * _trauma * shake
		rotate_object_local(Vector3.RIGHT, jolt * sin(_clock * 61.0))
		rotate_object_local(Vector3.BACK, jolt * 0.7 * sin(_clock * 47.0 + 1.0))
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
