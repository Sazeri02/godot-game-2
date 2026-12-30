class_name RoundState
extends Node
## The judge. Listens to the horse, applies Table A of the FEI Jumping Rules and reports the round.
## Finds the horse, fences and lines by group, so it works in any arena.

signal round_started
signal time_changed(seconds: float)
signal faults_changed(total: int)
signal next_fence_changed(number: int)
## fence, number, quality, error, rail_down, backwards; a refusal has quality "refused" and a reason.
signal jump_result(result: Dictionary)
## A rail has fallen at this fence number, once per fence. It can come before
## jump_result or, when the rail rattles out late, well after it.
signal fence_down(number: int)
signal round_finished(result: Dictionary)
## A refusal knocked the fence down. The clock stands still until rebuilt, then 6 s are added.
signal rebuild_started(fence: Node3D)
signal rebuild_finished(fence: Node3D)

enum Phase { IDLE, WAITING_FOR_START, RUNNING, FINISHED }

const KNOCKDOWN_FAULTS := 4
const REFUSAL_FAULTS := 4
const REFUSALS_ALLOWED := 1
const START_LIMIT := 45.0
const NEXT_FENCE_LIMIT := 45.0
## Added for a fence that was knocked down by a refusal, on top of the stopped clock.
const REBUILD_PENALTY := 6.0
const REBUILD_TIME := 4.0
## A rail that falls this soon after a refusal fell because of it.
const REFUSAL_KNOCK_WINDOW := 3.0
## Crossing the own track after less than this is a wobble or a step back, not a circle.
const SMALLEST_CIRCLE := 8.0
const TRACK_STEP := 0.75
## Used for the time allowed when the arena does not give one: 350 m/min.
const COURSE_SPEED := 5.83
## The line that time is measured on, as in levels/courses/course_data.gd.
const Dubins := preload("res://levels/courses/dubins.gd")
const TRACK_RADIUS := 9.0
const STRAIGHT_BEFORE := 11.0
const STRAIGHT_AFTER := 5.0
## Allowed for in an arena that has no start or finish line.
const NO_LINE_DISTANCE := 12.0

@export var time_allowed := 0.0
@export var course: Array[Node3D] = []

var phase := Phase.IDLE
var time := 0.0
var refusals := 0
var jumping_faults := 0
var next_index := 0
var result := {}
## Riding the shortened course against the clock.
var jump_off := false
## A ride that nobody marks: refusals cost nothing and no clock runs out.
var forgiving := false
## This round tick by tick, for the replay and the next ghost. Complete a moment after the finish.
var recording: RideRecording:
	get:
		return _recorder.recording
## A round to race against, or null. Its horse appears when the clock starts.
var ghost: RideRecording

var _horse: HorseController
var _start_wait := 0.0
var _since_fence := 0.0
var _records: Dictionary = {}  # fence node -> {fence, quality, rail_down, refusals}
var _knocked: Dictionary = {}
var _shown_time := -1.0
var _shown_faults := -1
var _run_out_armed := false
var _recorder := RideRecorder.new()
var _ghost_horse: RideGhost
var _track := PackedVector2Array()  # where the horse has been since the last fence
var _presenting_again := false  # after a refusal the horse may circle back to the fence
var _refused_fence: Node3D
var _since_refusal := INF
var _flew_over_finish := false
var _rebuilding: Node3D
var _rebuild_left := 0.0


func _ready() -> void:
	add_to_group(&"round_state")
	add_child(_recorder)
	_connect_world.call_deferred()


func _connect_world() -> void:
	_horse = get_tree().get_first_node_in_group(&"player_horse") as HorseController
	if _horse == null:
		push_warning("RoundState found no horse in group player_horse")
		return
	_horse.jump_finished.connect(_on_jump_finished)
	_horse.refused.connect(_on_refused)
	_horse.rider_fell.connect(_on_rider_fell)
	if phase != Phase.IDLE:
		_recorder.start(_horse)  # The bell may ring before the horse is found.
		_point_out_next()
		_send_off()
	for line in get_tree().get_nodes_in_group(&"start_line"):
		(line as Area3D).body_entered.connect(_on_start_line)
	for line in get_tree().get_nodes_in_group(&"finish_line"):
		(line as Area3D).body_entered.connect(_on_finish_line)
	for fence in get_tree().get_nodes_in_group(&"jump_fences"):
		if fence.has_signal(&"fence_knocked"):
			fence.connect(&"fence_knocked", _on_fence_knocked.bind(fence))


## Rings the bell. The horse has 45 seconds to cross the start before the clock starts anyway.
func start_course(fences: Array[Node3D] = []) -> void:
	jump_off = false
	_start(fences)


