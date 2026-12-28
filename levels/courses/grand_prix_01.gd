## Course data for the first grand prix round. Positions are metres on the arena
## floor, `heading` is the direction of travel in degrees (0 = -Z, 90 = -X).
extends RefCounted

const NAME := "Grand Prix of Ashbourne"
## Speed used to derive the time allowed.
const SPEED_M_PER_MIN := 375.0

const START := {"position": Vector3(-28, 0, 18), "heading": -90.0}
const FINISH := {"position": Vector3(14, 0, 0), "heading": -90.0}
const SPAWN := {"position": Vector3(-34, 0, 18), "heading": -90.0}

const FENCES: Array[Dictionary] = [
	{"number": 1, "type": "vertical", "position": Vector3(-8, 0, 18), "heading": -90.0, "height": 1.30, "spread": 0.0},
	{"number": 2, "type": "oxer", "position": Vector3(16, 0, 16), "heading": -90.0, "height": 1.35, "spread": 1.35},
	{"number": 3, "type": "vertical", "position": Vector3(28, 0, -3), "heading": 0.0, "height": 1.40, "spread": 0.0},
	{"number": 4, "type": "oxer", "position": Vector3(9, 0, -18), "heading": 90.0, "height": 1.40, "spread": 1.45},
	{"number": 5, "type": "vertical", "position": Vector3(-10.5, 0, -18), "heading": 90.0, "height": 1.45, "spread": 0.0},
	{"number": 6, "type": "triple", "position": Vector3(-10, 0, 0), "heading": -90.0, "height": 1.45, "spread": 1.80},
]


static func length_m() -> float:
	var points: Array[Vector3] = [START.position]
	for f in FENCES:
		points.append(f.position)
	points.append(FINISH.position)
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	# Riders cannot turn on a point, so allow for the arcs.
	return total * 1.15


static func time_allowed_s() -> int:
	return ceili(length_m() / SPEED_M_PER_MIN * 60.0)
