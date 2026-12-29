## The jump-off on Bramble: one short course in a small ring, and one rider to
## beat. Beat them and the next is quicker.
extends RefCounted

const Career := preload("res://ui/career.gd")
const COURSE_PATH := "res://levels/courses/jumpoff.json"
## From three clear rounds by the riding test riders on this course. `splits` is
## the clock at each element, 1 to 9 with 7A and 7B, then the finish. Ride them
## again if a fence moves.
const RIVALS := [
	{"name": "Liz Pring", "horse": "Old Sergeant", "time": 36.13,
		"splits": [1.38, 3.60, 8.45, 14.08, 17.17, 21.45, 25.00, 26.10, 30.17, 35.43, 36.13]},
	{"name": "Gary Mudge", "horse": "Dolly Mixture", "time": 33.37,
		"splits": [1.28, 2.83, 6.95, 12.32, 15.47, 19.75, 23.33, 24.55, 28.10, 32.77, 33.37]},
	{"name": "Jess Tuckwell", "horse": "Mudlark", "time": 31.08,
		"splits": [1.32, 3.40, 6.83, 11.78, 14.75, 18.25, 21.58, 22.67, 26.07, 30.62, 31.08]},
]
## The gap is given twice, after these fences: one to settle by, one before the wall.
const CHECKS := [4, 8]


## Obstacle number to the rival's clock there, for the fences where the gap is shown.
static func checks(against: Dictionary) -> Dictionary:
	var course_now := course()
	var out := {}
	for i in course_now.fences.size():
		if course_now.fences[i].number in CHECKS:
			out[course_now.fences[i].number] = against.splits[i]
	return out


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
