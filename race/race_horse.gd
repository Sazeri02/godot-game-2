class_name RaceHorse
extends Node3D
## A horse galloping across country. Player and rivals are the same animal; only who holds the reins differs.
##
## A jump is a throw: the horse leaves the ground when it is told to, and what it clears is what the arc
## clears. Told too soon it is on the way down when it gets there. Told late or not at all it props, pops
## over from nearly nothing and lands with no pace.

signal footfall(leg: StringName, strength: float)
signal took_off(kind: StringName)
signal landed(impact: float)
## How a line was crossed: kind is &"clean", &"brushed", &"hit" or &"fell". quality 1 is met just right.
signal crossed(kind: StringName, quality: float, what: StringName)
signal propped  ## nobody told it, so it stopped to think and popped over
signal bumped(other: RaceHorse, strength: float)
signal hit_thing(what: StringName)
signal splashed(strength: float)
signal fell
signal up_again

const G := 11.5
const CRUISE := 13.0
const PUSH := 3.4  ## what the leg adds
const HOLD := 4.2  ## what sitting back takes off
const TURN := 0.62  ## rad/s at full rein
const PROP := 1.7  ## metres from the line where an untold horse helps itself
const DOWN_FOR := 2.6  ## seconds on the floor
## What the going does to the pace, by RaceCountry.Ground.
const GOING: Array[float] = [1.0, 0.80, 0.98, 1.03, 0.74, 0.42, 0.97]
const FEET := {&"lh": 0.0, &"rh": 0.12, &"lf": 0.32, &"rf": 0.45}

var country: RaceCountry
var pose := HorsePose.new()
var at := Vector2.ZERO  ## x and s
var way := 0.0  ## heading, radians left of straight for the steeple
var speed := 0.0
var wind := 1.0  ## what is left in it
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
var form := 0.5  ## 0..1, how well its last fences were met

# This tick's aids.
var steer := 0.0
var drive := 0.0
var visual: ModelHorse

var _asked := 0.0  ## seconds a jump aid still counts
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
	wind = 1.0
	lift = 0.0
	airborne = false
	down = 0.0
	going = false
	boost = 0.0
	shove = 0.0
	clean_run = 0
	form = 0.5
	_line = 0
	_asked = 0.0
	pose = HorsePose.new()
	_stand()
	reset_physics_interpolation()


func jump() -> void:
	if going and down <= 0.0:
		_asked = 0.16


## The next thing across this horse's path: {line, part, gap}. gap is metres along its heading, INF if none is near.
func ahead() -> Dictionary:
	for i in range(_line, mini(_line + 2, RaceCountry.LINES.size())):
		var line := RaceCountry.LINES[i]
		var gap := RaceCountry.line_at(line, at.x) - at.y
		if gap <= 0.0:
			continue
		if gap > 60.0:
			break
		gap /= maxf(cos(way), 0.4)
		var x := at.x - sin(way) * gap
		var part := RaceCountry.part_at(line, x)
		if not part.is_empty():
			return {"line": i, "part": part, "gap": gap}
	return {}


## Where to leave the ground for `next`: [soonest, best, latest] in metres before it.
func window(next: Dictionary) -> Array[float]:
	var throw := _throw(next)
	var reach: float = throw.y * maxf(speed, 6.0)
	return [reach * 0.70, reach * 0.36, reach * 0.24]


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


func _gallop(delta: float) -> void:
	_asked = maxf(_asked - delta, 0.0)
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
	var side := RaceCountry.half_at(at.y) - 1.5
	if absf(at.x) > side:
		at.x = clampf(at.x, -side, side)
		if at.y < 1220.0:
			speed *= 1.0 - 0.5 * delta
		way = move_toward(way, (0.12 if at.y < 1220.0 else 0.30) * signf(at.x), 1.6 * delta)
	_cross(was, x_was)
	if lift < 1.0:
		_meet_things()


