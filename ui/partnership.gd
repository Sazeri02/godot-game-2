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
static func saddle_up(with_her: bool) -> void:
	var script := bond()
	if not script:
		return
	if with_her:
		script.call("ride_with", HorseRoster.BRAMBLE)
	else:
		script.call("ride_alone")


## What happened between horse and rider in the round just ridden, as sentences.
static func story() -> Array[String]:
	var out: Array[String] = []
	var script := bond()
	var current: Object = script.get("current") if script else null
	if current:
		for moment: Dictionary in current.get("story"):
			out.append(str(moment.words))
	return out
