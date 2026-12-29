class_name RaceCountry
extends RefCounted
## The ground between the two churches: how high it lies, what it is made of and what stands in the way.
## `s` is metres from the start towards the far steeple (world -Z), `x` metres to the right of the straight line.

const FINISH := 1296.0
const HALF := 36.0  ## beyond this there is thorn and wire on both sides
const LEDGE := Vector2(826.0, 1.7)  ## where the ground drops out of the wood, and how far

enum Ground { TURF, PLOUGH, STUBBLE, LANE, FORD, WATER, LEAVES }

## Things to jump. `s` is where the line crosses the middle, `tilt` metres on per metre to the right, `wave`
## how much it wanders. `parts` are [from x, to x, kind, height], left to right; what is not covered is open.
const LINES: Array[Dictionary] = [
	{"s": 88.0, "tilt": 0.03, "wave": 0.6, "parts": [[-36.0, 36.0, &"brush", 1.15]]},
	{"s": 150.0, "tilt": -0.08, "wave": 0.8, "parts": [[-36.0, -12.0, &"rails", 1.15], [-12.0, 10.0, &"brush", 1.4], [10.0, 36.0, &"rails", 1.05]]},
	{"s": 232.0, "tilt": 0.14, "wave": 1.2, "parts": [[-36.0, -27.0, &"wall", 1.25], [-27.0, -22.0, &"wall", 0.7], [-22.0, 36.0, &"wall", 1.25]]},
	{"s": 322.0, "tilt": 0.05, "wave": 0.5, "parts": [[-36.0, 36.0, &"brush", 1.1]]},
	{"s": 350.0, "tilt": 0.05, "wave": 0.5, "parts": [[-36.0, 36.0, &"brush", 1.3]]},
	{"s": 412.0, "tilt": 0.0, "wave": 0.4, "parts": [[-36.0, 36.0, &"rails", 1.0]]},
	{"s": 476.0, "tilt": -0.05, "wave": 1.8, "parts": [[-36.0, 24.5, &"water", 0.3], [28.5, 36.0, &"water", 0.3]]},
	{"s": 560.0, "tilt": 0.10, "wave": 1.0, "parts": [[-36.0, 4.0, &"wall", 1.2], [4.0, 36.0, &"brush", 1.35]]},
	{"s": 630.0, "tilt": 0.06, "wave": 0.8, "parts": [[-36.0, -28.0, &"bullfinch", 1.25], [-24.0, 10.0, &"bullfinch", 1.25], [10.0, 17.0, &"rails", 1.4], [17.0, 36.0, &"bullfinch", 1.25]]},
	{"s": 742.0, "tilt": 0.0, "wave": 0.0, "parts": [[-28.0, -15.0, &"log", 0.95], [-2.0, 9.0, &"log", 1.1], [18.0, 32.0, &"log", 0.85]]},
	{"s": 822.0, "tilt": 0.0, "wave": 0.0, "parts": [[-36.0, -6.0, &"rails", 1.15], [-6.0, 6.0, &"log", 1.25], [6.0, 36.0, &"rails", 1.15]]},
	{"s": 902.0, "tilt": 0.0, "wave": 0.0, "parts": [[-31.0, -17.0, &"bales", 1.1], [-8.0, 9.0, &"bales", 1.1], [18.0, 30.0, &"bales", 1.1]]},
	{"s": 968.0, "tilt": -0.03, "wave": 0.4, "parts": [[-36.0, 24.0, &"wall", 1.15], [28.0, 36.0, &"wall", 1.15]]},
	{"s": 998.0, "tilt": -0.03, "wave": 0.4, "parts": [[-36.0, -14.0, &"wall", 1.3], [-14.0, -8.0, &"wall", 0.9], [-8.0, 36.0, &"wall", 1.3]]},
	{"s": 1140.0, "tilt": 0.04, "wave": 0.6, "parts": [[-36.0, -31.0, &"ditch", 1.6], [-31.0, -25.0, &"brush", 1.0], [-25.0, 36.0, &"ditch", 1.6]]},
	{"s": 1216.0, "tilt": 0.0, "wave": 0.0, "parts": [[-36.0, -13.0, &"wall", 1.35], [-13.0, 13.0, &"brush", 1.35], [13.0, 36.0, &"wall", 1.35]]},
]
## How much ground a jump has to cover on the far side of the line, by kind.
const SPREAD := {&"water": 4.6, &"ditch": 1.0, &"bales": 1.2, &"brush": 0.5, &"bullfinch": 0.8}

const PROFILE: Array[Vector2] = [Vector2(-900, 48), Vector2(-300, 31), Vector2(-60, 25), Vector2(60, 24.5), Vector2(200, 19.5),
	Vector2(280, 16), Vector2(335, 8.5), Vector2(400, 4.5), Vector2(465, 2.0), Vector2(500, 2.2), Vector2(560, 7.0),
	Vector2(640, 17.0), Vector2(700, 21.0), Vector2(800, 23.5), Vector2(838, 22.8), Vector2(872, 17.5), Vector2(940, 11.5),
	Vector2(1010, 8.5), Vector2(1056, 4.6), Vector2(1086, 4.6), Vector2(1140, 10.0), Vector2(1216, 17.5), Vector2(1300, 25.0),
	Vector2(1360, 28.0), Vector2(1500, 26.0), Vector2(2300, 62.0)]

