class_name RaceRival
extends RefCounted
## Somebody else's hands. Picks a way over every line, meets it well or badly, and rides a finish.

var horse: RaceHorse
var who := ""
## nerve: 0 looks for the low place, 1 goes straight on. eye: how well fences are met. early: how much is spent
## in the first half. barge: goes where it wants and minds who is there.
var nerve := 0.5
var eye := 0.7
var early := 0.5
var barge := 0.3

var _rng := RandomNumberGenerator.new()
var _line := -1
var _aim := 0.0
var _off := 0.0  ## metres this fence will be met wrong by
var _bad_one := -1  ## the fence this one is going to get badly wrong today, if any
var _ride := 0
var _sway := 0.0
var _station := 0.0  ## metres in front of the player
var _until := 0.0
var duel := false  ## sent up by the race to keep whoever leads honest


func _init(ridden: RaceHorse, about: Dictionary, luck: int) -> void:
	horse = ridden
	who = about.who
	nerve = about.nerve
	eye = about.eye
	early = about.early
	barge = about.barge
	horse.fit = about.fit
	_rng.seed = luck
	_aim = horse.at.x
	if _rng.randf() < lerpf(0.55, 0.05, eye):
		_bad_one = _rng.randi_range(3, RaceCountry.LINES.size() - 1)
	_ride = _rng.randi() % 3
	_sway = _rng.randf() * TAU


func think(others: Array[RaceHorse], player: RaceHorse) -> void:
	var s := horse.at.y
	if horse.loose:
		_sway += 0.004
		horse.steer = clampf((sin(_sway * 3.0) * 0.22 - horse.way) * 2.0, -0.6, 0.6)
		horse.drive = 0.0
	else:
		_pace(s, player)
		_choose()
		_steer(others)
	_jump()


func _pace(s: float, player: RaceHorse) -> void:
	var done := s / RaceCountry.FINISH
	var keep := lerpf(0.55, 0.22, early) * (1.0 - smoothstep(0.80, 0.98, done))
	horse.drive = 0.9 if horse.wind > keep + 0.12 else (0.0 if horse.wind > keep - 0.1 else -0.35)
	if s < 60.0:
		horse.drive = 1.0
	# A field that spreads out is five people out for a hack. Until the last quarter everybody has a place near
	# the player, further up or further back as the ride goes, and drifts to another one now and then.
	_until -= 1.0 / 60.0
	if _until <= 0.0:
		_until = _rng.randf_range(7.0, 16.0)
		_station = _rng.randf_range(-7.0, 9.0)
	var gap := s - player.at.y
	# They close up for the last fences, so that the finish is there to be ridden for.
	var wanted := 1.2 if duel else _station * lerpf(1.0, 0.45, smoothstep(0.66, 0.84, done)) + lerpf(9.0, lerpf(1.0, -9.0, smoothstep(0.70, 0.88, done)), player.form) - 3.5 * smoothstep(0.80, 0.92, done)
	horse.spare = clampf((wanted - gap) / 9.0, -1.5, 1.9) * lerpf(1.0, 0.22, smoothstep(0.90, 0.985, done))
	# Somebody new to this must not be left alone in a field either.
	if gap > 13.0:
		horse.spare -= clampf((gap - 13.0) / 12.0, 0.0, 1.0) * 2.0 * lerpf(1.0, 0.4, smoothstep(0.90, 0.985, done))
	if duel:
		horse.spare = clampf((wanted - gap) / 3.5, -1.0, 3.6) * lerpf(1.0, 0.3, smoothstep(0.93, 0.985, done))
	if gap < -60.0:
		horse.spare = 2.6


func _choose() -> void:
	if horse._line == _line or horse._line >= RaceCountry.LINES.size():
		return
	_line = horse._line
	_off = _rng.randfn(0.0, lerpf(3.0, 0.8, eye))
	if _line == _bad_one:
		_off = _rng.randf_range(6.2, 7.2)
	var line := RaceCountry.LINES[_line]
	var best := INF
	var spots: Array = line.parts.duplicate()
	# Open places count too, and are the first thing a careful rider sees.
	var from := -RaceCountry.HALF
	for part: Array in line.parts:
		if part[0] - from > 2.0:
			spots.append([from, part[0], &"", 0.0])
		from = part[1]
	if RaceCountry.HALF - from > 2.0:
		spots.append([from, RaceCountry.HALF, &"", 0.0])
	for part: Array in spots:
		var edge := minf(1.6, (part[1] - part[0]) * 0.45)
		var x := clampf(horse.at.x + _rng.randf_range(-7.0, 7.0), part[0] + edge, part[1] - edge)
		var fear: float = part[3] * part[3] * lerpf(30.0, 6.0, nerve)
		var cost := absf(x - horse.at.x) + fear + absf(x) * 0.7 * smoothstep(900.0, 1150.0, line.s) + _rng.randf() * 4.0
		if cost < best:
			best = cost
			_aim = x


func _steer(others: Array[RaceHorse]) -> void:
	var s := horse.at.y
	var aim := _aim
	var far := 24.0
	if RaceCountry.in_wood(s + 14.0):
		var nearest := INF
		if s < 688.0:
			for ride in 3:
				var off := absf(RaceCountry.ride_at(ride, 700.0) - horse.at.x)
				if off < nearest:
					nearest = off
					_ride = ride
		aim = RaceCountry.ride_at(_ride, s + 13.0)
		far = 13.0
	elif _line < RaceCountry.LINES.size():
		far = clampf(RaceCountry.LINES[_line].s - s, 16.0, 60.0)
	else:
		aim = clampf(horse.at.x * 0.6, -6.0, 6.0)
		far = 40.0
	# Round what stands in the field.
	for thing in horse.country.things:
		var ds: float = thing.s - s
		if ds < 1.0 or ds > 22.0:
			continue
		var pass_x := lerpf(horse.at.x, aim, clampf(ds / far, 0.0, 1.0))
		if absf(thing.x - pass_x) < thing.r + 1.2:
			aim = thing.x + (thing.r + 1.8) * (1.0 if pass_x >= thing.x else -1.0)
			far = maxf(ds, 5.0)
			break
	for other in others:
		if other == horse:
			continue
		var gap := other.at - horse.at
		if gap.y > 1.5 and gap.y < 9.0 and absf(gap.x) < 1.3 and other.speed < horse.speed + 0.4:
			aim = other.at.x - (1.9 if gap.x > 0.0 else -1.9)
			far = maxf(gap.y, 5.0)
		elif absf(gap.y) < 2.2 and absf(gap.x) < 1.7 and barge < 0.6:
			aim -= signf(gap.x) * 1.5 * (1.0 - barge)
	var wanted := clampf(-atan2(aim - horse.at.x, far), -0.6, 0.6)
	horse.steer = clampf((wanted - horse.way) * 4.0, -1.0, 1.0)


func _jump() -> void:
	var next := horse.ahead()
	if next.is_empty() or horse.airborne:
		return
	if next.gap <= horse.window(next)[1] + _off:
		horse.jump()
