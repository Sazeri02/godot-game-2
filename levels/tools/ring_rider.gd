extends AutoRider
## A development tool, from the riding tests: rides its own line round the jump-off ring. Each style is a set of
## habits, with hands that come `late` seconds after the eyes and are a little off. Used by ride_rounds.gd.
const Dubins := preload("res://levels/courses/dubins.gd")
## radius, lead: the circles and straights planned. late: seconds from eye to hand. gathers: holds her in turns
## tighter than this many metres. winds: seconds held before a fence. eye: metres misjudged at the take-off.
## forgets: how often a fence comes up without being asked for. sends: lets her go out of a turn. inside: fences it
## takes the short way to.
const KINDS := {
	"novice": {"radius": 7.0, "lead": 8.0, "late": 0.3, "gathers": 5.6, "winds": 0.35, "eye": 1.5, "forgets": 0.22, "sends": false},
	"nosit": {"inside": [5], "radius": 6.8, "lead": 8.0, "late": 0.24, "gathers": 6.0, "winds": 0.25, "eye": 1.0, "forgets": 0.1, "sends": false},
	"average": {"radius": 6.5, "lead": 8.0, "late": 0.22, "gathers": 7.0, "winds": 0.5, "eye": 1.0, "forgets": 0.06, "sends": false},
	"careful": {"radius": 6.5, "lead": 8.0, "late": 0.18, "gathers": 9.0, "winds": 1.1, "eye": 0.5, "forgets": 0.0, "sends": false},
	"tidy": {"radius": 6.0, "lead": 7.5, "late": 0.18, "gathers": 8.0, "winds": 0.75, "eye": 0.65, "forgets": 0.02, "sends": true},
	"daring": {"inside": [5, 7], "radius": 5.0, "lead": 5.5, "late": 0.14, "gathers": 7.0, "winds": 0.5, "eye": 0.75, "forgets": 0.02, "sends": true},
	"master": {"inside": [7], "radius": 5.4, "lead": 6.5, "late": 0.12, "gathers": 7.5, "winds": 0.7, "eye": 0.35, "forgets": 0.0, "sends": true},
}
var course: CourseData
## The strange horse this rider has worked out, or nothing: see horse_ways.gd.
var knows := &""
var h: Dictionary
var track := Curve3D.new()
var along := 0.0
var circling := 0.0; var side := 1.0; var was := 0.0; var ticks := 0
func plan(kind, seeded := 0):
	h = KINDS[kind].duplicate()
	if seeded:
		var g := RandomNumberGenerator.new(); g.seed = seeded * 7919
		h.late = clampf(h.late + g.randfn(0, 0.05), 0.05, 0.4); rng.seed = seeded * 104729; h.radius = maxf(h.radius + g.randfn(0, 0.4), 4.0); h.lead += g.randfn(0, 0.8)
	replan()
func replan(first := -1):
	gates = []; track = Curve3D.new(); var from: Dictionary = course.spawn; var stops: Array = [course.start] + course.fences + [course.finish]
	if first >= 0: # from where she is now, to that fence and on
		from = {"position": _horse.global_position * Vector3(1, 0, 1), "heading": rad_to_deg(_horse.global_rotation.y)}; stops = course.fences.slice(first) + [course.finish]; along = 0.0
	for stop in stops:
		var f := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(from.heading)); var t := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(stop.heading))
		# Inside the fences that stand between, or round them.
		var turn_in: bool = stop.get("number", 0) in h.get("inside", []); clear = 2.8 if turn_in else 3.6
		var wide: float = minf(h.radius, 5.7) if turn_in else h.radius; var straight: float = minf(h.lead, 6.5) if turn_in else h.lead
		var gap: float = from.position.distance_to(stop.position)
		track.add_point(from.position)
		if from in course.fences: gates.append(track.get_baked_length())
		if absf(angle_difference(deg_to_rad(from.heading), deg_to_rad(stop.heading))) > 0.01 or absf(t.cross(stop.position - from.position).y) > 0.1:
			var pick: PackedVector3Array; var cost := INF
			var out: Vector3 = from.position + f * minf(3.0 + from.get("spread", 0.0), gap / 2)
			for r: float in ([wide, maxf(wide * 0.88, 4.7), 4.6]):
				for lead: float in [straight, straight - 1.5, straight - 3.0]:
					var way: PackedVector3Array = Dubins.path(out, from.heading, stop.position - t * minf(lead, gap / 2), stop.heading, r)
					var c: float = way.size() + (wide - r) * 5.0 + (straight - lead) * 2.0 + trouble(way, from, stop)
					if c < cost: cost = c; pick = way
			if trouble(pick, from, stop) > 0.0:
				for x in range(-21, 22, 3):
					for z in range(-15, 16, 3):
						for turn in 8:
							var via := Vector3(x, 0, z); var to2: Vector3 = stop.position - t * straight
							if out.distance_to(via) + via.distance_to(to2) > cost: continue
							var way: PackedVector3Array = Dubins.path(out, from.heading, via, turn * 45.0, wide * 0.88)
							way.append_array(Dubins.path(via, turn * 45.0, to2, stop.heading, wide * 0.88))
							var c: float = way.size() + trouble(way, from, stop)
							if c < cost: cost = c; pick = way
			for p in pick: track.add_point(p)
		from = stop
	track.add_point(course.finish.position); track.add_point(course.finish.position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(course.finish.heading)) * 5)
