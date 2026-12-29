extends SceneTree
## Rides the real horse over real fences without a screen.
## godot --headless --path . --script gameplay/tests/run_tests.gd [-- --report]

const HorseScene := preload("res://gameplay/horse/horse.tscn")
const RoundScene := preload("res://gameplay/scoring/round_state.tscn")
const TestFence := preload("res://gameplay/tests/test_fence.gd")
const FAST := 24

var _failed := 0
var _world: Node3D
var _horse: HorseController
var _jumps: Array[Dictionary] = []
var _refusals: Array[StringName] = []
var _told_to_jump := false  # the chalk went white during the last _ride_at_it


func _initialize() -> void:
	# Same 1/60 s step, run as fast as the machine allows.
	_run_at(FAST)
	_run.call_deferred()


func _run_at(times: int) -> void:
	Engine.physics_ticks_per_second = 60 * times
	Engine.time_scale = times
	Engine.max_physics_steps_per_frame = 4 * times


func _run() -> void:
	_test_solver()
	await _test_gaits()
	await _test_thumbs()
	await _test_clear_jump()
	await _test_hopeless_takeoff()
	await _test_late_aid()
	await _test_refusals()
	await _test_round()
	await _test_run_out()
	await _test_circle()
	await _test_rebuild()
	await _test_jump_off()
	await _test_time_allowed()
	await _test_horses()
	await _test_recording()
	await _test_body()
	await _test_gallop()
	await _test_bond()
	await _test_first_meeting()
	await _test_hand()
	await _test_against_the_clock()
	await _test_a_body_to_ride()
	await _test_strange_horses()
	await _test_follows_the_rail()
	await _test_full_course()
	await _test_from_the_menu()
	if "--report" in OS.get_cmdline_user_args():
		await _report()
	print("gameplay tests: %s" % ("all passed" if _failed == 0 else "%d failed" % _failed))
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


# --- The maths ---------------------------------------------------------------------------------

func _test_solver() -> void:
	var t := HorseTuning.new()
	for f: Vector2 in [Vector2(1.35, 0), Vector2(1.55, 0), Vector2(1.4, 1.4), Vector2(1.5, 1.5)]:
		var ideal := JumpSolver.ideal(t, f.x, f.y, 6.25)
		var window := _clean_window(t, f, 6.25, 1.0)
		_check(_clearance(t, 0.0, f, 6.25, 1.0) > 0.05, "ideal takeoff clears %.2f / %.2f" % [f.x, f.y])
		_check(window.x < -0.3 and window.y > 0.3 and window.y - window.x < 1.9,
				"clean window for %.2f / %.2f is %.2f to %.2f m, takeoff %.2f m out" % [f.x, f.y, window.x, window.y, ideal.distance])
	_check(_clean_window(t, Vector2(1.55, 0), 6.25, 0.4).y < _clean_window(t, Vector2(1.55, 0), 6.25, 1.0).y,
			"an unbalanced horse has less room for error")


## Lowest gap between a hoof and the rails for a takeoff `error` metres from ideal.
func _clearance(t: HorseTuning, error: float, fence: Vector2, speed: float, balance: float) -> float:
	var d := JumpSolver.ideal(t, fence.x, fence.y, speed).distance + error
	var plan := JumpSolver.plan(t, d, fence.x, fence.y, speed, balance)
	var lowest := INF
	for at: float in [d - t.hoof_reach, d + fence.y + t.hoof_reach]:
		var s := maxf(at, 0.0) / plan.ground_speed
		lowest = minf(lowest, plan.takeoff_speed * s - 0.5 * t.gravity * s * s + t.tuck_height - fence.x)
	return lowest


func _clean_window(t: HorseTuning, fence: Vector2, speed: float, balance: float) -> Vector2:
	var out := Vector2.ZERO
	while out.x > -2.0 and _clearance(t, out.x - 0.02, fence, speed, balance) >= t.knock_clearance:
		out.x -= 0.02
	while out.y < 2.0 and _clearance(t, out.y + 0.02, fence, speed, balance) >= t.knock_clearance:
		out.y += 0.02
	return out


# --- Riding ------------------------------------------------------------------------------------

func _test_gaits() -> void:
	await _new_world([])
	var gaits: Array[HorsePose.Gait] = []
	var falls := [0]
	_horse.gait_changed.connect(func(g: HorsePose.Gait) -> void: gaits.append(g))
	await _ride_for(8.0, 0.0, 1.0)
	_check(gaits == [HorsePose.Gait.WALK, HorsePose.Gait.TROT, HorsePose.Gait.CANTER,
			HorsePose.Gait.GALLOP], "holding leg goes walk, trot, canter, gallop")
	await _ride_for(3.0, 0.0, 0.0)
	_check(absf(_horse.speed - 6.25) < 0.1, "letting go settles at the working canter (%.2f)" % _horse.speed)
	_horse.footfall.connect(func(_l: StringName, _s: float) -> void: falls[0] += 1)
	await _ride_for(4.0, 0.0, 0.0)
	_check(absi(falls[0] - roundi(4.0 * 4 * 6.25 / 3.6)) <= 4, "four hoofbeats a stride (%d in 4 s)" % falls[0])
	var from := _horse.global_position
	var turned := 0.0
	var time := 0.0
	var widest := 0.0
	var last := _horse.rotation.y
	await _ride_for(1.0, 1.0, 0.0)
	from = _horse.global_position
	last = _horse.rotation.y
	while turned < TAU and time < 20.0:
		_horse.ride(1.0, 0.0)
		await physics_frame
		time += 1.0 / 60.0
		turned += absf(wrapf(_horse.rotation.y - last, -PI, PI))
		last = _horse.rotation.y
		widest = maxf(widest, from.distance_to(_horse.global_position))
	_check(widest > 10.0 and widest < 15.0, "tightest canter circle is %.1f m across" % widest)
	_check(_horse.balance < 0.75, "a tight circle costs balance (%.2f)" % _horse.balance)
	await _ride_for(6.0, 0.0, -1.0)
	_check(_horse.pose.gait <= HorsePose.Gait.WALK, "holding rein comes back down the gaits")


