extends SceneTree
## Rides the race to church without drawing it and holds it to what a race has to be.
const Hands := preload("res://race/tools/hands.gd")

var _bad := 0


func _initialize() -> void:
	var race := Race.new()
	race.set_physics_process(false)
	root.add_child(race)
	await process_frame
	_country(race)
	_fence(race)
	var good := _ride(race, "good", 3)
	var idle := _ride(race, "none", 1)
	_check(good < idle, "riding well beats sitting still (%.1f s against %.1f s)" % [good, idle])
	_line_up(race)
	print("race: %s" % ("all well" if _bad == 0 else "%d failed" % _bad))
	quit(1 if _bad > 0 else 0)


func _check(right: bool, what: String) -> void:
	if not right:
		_bad += 1
		printerr("FAILED: " + what)


func _country(race: Race) -> void:
	for line in RaceCountry.LINES:
		var low := INF
		var open := -RaceCountry.HALF
		for part: Array in line.parts:
			if part[0] - open > 3.0:
				low = 0.0  # a gap to gallop through
			open = part[1]
		for part: Array in line.parts:
			_check(part[1] > part[0], "part at %.0f runs left to right" % line.s)
			low = minf(low, part[3])
		_check(low <= 1.6, "somewhere to go at %.0f that she can jump (%.2f)" % [line.s, low])
	for thing in race.country.things:
		for line in RaceCountry.LINES:
			_check(absf(thing.s - RaceCountry.line_at(line, thing.x)) > 1.5, "nothing stands in the fence at %.0f" % line.s)


## Told at the right moment she clears it; told nothing she still gets over, but loses pace.
func _fence(race: Race) -> void:
	var speeds := []
	for told: bool in [true, false]:
		race.luck = 5
		race.line_up()
		var kinds: Array[StringName] = []
		var hear := func(kind: StringName, _q: float, _w: StringName) -> void: kinds.append(kind)
		race.player.crossed.connect(hear)
		var after := 0.0
		race.stand_in = func(me: RaceHorse) -> void:
			var next := me.ahead()
			me.hold = told and not next.is_empty() and next.gap < 22.0 and next.gap > RaceCountry.TAKE_OFF
		race.start()
		while race.player.at.y < 104.0 and race.clock < 30.0:
			race._physics_process(1.0 / 60.0)
			after = race.player.speed
		race.player.crossed.disconnect(hear)
		_check(kinds.size() == 1 and kinds[0] != &"fell", "over the first fence (%s), told %s" % [kinds, told])
		speeds.append(after)
	_check(speeds[0] > speeds[1] + 1.0, "asking for the jump keeps her pace (%.1f against %.1f)" % speeds)


func _ride(race: Race, skill: String, luck: int) -> float:
	race.luck = 1000 + luck
	race.line_up()
	var hands := Hands.new(skill, luck)
	race.stand_in = hands.ride
	race.start()
	while not race.over and race.clock < 200.0:
		race._physics_process(1.0 / 60.0)
		for horse in race.horses:
			if absf(horse.at.x) > RaceCountry.HALF or not is_finite(horse.at.y):
				_check(false, "%s stays in the field" % race.name_of(horse))
				return 999.0
	var took := race.clock
	_check(took > 75.0 and took < (160.0 if skill == "none" else 115.0), "%s hands get home in a minute or two (%.1f s)" % [skill, took])
	# Everybody has to be standing before the church door.
	for i in 60 * 12:
		race._physics_process(1.0 / 60.0)
	for horse in race.horses:
		_check(horse.at.y < 1333.0, "%s pulls up before the church (%.0f)" % [race.name_of(horse), horse.at.y])
	return took


func _line_up(race: Race) -> void:
	race.line_up()
	_check(race.clock == 0.0 and not race.over and race.home().size() == 6, "a new race starts with six at the flag")
	for rival in race.rivals:
		_check(not rival.horse.loose and not rival.duel, "%s is back in the saddle" % rival.who)
