## Writes levels/courses/career.json. Each course is drawn from a seed, so a run
## gives the same courses again.
##   godot --headless --path . --script res://levels/tools/generate_courses.gd
extends SceneTree

const Dubins := preload("res://levels/courses/dubins.gd")
const HALF := Vector2(37.0, 27.0)

## Heights and obstacle counts from the design, section 9.
const SHOWS := [
	[[1.00, 1.00, 1.05, 1.10], [6, 7, 7, 8]],
	[[1.10, 1.15, 1.15, 1.20], [8, 8, 9, 9]],
	[[1.20, 1.25, 1.25, 1.30], [9, 9, 10, 10]],
	[[1.30, 1.35, 1.35, 1.40], [10, 10, 11, 11]],
	[[1.40, 1.45, 1.45, 1.50], [11, 11, 12, 12]],
	[[1.50, 1.50, 1.55, 1.60], [12, 12, 12, 13]],
]
const SHOW_NAMES := ["Cobbold Park April Meeting", "Gasworks Lane Evenings", "Nettleford and District",
	"Sallow Bridge Show", "The Ostlers' Cup", "Cobbold Park Championship"]
## Courses the automatic rider could not clear are drawn again.
const REDRAW := {"show1-4": 2, "show4-1": 1, "show4-3": 1}
const CLASS_NAMES := [
	["Members' Warm-up", "Tuckwell Feeds Stakes", "Newcomers", "April Cup"],
	["Unaffiliated Open", "Loveridge Saddlery Stakes", "Brewery Speed", "Lamplighters' Trophy"],
	["Foxhunter First Round", "Pring & Daughters Open", "Young Farmers", "Nettleford Gold Cup"],
	["Novice Championship Qualifier", "Mill Field Stakes", "Mrs Hartley's Salver", "Sallow Bridge Derby Trial"],
	["Autumn Qualifier", "Mudge Horseboxes Stakes", "Ladies' Open", "Ostlers' Cup"],
	["Amateur Final", "Grandstand Stakes", "The President's Challenge", "Cobbold Gold Cup"],
]


## How far failed attempts got, for tuning.
static var stuck := {}


func _initialize() -> void:
	var courses := []
	for show in SHOWS.size():
		for c in 4:
			var course: CourseData = null
			var attempt := 0
			while course == null and attempt < 3000:
				attempt += 1
				course = build(show + 1, SHOWS[show][0][c], SHOWS[show][1][c], hash("career %d %d %d" % [show, c, attempt + 10000 * REDRAW.get("show%d-%d" % [show + 1, c + 1], 0)]))
			if course == null:
				print("show%d-%d failed %s" % [show + 1, c + 1, stuck])
				continue
			course.id = "show%d-%d" % [show + 1, c + 1]
			course.title = "%s · %s" % [SHOW_NAMES[show], CLASS_NAMES[show][c]]
			course.venue = "ashbourne" if show % 2 == 0 else "floodlit"
			courses.append(course.to_dict())
			print("%s: %d obstacles, %d tries" % [course.id, course.obstacle_count(), attempt])
	var file := FileAccess.open("res://levels/courses/career.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(courses, "", false))
	quit()


## `level` is the show, 1 to 6: it decides which kinds of fence and line appear.
static func build(level: int, height: float, obstacles: int, seed_value: int) -> CourseData:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var fences: Array = []
	var line: Array[Vector3] = []
	var at := Vector3(rng.randf_range(-22, -6), 0, rng.randf_range(10, 20) * (1 if rng.randf() < 0.5 else -1))
	var heading: float = [-90.0, 90.0][rng.randi() % 2]
	if heading > 0:
		at.x = -at.x
	var first := _fence(level, height, 1, at, heading, rng, true)
	var start := {"position": at - _ahead(heading) * 12.0, "heading": heading}
	var spawn := {"position": at - _ahead(heading) * 22.0, "heading": heading}
	if not _inside(spawn.position, Vector2(38.5, 28.5)):
		return null
	fences.append(first)
	for step in 6:
		line.append(start.position.lerp(at, step / 6.0))
	var number := 1
	var lines := 0
	# Where to go back to when the arena fills into a corner.
	var history: Array = []
	var retreats := 60
	while number < obstacles:
		var placed := false
		for attempt in 250:
			var last: Dictionary = fences[-1]
			var related := level >= 2 and lines < level / 2 + 1 and attempt < 60 and rng.randf() < 0.5
			var next: Dictionary
			var piece: PackedVector3Array
			var out: Vector3 = last.position + _ahead(last.heading) * (CourseData.LANDING + last.spread)
			if related:
				var strides := rng.randi_range(4, 6) if level < 3 else rng.randi_range(3, 6)
				var gap: float = 3.6 * (strides + 1) + last.spread
				if level >= 4:
					gap += rng.randf_range(-0.8, 0.8)
				next = _fence(level, height, number + 1, last.position + _ahead(last.heading) * gap, last.heading, rng)
				piece = _straight(last.position, next.position)
			else:
				var spot := Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-21, 21))
				var facing := rng.randi_range(0, 7) * 45.0 - 135.0
				next = _fence(level, height, number + 1, spot, facing, rng)
				if spot.distance_to(last.position) < 16.0:
					continue
				var into: Vector3 = spot - _ahead(facing) * CourseData.APPROACH
				var turn := Dubins.path(out, last.heading, into, facing, CourseData.TURN_RADIUS)
				piece = _straight(last.position, out)
				piece.append_array(turn)
				piece.append_array(_straight(into, spot))
				# No long loops to get back on line.
				if turn.size() > spot.distance_to(last.position) + 45.0:
					continue

			var exit: Vector3 = next.position + _ahead(next.heading) * (CourseData.LANDING + next.spread)
			if not _inside(exit) or not _inside(next.position, Vector2(32, 23)) or not _clear(next, piece, fences, line):
				continue
			# Crossing your own track between fences counts as a disobedience.
			if not related and _crosses_itself(piece):
				continue
			history.append([fences.size(), line.size(), number, lines, last.element])
			fences.append(next)
			line.append_array(piece)
			number += 1
			lines += 1 if related else 0
			# A double from show 3: the second part one stride on.
			if level >= 3 and not related and rng.randf() < 0.18:
				var second := next.duplicate()
				second.type = "vertical"
				second.spread = 0.0
				second.position = next.position + _ahead(next.heading) * (7.2 + next.spread)
				var after: Vector3 = second.position + _ahead(next.heading) * CourseData.LANDING
				if _inside(after) and _clear(second, _straight(next.position, second.position), fences.slice(0, -1), line):
					next.element = "A"
					second.element = "B"
					fences.append(second)
					line.append_array(_straight(next.position, second.position))
			placed = true
			break
		if not placed:
			retreats -= 1
			if retreats < 0 or history.is_empty():
				stuck[number] = stuck.get(number, 0) + 1
				return null
			# Take back one or two fences and try another way.
			var back: Array = history.pop_back()
			if rng.randf() < 0.5 and not history.is_empty():
				back = history.pop_back()
			fences.resize(back[0])
			line.resize(back[1])
			number = back[2]
			lines = back[3]
	var end: Dictionary = fences[-1]
	var finish := {"position": end.position + _ahead(end.heading) * (12.0 + end.spread), "heading": end.heading}
	if not _inside(finish.position, Vector2(38, 28)):
		return null
	for f: Dictionary in fences:
		if f.position.distance_to(finish.position) < 8.0 or f.position.distance_to(start.position) < 8.0:
			return null
	var course := CourseData.new()
	course.id = "new"
	course.fences = fences
	course.start = start
	course.finish = finish
	course.spawn = spawn
	return course


