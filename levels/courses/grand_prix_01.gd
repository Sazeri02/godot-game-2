## First course, from docs/game-design.md section 7. `position` is the centre of
## the front (takeoff side) rail on the arena floor. `heading` is the direction
## of travel in degrees: 0 = north (-Z), -90 = east (+X).
extends RefCounted

const NAME := "Grand Prix of Ashbourne"
## 350 m/min, so a tidy round at working canter can go clear.
const SPEED_M_PER_S := 5.83

const START := {"position": Vector3(-24, 0, 20), "heading": -90.0}
const FINISH := {"position": Vector3(19.4, 0, -17.4), "heading": -45.0}
## Far enough back for a straight approach of more than 20 m to fence 1.
const SPAWN := {"position": Vector3(-36, 0, 20), "heading": -90.0}

const FENCES: Array[Dictionary] = [
	{"number": 1, "element": "", "type": "vertical", "position": Vector3(-14, 0, 20), "heading": -90.0, "height": 1.35, "spread": 0.0},
	{"number": 2, "element": "", "type": "oxer", "position": Vector3(7.6, 0, 20), "heading": -90.0, "height": 1.40, "spread": 1.40},
	{"number": 3, "element": "", "type": "planks", "position": Vector3(28, 0, -2), "heading": 0.0, "height": 1.45, "spread": 0.0},
	{"number": 4, "element": "A", "type": "oxer", "position": Vector3(6, 0, -18), "heading": 90.0, "height": 1.45, "spread": 1.40},
	{"number": 4, "element": "B", "type": "vertical", "position": Vector3(-2.6, 0, -18), "heading": 90.0, "height": 1.50, "spread": 0.0},
	{"number": 5, "element": "", "type": "wall", "position": Vector3(-28, 0, 1), "heading": 180.0, "height": 1.45, "spread": 0.0},
	{"number": 6, "element": "", "type": "oxer", "position": Vector3(-4, 0, 6), "heading": -45.0, "height": 1.50, "spread": 1.50},
	{"number": 7, "element": "", "type": "vertical", "position": Vector3(12.3, 0, -10.3), "heading": -45.0, "height": 1.55, "spread": 0.0},
]


static func direction(heading: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(heading))


## The number of obstacles; a combination counts once.
static func obstacle_count() -> int:
	return FENCES[-1].number


## The line a rider would take, through every fence.
static func track() -> Curve3D:
	var stops: Array = [START]
	stops.append_array(FENCES)
	stops.append(FINISH)
	var curve := Curve3D.new()
	for i in stops.size():
		var here: Vector3 = stops[i].position
		var along := direction(stops[i].heading)
		var before := 0.0 if i == 0 else here.distance_to(stops[i - 1].position) * 0.4
		var after := 0.0 if i == stops.size() - 1 else here.distance_to(stops[i + 1].position) * 0.4
		curve.add_point(here, -along * before, along * after)
	return curve


static func length_m() -> float:
	return track().get_baked_length()


static func time_allowed_s() -> int:
	return ceili(length_m() / SPEED_M_PER_S)