## Two thumbs on glass, through the same events a phone sends.
func _test_thumbs() -> void:
	await _new_world([_fence(1, Vector3(0, 0, -70), 1.3)])
	_horse._external_aids = false
	_run_at(4)
	# Touches arrive once a frame. A slow machine must ride slower here, not skip ahead of the thumb.
	Engine.max_physics_steps_per_frame = 4
	root.size = Vector2i(844, 390)  # An iPhone held sideways, in points.
	await process_frame
	var pads := _horse.get_node(^"TouchAids") as TouchAids
	var size := root.get_visible_rect().size
	var strip := pads._strip_centre()
	var left := Vector2(size.x * 0.15, size.y * 0.7)
	await _drag(1, strip, strip + Vector2(0, -400))
	for i in 60 * 4:
		await physics_frame
	_check(_horse.pose.gait == HorsePose.Gait.GALLOP and _horse.speed > 9.0,
			"strip up moves off and opens up between fences (%.1f m/s)" % _horse.speed)
	await _drag(1, strip, strip + Vector2(0, 900))
	for i in 60 * 3:
		await physics_frame
	_check(_horse.pose.gait == HorsePose.Gait.CANTER and _horse.speed < 5.0,
			"strip down shortens without breaking canter (%.1f m/s)" % _horse.speed)
	var straight := _horse.rotation.y
	_thumb(0, left, true)
	_slide(0, left, left + Vector2(-400, 0))
	await process_frame
	for i in 30:
		await physics_frame
	var turned := _horse.rotation.y - straight
	_thumb(0, left + Vector2(-400, 0), false)
	await process_frame
	for i in 30:
		await physics_frame
	var settled := _horse.rotation.y
	for i in 30:
		await physics_frame
	_check(turned > 0.2, "left thumb left turns left (%.0f degrees)" % rad_to_deg(turned))
	_check(absf(_horse.rotation.y - settled) < 0.02, "and lifting it rides straight on")
	_horse.global_position = Vector3(0, 0, -45)
	_horse.rotation.y = 0.0
	var pressed := false
	for i in 60 * 6:
		var offs := _horse.coming_push_offs()
		# Where the strides fall depends on the ride so far, so press for whichever comes closest.
		if not pressed and not offs.is_empty() and offs[0] < 2.0 \
				and (offs.size() == 1 or absf(offs[0]) <= absf(offs[1])):
			pressed = true
			_thumb(1, pads._jump_centre(), true)
			for frame in 3:
				await process_frame
			_thumb(1, pads._jump_centre(), false)
		await physics_frame
	_check(_jumps.size() == 1 and _jumps[0].asked, "the Jump button jumps")
	_check(is_zero_approx(pads.stride), "and the strip goes back to working after the landing")
	TouchAids.in_use = false
	_run_at(FAST)


func _drag(finger: int, from: Vector2, to: Vector2) -> void:
	_thumb(finger, from, true)
	_slide(finger, from, to)
	_thumb(finger, to, false)
	await process_frame


func _thumb(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)


