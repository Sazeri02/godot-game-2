class_name RiderAids
extends RefCounted
## What a rider's two hands, two legs and 72 kg do with what the player asks for. The player says where to,
## go, or come back; this is the body in between, and it takes its time. Nothing in here moves the horse: it
## only sets the aids of a HorseBody, which answers as it can.

const DT := HorseBody.DT
const LEG := 250.0  ## a leg closed all the way, in newtons
## Seconds a leg is a leg. From then on it only lies there, and she stops listening.
const LEG_LASTS := Vector2(0.17, 0.26)
## The circle a full rein asks for: this many metres across the half of it, and never more to the side than
## this, in m/s2, or she would go down.
const INNER_KEEPS := 0.35
const CANTER_ON := 5.2  ## pace under which the inner leg does not let the canter die in a bend
const TIGHTEST := 3.6
const SIDEWAYS := 6.2
const HAND := 0.066  ## how far a full half-halt takes the hands back, in metres
## Seconds a hand can hold before she sets her neck against it, and is altogether against it.
const PATIENCE := Vector2(0.7, 1.7)

var steer := 0.0  ## -1 to 1, right is positive: where the rider has turned shoulders and weight to
var weight := 0.0  ## in metres before (+) or behind the middle of the horse
var hand := 0.0  ## 0 to 1
var held := 0.0  ## seconds the hand has not given
var pressed := 0.0  ## seconds the legs have been on
var dull := 0.0  ## 0 to 1, how little she still hears of a leg
var against := 0.0  ## 0 to 1, how much she leans on the hand
var met := 0.0  ## how well the last leg met a hind foot that could answer, 0 to 1
var given := 0.0

var _good := 0.0
var _asks := 0.0  ## how much turn hands, seat and legs are asking for right now
var _bent := 0.0  ## seconds she has been bent away from her lead


func start() -> void:
	steer = 0.0
	weight = 0.0
	hand = 0.0
	held = 0.0
	pressed = 0.0
	dull = 0.0
	against = 0.0


## One step of the body's own time. turn is positive to the right, pace is leg (+) or hand (-), and fold is
## how far the rider has gone forward for a jump, 0 to 1.
func give(b: HorseBody, turn: float, pace: float, fold: float) -> void:
	steer = HorseBody._toward(steer, turn, 14.0)
	var asks := clampf(-pace, 0.0, 1.0)
	hand = HorseBody._toward(hand, asks, 12.0 if asks > hand else 15.0)
	held = held + DT if asks > 0.1 else maxf(held - 3.0 * DT, 0.0)
	var set_against := HorseBody._smooth((held - PATIENCE.x) / (PATIENCE.y - PATIENCE.x))
	against = maxf(set_against, against - 0.9 * DT)
	var takes := HAND * hand * (1.0 - 0.4 * against)
	b.hand_left = takes
	b.hand_right = takes
	b.supple *= 1.0 - 0.6 * against

	# Two legs, closed together. How they meet the hind feet is up to the moment. A quick tap is a whole leg.
	if pace > 0.3 or pressed > 0.0 and pressed < LEG_LASTS.x and asks == 0.0:
		if pressed == 0.0:
			given = 0.0
			_good = 0.0
		pressed += DT
	else:
		pressed = 0.0
	var force := LEG * (1.0 - HorseBody._smooth((pressed - LEG_LASTS.x) / (LEG_LASTS.y - LEG_LASTS.x))) \
			* (1.0 - 0.7 * dull) if pressed > 0.0 else 0.0
	b.leg.fill(force)
	b.guards.fill(0.0)
	if force > 0.0:
		var one := force * DT / 45.0
		var open := 0.5 * (b.listens(0) + b.listens(1))
		given += one
		_good += one * open
		met = _good / given
		dull += one * (0.02 + 0.2 * (1.0 - open))
	# She runs from a leg that does not let go: faster, and flat.
	b.forward += 0.6 * HorseBody._smooth((pressed - 0.25) / 0.5)
	dull = clampf(dull - 0.16 * DT, 0.0, 1.0)

	# A hand that holds sits deep, a leg that stays on takes the seat off her back.
	var to := 0.17 * fold
	if fold <= 0.0:
		to = -0.11 * asks if asks > 0.0 else 0.13 * HorseBody._smooth((pressed - 0.25) / 0.5)
	weight = HorseBody._toward(weight, to, 9.0)
	b.ahead = weight
	b.up = 0.1 * clampf(weight / 0.17, 0.0, 1.0)
	# She is asked for a circle, and more or less of it as she comes round.
	var pace_now := maxf(b.speed, 1.0)
	var circle := minf(pace_now / TIGHTEST, SIDEWAYS / pace_now)
	# When it is enough the other hand and leg stop her, or half a tonne would go on turning.
	var short := steer - b.turn / circle
	_asks = HorseBody._toward(_asks, clampf(0.75 * steer + 4 * short, -2.5, 2.5), 20.0)
	b.look = clampf(_asks, -1.0, 1.0)
	b.side = 0.08 * _asks
	_turn(b, takes)


## One step in the air. Hands and legs are quiet, and before she lands the weight comes back from her neck.
func settle(time_left: float) -> void:
	hand = HorseBody._toward(hand, 0.0, 15.0)
	held = 0.0
	pressed = 0.0
	against = maxf(against - DT, 0.0)
	weight = HorseBody._toward(weight, 0.1 if time_left > 0.22 else -0.02, 9.0)


## Round a bend the inner rein asks, the outer one takes over as she comes round, and the inner leg keeps the
## hind legs coming. Any rider does that without thinking.
func _turn(b: HorseBody, takes: float) -> void:
	var much := absf(_asks)
	_bent = _bent + DT if much > 0.35 and steer * b.lead < 0.0 else 0.0
	b.asks_lead = int(signf(steer)) if _bent > 0.12 else 0
	if much < 0.03:
		return
	var inner := 1 if _asks > 0.0 else 0
	var coming := b.turn * signf(_asks)
	var still := clampf(1.2 * much - coming / 0.65, 0.0, 1.0)
	var out_rein := takes * 0.8 + 0.02 * much * (1.0 - 0.7 * still)
	var in_rein := takes * 0.8 + 0.028 * much + 0.04 * still
	if inner == 1:
		b.hand_right = maxf(b.hand_right, in_rein)
		b.hand_left = maxf(b.hand_left, out_rein)
	else:
		b.hand_left = maxf(b.hand_left, in_rein)
		b.hand_right = maxf(b.hand_right, out_rein)
	if much > 0.35:
		b.guards[1 - inner] = 1.0
	# It gives back what the bend takes and no more. Whoever wants to go on has to say so.
	var lost := clampf((b.costs(b.speed) - b.work) / 0.19 + INNER_KEEPS + 1.2 * maxf(CANTER_ON - b.speed, 0.0), 0.0, 1.0)
	if pressed == 0.0 or pressed > LEG_LASTS.y:
		b.leg[inner] = LEG * 0.8 * lost * much * b.listens(inner) * (1.0 - 0.6 * hand)
