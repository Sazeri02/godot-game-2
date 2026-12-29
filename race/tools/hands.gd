extends RefCounted
## A person at the keys, more or less good at it. Goes for the nearest way, pushes when there is wind to spend.
var off := 0.12  ## seconds the jump is out by, one time in three more
var forget := 0.04
var rng := RandomNumberGenerator.new()
var rival: RaceRival
var _seen := -1
var _err := 0.0
var _skip := false
var greedy := false

func _init(skill: String, luck: int) -> void:
	rng.seed = luck * 31 + 7
	match skill:
		"good": off = 0.05; forget = 0.0
		"dozy": off = 0.22; forget = 0.15
		"none": forget = 1.0
		"greedy": greedy = true

func ride(horse: RaceHorse) -> void:
	if rival == null:
		rival = RaceRival.new(horse, {"who": "you", "nerve": 0.7, "eye": 1.0, "early": 0.5, "barge": 0.6, "fit": 1.0}, rng.randi())
	rival._choose()
	rival._steer([] as Array[RaceHorse])
	horse.steer = signf(horse.steer) * float(absf(horse.steer) > 0.35)
	var left := 1.0 - horse.at.y / RaceCountry.FINISH
	if greedy or left < 0.22 or horse.at.y < 50.0:
		horse.drive = 1.0
	elif horse.wind > 0.72:
		horse.drive = 1.0
	elif horse.wind < 0.52:
		horse.drive = 0.0
	var next := horse.ahead()
	if next.is_empty() or horse.airborne:
		return
	if next.line != _seen:
		_seen = next.line
		_err = rng.randfn(0.0, off)
		_skip = rng.randf() < forget
	if not _skip and next.gap <= horse.window(next)[1] + _err * horse.speed:
		horse.jump()