func _slide(finger: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = root.get_final_transform() * to
	event.relative = root.get_final_transform().basis_xform(to - from)
	Input.parse_input_event(event)


func _test_clear_jump() -> void:
	await _new_world([_fence(1, Vector3(0, 0, -60), 1.4)])
	await _approach(true)
	_check(_jumps.size() == 1 and not _jumps[0]["rail_down"], "a well ridden 1.40 m vertical is clear %s" % [_brief()])
	await _new_world([_fence(1, Vector3(0, 0, -60), 1.5, 1.5)])
	await _approach(true)
	_check(_jumps.size() == 1 and not _jumps[0]["rail_down"], "a well ridden 1.50 m oxer is clear %s" % [_brief()])


func _test_hopeless_takeoff() -> void:
	var fence := _fence(1, Vector3(0, 0, -20), 1.5)
	await _new_world([fence])
	_canter()
	# Stand the horse right in front of the fence at canter: only a short, deep takeoff is left.
	_horse.global_position.z = -17.0
	_horse.pose.phase = HorseController.TAKEOFF_PHASE + 0.04
	await _ride_for(3.0, 0.0, 0.0)
	_check(_jumps.size() == 1 and _jumps[0]["quality"] == &"deep" and _jumps[0]["rail_down"],
			"getting too deep takes the rail down %s" % [_brief()])
	var fallen := 0
	for pole in fence.get_children():
		if pole is RigidBody3D and not pole.freeze and pole.position.y < 1.0:
			fallen += 1
	_check(fallen > 0, "the rail really falls")


func _test_late_aid() -> void:
	var pushes: Array[float] = []
	for late: float in [-1.0, 0.1, 0.3]:  # Never, a blink late, far too late.
		await _new_world([_fence(1, Vector3(0, 0, -30), 1.4)])
		_canter()
		while _horse.state == HorseController.State.RIDING:
			_horse.ride(0.0, 0.0)
			await physics_frame
		await _ride_for(maxf(late, 0.1) - 0.05, 0.0, 0.0)
		_horse.ride(0.0, 0.0, late > 0.0)
		pushes.append(_horse._plan.takeoff_speed)
	_check(pushes[1] > pushes[0] + 0.05 and is_equal_approx(pushes[2], pushes[0]),
			"a jump aid a blink late still helps %s" % [pushes])


func _test_refusals() -> void:
	await _new_world([_fence(1, Vector3(0, 0, -30), 1.4)])
	_horse.speed = 3.7
	_horse.asked_gait = HorsePose.Gait.TROT
	await _ride_for(12.0, 0.0, 0.0)
	_check(_refusals == [&"pace"], "will not trot a big fence %s" % [_refusals])
	_check(_horse.global_position.z > -30.0, "and stops in front of it")
	await _ride_for(3.0, 0.0, 1.0)
	_check(_refusals.size() == 1 and _horse.speed < 0.1, "pushing on from there is still the same stop")
	await _ride_for(5.0, 1.0, 1.0)
	_check(_refusals.size() == 1 and _horse.speed > 2.0, "and it can turn away for another try (%.1f m/s)" % _horse.speed)
	await _new_world([_fence(1, Vector3(0, 0, -20), 1.4)])
	_canter()
	_horse.global_position = Vector3(-15.0, 0, -5.0)
	_horse.rotation.y = -PI / 4.0
	await _ride_for(5.0, 0.0, 0.0)
	_check(_refusals == [&"angle"], "refuses a 45 degree line %s" % [_refusals])


# --- Judging -----------------------------------------------------------------------------------

func _test_round() -> void:
	var a := _fence(1, Vector3(0, 0, -50), 1.3)
	var b := _fence(2, Vector3(0, 0, -90), 1.3)
	await _new_world([a, b])
	var judge := RoundScene.instantiate() as RoundState
	judge.time_allowed = 10.0
	_world.add_child(judge)
	await physics_frame
	var done: Array[Dictionary] = []
	judge.round_finished.connect(func(r: Dictionary) -> void: done.append(r))
	judge.start_course()
	_check(judge.next_number() == 1, "fence 1 comes first")
	await _approach(true)
	_check(judge.next_number() == 2, "then fence 2")
	judge.time = 12.3
	await _approach(true, 2)
	_check(done.size() == 1 and done[0]["time_faults"] >= 3 and done[0]["jumping_faults"] == 0,
			"one fault for every second started over the time %s" % [done])
	await _new_world([_fence(1, Vector3(0, 0, -90), 1.3), _fence(2, Vector3(0, 0, -50), 1.3)])
	judge = RoundScene.instantiate()
	_world.add_child(judge)
	await physics_frame
	done.clear()
	judge.round_finished.connect(func(r: Dictionary) -> void: done.append(r))
	judge.start_course()
	judge._begin()
	await _approach(true)
	_check(done.size() == 1 and done[0]["reason"] == "wrong_course", "jumping fence 2 first eliminates")


func _test_run_out() -> void:
	await _new_world([_fence(1, Vector3(0, 0, -40), 1.3)])
	var judge := RoundScene.instantiate() as RoundState
	_world.add_child(judge)
	await physics_frame
	judge.start_course()
	judge._begin()
	_canter()
	_horse.global_position.z = -28.0
	await _ride_for(0.6, 0.0, 0.0)
	await _ride_for(1.1, 1.0, 0.0)
	await _ride_for(1.2, 0.0, 0.0)
	_check(judge.refusals == 1 and judge.jumping_faults == 4, "ducking out at the last moment is a refusal (%d)" % judge.refusals)


func _judged(fences: Array) -> RoundState:
	await _new_world(fences)
	var judge := RoundScene.instantiate() as RoundState
	_world.add_child(judge)
	await physics_frame
	judge.start_course()
	judge._begin()
	return judge


func _test_circle() -> void:
	var fence := _fence(1, Vector3(0, 0, -200), 1.3)
	var judge := await _judged([fence])
	_canter()
	await _ride_for(1.5, 0.0, 0.0)
	await _ride_for(8.0, 1.0, 0.0)
	_check(judge.refusals == 1 and judge.jumping_faults == 4,
			"a circle between fences is one disobedience (%d)" % judge.refusals)
	judge = await _judged([_fence(1, Vector3(0, 0, -200), 1.3)])
	_canter()
	await _ride_for(1.5, 0.0, 0.0)
	await _ride_for(1.6, 1.0, 0.0)
	await _ride_for(1.6, -1.0, 0.0)
	await _ride_for(3.0, 0.0, 0.0)
	_check(judge.refusals == 0, "a serpentine is not a circle")


func _test_rebuild() -> void:
	var fence := _fence(1, Vector3(0, 0, -40), 1.4)
	var judge := await _judged([fence])
	_canter()
	_horse.global_position.z = -30.0
	await _ride_for(0.2, 0.0, 0.0)
	for i in 120:
		_horse.balance = 0.1
		await physics_frame
		if not _refusals.is_empty():
			break
	await _ride_for(0.9, 0.0, 0.0)
	var down := fence.find_children("*", "RigidBody3D", true, false).filter(
			func(p: RigidBody3D) -> bool: return not p.freeze)
	_check(_refusals == [&"balance"] and down.size() == 1, "an unsettled horse slides into the fence (%s)" % [_refusals])
	fence.fence_knocked.emit(1)
	var stopped_at := judge.time
	await _ride_for(3.0, 0.0, 0.0)
	_check(is_equal_approx(judge.time, stopped_at) and judge.jumping_faults == 4,
			"the clock stands still while the fence is rebuilt")
	await _ride_for(1.5, 0.0, 0.0)
	_check(judge.time > stopped_at + 6.0 and judge.time < stopped_at + 7.5,
			"then six seconds are added (%.1f)" % (judge.time - stopped_at))


func _test_jump_off() -> void:
	var a := _fence(1, Vector3(0, 0, -40), 1.3)
	var b := _fence(2, Vector3(0, 0, -90), 1.3)
	var judge := await _judged([a, b])
	var done: Array[Dictionary] = []
	judge.round_finished.connect(func(r: Dictionary) -> void: done.append(r))
	var short: Array[Node3D] = [b]
	judge.start_jump_off(short, 30.0)
	_horse.global_position.z = -45.0
	await _approach(true)
	_check(done.size() == 1 and done[0]["jump_off"] and done[0]["time_allowed"] == 30.0
			and done[0]["fences"].size() == 1, "a jump-off runs over the fences that are left")


## Without a time from the level, the judge measures the same line the course builder does.
func _test_time_allowed() -> void:
	const CAREER := "res://levels/courses/career.json"
	if not FileAccess.file_exists(CAREER):
		return
	var worst := 0.0
	var where := ""
	for data: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(CAREER)):
		for dropped: Array in [[], [3, 6]]:
			var course := CourseData.from_dict(data)
			course.fences = course.fences.filter(func(f: Dictionary) -> bool: return f.number not in dropped)
			var fences: Array[Node3D] = []
			for f: Dictionary in course.fences:
				var fence := _fence(f.number, f.position, f.height, f.spread)
				fence.rotation_degrees.y = f.heading
				fences.append(fence)
			var lines: Array[Node3D] = []
			for mark: Array in [[course.start, &"start_line"], [course.finish, &"finish_line"]]:
				var line := Area3D.new()
				line.position = mark[0].position
				line.rotation_degrees.y = mark[0].heading
				line.add_to_group(mark[1])
				lines.append(line)
			await _new_world(fences + lines)
			var judge := RoundScene.instantiate() as RoundState
			_world.add_child(judge)
			judge.start_jump_off(fences)
			var off := absf(judge.time_allowed - course.time_allowed_s())
			if off >= worst:
				worst = off
				where = "%s without %s: %d s, course says %d" % [course.id, dropped, judge.time_allowed, course.time_allowed_s()]
	_check(worst <= 1.0, "time allowed follows the ridden line (worst %s)" % where)


## Each horse has to feel different and still get round everything.
func _test_horses() -> void:
	var base := HorseTuning.new()
	for id: StringName in HorseRoster.IDS:
		var t := HorseRoster.tuning(id, base)
		_check(HorseRoster.ABOUT.has(id) and (id == HorseRoster.JUNIPER) == (t == base), "%s has its own numbers" % id)
		HorseRoster.chosen = id
		for f: Vector2 in [Vector2(1.0, 0), Vector2(1.6, 0), Vector2(1.6, 1.6)]:
			await _new_world([_fence(1, Vector3(0, 0, -50), f.x, f.y)])
			await _approach(true)
			_check(_jumps.size() == 1 and not _jumps[0]["rail_down"], "%s clears %.2f / %.2f %s" % [id, f.x, f.y, _brief()])
	HorseRoster.chosen = HorseRoster.JUNIPER