## Trunks, cattle and bales: [x, s, radius, kind]
var things: Array[Dictionary] = []
var _roll := FastNoiseLite.new()
var _hills := FastNoiseLite.new()


func _init() -> void:
	_roll.seed = 4
	_roll.frequency = 0.012
	_roll.fractal_octaves = 2
	_hills.seed = 9
	_hills.frequency = 0.0021
	_hills.fractal_octaves = 3
	_place_things()


static func world(x: float, s: float, y := 0.0) -> Vector3:
	return Vector3(x, y, -s)


## How far on a line lies at `x`.
static func line_at(line: Dictionary, x: float) -> float:
	return line.s + line.tilt * x + line.wave * sin(x * 0.055 + line.s)


static func part_at(line: Dictionary, x: float) -> Array:
	for part: Array in line.parts:
		if x >= part[0] and x < part[1]:
			return part
	return []


func height(x: float, s: float) -> float:
	var y := _along(s)
	var out := smoothstep(HALF + 10.0, 380.0, absf(x))
	y += _roll.get_noise_2d(x, s) * 3.4 * smoothstep(-20.0, 30.0, absf(s - 476.0) - 12.0)
	y += x * 0.022 * sin(s * 0.0061)
	if out > 0.0:
		y += (_hills.get_noise_2d(x, s) * 46.0 + 7.0) * out
	# The lane lies deep between its hedges.
	var lane := s - 336.5 - 0.05 * x
	y -= 1.35 * smoothstep(13.0, 9.5, absf(lane))
	# The brook in its bed, and the wide shallow water.
	y -= 1.15 * smoothstep(1.0, 0.0, absf(s - brook(x)) - 1.7)
	y -= 0.55 * smoothstep(12.0, 7.0, absf(s - 1071.0))
	if absf(x) < 120.0:
		y -= 0.9 * smoothstep(1.2, 0.3, absf(s - line_at(LINES[14], x) + 1.7)) * float(_kind_at(14, x) == &"ditch")
	# Out of the wood there is a step down.
	y -= LEDGE.y * smoothstep(-0.6, 0.6, s - LEDGE.x) * (1.0 - smoothstep(LEDGE.x + 14.0, LEDGE.x + 60.0, s))
	return y


func normal(x: float, s: float) -> Vector3:
	var e := 0.8
	return Vector3(height(x - e, s) - height(x + e, s), 2.0 * e, height(x, s + e) - height(x, s - e)).normalized()


## Rise per metre going straight on.
func slope(x: float, s: float, way := 0.0) -> float:
	var ahead := Vector2(-sin(way), cos(way)) * 3.0
	return (height(x + ahead.x, s + ahead.y) - height(x - ahead.x, s - ahead.y)) / 6.0


## How far out a horse can go. The run up to the church closes in between ropes.
static func half_at(s: float) -> float:
	return lerpf(HALF, 8.6, smoothstep(1222.0, 1284.0, s))


## The middle of the brook.
static func brook(x: float) -> float:
	return line_at(LINES[6], x) + 2.3


static func on_bridge(x: float) -> bool:
	return x > 24.5 and x < 28.5


func ground(x: float, s: float) -> Ground:
	if absf(s - brook(x)) < 2.4 and not on_bridge(x):
		return Ground.WATER
	if absf(s - 1071.0) < 9.0:
		return Ground.FORD
	if absf(s - 336.5 - 0.05 * x) < 3.2 or absf(s - 983.0 + 0.03 * x) < 4.5:
		return Ground.LANE
	if s > 374.0 and s < 452.0 and x > headland(s):
		return Ground.PLOUGH
	if s > 868.0 and s < 964.0:
		return Ground.STUBBLE
	if s > 690.0 and s < 818.0:
		return Ground.LEAVES
	return Ground.TURF


