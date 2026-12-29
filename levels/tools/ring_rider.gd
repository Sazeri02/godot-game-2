extends AutoRider
## A development tool, from the riding tests: rides its own line round the
## jump-off ring. Each style is a set of habits, with hands that come `late`
## seconds after the eyes. Used by ride_rounds.gd.
const Dubins := preload("res://levels/courses/dubins.gd")
const KINDS := {
	"careful": {"radius": 6.5, "lead": 8.0, "leg": 99.0, "edge": 0.75, "early": 0.25, "late": 0.2},
	"average": {"radius": 5.5, "lead": 7.0, "leg": 10.0, "edge": 0.85, "early": 0.6, "late": 0.2},
	"daring": {"radius": 4.2, "lead": 5.0, "leg": 4.0, "edge": 1.0, "early": 1.3, "late": 0.2},
	"expert": {"radius": 4.2, "lead": 5.5, "leg": 4.0, "edge": 1.0, "early": 0.7, "late": 0.08},
	"master": {"radius": 4.4, "lead": 5.5, "leg": 4.0, "edge": 1.0, "early": 0.6, "late": 0.1, "fix": 9.0},
	"tidy": {"radius": 5.0, "lead": 6.5, "leg": 7.0, "edge": 0.92, "early": 0.5, "late": 0.2, "fix": 9.0},
	"flatout": {"radius": 5.5, "lead": 7.0, "leg": 0.0, "edge": 9.0, "early": 1.0, "late": 0.2},
	"novice": {"radius": 7.5, "lead": 7.0, "leg": 99.0, "edge": 9.0, "early": 0.6, "late": 0.3, "nosit": true, "plain": true},
	"nosit": {"radius": 5.5, "lead": 7.0, "leg": 10.0, "edge": 9.0, "early": 0.6, "late": 0.2, "nosit": true},
}
var course: CourseData
var h: Dictionary
var track := Curve3D.new()
var along := 0.0
var q: Array = []
var circling := 0.0; var side := 1.0; var was := 0.0; var back := 0; var idle := 0; var ticks := 0; var sat := 0; var leg := 0; var fast := 0.0
func plan(kind, seeded := 0):
	h = KINDS[kind].duplicate()
	if seeded:
		var g := RandomNumberGenerator.new(); g.seed = seeded * 7919
		h.late = clampf(h.late + g.randfn(0, 0.05), 0.05, 0.4); h.early += g.randfn(0, 0.35); h.edge += g.randfn(0, 0.07); h.radius = maxf(h.radius + g.randfn(0, 0.4), 4.0); h.lead += g.randfn(0, 0.8)
	replan()
func replan():
	track = Curve3D.new(); var from: Dictionary = course.spawn
	for stop in [course.start] + course.fences + [course.finish]:
		var f := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(from.heading)); var t := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(stop.heading))
		var gap: float = from.position.distance_to(stop.position)
		track.add_point(from.position)
		if absf(angle_difference(deg_to_rad(from.heading), deg_to_rad(stop.heading))) > 0.01 or absf(t.cross(stop.position - from.position).y) > 0.1:
			var pick: PackedVector3Array; var cost := INF
			var out: Vector3 = from.position + f * minf(3.0 + from.get("spread", 0.0), gap / 2)
			for r: float in [h.radius, h.radius * 0.88, h.radius * 0.76, 4.2]:
				for lead: float in [h.lead, h.lead - 1.5, h.lead - 3.0]:
					var way: PackedVector3Array = Dubins.path(out, from.heading, stop.position - t * minf(lead, gap / 2), stop.heading, r)
					var c: float = way.size() + (h.radius - r) * 5.0 + (h.lead - lead) * 2.0 + trouble(way, from, stop)
					if c < cost: cost = c; pick = way
			if trouble(pick, from, stop) > 0.0:
				for x in range(-21, 22, 3):
					for z in range(-15, 16, 3):
						for turn in 8:
							var via := Vector3(x, 0, z); var to2: Vector3 = stop.position - t * h.lead
							if out.distance_to(via) + via.distance_to(to2) > cost: continue
							var way: PackedVector3Array = Dubins.path(out, from.heading, via, turn * 45.0, h.radius * 0.88)
							way.append_array(Dubins.path(via, turn * 45.0, to2, stop.heading, h.radius * 0.88))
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
			if absf(l.x) < 3.6 and l.z < 1.6 and l.z > -1.6 - k.spread: c += 6.0
	return c
func at(s): return track.sample_baked(clampf(s, 0, track.get_baked_length()))
func bend(s): # radius of the line here
	var a: Vector3 = at(s + 0.0) - at(s - 1.5); var b: Vector3 = at(s + 1.5) - at(s)
	var turn := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))); return 1.5 / maxf(turn, 0.001)
func pace_for(r): # fastest a sitting horse gets round this
	var v := 10.4
	while v > 4.6 and _horse.tuning.min_turn_radius(v) * _horse.tuning.sit_turn > r: v -= 0.2
	return v
