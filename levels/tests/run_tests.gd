extends SceneTree

const Course := preload("res://levels/courses/grand_prix_01.gd")

var _failed := 0


func _initialize() -> void:
	var arena: Node = load("res://levels/arena/grand_prix_arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	var fences := get_nodes_in_group("jump_fences")
	check(fences.size() == Course.FENCES.size(), "every course fence is built")
	check(get_nodes_in_group("start_line").size() == 1, "one start line")
	check(get_nodes_in_group("finish_line").size() == 1, "one finish line")
	check(Course.obstacle_count() == 7, "seven numbered obstacles")
	check(Course.length_m() > 180.0 and Course.length_m() < 280.0, "track length %.0f m" % Course.length_m())
	# Design distance rule: 3.6 x (strides + 1) + spread of the first fence.
	_distance(0, 1, 5, 0.0)
	_distance(3, 4, 1, 1.4)
	for fence in fences:
		var bodies: Array = fence.get_children().filter(func(n: Node) -> bool: return n is RigidBody3D)
		check(not bodies.is_empty() and bodies.all(func(b: Node) -> bool: return b.freeze), "%s poles rest" % fence.name)
	var first: Node = fences[0]
	var knocks := [0]
	first.fence_knocked.connect(func(_n: int) -> void: knocks[0] += 1)
	for body in first.get_children().filter(func(n: Node) -> bool: return n is RigidBody3D).slice(0, 2):
		body.freeze = false
		body.apply_central_impulse(Vector3(40, 10, 0))
	for i in 60:
		await physics_frame
	check(knocks[0] == 1, "a knocked fence reports once, got %d" % knocks[0])
	first.reset()
	check(not first.knocked, "reset rebuilds")
	var career: Array = JSON.parse_string(FileAccess.get_file_as_string("res://levels/courses/career.json"))
	check(career.size() == 24, "24 career courses")
	for row: Dictionary in career:
		var course := CourseData.from_dict(row)
		var line := course.track()
		var inside := true
		for i in int(line.get_baked_length()):
			var at := line.sample_baked(i)
			inside = inside and absf(at.x) < 40.0 and absf(at.z) < 30.0
		check(inside, course.id + " stays in the arena")
		check(course.fences.all(func(f: Dictionary) -> bool: return f.spread <= 1.7), course.id + " spreads")
		var career_rules: Script = load("res://ui/career.gd")
		if career_rules.has_jump_off(course.id):
			var out: Array = career_rules.dropped(course.id)
			var short := course.without(out)
			check(short.fences.size() < course.fences.size() and short.fences.all(
				func(f: Dictionary) -> bool: return not f.number in out), course.id + " jump-off is shorter")
	var store: Script = load("res://ui/career.gd")
	store.set("save_path", "user://test_progress.cfg")
	DirAccess.remove_absolute("user://test_progress.cfg")
	check(store.is_open(0) and not store.is_open(1) and not store.is_open(4), "a new career opens one course")
	store.record("show1-1", {"faults": 0, "time": 10.0}, 60.0)
	store.record("show1-1", {"faults": 4, "time": 10.0}, 60.0)
	check(store.stars("show1-1") == 3 and store.is_open(1), "the best round is kept and opens the next")
	check(store.stars_for({"faults": 0, "time": 59.0}, 60.0) == 2 and store.stars_for({"faults": 12}, 60.0) == 0, "star rules")
	for i in [1, 2]:
		store.record("show1-%d" % (i + 1), {"faults": 0, "time": 59.0}, 60.0)
	check(store.is_open(4), "six stars open the next show")
	_rosettes_and_daily(store)
	DirAccess.remove_absolute("user://test_progress.cfg")
	_bramble(store)
	DirAccess.remove_absolute("user://test_progress.cfg")
	await _first_day(store)
	DirAccess.remove_absolute("user://test_progress.cfg")
	await _jumpoff(store)
	DirAccess.remove_absolute("user://test_progress.cfg")
	_tack(store)
	DirAccess.remove_absolute("user://test_progress.cfg")
	await _free_ride(store)
	_away()
	DirAccess.remove_absolute("user://test_progress.cfg")
	await _school()
	await _jump_off_flow()
	DirAccess.remove_absolute("user://test_progress.cfg")
	store.set("save_path", store.SAVE_PATH)
	# The browser has no system fonts, so ours must hold every character shown.
	var shown: Array[Node] = []
	var map: Control = load("res://ui/screens/career_map.gd").new()
	var card: Control = load("res://ui/screens/result_screen.gd").new()
	card.setup({"time": 60.0, "faults": 0, "eliminated": false},
			[{"name": "You", "you": true, "time": 60.0, "faults": 0, "eliminated": true}])
	card.stars = 2
	var screens: Array[Control] = [map, card, load("res://ui/screens/title_screen.gd").new()]
	for screen in screens:
		root.add_child(screen)
		shown.append_array(screen.find_children("*", "Label", true, false))
		shown.append_array(screen.find_children("*", "Button", true, false))
	var missing := ""
	for node in shown:
		var font: Font = node.get_theme_font("font")
		if font is FontVariation:
			font = font.base_font
		for c: String in str(node.get("text")).replace("\n", ""):
			if not font.has_char(c.unicode_at(0)) and not c in missing:
				missing += c
	check(shown.size() > 30 and missing.is_empty(), "fonts hold every character shown, missing: " + missing)
	for screen in screens:
		screen.free()
	# Every CC BY source in the asset list is credited in the game.
	var credits: String = load("res://ui/screens/credits_screen.gd").text()
	for line in FileAccess.get_file_as_string("res://assets/CREDITS.md").split("\n"):
		if "[CC BY" in line:
			var source := line.split("|")[3].get_slice("](", 1).get_slice(")", 0)
			check(source in credits, "credits screen names " + source)
	print("levels: %s" % ("ok" if _failed == 0 else "%d failed" % _failed))
	quit(mini(_failed, 1))


func _rosettes_and_daily(store: Script) -> void:
	var table := [{"you": false, "eliminated": false}, {"you": true, "eliminated": false}]
	store.record_rosettes("show1-1", table, true)
	table.reverse()
	store.record_rosettes("show1-2", table, false)
	check(store.best_place("show1-1") == 2 and store.best_place("show1-2") == 1 and store.went_clear("show1-1"),
		"rosettes keep placings and clears")
	var daily: Script = load("res://ui/daily.gd")
	# 28 December 2026 is a Monday.
	var monday := int(Time.get_unix_time_from_datetime_string("2026-12-28")) / 86400
	check(daily.weekday(monday) == 0 and daily.weekday(monday + 6) == 6 and daily.week(monday + 6) == daily.week(monday),
		"weeks run Monday to Sunday")
	var pool: Array = JSON.parse_string(FileAccess.get_file_as_string("res://levels/courses/daily.json"))
	check(pool.size() >= 365, "a year of daily courses, got %d" % pool.size())
	for row: Dictionary in pool:
		var course := CourseData.from_dict(row)
		var line := course.track()
		var inside := true
		for i in int(line.get_baked_length()):
			var at := line.sample_baked(i)
			inside = inside and absf(at.x) < 40.0 and absf(at.z) < 30.0
		check(inside, course.id + " stays in the arena")
	check(daily.course(monday).id == "daily-%d" % monday, "today has a course")
	check(daily.record(monday, {"faults": 4, "time": 50.0}) and not daily.record(monday, {"faults": 0, "time": 40.0})
		and daily.ranked(monday).faults == 4, "only the first round of a day counts")
	check(daily.week_rosettes() == 0, "no week rosette after one day")
	daily.record(monday + 1, {})
	daily.record(monday + 6, {})
	check(daily.days_ridden(daily.week(monday)) == 3 and daily.week_rosettes() == 1, "three days earn the week")


## The courses away from home keep clear of rails and of whatever stands in the ring, with room to straighten up.
func _away() -> void:
	var away: Script = load("res://ui/screens/away_screen.gd")
	for place: String in away.PLACES:
		var course: CourseData = away.course(place)
		var line := course.track()
		var least := INF
		for i in int(line.get_baked_length()):
			var at := line.sample_baked(i)
			least = minf(least, course.room_at(Vector2(at.x, at.z)))
		check(least > 1.5, "%s: the line keeps %.1f m off the rails" % [place, least])
		check(CourseData.from_dict(course.to_dict()).rails() == course.rails(), place + " keeps its shape when it is copied")
		check(ResourceLoader.exists("res://ui/pictures/away_%s.jpg" % place), place + " has its picture")


## A look is earned every six stars and only owned looks can be chosen.
func _tack(store: Script) -> void:
	var tack: Script = load("res://ui/tack.gd")
	check(tack.owned("jacket") == ["navy"] and tack.chosen("pad") == "", "a new rider has the plain turnout")
	for id in ["show1-1", "show1-2", "show1-3", "show1-4"]:
		store.record(id, {"faults": 0, "time": 1.0}, 60.0)
	check(tack.owned("pad").has("sky") and tack.owned("jacket").has("black") and tack.owned("tack") == ["havana"],
		"twelve stars earn two looks")
	tack.choose_next("jacket")
	check(tack.chosen("jacket") == "black", "the choice is kept")


## Bramble's three courses stand inside the ring and carry what she looks at.
func _bramble(_store: Script) -> void:
	var partnership: Script = load("res://ui/partnership.gd")
	check(partnership.rows().size() == 3, "three handmade courses")
	for i in 3:
		var course: CourseData = partnership.course(i)
		var line := course.track()
		var inside := true
		for d in int(line.get_baked_length()):
			var at := line.sample_baked(d)
			inside = inside and absf(at.x) < 40.0 and absf(at.z) < 30.0
		check(inside, course.id + " stays in the arena")
		check(not partnership.about(course.id).trick.is_empty(), course.id + " says what is in it")
		check(not str(partnership.about(course.id).get("lesson", "")).is_empty(), course.id + " teaches one thing")
	var arena: GrandPrixArena = load("res://levels/arena/grand_prix_arena.tscn").instantiate()
	arena.data = CourseData.from_dict(partnership.course(0).to_dict())
	arena.scenery = false
	root.add_child(arena)
	check(arena.fences[1].spook > 0.0 and arena.fences[-1].spook > arena.fences[1].spook
		and arena.fences[0].spook == 0.0, "the wall she meets twice grows")
	root.remove_child(arena)
	arena.free()
	check(partnership.course(1).time_allowed_s() == 33, "the long run sets its own time")
	var said: Array = partnership.moments([{"change": 0.01, "words": "a"}, {"change": -0.2, "words": "b"},
		{"change": 0.05, "words": "c"}, {"change": 0.1, "words": "d"}])
	check(said == ["b", "c", "d"], "the three biggest moments, in order")
	check(not partnership.done("trio-1"), "not ridden yet")
	partnership.finish("trio-1")
	check(partnership.done("trio-1"), "a finished course is ticked")


## The opening, ridden through as a beginner would: passive at the wall until
## she stops, a stroke, then leg on.
func _first_day(_store: Script) -> void:
	var bond: Script = load("res://gameplay/horse/bond.gd")
	bond.set("save_path", "user://test_bond.cfg")
	DirAccess.remove_absolute("user://test_bond.cfg")
	var menu: Node = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.start_first_day()
	await physics_frame
	var day: Node = null
	for child in menu._ui.get_children():
		if child.has_method("ride_off"):
			day = child
	var horse: HorseController = day.horse
	var seen := {}
	day.ride_off()
	for tick in 60 * 90:
		if day.step == day.Step.DONE:
			break
		seen[day.step] = true
		var now: bool = tick % 40 == 0
		var turn := 0.0
		if day.step == day.Step.TO_WALL:
			turn = _steer_for(horse, menu.arena.fences[1])
		match day.step:
			day.Step.FIRST_FENCE, day.Step.TO_WALL, day.Step.AGAIN:
				var near: bool = horse.distance_to_takeoff > -0.2 and horse.distance_to_takeoff < 1.0
				horse.ride(turn, 1.0 if day.step == day.Step.AGAIN else 0.0, near)
			_:
				horse.ride(0.0, 0.0, now)
		await physics_frame
	check(day.step == day.Step.DONE, "the first day can be ridden to its end, stuck at step %d" % day.step)
	if horse.has_signal("stroked"):
		check(seen.has(day.Step.STOPPED), "she stops at the wall the first time")
	paused = false
	root.remove_child(menu)
	menu.free()
	load("res://gameplay/horse/bond.gd").call("ride_alone")


## Round to a point before the fence, then at it. Positive is left.
func _steer_for(horse: HorseController, fence: Node3D) -> float:
	var local := fence.global_transform.affine_inverse() * horse.global_position
	var aim := fence.global_position + fence.global_basis.z * clampf(local.z - 8.0, 0.0, 16.0)
	if local.x * local.x > 4.0 and local.z < 18.0:
		aim = fence.global_position + fence.global_basis.z * 18.0
	var to := horse.global_transform.affine_inverse() * aim
	return clampf(-atan2(to.x, -to.z) * 2.0, -1.0, 1.0)


## The jump-off stays in its small ring, and a second go starts at once.
func _jumpoff(_store: Script) -> void:
	var jumpoff: Script = load("res://ui/jumpoff.gd")
	var course: CourseData = jumpoff.course()
	var line := course.track()
	var inside := true
	for d in int(line.get_baked_length()):
		var at := line.sample_baked(d)
		inside = inside and absf(at.x) < course.ring.x and absf(at.z) < course.ring.y
	check(inside and course.ring == Vector2(25, 18), "the jump-off stays in its small ring")
	check(CourseData.from_dict(course.to_dict()).ring == course.ring, "the ring survives a copy")
	for name: String in jumpoff.RIDERS:
		for r: Array in jumpoff._ridden(jumpoff.RIDERS[name][1]):
			check(r[0] < 0 or r[2].size() == course.fences.size() + 1, "%s has a split for every element" % name)
	var order: Array = jumpoff.draw()
	check(order.size() == 5 and jumpoff.place_of_you(order) == 4, "the first time you go last of five")
	var rider := func(name: String, faults: int, time: float) -> Dictionary:
		return {"name": name, "horse": "", "faults": faults, "time": time, "trouble": [], "splits": [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, time]}
	var gary: Dictionary = rider.call("Gary Mudge", 4, 30.0)
	var liz: Dictionary = rider.call("Liz Pring", 0, 36.0)
	var out: Dictionary = rider.call("Sam Pring", -1, 0.0)
	var you := {"you": true, "name": "You", "horse": "Bramble"}
	order = [out, gary, you, liz]
	check(jumpoff.to_beat(order) == gary and jumpoff.checks(gary).is_empty(), "only those gone stand, and no race against faults")
	check(jumpoff.leader([out]).is_empty() and jumpoff.leader([gary, liz]) == liz, "clear beats quick, and an eliminated round leads nobody")
	check(jumpoff.checks(liz).keys() == [4, 6], "the gap is shown after 4 and 6")
	check(jumpoff.called(order) == "Gary leads, 4 in 30.00. Liz to go", "the call: " + jumpoff.called(order))
	var clear := {"eliminated": false, "faults": 0, "clear": true, "time": 35.0,
		"splits": [1.0, 2.0, 3.0, 4.0, 5.0, 8.0, 9.0, 10.0, 35.0]}
	jumpoff.record(clear, order)
	check(jumpoff.level() == 1 and jumpoff.run() == 1 and jumpoff.best() == 35.0, "a win moves you up")
	var quicker: Dictionary = rider.call("Jess Tuckwell", 0, 31.0)
	check(jumpoff.where_lost(clear, quicker, []) == "Jess was 4.0 quicker from 7 to the finish." or
		jumpoff.where_lost(clear, quicker, []).begins_with("Jess was"), jumpoff.where_lost(clear, quicker, []))
	jumpoff.record({"eliminated": false, "faults": 4, "clear": false, "time": 29.0}, order)
	check(jumpoff.run() == 0 and jumpoff.level() == 1 and jumpoff.best() == 35.0, "losing ends the run and keeps the class")
	var card: Control = load("res://ui/screens/round_picture.gd").new()
	card.order = order
	card.result = clear
	root.add_child(card)
	check(card._line.text == "You lead. 1 to go", "the class is not over: " + card._line.text)
	Engine.time_scale = 8.0
	await create_timer(4.0).timeout
	Engine.time_scale = 1.0
	var last: Array = card._table.get_child(1).get_children().map(func(cell: Label) -> String: return cell.text)
	check(card._line.text.begins_with("You win") and last == ["2", "Liz Pring", "clear", "36.00"], "the last round is written in: %s, %s" % [card._line.text, last])
	card.free()
	var menu: Node = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.show_jumpoff()
	await process_frame
	menu.start_round()
	for i in 90:
		await physics_frame
	var horse: Node3D = menu._horse
	var went := horse.global_position.distance_to(menu.arena.spawn_transform().origin)
	check(went > 4.0, "the horse is away at the bell")
	menu._again()
	await physics_frame
	check(menu.arena.spawn_transform().origin.distance_to(horse.global_position) < 1.0
		and horse.get("speed") > 4.0, "again puts them back, already cantering")
	var button: Control
	for child: Node in menu._ui.get_children():
		if child.get_script() == load("res://ui/screens/restart_button.gd"):
			button = child
	check(button != null and not button.wanted, "no restart button before anything goes wrong")
	# A rail that rattles out after the landing has already been judged.
	var state: RoundState = menu._state
	state.jump_result.emit({"number": 1, "quality": "good", "rail_down": false})
	check(not button.wanted, "a clear jump does not")
	state.phase = RoundState.Phase.RUNNING
	state.next_index = state.course.find(menu.arena.fences[0]) + 1
	state._on_fence_knocked(1, menu.arena.fences[0])
	var hud: Node
	for child: Node in menu._ui.get_children():
		if child.get_script() == load("res://ui/screens/hud.gd"):
			hud = child
	check(button.wanted and state.jumping_faults == 4, "a late rail brings up the restart button")
	check(hud._down.has(1) and hud._word.text == "Fence down", "and is called on the board")
	paused = false
	root.remove_child(menu)
	menu.free()
	load("res://gameplay/horse/bond.gd").call("ride_alone")


## Free ride stands any course in either arena and records nothing.
func _free_ride(store: Script) -> void:
	var list: Script = load("res://ui/screens/free_ride.gd")
	var locked: CourseData = store.courses()[23]
	var sand: CourseData = list.copy_for(locked, "floodlit")
	check(store.index_of(sand.id) < 0 and sand.venue == "floodlit" and sand.fences.size() == locked.fences.size(),
		"a locked course can be ridden on the sand")
	check(list.copy_for(CourseData.new(), "floodlit").length_m() == CourseData.new().length_m(),
		"the grand prix keeps its own track")
	var game: Node = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.course = sand
	game.start_round()
	for i in 5:
		await physics_frame
	check(game.arena.find_child("Surround", false, false).scene_file_path.contains("night"), "the night arena is built")
	game._on_finished({"faults": 0, "time": 1.0, "time_allowed": 60.0, "eliminated": false, "clear": true},
		game.arena.find_children("*", "RoundState", false, false)[0])
	check(store.total_stars() == 0 and store.best_place(sand.id) == 0, "a free ride records nothing")
	root.remove_child(game)
	game.free()


## A jump-off takes the dropped fences away and allows time for the track that
## is left, and the replay can be watched more than once.
func _jump_off_flow() -> void:
	var career: Script = load("res://ui/career.gd")
	var game: Node = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.course = career.courses()[7]
	game.start_round(true)
	for i in 5:
		await physics_frame
	var numbers: Array = game.arena.fences.map(func(f: Node) -> int: return f.number)
	check(not 3 in numbers and not 6 in numbers, "dropped fences leave the ring")
	var state: RoundState = game.arena.find_children("*", "RoundState", false, false)[0]
	check(state.time_allowed == game.course.without(career.dropped(game.course.id)).time_allowed_s(),
		"the jump-off allows %d s" % state.time_allowed)
	var card := {"result": {"faults": 0, "time": 1.0, "eliminated": false}, "standings": [], "stars": -1,
		"jump_off": false, "replay": true}
	for watch in 2:
		game._watch(state, card)
		for i in 10:
			await physics_frame
		for child in game.arena.get_children():
			if child is RoundReplay:
				child.skip()
		await process_frame
		await process_frame
		var screens: Array = game._ui.get_children().filter(func(c: Node) -> bool:
			return c.get_script() == load("res://ui/screens/result_screen.gd"))
		check(screens.size() == 1 and screens[0]._replay.visible, "the replay is offered again, watch %d" % (watch + 1))
	root.remove_child(game)
	game.free()


## Every lesson of the riding school can be ridden through to its round.
func _school() -> void:
	var school: Script = load("res://levels/courses/school.gd")
	var game: Node = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.show_lesson(0)
	var rider: Node
	var ridden := -1
	var clock := 0
	while game.course.id != "school-round" and clock < 60 * 200:
		var lesson := int(game.course.id.get_slice("-", 1)) - 1
		if lesson != ridden:
			ridden = lesson
			rider = load("res://levels/tools/course_rider.gd").new()
			rider.track = game.course.track()
			game.arena.add_child(rider)
		clock += 1
		await physics_frame
	check(game.course.id == "school-round", "the school's lessons are passable, stuck at " + game.course.id)
	root.remove_child(game)
	game.free()


func _distance(a: int, b: int, strides: int, spread: float) -> void:
	var gap: float = Course.FENCES[a].position.distance_to(Course.FENCES[b].position)
	var want := 3.6 * (strides + 1) + spread
	check(absf(gap - want) < 0.05, "fences %d-%d are %.2f m apart, want %.2f" % [a, b, gap, want])


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)