## What the ground looks like at one spot, 0..1 each: plough, stubble, leaves, mud, stones.
func cover(x: float, s: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var inside := 1.0 - smoothstep(HALF - 1.0, HALF + 2.0, absf(x))
	out[0] = smoothstep(373.0, 376.0, s) * smoothstep(453.0, 450.0, s) * smoothstep(headland(s) - 1.0, headland(s) + 1.0, x) * inside
	out[1] = smoothstep(864.0, 870.0, s) * smoothstep(966.0, 962.0, s) * inside
	out[2] = smoothstep(684.0, 694.0, s) * smoothstep(823.0, 816.0, s) * (1.0 - smoothstep(HALF + 14.0, HALF + 20.0, absf(x)))
	# Forty horses came through here on Saturday: earth where they took off and where they came down.
	var mud := 0.0
	for line in LINES:
		var off := s - line_at(line, x)
		if absf(off) > 14.0 or part_at(line, x).is_empty() and absf(off) > 9.0:
			continue
		var busy := 0.55 + 0.45 * sin(x * 0.31 + line.s * 1.7) * sin(x * 0.13 + line.s)
		if part_at(line, x).is_empty():
			mud = maxf(mud, 1.0 - absf(off) / 9.0 * 0.5)
		else:
			mud = maxf(mud, busy * maxf(exp(-pow((off + 3.4) / 1.9, 2.0)), exp(-pow((off - 5.2) / 2.3, 2.0))))
	mud = maxf(mud, 0.95 * smoothstep(5.0, 3.2, absf(s - 336.5 - 0.05 * x)) * (0.72 + 0.28 * sin((s - 0.05 * x) * 2.6)))
	if out[2] > 0.0:
		for ride in 3:
			mud = maxf(mud, 0.72 * smoothstep(3.4, 1.2, absf(x - ride_at(ride, s))) * out[2])
	mud = maxf(mud, 0.85 * smoothstep(4.0, 1.5, absf(absf(s - 1071.0) - 9.5)))
	mud = maxf(mud, 0.8 * smoothstep(4.6, 2.6, absf(s - brook(x))))
	mud = maxf(mud, 0.5 * smoothstep(9.0, 4.0, absf(s)) * smoothstep(14.0, 9.0, absf(x)))
	mud = maxf(mud, 0.62 * smoothstep(1220.0, 1240.0, s) * smoothstep(9.0, 3.0, absf(x - 2.0 * sin(s * 0.03))))
	out[3] = mud * inside
	out[4] = maxf(smoothstep(10.0, 8.0, absf(s - 1071.0)), smoothstep(4.8, 4.0, absf(s - 983.0 + 0.03 * x))) * inside
	return out


## Where the plough has left the grass alone.
static func headland(s: float) -> float:
	return -20.0 + 3.0 * sin(s * 0.05)


## The ways through the wood, left to right.
static func ride_at(which: int, s: float) -> float:
	var t := (s - 690.0) / 130.0
	match which:
		0: return -21.0 + 4.0 * sin(t * 5.0)
		1: return 3.0 + 5.0 * sin(t * 4.2 + 0.6)
		_: return 25.0 + 4.0 * sin(t * 5.5 + 2.0)


static func in_wood(s: float) -> bool:
	return s > 690.0 and s < 812.0


func _along(s: float) -> float:
	var i := 0
	while i < PROFILE.size() - 2 and s > PROFILE[i + 1].x:
		i += 1
	var a := PROFILE[i]
	var b := PROFILE[i + 1]
	var t := clampf((s - a.x) / (b.x - a.x), 0.0, 1.0)
	var before := PROFILE[maxi(i - 1, 0)]
	var after := PROFILE[mini(i + 2, PROFILE.size() - 1)]
	var width := b.x - a.x
	var in_slope := (b.y - before.y) / maxf(b.x - before.x, 1.0) * width
	var out_slope := (after.y - a.y) / maxf(after.x - a.x, 1.0) * width
	var t2 := t * t
	var t3 := t2 * t
	return (2 * t3 - 3 * t2 + 1) * a.y + (t3 - 2 * t2 + t) * in_slope + (3 * t2 - 2 * t3) * b.y + (t3 - t2) * out_slope


func _kind_at(line: int, x: float) -> StringName:
	var part := part_at(LINES[line], x)
	return &"" if part.is_empty() else part[2]


func _place_things() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	# The wood: trunks everywhere but on the rides.
	var tries := 0
	while things.size() < 130 and tries < 6000:
		tries += 1
		var x := rng.randf_range(-HALF - 14.0, HALF + 14.0)
		var s := rng.randf_range(692.0, 814.0)
		var clear := true
		for ride in 3:
			if absf(x - ride_at(ride, s)) < 3.9 + 0.9 * sin(s * 0.13 + ride):
				clear = false
		if not clear or _near(x, s, 3.4) or LINES.any(func(l: Dictionary) -> bool: return absf(line_at(l, x) - s) < 3.0):
			continue
		things.append({"x": x, "s": s, "r": rng.randf_range(0.22, 0.42), "kind": &"trunk"})
	for bale in 18:
		var x := rng.randf_range(-33.0, 33.0)
		var s := rng.randf_range(874.0, 948.0)
		if absf(s - 902.0) > 9.0 and not _near(x, s, 9.0):
			things.append({"x": x, "s": s, "r": 0.95, "kind": &"bale", "turn": rng.randf() * TAU})
	# Single oaks in the pastures.
	for spot: Vector2 in [Vector2(-19, 119), Vector2(17, 192), Vector2(-30, 205), Vector2(5, 276), Vector2(29, 290), Vector2(-20, 530), Vector2(12, 1034), Vector2(-14, 1104), Vector2(22, 1176)]:
		things.append({"x": spot.x, "s": spot.y, "r": 0.6, "kind": &"oak"})


func _near(x: float, s: float, apart: float) -> bool:
	for thing in things:
		if absf(thing.x - x) < apart and absf(thing.s - s) < apart and Vector2(thing.x - x, thing.s - s).length() < apart:
			return true
	return false
