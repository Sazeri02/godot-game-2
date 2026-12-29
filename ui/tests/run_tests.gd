extends SceneTree
## Rounds sent by link: what comes back is what was sent, and nothing a stranger
## writes gets further than the reader.

const Challenge := preload("res://ui/share/challenge.gd")

var _failed := 0


func _initialize() -> void:
	var sent := {"name": "Zoë O'Neil", "horse": "Bramble", "faults": 4, "time": 33.42,
		"splits": [1.38, 3.6, 8.45, 14.08, 33.42]}
	var token := Challenge.write(sent, 3)
	check(RegEx.create_from_string("^[A-Za-z0-9_-]+$").search(token) != null, "a link needs no escaping: " + token)
	var got := Challenge.read(token)
	check(got.name == sent.name and got.faults == 4 and got.version == 3, "name, faults and version survive")
	check(is_equal_approx(got.time, 33.42) and got.splits.size() == 5 and is_equal_approx(got.splits[2], 8.45), "times survive")
	check(Challenge.read(Challenge.write({"name": "", "faults": 0, "time": 30.0}, 1)).name == "A friend", "no name is a friend")

	check(got.horse_id == &"bramble" and not got.easier, "Bramble, unhelped, unless it says so")
	for id: StringName in [&"bramble", &"comet", &"juniper"]:
		var on := Challenge.read(Challenge.write({"name": "Zoë", "horse_id": id, "easier": true, "faults": 0, "time": 30.0}, 3))
		check(on.horse_id == id and on.horse == Challenge.horse_name(id) and on.easier, "the horse survives: " + id)
	var first := Challenge.read("WzEsMSwiRGFuYSIsMCwzMzQyLFtdXQ")
	check(first.name == "Dana" and first.horse_id == &"bramble" and first.version == 1, "the first links still open")

	for bad: Variant in ["", "x", "????", "AAAA", token.substr(0, 20), "A".repeat(5000)]:
		check(Challenge.read(bad).is_empty(), "nonsense is refused: " + str(bad).substr(0, 20))
	for row: Variant in [{}, [1, 1, "a", 0, 3000], [2, 1, "a", 0, 3000, []], [1, 1, 5, 0, 3000, []],
			[1, 1, "a", -4, 3000, []], [1, 1, "a", 0, 1, []], [1, 1, "a", 0, 9e9, []], [1, 1, "a", 0, 3000, ["x"]],
			[1, 1, "a", 0, 3000, [2000, 1000]], [1, 1, "a", 0, 3000, [4000]], [1, "1", "a", 0, 3000, []],
			[1, 1, "a", 0, 3000, [], "comet", 0], [2, 1, "a", 0, 3000, [], "atlas", 0], [2, 1, "a", 0, 3000, [], 7, 0],
			[2, 1, "a", 0, 3000, [], "comet", "1"], [2, 1, "a", 0, 3000, [], "[b]x", 0]]:
		var forged := Marshalls.utf8_to_base64(JSON.stringify(row)).replace("+", "-").replace("/", "_").rstrip("=")
		check(Challenge.read(forged).is_empty(), "forged: " + JSON.stringify(row))
	check(Challenge.clean_name("  <b>[url=x]Dana[/url]\n") == "burlxDanaurl", "no markup in a name: " + Challenge.clean_name("  <b>[url=x]Dana[/url]\n"))
	check(Challenge.clean_name("A".repeat(50)).length() == Challenge.NAME_LENGTH, "names are cut")
	check(not Challenge.write({"name": "x", "faults": 0, "time": 30.0}, 1).is_empty(), "splits are optional")
	# A class on somebody else's horse leaves your own record alone.
	var Career := load("res://ui/career.gd")
	Career.save_path = "user://ui_test_career.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.save_path))
	var Jumpoff := load("res://ui/jumpoff.gd")
	var Catch := load("res://ui/catch_ride.gd")
	var won := {"faults": 0, "time": 1.0, "clear": true, "eliminated": false, "splits": []}
	for id: StringName in Catch.HORSES:
		Catch.id = id
		var order: Array = Jumpoff.draw()
		var you: Dictionary = order[Jumpoff.place_of_you(order)]
		check(you.horse_id == id and you.horse == Catch.HORSES[id].name, "you are drawn on %s" % id)
		Jumpoff.record(won, order)
		check(Jumpoff.best() == 1.0, "%s has a best time" % id)
		Jumpoff.guest = Challenge.read(Challenge.write({"name": "Dana", "horse_id": id, "faults": 0, "time": 30.0}, 3))
		check(Jumpoff.draw().any(func(e: Dictionary) -> bool: return e.has("guest")), "a guest on %s is in your class" % id)
	Catch.id = &""
	check(not Jumpoff.draw().any(func(e: Dictionary) -> bool: return e.has("guest")), "and not when you ride Bramble")
	Jumpoff.guest = {}
	check(Jumpoff.best() == 0.0 and Jumpoff.level() == 0 and Jumpoff.run() == 0, "Bramble's record is untouched")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.save_path))
	await _switch_in_the_middle(Career, Jumpoff)
	print("ui: %s" % ("ok" if _failed == 0 else "%d failed" % _failed))
	quit(1 if _failed else 0)


## Easier riding switched in the pause menu counts from the next go. A round is kept as it was ridden.
func _switch_in_the_middle(Career: GDScript, Jumpoff: GDScript) -> void:
	var RidingHelp := load("res://ui/riding_help.gd")
	var settings := ConfigFile.new()
	settings.load(RidingHelp.SAVE_PATH)
	var before: bool = RidingHelp.easier()
	var won := {"faults": 0, "time": 30.0, "clear": true, "eliminated": false, "splits": []}
	for easier: bool in [true, false]:
		settings.set_value("riding", "easier", easier)
		settings.save(RidingHelp.SAVE_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.save_path))
		var menu: Node = load("res://ui/main_menu.tscn").instantiate()
		root.add_child(menu)
		await _settle()
		menu.show_jumpoff()
		await _settle()
		menu.start_round()
		await _settle()
		var how := "easier" if easier else "full"
		check((menu._horse.body == null) == easier, "she is ridden with %s riding" % how)
		var button: Button = RidingHelp.easier_button()
		button.pressed.emit()
		button.free()
		Jumpoff.record(won, menu._order)
		var kept := ConfigFile.new()
		kept.load(Career.save_path)
		var keys := Array(kept.get_section_keys("jumpoff")).filter(func(k: String) -> bool: return k.begins_with("best"))
		check(keys.size() == 1 and keys[0].ends_with("_easier") == easier, "a round with %s riding is kept as one: %s" % [how, keys])
		menu._again()
		await _settle()
		check((menu._horse.body == null) != easier, "and the switch counts from the next go")
		menu.free()
	settings.set_value("riding", "easier", before)
	settings.save(RidingHelp.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.save_path))


func _settle() -> void:
	for i in 5:
		await process_frame


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)
