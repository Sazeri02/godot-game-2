class_name RaceHorse
extends Node3D
## A horse galloping across country. Player and rivals are the same animal; only who holds the reins differs.
##
## Two aids: steer, and hold. Held, she gathers herself: she sits, turns in half the room and winds up. Let go
## and all of that goes forward, over a fence if there is one in front of her and along the ground if not.
## Hold again in the air and she lands ready for the next thing.

signal footfall(leg: StringName, strength: float)
signal took_off(kind: StringName)
signal landed(impact: float)
## How a line was crossed: kind is &"clean", &"brushed", &"hit" or &"fell". quality 1 is met just right.
signal crossed(kind: StringName, quality: float, what: StringName)
signal propped  ## nobody told it, so it stopped to think and popped over
signal sent(power: float)  ## let go on the flat
signal caught  ## taken up again just as she touched down
signal bumped(other: RaceHorse, strength: float)
signal hit_thing(what: StringName)
signal splashed(strength: float)
signal fell
signal up_again

const G := 10.5
const CRUISE := 12.9
const TURN := 0.85  ## rad/s at full rein
const TURN_HELD := 1.75
const WIND_UP := 0.75  ## seconds of holding until there is no more to come
const PROP := 2.3  ## metres from the line where an untold horse helps itself
const WAITS := 13.5  ## metres from which she keeps a jump asked for too soon until it can be made
const DOWN_FOR := 2.2  ## seconds on the floor
const FLOWS := 6  ## good fences in a row after which it does not get any better
## What the going does to the pace, by RaceCountry.Ground.
const GOING: Array[float] = [1.0, 0.80, 0.98, 1.03, 0.74, 0.42, 0.97]
const FEET := {&"lh": 0.0, &"rh": 0.12, &"lf": 0.32, &"rf": 0.45}

var country: RaceCountry
var pose := HorsePose.new()
var at := Vector2.ZERO  ## x and s
var way := 0.0  ## heading, radians left of straight for the steeple
var speed := 0.0
var lift := 0.0  ## height above the ground
var airborne := false
var down := 0.0  ## seconds left on the floor
var loose := false  ## gone on without its rider
var going := false  ## false until the flag drops
var spare := 0.0  ## a little pace nobody asked for: keeps a field together
var fit := 1.0
var boost := 0.0
var cover := 0.0  ## 0..1, tucked in behind another horse
var shove := 0.0  ## sideways speed from a bump
var ground_now := RaceCountry.Ground.TURF
var last_quality := 0.0
var clean_run := 0
var coil := 0.0  ## 0..1, how much is wound up
var flow := 0.0  ## 0..1, how well it has been going lately
var easing := 0.0  ## metres a second taken off by somebody pulling up
var form := 0.5  ## 0..1, how well its last fences were met

# This tick's aids.
var steer := 0.0
var hold := false
var visual: ModelHorse

var _held := false
var _held_for := 0.0
var _hung := 0.0  ## seconds since the hold in the air began
var _asked := false  ## let go with a fence in front of her that was still too far off
var _turning := 0.0
var _up := 0.0
var _flown := 0.0
var _airtime := 1.0
var _base := 0.0  ## ground under the horse
var _line := 0  ## the next line to cross
var _surge := 0.0
var _speed_was := 0.0
var _bump_rest := 0.0
var _thing_rest := 0.0
var _wade := 0.0


func _ready() -> void:
	visual = ModelHorse.new()
	add_child(visual)


func put(x: float, s: float) -> void:
	at = Vector2(x, s)
	way = 0.0
	speed = 0.0
	coil = 0.0
	flow = 0.0
	easing = 0.0
	hold = false
	_held = false
	_turning = 0.0
	lift = 0.0
	airborne = false
	down = 0.0
	going = false
	boost = 0.0
	shove = 0.0
	clean_run = 0
	form = 0.5
	_line = 0
	_asked = false
	pose = HorsePose.new()
	_stand()
	reset_physics_interpolation()