func _test_recording() -> void:
	var fence := _fence(1, Vector3(0, 0, -50), 1.5)
	var judge := await _judged([fence])
	_canter()
	# Rides at it without a plan until a rail is sure to fall.
	for i in 60 * 12:
		_horse.ride(0.0, 0.0, false)
		if _horse.approach != null and _horse.distance_to_takeoff < 1.0:
			_horse.balance = 0.55
			_horse.tuning.scope_reserve = -0.2
		await physics_frame
		if judge.phase == RoundState.Phase.FINISHED:
			break
	_horse.tuning.scope_reserve = HorseTuning.new().scope_reserve
	while judge._recorder.is_physics_processing():
		await physics_frame
	var ride := judge.recording
	var rails := fence.find_children("*", "RigidBody3D", true, false)
	var lying: Array = rails.map(func(r: Node3D) -> Vector3: return r.global_position)
	_check(judge.jumping_faults == 4 and ride.rails.size() > 0 and ride.jumps_over() == 1,
			"a knocked rail is in the recording")
	var end := ride.position(ride.ticks() - 1)

	var replay := RoundReplay.new()
	_world.add_child(replay)
	var over: Array[bool] = []
	replay.finished.connect(func() -> void: over.append(true))
	replay.play(judge)
	for i in 60 * 20:
		await physics_frame
		if not over.is_empty():
			break
	var moved := 0.0
	for i in rails.size():
		moved = maxf(moved, lying[i].distance_to(rails[i].global_position))
	_check(over.size() == 1 and _horse.global_position.distance_to(end) < 0.2, "the replay rides the round again")
	_check(moved < 0.15, "and the rail ends where it fell (%.2f m off)" % moved)
	_check(Engine.time_scale == FAST and Engine.physics_ticks_per_second == 60 * FAST, "and time runs normally afterwards")

	const PATH := "user://test_ghost.ride"
	var saved := ride.save(PATH) == OK
	var loaded := RideRecording.load_from(PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	_check(saved and loaded != null and loaded.frames == ride.frames and loaded.clock_from == ride.clock_from,
			"a ghost survives saving")
	judge = await _judged([_fence(1, Vector3(0, 0, -50), 1.5)])
	judge.ghost = loaded
	judge.start_course()
	judge._begin()
	await _ride_for(2.0, 0.0, 0.0)
	var there: float = judge._ghost_horse.global_position.distance_to(loaded.position(loaded.clock_from + 120))
	_check(there < 0.5, "and rides beside the next round (%.2f m)" % there)
	judge.restart()
	_check(judge._ghost_horse == null, "a new start sends it away")


func _test_gallop() -> void:
	await _new_world([_fence(1, Vector3(0, 0, -110), 1.3)])
	_canter()
	await _ride_for(4.0, 0.0, 1.0)
	_check(_horse.pose.gait == HorsePose.Gait.GALLOP and _horse.speed > 9.3,
			"kept going forward in the open, the canter becomes a gallop (%.1f m/s)" % _horse.speed)
	await _ride_for(0.7, 1.0, 1.0)
	_check(_horse.speed < 8.6, "a tight turn takes the gallop away (%.1f m/s)" % _horse.speed)
	await _new_world([_fence(1, Vector3(0, 0, -70), 1.3)])
	_canter()
	for i in 60 * 15:
		_horse.ride(0.0, 1.0, false)
		await physics_frame
		if _horse.distance_to_takeoff < 6.0:
			break
	_check(_horse.speed < 8.4, "and the horse comes back to a canter for a fence (%.1f m/s)" % _horse.speed)


## A horse with opinions: each promise of docs/partnership.md, ridden.
func _test_bond() -> void:
	Bond.save_path = "user://test_bond.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bond.save_path))
	var sat := await _meet_wall(0.35, 0.0)
	_check(_refusals == [&"doubt"] and sat.trust < 0.35, "a worried horse stops when nobody answers")
	_check(sat.story.size() == 1 and "wall" in sat.story[0].words, "and the round can say why")
	var believed := await _meet_wall(0.85, 0.0)
	_check(_refusals.is_empty() and _jumps.size() == 1, "one that trusts its rider goes on its own courage")
	var led := await _meet_wall(0.35, 1.0)
	_check(_refusals.is_empty() and led.trust > 0.35, "a leg at the first sign takes a worried one over")
	_check(led.known.get("wall", 0.0) > 0.0 or led.known.get(&"wall", 0.0) > 0.0, "and it remembers the wall")
	var again := Bond.ride_with(HorseRoster.BRAMBLE)
	_check(is_equal_approx(again.trust, led.trust) and again.known.size() == 1, "tomorrow too")
	_check(believed.worry(_world.get_child(1)) < sat.worry(_world.get_child(1)), "trust makes the same wall smaller")

	# The same jump, too weak for the fence, for a stranger and for a friend.
	var downs: Array[bool] = []
	for trust: float in [0.1, 0.95]:
		var bond := Bond.ride_with(HorseRoster.BRAMBLE)
		bond.trust = trust
		await _new_world([_fence(1, Vector3(0, 0, -30), 1.35)])
		_horse.tuning.scope_reserve = -0.2
		await _approach(true)
		downs.append(_jumps[0].rail_down)
		if trust > 0.5:
			_check(_jumps[0].saved and bond.trust < trust, "a horse that trusts its rider saves them, at a price")
	_check(downs == [true, false], "where a stranger has the rail down")

	var hot := Bond.ride_with(HorseRoster.BRAMBLE)
	await _new_world([])
	_canter()
	await _ride_for(6.0, 0.0, 1.0)
	var wound := hot.tension
	await _ride_for(0.5, 0.0, 0.0)
	for i in 4:
		await _ride_for(0.3, 0.0, -1.0)
		await _ride_for(1.0, 0.0, 0.0)
	_check(wound > 0.15 and hot.tension < wound - 0.12, "galloping winds it up, short holds let it down (%.2f, %.2f)" % [wound, hot.tension])
	wound = hot.tension
	await _ride_for(3.0, 0.0, -0.6)
	_check(hot.tension > wound + 0.1, "and one long pull is a fight")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bond.save_path))
	Bond.save_path = Bond.SAVE_PATH
	Bond.ride_alone()
	HorseRoster.chosen = HorseRoster.JUNIPER


