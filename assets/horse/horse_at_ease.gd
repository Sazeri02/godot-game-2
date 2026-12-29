class_name HorseAtEase
extends RefCounted
## What a horse does with itself while it stands: fidgets, leans into a hand on its neck, and gets curious
## about the fence it has just stopped at. HorseLife asks for these numbers and turns the bones.

## Habits, and how long each takes. The same one never comes twice running.
const HABITS := {&"look": 3.4, &"stretch": 4.2, &"toss": 1.3, &"rub": 3.0, &"chew": 2.6, &"sigh": 1.0}
const WORRIED: Array[StringName] = [&"look", &"toss", &"chew"]

var stroke := 0.0  ## the hand on the neck, eased in and out
var slide := 0.0  ## 0 at the withers, 1 up behind the ears
var lift := 0.0  ## how far the hand is off the coat on its way back up
var calm := 0.0  ## builds while it is stroked, and takes a while to wear off
var curious := 0.0  ## reaching its nose toward what it stopped at
var lower := 0.0  ## radians the whole neck comes down
var poke := 0.0  ## radians the nose goes forward
var turn := 0.0  ## radians to the left
var tilt := 0.0
var chew := 0.0
var began := false  ## true for the frame in which a new stroke down the neck begins
var blow := false  ## true for the one frame it wants to snort

var _habit := &""
var _done := &""
var _at := 0.0
var _side := 1.0
var _wait := 2.5
var _path := 0.0
var _peak := 0.0
var _stopped := false
var _lick := 0.0
var _was_stroked := false


func live(pose: HorsePose, asked: float, doubt: float, delta: float) -> void:
	blow = false
	var standing := pose.gait == HorsePose.Gait.HALT and not pose.airborne
	stroke = move_toward(stroke, clampf(asked, 0.0, 1.0) if standing else 0.0, delta / 0.45)
	calm = move_toward(calm, stroke, delta / (2.2 if stroke > calm else 5.0))
	_hand(delta)
	_relief()
	_curiosity(pose, standing, doubt, delta)
	_fidget(standing, doubt, delta)
	_lick = maxf(_lick - delta, 0.0)
	chew = maxf(chew, smoothstep(0.0, 0.3, _lick))
	lower += 0.42 * smoothstep(0.0, 1.0, calm) + 0.50 * curious
	lower = minf(lower, 0.8)
	poke += 0.12 * calm + 0.62 * curious


## Down the neck with the lie of the coat, then a little quicker back up. No two strokes are quite as long.
func _hand(delta: float) -> void:
	began = false
	if stroke <= 0.0:
		_path = 0.0
		return
	var before := floorf(_path)
	began = _path == 0.0
	_path += delta / (1.9 + 0.35 * sin(floorf(_path) * 2.4))
	began = began or floorf(_path) > before
	var t := fposmod(_path, 1.0)
	var down := smoothstep(0.0, 0.62, t)
	var up := smoothstep(0.62, 1.0, t)
	var reach := 0.85 + 0.15 * sin(floorf(_path) * 1.7)
	slide = reach * (1.0 - down + up)
	lift = sin(PI * clampf((t - 0.62) / 0.38, 0.0, 1.0))


## When the hand goes and it has settled, it lets go of the worry: a long blow, or licking and chewing.
func _relief() -> void:
	if stroke > 0.5:
		_was_stroked = true
	elif _was_stroked and stroke < 0.05:
		_was_stroked = false
		if calm > 0.35:
			if randf() < 0.5:
				blow = true
			else:
				_lick = 2.4


func _curiosity(pose: HorsePose, standing: bool, doubt: float, delta: float) -> void:
	if pose.refusing:
		_stopped = true
		_peak = maxf(_peak, doubt)
	elif not standing and pose.gait > HorsePose.Gait.WALK:
		_stopped = false
		_peak = 0.0
	if _stopped:
		_peak = maxf(_peak, doubt)
	var wanted := 0.0
	if _stopped and standing and _peak > 0.1:
		wanted = 1.0 - smoothstep(_peak * 0.35, _peak * 0.85, doubt)
	curious = move_toward(curious, wanted, delta / (1.8 if wanted > curious else 0.5))


func _fidget(standing: bool, doubt: float, delta: float) -> void:
	lower = 0.0
	poke = 0.0
	turn = 0.0
	tilt = 0.0
	chew = 0.0
	if not standing:
		_habit = &""
		_wait = randf_range(1.5, 3.0)
		return
	if _habit == &"":
		_wait -= delta
		if _wait > 0.0 or stroke > 0.0 or curious > 0.3:
			return
		var choice: Array = (WORRIED if doubt > 0.4 else HABITS.keys()).filter(
				func(each: StringName) -> bool: return each != _done)
		_habit = choice.pick_random()
		_done = _habit
		_at = 0.0
		_side = -1.0 if randf() < 0.5 else 1.0
		blow = _habit == &"sigh"
	_at += delta / HABITS[_habit]
	if _at >= 1.0:
		_habit = &""
		_wait = randf_range(1.2, 5.5)
		return
	var held := smoothstep(0.0, 0.28, _at) * (1.0 - smoothstep(0.70, 1.0, _at)) * (1.0 - stroke)
	match _habit:
		&"look":
			turn = 0.75 * _side * held
			lower = -0.10 * held
		&"stretch":
			lower = 0.85 * held
			poke = 0.45 * held
		&"toss":
			lower = -0.30 * sin(_at * TAU * 2.0) * sin(PI * _at)
			poke = 0.20 * sin(_at * TAU * 2.0) * sin(PI * _at)
		&"rub":
			lower = 0.70 * held + 0.05 * sin(_at * 40.0) * held
			turn = 0.55 * _side * held
			tilt = 0.25 * _side * held
		&"chew":
			chew = held