## The next thing across this horse's path: {line, part, gap}. gap is metres along its heading, INF if none is near.
func ahead() -> Dictionary:
	for i in range(_line, mini(_line + 2, RaceCountry.LINES.size())):
		var line := RaceCountry.LINES[i]
		var gap := RaceCountry.line_at(line, at.x) - at.y
		if gap <= 0.0:
			continue
		if gap > 60.0:
			break
		# Along the way she is going, to a line that may lie across it at an angle.
		gap /= maxf(cos(way) + line.tilt * sin(way), 0.4)
		var x := at.x - sin(way) * gap
		var part := RaceCountry.part_at(line, x)
		if not part.is_empty():
			return {"line": i, "part": part, "gap": gap}
	return {}


func step(delta: float) -> void:
	_bump_rest = maxf(_bump_rest - delta, 0.0)
	_thing_rest = maxf(_thing_rest - delta, 0.0)
	if down > 0.0:
		_lie(delta)
	elif going:
		_gallop(delta)
	else:
		speed = 0.0
	_stand()
	_draw(delta)


func _aids(delta: float) -> void:
	_turning = move_toward(_turning, clampf(steer, -1.0, 1.0), 9.0 * delta)
	if hold:
		_held_for = _held_for + delta if _held else 0.0
		if airborne:
			_hung = _hung + delta if _held else 0.0
		else:
			coil = minf(coil + delta / WIND_UP, 1.0)
	elif _held and not airborne:
		_let_go()
	_held = hold


func _let_go() -> void:
	var next := ahead()
	if not next.is_empty() and next.gap < WAITS:
		if next.gap > RaceCountry.TAKE_OFF + 4.6:
			_asked = true
		else:
			_leave(next, false)
		return
	if coil > 0.3:
		boost = maxf(boost, 0.8 + 3.4 * coil * coil)
		speed += 1.3 * coil
		sent.emit(coil)
	coil = 0.0


func _gallop(delta: float) -> void:
	_aids(delta)
	var was := at.y
	var x_was := at.x
	if airborne:
		_fly(delta)
	else:
		_run(delta)
		_consider_jump()
	shove = move_toward(shove, 0.0, 9.0 * delta)
	at.x += (-sin(way) * speed + shove) * delta
	at.y += cos(way) * speed * delta
	_keep_in(delta)
	_cross(was, x_was)
	if lift < 1.0:
		_meet_things()


## Along a rail a horse slides, and minds.
func _keep_in(delta: float) -> void:
	var middle := RaceCountry.middle(at.y)
	var side := minf(RaceCountry.out_at(at.y), RaceCountry.HALF - absf(middle)) - 0.75
	var off := at.x - middle
	if absf(off) <= side:
		return
	at.x = middle + signf(off) * side
	var along := RaceCountry.heading(at.y)
	# Positive is heading out over it.
	var into := (along - way) * signf(off)
	if into > 0.0:
		if into > 0.22 and _thing_rest <= 0.0:
			_thing_rest = 0.7
			speed *= 1.0 - minf(0.5 * into, 0.35)
			boost = 0.0
			flow = maxf(flow - 0.3, 0.0)
			hit_thing.emit(&"rail")
		way = move_toward(way, along + 0.05 * signf(off), (3.0 + 5.0 * into) * delta)
		speed -= speed * 0.12 * delta


func _run(delta: float) -> void:
	ground_now = country.ground(at.x, at.y)
	var climb := country.slope(at.x, at.y, way)
	var target := (CRUISE + 4.2 * flow + spare) * fit - easing
	if hold:
		target -= 1.6 + 2.0 * smoothstep(0.5, 2.0, _held_for)
	target *= GOING[ground_now]
	target -= clampf(climb, -0.2, 0.2) * (13.0 if climb > 0.0 else 16.0)
	target += boost + 1.7 * cover
	boost = move_toward(boost, 0.0, 1.7 * delta)
	# Galloping on round a bend she runs wide and scrubs off. Gathered, she comes round.
	target = minf(target, 20.0)
	target *= 1.0 - (0.04 if hold else 0.13) * absf(_turning)
	speed = move_toward(speed, target, (5.0 if speed < target else (7.0 if ground_now == RaceCountry.Ground.WATER else 3.0)) * delta)
	if absf(_turning) > 0.03:
		way += _turning * (TURN_HELD if hold else TURN) * delta
	else:
		# Nobody saying otherwise, she goes the way the way goes.
		way = move_toward(way, RaceCountry.heading(at.y + speed * 0.3), 0.8 * delta)
	way = clampf(way, -1.25, 1.25)
	pose.phase = _tread(delta)
	if ground_now == RaceCountry.Ground.WATER or ground_now == RaceCountry.Ground.FORD:
		_wade -= delta
		if _wade <= 0.0:
			_wade = 0.13
			splashed.emit(0.5 if ground_now == RaceCountry.Ground.FORD else 0.8)