func _run(delta: float) -> void:
	ground_now = country.ground(at.x, at.y)
	var climb := country.slope(at.x, at.y, way)
	var blown := smoothstep(0.22, 0.0, wind)
	var pushing := maxf(drive, 0.0) if not loose else 0.0
	var target := (CRUISE + PUSH * pushing * (1.0 - 0.75 * blown) - HOLD * maxf(-drive, 0.0) - 1.3 * blown + spare) * fit
	target *= GOING[ground_now]
	target -= clampf(climb, -0.16, 0.2) * (17.0 if climb > 0.0 else 12.0)
	target += boost + 0.7 * cover
	boost = move_toward(boost, 0.0, 1.5 * delta)
	target *= 1.0 - 0.10 * absf(steer)
	speed = move_toward(speed, target, (3.6 if speed < target else (7.0 if ground_now == RaceCountry.Ground.WATER else 2.6)) * delta)
	var cost := 0.020 + 0.088 * pushing + 0.25 * maxf(climb, 0.0) + (0.05 if ground_now == RaceCountry.Ground.PLOUGH else 0.0)
	cost -= 0.052 + 0.045 * cover + 0.075 * maxf(-drive, 0.0)
	wind = clampf(wind - cost * delta, 0.0, 1.0)
	way += steer * TURN * delta
	if absf(steer) < 0.05:
		way = move_toward(way, 0.0, 0.22 * delta)
	way = clampf(way, -0.85, 0.85)
	pose.phase = _tread(delta)
	if ground_now == RaceCountry.Ground.WATER or ground_now == RaceCountry.Ground.FORD:
		_wade -= delta
		if _wade <= 0.0:
			_wade = 0.13
			splashed.emit(0.5 if ground_now == RaceCountry.Ground.FORD else 0.8)


## Moves the stride on and says when each foot comes down.
func _tread(delta: float) -> float:
	var length := clampf(2.7 + 0.29 * speed, 3.2, 6.9)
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
	var top := 0.62 * tall + 0.30
	top *= 0.80 + 0.20 * smoothstep(0.0, 0.25, wind)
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
	if _asked > 0.0:
		var far: float = next.get("gap", INF)
		# From much too far off the horse waits for the fence: a press never throws away a whole approach.
		if far < window({"part": next.part})[0] * 1.45 if not next.is_empty() else true:
			_asked = 0.0
			_leave(next, false)
			return
	if next.is_empty() or next.gap > PROP + speed * 0.045:
		return
	if next.part[2] == &"water":
		return  # Untold, it goes in.
	_leave(next, true)


func _leave(next: Dictionary, helped_itself: bool) -> void:
	var throw := _throw(next)
	var quality := 0.4
	if not next.is_empty():
		var share: float = next.gap / maxf(throw.y * speed, 1.0)
		quality = clampf(1.0 - absf(share - 0.36) / (0.13 if share < 0.36 else 0.24), 0.0, 1.0)
		if helped_itself or share < 0.22:
			# Too near to stand back: it goes straight up and the pace is gone.
			quality = 0.0
			speed *= 0.62 if helped_itself else 0.80
			throw.x = maxf(throw.x, sqrt(2.0 * G * (0.62 * float(next.part[3]) + 0.42)))
			throw.y = 2.0 * throw.x / G
			boost = 0.0
			if helped_itself:
				propped.emit()
	last_quality = quality
	if not next.is_empty():
		form = lerpf(form, quality, 0.34)
	airborne = true
	_flown = 0.0
	_up = throw.x
	_airtime = throw.y
	lift = 0.01
	pose.impact = clampf(throw.x / 5.5, 0.3, 1.0)
	took_off.emit(&"" if next.is_empty() else next.part[2])


func _fly(delta: float) -> void:
	_flown += delta
	var here := country.height(at.x, at.y)
	var gone := _base - here  # the ground falling away under it
	_up -= G * delta
	lift += _up * delta + clampf(gone, -0.4, 0.4)
	way += steer * TURN * 0.22 * delta
	if lift <= 0.0 and _flown > 0.12:
		lift = 0.0
		airborne = false
		pose.phase = 0.3
		var impact := clampf(-_up / 7.5, 0.2, 1.0)
		pose.impact = impact
		pose.since_landing = 0.0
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
	var soft := kind == &"brush" or kind == &"bullfinch" or kind == &"ditch"
	if missed > (0.80 if soft else 0.42):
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
		boost = maxf(boost, 1.1 + 1.9 * last_quality)
		wind = minf(wind + 0.035 * last_quality, 1.0)
	else:
		clean_run = 0


func _fall() -> void:
	if loose:
		speed *= 0.5
		return
	down = DOWN_FOR
	form = 0.0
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
	at.y += speed * delta
	if down <= 0.0:
		down = 0.0
		speed = 5.0
		way = 0.0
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
	pose.turn = lerpf(pose.turn, steer * 0.6, 1.0 - exp(-6.0 * delta))
	pose.lean = lerpf(pose.lean, steer * 0.16 - shove * 0.02, 1.0 - exp(-6.0 * delta))
	pose.seat = drive
	pose.effort = 1.0 - wind
	pose.ears = lerpf(0.6, -0.7, clampf(drive, 0.0, 1.0))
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
