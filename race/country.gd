class_name RaceCountry
extends RefCounted
## The ground between the two churches: how high it lies, what it is made of and what stands in the way.
## `s` is metres from the start towards the far steeple (world -Z), `x` metres to the right of the straight line.

const FINISH := 1296.0
const HALF := 36.0  ## beyond this there is thorn and wire on both sides
const TAKE_OFF := 5.6  ## metres before a fence, where the ground is worn
const LEDGE := Vector2(826.0, 1.7)  ## where the ground drops out of the wood, and how far

enum Ground { TURF, PLOUGH, STUBBLE, LANE, FORD, WATER, LEAVES }

## Where the way goes: s, and x of its middle. It runs straight on through every one of these and swings between.
const WAY: Array[Vector2] = [Vector2(-60, 0), Vector2(110, 0), Vector2(165, 20), Vector2(222, -20), Vector2(286, 20), Vector2(319, 8),
	Vector2(356, 8), Vector2(410, -18), Vector2(462, 10), Vector2(494, 10), Vector2(552, -20), Vector2(612, 18), Vector2(668, -7), Vector2(692, 6),
	Vector2(816, -2), Vector2(842, -2), Vector2(896, 20), Vector2(944, -12), Vector2(962, -5), Vector2(1004, -5), Vector2(1040, 14), Vector2(1058, 8),
	Vector2(1104, 8), Vector2(1150, -19), Vector2(1196, 13), Vector2(1228, 0), Vector2(1400, 0)]
## How much room there is to each side of the middle, square across the way.
const ROOM: Array[Vector2] = [Vector2(-60, 13), Vector2(60, 13), Vector2(125, 9.5), Vector2(300, 9.5), Vector2(330, 11), Vector2(480, 11), Vector2(530, 9.5),
	Vector2(650, 10), Vector2(688, 30), Vector2(818, 30), Vector2(850, 11), Vector2(950, 9.5), Vector2(1070, 11), Vector2(1100, 9.5), Vector2(1200, 9.5), Vector2(1230, 10.5),
	Vector2(1284, 8.6), Vector2(1400, 8.6)]

## Things to jump. `s` is where one crosses the middle of the way, which it always does squarely. `parts` are
## [from, to, kind, height], left to right, in shares of the room there is. The straight way on is over the big one.
const PLAN: Array[Dictionary] = [
	{"s": 90.0, "parts": [[-1.0, 1.0, &"brush", 1.30]]},
	{"s": 137.5, "parts": [[-1.0, 0.1, &"brush", 1.35], [0.1, 1.0, &"rails", 1.1]]},
	{"s": 193.5, "parts": [[-1.0, -0.45, &"wall", 0.95], [-0.45, 1.0, &"wall", 1.35]]},
	{"s": 254.0, "parts": [[-1.0, 0.35, &"brush", 1.85], [0.35, 1.0, &"brush", 1.25]]},
	{"s": 322.0, "parts": [[-1.0, 1.0, &"brush", 1.30]]},
	{"s": 350.0, "parts": [[-1.0, 1.0, &"brush", 1.50]]},
	{"s": 436.0, "parts": [[-1.0, -0.3, &"rails", 1.4], [-0.3, 1.0, &"rails", 1.1]]},
	{"s": 476.0, "parts": [[-1.0, 1.0, &"water", 0.3]]},
	{"s": 523.0, "parts": [[-1.0, 0.0, &"wall", 1.1], [0.0, 1.0, &"brush", 1.80]]},
	{"s": 582.0, "parts": [[-1.0, 0.2, &"bullfinch", 1.45], [0.2, 1.0, &"rails", 1.15]]},
	{"s": 640.0, "drop": 1.5, "parts": [[-1.0, -0.4, &"brush", 1.30], [-0.4, 1.0, &"brush", 1.95]]},
	{"s": 742.0, "x": [[-29.0, -13.0, &"log", 0.95], [-4.0, 10.0, &"log", 1.2], [17.0, 33.0, &"log", 0.85]]},
	{"s": 822.0, "x": [[-36.0, -8.0, &"rails", 1.2], [-8.0, 6.0, &"log", 1.35], [6.0, 36.0, &"rails", 1.2]]},
	{"s": 869.0, "parts": [[-1.0, 1.0, &"bales", 1.15]]},
	{"s": 920.0, "parts": [[-1.0, 0.1, &"bales", 1.1], [0.1, 1.0, &"brush", 1.80]]},
	{"s": 968.0, "parts": [[-1.0, 1.0, &"wall", 1.2]]},
	{"s": 998.0, "parts": [[-1.0, -0.4, &"wall", 0.95], [-0.4, 1.0, &"wall", 1.4]]},
	{"s": 1096.0, "parts": [[-1.0, 1.0, &"ditch", 1.55]]},
	{"s": 1127.0, "parts": [[-1.0, 0.0, &"bullfinch", 1.45], [0.0, 1.0, &"rails", 1.1]]},
	{"s": 1173.0, "parts": [[-1.0, -0.2, &"wall", 1.05], [-0.2, 1.0, &"brush", 1.85]]},
	{"s": 1240.0, "parts": [[-1.0, 1.0, &"brush", 1.55]]},
]
static var LINES: Array[Dictionary] = _lay_out()
static var BROOK := _first(&"water")
static var DITCH := _first(&"ditch")
## How much ground a jump has to cover on the far side of the line, by kind.
const SPREAD := {&"water": 4.6, &"ditch": 1.0, &"bales": 1.2, &"brush": 0.5, &"bullfinch": 0.8}