## The game's opening. Whoever rides, she stops the first time, and nobody is left standing at the wall.
func _test_first_meeting() -> void:
	Bond.save_path = "user://test_bond.cfg"
	var tries := {}
	var lit := 0
	# The hand on the reins for each rider: leg on, nothing at all, and pulling the whole way.
	for pace: float in [1.0, 0.0, -0.6]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Bond.save_path))
		var bond := Bond.meet(HorseRoster.BRAMBLE)
		await _new_world([_wall(-28.0, 1.0, 0.75)])
		var settled: Array[Node3D] = []
		_horse.settled.connect(func(thing: Node3D) -> void: settled.append(thing))
		tries[pace] = 0
		while _jumps.is_empty() and tries[pace] < 5:
			tries[pace] += 1
			_refusals.clear()
			_horse.respawn()
			await _ride_at_it(pace)
			if tries[pace] == 1:
				_check(_refusals == [&"doubt"], "a stranger is stopped by the wall (pace %.1f) %s" % [pace, _refusals])
			_check(not _told_to_jump or _refusals.is_empty(), "the chalk never goes white before a stop")
			if _refusals.is_empty():
				lit += int(_told_to_jump)
				continue
			await _ride_for(1.6, 0.0, 0.0)
			var pats := 0
			while settled.size() < tries[pace] and pats < 12:
				pats += 1
				_horse.ask_to_jump()
				await _ride_for(0.6, 0.0, 0.0)
			_check(settled.size() == tries[pace] and settled[-1] == _world.get_child(1) and pats in [3, 4, 5],
					"a few pats settle her (%d)" % pats)
		_check(not bond.stranger and bond.trust >= Bond.FIRST_TRUST and not _jumps[0].rail_down,
				"then she jumps it (try %d, trust %.2f)" % [tries[pace], bond.trust])
		var tomorrow := Bond.ride_with(HorseRoster.BRAMBLE)
		_check(is_equal_approx(tomorrow.trust, bond.trust) and tomorrow.known.size() == 1, "and remembers it")
	_check(lit > 0, "and does go white when she jumps from a good stride (%d of 3)" % lit)
	_check(tries == {1.0: 2, 0.0: 3, -0.6: 3}, "leg gets her over at the second try, anything at the third %s" % tries)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bond.save_path))
	Bond.meet(HorseRoster.BRAMBLE)
	await _new_world([_wall(-28.0, 1.0, 0.75)])
	var alone := 0
	while _jumps.is_empty() and alone < 8:
		alone += 1
		_refusals.clear()
		_horse.respawn()
		await _ride_at_it(0.0)
		if not _refusals.is_empty():
			await _ride_for(6.0, 0.0, 0.0)
	_check(alone == 4, "a rider who never strokes her gets over at the fourth try (%d)" % alone)

	var old := Bond.ride_with(HorseRoster.BRAMBLE)
	old.trust = 0.9
	old._keep()
	var replayed := Bond.meet(HorseRoster.BRAMBLE)
	replayed._meeting = false
	replayed._keep()
	_check(is_equal_approx(Bond.ride_with(HorseRoster.BRAMBLE).trust, 0.9), "meeting her again costs an old partnership nothing")

	Bond.meet(HorseRoster.BRAMBLE)
	await _new_world([_wall(-28.0, 1.0, 0.75)])
	var judge: RoundState = RoundScene.instantiate()
	judge.forgiving = true
	_world.add_child(judge)
	judge.start_course()
	judge._begin()
	var stops := 0
	for i in 3:
		_refusals.clear()
		_horse.respawn()
		await _ride_at_it(0.0)
		stops += _refusals.size()
		await _ride_for(1.5, 0.0, 0.0)
	_check(stops == 3 and judge.refusals == 3 and judge.phase == RoundState.Phase.RUNNING and judge.total_faults() == 0,
			"a forgiving judge lets her stop as often as she needs")
	_forget_bond()


## A thumb on the horse, and the strip as a leg and a hand.
func _test_hand() -> void:
	Bond.save_path = "user://test_bond.cfg"
	var bond := Bond.meet(HorseRoster.BRAMBLE)
	await _new_world([])
	_horse._external_aids = false
	_run_at(4)
	Engine.max_physics_steps_per_frame = 4
	root.size = Vector2i(844, 390)
	for i in 4:
		await process_frame
	var pads := _horse.get_node(^"TouchAids") as TouchAids
	var neck := pads._neck_on_screen()
	_check(root.get_visible_rect().has_point(neck[0]) and root.get_visible_rect().has_point(neck[1]), "the neck is on the screen")
	_thumb(0, neck[0], true)
	for i in 40:
		_slide(0, neck[i % 2], neck[(i + 1) % 2])
		await process_frame
	_thumb(0, neck[0], false)
	await process_frame
	_check(bond.calm == 1.0 and is_zero_approx(_horse.speed), "rubbing her neck settles her, and she stands")
	var strip := pads._strip_centre()
	await _drag(1, strip, strip + Vector2(0, -400))
	for i in 60 * 3:
		await physics_frame
	_check(_horse.speed > 5.0 and not _horse.can_stroke(), "the strip still sends her off (%.1f m/s)" % _horse.speed)
	await _drag(1, strip, strip + Vector2(0, 30.0 * pads._points()))
	var shortest := 1.0
	for i in 60:
		await physics_frame
		shortest = minf(shortest, _horse.stride_setting)
	_check(shortest < -0.9, "a flick down is a short hold (%.2f)" % shortest)
	_check(_horse.stride_setting > 0.9, "that gives the stride back (%.2f)" % pads.stride)
	await _drag(1, strip, strip + Vector2(0, 900))
	bond.tension = 0.4
	for i in 60 * 3:
		await physics_frame
	_check(bond.tension <= 0.4, "a strip left low is a short stride, not a pull (%.2f)" % bond.tension)
	TouchAids.in_use = false
	_run_at(FAST)
	_forget_bond()


## The same horse ridden hot with the easier riding: speed is kept, sitting up turns tighter and stores power, feet can slide.
func _test_against_the_clock() -> void:
	HorseController.easy = true
	var circles := {}
	for sit: float in [0.0, -1.0]:
		await _new_world([])
		_heat()
		await _ride_for(1.0, 1.0, sit)
		var from := _horse.global_position
		var widest := 0.0
		for i in 420:
			_horse.ride(1.0, sit)
			await physics_frame
			widest = maxf(widest, from.distance_to(_horse.global_position))
		circles[sit] = widest
	_check(circles[-1.0] < 9.0 and circles[-1.0] < circles[0.0] * 0.75, "sitting up turns inside a working canter %s" % circles)
	_check(_horse.power == 1.0, "and stores power")
	await _ride_for(1.0, 0.0, 1.0)
	var sprung := _horse.speed

	await _new_world([])
	_heat()
	await _ride_for(3.0, 0.0, -1.0)
	_horse.power = 0.0
	await _ride_for(1.0, 0.0, 1.0)
	_check(sprung > _horse.speed + 1.0, "stored power springs out of the turn (%.1f, without %.1f)" % [sprung, _horse.speed])
	await _ride_for(4.0, 0.0, 1.0)
	var top := _horse.speed
	await _ride_for(1.5, 0.0, 0.0)
	_check(top > 9.5 and _horse.speed > top - 1.2, "speed is kept when the leg comes off (%.1f, then %.1f)" % [top, _horse.speed])

	var lost := [0]
	_horse.stumbled.connect(func(_s: float) -> void: lost[0] += 1)
	await _ride_for(3.0, 0.0, 1.0)
	var widest_slide := 0.0
	for i in 60:
		_horse.ride(1.0, -1.0)
		await physics_frame
		widest_slide = maxf(widest_slide, absf(_horse.slide))
	_check(widest_slide > 0.15, "a tight turn at full speed slides (%.2f)" % widest_slide)

	# Nobody is left standing: not after a stop, not against the boards, with one thumb on the steering.
	await _new_world([_fence(1, Vector3(0, 0, -12), 1.2)])
	_heat()
	_horse.rotate_y(deg_to_rad(42.0))
	_horse.global_position = Vector3(8.0, 0, -3.0)
	await _ride_for(4.0, 0.0, 0.0)
	_check(_refusals.size() == 1 and _horse.speed == 0.0, "stops at a hopeless angle and stands %s" % [_refusals])
	await _ride_for(3.0, 1.0, 0.0)
	_check(_horse.speed > 4.0, "steering away from the stop is enough to canter on (%.1f)" % _horse.speed)

	await _new_world([])
	var boards := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(200, 3, 1)
	boards.add_child(shape)
	boards.position = Vector3(0, 0, -15)
	_world.add_child(boards)
	_heat()
	_horse.rotate_y(deg_to_rad(20.0))
	await _ride_for(6.0, 0.0, 0.0)
	_check(_horse.speed > 5.0, "turns along the boards and canters on (%.1f)" % _horse.speed)

	var lift := {}
	for power: float in [0.0, 1.0]:
		await _new_world([_fence(1, Vector3(0, 0, -30), 1.2)])
		_heat()
		while _horse.state == HorseController.State.RIDING:
			_horse.power = power
			_horse.ride(0.0, 0.0, _horse.distance_to_takeoff < 1.2)
			await physics_frame
		lift[power] = _horse._plan.apex
	_check(lift[1.0] > lift[0.0] + 0.05, "power taken to the fence is height %s" % lift)

	await _new_world([_fence(1, Vector3(0, 0, -30), 1.2)])
	_heat()
	_horse.respawn()
	_check(_horse.speed > 6.0 and _horse.asked_gait == HorsePose.Gait.CANTER, "a new try starts in canter")
	var view := FenceView.new(get_nodes_in_group(&"jump_fences")[0])
	var fell := [0]
	_horse.rail_knocked.connect(func(_f: Node3D) -> void: fell[0] += 1)
	_horse._teetering = view
	_horse._teeter_hit = {"pole": view._poles[0], "offset": 0.0}
	_horse._teeter_left = _horse.tuning.teeter_time
	await _ride_for(0.3, 0.0, 0.0)
	_check(fell[0] == 0 and view._poles[0].freeze, "a rail rolls in its cups first")
	await _ride_for(0.4, 0.0, 0.0)
	_check(fell[0] == 1 and not view._poles[0].freeze, "and then falls")
	HorseController.easy = false


