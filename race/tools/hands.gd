extends RefCounted
## A person at the keys, more or less good at it. Sees things late, presses for a while and lets go more or less right.
var off := 0.07  ## seconds the letting go is out by
var forget := 0.04
var rng := RandomNumberGenerator.new()
var rival: RaceRival
var bends := true  ## knows that holding brings her round
var _seen := -1
var _err := 0.0
var _skip := false
var _steer := 0.0
var _wait := 0


func _init(skill: String, luck: int) -> void:
	rng.seed = luck * 31 + 7
	match skill:
		"good": off = 0.04; forget = 0.0
		"dozy": off = 0.16; forget = 0.15; bends = false
		"none": forget = 1.0; bends = false


func ride(horse: RaceHorse) -> void:
	if rival == null:
		rival = RaceRival.new(horse, {"who": "you", "nerve": 0.8, "eye": 1.0, "early": 0.5, "barge": 0.6}, rng.randi())
		rival._bad_one = -1
	rival._choose()
	# Keys are down or up, and fingers do not change their minds more than a few times a second.
	_wait -= 1
	if _wait <= 0:
		rival._steer([] as Array[RaceHorse])
		var now := signf(horse.steer) * float(absf(horse.steer) > 0.35)
		if now != _steer:
			_steer = now
			_wait = 7
	horse.steer = _steer
	var next := horse.ahead()
	var turning := bends and absf(horse.way - RaceCountry.heading(horse.at.y + 12.0)) > 0.3
	if next.is_empty() or horse.airborne:
		horse.hold = turning and not horse.airborne
		return
	if next.line != _seen:
		_seen = next.line
		_err = rng.randfn(0.0, off)
		_skip = rng.randf() < forget
	if _skip:
		horse.hold = false
	elif next.gap <= RaceCountry.TAKE_OFF + _err * horse.speed:
		horse.hold = false
	else:
		horse.hold = turning or next.gap < 17.0
