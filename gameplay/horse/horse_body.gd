class_name HorseBody
extends RefCounted
## The body of a horse that is ridden: 590 kg on four feet, and 72 kg of rider. Hands, legs and weight
## push on it, the feet push on the ground, and only while they stand. Nowhere does it say that this key
## gives that result.
##
## It runs like a carriage on two axles. Forehand and hindquarters each step in a direction and hold
## sideways as much as the weight on them, the ground and the lean allow. What the hind legs do in a stride
## is work. It goes forward until the pace has used it up, and what the hand does not let out goes upward:
## a leg into an open hand makes the stride long, a leg into a closed one gathers her, and a hand without a
## leg lets her fall apart on her shoulders. A foot changes its mind only in the air, so an aid shows in the
## next stride.
##
## Ported from Showjumper (sim/world/horse.h) with its owner's leave, without its dressage, hills and water.
## Metres, kilograms, seconds, newtons, radians. Right is positive. One step is 1/120 s.

const DT := 1.0 / 120.0
const G := 9.81
const HORSE := 590.0
const MAN := 72.0
const WHOLE := HORSE + MAN
const FORE := 0.56  ## metres from the middle of the body to the feet
const HIND := 0.66
const BASE := FORE + HIND
const TALL := 1.18  ## height of the middle of all the weight
## Work of a stride in each gait when she goes as she likes, in J for each kg.
const EASE: Array[float] = [0.0, 0.19, 0.53, 1.10, 1.50]

# The aids.
var hand_left := 0.0  ## how far each hand is back, 0 to 0.08 m
var hand_right := 0.0
var leg := PackedFloat32Array([0.0, 0.0])  ## newtons of the left and the right leg
var guards := PackedFloat32Array([0.0, 0.0])  ## 1 where that leg lies behind the girth
var ahead := 0.0  ## the rider's weight: -0.15 to 0.2 m
var side := 0.0  ## and -0.08 to 0.08 m
var up := 0.0  ## and 0 to 0.25 m out of the saddle
var look := 0.0  ## -1 to 1
var asks_lead := 0  ## the lead a rider asks for with outer leg and seat, or 0

# The horse: 1 is the common one.
var strength := 1.0
var big_stride := 1.0
var forward := 1.0  ## how much she likes to go
var supple := 1.0
var crooked := 0.0  ## the side she bends to by herself
var grip := 1.0  ## what the ground can hold

# Where she goes.
var speed := 0.0
var drift := 0.0  ## to the side in her own frame, m/s
var turn := 0.0  ## radians a second
var lean := 0.0
var phase := 0.0
var rate := 1.7  ## strides a second
var length := 3.6
var lead := 1
var gait := 0  ## 0 halt, 1 walk, 2 trot, 3 canter, 4 gallop
var run := 0.0  ## from canter to gallop

# How she goes.
var work := 0.0  ## J for each kg and stride that the hind legs put in
var wish := 1.0  ## how much she still wants to canter on
var spring := 0.4  ## what of the work goes upward
var under := PackedFloat32Array([0.32, 0.32])  ## how far each hind foot comes under her
var rear := 0.45  ## share of the weight on the hindquarters
var out := 0.0  ## how far she falls out over the shoulder
var neck := 0.0
var bend := 0.0
var rib := 0.0
var hold := 0.0  ## both reins as she feels them over a stride, in newtons
var pull := PackedFloat32Array([0.0, 0.0])
var beat := 0.5  ## how well the last leg met its foot
var wild := 0.0  ## how much a leg in the wrong moment has upset her
var poise := 1.0
var push := 3.4  ## m/s upward that the hind legs could give if she left the ground in this stride
var load := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## newtons: left hind, left fore, right hind, right fore
var used := 0.0  ## share of what the ground can hold that the feet are asking for
var struck := PackedInt32Array()  ## the feet that came down in this step
var hurry := 1.0  ## over 1 she shortens the stride she is in and is through it sooner

