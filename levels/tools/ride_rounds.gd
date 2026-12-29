## Rides the jump-off many times in one rider's style and keeps every round, so
## the other riders in a class have rounds that were really ridden. Run it again
## after a fence moves or the riding changes, once for each style in jumpoff.gd
## (they can run side by side):
##   godot --headless --path . --fixed-fps 60 --script res://levels/tools/ride_rounds.gd -- careful 40
## Writes levels/courses/rounds/<style>.json: [faults, [fence index of each rail
## down or stop], [clock at each fence, then the finish]]. An eliminated round
## has faults -1 and stops where it ended.
extends SceneTree

const Rider := preload("res://levels/tools/ring_rider.gd")
const LONGEST_S := 100


func _initialize() -> void:
	_ride_all.call_deferred()


func _ride_all() -> void:
	var args := OS.get_cmdline_user_args()
	var style := args[0]
	var rounds := []
	for n in int(args[1]):
		rounds.append(await _ride(style, n + 1))
	var folder := "res://levels/courses/rounds"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var file := FileAccess.open("%s/%s.json" % [folder, style], FileAccess.WRITE)
	file.store_string("[\n" + ",\n".join(rounds.map(func(r: Array) -> String: return JSON.stringify(r))) + "\n]\n")
	file.close()
	var clear := rounds.filter(func(r: Array) -> bool: return r[0] == 0)
	var times := clear.map(func(r: Array) -> float: return r[2][-1])
	times.sort()
	print("%s: %d rounds, %d clear, %d eliminated, clear in %s" % [style, rounds.size(), clear.size(),
		rounds.filter(func(r: Array) -> bool: return r[0] < 0).size(),
		"-" if times.is_empty() else "%.1f to %.1f, middle %.1f" % [times[0], times[-1], times[times.size() / 2]]])
	quit()


func _ride(style: String, seeded: int) -> Array:
	seed(seeded)
	Bond.save_path = "user://rounds_%d.cfg" % OS.get_process_id()
	var bond := Bond.ride_with(HorseRoster.BRAMBLE, 0.2)
	bond.trust = 0.6
	bond.known = {&"wall": 0.4}
	var course: CourseData = load("res://ui/jumpoff.gd").course()
	var arena: GrandPrixArena = load("res://levels/arena/grand_prix_arena.tscn").instantiate()
	arena.data = course
	arena.scenery = false
	root.add_child(arena)
	var horse: HorseController = load("res://gameplay/horse/horse.tscn").instantiate()
	horse.hot = true
	horse.transform = arena.spawn_transform()
	arena.add_child(horse)
	var judge: RoundState = load("res://gameplay/scoring/round_state.tscn").instantiate()
	arena.add_child(judge)
	var rider := Rider.new()
	rider.course = course
	rider.plan(style, seeded)
	arena.add_child(rider)
	var splits: Array[float] = []
	splits.resize(course.fences.size())
	var trouble := []
	judge.jump_result.connect(func(jump: Dictionary) -> void:
		if str(jump.quality) == "refused":
			trouble.append(judge.next_index)
		elif judge.next_index > 0:
			splits[judge.next_index - 1] = snappedf(judge.time, 0.01))
	judge.start_course()
	horse.respawn()
	for i in LONGEST_S * 60:
		await physics_frame
		if judge.phase == RoundState.Phase.FINISHED:
			break
	var reached := judge.next_index
	for i in judge.course.size():
		if judge._records.get(judge.course[i], {}).get("rail_down", false):
			trouble.append(i)
	trouble.sort()
	var faults := judge.total_faults()
	if judge.phase != RoundState.Phase.FINISHED or judge.result.eliminated:
		faults = -1
		splits = splits.slice(0, reached)
	else:
		splits.append(snappedf(judge.time, 0.01))
	root.remove_child(arena)
	arena.free()
	return [faults, trouble, splits]