## Moves the stride on and says when each foot comes down.
func _tread(delta: float) -> float:
	# Gathered, the same ground takes more and shorter strides, and it can be heard.
	var length := clampf(2.7 + 0.29 * speed, 3.2, 6.9) * (1.0 - 0.24 * coil)
	pose.stride_length = length
	var before := pose.phase
	var after := before + speed / length * delta
	for leg: StringName in FEET:
		var beat: float = FEET[leg]
		if (before <= beat and after > beat) or after > 1.0 + beat:
			footfall.emit(leg, clampf(speed / 16.0, 0.0, 1.0))
	return fposmod(after, 1.0)


## Lift-off speed and time in the air for what is ahead: x and y.
func _throw(next: Dictionary) -> Vector2:
	var tall := 0.55
	var need := 0.0
	if not next.is_empty():
		tall = next.part[3]
		need = SPREAD_NEED(next.part[2])
	var top := 0.62 * tall + 0.30 + 0.5 * coil
	var up := sqrt(2.0 * G * top)
	var time := 2.0 * up / G
	# Wide things are jumped flat out: only pace makes the ground up.
	if need > 0.0:
		time = maxf(time, 0.80)
		up = maxf(up, G * time * 0.5)
	return Vector2(up, time)


static func SPREAD_NEED(kind: StringName) -> float:
	return RaceCountry.SPREAD.get(kind, 0.0) if kind == &"water" or kind == &"ditch" else 0.0


func _consider_jump() -> void:
	var next := ahead()
	if next.is_empty():
		_asked = false
		return
	if _asked and next.gap <= RaceCountry.TAKE_OFF + 1.6:
		_leave(next, false, 0.35)
		return
	if next.gap > PROP + speed * 0.045 or next.part[2] == &"water":
		return  # Untold, she goes in.
	if hold:
		# Wound up and never let go: she goes when she has to.
		_leave(next, false, 0.3)
	else:
		_leave(next, true)


func _leave(next: Dictionary, helped_itself: bool, at_best := 1.0) -> void:
	var throw := _throw(next)
	var off: float = next.gap - RaceCountry.TAKE_OFF
	var quality := clampf(1.25 - absf(off) / (3.0 if off < 0.0 else 4.4), 0.0, 1.0)
	quality = minf(quality * lerpf(0.72, 1.0, coil), at_best)
	if helped_itself or next.gap < 2.6:
		# Too near to stand back: she goes straight up and the pace is gone.
		quality = 0.0
		speed *= lerpf(0.70, 0.86, coil)
		boost = 0.0
		var tall: float = next.part[3]
		# What is really big will not be popped over from nothing.
		throw.x = sqrt(2.0 * G * (0.62 * minf(tall, 1.45) + 0.34))
		throw.y = 2.0 * throw.x / G
		if helped_itself:
			propped.emit()
	last_quality = quality
	form = lerpf(form, quality, 0.34)
	_asked = false
	airborne = true
	_flown = 0.0
	_hung = 0.0
	_up = throw.x
	_airtime = throw.y
	# She goes off the ground forward as well as up.
	speed += 1.6 * quality
	lift = 0.01
	pose.impact = clampf(throw.x / 5.5, 0.3, 1.0)
	coil = 0.0
	took_off.emit(next.part[2])