var _ask := PackedFloat32Array([0.0, 0.0])
var _yield := PackedFloat32Array([0.0, 0.0])
var _before := PackedFloat32Array([0.0, 0.0])
var _wide := 0.0
var _gone := 0.0
var _crossed := 0.0


func start(pace: float, on_lead: int) -> void:
	gait = 4 if pace > 8.6 else 3 if pace > 4.2 else 2 if pace > 2.3 else 1 if pace > 0.3 else 0
	run = float(gait > 3)
	speed = pace
	lead = -1 if on_lead < 0 else 1
	rate = 1.7 if gait > 2 else 1.38 if gait > 1 else 0.9
	length = pace / rate
	work = EASE[gait]
	wish = 1.0
	spring = 0.4
	under.fill(0.32)
	rear = 0.45
	poise = 1.0
	beat = 0.5
	push = 3.4
	for each: PackedFloat32Array in [_ask, _yield, _before, pull]:
		each.fill(0.0)
	drift = 0.0
	turn = 0.0
	lean = 0.0
	phase = 0.0
	out = 0.0
	neck = 0.0
	bend = 0.0
	rib = 0.0
	hold = 0.0
	wild = 0.0
	_wide = 0.0
	_gone = 0.0
	_crossed = 0.0


## Straight to a canter, from whatever she was doing.
func strike_off() -> void:
	gait = 3
	run = 0.0
	work = maxf(work, EASE[3] * 1.2)
	wish = 1.0
	rate = maxf(rate, 1.5)
	speed = maxf(speed, 1.5)


## Down from a jump: this fast, on this lead, `hard` metres a second downward. The forehand takes it, and a
## rider who hangs before her makes it heavier.
func land(pace: float, on_lead: int, hard: float, rider_ahead: float, at_phase: float) -> void:
	gait = 3
	wish = maxf(wish, 0.8)
	lead = -1 if on_lead < 0 else 1
	phase = at_phase
	speed = pace
	drift *= 0.3
	turn *= 0.3
	var jolt := clampf((hard - 2.6) / 3.0, 0.0, 1.0) + maxf(0.0, rider_ahead) * 1.5
	rear = 0.36 - 0.03 * jolt
	spring = clampf(spring - 0.13 - 0.17 * jolt, 0.08, 1.0)
	under.fill(0.24)
	poise = clampf(1.0 - 0.5 * jolt, 0.0, 1.0)
	work = maxf(0.7, work - 0.12 - 0.2 * jolt)


## When a foot comes down, as a share of the stride.
func lands(foot: int) -> float:
	var front := foot % 2 == 1
	var right := foot >= 2
	if gait < 2:
		return (0.75 if front else 0.5) if right else (0.25 if front else 0.0)
	if gait == 2:
		return 0.0 if front == right else 0.5
	var outer := right == (lead < 0)
	if front:
		return 0.24 + 0.13 * run if outer else 0.45 + 0.09 * run
	return 0.0 if outer else 0.21 - 0.04 * run


## How long it stands, as a share of the stride.
func stays() -> float:
	if gait < 2:
		return 0.62
	if gait == 2:
		return clampf(0.52 - 0.02 * speed, 0.36, 0.5)
	return clampf(0.47 - 0.02 * speed, 0.215, 0.44)


## 0 to 1: how well a leg given now would meet the hind foot on this side.
func listens(leg_side: int) -> float:
	var since := wrapf(phase - lands(leg_side * 2) - stays(), -0.5, 0.5)
	var open := 1.0 - _smooth((absf(since - 0.155) - 0.15) / 0.18)
	return maxf(open, 0.8) if gait < 3 else open


## What ground, air and joints take out of a stride at this pace.
func costs(pace: float) -> float:
	return (0.0166 - 0.0048 * run) * pace * pace + (0.075 - 0.013 * run) * pace


## How hard a foot comes down in this canter, as a share of 1.5 times the whole weight.
func weight_on(foot: int) -> float:
	return clampf((rear if foot % 2 == 0 else 1.0 - rear) / (stays() * 2.0), 0.0, 1.0)