## The jump-off horse as a body: feet that push, a rider who can only ask.
func _test_a_body_to_ride() -> void:
	await _new_world([], true)
	_check(_horse.body != null, "the jump-off horse has a body")
	await _ride_for(1.0, 0.0, 0.0)
	_check(_horse.pose.gait == HorsePose.Gait.CANTER, "she canters off")
	await _ride_for(11.0, 0.0, 0.0)
	_check(_horse.speed > 6.0 and _horse.speed < 8.0, "and goes on by herself (%.1f m/s)" % _horse.speed)

	# The same number of legs, given as the hind feet leave the ground or as they carry her.
	var push := {}
	for at: float in [0.48, 0.0]:
		await _new_world([], true)
		await _leg_at(at, 5.0)
		push[at] = _horse.body.push
	_check(push[0.48] > push[0.0] + 0.3, "a leg in her rhythm gives a better jump than one out of it %s" % push)
	await _new_world([], true)
	await _ride_for(5.0, 0.0, 1.0)
	_check(_horse.body.push < push[0.48] - 0.3 and _horse.speed > 6.0,
			"a leg that never lets go makes her run flat (%.2f at %.1f m/s)" % [_horse.body.push, _horse.speed])

	await _new_world([], true)
	await _leg_at(0.48, 3.0)
	await _ride_for(0.5, 0.0, -1.0)
	_check(_horse._aids.against < 0.1, "a short hand is only a hand")
	await _ride_for(1.8, 0.0, -1.0)
	_check(_horse._aids.against > 0.6, "one that never gives gets a neck set against it (%.2f)" % _horse._aids.against)

	var across := {}
	for pace: float in [5.0, 8.5]:
		await _new_world([], true)
		await _ride_for(0.5, 0.0, 0.0)
		_horse.body.speed = pace
		var from := _horse.global_position
		var left := -_horse.global_basis.x
		var ahead := -_horse.global_basis.z
		var out := 0.0
		for i in 150:
			_horse.ride(1.0, 0.0)
			await physics_frame
			out = maxf(out, (_horse.global_position - from).dot(ahead))
		across[pace] = out
		if pace == 5.0:
			_check((_horse.global_position - from).dot(left) > 4.0, "she comes round")
	_check(across[8.5] > across[5.0] + 1.5, "pace carries her wide in a turn, in metres %s" % across)

	# The same fence, met eight ways: by a rider who sits her down first and goes with her, and by a passenger.
	var clear := {true: 0, false: 0}
	for ridden: bool in clear:
		for i in 8:
			await _new_world([_fence(1, Vector3(0, 0, -30.0 - i), 1.3)], true)
			var down := [false]
			_horse.rail_knocked.connect(func(_f: Node3D) -> void: down[0] = true)
			for tick in 60 * 12:
				var far: float = _horse.distance_to_takeoff
				var sits := ridden and far < 14.0 and far > 9.0 and _horse.speed > 6.2
				_horse.ride(0.0, -1.0 if sits else 0.0, ridden and far < 1.4)
				await physics_frame
				if not _jumps.is_empty() or not _refusals.is_empty():
					break
			await _ride_for(0.7, 0.0, 0.0)
			clear[ridden] += int(not down[0] and not _jumps.is_empty())
	_check(clear[true] >= 4 and clear[false] <= 6, "a big fence has to be ridden %s of 8" % clear)

	await _test_coming_off()

	HorseController.easy = true
	await _new_world([], true)
	_check(_horse.body == null, "easier riding goes back to the horse that helps")
	HorseController.easy = false


## How a rider parts company with a horse, and gets back on.
func _test_coming_off() -> void:
	var how := []
	var watch := func() -> void: _horse.rider_fell.connect(func(why: StringName) -> void: how.append(why))

	await _new_world([], true)
	watch.call()
	await _ride_for(1.0, 0.0, 0.0)
	_horse._unseat(0.7, &"pecked")
	await _ride_for(1.6, 0.0, 0.0)
	_check(how.is_empty() and _horse.unseated < 0.1, "straight on, a lost seat comes back (%.2f)" % _horse.unseated)
	_horse._unseat(0.7, &"pecked")
	for i in 60 * 3:
		_horse.ride(1.0, 0.0)
		await physics_frame
		if not how.is_empty():
			break
	_check(how == [&"slipped"], "turn hard before it has and the rider is off %s" % [how])
	var place := _horse.rider_place()
	await _ride_for(2.0, 0.0, 0.0)
	_check(_horse.speed > 1.0 and _horse.rider_place().distance_to(_horse.global_position) > 2.0, "she goes on without them")
	_check(_horse.rider_place().y < 0.6 and _horse.rider_place().y > 0.0, "who lies on the ground (%s, from %s)" % [_horse.rider_place(), place])
	await _ride_for(1.4, 0.0, 0.0)
	_check(_horse.state != HorseController.State.FALLEN, "and with nobody judging is soon back on")

	# Through the middle of a fence.
	how.clear()
	await _new_world([_fence(1, Vector3(0, 0, -20), 1.35)], true)
	watch.call()
	var down := [0]
	_horse.rail_knocked.connect(func(_f: Node3D) -> void: down[0] += 1)
	for i in 60 * 6:
		_horse.ride(0.0, 0.0)
		await physics_frame
		if _horse.state == HorseController.State.JUMPING and _horse._deepest == 0.0:
			_horse._vertical = minf(_horse._vertical, 0.8)
		if not how.is_empty():
			break
	_check(how == [&"crashed"] and down[0] > 0, "too low by far takes the fence and the rider %s" % [how])

	# Timber gives nothing away.
	how.clear()
	var solid := SolidFence.new()
	solid.position = Vector3(0, 0, -20)
	await _new_world([solid], true)
	watch.call()
	for i in 60 * 6:
		_horse.ride(0.0, 0.0)
		await physics_frame
		if _horse.state == HorseController.State.JUMPING and _horse._deepest == 0.0:
			_horse._vertical = minf(_horse._vertical, 0.8)
		if not how.is_empty():
			break
	_check(how == [&"crashed"], "and so does a fence that does not give %s" % [how])


