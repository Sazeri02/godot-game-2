extends SceneTree
## Rides races without drawing them: who wins, how close, how often something happens.
##   godot --headless --path . -s race/tools/ride_race.gd -- [races] [average|good|dozy|none] [push|steady]
const Hands := preload("res://race/tools/hands.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var races := int(args[0]) if args.size() > 0 else 8
	var skill := args[1] if args.size() > 1 else "average"
	var race := Race.new()
	race.set_physics_process(false)
	root.add_child(race)
	await process_frame
	var places := {}
	var near := 0
	var ticks := 0
	var log_of := {}
	for h in race.horses:
		h.visual.set_process(false)
	var count := {}
	var events: Array[float] = []
	var kinds := {}
	race.player.crossed.connect(func(k: StringName, q: float, w: StringName) -> void:
		kinds[k] = kinds.get(k, 0) + 1
		events.append(race.clock))
	race.player.propped.connect(func() -> void: kinds["propped"] = kinds.get("propped", 0) + 1)
	race.player.bumped.connect(func(_o: RaceHorse, _s: float) -> void:
		kinds["bump"] = kinds.get("bump", 0) + 1
		events.append(race.clock))
	race.player.hit_thing.connect(func(w: StringName) -> void:
		kinds["thing"] = kinds.get("thing", 0) + 1
		events.append(race.clock))
	race.placed.connect(func(_p: int) -> void: events.append(race.clock))
	for n in races:
		race.luck = n * 1009 + 5
		race.line_up()
		events.clear()
		var hands := Hands.new(skill, n)
		race.stand_in = hands.ride
		race.start()
		var spread := []
		while not race.over and race.clock < 200.0:
			race._physics_process(1.0 / 60.0)
			ticks += 1
			for h in race.horses.slice(1):
				if absf(h.at.y - race.player.at.y) < 9.0 and absf(h.at.x - race.player.at.x) < 9.0:
					near += 1
					break
			if int(race.clock * 60) % 600 == 0:
				spread.append("%d" % race.place)
		var end := race.clock
		var gaps := 0.0
		var before := 0.0
		for e in events:
			gaps = maxf(gaps, e - before)
			before = e
		var loose := race.rivals.filter(func(r: RaceRival) -> bool: return r.horse.loose).map(func(r: RaceRival) -> String: return r.who)
		var by := race.horses.slice(1).map(func(h: RaceHorse) -> String: return "%+.0f" % (h.at.y - race.player.at.y))
		print("race %d: place %d in %.1f s  wind %.2f  places %s  events %d longest quiet %.1f  loose %s  others %s" % [n, race.place, end, race.player.flow, ",".join(spread), events.size(), gaps, loose, by])
		places[race.place] = places.get(race.place, 0) + 1
	print("company within 12 m: %.0f%%" % (100.0 * near / maxf(ticks, 1)))
	print(skill, " places ", places, " fences ", kinds)
	quit()
