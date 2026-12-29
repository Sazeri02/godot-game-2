extends AutoRider
## A development tool, from the riding tests: rides its own line round the jump-off ring on the horse with a
## body. Each style is a set of habits, with hands that come `late` seconds after the eyes and are a little
## off. Used by ride_rounds.gd.
const Dubins := preload("res://levels/courses/dubins.gd")
## radius, lead: the circles and straights planned. late: seconds from eye to hand. edge: share of the pace a bend
## allows. cruise: pace in the open. sees: metres before a fence where the eye starts counting. eye: metres
## misjudged at ten metres. hands: seconds of spread. rides: sees strides, or else presses at `guess` metres. legs:
## spring under which it adds a leg. inside: fences it takes the short way to. beat: legs in her rhythm. fine: how small a fault in the pace it corrects.
const KINDS := {
	"novice": {"radius": 6.5, "lead": 8.0, "late": 0.3, "edge": 0.75, "cruise": 6.6, "sees": 12.0, "eye": 1.5, "hands": 0.14, "rides": false, "guess": 1.6, "press": 0.18, "pull": 0.8, "slack": 0.6, "tap": 0.5, "again": 0.9, "legs": 0.0, "beat": false},
	"nosit": {"inside": [5], "radius": 6.3, "lead": 8.0, "late": 0.25, "edge": 0.95, "cruise": 6.8, "sees": 14.0, "eye": 0.9, "hands": 0.09, "rides": true, "press": 0.18, "pull": 0.25, "slack": 0.4, "tap": 0.15, "again": 0.7, "legs": 0.35, "beat": false},
	"average": {"radius": 6.3, "lead": 8.0, "late": 0.22, "edge": 0.82, "cruise": 6.6, "sees": 16.0, "eye": 0.7, "hands": 0.07, "rides": true, "press": 0.17, "pull": 0.6, "slack": 0.35, "tap": 0.14, "again": 0.5, "legs": 0.5, "beat": true, "fine": 0.4},
	"careful": {"radius": 6.5, "lead": 8.0, "late": 0.18, "edge": 0.8, "cruise": 6.3, "sees": 18.0, "eye": 0.35, "hands": 0.04, "rides": true, "press": 0.16, "pull": 0.5, "slack": 0.25, "tap": 0.12, "again": 0.4, "legs": 0.65, "beat": true, "fine": 0.2},
	"tidy": {"radius": 6.2, "lead": 8.0, "late": 0.2, "edge": 0.85, "cruise": 6.9, "sees": 18.0, "eye": 0.5, "hands": 0.05, "rides": true, "press": 0.17, "pull": 0.5, "slack": 0.3, "tap": 0.12, "again": 0.4, "legs": 0.6, "beat": true, "fine": 0.3},
	"daring": {"inside": [5, 7], "radius": 5.6, "lead": 6.5, "late": 0.14, "edge": 0.93, "cruise": 8.6, "sees": 13.0, "eye": 0.35, "hands": 0.04, "rides": true, "press": 0.15, "pull": 0.6, "slack": 0.2, "tap": 0.1, "again": 0.35, "legs": 0.6, "beat": true, "fine": 0.25},
	"master": {"inside": [7], "radius": 6.0, "lead": 8.0, "late": 0.12, "edge": 0.88, "cruise": 7.4, "sees": 20.0, "eye": 0.25, "hands": 0.03, "rides": true, "press": 0.15, "pull": 0.4, "slack": 0.2, "tap": 0.1, "again": 0.35, "legs": 0.75, "beat": true, "fine": 0.12},
}
var course: CourseData
## The strange horse this rider has worked out, or nothing: see horse_ways.gd.
var knows := &""
var _alone := 0.0
var h: Dictionary
var track := Curve3D.new()
var along := 0.0
var circling := 0.0; var side := 1.0; var was := 0.0; var ticks := 0
func plan(kind, seeded := 0):
	h = KINDS[kind].duplicate()
	if seeded:
		var g := RandomNumberGenerator.new(); g.seed = seeded * 7919
		h.late = clampf(h.late + g.randfn(0, 0.05), 0.05, 0.4); rng.seed = seeded * 104729; h.edge += g.randfn(0, 0.07); h.radius = maxf(h.radius + g.randfn(0, 0.4), 4.0); h.lead += g.randfn(0, 0.8)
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
			for r: float in ([maxf(wide, 5.4), maxf(wide * 0.88, 5.2), 4.9] if first >= 0 or _is_body() else [wide, wide * 0.88, wide * 0.76, 4.2]):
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
func _is_body(): return HorseController.easy == false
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
func pace_for(r): # fastest a sitting horse gets round this
	if _horse.body: return clampf(4.8 + (r - 5.0) * 0.7, 4.5, 10.4)
	var v := 10.4
	while v > 4.6 and _horse.tuning.min_turn_radius(v) * _horse.tuning.sit_turn > r: v -= 0.2
	return v
