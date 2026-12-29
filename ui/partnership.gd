## One horse and three courses built around her. How she behaves and what she
## remembers is gameplay's Bond; this holds the courses and which are done.
extends RefCounted

const Career := preload("res://ui/career.gd")
const COURSES_PATH := "res://levels/courses/partnership.json"

static var _rows: Array = []


static func rows() -> Array:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(COURSES_PATH))
	return _rows


static func course(index: int) -> CourseData:
	return CourseData.from_dict(rows()[index])


## The question a course asks and its trick, by course id.
static func about(id: String) -> Dictionary:
	for row: Dictionary in rows():
		if row.id == id:
			return row
	return {}


## The opening ride: a small fence, half a circle, then the painted wall.
static func first_day() -> CourseData:
	return CourseData.from_dict({"id": "first-day", "title": "First day", "fences": [
			[1, "", "vertical", 6.0, -13.0, -90.0, 0.5, 0.0],
			[2, "", "wall", -5.0, 13.0, 90.0, 0.8, 0.0, "wall", 0.75]],
		"start": [-26.0, -13.0, -90.0], "finish": [-24.0, 13.0, 90.0], "spawn": [-33.0, -13.0, -90.0]})


static func opening_done() -> bool:
	return Career._load().get_value("opening", "done", false)


static func finish_opening() -> void:
	var file := Career._load()
	file.set_value("opening", "done", true)
	file.save(Career.save_path)


## A first meeting: she does not know this rider yet.
static func meet() -> void:
	HorseWays.none()
	var script := bond()
	if not script:
		return
	for method: Dictionary in script.get_script_method_list():
		if method.name == "meet":
			script.call("meet", HorseRoster.BRAMBLE, 0.0)
			return
	script.call("ride_with", HorseRoster.BRAMBLE)


static func done(id: String) -> bool:
	return Career._load().get_value("trio", id, false)


static func finish(id: String) -> void:
	var file := Career._load()
	file.set_value("trio", id, true)
	file.save(Career.save_path)


## Gameplay's Bond, or null until it is in the game.
static func bond() -> Script:
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if entry["class"] == &"Bond":
			return load(entry.path)
	return null


## Call before a horse is spawned: hers for these courses, nobody's otherwise.
static func saddle_up(with_her: bool, venue := "ashbourne") -> void:
	HorseWays.none()
	var script := bond()
	if not script:
		return
	if with_her:
		var args: Array = [HorseRoster.BRAMBLE]
		# A night crowd and floodlights wind her up before she starts.
		for method: Dictionary in script.get_script_method_list():
			if method.name == "ride_with" and method.args.size() > 1:
				args.append(0.3 if venue == "floodlit" else 0.0)
		script.callv("ride_with", args)
	else:
		script.call("ride_alone")


## The moments that changed her mind most in the round just ridden, in the order
## they happened.
static func story() -> Array[String]:
	var script := bond()
	var current: Object = script.get("current") if script else null
	return moments(current.get("story")) if current else [] as Array[String]


static func moments(all: Array, most := 3) -> Array[String]:
	var largest := all.duplicate()
	largest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(a.change) > absf(b.change))
	largest = largest.slice(0, most)
	var out: Array[String] = []
	for moment: Dictionary in all:
		if moment in largest:
			out.append(str(moment.words))
	return out
