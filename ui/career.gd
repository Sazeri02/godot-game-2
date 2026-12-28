## The career: its courses, what has been earned and what is open. Progress is
## saved on the device after every round.
extends RefCounted

const COURSES_PATH := "res://levels/courses/career.json"
const SAVE_PATH := "user://progress.cfg"
const PER_SHOW := 4
## Stars needed in a show to open the next one.
const SHOW_GATE := 6
## Content ids anyone may ride. One table decides access; nothing else checks it.
## Everything is open in the browser build.
const ACCESS := {"show1": true, "show2": true, "show3": true, "show4": true, "show5": true, "show6": true}

## Horses and the course whose opening brings each one.
const HORSE_JOINS := {&"juniper": 0, &"comet": 8, &"bramble": 12, &"atlas": 20}
## Obstacles left out of a jump-off: these two, except where the automatic rider
## could not get round without them (levels/tools/check_courses.gd).
const DROPPED := [3, 6]
const DROPPED_IN := {"show3-4": [2, 5], "show5-4": [4, 8], "show6-4": [2, 6]}

static var save_path := SAVE_PATH
static var _courses: Array[CourseData] = []


static func courses() -> Array[CourseData]:
	if _courses.is_empty():
		for row: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(COURSES_PATH)):
			_courses.append(CourseData.from_dict(row))
	return _courses


static func index_of(id: String) -> int:
	for i in courses().size():
		if courses()[i].id == id:
			return i
	return -1


static func stars(id: String) -> int:
	return int(_load().get_value("stars", id, 0))


static func total_stars() -> int:
	var total := 0
	for course in courses():
		total += stars(course.id)
	return total


static func show_stars(show: int) -> int:
	var total := 0
	for c in PER_SHOW:
		total += stars(courses()[show * PER_SHOW + c].id)
	return total


## One star opens the next course; six in a show open the next show.
static func is_open(index: int) -> bool:
	if not ACCESS.get(courses()[index].id.get_slice("-", 0), false):
		return false
	if index == 0:
		return true
	if index % PER_SHOW == 0:
		return show_stars(index / PER_SHOW - 1) >= SHOW_GATE
	return stars(courses()[index - 1].id) > 0


## The first open class with no star yet, or null when there is none.
static func next_course() -> CourseData:
	for i in courses().size():
		if is_open(i) and stars(courses()[i].id) == 0:
			return courses()[i]
	return null


## 1 for finishing on 8 faults or fewer, 2 for a clear, 3 for a clear within
## 92% of the time allowed.
static func stars_for(result: Dictionary, time_allowed: float) -> int:
	if result.get("eliminated", false):
		return 0
	var faults: int = result.get("faults", 0)
	if faults > 8:
		return 0
	if faults > 0:
		return 1
	return 3 if result.get("time", INF) <= time_allowed * 0.92 else 2


## The fourth class of every show but the first.
static func has_jump_off(id: String) -> bool:
	var index := index_of(id)
	return index >= PER_SHOW and index % PER_SHOW == PER_SHOW - 1


static func dropped(id: String) -> Array:
	return DROPPED_IN.get(id, DROPPED)


static func horses() -> Array:
	return HORSE_JOINS.keys().filter(func(h: StringName) -> bool: return is_open(HORSE_JOINS[h]))


static func horse() -> StringName:
	var chosen := StringName(_load().get_value("yard", "horse", "juniper"))
	return chosen if chosen in horses() else &"juniper"


static func next_horse() -> void:
	var owned := horses()
	var file := _load()
	file.set_value("yard", "horse", String(owned[(owned.find(horse()) + 1) % owned.size()]))
	file.save(save_path)


## Keeps the best; returns the stars this round was worth.
static func record(id: String, result: Dictionary, time_allowed: float, most := 3) -> int:
	var earned := mini(stars_for(result, time_allowed), most)
	if earned > stars(id):
		var file := _load()
		file.set_value("stars", id, earned)
		file.save(save_path)
	return earned


## The best placing in a class, or 0.
static func best_place(id: String) -> int:
	return int(_load().get_value("places", id, 0))


static func went_clear(id: String) -> bool:
	return _load().get_value("clears", id, false)


## For the rosette wall: `standings` as the leaderboard shows them.
static func record_rosettes(id: String, standings: Array, clear: bool) -> void:
	var file := _load()
	for i in standings.size():
		var best := best_place(id)
		if standings[i].you and not standings[i].eliminated and (best == 0 or i + 1 < best):
			file.set_value("places", id, i + 1)
	if clear:
		file.set_value("clears", id, true)
	file.save(save_path)


## Keeps the best round of a class; true when it beats an earlier one.
static func record_best(id: String, result: Dictionary) -> bool:
	if result.get("eliminated", false):
		return false
	var file := _load()
	var best: Array = file.get_value("best", id, [])
	var faults: int = result.get("faults", 0)
	var time: float = result.get("time", 0.0)
	if not best.is_empty() and (faults > best[0] or (faults == best[0] and time >= best[1])):
		return false
	file.set_value("best", id, [faults, time])
	file.save(save_path)
	return not best.is_empty()


static func school_done() -> bool:
	return _load().get_value("school", "done", false)


static func finish_school() -> void:
	var file := _load()
	file.set_value("school", "done", true)
	file.save(save_path)


## The nearest thing still to be won, for the result card. Empty once all is open.
static func next_reward() -> String:
	for show in range(1, courses().size() / PER_SHOW):
		var index := show * PER_SHOW
		if is_open(index):
			continue
		var need := SHOW_GATE - show_stars(show - 1)
		if need <= 0:
			return ""
		var reward := "%d %s to open the %s" % [need, "star" if need == 1 else "stars",
			courses()[index].title.get_slice(" · ", 0)]
		var horse: Variant = HORSE_JOINS.find_key(index)
		if horse != null:
			reward += " and meet %s" % HorseRoster.ABOUT[horse].name
		return reward
	return ""


static func _load() -> ConfigFile:
	var file := ConfigFile.new()
	file.load(save_path)
	return file