## The clear riders come back over fewer fences, against the clock. Everything is rebuilt first.
func start_jump_off(fences: Array[Node3D], seconds_allowed := 0.0) -> void:
	_rebuild_course()
	jump_off = true
	course = fences
	time_allowed = seconds_allowed if seconds_allowed > 0.0 else _estimate_time_allowed()
	_start(fences)


func _start(fences: Array[Node3D]) -> void:
	if not fences.is_empty():
		course = fences
	elif course.is_empty():
		course = _numbered_fences()
	if time_allowed <= 0.0:
		time_allowed = _find_time_allowed()
	phase = Phase.WAITING_FOR_START
	time = 0.0
	refusals = 0
	jumping_faults = 0
	next_index = 0
	result = {}
	_start_wait = 0.0
	_since_fence = 0.0
	_records.clear()
	_knocked.clear()
	_shown_time = -1.0
	_shown_faults = -1
	_run_out_armed = false
	_presenting_again = false
	_refused_fence = null
	_since_refusal = INF
	_flew_over_finish = false
	_rebuilding = null
	_track.clear()
	_drop_ghost()
	if _horse != null:
		_recorder.start(_horse)
	_report()
	_point_out_next()
	_send_off()


## On a phone there is no gait control: the bell is the signal to pick up canter.
func _send_off() -> void:
	if _horse != null and TouchAids.in_use:
		_horse.move_off()


## Rebuilds the course, returns the horse to its start and rings the bell again.
func restart() -> void:
	_rebuild_course()
	_start([])


func _rebuild_course() -> void:
	for fence in get_tree().get_nodes_in_group(&"jump_fences"):
		if fence.has_method(&"reset"):
			fence.call(&"reset")
	if _horse != null:
		_horse.respawn()


func next_fence() -> Node3D:
	return course[next_index] if next_index < course.size() else null


## 0 once every fence is jumped and only the finish is left.
func next_number() -> int:
	var fence := next_fence()
	return 0 if fence == null else int(fence.get(&"number"))


## The one that comes after the next fence, or null.
func after_next() -> Node3D:
	return course[next_index + 1] if next_index + 1 < course.size() else null


func _point_out_next() -> void:
	if _horse != null:
		_horse.eyes_on = next_fence()
		if _horse.eyes_on == null:
			_horse.eyes_on = get_tree().get_first_node_in_group(&"finish_line") as Node3D
	next_fence_changed.emit(next_number())


func time_faults() -> int:
	return maxi(ceili(time - time_allowed - 0.0001), 0) if time_allowed > 0.0 else 0


func total_faults() -> int:
	return 0 if forgiving else jumping_faults + time_faults()


func _physics_process(delta: float) -> void:
	if phase == Phase.WAITING_FOR_START:
		_start_wait += delta
		if _start_wait >= START_LIMIT:
			_begin()
	elif phase == Phase.RUNNING:
		_since_refusal += delta
		if _rebuilding != null:
			_wait_for_rebuild(delta)
			return
		time += delta
		_since_fence += delta
		_watch_for_run_out()
		if phase == Phase.RUNNING:
			if not forgiving:
				_watch_for_circle()
		if phase != Phase.RUNNING:
			return
		if forgiving:
			_report()
		elif time_allowed > 0.0 and time > time_allowed * 2.0:
			_finish("time_limit")
		elif _since_fence > NEXT_FENCE_LIMIT:
			_finish("time_limit")
		else:
			_report()


func _begin() -> void:
	phase = Phase.RUNNING
	time = 0.0
	_since_fence = 0.0
	_track.clear()
	if recording != null:
		recording.clock_from = recording.ticks()
	if ghost != null:
		_ghost_horse = RideGhost.new()
		_ghost_horse.recording = ghost
		_ghost_horse.rider = _horse
		add_child(_ghost_horse)
	round_started.emit()


func _drop_ghost() -> void:
	if is_instance_valid(_ghost_horse):
		_ghost_horse.queue_free()
	_ghost_horse = null


func _on_start_line(body: Node3D) -> void:
	if body == _horse and phase == Phase.WAITING_FOR_START:
		_begin()


func _on_finish_line(body: Node3D) -> void:
	if body != _horse or phase != Phase.RUNNING:
		return
	if next_fence() == null:
		_finish("")
	elif next_index == course.size() - 1 and _horse.state == HorseController.State.JUMPING:
		_flew_over_finish = true  # Still in the air over the last. It counts when she is down.