static func _fence(level: int, height: float, number: int, at: Vector3, heading: float,
		rng: RandomNumberGenerator, first := false) -> Dictionary:
	var types := ["vertical"]
	if level >= 2:
		types.append_array(["oxer", "vertical", "oxer"])
	if level >= 3:
		types.append_array(["planks", "wall"])
	if level >= 4:
		types.append("triple")
	var type: String = "vertical" if first else types[rng.randi() % types.size()]
	var h := height - (0.05 if first or rng.randf() < 0.3 else 0.0)
	var spread := 0.0
	if type == "oxer":
		spread = minf(snappedf(h, 0.05), 1.7)
	elif type == "triple":
		spread = 1.7
	return {"number": number, "element": "", "type": type, "position": at, "heading": heading,
		"height": h, "spread": spread}


## The new fence stands clear of the others and of the track so far, and the way
## to it goes round the fences already there.
static func _clear(next: Dictionary, piece: PackedVector3Array, fences: Array, line: Array[Vector3]) -> bool:
	for i in fences.size():
		var other: Dictionary = fences[i]
		var is_last := i == fences.size() - 1
		if next.position.distance_to(other.position) < (6.5 if is_last else 10.0):
			return false
		for point in piece:
			# The last fence is where this piece begins.
			if not is_last and point.distance_to(other.position) < 4.0:
				return false
	var front: Vector3 = next.position
	var side := _ahead(next.heading).cross(Vector3.UP)
	# Leave out the metres that lead up to this piece.
	for i in maxi(line.size() - 14, 0):
		for x: float in [-2.0, 0.0, 2.0]:
			if line[i].distance_to(front + side * x) < 3.0:
				return false
	for point in piece:
		if not _inside(point):
			return false
	return true


static func _crosses_itself(points: PackedVector3Array) -> bool:
	# Every third metre is fine enough to find a loop, and far quicker.
	var flat := PackedVector2Array()
	for i in range(0, points.size(), 3):
		flat.append(Vector2(points[i].x, points[i].z))
	for i in range(1, flat.size()):
		for j in range(1, i - 2):
			if Geometry2D.segment_intersects_segment(flat[i - 1], flat[i], flat[j - 1], flat[j]) != null:
				return true
	return false


static func _ahead(heading: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(heading))


static func _inside(point: Vector3, half := HALF) -> bool:
	return absf(point.x) <= half.x and absf(point.z) <= half.y


static func _straight(from: Vector3, to: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	var count := maxi(1, ceili(from.distance_to(to)))
	for i in count + 1:
		points.append(from.lerp(to, float(i) / count))
	return points
