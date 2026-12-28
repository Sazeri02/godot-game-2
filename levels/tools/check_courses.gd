## Sends gameplay's automatic rider round every career course and reports how it
## got on, then round the jump-offs. Name courses after "--" to check only those.
##   godot --headless --fixed-fps 60 --path . --script res://levels/tools/check_courses.gd -- show1-1
extends SceneTree

const ARENA := "res://levels/arena/grand_prix_arena.tscn"


func _initialize() -> void:
	await process_frame
	var only := OS.get_cmdline_user_args()
	var failed := 0
	for row: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://levels/courses/career.json")) \
			+ JSON.parse_string(FileAccess.get_file_as_string("res://levels/courses/partnership.json")):
		if not only.is_empty() and not row.id in only:
			continue
		var course := CourseData.from_dict(row)
		failed += await _report(course)
		var career := preload("res://ui/career.gd")
		if career.has_jump_off(course.id):
			failed += await _report(course.without(career.dropped(course.id)))
	print("%d not clear" % failed)
	quit(mini(failed, 1))


func _report(course: CourseData) -> int:
	var result := await ride(course)
	var ok: bool = not result.is_empty() and not result.eliminated and result.faults == 0
	print("%s %s: %.1f s of %d, %s faults %s" % [course.id, "clear" if ok else "NOT CLEAR",
		result.get("time", 0.0), course.time_allowed_s(), result.get("faults", "?"), result.get("reason", "did not finish")])
	return 0 if ok else 1


func ride(course: CourseData) -> Dictionary:
	var arena: GrandPrixArena = load(ARENA).instantiate()
	arena.data = course
	arena.scenery = false
	root.add_child(arena)
	var horse: Node3D = load("res://gameplay/horse/horse.tscn").instantiate()
	horse.transform = arena.spawn_transform()
	arena.add_child(horse)
	var judge: RoundState = load("res://gameplay/scoring/round_state.tscn").instantiate()
	arena.add_child(judge)
	var rider := preload("res://levels/tools/course_rider.gd").new()
	rider.track = course.track()
	arena.add_child(rider)
	judge.jump_result.connect(func(j: Dictionary) -> void:
		if j.quality == &"refused" or j.rail_down:
			print("  %s fence %s: %s" % [course.id, j.number, j.get("reason", "rail down")]))
	judge.start_course()
	for i in 60 * 150:
		await physics_frame
		if judge.phase == RoundState.Phase.FINISHED:
			break
	var result: Dictionary = judge.result.duplicate()
	root.remove_child(arena)
	arena.free()
	return result
