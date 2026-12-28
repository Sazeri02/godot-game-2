## Writes levels/courses/daily.json: 53 courses for each weekday, each one ridden
## clear by the automatic rider before it is kept. The work can be split:
##   godot --headless --fixed-fps 60 --path . --script res://levels/tools/generate_daily.gd -- 0 3 /tmp/daily0.json
##   godot --headless --path . --script res://levels/tools/generate_daily.gd -- merge /tmp/daily0.json ...
## A part that is stopped carries on from what its file already holds. Delete the
## files after a change to the riding, or old courses are kept unchecked.
extends "res://levels/tools/check_courses.gd"

const Gen := preload("res://levels/tools/generate_courses.gd")
const Daily := preload("res://ui/daily.gd")
## Monday first: show level and obstacle count. Height rises 0.05 m a day.
const LEVELS := [2, 2, 3, 3, 4, 4, 5]
const OBSTACLES := [8, 9, 9, 10, 10, 11, 11]


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args[0] == "merge":
		_merge(args.slice(1))
		return
	var part := int(args[0])
	var parts := int(args[1])
	var done := _read(args[2])
	for slot in Daily.WEEKS * 7:
		if slot % parts != part or done.has(str(slot)):
			continue
		var weekday := slot % 7
		var height := 1.10 + 0.05 * weekday
		var course: CourseData = null
		var attempt := 0
		while course == null and attempt < 6000:
			attempt += 1
			course = Gen.build(LEVELS[weekday], height, OBSTACLES[weekday], hash("daily %d %d" % [slot, attempt]))
			if course == null:
				continue
			course.id = "daily-%d" % slot
			course.title = "Daily course"
			# Saving rounds the numbers, so ride what players will get.
			course = CourseData.from_dict(JSON.parse_string(JSON.stringify(course.to_dict(), "", false)))
			var result := await ride(course)
			if result.is_empty() or result.eliminated or result.faults > 0:
				course = null
		if course == null:
			print("slot %d failed" % slot)
			continue
		done[str(slot)] = course.to_dict()
		print("slot %d done after %d tries" % [slot, attempt])
		FileAccess.open(args[2], FileAccess.WRITE).store_string(JSON.stringify(done, "", false))
	quit()


func _merge(paths: PackedStringArray) -> void:
	var all := {}
	for path in paths:
		all.merge(_read(path))
	var pool := []
	for slot in Daily.WEEKS * 7:
		if not all.has(str(slot)):
			print("slot %d missing" % slot)
			quit(1)
			return
		pool.append(all[str(slot)])
	FileAccess.open(Daily.POOL_PATH, FileAccess.WRITE).store_string(JSON.stringify(pool, "", false))
	print("%d courses" % pool.size())
	quit()


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(path))
