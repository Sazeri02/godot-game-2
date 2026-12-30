## One course: where its fences, start and finish stand, in the format of
## grand_prix_01.gd. Career and daily courses are loaded from JSON.
class_name CourseData
extends RefCounted

const Ashbourne := preload("res://levels/courses/grand_prix_01.gd")
const Dubins := preload("res://levels/courses/dubins.gd")
## Time allowed is the track at this speed (350 m/min).
const SPEED_M_PER_S := 5.83
const TURN_RADIUS := 9.0
## Straight line a generated track keeps before and after each fence.
const APPROACH := 11.0
const LANDING := 5.0

var id := "ashbourne"
var title := Ashbourne.NAME
var venue := "ashbourne"
var fences: Array = Ashbourne.FENCES
var start: Dictionary = Ashbourne.START
var finish: Dictionary = Ashbourne.FINISH
var spawn: Dictionary = Ashbourne.SPAWN
## Half the footing, x and z, in metres.
var ring := Vector2(40, 30)
## The rails where the ring is no rectangle: its corners in order, x and z. Empty for four straight sides.
var outline := PackedVector2Array()
## Things standing in the ring that are ridden round: x, z and radius.
var islands: Array[Vector3] = []
## How far outside the rails nothing solid stands, so that a camera can go there.
var clear_outside := 3.0
## The turn the drawn track takes; a small ring is ridden on tighter ones.
var turn_radius := TURN_RADIUS
## How much straight the drawn track leaves before and after each fence.
var approach := APPROACH
var landing := LANDING
## Seconds allowed where the course sets its own; 0 works it out from the track.
var time_allowed := 0

var _track: Curve3D


static func from_dict(data: Dictionary) -> CourseData:
	var course := CourseData.new()
	course.id = data.id
	course.title = data.title
	course.venue = data.get("venue", "ashbourne")
	course.time_allowed = int(data.get("time_allowed", 0))
	var half: Array = data.get("ring", [40, 30])
	course.ring = Vector2(half[0], half[1])
	for corner: Array in data.get("outline", []):
		course.outline.append(Vector2(corner[0], corner[1]))
	for island: Array in data.get("islands", []):
		course.islands.append(Vector3(island[0], island[1], island[2]))
	course.clear_outside = float(data.get("clear_outside", 3.0))
	course.turn_radius = float(data.get("turn_radius", TURN_RADIUS))
	course.approach = float(data.get("approach", APPROACH))
	course.landing = float(data.get("landing", LANDING))
	course.fences = []
	for f: Array in data.fences:
		var fence := {
			"number": int(f[0]), "element": f[1], "type": f[2], "position": Vector3(f[3], 0, f[4]),
			"heading": float(f[5]), "height": float(f[6]), "spread": float(f[7]),
		}
		# A fence a horse may look at: what kind of thing it is, and how much.
		if f.size() > 9:
			fence.spook_kind = f[8]
			fence.spook = float(f[9])
		course.fences.append(fence)
	course.start = _mark(data.start)
	course.finish = _mark(data.finish)
	course.spawn = _mark(data.spawn)
	return course


func to_dict() -> Dictionary:
	var rows := []
	for f: Dictionary in fences:
		rows.append([f.number, f.element, f.type, snappedf(f.position.x, 0.01), snappedf(f.position.z, 0.01),
			snappedf(f.heading, 0.1), snappedf(f.height, 0.01), snappedf(f.spread, 0.01)])
		if f.has("spook"):
			rows[-1].append_array([f.spook_kind, f.spook])
	var data := {"id": id, "title": title, "venue": venue, "fences": rows}
	for key: String in ["start", "finish", "spawn"]:
		var mark: Dictionary = get(key)
		data[key] = [snappedf(mark.position.x, 0.01), snappedf(mark.position.z, 0.01), snappedf(mark.heading, 0.1)]
	if time_allowed > 0:
		data.time_allowed = time_allowed
	if ring != Vector2(40, 30):
		data.ring = [ring.x, ring.y]
		data.turn_radius = turn_radius
		data.approach = approach
		data.landing = landing
	if not outline.is_empty():
		data.outline = Array(outline).map(func(c: Vector2) -> Array: return [c.x, c.y])
	if not islands.is_empty():
		data.islands = islands.map(func(i: Vector3) -> Array: return [i.x, i.y, i.z])
	if clear_outside != 3.0:
		data.clear_outside = clear_outside
	return data


## The rails of any ring, corners in order.
func rails() -> PackedVector2Array:
	if not outline.is_empty():
		return outline
	return PackedVector2Array([Vector2(-ring.x, -ring.y), Vector2(ring.x, -ring.y), Vector2(ring.x, ring.y), Vector2(-ring.x, ring.y)])


## Metres from `at` (x and z) to the nearest rail or island; less than nothing outside the ring or on an island.
func room_at(at: Vector2) -> float:
	var corners := rails()
	var near := INF
	for i in corners.size():
		near = minf(near, at.distance_to(Geometry2D.get_closest_point_to_segment(at, corners[i], corners[(i + 1) % corners.size()])))
	if not Geometry2D.is_point_in_polygon(at, corners):
		near = -near
	for island in islands:
		near = minf(near, at.distance_to(Vector2(island.x, island.y)) - island.z)
	return near


## The shortened course of a jump-off, without the `dropped` obstacle numbers.
func without(dropped: Array) -> CourseData:
	var short := CourseData.from_dict(to_dict())
	short.id = id + "-jumpoff"
	short.time_allowed = 0
	short.fences = short.fences.filter(func(f: Dictionary) -> bool: return not f.number in dropped)
	return short


## The number of obstacles; a combination counts once.
func obstacle_count() -> int:
	return fences[-1].number


## The line a rider would take, through every fence.
func track() -> Curve3D:
	if _track:
		return _track
	if id == "ashbourne":
		_track = Ashbourne.track()
		return _track
	_track = Curve3D.new()
	var from := start
	var stops: Array = fences.duplicate()
	stops.append(finish)
	for stop: Dictionary in stops:
		var along := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(stop.heading))
		var lead: float = minf(approach, from.position.distance_to(stop.position) / 2.0)
		var into: Vector3 = stop.position - along * lead
		var out: Vector3 = from.position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(from.heading)) \
				* minf(landing + from.get("spread", 0.0), from.position.distance_to(stop.position) / 2.0)
		_track.add_point(from.position)
		# Fences in a line are ridden straight.
		if absf(angle_difference(deg_to_rad(from.heading), deg_to_rad(stop.heading))) > 0.01 \
				or absf(along.cross(stop.position - from.position).y) > 0.1:
			for point in Dubins.path(out, from.heading, into, stop.heading, turn_radius):
				_track.add_point(point)
		from = stop
	_track.add_point(finish.position)
	return _track


func length_m() -> float:
	return track().get_baked_length()


func time_allowed_s() -> int:
	return time_allowed if time_allowed > 0 else ceili(length_m() / SPEED_M_PER_S)


static func _mark(row: Array) -> Dictionary:
	return {"position": Vector3(row[0], 0, row[1]), "heading": float(row[2])}
