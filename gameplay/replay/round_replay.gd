class_name RoundReplay
extends Node
## Shows a finished round again through TV cameras. The real horse rides it, so sound, dust and
## crowd come along. Add it to the arena, then call play(judge). skip() or finished ends it.

signal shot_changed(shot: ReplayShots.Shot)
signal finished

const SLOW := 0.35
const LEAD_IN := 60  ## ticks shown before the clock starts

var tick := 0

var _ride: RideRecording
var _horse: HorseController
var _fences: Array[Node] = []
var _rails: Array[Node] = []
var _shots: Array[ReplayShots.Shot] = []
var _shot: ReplayShots.Shot
var _slow: Array[Vector2i] = []
var _next_event := 0
var _next_rail := 0
var _camera := Camera3D.new()
var _aim := Vector3.ZERO
var _full_speed := 1.0
var _full_ticks := 60
var _pace := 1.0  ## 1 is real time
var _playing := false


func _ready() -> void:
	process_physics_priority = -10
	set_physics_process(false)
	set_process(false)


func play(judge: RoundState) -> void:
	_horse = get_tree().get_first_node_in_group(&"player_horse") as HorseController
	_ride = judge.recording
	if _horse == null or _ride == null or _ride.ticks() < 2:
		finished.emit.call_deferred()
		return
	_full_speed = Engine.time_scale
	_full_ticks = Engine.physics_ticks_per_second
	_fences = get_tree().get_nodes_in_group(&"jump_fences")
	_rails = get_tree().get_nodes_in_group(&"poles")
	for fence in _fences:
		if fence.has_method(&"reset"):
			fence.call(&"reset")
	for rail: RigidBody3D in _rails:
		rail.freeze = true  # From here on the recording moves them.
	_horse.set_physics_process(false)
	_horse.accepts_input = false
	for helper: NodePath in [^"TakeoffGuide", ^"TouchAids"]:
		var node := _horse.get_node_or_null(helper)
		if node != null:
			node.set(&"visible", false)
			node.process_mode = Node.PROCESS_MODE_DISABLED

	tick = maxi(_ride.clock_from - LEAD_IN, 0)
	while _next_event < _ride.events.size() and _ride.events[_next_event][0] < tick:
		_next_event += 1
	var spots: Array[Vector3] = []
	for fence: Node3D in _fences:
		spots.append(fence.global_position)
	_shots = ReplayShots.plan(_ride, tick, spots)
	_find_slow_motion()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.near = 0.3
	_camera.far = 600.0
	add_child(_camera)
	_show_tick(1.0 / RideRecording.TICKS_PER_SECOND)
	_horse.reset_physics_interpolation()
	_playing = true
	_cut()
	_camera.make_current()
	set_physics_process(true)
	set_process(true)


func skip() -> void:
	_stop()


## The last jump, and every rail that came down.
func _find_slow_motion() -> void:
	var jumps := ReplayShots.jumps(_ride)
	for i in jumps.size():
		var down := _ride.events.any(func(e: Array) -> bool:
			return e[1] == &"rail_knocked" and e[0] >= jumps[i].x and e[0] <= jumps[i].y)
		if down or i == jumps.size() - 1:
			_slow.append(Vector2i(jumps[i].x - 8, jumps[i].y + (30 if down else 4)))


func _physics_process(delta: float) -> void:
	tick += 1
	if tick >= _ride.ticks():
		_stop()
		return
	_show_tick(delta)
	var wanted := 1.0
	for part in _slow:
		if tick >= part.x and tick <= part.y:
			wanted = SLOW
	_run_at(lerpf(_pace, wanted, 0.25))
	if _shot != null and tick >= _shot.to:
		_cut()


## Fewer ticks a second, each still 1/60 s of riding.
func _run_at(pace: float) -> void:
	_pace = pace
	var ticks := maxi(roundi(_full_ticks * pace), 1)
	Engine.time_scale = _full_speed * ticks / _full_ticks
	Engine.physics_ticks_per_second = ticks


func _show_tick(delta: float) -> void:
	while _next_rail < _ride.rails.size() and _ride.rails[_next_rail] <= tick:
		_move_rail(_next_rail)
		_next_rail += RideRecording.ROW
	_ride.read_pose(tick, _horse.pose)
	_horse.show_recorded(_ride.transform(tick), delta)
	while _next_event < _ride.events.size() and _ride.events[_next_event][0] <= tick:
		_send(_ride.events[_next_event])
		_next_event += 1


func _move_rail(row: int) -> void:
	var r := _ride.rails
	var index := int(r[row + 1])
	if index < _rails.size() and is_instance_valid(_rails[index]):
		var turn := Quaternion(r[row + 5], r[row + 6], r[row + 7], r[row + 8]).normalized()
		(_rails[index] as Node3D).global_transform = Transform3D(Basis(turn),
				Vector3(r[row + 2], r[row + 3], r[row + 4]))


func _send(event: Array) -> void:
	var args: Array = event[2].duplicate()
	if event[1] != &"landed" and event[1] != &"footfall":
		args[0] = _fences[args[0]] if args[0] >= 0 and args[0] < _fences.size() else null
	_horse.emit_signal.callv([event[1]] + args)


# --- Cameras -----------------------------------------------------------------------------------

func _cut() -> void:
	for shot in _shots:
		if tick >= shot.from and tick < shot.to:
			_shot = shot
			_camera.global_position = shot.place
			_aim = _subject()
			_frame()
			shot_changed.emit(shot)
			return


func _subject() -> Vector3:
	var at := _horse.get_global_transform_interpolated()
	# A little room in front of the horse, and only part of the jump's height.
	return at.origin * Vector3(1.0, 0.6, 1.0) + Vector3.UP * 1.35 - at.basis.z * 0.7


func _process(delta: float) -> void:
	# An operator follows a touch late.
	_aim = _aim.lerp(_subject(), 1.0 - exp(-9.0 * delta))
	_frame()


func _frame() -> void:
	if _shot == null:
		return
	var away := maxf(_camera.global_position.distance_to(_aim), 1.0)
	_camera.fov = clampf(rad_to_deg(2.0 * atan(_shot.framing * 0.5 / away)), 7.0, 58.0)
	_camera.look_at(_aim)


func _stop() -> void:
	if not _playing:
		return
	_playing = false
	set_physics_process(false)
	set_process(false)
	_run_at(1.0)
	finished.emit()


func _exit_tree() -> void:
	if _playing:
		_run_at(1.0)
