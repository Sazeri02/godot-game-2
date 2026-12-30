class_name RaceRival
extends RefCounted
## Somebody else's hands. Picks a way over every line, meets it well or badly, and rides a finish.

## Races the player has won, up to 5. Word gets round, and better people turn up.
static var grade := 0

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
var _early := 4.0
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
	horse.fit = about.get("fit", 1.0)
	_rng.seed = luck
	_aim = horse.at.x
	if _rng.randf() < lerpf(0.55, 0.05, eye):
		_bad_one = _rng.randi_range(3, RaceCountry.LINES.size() - 1)
	_ride = _rng.randi() % 3
	_sway = _rng.randf() * TAU
	_early = 8.0 * eye


func think(others: Array[RaceHorse], player: RaceHorse) -> void:
	var s := horse.at.y
	if horse.loose:
		_sway += 0.004
		horse.steer = clampf((sin(_sway * 3.0) * 0.22 - horse.way) * 2.0, -0.6, 0.6)
	else:
		_pace(s, player)
		_choose()
		_steer(others)
	_jump()


func _pace(s: float, player: RaceHorse) -> void:
	var done := s / RaceCountry.FINISH
	# A field that spreads out is five people out for a hack. Until the last quarter everybody has a place near
	# the player, further up or further back as the ride goes, and drifts to another one now and then.
	_until -= 1.0 / 60.0
	if _until <= 0.0:
		_until = _rng.randf_range(9.0, 18.0)
		_station = _rng.randf_range(-7.0, 8.0)
	var gap := s - player.at.y
	# How well somebody is riding is worth places all the way, and the race at the end.
	var wanted := lerpf(2.5, lerpf(0.4, -3.5, smoothstep(0.8, 0.97, done)), player.form) if duel else _station + lerpf(11.0, lerpf(1.0, -13.0, smoothstep(0.4, 0.92, done)), player.form)
	wanted += 1.7 * grade
	horse.spare = 0.2 + 0.12 * grade + clampf((wanted - gap) / 5.0, -4.0, 2.8) * lerpf(1.0, 0.3, smoothstep(0.90, 0.985, done))
	# Somebody new to this must not be left alone in a field either.
	if gap > 13.0:
		horse.spare -= clampf((gap - 13.0) / 9.0, 0.0, 1.0) * 4.0 * lerpf(1.0, 0.4, smoothstep(0.90, 0.985, done))
	if gap < -45.0:
		horse.spare = 5.0


func _choose() -> void:
	if horse._line == _line or horse._line >= RaceCountry.LINES.size():
		return
	_line = horse._line
	_off = clampf(_rng.randfn(0.0, lerpf(2.4, 0.7, eye) * (1.0 - 0.1 * grade)), -2.6, 4.0)
	if _line == _bad_one:
		_off = -99.0
	var line := RaceCountry.LINES[_line]
	var best := INF
	var spots: Array = line.parts.duplicate()
	# Open places count too, and are the first thing a careful rider sees.
	var from := -RaceCountry.HALF
	var across: float = RaceCountry.room(line.s) * line.square
	for part: Array in line.parts:
		if part[0] - from > 2.0:
			spots.append([from, part[0], &"", 0.0])
		from = part[1]
	if RaceCountry.HALF - from > 2.0:
		spots.append([from, RaceCountry.HALF, &"", 0.0])
	for part: Array in spots:
		var edge := minf(1.6, (part[1] - part[0]) * 0.45)
		var here := horse.at.x - RaceCountry.middle(horse.at.y) + float(line.mid)
		var lowest := maxf(part[0] + edge, line.mid - across + 1.6)
		var x := clampf(lerpf(here, _rng.randf_range(lowest, minf(part[1] - edge, line.mid + across - 1.6)), 0.55), part[0] + edge, part[1] - edge)
		var fear: float = part[3] * part[3] * lerpf(30.0, 6.0, nerve)
		var cost := absf(x - here) + fear + _rng.randf() * 4.0
		if cost < best:
			best = cost
			_aim = x


func _steer(others: Array[RaceHorse]) -> void:
	var s := horse.at.y
	# Towards the chosen place, round the bends between here and there and close to the inside of them.
	var far := 15.0
	var to := s + far
	var aim := RaceCountry.middle(to)
	var side := horse.at.x - RaceCountry.middle(s)
	if _line < RaceCountry.LINES.size():
		var line := RaceCountry.LINES[_line]
		var left: float = line.s - s
		side = lerpf(side, _aim - line.mid, clampf(far / maxf(left, far), 0.0, 1.0))
		if left > 26.0:
			side += 5.0 * signf(aim - RaceCountry.middle(to + 16.0) + aim - RaceCountry.middle(to - 16.0)) * -0.12
	aim += side * 0.93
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
	elif _line >= RaceCountry.LINES.size():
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
	var limit := RaceCountry.middle(s + far)
	var out := RaceCountry.out_at(s + far) - 1.2
	aim = clampf(aim, limit - out, limit + out)
	var wanted := clampf(-atan2(aim - horse.at.x, far), -1.1, 1.1)
	horse.steer = clampf((wanted - horse.way) * 4.0, -1.0, 1.0)


func _jump() -> void:
	var next := horse.ahead()
	if next.is_empty() or horse.airborne:
		# Taken up for the sharp bends, and sent on out of them.
		horse.hold = absf(horse.steer) > 0.55 and not horse.airborne and horse._line != _bad_one
		return
	if _line == _bad_one and next.gap < 22.0:
		horse.hold = false
	elif next.gap < 11.0 + _early and next.gap > RaceCountry.TAKE_OFF + _off:
		horse.hold = true
	elif next.gap <= RaceCountry.TAKE_OFF + _off:
		horse.hold = false
	else:
		horse.hold = absf(horse.steer) > 0.55