func _physics_process(_d):
	if _horse == null or _judge == null:
		_horse = get_tree().get_first_node_in_group(&"player_horse"); _judge = get_tree().get_first_node_in_group(&"round_state")
		if "easy" in _horse: _horse.took_off.connect(func(_f, _q): pressed = false; held = 0.0)
		return
	var here := _horse.global_position * Vector3(1, 0, 1); var near := INF; var best := along
	for i in 16:
		var g: float = at(along + i * 0.4).distance_squared_to(here)
		if g < near: near = g; best = along + i * 0.4
	along = best
	var v := _horse.speed
	if _horse.body and _horse.state == 0 and _judge.phase == 2 and circling == 0.0: # ran past it: back to it
		var done := 0
		for g in gates: done += int(g < along - 2.0)
		if done > gates.size() - (course.fences.size() - _judge.next_index): replan(_judge.next_index)
	if circling == 0.0 and _horse.state == 2: circling = 0.01; side = signf(_horse.to_local(Vector3.ZERO).x) * -1.0; was = _horse.global_rotation.y
	if circling > 0.0:
		if _horse.state == 2: return
		circling += absf(wrapf(_horse.global_rotation.y - was, -PI, PI)); was = _horse.global_rotation.y
		if circling < (1.8 if _horse.body else 5.2) or _horse.speed < 3.5 and _horse.body: _horse.ride(side, 1.0 if _horse.body and ticks % 34 < 9 else 0.0, false, 0); ticks += 1; return
		circling = 0.0
		if _horse.body: replan(_judge.next_index)
		else: along -= 9.0
	var to: Vector3 = at(along + 1.2 + v * 0.8) - _horse.global_position
	var steer := clampf(wrapf(atan2(-to.x, -to.z) - _horse.global_rotation.y - (_horse._yaw_rate * 0.25 if _horse.body else 0.0), -PI, PI) * 2.4, -1, 1)
	steers.append(steer); if steers.size() > int(h.late * 30) + 1: steers.pop_front()
	steer = steers[0]
	t += 1.0 / 60.0; ticks += 1
	# what pace the ground ahead allows
	var most := 10.4
	for i in 16:
		var vmax: float = pace_for(bend(along + i)) * h.edge
		most = minf(most, sqrt(vmax * vmax + 2 * 3.0 * maxf(i - h.late * v, 0.0)))
	var want: float = minf(h.cruise, most)
	var pace := 0.0; var jump := false
	var a = _horse.approach; var d: float = _horse.distance_to_takeoff
	var ahead := INF
	for g in gates: if g > along + 0.5: ahead = g - along; break
	if h.rides and ahead < INF and not (a != null and a.distance < ahead + 1.5):
		d = ahead - 2.0  # round the turn, by eye along the line
	var seeing: bool = (a != null or h.rides) and d < h.sees and _horse.state == 0
	if seeing:
		# every stride another look: how far, how many strides, longer or shorter
		if _horse.pose.phase < last_phase or look_d == INF: look_d = 0.0; misjudged = rng.randfn(0.0, h.eye * clampf(d / 10.0, 0.25, 1.5))
		var seen: float = d + misjudged; var push: float = fposmod(0.15 - _horse.pose.phase, 1.0); var length: float = _horse.pose.stride_length
		var n := maxf(roundf(seen / length - push), 0.0) + push
		if h.beat and _horse.bond != null and _horse.bond.doubt > 0.12: n = maxf(roundf(seen / (length + 0.35) - push), 0.0) + push
		if n > 0.6 and h.rides:
			var need: float = (seen / n - 1.6) / 0.32
			if _horse.body: need = seen / n * _horse.body.rate
			want = minf(clampf(need, 5.0, minf(8.0, h.cruise + 1.2)), most + 0.3)
		if h.rides:
			if n <= 1.0 and absf(n * length - seen) < 2.2 and n * length / maxf(v, 1) < maxf(h.press + press_off, 0.03) and not pressed: jump = true
		elif d < h.guess + press_off * 4.0 and not pressed: jump = true
		if jump: pressed = true; press_off = rng.randfn(0, h.hands)
	if a == null: pressed = false; jump = false
	if not seeing: look_d = INF
	last_phase = _horse.pose.phase
	if not h.rides and seeing and d < 9.0 and h.sees > 0.0: want = maxf(want, 5.6) # nobody rides at a fence at a crawl
	# hands and legs
	var off: float = absf(wrapf(_horse.pose.phase - 0.48 - beat_off, -0.5, 0.5))
	if tap > 0.0: tap -= 1.0 / 60.0; pace = 1.0
	elif held > 0.0: held -= 1.0 / 60.0; pace = -1.0
	elif h.beat and _horse.bond != null and _horse.bond.doubt > 0.12 and v < want + 1.6 and t > next_leg and off < 0.08 and d > 1.0:
		tap = h.tap; pace = 1.0; next_leg = t + h.tap + 0.3
	elif v > want + (h.get("fine", 0.5) if seeing else 0.5) and (not seeing or d > (1.8 if h.has("fine") else 2.5)): held = clampf((v - want) / 3.5, 0.08 if h.has("fine") else 0.15, h.pull); pace = -1.0
	elif t > next_leg and (v < want - (h.slack if not seeing else minf(h.slack, h.get("fine", 9.0))) or h.legs and _horse.power < h.legs or _horse.bond != null and _horse.bond.doubt > 0.18) and (off < 0.06 or not h.beat) and (not seeing or d > 1.5):
		tap = h.tap; pace = 1.0; next_leg = t + h.tap + h.again; beat_off = rng.randfn(0, h.hands * 0.9)
	if knows == &"comet" and a != null and a.distance < 15.0 and a.fence.height < 1.2:
		# A little of the other rein, early, and never a lot.
		steer = clampf(steer - HorseWays.GOES_LEFT, -0.46 if a.cos_angle > 0.93 and a.distance < 12.0 else -1.0, 1.0)
	elif knows == &"juniper":
		# One leg, and then nothing until he has had time to forget it.
		_alone += 1.0 / 60.0
		if pace > 0.0 and _alone > 0.13 and _alone < 3.2: pace = 0.0
		elif pace > 0.0 and _alone >= 3.2: _alone = 0.0
		elif _alone > 4.6 and _horse.state == 0: _alone = 0.0; pace = 1.0
	_horse.ride(steer, pace, jump, 0)
var steers := []; var t := 0.0; var pressed := false; var held := 0.0; var tap := 0.0; var next_leg := 0.0; var beat_off := 0.0; var press_off := 0.0
var last_phase := 0.0; var look_d := INF; var misjudged := 0.0; var rng := RandomNumberGenerator.new()

