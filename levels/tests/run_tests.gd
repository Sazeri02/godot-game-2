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


func _distance(a: int, b: int, strides: int, spread: float) -> void:
	var gap: float = Course.FENCES[a].position.distance_to(Course.FENCES[b].position)
	var want := 3.6 * (strides + 1) + spread
	check(absf(gap - want) < 0.05, "fences %d-%d are %.2f m apart, want %.2f" % [a, b, gap, want])


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)