## 0 to 1: does she carry herself?
func carried() -> float:
	return clampf((spring - 0.25) / 0.45, 0.0, 1.0)


func step() -> void:
	var v := maxf(speed, 0.5)
	var light := carried()

	# 1. The reins. The mouth goes forward and back once in a stride, and a hand that stays where it is feels
	# it come and go. The neck gives if she carries herself, and hangs on the hand if she does not.
	var nod := 0.022 * sin((phase + 0.62) * TAU) * (0.7 + 0.05 * v)
	var both := 0.0
	for i in 2:
		var reach := (hand_right if i == 1 else hand_left) + 0.012 + nod - neck - 0.115 * bend * (1.0 if i == 1 else -1.0)
		var to := clampf(reach * (2300.0 + 5200.0 * reach), 0.0, 320.0) if reach > 0.0 else 0.0
		pull[i] = _toward(pull[i], to, 38.0)
		both += pull[i]
	var soft := 0.45 + 0.55 * light * supple
	hold = _toward(hold, both, 3.0)
	neck = _toward(neck, clampf(both * 0.00026 * soft, 0.0, 0.075), 4.5)
	bend = _toward(bend, clampf((pull[1] - pull[0]) * 0.0052 * (0.6 + 0.4 * soft) + 0.085 * crooked, -0.75, 0.75), 9.0)

	# 2. The legs of the rider. A hind foot can answer while it leaves the ground or is on its way. While it
	# carries, the push only bothers her.
	for i in 2:
		var open := listens(i)
		var n := leg[i]
		var one := n * DT / 45.0  # 45 Ns is a firm short aid.
		if n > 0.0 and _before[i] <= 0.0:
			beat = open
		_before[i] = n
		_ask[i] += one * (0.35 + 0.65 * open) * (0.6 if guards[i] > 0.5 else 1.0)
		if guards[i] > 0.5:
			_wide += one if i == 1 else -one
		else:
			_yield[i] += one * 0.12
		var clash := pow(1.0 - open, 3.0)
		wild = minf(1.0, wild + one * clash * 0.32)
		work = maxf(0.05, work - one * clash * 0.1 * EASE[gait])
		wish = minf(1.0, wish + one * open * open * 0.9)
	wild = _toward(wild, 0.0, 0.8)
	rib = _toward(rib, clampf(0.3 * bend - 1.05 * (_yield[0] - _yield[1]), -0.34, 0.34) * (0.6 + 0.4 * supple), 10.0)

	# 3. The feet. One that lands takes with it all that was asked of it in the air.
	var stand := stays()
	var was_at := phase
	struck.clear()
	if gait > 0:
		phase += rate * hurry * DT
	var new_stride := phase >= 1.0
	if new_stride:
		phase -= 1.0
	var weight := 0.0
	var front := 0.0
	var back := 0.0
	var seat := 1.0 - 2.4 * clampf(up, 0.0, 0.25)
	for k in 4:
		var at := lands(k)
		var since := phase - at
		if since < 0.0:
			since += 1.0
		var was := was_at - at
		if was < 0.0:
			was += 1.0
		var hind := k % 2 == 0
		if since < was and gait > 0:
			struck.append(k)
			if hind:
				var i := k >> 1
				var asked := minf(_ask[i], 1.6)
				var want := 0.2 + 0.27 * spring + 0.13 * asked / (1.0 + 0.45 * asked) - 0.34 * ahead - 0.1 * wild \
						+ 0.05 * seat * clampf(-ahead / 0.15, 0.0, 1.0)
				under[i] += (clampf(want, 0.06, 0.62) - under[i]) * 0.62
				var more := 0.46 * asked / (1.0 + 0.08 * asked) * (1.0 if gait > 2 else 0.48 if gait > 1 else 0.31)
				work = clampf(work + more, 0.05, (2.3 + 0.15 * run) * strength)
				_ask[i] = 0.0
		load[k] = 0.0
		if since < stand:
			var span := _bell(since / stand) * (0.95 if hind else 1.05)
			load[k] = span
			weight += span
			if hind:
				back += span
			else:
				front += span
	# A canter that nobody asks for any more runs out, sooner in a lazy horse than in a keen one.
	wish = _toward(wish, 0.0, 0.36 * (1.0 - 0.45 * run) * clampf(2.1 - 1.1 * forward, 0.12, 2.0))
	var likes := EASE[gait] * (0.42 + 0.58 * wish if gait > 2 else 1.0) * (0.62 + 0.38 * forward) \
			* (1.0 - 0.34 * _smooth((hold - 40.0) / 130.0))
	work = _toward(work, likes, 0.58 + 0.5 * clampf(both / 160.0, 0.0, 1.0) * (1.0 - light))
	_yield[0] = _toward(_yield[0], 0.0, 3.0)
	_yield[1] = _toward(_yield[1], 0.0, 3.0)
	_wide = _toward(_wide, 0.0, 1.9)

	# 4. Where the weight is: her own middle, her neck, the rider, and what a change of pace throws about.
	var engaged := 0.5 * (under[0] + under[1])
	var rearward := 0.405 + 0.17 * (engaged - 0.18) + 0.55 * neck + MAN * -ahead * 1.6 / (WHOLE * BASE) \
			+ 0.62 * _gone * TALL / (G * BASE) - 0.06 * run - 0.6 * out - 0.0009 * hold * (1.0 - carried())
	rear = _toward(rear, clampf(rearward, 0.33, 0.64), 7.0)

	# 5. Ahead. Work that the hand lets out becomes speed, and the pace uses it up again.
	var slow := 1.0 if gait > 2 else 0.8 if gait > 1 else 0.55
	var spent := costs(v)
	var closed := _smooth((hold - 36.0) / 190.0)
	var let_out := work * (1.0 - 0.52 * closed)
	spring = _toward(spring, clampf(0.24 + 0.62 * (work - spent * 0.86) \
			* clampf(work / maxf(EASE[gait], 0.1) * 1.65 - 0.62, 0.2, 1.1) * (2.0 - slow) * (1.0 - 0.3 * run) \
			- 0.3 * wild - 0.35 * clampf(ahead / 0.2, 0.0, 1.0), 0.08, 1.1), 2.6)
	var ax := (let_out - spent) * (3.2 if gait > 2 else 2.6 if gait > 1 else 3.8) * rate \
			- 0.0046 * both * (0.55 + 0.45 * closed) * clampf(v / 5.0, 0.0, 1.0)
	ax += 0.35 * clampf(ahead / 0.2, 0.0, 1.0) - 0.55 * clampf(-ahead / 0.15, 0.0, 1.0) * seat

	# 6. To the side. The forehand steps to where the weight goes, after the nose, and out over the shoulder if
	# the neck is bent more than the outer rein holds. The hindquarters go out round the inner leg.
	light = carried()
	var s := -1.0 if bend + 1.6 * rib < 0.0 else 1.0
	var outer := pull[0 if s > 0.0 else 1]
	var inner := pull[1 if s > 0.0 else 0]
	var held := clampf((outer - 0.45 * inner) / 45.0, 0.0, 1.2)
	var bent := maxf(0.0, bend * s)
	var escape := bent * (1.0 - 0.85 * minf(held, 1.0)) * (1.15 - 0.35 * light)
	var to_side := side + 0.05 * look
	var joined := clampf(maxf(0.0, (-1.0 if to_side < 0.0 else 1.0) * (2.2 * bend + 5.5 * rib)) / 0.45, 0.0, 1.0)
	var tip := (0.27 + 0.3 * joined) * side * seat + (0.018 + 0.016 * joined) * look * (0.5 + 0.5 * seat) + 0.13 * rib
	# With the weight behind and spring in her, the forehand is free to go where it is shown.
	tip *= 2.2 + 1.5 * _smooth((rear - 0.42) / 0.08) * light
	var steps := clampf(tip * 1.15 + s * (0.2 * bent - 0.3 * escape) + 0.7 * held * rib + 0.1 * minf(0.0, bend * s) * s,
			-0.42, 0.42) * (1.0 + 0.4 * run)
	var guard := clampf(absf(_wide) * 2.2 + 0.85 * minf(held, 1.0), 0.0, 0.9)
	var trail := clampf(-0.3 * rib * (1.0 - guard) + 0.1 * _wide - s * 0.65 * escape + (0.08 + 0.08 * joined) * side * seat,
			-0.3, 0.3)
	out = _toward(out, escape, 4.0)
	var mean := stand * 4.0 * (2.0 / 3.0)
	var press := WHOLE * G / mean if weight > 0.0 else 0.0
	var ground := WHOLE * G if weight > 0.0 and gait > 0 else 0.0
	var on_fore := 0.15 * front * press * (1.0 - rear) * 2.0 + (1.0 - 0.15) * ground * (1.0 - rear)
	var on_hind := 0.15 * back * press * rear * 2.0 + (1.0 - 0.15) * ground * rear
	var holds := 0.92 * grip
	var wrong := minf(1.0, absf(lean) * 8.0) if gait > 2 and lean * lead < 0.0 else 0.0
	var reach := (0.17 + 0.06 * light) * (1.0 - 0.35 * wrong - 0.3 * _crossed)
	ax = clampf(ax, -holds * G, holds * G)
	var along := ax / G
	var most := sqrt(maxf(holds * holds - along * along, 0.000001))
	var fore_push := clampf(clampf(7.5 * (steps - (drift + turn * FORE) / v), lean - reach, lean + reach), -most, most) * on_fore
	var hind_push := clampf(clampf(7.5 * (1.0 + run) * (trail - (drift - turn * HIND) / v), lean - reach, lean + reach), -most, most) * on_hind
	used = sqrt(pow((fore_push + hind_push) / maxf(on_fore + on_hind, 1.0), 2.0) + along * along) / holds
	for k in 4:
		load[k] *= press * 2.0 * (rear if k % 2 == 0 else 1.0 - rear)
	var inertia := WHOLE * (0.52 - 0.9 * neck - 0.06 * spring)
	var to_fore := FORE + (rear * BASE - FORE) * run
	turn += ((fore_push * to_fore - hind_push * (BASE - to_fore)) / inertia - (1.5 + 1.2 * run) * turn) * DT
	var ay := (fore_push + hind_push) / WHOLE
	drift += (ay - speed * turn) * DT
	# In a bend a part of the push goes to the side, and she has to find it again.
	ax += drift * turn - 0.18 * absf(ay) * (1.25 - 0.45 * light)
	speed = maxf(0.0, speed + ax * DT) if gait > 0 else 0.0
	_gone = _toward(_gone, clampf(-ax, -4.0, 4.0), 5.0)
	var need := clampf((speed * turn + 3.2 * (steps - lean * 0.12)) / G, -0.55, 0.55)
	lean = _toward(lean, clampf(need + MAN * side * 2.6 / (WHOLE * TALL), -0.6, 0.6), 14 + 3.0 * light)
	poise = _toward(poise, 1.0 - clampf(absf(lean - speed * turn / G) * 2.2 + 0.45 * wrong + 0.6 * _crossed \
			+ 1.98 * escape + 0.35 * maxf(0.0, -s * drift - 0.12), 0.0, 1.0), 3.0)
	_crossed = _toward(_crossed, 0.0, 1.1 * (1.0 + light))

	# 7. The stride. Gathered she canters a little slower, stretched she lengthens more than she quickens.
	var wanted := 0.62 + 0.17 * speed
	if gait == 2:
		wanted = 1.16 + 0.062 * speed - 0.08 * (spring - 0.45) - 0.1 * (big_stride - 1.0)
	elif gait > 2:
		wanted = 1.72 + 0.03 * (v - 5.8) + 0.1 * _smooth((v - 7.5) / 4.0) - 0.1 * (spring - 0.45) - 0.14 * (big_stride - 1.0)
	wanted = lerpf(wanted, 1.67 + 0.062 * (v - 9.0) - 0.14 * (big_stride - 1.0), run)
	rate = _toward(rate, wanted, 2.5)
	length = speed / rate

	# 8. What she could give upward: the hind legs push with what they carry, over a way that is longer the
	# farther they are under her, and turn a part of the speed upward.
	var way := 0.17 + 0.3 * engaged
	var force := (1.0 + 1.6 * rear + 1.3 * spring) * strength * G * (0.82 + 0.18 * minf(1.0, grip * 1.15))
	var lost := 0.55 * absf(lean) + 0.35 * wild + 0.25 * (1.0 - poise)
	push = _toward(push, sqrt(maxf(0.0, 2.0 * (force - G) * way * (1.0 - lost) + 0.075 * v * v * (0.55 + engaged) * 2.0)), 6.0)
	run = clampf(run + (1.0 if gait == 4 else -1.0) * rate * DT / 2.5, 0.0, 1.0)
	if gait == 0:
		speed = 0.0
		drift = 0.0
		turn = 0.0
		work = 0.0
		spring = _toward(spring, 0.4, 2.0)
	if new_stride or gait == 0:
		_change_gait()