func _fly(delta: float) -> void:
	_flown += delta
	var here := country.height(at.x, at.y)
	var gone := _base - here  # the ground falling away under it
	_up -= G * delta
	lift += _up * delta + clampf(gone, -0.4, 0.4)
	way = clampf(way + _turning * 0.62 * delta, -1.25, 1.25)
	if lift <= 0.0 and _flown > 0.12:
		lift = 0.0
		airborne = false
		pose.phase = 0.3
		var impact := clampf(-_up / 7.5, 0.2, 1.0)
		pose.impact = impact
		pose.since_landing = 0.0
		if hold:
			coil = 0.3
			# Taken up in the last moment before she lands, nothing is lost and she is half way to the next one.
			if _hung < 0.24:
				coil = 0.65
				boost += 0.8
				caught.emit()
		landed.emit(impact)
		if country.ground(at.x, at.y) == RaceCountry.Ground.WATER:
			speed *= 0.55
			clean_run = 0
			splashed.emit(1.0)


func _cross(was: float, x_was: float) -> void:
	if _line >= RaceCountry.LINES.size():
		return
	var line := RaceCountry.LINES[_line]
	if at.y < RaceCountry.line_at(line, at.x):
		return
	_line += 1
	var part := RaceCountry.part_at(line, at.x)
	if part.is_empty():
		return
	var kind: StringName = part[2]
	if kind == &"water":
		if airborne:
			crossed.emit(&"clean", last_quality, kind)
			_reward()
		return
	var tall: float = part[3]
	var need := tall * 0.52
	if lift >= need:
		var brushed := kind == &"bullfinch" or (kind != &"wall" and kind != &"rails" and kind != &"log" and lift < need + 0.12)
		crossed.emit(&"brushed" if brushed else &"clean", last_quality, kind)
		_reward()
		return
	var missed := (need - lift) / need
	boost = 0.0
	clean_run = 0
	flow *= 0.35
	var soft := kind == &"brush" or kind == &"bullfinch" or kind == &"ditch"
	if missed > (0.85 if soft else 0.5):
		_fall()
		crossed.emit(&"fell", 0.0, kind)
		return
	speed *= lerpf(0.86, 0.6, missed) if soft else lerpf(0.72, 0.5, missed)
	_up = maxf(_up, 1.6)
	lift = maxf(lift, need * 0.8)
	pose.stumble = clampf(0.35 + missed, 0.0, 1.0)
	pose.hit = missed
	crossed.emit(&"hit", 0.0, kind)


func _reward() -> void:
	if last_quality > 0.55:
		clean_run += 1
		flow = minf(flow + 1.0 / FLOWS, 1.0)
		boost = maxf(boost, 1.0 + 2.6 * last_quality)
	else:
		clean_run = 0
		flow = maxf(flow - (0.35 if last_quality < 0.1 else 0.08), 0.0)


func _fall() -> void:
	if loose:
		speed *= 0.5
		return
	down = DOWN_FOR
	form = 0.0
	flow = 0.0
	coil = 0.0
	hold = false
	airborne = false
	lift = 0.0
	# Out over her shoulder, at the pace she had. (Asked for by name: older horses only peck.)
	if visual.has_method(&"throw_rider"):
		var out := Vector3(-sin(way), 0.0, -cos(way)) * speed * 0.8 + Vector3(cos(way), 0.0, -sin(way)) * (1.6 if shove >= 0.0 else -1.6) + Vector3.UP * 2.6
		visual.call(&"throw_rider", out, Vector3(cos(way), 0.0, -sin(way)) * -5.0, country.height(at.x, at.y + speed * 0.95) + 0.04)
	fell.emit()


## Back in the saddle, wherever the rider had got to.
func mount() -> void:
	if visual.has_method(&"mount_rider"):
		visual.call(&"mount_rider")


func _lie(delta: float) -> void:
	down -= delta
	speed = move_toward(speed, 0.0, 16.0 * delta)
	at.y += cos(way) * speed * delta
	at.x -= sin(way) * speed * delta
	if down <= 0.0:
		down = 0.0
		speed = 9.0
		way = RaceCountry.heading(at.y)
		up_again.emit()


func _meet_things() -> void:
	for thing in country.things:
		var ds: float = thing.s - at.y
		if ds > 2.4 or ds < -1.6:
			continue
		var dx: float = at.x - thing.x
		var room: float = thing.r + 0.42
		if absf(dx) >= room:
			continue
		var side := signf(dx) if absf(dx) > 0.02 else 1.0
		at.x = thing.x + side * room
		if _thing_rest <= 0.0:
			_thing_rest = 0.7
			var square := 1.0 - absf(dx) / room
			speed *= lerpf(0.88, 0.45, square)
			boost = 0.0
			shove = side * lerpf(1.5, 4.0, square)
			hit_thing.emit(thing.kind)
		return


