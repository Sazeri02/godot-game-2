## The riding school's lessons, section 8 of the design: one idea at a time, on
## small fences. Every lesson is ridden eastwards along the near side of the ring.
extends RefCounted

const LINE_Z := 12.0

## `spawn_x` sets where the horse arrives in its stride. `flags` are pairs to ride
## through, as (x, z). The last lesson is a small round, judged.
const LESSONS: Array[Dictionary] = [
	{"name": "First jump", "spawn_x": -26.0, "fences": [[0.0, 0.6]],
		"keys": "Press Space when the chalk goes white.", "touch": "Tap Jump when the chalk goes white."},
	{"name": "Steer", "spawn_x": -34.0, "fences": [[22.0, 0.6]], "flags": [[-18.0, 9.0], [-5.0, 15.0], [8.0, 11.0]],
		"keys": "A and D to steer. Ride between the flags.", "touch": "Drag left and right to steer."},
	{"name": "Lengthen", "spawn_x": -28.0, "fences": [[6.0, 0.8]],
		"keys": "Hold W to lengthen. Put a bar in the box.", "touch": "Slide up. Put a bar in the box."},
	{"name": "Shorten", "spawn_x": -25.0, "fences": [[6.0, 0.8]],
		"keys": "Hold S to wait.", "touch": "Slide down to wait."},
	{"name": "A line", "spawn_x": -35.0, "fences": [[-6.0, 0.9], [12.0, 0.9]],
		"keys": "Two fences, four strides apart. Hold your rhythm.", "touch": "Two fences. Hold your rhythm between them."},
]
const ROUND_NAME := "First round"
## The round's four fences: x, z, heading, height.
const ROUND := [[-10.0, 12.0, -90.0, 0.7], [8.0, 12.0, -90.0, 0.8], [8.0, -12.0, 90.0, 0.8], [-10.0, -12.0, 90.0, 0.8]]


static func lesson(index: int) -> CourseData:
	var data: Dictionary = LESSONS[index]
	var rows := []
	for i in data.fences.size():
		rows.append([i + 1, "", "vertical", data.fences[i][0], LINE_Z, -90.0, data.fences[i][1], 0.0])
	# The gates are not used in a lesson and the school hides them; they stand on
	# the lesson's line so that its track runs along it.
	return CourseData.from_dict({"id": "school-%d" % (index + 1), "title": "Riding school", "fences": rows,
		"start": [data.spawn_x + 5.0, LINE_Z, -90.0], "finish": [data.fences[-1][0] + 12.0, LINE_Z, -90.0],
		"spawn": [data.spawn_x, LINE_Z, -90.0]})


static func round_course() -> CourseData:
	var rows := []
	for i in ROUND.size():
		var f: Array = ROUND[i]
		rows.append([i + 1, "", "vertical", f[0], f[1], f[2], f[3], 0.0])
	return CourseData.from_dict({"id": "school-round", "title": "Riding school · First round", "fences": rows,
		"start": [-22.0, 12.0, -90.0], "finish": [-22.0, -12.0, 90.0], "spawn": [-33.0, 12.0, -90.0]})