func _on_jump_finished(jump: Dictionary) -> void:
	var fence: Node3D = jump["fence"]
	if phase == Phase.WAITING_FOR_START and fence == next_fence():
		_begin()  # An arena without a start line starts at the first fence.
	if phase != Phase.RUNNING or int(jump["number"]) == 0:
		jump_result.emit(jump)
		return
	if fence != next_fence() or jump["backwards"]:
		jump_result.emit(jump)
		_finish("wrong_course")
		return
	var record := _record(fence)
	record["quality"] = jump["quality"]
	record["why"] = jump.get("why", &"")
	if jump["rail_down"]:
		_count_knockdown(fence)
	_since_fence = 0.0
	_run_out_armed = false
	_presenting_again = false
	_track.clear()
	next_index += 1
	jump_result.emit(jump)
	_report()
	_point_out_next()
	if next_fence() == null and (_flew_over_finish or get_tree().get_first_node_in_group(&"finish_line") == null):
		_finish("")


## A rail that rolls out of its cups after the horse has landed still counts, once per fence.
func _on_fence_knocked(_number: int, fence: Node3D) -> void:
	if phase == Phase.RUNNING and course.find(fence) in range(0, next_index):
		_count_knockdown(fence)
		_report()
	elif phase == Phase.RUNNING and fence == _refused_fence and _since_refusal < REFUSAL_KNOCK_WINDOW:
		_rebuilding = fence
		_rebuild_left = REBUILD_TIME
		rebuild_started.emit(fence)


func _wait_for_rebuild(delta: float) -> void:
	_rebuild_left -= delta
	if _rebuild_left > 0.0:
		return
	var fence := _rebuilding
	_rebuilding = null
	if fence.has_method(&"reset"):
		fence.call(&"reset")
	time += REBUILD_PENALTY
	rebuild_finished.emit(fence)
	_report()


func _count_knockdown(fence: Node3D) -> void:
	if _knocked.has(fence):
		return
	_knocked[fence] = true
	_record(fence)["rail_down"] = true
	if _horse != null and _horse.has_method(&"why_it_fell"):
		_record(fence)["why"] = _horse.call(&"why_it_fell", fence)
	jumping_faults += KNOCKDOWN_FAULTS
	fence_down.emit(_record(fence)["fence"])


func _on_refused(fence: Node3D, reason: StringName) -> void:
	if phase == Phase.RUNNING and fence == next_fence():
		_count_refusal(fence, reason)


## A rider who parts company with the horse is out, wherever it happens.
func _on_rider_fell(_how: StringName) -> void:
	if not forgiving and (phase == Phase.RUNNING or phase == Phase.WAITING_FOR_START):
		_finish("fall")


## Any disobedience. fence is the one still to be jumped, or null on the way to the finish.
func _count_refusal(fence: Node3D, reason: StringName) -> void:
	refusals += 1
	_run_out_armed = false
	_presenting_again = true
	_refused_fence = fence
	_since_refusal = 0.0
	var number := 0
	if fence != null:
		number = int(fence.get(&"number"))
		_record(fence)["refusals"] += 1
	if fence != null and fence.has_method(&"notify_refused"):
		fence.call(&"notify_refused")
	jump_result.emit({"fence": fence, "number": number, "quality": &"refused",
			"reason": reason, "rail_down": false})
	if not forgiving:
		if refusals > REFUSALS_ALLOWED:
			_finish("refusals")
			return
		jumping_faults += REFUSAL_FAULTS
	# A refusal inside a combination means jumping every part of it again.
	while fence != null and next_index > 0 and course[next_index - 1].get(&"number") == fence.get(&"number"):
		next_index -= 1
	_report()
	_point_out_next()


## A run-out: presented at the fence, then past it outside the wings.
func _watch_for_run_out() -> void:
	var fence := next_fence()
	if fence == null or _horse == null or _horse.state != HorseController.State.RIDING:
		return
	var local := fence.global_transform.affine_inverse() * _horse.global_position
	if _run_out_armed and local.z < 0.0:
		_run_out_armed = false
		if absf(local.x) < 8.0:
			_count_refusal(fence, &"run_out")
		return
	var seen := _horse.approach
	if seen != null and seen.fence.node == fence and not seen.backwards \
			and seen.distance < 9.0 and seen.cos_angle > 0.8:
		_run_out_armed = true
	elif local.z > 12.0 or _horse.forward().dot(-fence.global_basis.z) < 0.0:
		_run_out_armed = false  # Turned away in good time: a circle, not a run-out.


