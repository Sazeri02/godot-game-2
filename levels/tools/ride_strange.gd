## Does a strange horse have to be ridden her own way? Rides the jump-off on one of them, once like Bramble
## and once like somebody who has worked her out:
##   godot --headless --path . --fixed-fps 60 --script res://levels/tools/ride_strange.gd -- comet knows master 12
## The third word is one of ring_rider.gd's styles; "blind" in place of
## "knows" rides her like Bramble, and another horse's id rides her like that one.
extends SceneTree

const Rider := preload("res://levels/tools/ring_rider.gd")


func _initialize() -> void:
	_all.call_deferred()


func _all() -> void:
	var a := OS.get_cmdline_user_args()
	var clear := []
	var faults := []
	var out := 0
	var tally := [0, 0]
	var first := int(a[4]) if a.size() > 4 else 0  # to share the rounds out over processes
	for n in range(first, first + int(a[3])):
		seed(n + 1)
		Bond.ride_alone()
		if a[0] != "plain":
			HorseWays.borrow(StringName(a[0]))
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
		rider.knows = StringName(a[0]) if a[1] == "knows" else &"" if a[1] == "blind" else StringName(a[1])
		rider.plan(a[2], n + 1)
		arena.add_child(rider)
		judge.start_course()
		horse.respawn()
		for i in 100 * 60:
			await physics_frame
			if judge.phase == RoundState.Phase.FINISHED:
				break
		if judge.phase != RoundState.Phase.FINISHED or judge.result.eliminated:
			out += 1
		else:
			faults.append(judge.total_faults())
			if judge.total_faults() == 0:
				clear.append(judge.time)
		if horse.ways:
			tally[0] += horse.ways.swung
			tally[1] += horse.ways.nagged
		root.remove_child(arena)
		arena.free()
	clear.sort()
	faults.sort()
	print("%s %s %s: %d clear, %d out of %s, middle time %s, faults %s, swung %d, nagged %d" % [a[0], a[1], a[2], clear.size(), out, a[3],
		"-" if clear.is_empty() else "%.1f" % clear[clear.size() / 2], faults, tally[0], tally[1]])
	quit()