## The gait goes when it does not fit any more what she does: a canter that nobody carries falls apart. It
## happens as a stride begins, when all four feet are free to come down anew.
func _change_gait() -> void:
	var asked := _ask[0] + _ask[1]
	var say := bend + 4.5 * side + 1.2 * rib + 0.75 * _wide
	var free := 1.1 * clampf((up - 0.08) / 0.12, 0.0, 1.0) * clampf((100.0 - hold) / 60.0, 0.0, 1.0)
	var was := gait
	match gait:
		0:
			if asked > 0.45 and hold < 70.0:
				gait = 1
				phase = 0.0
				work = 0.17
				speed = 0.35
				rate = 0.75
			return
		1:
			if work > 0.33:
				gait = 2
			elif speed < 0.45 and hold > 12.0:
				gait = 0
		2:
			if work > 0.84 or (work > 0.62 and absf(say) > 0.3 and speed > 2.4):
				gait = 3
				wish = 1.0
				lead = -1 if say < -0.02 else 1 if say > 0.02 else lead
			elif speed < 2.05 and work < 0.42:
				gait = 1
		3:
			if speed > 7.9 - free and work > 1.45 - 0.15 * free and hold < 120.0:
				gait = 4
			elif speed < 2.3 or (work < 0.6 and speed < 4.6) or (speed < 3.0 and spring < 0.35 and work < 0.8):
				gait = 2
			elif say * lead < -0.4 or asks_lead * lead < 0:
				_change_lead()
		4:
			if speed < 7.3 - free or (speed < 8.3 and hold > 95.0):
				gait = 3
			if asks_lead * lead < 0:
				_change_lead()
	if gait != was and gait < 4 and was < 4:
		work = 0.0 if gait == 0 else maxf(work, EASE[gait] * 0.92) if gait > was else minf(work, EASE[gait] * 1.05)


## It happens when no foot is down, and takes spring enough for both ends of her. Without it she canters on
## different leads in front and behind for a while.
func _change_lead() -> void:
	lead = -lead
	if spring < 0.4 or speed < 3.4:
		_crossed = 1.0


## Goes to a value like a well damped spring, `per_second` times a second.
static func _toward(x: float, to: float, per_second: float) -> float:
	var a := per_second * DT
	return x + (to - x) * (a / (1.0 + a))


static func _smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _bell(t: float) -> float:
	return 4.0 * t * (1.0 - t) if t > 0.0 and t < 1.0 else 0.0