func _physics_process(_d):
	if _horse == null:
		_horse = get_tree().get_first_node_in_group(&"player_horse"); _judge = get_tree().get_first_node_in_group(&"round_state"); return
	var here := _horse.global_position * Vector3(1, 0, 1); var near := INF; var best := along
	for i in 16:
		var g: float = at(along + i * 0.4).distance_squared_to(here)
		if g < near: near = g; best = along + i * 0.4
	along = best
	var v := _horse.speed
	if circling == 0.0 and _horse.state == 2: circling = 0.01; side = signf(_horse.to_local(Vector3.ZERO).x) * -1.0; was = _horse.global_rotation.y
	if circling > 0.0:
		if _horse.state == 2: return
		circling += absf(wrapf(_horse.global_rotation.y - was, -PI, PI)); was = _horse.global_rotation.y
		if circling < 5.2: act(side, 0.0, false, 1 if _horse.asked_gait < 4 else 0); return
		circling = 0.0; along -= 9.0
	var to: Vector3 = at(along + 1.2 + v * 0.42) - _horse.global_position
	var steer := clampf(wrapf(atan2(-to.x, -to.z) - _horse.global_rotation.y, -PI, PI) * 2.6, -1, 1)
	var pace := 0.0; var room := 99.0
	for i in 16:
		var s := i * 1.0
		var r: float = bend(along + s)
		if r < 9.0: room = minf(room, s)
		var vmax: float = pace_for(r) * h.edge
		if v > sqrt(vmax * vmax + 2 * 5.0 * maxf(s - h.late * v, 0.0)) + 0.1: pace = -1.0
	if room < 1.0 and absf(steer) > 0.6 and not h.has("nosit"): pace = -1.0
	if pace == 0.0 and room > h.leg or h.leg == 0.0: pace = 1.0
	if h.has("nosit") and pace < 0: pace = 0.0
	var jump := false
	var offs := _horse.coming_push_offs()
	if not offs.is_empty() and _horse.state == 0:
		var k := 0
		for i in offs.size():
			if absf(offs[i]) < absf(offs[k]): k = i
		if h.leg != 0.0 and not h.has("plain") and pace == 0.0 and _horse.distance_to_takeoff > 2.0 and absf(offs[k]) > 0.35: pace = signf(offs[k])
		if h.has("fix") and _horse.distance_to_takeoff < h.fix and _horse.distance_to_takeoff > 1.5 and absf(steer) < 0.5:
			pace = signf(offs[k]) if absf(offs[k]) > 0.3 else 0.0
			if pace < 0 and v < 5.4: pace = 0.0
		jump = offs[0] < h.early
	if _horse.bond != null and _horse.bond.doubt > 0.18: pace = 1.0
	q.append([steer, pace, jump])
	if q.size() <= roundi(h.late * 60): act(steer, 0, false, 0); return
	var a = q.pop_front()
	# a line is seen well ahead, so only half the delay reaches the steering
	var s2: float = q[q.size() / 2][0] if q.size() > 1 else a[0]
	act(s2, a[1], a[2], 1 if _horse.asked_gait < HorsePose.Gait.CANTER else 0)
	ticks += 1; idle += int(absf(s2) < 0.2 and a[1] == 0.0); sat += int(a[1] < 0); leg += int(a[1] > 0); fast = maxf(fast, v)

var pads; var steering := false; var pacing := 0; var at_r := Vector2.ZERO; var tapping := 0; var thumbs := OS.get_environment("THUMBS") != ""
func act(steer, pace, jump, gait):
	if OS.get_environment("KEYS"): steer = signf(steer) if absf(steer) > 0.3 else 0.0
	if not thumbs: _horse.ride(steer, pace, jump, gait); return
	if pads == null: pads = _horse.get_node("TouchAids"); TouchAids.in_use = true
	var P: float = pads._points(); var home: Vector2 = pads._pads.size * Vector2(0.18, 0.75)
	# steering thumb
	if absf(steer) > 0.06:
		if not steering: touch(0, home, true); steering = true
		slide(0, home, home + Vector2(-signf(steer) * (0.08 + 0.92 * pow(absf(steer), 0.667)) * 52.0 * P, 0))
	elif steering: touch(0, home, false); steering = false
	# the other thumb: tap jump, or lie on the strip and push up or down. It cannot do both.
	var want := int(signf(pace)); var strip: Vector2 = pads._strip_centre()
	if tapping > 0:
		tapping -= 1
		if tapping == 6: touch(1, at_r, false); pacing = 0
		return
	if jump and _horse.approach != null and _horse.distance_to_takeoff < 6.5 and not _horse._jump_armed:
		if pacing != 0: touch(1, at_r, false); pacing = 0
		at_r = pads._jump_centre(); touch(1, at_r, true); tapping = 10
		return
	if want != pacing:
		if pacing != 0: touch(1, at_r, false); pacing = 0
		elif want != 0:
			at_r = strip; touch(1, at_r, true); slide(1, at_r, at_r - Vector2(0, want * 40.0 * P)); at_r -= Vector2(0, want * 40.0 * P); pacing = want
func touch(f, at, down):
	var e := InputEventScreenTouch.new(); e.index = f; e.position = get_viewport().get_final_transform() * at; e.pressed = down; Input.parse_input_event(e)
func slide(f, from, to):
	var e := InputEventScreenDrag.new(); e.index = f; e.position = get_viewport().get_final_transform() * to; e.relative = get_viewport().get_final_transform().basis_xform(to - from); Input.parse_input_event(e)
