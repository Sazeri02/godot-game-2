## The jump-off on Bramble: one short course in a small ring, and one rider to
## beat. Beat them and the next is quicker.
extends RefCounted

const Career := preload("res://ui/career.gd")
const COURSE_PATH := "res://levels/courses/jumpoff.json"
## First guesses from the test riders (careful about 50 s, very good about 40 s),
## until the rival has been ridden.
const RIVALS := [
	{"name": "Liz Pring", "horse": "Old Sergeant", "time": 52.6},
	{"name": "Gary Mudge", "horse": "Dolly Mixture", "time": 48.3},
	{"name": "Jess Tuckwell", "horse": "Mudlark", "time": 44.1},
]


static func course() -> CourseData:
	return CourseData.from_dict(JSON.parse_string(FileAccess.get_file_as_string(COURSE_PATH)))


static func beaten() -> int:
	return int(Career._load().get_value("jumpoff", "beaten", 0))


## Who leads as the rider goes in. The last of them stays the one to beat.
static func rival() -> Dictionary:
	return RIVALS[mini(beaten(), RIVALS.size() - 1)]


## Your quickest clear round, or 0.
static func best() -> float:
	return float(Career._load().get_value("jumpoff", "best", 0.0))


static func won(result: Dictionary, against: Dictionary) -> bool:
	return not result.get("eliminated", false) and result.faults == 0 and result.time < against.time


static func record(result: Dictionary, against: Dictionary) -> void:
	var file := Career._load()
	if won(result, against) and against == rival():
		file.set_value("jumpoff", "beaten", beaten() + 1)
	if result.get("clear", false) and (best() == 0.0 or result.time < best()):
		file.set_value("jumpoff", "best", result.time)
	file.save(Career.save_path)


## The round in a steward's words: a headline and what decided it.
static func verdict(result: Dictionary, against: Dictionary, last_down: bool) -> Array[String]:
	var surname: String = against.name.get_slice(" ", 1)
	if result.get("eliminated", false):
		return ["Eliminated", "%s keeps the lead." % surname]
	var gap: float = result.time - against.time
	if result.faults > 0:
		var where := "At the wall, last fence. " if last_down else ""
		return ["%d faults" % result.faults, "%s%s keeps the lead." % [where, surname]]
	if gap < 0.0:
		return ["You win", "Clear in %s. %.2f inside %s." % [UIKit.clock(result.time), -gap, surname]]
	return ["Second", "Clear, but %.2f slower than %s." % [gap, surname]]