## Canters on with a short leg every stride, given when the stride is at this point.
func _leg_at(phase: float, seconds: float) -> void:
	var left := 0
	var was := 0.0
	for i in roundi(seconds * 60.0):
		var now: float = _horse.pose.phase
		if fposmod(now - phase, 1.0) < fposmod(was - phase, 1.0):
			left = 10
		was = now
		_horse.ride(0.0, 1.0 if left > 0 else 0.0)
		left -= 1
		await physics_frame


func _heat() -> void:
	_horse.hot = true
	_horse.speed = _horse.tuning.hot_speed.y
	_horse.asked_gait = HorsePose.Gait.CANTER


func _forget_bond() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bond.save_path))
	Bond.save_path = Bond.SAVE_PATH
	Bond.ride_alone()
	HorseRoster.chosen = HorseRoster.JUNIPER


func _wall(z: float, height: float, spook: float) -> Node3D:
	var wall := _fence(1, Vector3(0, 0, z), height)
	wall.set_meta(&"spook", spook)
	wall.set_meta(&"spook_kind", &"wall")
	return wall


## From a halt, straight at the fence, until something happens. Never asks for the jump.
func _ride_at_it(pace: float) -> void:
	_horse.asked_gait = HorsePose.Gait.CANTER
	_told_to_jump = false
	var guide := _horse.get_node(^"TakeoffGuide") as TakeoffGuide
	for i in 60 * 14:
		_horse.ride(0.0, pace if _horse.speed > 5.0 or pace > 0.0 else 0.0)
		await physics_frame
		_told_to_jump = _told_to_jump or _horse.state == HorseController.State.RIDING and guide.is_good_moment()
		if not _jumps.is_empty() or not _refusals.is_empty():
			return


## Canters a horse at a wall it has never seen. `leg` is given from the first sign of doubt.
func _meet_wall(trust: float, leg: float) -> Bond:
	var bond := Bond.ride_with(HorseRoster.BRAMBLE)
	bond.trust = trust
	bond.known = {}
	var wall := _fence(1, Vector3(0, 0, -36), 1.1)
	wall.set_meta(&"spook", 0.6)
	wall.set_meta(&"spook_kind", &"wall")
	await _new_world([wall])
	_canter()
	for i in 60 * 12:
		var offs := _horse.coming_push_offs()
		_horse.ride(0.0, leg if bond.doubt > 0.15 else 0.0, not offs.is_empty() and offs[0] < 1.0)
		await physics_frame
		if not _jumps.is_empty() or not _refusals.is_empty():
			break
	return bond


## The springs move the trunk; the hooves have to stay where the clip put them.
func _test_body() -> void:
	await _new_world([])
	var model := _horse._visual as ModelHorse
	if model == null:
		return
	var body := BodyMotion.new()
	body.setup(model._skeleton)
	var pose := HorsePose.new()
	var to_visual := model.global_transform.affine_inverse() * model._skeleton.global_transform
	var feet: Array = BodyMotion.LEGS.map(func(leg: Array) -> int: return body._bones[leg[2]])
	var at := func(bone: int) -> Vector3: return to_visual * model._skeleton.get_bone_global_pose(bone).origin
	model.set_process(false)
	var before: Array = feet.map(at)
	var back: int = body._bones["DEF-femur.L"]
	var hip: Vector3 = at.call(back)
	body.land(1.0, 0.0)
	var lowest := 0.0
	var slid := 0.0
	for i in 60:
		body.apply(pose, to_visual, 1.0 / 60.0)
		lowest = minf(lowest, at.call(back).y - hip.y)
		for k in feet.size():
			slid = maxf(slid, before[k].distance_to(at.call(feet[k])))
	_check(lowest < -0.06 and lowest > -0.22, "the trunk sinks into a heavy landing (%.2f m)" % lowest)
	_check(slid < 0.02, "and the legs keep their feet in place (%.3f m)" % slid)
	_check(absf(at.call(back).y - hip.y) < 0.02, "and it comes back up")


## Rides the real arena once the level is in the project.
func _test_full_course() -> void:
	const ARENA := "res://levels/arena/grand_prix_arena.tscn"
	if not ResourceLoader.exists(ARENA):
		return
	await _new_world([])
	_world.free()
	_world = (load(ARENA) as PackedScene).instantiate()
	root.add_child(_world)
	_horse = HorseScene.instantiate()
	if _world.has_method(&"spawn_transform"):
		_horse.transform = _world.call(&"spawn_transform")
	_world.add_child(_horse)
	var judge := RoundScene.instantiate() as RoundState
	_world.add_child(judge)
	_world.add_child(AutoRider.new())
	var log: Array[String] = []
	judge.jump_result.connect(func(j: Dictionary) -> void:
		log.append("%s %s %.2f%s" % [j["number"], j["quality"], j.get("error", 0.0), " DOWN" if j["rail_down"] else ""]))
	judge.start_course()
	for i in 60 * 90:
		await physics_frame
		if judge.phase == RoundState.Phase.FINISHED:
			break
	print("  course ride: ", ", ".join(log))
	print("  ", judge.result.get("time"), " s of ", judge.time_allowed, ", faults ", judge.result.get("faults"), " ", judge.result.get("reason"))
	_check(judge.phase == RoundState.Phase.FINISHED and not judge.result["eliminated"], "the auto rider gets round the grand prix course")


## The way a player gets there: bell, keys, HUD and all.
func _test_from_the_menu() -> void:
	const MENU := "res://ui/main_menu.tscn"
	if not ResourceLoader.exists(MENU):
		return
	root.remove_child(_world)
	_world.free()
	_world = null
	var menu := (load(MENU) as PackedScene).instantiate()
	root.add_child(menu)
	await physics_frame
	menu.call(&"start_round")
	for i in 5:
		await physics_frame
	var horse := get_first_node_in_group(&"player_horse") as HorseController
	Input.action_press(&"pace_up")
	var before := horse.global_position
	for i in 60 * 3:
		await physics_frame
	Input.action_release(&"pace_up")
	_check(horse.global_position.distance_to(before) > 5.0, "the keys move the horse (%.1f m/s)" % horse.speed)
	var jumped := [false]
	horse.took_off.connect(func(_f: Node3D, _q: StringName) -> void: jumped[0] = true)
	for i in 60 * 6:
		if horse.distance_to_takeoff < 2.0:
			Input.action_press(&"jump")
		await physics_frame
		Input.action_release(&"jump")
	_check(jumped[0], "and jump the first fence")
	menu.free()