## Two horses side by side cannot be in one place. The one that leans moves the other.
static func jostle(a: RaceHorse, b: RaceHorse) -> void:
	if a.down > 0.0 or b.down > 0.0:
		return
	var apart := b.at - a.at
	if absf(apart.y) > 2.5 or absf(apart.x) > 1.0:
		return
	if absf(apart.y) > 1.9 and absf(apart.x) < 0.6:
		# On its heels: nowhere to go.
		var back := a if apart.y > 0.0 else b
		var front := b if apart.y > 0.0 else a
		back.speed = minf(back.speed, front.speed + 0.2)
		return
	var side := signf(apart.x) if absf(apart.x) > 0.01 else 1.0
	var over := 1.0 - absf(apart.x)
	a.at.x -= side * over * 0.5
	b.at.x += side * over * 0.5
	var into := (-sin(a.way) * a.speed + a.shove - (-sin(b.way) * b.speed + b.shove)) * side
	if into <= 0.0:
		return
	a.shove -= side * into * 0.62
	b.shove += side * into * 0.62
	a.way = move_toward(a.way, 0.0, 0.03)
	b.way = move_toward(b.way, 0.0, 0.03)
	if into > 0.7 and a._bump_rest <= 0.0:
		a._bump_rest = 0.45
		b._bump_rest = 0.45
		var strength := clampf(into / 5.0, 0.15, 1.0)
		a.bumped.emit(b, strength)
		b.bumped.emit(a, strength)


func _stand() -> void:
	_base = country.height(at.x, at.y)
	position = RaceCountry.world(at.x, at.y, _base + lift)


func _draw(delta: float) -> void:
	var climb := country.slope(at.x, at.y, way)
	var tip := atan(climb)
	if airborne:
		tip = clampf(atan2(_up, maxf(speed, 5.0)) * 0.55, -0.42, 0.42)
	if down > 0.0:
		var since := DOWN_FOR - down
		tip = -0.55 * smoothstep(0.0, 0.18, since) * (1.0 - smoothstep(0.9, 1.7, since))
	rotation.y = way
	rotation.x = lerp_angle(rotation.x, tip, 1.0 - exp(-delta * (9.0 if airborne or down > 0.0 else 7.0)))
	_surge = lerpf(_surge, (speed - _speed_was) / delta, 0.1)
	_speed_was = speed
	pose.speed = speed
	pose.surge = _surge
	pose.airborne = airborne
	pose.airtime = _airtime
	pose.flight = clampf(_flown / _airtime, 0.0, 1.0) if airborne else 0.0
	pose.turn = lerpf(pose.turn, _turning * (0.95 if hold else 0.6), 1.0 - exp(-9.0 * delta))
	pose.lean = lerpf(pose.lean, _turning * (0.34 if hold else 0.22) - shove * 0.02, 1.0 - exp(-8.0 * delta))
	pose.seat = lerpf(pose.seat, -1.0 if hold else clampf(0.35 + boost * 0.3, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	pose.carried = coil
	pose.gather = coil
	pose.effort = lerpf(pose.effort, clampf(0.25 + 0.5 * at.y / RaceCountry.FINISH + 0.08 * boost, 0.0, 1.0), delta)
	pose.ears = lerpf(0.7, -0.5, clampf(boost * 0.4, 0.0, 1.0))
	if not airborne:
		pose.since_landing += delta
	pose.stumble = move_toward(pose.stumble, 0.0, delta * 0.9)
	pose.hit = move_toward(pose.hit, 0.0, delta * 2.0)
	if speed < 0.4:
		pose.gait = HorsePose.Gait.HALT
	elif speed < 3.0:
		pose.gait = HorsePose.Gait.WALK
	elif speed < 8.5:
		pose.gait = HorsePose.Gait.CANTER
	else:
		pose.gait = HorsePose.Gait.GALLOP
	visual.apply_pose(pose, delta)
