class_name ReplayShots
extends RefCounted
## Picks TV cameras for a recorded round: one long lens per jump, a high camera in between.

class Shot:
	var from: int
	var to: int
	var place: Vector3
	var framing: float  ## metres of arena from the bottom to the top of the picture
	var kind: int


## Where a jump camera may stand: metres ahead of the fence, to its side, and up. From in front it
## has to be nearly in line and higher than the rails, or the wings hide the horse.
const PLACES: Array[Vector3] = [
	Vector3(1.0, 11.0, 1.3), Vector3(17.0, 3.0, 2.7), Vector3(12.0, 10.0, 2.0), Vector3(-6.0, 11.0, 2.0),
	Vector3(8.0, 13.0, 3.0),
]
const BEFORE := 95  ## ticks of canter before a takeoff
const AFTER := 42  ## ticks after the landing
const SHORTEST := 75
const JUMP_FRAMING := 4.4
const WIDE_FRAMING := 7.0
const ROOM_AROUND := 7.0  ## how far outside the outermost fences a camera may stand
const CLEAR_OF_FENCE := 3.5


## fences: the ground position of each fence in the arena.
static func plan(ride: RideRecording, start: int, fences: Array[Vector3]) -> Array[Shot]:
	var shots: Array[Shot] = []
	var last := ride.ticks() - 1
	for jump in jumps(ride):
		if jump.x < start:
			continue
		var from := maxi(jump.x - BEFORE, start)
		var to := mini(jump.y + AFTER, last)
		var before: Shot = shots[-1] if not shots.is_empty() else null
		if before != null and jump.x - before.to < BEFORE / 2:
			before.to = to  # A double is one picture.
			continue
		var shot := Shot.new()
		shot.from = maxi(from, before.to if before != null else start)
		shot.to = to
		shot.framing = JUMP_FRAMING
		_place_at_jump(shot, ride, jump, fences, before)
		var gap := shot.from - (before.to if before != null else start)
		if gap > SHORTEST:
			shots.append(_wide(ride, shot.from - gap, shot.from, fences))
		else:
			shot.from -= gap
		shots.append(shot)
	var end := shots[-1].to if not shots.is_empty() else start
	if last - end > SHORTEST or shots.is_empty():
		shots.append(_wide(ride, end, last, fences))
	else:
		shots[-1].to = last
	return shots


## Takeoff and landing tick of every jump.
static func jumps(ride: RideRecording) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for event in ride.events:
		if event[1] == &"took_off":
			out.append(Vector2i(event[0], event[0] + 40))
		elif event[1] == &"landed" and not out.is_empty():
			out[-1].y = event[0]
	return out


static func _place_at_jump(shot: Shot, ride: RideRecording, jump: Vector2i, fences: Array[Vector3],
		before: Shot) -> void:
	var middle := ride.position((jump.x + jump.y) / 2)
	middle.y = 0.0
	var ahead := -ride.transform(jump.x).basis.z
	var side := ahead.cross(Vector3.UP)
	var best := INF
	for kind in PLACES.size():
		for hand: float in [1.0, -1.0]:
			var at := middle + ahead * PLACES[kind].x + side * PLACES[kind].y * hand + Vector3.UP * PLACES[kind].z
			var cost := _cost(at, ride, shot.from, shot.to, middle, fences)
			if before != null:
				cost += 3.0 if before.kind == kind else 0.0
				cost += 2.0 if before.place.distance_to(at) < 8.0 else 0.0
			if cost < best:
				best = cost
				shot.place = at
				shot.kind = kind


## How bad a place is: outside the ring, on top of a fence, in the horse's way or looking through one.
static func _cost(at: Vector3, ride: RideRecording, from: int, to: int, subject: Vector3,
		fences: Array[Vector3]) -> float:
	var cost := 0.0
	if not _ring(fences).has_point(Vector2(at.x, at.z)):
		cost += 50.0
	var eye := Vector2(at.x, at.z)
	for tick in range(from, to, 15):
		var horse := ride.position(tick)
		var there := Vector2(horse.x, horse.z)
		if eye.distance_to(there) < 4.5:
			cost += 20.0
		for fence in fences:
			var spot := Vector2(fence.x, fence.z)
			if fence.distance_to(subject) > 3.0 \
					and Geometry2D.get_closest_point_to_segment(spot, eye, there).distance_to(spot) < 2.2:
				cost += 1.0
	for fence in fences:
		if fence.distance_to(Vector3(at.x, fence.y, at.z)) < CLEAR_OF_FENCE:
			cost += 30.0
	return cost


## From a crane at the edge of the ring, near enough and with the horse coming toward it.
static func _wide(ride: RideRecording, from: int, to: int, fences: Array[Vector3]) -> Shot:
	var shot := Shot.new()
	shot.from = from
	shot.to = to
	shot.framing = WIDE_FRAMING
	shot.kind = -1
	var ring := _ring(fences)
	var middle := ride.transform((from + to) / 2)
	var there := Vector2(middle.origin.x, middle.origin.z)
	var heading := Vector2(-middle.basis.z.x, -middle.basis.z.z)
	var best := INF
	for corner: Vector2 in [Vector2(0.5, 1), Vector2(1, 0.7), Vector2(0, 0.7), Vector2(0.5, 0)]:
		var spot := ring.position + ring.size * corner
		var cost := absf(spot.distance_to(there) - 24.0) / 8.0 - 2.0 * heading.dot((spot - there).normalized())
		if cost < best:
			best = cost
			shot.place = Vector3(spot.x, 6.5, spot.y)
	return shot


static func _ring(fences: Array[Vector3]) -> Rect2:
	if fences.is_empty():
		return Rect2(-1000, -1000, 2000, 2000)
	var ring := Rect2(fences[0].x, fences[0].z, 0, 0)
	for fence in fences:
		ring = ring.expand(Vector2(fence.x, fence.z))
	return ring.grow(ROOM_AROUND)