# --- Helpers -----------------------------------------------------------------------------------

func _fence(number: int, at: Vector3, height: float, spread := 0.0) -> Node3D:
	var fence := TestFence.new()
	fence.number = number
	fence.position = at
	fence.height_m = height
	fence.spread_m = spread
	return fence


func _new_world(fences: Array, hot := false) -> void:
	if _world != null:
		root.remove_child(_world)
		_world.free()
	_world = Node3D.new()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(600, 2, 600)
	shape.position.y = -1.0
	ground.add_child(shape)
	_world.add_child(ground)
	for fence: Node3D in fences:
		_world.add_child(fence)
	_horse = HorseScene.instantiate()
	_horse.hot = hot
	_world.add_child(_horse)
	root.add_child(_world)
	_jumps.clear()
	_refusals.clear()
	_horse.jump_finished.connect(func(j: Dictionary) -> void: _jumps.append(j))
	_horse.refused.connect(func(_f: Node3D, reason: StringName) -> void: _refusals.append(reason))
	_horse.ride(0.0, 0.0)
	if hot:
		_horse.respawn()
	for i in 3:
		await physics_frame


func _canter() -> void:
	_horse.asked_gait = HorsePose.Gait.CANTER
	_horse.speed = 6.25


func _ride_for(seconds: float, steer: float, pace: float) -> void:
	for i in roundi(seconds * 60.0):
		_horse.ride(steer, pace)
		await physics_frame


## Canters down to the next `count`th jump. A skilled rider changes the stride to meet the fence;
## an unskilled one just sits there. Both ask for the jump at the push-off nearest the ideal spot.
func _approach(skilled: bool, count := 1) -> void:
	_canter()
	for i in 60 * 20:
		var pace := 0.0
		var jump := false
		var offs := _horse.coming_push_offs()
		if not offs.is_empty():
			var best := 0
			for k in offs.size():
				if absf(offs[k]) < absf(offs[best]):
					best = k
			if skilled and _horse.distance_to_takeoff > 1.0:
				pace = clampf(offs[best] / maxf(best, 1) / 0.25, -1.0, 1.0)
			jump = best == 0
		_horse.ride(0.0, pace, jump)
		await physics_frame
		if _jumps.size() >= count or not _refusals.is_empty():
			return


func _brief() -> String:
	return str(_jumps.map(func(j: Dictionary) -> String:
		return "%s %.2f%s" % [j["quality"], j["error"], " DOWN" if j["rail_down"] else ""]))


## How often each kind of rider goes clear, over many starting distances. For tuning.
func _report() -> void:
	# Pass a style to measure only that one, so several can run at once.
	var styles := ["skilled", "steady", "no aid"].filter(func(s: String) -> bool:
		return OS.get_cmdline_user_args().size() < 2 or s in OS.get_cmdline_user_args())
	for f: Vector2 in [Vector2(1.2, 0), Vector2(1.35, 0), Vector2(1.55, 0), Vector2(1.5, 1.5)]:
		for style: String in styles:
			var clear := 0
			var kinds := {}
			for i in 24:
				await _new_world([_fence(1, Vector3(0, 0, -30.0 - i * 0.15), f.x, f.y)])
				if style == "no aid":
					_canter()
					await _ride_for(8.0, 0.0, 0.0)
				else:
					await _approach(style == "skilled")
				if _jumps.is_empty():
					kinds["refused"] = kinds.get("refused", 0) + 1
					continue
				clear += int(not _jumps[0]["rail_down"])
				kinds[_jumps[0]["quality"]] = kinds.get(_jumps[0]["quality"], 0) + 1
			print("  %.2f/%.2f %-8s clear %d of 24  %s" % [f.x, f.y, style, clear, kinds])


## With nobody steering she goes round with the boards. She does not canter on the spot against them.
func _test_follows_the_rail() -> void:
	await _new_strange_world([])
	for at: float in [-25.0, 25.0]:
		for upright: bool in [true, false]:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(50, 1.9, 0.15) if upright else Vector3(0.15, 1.9, 50)
			shape.shape = box
			body.add_child(shape)
			body.position = _horse.global_position + (Vector3(0, 0.45, at) if upright else Vector3(at, 0.45, 0))
			_horse.get_parent().add_child(body)
	var least := INF
	for i in 12:
		var from := _horse.global_position
		await _ride_for(2.0, 0.0, 0.0)
		least = minf(least, from.distance_to(_horse.global_position))
	_check(least > 3.0, "with nobody steering she follows the boards round (%.1f m in the slowest 2 s)" % least)


## Two horses that belong to other people, each with something to find out.
func _test_strange_horses() -> void:
	# The same leg every stride that suits Bramble sends Stan to sleep, and one leg wakes him.
	var push := {}
	for nagging: bool in [true, false]:
		HorseWays.borrow(HorseRoster.JUNIPER)
		await _new_strange_world([])
		if nagging:
			await _leg_at(0.48, 8.0)
		else:
			for i in 2:
				await _ride_for(0.15, 0.0, 1.0)
				await _ride_for(3.8, 0.0, 0.0)
		push[nagging] = _horse.body.push
	_check(push[false] > push[true] + 0.3, "Stan is better left alone than kicked %s" % push)

	# Dolly drifts left on her own, and goes the other way if she is hauled back.
	var ends := {}
	for rein: float in [0.0, -0.8]:
		HorseWays.borrow(HorseRoster.COMET)
		await _new_strange_world([_fence(1, Vector3(0, 0, -30), 1.0)])
		# A little right rein from the start holds her straight.
		while _horse.distance_to_takeoff > 9.0 and _horse.global_position.z > -30.0:
			_horse.ride(-0.2 if _horse.distance_to_takeoff < 15.5 else 0.0, 0.0)
			await physics_frame
		var from := _horse.global_position.x
		await _ride_for(0.6, rein, 0.0)
		ends[rein] = [_horse.global_position.x - from, _horse.ways.swung]
	_check(ends[0.0][0] < -0.05, "Dolly goes left if nobody minds it %s" % ends)
	_check(ends[0.0][1] == 0 and ends[-0.8][1] == 1, "she swings when she is pulled about %s" % ends)

	HorseWays.none()
	await _new_strange_world([])
	_check(_horse.ways == null, "no other horse has their ways")


## The horse takes on her ways as she comes into the world, so she has to do that again.
func _new_strange_world(fences: Array) -> void:
	await _new_world(fences, true)
	_horse.ways = HorseWays.current
	var plain := HorseTuning.new()
	_horse.tuning = _horse.ways.fit(plain) if _horse.ways else plain
	_horse.respawn()


## A log across the way, as out in the country.
class SolidFence extends Node3D:
	var number := 1
	var height_m := 1.3
	var spread_m := 0.5
	var width_m := 4.0
	var solid := true

	func _init() -> void:
		add_to_group(&"jump_fences")
