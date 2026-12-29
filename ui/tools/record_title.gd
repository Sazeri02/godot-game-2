## Rides the round shown behind the title and keeps it with its course. Do it again when the
## riding or the horse's poses change:
##   godot --headless --path . --fixed-fps 60 --script res://ui/tools/record_title.gd -- master 40
## The words are a style from levels/tools/ring_rider.gd and how many rounds to choose from.
extends SceneTree

const RailFilm := preload("res://ui/rail_film.gd")


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var asked := OS.get_cmdline_user_args()
	var best: RideRecording
	var course: CourseData = load("res://ui/jumpoff.gd").course()
	for n in range(1, int(asked[1]) + 1):
		seed(n)
		Bond.ride_alone()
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
		var rider: Node = load("res://levels/tools/ring_rider.gd").new()
		rider.course = course
		rider.plan(asked[0], n)
		arena.add_child(rider)
		judge.start_course()
		horse.respawn()
		for i in 90 * 60:
			await physics_frame
			if judge.phase == RoundState.Phase.FINISHED:
				break
		for i in 100:
			await physics_frame
		if judge.phase == RoundState.Phase.FINISHED and judge.result.get("clear", false) \
				and (best == null or judge.result.time < best.result.time):
			best = judge.recording
			print("round %d: clear in %.2f" % [n, judge.result.time])
		root.remove_child(arena)
		arena.free()
	if best == null:
		printerr("nobody went clear")
		quit(1)
		return
	var file := FileAccess.open_compressed(RailFilm.PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var({"width": RideRecording.width(), "frames": best.frames, "events": best.events, "rails": best.rails,
		"clock_from": best.clock_from, "course": JSON.stringify(course.to_dict())})
	file.close()
	print("kept %.2f, %d bytes" % [best.result.time, FileAccess.get_file_as_bytes(RailFilm.PATH).size()])
	quit()