## Crossing the own track between two fences is a disobedience, unless it is to try a fence again.
func _watch_for_circle() -> void:
	if _horse == null or _presenting_again or _horse.state != HorseController.State.RIDING:
		return
	var here := Vector2(_horse.global_position.x, _horse.global_position.z)
	if _track.is_empty():
		_track.append(here)
		return
	var last := _track[-1]
	if last.distance_to(here) < TRACK_STEP:
		return
	var ridden := 0.0
	for i in range(_track.size() - 1, 0, -1):
		ridden += _track[i].distance_to(_track[i - 1])
		if ridden > SMALLEST_CIRCLE \
				and Geometry2D.segment_intersects_segment(last, here, _track[i], _track[i - 1]) != null:
			_track.clear()
			_count_refusal(next_fence(), &"circle")
			return
	_track.append(here)


func _finish(reason: String) -> void:
	phase = Phase.FINISHED
	var eliminated := reason != ""
	_report()
	var fences: Array[Dictionary] = []
	for fence in course:
		fences.append(_record(fence))
	result = {
		"time": time, "time_allowed": time_allowed,
		"faults": total_faults(), "jumping_faults": jumping_faults, "time_faults": time_faults(),
		"eliminated": eliminated, "reason": reason,
		"clear": not eliminated and total_faults() == 0, "fences": fences,
		"jump_off": jump_off,
	}
	_recorder.finish(result)
	if Bond.current != null:
		Bond.current.finished(result.clear, not eliminated)
	round_finished.emit(result)


## Why the rail at this number came down, as in HorseController, or nothing.
func why_down(number: int) -> StringName:
	for record: Dictionary in _records.values():
		if record["fence"] == number and record["rail_down"]:
			return record["why"]
	return &""


func _record(fence: Node3D) -> Dictionary:
	if not _records.has(fence):
		_records[fence] = {"fence": int(fence.get(&"number")), "element": _element(fence),
				"quality": &"", "why": &"", "rail_down": false, "refusals": 0}
	return _records[fence]


func _report() -> void:
	var tenths := snappedf(time, 0.01)
	if tenths != _shown_time:
		_shown_time = tenths
		time_changed.emit(time)
	var faults := total_faults()
	if faults != _shown_faults:
		_shown_faults = faults
		faults_changed.emit(faults)


func _numbered_fences() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for fence in get_tree().get_nodes_in_group(&"jump_fences"):
		if fence is Node3D and int(fence.get(&"number")) > 0:
			out.append(fence)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		if a.get(&"number") != b.get(&"number"):
			return a.get(&"number") < b.get(&"number")
		return _element(a) < _element(b))
	return out


func _element(fence: Node3D) -> String:
	var value: Variant = fence.get(&"element")
	return "" if value == null else str(value)


func _find_time_allowed() -> float:
	var node: Node = self
	while node != null:
		var given: Variant = node.get(&"time_allowed_s")
		if given != null and float(given) > 0.0:
			return float(given)
		node = node.get_parent()
	for arena in get_tree().get_nodes_in_group(&"arena"):
		var given: Variant = arena.get(&"time_allowed_s")
		if given != null and float(given) > 0.0:
			return float(given)
	return _estimate_time_allowed()


## Measures the line a tidy rider takes from the start, over the fences in `course`, to the finish.
func _estimate_time_allowed() -> float:
	var stops: Array[Node3D] = course.duplicate()
	var start := get_tree().get_first_node_in_group(&"start_line") as Node3D
	var finish := get_tree().get_first_node_in_group(&"finish_line") as Node3D
	var length := 0.0
	if start != null:
		stops.push_front(start)
	else:
		length += NO_LINE_DISTANCE
	if finish != null:
		stops.append(finish)
	else:
		length += NO_LINE_DISTANCE
	for i in range(1, stops.size()):
		length += _ridden_distance(stops[i - 1], stops[i])
	return ceilf(length / COURSE_SPEED)


## Straight away from one stop, a turn a horse can canter, and straight into the next.
func _ridden_distance(from: Node3D, to: Node3D) -> float:
	var direct := from.global_position.distance_to(to.global_position)
	var ahead := -from.global_basis.z
	var into := -to.global_basis.z
	if ahead.dot(into) > 0.999 and into.cross(to.global_position - from.global_position).length() < 0.2:
		return direct  # Fences in a line.
	var spread: Variant = from.get(&"spread_m")
	var away := minf(STRAIGHT_AFTER + (0.0 if spread == null else float(spread)), direct * 0.5)
	var before := minf(STRAIGHT_BEFORE, direct * 0.5)
	var turn := Dubins.path(from.global_position + ahead * away, from.global_rotation_degrees.y,
			to.global_position - into * before, to.global_rotation_degrees.y, TRACK_RADIUS)
	var length := away + before
	for i in range(1, turn.size()):
		length += turn[i].distance_to(turn[i - 1])
	return length
