class_name HorseWays
extends RefCounted
## What is particular about somebody else's horse. Bramble has her Bond; a horse you have only just got on
## has habits, and no reason to do you a favour. Nothing here is random and nothing is ever explained on
## screen: it shows in her ears and her line, and it answers to the riding.
##
## Set `current` before the horse is spawned. Null, as in every other mode, changes nothing.

## Dolly goes left. From this far out, in metres, her shoulder goes that way.
const GOES_LEFT_FROM := 15.0
const GOES_LEFT := 0.22  ## rad/s
## Left to it for this many seconds she goes this much further. A little of the other rein from the start holds her.
const LET_GO_S := 0.6
const MORE_LEFT := 0.3
const LITTLE_REIN := 0.1
## Over anything this high she has something better to think about, and is straight.
const STRAIGHT_AT := 1.35
## Haul on the other rein in here and she swings that way instead.
const CHASE_FROM := 11.0
const CHASE_REIN := 0.5
const CHASE_S := 0.3
const ON_LINE := 0.95  ## still turning in from the side, more than this off straight, is not hauling
const SWINGS := 0.6  ## rad/s
## And with her head in the air there is this much less behind.
const FIGHTS := 0.16
const LANDS_LEFT_S := 0.45
const LANDS_LEFT := 0.35  ## rad/s

## Stan goes to sleep. One leg wakes him for this long, in seconds.
const AWAKE_S := 5.0
## A second leg before this long has passed is nagging, and so is one that stays on.
const LEAVE_ALONE_S := 2.4
const TOO_LONG_S := 0.45
const SULKS_S := 2.8
## How much he likes to go, and what his hind legs have in them: asleep, then awake.
const GOES := Vector2(0.62, 1.75)
const HAS := Vector2(1.09, 1.34)

## The horse being ridden for somebody, or null.
static var current: HorseWays

var horse: StringName
## What a stranger is told afterwards: how often each thing happened in this round.
var swung := 0
var nagged := 0
var asked_well := 0

# What the controller reads each tick.
var pull := 0.0  ## rad/s to the left that nobody asked for
var forward := 0.0  ## added to how much she likes to go
var strength := 0.0  ## added to what she has
var deaf := 0.0  ## 0 to 1, how little of a leg goes through
var ears := 0.0
var nose := 0.0  ## radians left of straight ahead

var _hauled := 0.0
var _let := 0.0  ## 0 to 1, how far she has been let go left
var _swinging := false
var _at: Node3D
var _since_landing := INF
var _leg_s := 0.0
var _since_leg := INF
var _awake := 0.0
var _sulks := 0.0
var _own_forward := 2.1
var _own_strength := 1.2


static func borrow(id: StringName) -> HorseWays:
	HorseRoster.chosen = id
	current = HorseWays.new()
	current.horse = id
	return current


static func none() -> void:
	current = null


## Her own numbers, on a copy, so that no other horse gets them.
func fit(base: HorseTuning) -> HorseTuning:
	var t := base.duplicate() as HorseTuning
	match horse:
		HorseRoster.COMET:
			t.own_forward = 2.0
			t.own_strength = 1.23
			t.locks_on = Vector2.ZERO  # She will not hold a line for anybody.
		HorseRoster.JUNIPER:
			t.locks_on = Vector2(0.9, 0.9)
			t.bravery = Vector2(0.5, 0.5)  # He has never stopped in his life.
			t.own_least = 2.8
	_own_forward = t.own_forward
	_own_strength = t.own_strength
	return t


func begin_round() -> void:
	swung = 0
	nagged = 0
	asked_well = 0
	pull = 0.0
	deaf = 0.0
	_hauled = 0.0
	_let = 0.0
	_swinging = false
	_at = null
	_since_landing = INF
	_leg_s = 0.0
	_since_leg = INF
	_awake = 1.5
	_sulks = 0.0


func landed() -> void:
	_since_landing = 0.0


## Everything she notices about this tick. steer is positive to the left. Returns true when she has just
## set herself against the rider.
func feel(approach: FenceView.Approach, steer: float, leg: float, speed: float, delta: float) -> bool:
	_since_landing += delta
	match horse:
		HorseRoster.COMET:
			return _goes_left(approach, steer, speed, delta)
		HorseRoster.JUNIPER:
			return _nods_off(leg, delta)
	return false


func _goes_left(approach: FenceView.Approach, steer: float, speed: float, delta: float) -> bool:
	pull = LANDS_LEFT if _since_landing < LANDS_LEFT_S else 0.0
	strength = 0.0
	ears = 0.0
	nose = 0.0
	if approach == null or approach.distance > GOES_LEFT_FROM or speed < 2.0:
		_hauled = 0.0
		_let = 0.0
		_swinging = false
		_at = null
		return false
	if approach.fence.node != _at:
		_at = approach.fence.node
		_hauled = 0.0
		_let = 0.0
		_swinging = false
	ears = 0.8
	if approach.fence.height >= STRAIGHT_AT:
		return false
	if _swinging:
		pull = -SWINGS
		strength = -FIGHTS
		ears = -0.7
		return false
	_let = move_toward(_let, float(steer > -LITTLE_REIN), delta / LET_GO_S)
	pull = GOES_LEFT + MORE_LEFT * _let
	nose = -0.2 - 0.2 * _let
	if approach.distance > CHASE_FROM:
		return false
	_hauled = _hauled + delta if steer < -CHASE_REIN and approach.cos_angle > ON_LINE else maxf(_hauled - delta, 0.0)
	if _hauled < CHASE_S:
		return false
	_swinging = true
	swung += 1
	return true


func _nods_off(leg: float, delta: float) -> bool:
	var cross := false
	if leg > 0.3:
		if _leg_s == 0.0:
			if _since_leg < LEAVE_ALONE_S:
				cross = true
			elif _sulks <= 0.0:
				_awake = AWAKE_S
				asked_well += 1
		var before := _leg_s
		_leg_s += delta
		if before < TOO_LONG_S and _leg_s >= TOO_LONG_S:
			cross = true
		_since_leg = 0.0
	else:
		_leg_s = 0.0
		_since_leg += delta
	if cross:
		nagged += 1
		_awake = 0.0
		_sulks = SULKS_S
	_awake = maxf(_awake - delta, 0.0)
	_sulks = maxf(_sulks - delta, 0.0)
	var up := clampf(_awake / 0.8, 0.0, 1.0)
	forward = lerpf(GOES.x, GOES.y, up) - _own_forward
	strength = lerpf(HAS.x, HAS.y, up) - _own_strength
	deaf = 0.85 if _sulks > 0.0 else 0.0
	ears = lerpf(-0.35, 0.9, up)
	return cross