func trouble(way, from, stop) -> float:
	var c := 0.0
	for p in way:
		if absf(p.x) > course.ring.x - 1.5 or absf(p.z) > course.ring.y - 1.5: c += 5.0
		for k in course.fences:
			if k == stop or k == from: continue
			var l: Vector3 = (p - k.position).rotated(Vector3.UP, -deg_to_rad(k.heading))
			if absf(l.x) < clear and l.z < 1.6 and l.z > -1.6 - k.spread: c += 6.0
	return c
var gates: Array = []
var clear := 3.6 # metres kept from the middle of a fence on the way past
func at(s): return track.sample_baked(clampf(s, 0, track.get_baked_length()))
func bend(s): # radius of the line here
	var a: Vector3 = at(s + 0.0) - at(s - 1.5); var b: Vector3 = at(s + 1.5) - at(s)
	var turn := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))); return 1.5 / maxf(turn, 0.001)
func _physics_process(_d):
	if _horse == null or _judge == null:
		_horse = get_tree().get_first_node_in_group(&"player_horse"); _judge = get_tree().get_first_node_in_group(&"round_state")
		return
	var here := _horse.global_position * Vector3(1, 0, 1); var near := INF; var best := along
	for i in 16:
		var g: float = at(along + i * 0.4).distance_squared_to(here)
		if g < near: near = g; best = along + i * 0.4
	along = best
	var v := _horse.speed
	if _horse.state == 0 and _judge.phase == 2 and circling == 0.0: # ran past it: back to it
		var done := 0
		for g in gates: done += int(g < along - 2.0)
		if done > gates.size() - (course.fences.size() - _judge.next_index): replan(_judge.next_index)
	if circling == 0.0 and _horse.state == 2: circling = 0.01; side = signf(_horse.to_local(Vector3.ZERO).x) * -1.0; was = _horse.global_rotation.y
	if circling > 0.0:
		if _horse.state == 2: return
		circling += absf(wrapf(_horse.global_rotation.y - was, -PI, PI)); was = _horse.global_rotation.y
		if circling < 1.8 or _horse.speed < 3.5: _horse.ride(side, 0.0); return
		circling = 0.0
		replan(_judge.next_index)
	var to: Vector3 = at(along + 1.0 + v * 0.42) - _horse.global_position
	var steer := clampf(wrapf(atan2(-to.x, -to.z) - _horse.global_rotation.y - _horse._yaw_rate * 0.12, -PI, PI) * 2.6, -1, 1)
	if knows == &"comet" and _horse.approach != null and _horse.approach.distance < 15.0 and _horse.approach.fence.height < 1.35:
		# A little of the other rein from the start, and never a lot.
		steer = clampf(steer - HorseWays.GOES_LEFT * 0.8, -0.46 if _horse.approach.cos_angle > 0.93 and _horse.approach.distance < 12.0 else -1.0, 1.0)
	# How tight it gets soon, and how far it is to the next fence along the line.
	var tight := INF
	for i in 5: tight = minf(tight, bend(along + i * 0.2 * v * 0.5))
	var gate := INF; var number := -1
	for i in gates.size():
		if gates[i] > along + 0.2: gate = gates[i] - along; number = i; break
	if number != gate_was:
		gate_was = number
		lets_go = _horse.tuning.hot_spot + rng.randfn(0.0, h.eye)
		forgot = rng.randf() < h.forgets
	var hold: bool = held
	var to_wind: float = lets_go + v * h.winds
	if _horse.state == 1:
		# In a double she is taken up again before she is down.
		hold = h.sends and gate < 8.0 and _horse._vertical < -1.6 + rng.randfn(0.0, 0.3)
	elif not forgot and gate < to_wind:
		hold = gate > lets_go
	elif tight < h.gathers:
		hold = true
	elif held:
		# Out of the turn: on she goes, or she is kept together until the fence.
		hold = not h.sends and gate < to_wind + 5.0 or gate < to_wind + 3.0
	if knows == &"juniper" and _horse.state == 0 and not hold and gate > 9.0:
		# Sent on once in a while, and never twice running.
		awake += 1.0 / 60.0
		if awake > 1.8: hold = true
		if awake > 2.2: hold = false; awake = 0.0
	held = hold
	late.append(Vector2(steer, -1.0 if hold else 0.0))
	if late.size() > int(h.late * 30) + 1: late.pop_front()
	_horse.ride(late[0].x, late[0].y)
var late: Array[Vector2] = []; var held := false; var gate_was := -2; var lets_go := 2.5; var forgot := false; var awake := 0.0
var rng := RandomNumberGenerator.new()
