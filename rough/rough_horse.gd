class_name RoughHorse
extends Node3D
## A horse that goes where it is pointed, for the rough games. It knows nothing about any of them.

signal footfall(leg: StringName, strength: float)
signal took_off
signal landed(impact: float)

const G := 11.0
const FEET := {&"lh": 0.0, &"rh": 0.12, &"lf": 0.32, &"rf": 0.45}

var visual: ModelHorse
var pose := HorsePose.new()
var way := 0.0  ## radians left of -Z
var speed := 0.0
var steer := 0.0  ## -1..1, positive left
var wanted := 0.0  ## metres a second it is trying for
var turn_rate := 1.9
var quickens := 6.0
var stops := 7.0
var lift := 0.0
var airborne := false
var ground := 0.0
var kick := 0.0  ## 1 as the heels go up, fading
var rear := 0.0
var sink := 0.0  ## how deep it is swimming
var tilt := 0.0  ## of the ground, along the way it faces
var up := 0.0
var strides_to_takeoff := 99.0  ## for the crowd, which holds its breath before a fence
var turning := 0.0
var _flown := 0.0
var _airtime := 1.0
var _was := 0.0
var _surge := 0.0


static func make(coat: StringName, ridden := true) -> RoughHorse:
	var horse := RoughHorse.new()
	var was := HorseRoster.chosen
	HorseRoster.chosen = coat
	horse.visual = ModelHorse.new()
	horse.add_child(horse.visual)
	horse.set_meta(&"coat", coat)
	horse.set_meta(&"ridden", ridden)
	horse.ready.connect(func() -> void:
		horse.visual._model.wear(coat)
		horse.visual._model.rider_visible = ridden)
	HorseRoster.chosen = was
	return horse


func ahead() -> Vector3:
	return Vector3(-sin(way), 0, -cos(way))


func side() -> Vector3:
	return Vector3(cos(way), 0, -sin(way))


func jump(high: float) -> void:
	if airborne:
		return
	airborne = true
	up = sqrt(2.0 * G * high)
	_airtime = 2.0 * up / G
	_flown = 0.0
	pose.impact = clampf(up / 5.5, 0.3, 1.0)
	took_off.emit()


func step(delta: float) -> void:
	turning = move_toward(turning, clampf(steer, -1.0, 1.0), 8.0 * delta)
	speed = move_toward(speed, wanted, (quickens if speed < wanted else stops) * delta)
	way = wrapf(way + turning * turn_rate * (0.55 if airborne else 1.0) * delta, -PI, PI)
	position += ahead() * speed * delta
	if airborne:
		_flown += delta
		up -= G * delta
		lift += up * delta
		if lift <= 0.0:
			lift = 0.0
			airborne = false
			pose.phase = 0.3
			pose.impact = clampf(-up / 7.5, 0.2, 1.0)
			pose.since_landing = 0.0
			landed.emit(pose.impact)
	position.y = ground + lift - sink
	kick = move_toward(kick, 0.0, delta * 2.2)
	draw(delta)


func draw(delta: float) -> void:
	var tip := atan(tilt)
	if airborne:
		tip = clampf(atan2(up, maxf(speed, 5.0)) * 0.55, -0.42, 0.42)
	# Heels over head and back: the forehand stays where it is.
	var buck := sin(PI * clampf(kick, 0.0, 1.0))
	rotation.y = way
	rotation.x = lerp_angle(rotation.x, tip - 0.62 * buck + 0.7 * rear, 1.0 - exp(-delta * (22.0 if kick > 0.0 else 8.0)))
	position.y = ground + lift - sink + 0.42 * buck + 0.5 * rear
	if not airborne:
		var length := clampf(2.7 + 0.29 * speed, 1.7, 6.9) if speed > 3.0 else 1.8
		pose.stride_length = length
		var before := pose.phase
		var after := before + maxf(speed, 2.2 if sink > 0.3 else 0.0) / length * delta
		if speed > 1.0:
			for leg: StringName in FEET:
				var beat: float = FEET[leg]
				if (before <= beat and after > beat) or after > 1.0 + beat:
					footfall.emit(leg, clampf(speed / 15.0, 0.1, 1.0))
		pose.phase = fposmod(after, 1.0)
		pose.since_landing += delta
	_surge = lerpf(_surge, (speed - _was) / delta, 0.1)
	_was = speed
	pose.speed = speed
	pose.surge = _surge
	pose.airborne = airborne
	pose.airtime = _airtime
	pose.flight = clampf(_flown / _airtime, 0.0, 1.0) if airborne else 0.0
	pose.turn = lerpf(pose.turn, turning * 0.8, 1.0 - exp(-9.0 * delta))
	pose.lean = lerpf(pose.lean, turning * 0.26 * clampf(speed / 7.0, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	pose.effort = lerpf(pose.effort, clampf(speed / 13.0, 0.0, 1.0), delta * 0.2)
	pose.stumble = move_toward(pose.stumble, 0.0, delta * 0.9)
	if speed < 0.4 and sink < 0.3:
		pose.gait = HorsePose.Gait.HALT
	elif speed < 2.8 and sink < 0.3:
		pose.gait = HorsePose.Gait.WALK
	elif speed < 8.5:
		pose.gait = HorsePose.Gait.CANTER
	else:
		pose.gait = HorsePose.Gait.GALLOP
	visual.apply_pose(pose, delta)