const PROFILE: Array[Vector2] = [Vector2(-900, 52), Vector2(-300, 38), Vector2(-60, 32), Vector2(60, 31.5), Vector2(140, 29.0), Vector2(190, 27.5), Vector2(250, 17.5),
	Vector2(290, 14.0), Vector2(335, 8.5), Vector2(400, 4.5), Vector2(465, 2.0), Vector2(500, 2.2), Vector2(560, 9.0),
	Vector2(636, 21.0), Vector2(700, 20.0), Vector2(800, 23.5), Vector2(838, 22.8), Vector2(872, 17.5), Vector2(940, 11.5),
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


static func _first(kind: StringName) -> int:
	return LINES.find_custom(func(l: Dictionary) -> bool: return l.parts.any(func(p: Array) -> bool: return p[2] == kind))


static func _lay_out() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for plan in PLAN:
		var m := bend(plan.s)
		var line := {"s": plan.s, "mid": middle(plan.s), "tilt": -m, "drop": plan.get("drop", 0.0), "square": cos(atan(m)), "parts": []}
		if plan.has("x"):
			line.parts = plan.x
			line.tilt = 0.0
			line.square = 1.0
		else:
			var across: float = room(plan.s) * line.square
			for part: Array in plan.parts:
				line.parts.append([line.mid + part[0] * across, line.mid + part[1] * across, part[2], part[3]])
			# A hedge across a field goes on to the end of the field. One on a bend stops with a wing.
			var past := 0.8 if absf(m) > 0.12 else 99.0
			line.parts[0][0] = maxf(line.parts[0][0] - past, -HALF)
			line.parts[-1][1] = minf(line.parts[-1][1] + past, HALF)
		out.append(line)
	return out


static func _between(spots: Array[Vector2], s: float) -> int:
	var i := 0
	while i < spots.size() - 2 and s > spots[i + 1].x:
		i += 1
	return i


## x of the middle of the way.
static func middle(s: float) -> float:
	var i := _between(WAY, s)
	var t := clampf((s - WAY[i].x) / (WAY[i + 1].x - WAY[i].x), 0.0, 1.0)
	return lerpf(WAY[i].y, WAY[i + 1].y, 0.5 - 0.5 * cos(PI * t))


## How many metres it goes to the right for each metre on.
static func bend(s: float) -> float:
	var i := _between(WAY, s)
	var long := WAY[i + 1].x - WAY[i].x
	var t := clampf((s - WAY[i].x) / long, 0.0, 1.0)
	return (WAY[i + 1].y - WAY[i].y) * 0.5 * PI / long * sin(PI * t)


## The heading of the way, radians left of straight for the steeple.
static func heading(s: float) -> float:
	return -atan(bend(s))


static func room(s: float) -> float:
	var i := _between(ROOM, s)
	return lerpf(ROOM[i].y, ROOM[i + 1].y, smoothstep(ROOM[i].x, ROOM[i + 1].x, s))


## How far out the rail stands to each side of the middle, measured along x.
static func out_at(s: float) -> float:
	var m := bend(s)
	return room(s) * sqrt(1.0 + m * m)


## How far on a line lies at `x`.
static func line_at(line: Dictionary, x: float) -> float:
	return line.s + line.tilt * clampf(x - line.mid, -16.0, 16.0)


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
		y -= 0.9 * smoothstep(1.2, 0.3, absf(s - line_at(LINES[DITCH], x) + 1.7)) * float(_kind_at(DITCH, x) == &"ditch")
	# And a place or two where nobody can see how far down it is.
	for line in LINES:
		if line.drop > 0.0:
			var on := s - line_at(line, x)
			y -= line.drop * smoothstep(0.8, 3.0, on) * (1.0 - smoothstep(16.0, 60.0, on))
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


## The middle of the brook.
static func brook(x: float) -> float:
	return LINES[BROOK].s + 2.3 + 0.4 * sin(x * 0.09)


func ground(x: float, s: float) -> Ground:
	if absf(s - brook(x)) < 2.4:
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
		var off: float = (s - line_at(line, x)) * line.square
		if absf(off) > 14.0 or part_at(line, x).is_empty():
			continue
		var busy := 0.72 + 0.28 * sin(x * 0.31 + line.s * 1.7) * sin(x * 0.13 + line.s)
		# Where they all take off from is where to take off from.
		mud = maxf(mud, maxf(1.15 * busy * exp(-pow((off + TAKE_OFF) / 1.3, 4.0)), 0.7 * busy * exp(-pow((off - 6.5) / 2.3, 2.0))))
	mud = maxf(mud, 0.95 * smoothstep(5.0, 3.2, absf(s - 336.5 - 0.05 * x)) * (0.72 + 0.28 * sin((s - 0.05 * x) * 2.6)))
	if out[2] > 0.0:
		for ride in 3:
			mud = maxf(mud, 0.72 * smoothstep(3.4, 1.2, absf(x - ride_at(ride, s))) * out[2])
	mud = maxf(mud, 0.85 * smoothstep(4.0, 1.5, absf(absf(s - 1071.0) - 9.5)))
	mud = maxf(mud, 0.8 * smoothstep(4.6, 2.6, absf(s - brook(x))))
	mud = maxf(mud, 0.5 * smoothstep(9.0, 4.0, absf(s)) * smoothstep(14.0, 9.0, absf(x)))
	mud = maxf(mud, 0.62 * smoothstep(1220.0, 1240.0, s) * smoothstep(9.0, 3.0, absf(x - 2.0 * sin(s * 0.03))))
	# The line everybody rides, cutting the corners.
	if not in_wood(s):
		mud = maxf(mud, 0.42 * smoothstep(3.2, 0.6, absf(x - middle(s) * 0.86 + 0.8 * sin(s * 0.09))))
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
		var s := rng.randf_range(854.0, 948.0)
		if absf(x - middle(s)) > out_at(s) + 2.0 and not _near(x, s, 9.0):
			things.append({"x": x, "s": s, "r": 0.95, "kind": &"bale", "turn": rng.randf() * TAU})
	# Single oaks in the pastures, on the inside of a bend where they can be.
	for spot: Vector2 in [Vector2(-9, 163), Vector2(12, 222), Vector2(-14, 284), Vector2(-29, 232), Vector2(29, 196), Vector2(9, 408), Vector2(6, 551), Vector2(-9, 611), Vector2(28, 640), Vector2(-16, 1032), Vector2(26, 1140), Vector2(3, 1151), Vector2(-14, 1194)]:
		if absf(spot.x - middle(spot.y)) > out_at(spot.y) + 1.4:
			things.append({"x": spot.x, "s": spot.y, "r": 0.6, "kind": &"oak"})


func _near(x: float, s: float, apart: float) -> bool:
	for thing in things:
		if absf(thing.x - x) < apart and absf(thing.s - s) < apart and Vector2(thing.x - x, thing.s - s).length() < apart:
			return true
	return false
