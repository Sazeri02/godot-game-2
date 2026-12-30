class_name HorseController
extends CharacterBody3D
## Rides the horse: rider aids in, movement and events out. Faces -Z.
##
## The horse keeps the pace you set. It moves in real strides, and near a fence it adjusts them so
## a push-off falls near the ideal takeoff spot. The rider's job is line, pace and the moment.

signal gait_changed(gait: HorsePose.Gait)
signal footfall(leg: StringName, strength: float)
signal took_off(fence: Node3D, quality: StringName)
signal rail_rubbed(fence: Node3D)
signal rail_knocked(fence: Node3D)
signal landed(impact: float)
## The horse pecked on landing after a bad jump or a hard hit. strength is 0..1.
signal stumbled(strength: float)
## fence, number, quality, error, rail_down, backwards
signal jump_finished(result: Dictionary)
signal refused(fence: Node3D, reason: StringName)
## The rider is off. how: "crashed" through a fence, "pecked" over her neck, "stopped" when she did, "slipped" out of
## a turn. Only against the clock. The horse is never hurt.
signal rider_fell(how: StringName)
# Only a horse with a Bond sends these.
signal noticed(what: Node3D, strength: float)
## It found something extra and cleared a fence the rider had got wrong.
signal saved(fence: Node3D)
signal patted
## The rider's hand is on its neck while it stands. calm goes from 0 to 1.
signal stroked(calm: float)
## It has calmed right down. `thing` is what it had stopped at, or null.
signal settled(thing: Node3D)
## It was wound up and has let it go, with a long breath out.
signal eased
## Something the rider can feel in her, 0 to 1. Only against the clock. gather: she comes back under the hand.
## push: she is let go, and the hind legs answer. against: she sets her neck. deep, reach: she left the ground
## too close, or far off. first_push: she was taken up again just as she touched down.
signal felt(what: StringName, strength: float)

enum State { RIDING, JUMPING, REFUSING, FALLEN }

## Where in the stride the hind legs finish their push, and where the forelegs land again.
const TAKEOFF_PHASE := 0.15
const LANDING_PHASE := 0.3
const REFUSAL_TIME := 1.2
## Seconds after a fall until the rider is back on, where there is no judge to send anybody out.
const BACK_ON := 3.0
## After a stop the horse has to get this far from the fence before coming again counts, in metres.
const FRESH_START := 6.0
## Pats that settle a standing horse on a quiet day, and the least time between two of them.
const PATS := 3.0
const PAT_EVERY := 0.45
## Seconds one pat takes to look at.
const PAT_LASTS := 1.75
## Footfall times within one stride for each gait, in the order they land.
const FOOTFALLS := {
	HorsePose.Gait.REIN_BACK: {&"lh": 0.0, &"rf": 0.02, &"rh": 0.5, &"lf": 0.52},
	HorsePose.Gait.WALK: {&"lh": 0.0, &"lf": 0.25, &"rh": 0.5, &"rf": 0.75},
	HorsePose.Gait.TROT: {&"lh": 0.0, &"rf": 0.01, &"rh": 0.5, &"lf": 0.51},
	HorsePose.Gait.CANTER: {&"lh": 0.0, &"rh": 0.2, &"lf": 0.22, &"rf": 0.42},
	HorsePose.Gait.GALLOP: {&"lh": 0.0, &"rh": 0.12, &"lf": 0.32, &"rf": 0.45},
}
const LEFT_CANTER_FOOTFALLS := {&"rh": 0.8, &"lh": 0.0, &"rf": 0.02, &"lf": 0.22}

## 0..1. A horse knows when somebody has hardly ridden before: she goes slower and jumps bigger for them, and does not put them
## over her head when she stops. Wears off in the first few rounds.
static var minds_the_rider := 0.0

@export var tuning: HorseTuning
## Ridden against the clock, with two aids: steer, and hold. She canters on by herself. Held (a pace aid below
## zero) she gathers: she sits, turns in half the room and winds up. Let go and all of that goes forward, over
## a fence if there is one in front of her and along the ground if not.
@export var hot := false
## Off while a menu, countdown or cutscene owns the horse.
@export var accepts_input := true

var state := State.RIDING
var speed := 0.0
## The gait the rider asked for. pose.gait is the one the horse is in right now.
var asked_gait := HorsePose.Gait.HALT
var balance := 1.0
var pose := HorsePose.new()
## A stride length the rider has set and left there, -1 shortest to 1 longest. Never changes gait.
var stride_setting := 0.0
## 0..1, how much is wound up under a hot horse, and how well its last fences went, which is pace.
var coil := 0.0
var flow := 0.0
var boards: Array[Plane] = []  ## what stood round the last fall, facing the ring
var _unsteered := 0.0  ## seconds since the rider last steered
var _rail_side := 0.0  ## how she turns along the boards by herself, positive is left
## 0..1, how much of the seat is lost. At 1 the rider is off.
var unseated := 0.0
## Is the rider holding that setting right now? A shorter stride left alone is not a pull.
var hand_on := true
## Where the rider should be looking: the next fence on the course, or the finish. The judge sets it.
var eyes_on: Node3D
## The fence the horse is looking at, or null. Refreshed every tick.
var approach: FenceView.Approach
## The nearest fence on this line that worries the horse. It can stand behind the one in `approach`.
var worry_ahead: FenceView.Approach
## Root-to-spot distance left before the ideal takeoff, INF without a fence ahead.
var distance_to_takeoff := INF
var strides_to_takeoff := INF

var _steer := 0.0
var _steer_held := 0.0
var _yaw_rate := 0.0
var _turn_load := 0.0  ## 0..1, how close to its tightest circle the horse is
var _vertical := 0.0
var _jump_armed := false
var _pushed_off := false
var _opened := 0.0  ## seconds the rider has been asking for more than a canter
var _held := 0.0
var _lead_wish := 0.0  ## seconds spent bending against the current lead
var _air_time := 0.0
var _plan: JumpSolver.Plan
## How hard a leg last touched a rail, 0..1. Set just before rail_rubbed and rail_knocked.
var hit_strength := 0.0
var _full_push := 0.0  ## takeoff speed this jump would have had with a timely aid
var _jump: Dictionary = {}
var _jump_fence: FenceView
var _just_landed := false
var _combination: FenceView  ## the next part of a double, seen on landing from the one before
var _refusal_time := 0.0
var _refusal_braking := 0.0
var _holding := false
var _held_for := 0.0  ## seconds
var _boost := 0.0  ## m/s she has been given for the moment
var _asked := false  ## let go with a fence in front of her that is still too far off
var _asked_for := 0.0
var _since_sent := INF
var _well := 0.0  ## 0..1, how well the last fence was met
var _off_spot := 0.0  ## metres from the best place she left the ground, positive is far off
var _teetering: FenceView  ## a fence with a rail rolling in its cups
var _teeter_hit := {}
var _teeter_left := 0.0
var _teeter_push := Vector3.ZERO
var _came_in := 0.0  ## pace at the last takeoff
var _stood_at: FenceView  ## the fence it stopped at and is still standing in front of
var _slides_into: FenceView  ## the fence a late refusal is about to take down
var _fences: Dictionary = {}
var _spawn: Transform3D
var _visual: HorseVisual
## The partnership this horse is ridden in, or null.
var bond: Bond
## What is particular about a horse that belongs to somebody else, or null.
var ways: HorseWays
var _since_pat := INF
var _slips_to := 1.0  ## the side the rider hangs off, positive is left
var _deepest := 0.0  ## how far below a rail a leg was in this jump, in metres
var _threw_at := 0.0  ## pace she stopped from with a rider who was not ready for it
var _stopped_in := 0.0  ## metres she has needed to stop so far
var _since_fall := 0.0
var _loose_turn := 0.0
var _hand := 0.0  ## seconds the rider's hand will still be on the neck

# Aids for this tick. Tests and replays call ride() instead of using Input.
var _aid_steer := 0.0
var _aid_pace := 0.0
var _aid_gait := 0
var _external_aids := false


func _ready() -> void:
	add_to_group(&"player_horse")
	if tuning == null:
		tuning = HorseTuning.new()
	ways = HorseWays.current
	tuning = HorseRoster.tuning(HorseRoster.chosen, tuning) if ways == null else ways.fit(tuning)
	if hot:
		tuning = tuning.duplicate()
		tuning.gravity = tuning.hot_gravity
	bond = Bond.current
	if bond != null:
		bond.racing = hot
		bond.begin_round()
	if ways != null:
		ways.begin_round()
	_spawn = global_transform
	floor_snap_length = 0.35
	_visual = HorseVisual.create()
	add_child(_visual)


## Drives the horse from code. steer and pace are -1..1, positive steer is left. gait steps the
## gait up (1) or down (-1).
func ride(steer: float, pace: float, jump := false, gait := 0) -> void:
	_external_aids = true
	_aid_steer = clampf(steer, -1.0, 1.0)
	_aid_pace = clampf(pace, -1.0, 1.0)
	_aid_gait = signi(gait)
	if jump:
		ask_to_jump()


## Places of the coming push-offs on this approach, in metres before (+) or past (-) the ideal
## takeoff spot. For the footfall markers and the beat gauge.
func coming_push_offs() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if approach == null or pose.gait < HorsePose.Gait.CANTER:
		return out
	var length := pose.stride_length
	var at := distance_to_takeoff - fposmod(TAKEOFF_PHASE - pose.phase, 1.0) * length
	var closest := tuning.min_takeoff_distance() - (approach.distance - distance_to_takeoff)
	while at >= closest and out.size() < 8:
		out.append(at)
		at -= length
	return out


## Picks up canter from wherever the horse is, one gait after the other.
func move_off() -> void:
	if state == State.RIDING and asked_gait < HorsePose.Gait.CANTER:
		asked_gait = HorsePose.Gait.CANTER


## Puts the horse back where it started, at a halt.
func respawn(at: Variant = null) -> void:
	if at is Transform3D:
		_spawn = at
	global_transform = _spawn
	velocity = Vector3.ZERO
	speed = 0.0
	asked_gait = HorsePose.Gait.HALT
	balance = 1.0
	stride_setting = 0.0
	coil = 0.0
	flow = 0.0
	_holding = false
	_boost = 0.0
	_asked = false
	_teetering = null
	unseated = 0.0
	_unsteered = 0.0
	_rail_side = 0.0
	_threw_at = 0.0
	if _visual != null:
		_visual.mount_rider()
	state = State.RIDING
	_steer = 0.0
	_yaw_rate = 0.0
	_vertical = 0.0
	_jump_armed = false
	_held = 0.0
	_jump_fence = null
	_slides_into = null
	_stood_at = null
	approach = null
	if bond != null:
		bond.begin_round()
	if ways != null:
		ways.begin_round()
	pose = HorsePose.new()
	if hot:
		# Nobody waits for a horse to pick up canter before every try.
		speed = tuning.hot_speed.y
		asked_gait = HorsePose.Gait.CANTER
	reset_physics_interpolation()


## Draws one tick of a recorded round. Switch off physics processing first.
func show_recorded(at: Transform3D, delta: float) -> void:
	global_transform = at
	speed = pose.speed
	if _visual != null:
		_visual.apply_pose(pose, delta)


func forward() -> Vector3:
	return -global_basis.z


func _physics_process(delta: float) -> void:
	_read_aids()
	if _teetering != null:
		_watch_teetering(delta)
	_look_for_fence()
	if bond != null and not hot:
		_think(delta)
	match state:
		State.RIDING:
			_ride(delta)
		State.JUMPING:
			_fly(delta)
		State.REFUSING:
			_refuse(delta)
		State.FALLEN:
			_run_loose(delta)
	_update_pose(delta)


func _read_aids() -> void:
	if state == State.FALLEN:
		return
	if _external_aids:
		return
	if not accepts_input:
		_aid_steer = 0.0
		_aid_pace = 0.0
		_aid_gait = 0
		return
	_aid_steer = Input.get_axis(&"steer_right", &"steer_left")
	if hot:
		_aid_pace = -float(Input.is_action_pressed(&"jump") or Input.is_action_pressed(&"pace_down"))
		return
	_aid_pace = Input.get_axis(&"pace_down", &"pace_up")
	_aid_gait = 0
	if InputMap.has_action(&"gait_up"):
		_aid_gait = int(Input.is_action_just_pressed(&"gait_up")) \
				- int(Input.is_action_just_pressed(&"gait_down"))
	if Input.is_action_just_pressed(&"jump"):
		ask_to_jump()


# --- On the flat -------------------------------------------------------------------------------

func _ride(delta: float) -> void:
	if hot and asked_gait < HorsePose.Gait.CANTER and _may_go_on():
		asked_gait = HorsePose.Gait.CANTER
	if hot and asked_gait >= HorsePose.Gait.CANTER:
		_follow_the_rail(delta)
		_gather_and_go(delta)
		balance = move_toward(balance, 1.0, delta)
	else:
		_update_pace(delta)
		_update_turn(delta)
		_update_balance(delta)
	_advance_stride(delta)
	unseated = maxf(unseated - tuning.climbs_back * delta, 0.0)
	if approach == null:
		_jump_armed = false
		_asked = false
	elif _go_or_stop(delta) if hot else _consider_jump():
		return
	_move(delta)


## Against the clock she never waits to be told to canter on, unless she has a fence in her face.
func _may_go_on() -> bool:
	if not (accepts_input or _external_aids):
		return false
	return approach == null or approach.fence != _stood_at or absf(_aid_steer) > 0.3


func _update_pace(delta: float) -> void:
	_update_gait(delta)
	var range := tuning.speeds(asked_gait)
	var target := range.y
	var pace := clampf(_aid_pace + stride_setting, -1.0, 1.0)
	if pace > 0.0:
		target = lerpf(range.y, range.z, pace)
	elif pace < 0.0:
		target = lerpf(range.y, range.x, -pace)
	target += tuning.gallop_extra * _open_up(pace, delta)
	if bond != null and asked_gait == HorsePose.Gait.CANTER:
		target = maxf(target + bond.own_pace(), minf(target, tuning.canter_speed.x - 0.4))
	target *= 1.0 - tuning.turn_speed_loss * _turn_load * _turn_load

	var rate := tuning.stride_acceleration
	if speed < range.x - 0.3:
		rate = tuning.gait_acceleration
	elif speed > range.z + 0.3:
		rate = tuning.gait_braking
	elif approach != null and approach.fence == _combination and target < speed:
		rate = tuning.gait_braking  # Horses back off when they land facing another fence.
	# Softens on arrival, like a horse taking up the contact, instead of stopping dead on a number.
	rate *= clampf(absf(target - speed) / 0.5, 0.2, 1.0)
	speed = move_toward(speed, target, rate * delta)


## The two aids of a horse against the clock.
func _gather_and_go(delta: float) -> void:
	_steer = lerpf(_steer, _aid_steer, 1.0 - exp(-tuning.hot_response * delta))
	var hold := _aid_pace < -0.3 and state == State.RIDING
	if hold:
		if not _holding:
			_held_for = 0.0
			felt.emit(&"gather", 0.5)
		_held_for += delta
		_asked = false
		coil = minf(coil + delta / tuning.wind_up, 1.0)
	elif _holding:
		_let_go()
	elif _asked:
		# What was wound up runs out of her while she waits for the fence.
		_asked_for += delta
		coil = maxf(coil - tuning.runs_out * delta, 0.0)
	_holding = hold

	var home := tuning.hot_speed.y + (tuning.flow_pace * flow if state == State.RIDING else -4.0)
	home -= 1.1 * minds_the_rider
	if ways != null:
		home += ways.forward
	if hold:
		home -= tuning.hold_back.x + tuning.hold_back.y * smoothstep(0.5, 2.0, _held_for)
	home += _boost
	_boost = move_toward(_boost, 0.0, tuning.boost_fade * delta)
	home *= 1.0 - (0.05 if hold else tuning.runs_wide) * _steer * _steer
	home = clampf(home, tuning.hot_speed.x, tuning.hot_speed.z)
	speed = move_toward(speed, home, (tuning.hot_drive.x if speed < home else tuning.hot_drive.y) * delta)

	var limit := tuning.turns.y if hold else tuning.turns.x
	_yaw_rate = _steer * limit * (1.0 - 0.6 * minf(pose.stumble, 1.0))
	_turn_load = absf(_steer)
	if _rail_side != 0.0:
		_yaw_rate = _rail_side * tuning.turns.y
	elif approach != null and absf(_aid_steer) < 0.1 and speed > 3.0:
		_yaw_rate += _line_help()
	if ways != null:
		var leg := 1.0 if _boost > 0.0 and _since_sent < 0.12 else 0.0
		_since_sent += delta
		if ways.feel(approach, _aid_steer, leg, speed, delta):
			felt.emit(&"against", 1.0)
		_yaw_rate += ways.pull
	rotate_y(_yaw_rate * delta)


func _let_go() -> void:
	if approach != null and approach.distance < tuning.keeps_ask and _reason_to_refuse() == &"":
		_asked = true
		_asked_for = 0.0
		return
	if coil > 0.3:
		_boost = maxf(_boost, 0.6 + 2.6 * coil * coil)
		speed += 0.9 * coil
		_since_sent = 0.0
		felt.emit(&"push", coil)
	coil = 0.0


## 0..1, how far the horse has opened up into a gallop.
func _open_up(pace: float, delta: float) -> float:
	var room := asked_gait == HorsePose.Gait.CANTER and distance_to_takeoff > tuning.gallop_until \
			and (bond == null or bond.source == null)
	if pace > 0.9 and room and _turn_load < 0.5 and speed > tuning.canter_speed.y:
		_opened += delta
	else:
		_opened = 0.0
	return clampf((_opened - tuning.gallop_ask) / 0.6, 0.0, 1.0)


## Gaits change one step at a time, with the gait aids or by holding leg or rein.
func _update_gait(delta: float) -> void:
	var step := _aid_gait
	_aid_gait = 0
	var range := tuning.speeds(asked_gait)
	var at_top := _aid_pace > 0.5 and speed > lerpf(range.y, range.z, 0.4) - 0.05
	var at_bottom := _aid_pace < -0.5 and speed < lerpf(range.y, range.x, 0.6) + 0.05
	var highest := HorsePose.Gait.GALLOP if tuning.allow_gallop else HorsePose.Gait.CANTER
	if asked_gait == HorsePose.Gait.CANTER and (hot or at_top or approach != null):
		_held = 0.0
	elif at_top or at_bottom:
		_held += delta
	else:
		_held = 0.0
	var needed := tuning.hold_to_change_gait
	if asked_gait >= HorsePose.Gait.CANTER:
		needed = tuning.hold_to_break_canter
	if step == 0 and _held > needed:
		step = 1 if _aid_pace > 0.0 else -1
	if asked_gait == HorsePose.Gait.REIN_BACK and _aid_pace > -0.1:
		step = 1
	if step != 0:
		_held = 0.0
		asked_gait = clampi(asked_gait + step, HorsePose.Gait.REIN_BACK, highest) as HorsePose.Gait


## Shapes the rein aid. Also runs in the air, so the horse lands already answering it.
func _take_rein(delta: float) -> void:
	if absf(_aid_steer) < 0.05 or signf(_aid_steer) != signf(_steer):
		_steer_held = 0.0
	_steer_held += delta
	var build := clampf(_steer_held / tuning.steer_build, 0.0, 1.0)
	# Only a full rein has to build. A thumb or stick asking for less gets it straight away.
	var wanted := signf(_aid_steer) * minf(absf(_aid_steer), lerpf(tuning.steer_start, 1.0, build))
	var letting_go := absf(wanted) < absf(_steer) or wanted * _steer < 0.0
	var response := tuning.straighten_response if letting_go else tuning.steer_response
	_steer = lerpf(_steer, wanted, 1.0 - exp(-response * delta))


func _update_turn(delta: float) -> void:
	_take_rein(delta)
	# A horse finding its feet cannot turn as well.
	var limit := (1.0 - 0.6 * minf(pose.stumble, 1.0)) * minf(tuning.max_yaw_rate, maxf(absf(speed), 0.6) / tuning.min_turn_radius(speed))
	_yaw_rate = _steer * limit
	_turn_load = absf(_steer) if speed > tuning.trot_speed.x else 0.0
	if approach != null and absf(_aid_steer) < 0.1 and speed > tuning.trot_speed.x:
		_yaw_rate += _line_help()
	if bond != null and speed > tuning.trot_speed.x:
		var at_fence := worry_ahead != null and worry_ahead.fence.node == bond.source
		_yaw_rate += bond.drift(worry_ahead.lateral if at_fence else 0.0, at_fence)
	rotate_y(_yaw_rate * delta)


## A horse that sees the fence straightens to it by itself. Never fights the rider's hand.
func _line_help() -> float:
	if approach.distance > 18.0 or approach.distance < 1.0 or approach.cos_angle < 0.9:
		return 0.0
	# Aim at the nearest comfortable part of the rail, so a chosen line off-centre stays chosen.
	var comfortable := approach.fence.width * 0.5 - 0.9
	var miss := approach.lateral - clampf(approach.lateral, -comfortable, comfortable)
	if approach.backwards:
		miss = -miss
	return clampf(atan2(miss, approach.distance) * 2.5, -tuning.line_assist, tuning.line_assist)


func _update_balance(delta: float) -> void:
	# Tight turns and sudden changes of stride cost balance; a steady rhythm brings it back.
	var range := tuning.canter_speed
	var extreme := absf(speed - range.y) / (range.z - range.y) if speed > range.x - 0.1 else 0.0
	var changing := clampf(absf(_aid_pace + stride_setting), 0.0, 1.0) * float(speed > range.x)
	var target := clampf(1.0 - 0.45 * _turn_load * _turn_load - 0.12 * minf(extreme, 1.5)
			- 0.12 * changing, 0.0, 1.0)
	var rate := tuning.balance_recovery if target > balance else tuning.balance_loss * (balance - target)
	balance = move_toward(balance, target, rate * delta)


func _advance_stride(delta: float) -> void:
	var before := pose.phase
	var pace := absf(speed)
	_pushed_off = false
	var gait := tuning.gait_at(speed)
	if gait != pose.gait:
		pose.gait = gait
		gait_changed.emit(gait)
	var length := tuning.stride_length(pace)
	if pace < 0.05:
		return
	if hot:
		# Gathered, the same ground takes more and shorter strides, and it can be heard.
		length *= 1.0 - 0.22 * coil
	elif distance_to_takeoff < INF and gait >= HorsePose.Gait.CANTER:
		length *= _stride_help(length)
	pose.stride_length = length
	var step := pace * delta / length
	pose.phase = fposmod(pose.phase + (step if speed > 0.0 else -step), 1.0)
	_update_lead(delta, pose.phase < before)
	if speed > 0.0:
		_pushed_off = fposmod(TAKEOFF_PHASE - before, 1.0) < step
		_emit_footfalls(before, step, clampf(pace / 8.0, 0.2, 1.0))


## The horse changes lead by itself, between two strides, when it has bent the other way for a while.
func _update_lead(delta: float, new_stride: bool) -> void:
	var against := _steer * pose.lead > 0.25  # Positive steer is left, positive lead is right.
	_lead_wish = _lead_wish + delta if against else 0.0
	if _lead_wish > 0.25 and new_stride and distance_to_takeoff > pose.stride_length * 1.5:
		pose.lead = -pose.lead
		_lead_wish = 0.0


func _emit_footfalls(before: float, step: float, strength: float) -> void:
	var beats: Dictionary = FOOTFALLS.get(pose.gait, {})
	if pose.gait == HorsePose.Gait.CANTER and pose.lead < 0:
		beats = LEFT_CANTER_FOOTFALLS
	for leg: StringName in beats:
		if fposmod(beats[leg] - before, 1.0) < step:
			footfall.emit(leg, strength)


## How much longer or shorter the horse makes this stride to meet the fence well.
func _stride_help(length: float) -> float:
	var to_push := fposmod(TAKEOFF_PHASE - pose.phase, 1.0) * length
	var room := approach.distance - tuning.min_takeoff_distance()
	if room < to_push and room > 0.0:
		return maxf(room / to_push, 0.35)  # No space for a full stride: chip in a short one.
	var most := tuning.stride_adjust_for(approach.fence.height)
	if bond != null:
		most = most * bond.stride_help() + bond.own_strides()
	if approach.fence == _combination:
		most = maxf(most, tuning.combination_adjust)
	return JumpSolver.stride_factor(tuning, most, distance_to_takeoff, length,
			pose.phase, TAKEOFF_PHASE)


func _move(delta: float) -> void:
	_vertical = 0.0 if is_on_floor() else _vertical - tuning.gravity * delta
	var flat := forward() * speed
	velocity = Vector3(flat.x, _vertical, flat.z)
	move_and_slide()
	if hot and is_on_wall():
		_turn_off_the_boards(delta)
	elif is_on_wall():
		# Hitting the boards costs the pace, brushing along them does not.
		var kept := get_real_velocity().dot(forward())
		if absf(kept) < absf(speed):
			speed = move_toward(speed, kept, tuning.refusal_braking * delta)
			if speed < tuning.trot_speed.x:
				asked_gait = mini(asked_gait, HorsePose.Gait.WALK) as HorsePose.Gait


## She will not bury her nose in the boards. She turns along them, and it costs the pace it should.
func _turn_off_the_boards(delta: float) -> void:
	var out := get_wall_normal() * Vector3(1, 0, 1)
	var into := -forward().dot(out)
	if into <= 0.0:
		return
	var side := signf(forward().cross(out).y)
	if absf(_steer) > 0.3:
		side = signf(_steer)  # The way the rider wants out is as good as the other.
	rotate_y(side * tuning.turns.y * clampf(into * 3.0, 0.2, 1.0) * delta)
	speed = move_toward(speed, minf(speed, tuning.hot_speed.x), tuning.refusal_braking * into * delta)


# --- Fences ------------------------------------------------------------------------------------

func _look_for_fence() -> void:
	approach = null
	worry_ahead = null
	distance_to_takeoff = INF
	strides_to_takeoff = INF
	if _stood_at != null and (not is_instance_valid(_stood_at.node)
			or _stood_at.node.global_position.distance_to(global_position) > FRESH_START):
		_stood_at = null
	if state != State.RIDING:
		return
	var ahead := forward()
	for node in get_tree().get_nodes_in_group(&"jump_fences"):
		var view: FenceView = _fences.get(node)
		if view == null:
			view = FenceView.new(node)
			_fences[node] = view
		var a := view.approach(global_position, ahead)
		if a == null or a.distance < 0.0 or a.distance > 30.0 or a.cos_angle < 0.5:
			continue
		if absf(a.lateral) > view.width * 0.5 + 0.6:
			continue
		if approach == null or a.distance < approach.distance:
			approach = a
		if bond != null and a.distance < Bond.SEES_FROM and bond.is_worried_by(node) \
				and (worry_ahead == null or a.distance < worry_ahead.distance):
			worry_ahead = a
	if _just_landed:
		_just_landed = false
		_combination = approach.fence if approach != null \
				and approach.distance < tuning.combination_distance else null
	if approach != null and speed > 0.5:
		var best := tuning.hot_spot if hot else JumpSolver.ideal(tuning, approach.fence.height, approach.spread, speed).distance
		distance_to_takeoff = approach.distance - best
		strides_to_takeoff = distance_to_takeoff / tuning.stride_length(speed)


## The jump aid means "at the next push-off", so it is only taken inside the last stride or so.
func ask_to_jump() -> void:
	if hot or state == State.FALLEN:
		return
	if can_stroke():
		if _since_pat > PAT_EVERY:
			_since_pat = 0.0
			pose.pat = 1.0
			patted.emit()
			_settle(1.0 / PATS)
		return
	if state == State.JUMPING:
		_accept_late_aid()
		return
	if approach != null and distance_to_takeoff < tuning.max_long + pose.stride_length:
		_jump_armed = true
	elif bond != null and (approach == null or distance_to_takeoff > 12.0) \
			and bond.pat(pose.since_landing, speed < 3.0):
		pose.pat = 1.0
		_since_pat = 0.0
		patted.emit()


## Is the horse standing where a hand can reach it?
func can_stroke() -> bool:
	return bond != null and not hot and bond.calm < 1.0 and absf(speed) < 0.3 and is_on_floor() \
			and (state == State.RIDING or state == State.REFUSING and _refusal_time > 0.6)


## Is it still in front of the fence it said no to?
func has_stopped() -> bool:
	return _stood_at != null


## Height of the fence it is in the air over, or 0.
func jumping_height() -> float:
	return _jump_fence.height if _jump_fence != null else 0.0


func jumping_spread() -> float:
	return _jump_fence.spread if _jump_fence != null else 0.0


## Would the jump aid be a pat right now?
func can_pat() -> bool:
	return can_stroke() or bond != null and not hot and state == State.RIDING \
			and (approach == null or distance_to_takeoff > 12.0) and bond.has_pat_due(pose.since_landing)


## A hand moving along the neck. amount 1 settles a horse on a quiet day.
func stroke(amount: float) -> void:
	if amount <= 0.0 or not can_stroke():
		return
	_hand = 0.35
	if _since_pat > PAT_LASTS:
		_since_pat = 0.0
		pose.pat = 1.0
	_settle(amount)


func _settle(amount: float) -> void:
	var at: Node3D = _stood_at.node if _stood_at != null and is_instance_valid(_stood_at.node) else null
	var done := bond.stroke(amount, at)
	stroked.emit(bond.calm)
	if done:
		settled.emit(at)


## The rider was a blink late and the horse had already gone alone: give the lost push back.
func _accept_late_aid() -> void:
	if _air_time > tuning.late_aid_grace:
		return
	_jump.asked = true
	if _full_push <= _plan.takeoff_speed:
		return
	_vertical += _full_push - _plan.takeoff_speed
	_plan.takeoff_speed = _full_push
	_plan.airtime = 2.0 * _full_push / tuning.gravity


## Returns true when the horse left the ground or started to refuse.
func _consider_jump() -> bool:
	if speed <= 0.0:
		return false
	var closest := tuning.min_takeoff_distance()
	var no := _reason_to_refuse()
	if no != &"":
		return _say_no(no)
	var out_of_room := approach.distance <= closest + 0.02
	if out_of_room:
		_take_off(tuning.chip_loss + (0.0 if _jump_armed else tuning.self_takeoff_loss))
		return true
	if not _pushed_off or distance_to_takeoff > tuning.max_long:
		return false
	if _jump_armed:
		_take_off(0.0)
		return true
	# Without an aid the horse goes from the last push-off that still leaves it room.
	if approach.distance - tuning.stride_length(speed) < closest:
		_take_off(tuning.self_takeoff_loss)
		return true
	return false


## Returns true when it started to refuse.
func _say_no(no: StringName) -> bool:
	if approach.fence == _stood_at:
		# Still the same stop. It will not go on from here, only turn away or step back.
		speed = move_toward(speed, 0.0, tuning.refusal_braking * get_physics_process_delta_time())
		if approach.distance <= tuning.refusal_stop_distance + 0.3:
			speed = 0.0
			asked_gait = mini(asked_gait, HorsePose.Gait.HALT) as HorsePose.Gait
		return false
	var stop_at := tuning.refusal_stop_distance + speed * speed / (2.0 * tuning.refusal_braking)
	if hot and absf(_aid_steer) > 0.5 and approach.distance > tuning.refusal_stop_distance + 0.4:
		return false  # Being turned away from it, she goes on past while there is room.
	if approach.distance <= stop_at + 0.1:
		_start_refusal(no)
		return true
	return false


## Against the clock she leaves the ground as she is let go. Asked too soon she waits until she can reach it,
## never let go or never asked she pops over from close in.
func _go_or_stop(delta: float) -> bool:
	if speed <= 0.0:
		return false
	var no := _reason_to_refuse()
	if no != &"":
		return _say_no(no)
	if _asked and approach.distance <= _reach():
		_leap()
		return true
	if approach.distance <= tuning.min_takeoff_distance() + speed * delta:
		_leap()
		return true
	return false


## What the hind legs have in them right now, in m/s upward.
func _push() -> float:
	return tuning.push.x + tuning.push.y * coil + 0.35 * minds_the_rider + (ways.strength if ways != null else 0.0)


## The furthest from the first rail she can leave the ground and still land on the other side of the last one.
func _reach() -> float:
	var up := _push()
	var need := approach.fence.height - tuning.tuck_height + tuning.rub_clearance
	var time := (up + sqrt(maxf(up * up - 2.0 * tuning.gravity * need, 0.0))) / tuning.gravity
	return minf(time * speed - approach.spread - tuning.hoof_reach, tuning.hot_spot + tuning.furthest)


func _leap() -> void:
	_jump_fence = approach.fence
	var told := _asked or _holding
	_off_spot = approach.distance - tuning.hot_spot
	# Held all the way in, she goes when she has to.
	var well := clampf(1.2 - absf(_off_spot) / tuning.spot_room, 0.0, 1.0) if _asked else 0.0
	well *= lerpf(0.6, 1.0, coil)
	var push := _push() - tuning.guesses * _asked_for * float(_asked)
	_plan = JumpSolver.leap(tuning, approach.distance, _jump_fence.height, approach.spread, speed,
			push, tuning.own_margin + tuning.shows_off * well * coil)
	_plan.error = _off_spot
	var quality: StringName = &"perfect" if absf(_off_spot) < 0.5 and coil > 0.4 else &"good" if absf(_off_spot) < 1.0 \
			else &"long" if _off_spot > 0.0 else &"deep"
	_jump = {
		"fence": _jump_fence.node, "number": _jump_fence.number, "quality": quality,
		"error": _off_spot, "rail_down": false, "backwards": approach.backwards,
		"asked": told, "saved": false, "why": _what_was_missing(told),
	}
	_well = well
	_leave_the_ground(quality)
	if absf(_off_spot) > 0.9:
		felt.emit(&"reach" if _off_spot > 0.0 else &"deep", clampf(absf(_off_spot) - 0.5, 0.0, 1.0))


## Why a rail may come down in this jump, if one does.
func _what_was_missing(told: bool) -> StringName:
	if not told:
		return &"alone"
	if _asked and _asked_for > 0.25:
		return &"early"
	if _off_spot < -0.8:
		return &"deep"
	if coil < 0.45:
		return &"dull"
	return &"long" if _off_spot > 0.8 else &""


## Will this stride end in a takeoff? Lets the model start its last push in time.
func _is_jump_coming() -> bool:
	if approach == null or state != State.RIDING or pose.gait < HorsePose.Gait.CANTER:
		return false
	if hot:
		return (_asked or approach.distance < tuning.min_takeoff_distance() + speed * 0.16) and _reason_to_refuse() == &""
	var to_push := fposmod(TAKEOFF_PHASE - pose.phase, 1.0) * pose.stride_length
	var room_after := approach.distance - to_push - pose.stride_length - tuning.min_takeoff_distance()
	return to_push < 0.62 * pose.stride_length and distance_to_takeoff - to_push <= tuning.max_long \
			and (_jump_armed or room_after < 0.0) and _reason_to_refuse() == &""


## Would it stop at the fence ahead if nothing changed?
func will_refuse() -> bool:
	return approach != null and _reason_to_refuse() != &""


## What the last jump lacked, if it was over this fence.
func why_it_fell(fence: Node3D) -> StringName:
	return _jump.get("why", &"") if _jump.get("fence") == fence else &""


func _reason_to_refuse() -> StringName:
	if approach.cos_angle < cos(deg_to_rad(tuning.hot_angle if hot else tuning.max_jump_angle_deg)):
		return &"angle"
	if absf(approach.lateral) > approach.fence.width * 0.5 - tuning.side_clearance:
		return &"line"
	if hot:
		return &"pace" if speed < tuning.hot_least else &""
	if speed < tuning.min_jump_speed(approach.fence.height):
		return &"doubt" if bond != null and bond.is_backing_off() else &"pace"
	if bond != null and bond.will_stop(approach.fence.node):
		return &"doubt"
	if balance < tuning.min_jump_balance:
		return &"balance"
	# A full stride no longer fits and the horse is too unsettled to add a short one.
	if balance < tuning.min_chip_balance and distance_to_takeoff < -0.7:
		return &"distance"
	return &""


func _take_off(margin_loss: float) -> void:
	var used := balance
	_jump_fence = approach.fence
	if bond != null:
		margin_loss -= bond.air()
	_plan = JumpSolver.plan(tuning, approach.distance, _jump_fence.height, approach.spread, speed,
			used, margin_loss)
	_full_push = JumpSolver.plan(tuning, approach.distance, _jump_fence.height, approach.spread, speed,
			used, margin_loss if _jump_armed else margin_loss - tuning.self_takeoff_loss).takeoff_speed
	var was_saved := bond != null and _find_heart()
	var quality := JumpSolver.quality(_plan.error, used)
	_jump = {
		"fence": _jump_fence.node, "number": _jump_fence.number, "quality": quality,
		"error": _plan.error, "rail_down": false, "backwards": approach.backwards,
		"asked": _jump_armed, "saved": was_saved,
	}
	_leave_the_ground(quality)
	if was_saved:
		saved.emit(_jump_fence.node)


func _leave_the_ground(quality: StringName) -> void:
	_deepest = 0.0
	_vertical = _plan.takeoff_speed
	_came_in = speed
	speed = _plan.ground_speed
	_air_time = 0.0
	_jump_armed = false
	_asked = false
	state = State.JUMPING
	pose.phase = TAKEOFF_PHASE
	pose.impact = clampf(_vertical / tuning.max_takeoff_speed, 0.0, 1.0)
	pose.hit = 0.0
	pose.stumble = 0.0
	took_off.emit(_jump_fence.node, quality)


## The rider got it wrong and the rails would come down. A horse that trusts them may find more.
func _find_heart() -> bool:
	var needed := JumpSolver.push_to_clear(tuning, _plan, approach.distance, _jump_fence.height,
			approach.spread, tuning.rub_clearance * 0.5)
	var short := needed - _plan.takeoff_speed
	if short <= 0.0 or short > bond.heart():
		return false
	_plan.takeoff_speed = needed
	_plan.airtime = 2.0 * needed / tuning.gravity
	_full_push = maxf(_full_push, needed)
	return true


func _fly(delta: float) -> void:
	# The rider can already ask for the turn in the air; the horse lands bending that way.
	if hot:
		_steer = lerpf(_steer, _aid_steer, 1.0 - exp(-tuning.hot_response * delta))
		_yaw_rate = _steer * tuning.air_turn
		var hold := _aid_pace < -0.3
		_held_for = _held_for + delta if hold and _holding else 0.0
		_holding = hold
		coil = 0.0
	else:
		_take_rein(delta)
		_yaw_rate = _steer * 0.3
	rotate_y(_yaw_rate * delta)
	_air_time += delta
	var before := global_position
	var flat := forward() * speed
	velocity = Vector3(flat.x, _vertical - 0.5 * tuning.gravity * delta, flat.z)
	_vertical -= tuning.gravity * delta
	move_and_slide()
	_check_rails(before, global_position, forward())
	if _vertical < 0.0 and is_on_floor():
		_land()


func _check_rails(from: Vector3, to: Vector3, heading: Vector3) -> void:
	for reach: float in [tuning.hoof_reach, -tuning.hoof_reach]:
		var hoof := heading * reach + Vector3.UP * tuning.tuck_height
		var hit := {}
		var clearance := _jump_fence.hoof_clearance(from + hoof, to + hoof, hit)
		if hot and not _jump_fence.solid and clearance < tuning.knock_clearance and clearance > -tuning.teeter and _teetering == null:
			_teetering = _jump_fence
			_teeter_hit = hit
			_teeter_left = tuning.teeter_time
			_teeter_push = velocity * 0.3
			hit_strength = 0.3
			_jump_fence.rattle(hit, 0.8)
			rail_rubbed.emit(_jump_fence.node)
		elif _teetering == _jump_fence and hit.get("pole") == _teeter_hit.get("pole") and clearance > -tuning.teeter:
			pass
		elif clearance < tuning.knock_clearance and _jump_fence.solid:
			_catch_on(-clearance)
		elif clearance < tuning.knock_clearance:
			_deepest = maxf(_deepest, -clearance)
			hit_strength = clampf(-clearance / tuning.hard_hit, 0.0, 1.0)
			if hot and -clearance > tuning.goes_through.x:
				hit_strength = 1.0
				_jump_fence.smash(velocity, hit["offset"])
				speed *= 0.86
				_vertical = maxf(_vertical - 0.4, -4.5)
			else:
				_jump_fence.knock(hit, velocity, hit_strength)
			_jump["rail_down"] = true
			balance = maxf(balance - 0.12 - 0.2 * hit_strength, 0.0)
			speed *= 1.0 - 0.06 * hit_strength
			pose.hit = maxf(pose.hit, 0.25 + 0.75 * hit_strength)
			rail_knocked.emit(_jump_fence.node)
		elif clearance < tuning.rub_clearance:
			hit_strength = 0.35 * (1.0 - clearance / tuning.rub_clearance)
			_jump_fence.rattle(hit, hit_strength + 0.1)
			rail_rubbed.emit(_jump_fence.node)


## Timber does not fall. She hits it with her knees, and what happens next is up to how hard.
func _catch_on(deep: float) -> void:
	if deep <= _deepest + 0.02:
		return
	if _deepest == 0.0:
		speed *= 0.88
	_deepest = deep
	hit_strength = clampf(deep / tuning.hard_hit, 0.0, 1.0)
	pose.hit = maxf(pose.hit, 0.25 + 0.75 * hit_strength)
	rail_rubbed.emit(_jump_fence.node)


## Down or not? For half a second nobody knows. The judge sees it when it falls.
func _watch_teetering(delta: float) -> void:
	_teeter_left -= delta
	if _teeter_left > 0.0:
		return
	var fence := _teetering
	_teetering = null
	if not is_instance_valid(fence.node) or not is_instance_valid(_teeter_hit["pole"]) or not _teeter_hit["pole"].freeze:
		return
	hit_strength = 0.0
	fence.knock(_teeter_hit, _teeter_push, 0.0)
	rail_knocked.emit(fence.node)


func _land() -> void:
	var impact := clampf(-_vertical / tuning.max_takeoff_speed, 0.0, 1.0)
	var clumsy := clampf(absf(_plan.error) - 0.3, 0.0, 1.0)
	pose.impact = impact
	pose.stumble = clampf((absf(_plan.error) - 0.8) / 0.6, 0.0, 1.0) * 0.6 + maxf(pose.hit - 0.4, 0.0) * 1.3
	_vertical = 0.0
	if absf(_steer) > 0.25:
		pose.lead = -1 if _steer > 0.0 else 1  # Lands already bending toward the next fence.
	if hot:
		pose.stumble = maxf(pose.hit - 0.4, 0.0) * 1.3
		_come_down()
	else:
		speed *= lerpf(0.97, 0.85, clumsy) * (1.0 - tuning.stumble_speed_loss * pose.stumble)
		balance = clampf(balance - 0.08 - 0.35 * clumsy, 0.0, 1.0)
	state = State.RIDING
	pose.phase = LANDING_PHASE
	_just_landed = true
	pose.since_landing = 0.0
	landed.emit(impact)
	if ways != null:
		ways.landed()
	if pose.stumble > 0.15:
		stumbled.emit(minf(pose.stumble, 1.0))
	footfall.emit(&"lf", 1.0)
	footfall.emit(&"rf", 1.0)
	if bond != null:
		bond.jumped(_jump, pose.hit)
		if pose.stumble > 0.15:
			bond.stumbled(minf(pose.stumble, 1.0))
	jump_finished.emit(_jump)
	_jump_fence = null
	if not hot:
		return
	var lost := maxf(pose.stumble - tuning.seat_holds, 0.0) * tuning.seat_goes
	if _deepest > tuning.goes_through.y:
		_unseat(1.0, &"crashed")
	elif lost > 0.0:
		_unseat(lost, &"crashed" if _deepest > tuning.goes_through.x else &"pecked")


## What a jump leaves her with. Met well it carries her on. From too close it goes up and down and the pace is
## gone, and a rail round her legs takes more.
func _come_down() -> void:
	speed = _came_in * lerpf(0.76, 1.0, minf(_well * 1.6, 1.0)) * (1.0 - 0.16 * pose.hit)
	speed *= 1.0 - tuning.stumble_speed_loss * pose.stumble
	if _jump["rail_down"]:
		flow *= 0.4
		_boost = 0.0
	elif _well > 0.5:
		flow = minf(flow + 1.0 / tuning.flows, 1.0)
		_boost = 0.7 + 1.6 * _well
	else:
		flow = maxf(flow - 0.25, 0.0)
	coil = 0.0
	if _holding:
		coil = 0.3
		# Taken up in the last moment before she lands, nothing is lost and she is half way to the next one.
		if _held_for < tuning.catches:
			coil = 0.65
			_boost += 0.6
			felt.emit(&"first_push", 1.0)


func _start_refusal(reason: StringName) -> void:
	state = State.REFUSING
	_threw_at = speed if hot and speed > tuning.throws_from + 3.0 * minds_the_rider and not _holding else 0.0
	_stood_at = approach.fence
	_refusal_time = 0.0
	_stopped_in = 0.0
	_jump_armed = false
	_refusal_braking = tuning.refusal_braking
	_slides_into = null
	if reason == &"distance" or reason == &"balance":
		# Too unsettled to stop in time: it slides into the fence.
		_slides_into = approach.fence
		var room := maxf(approach.distance - tuning.refusal_slide_distance, 0.1)
		_refusal_braking = speed * speed / (2.0 * room)
	if bond != null:
		bond.stopped(approach.fence.number, reason)
	refused.emit(approach.fence.node, reason)


func _refuse(delta: float) -> void:
	_refusal_time += delta
	var before := speed
	speed = move_toward(speed, 0.0, _refusal_braking * delta)
	if _threw_at > 0.0 and speed < _threw_at * 0.35:
		_throw(&"stopped", _threw_at)
		return
	if before > 1.5 and speed <= 1.5 and _threw_at == 0.0 and not _holding:
		_unseat(clampf((sqrt(2.0 * _refusal_braking * maxf(_stopped_in, 0.0)) - 4.6) * 0.45, 0.0, 0.85), &"stopped")  # Up her neck, and back.
	_stopped_in += before * delta
	if _slides_into != null and speed < 1.5:
		_slides_into.push_over(forward() * maxf(before, 1.0))
		_slides_into = null
	asked_gait = HorsePose.Gait.HALT
	balance = move_toward(balance, 0.3, delta)
	_yaw_rate = 0.0
	_move(delta)
	if speed == 0.0 and _refusal_time > REFUSAL_TIME:
		state = State.RIDING


# --- Staying on ----------------------------------------------------------------------------------

func _unseat(amount: float, how: StringName) -> void:
	if not hot or state == State.FALLEN or amount <= 0.0:
		return
	if unseated < 0.05:
		# Off to the outside of whatever she is doing.
		_slips_to = -signf(_steer) if absf(_steer) > 0.1 else 1.0 if pose.lead > 0 else -1.0
	amount *= 1.0 - 0.35 * minds_the_rider
	unseated += amount if amount < 1.0 else 1.0
	if unseated >= 1.0:
		_throw(how, speed)


func _throw(how: StringName, pace: float) -> void:
	state = State.FALLEN
	_since_fall = 0.0
	unseated = 0.0
	_rail_side = 0.0
	_jump_armed = false
	_threw_at = 0.0
	_loose_turn = 0.0
	var ahead := forward()
	var left := -global_basis.x.normalized()
	var over := ahead * pace * 0.85 + Vector3.UP * 2.3 + left * _slips_to * 2.5  # Clear of her feet.
	var spin := -left * 5.2 + ahead * _slips_to * -1.2  # Heels over head.
	if how == &"slipped":
		over = ahead * pace * 0.8 + Vector3.UP * 0.7 + left * _slips_to * 2.4
		spin = ahead * _slips_to * -3.6 - left * 0.8
	elif how == &"stopped":
		over = ahead * maxf(pace, 5.5) * 0.82 + Vector3.UP * 2.7 + left * _slips_to * 0.4
	if _visual != null:
		boards = boards_near()
		for wall in boards:
			# She drops short of the boards. Nobody flies into the crowd.
			var into := -over.dot(wall.normal)
			var most := maxf(wall.distance_to(global_position) - 0.5, 0.0) / 0.8
			if into > most:
				over += wall.normal * (into - most)
		_visual.throw_rider(over, spin, global_position.y, boards)
	if bond != null:
		bond.stumbled(1.0)
	rider_fell.emit(how)


## The boards within nine metres of her, as planes that face her.
func boards_near() -> Array[Plane]:
	var walls: Array[Plane] = []
	var from := global_position + Vector3.UP * 0.8
	for i in 8:
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 9.0, 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or absf(hit.normal.y) > 0.3:
			continue
		var wall := Plane(hit.normal, hit.position)
		if not walls.any(func(w: Plane) -> bool: return w.is_equal_approx(wall)):
			walls.append(wall)
	return walls


## Where the rider lies, or where the saddle is.
func rider_place() -> Vector3:
	var place: Variant = _visual.rider_place() if _visual != null else null
	return global_position + Vector3.UP * 1.5 if place == null else place


## On she goes with nobody to tell her anything: round whatever stands in her way, and slower and slower.
func _run_loose(delta: float) -> void:
	_since_fall += delta
	_aid_pace = 0.0
	stride_setting = 0.0
	approach = null
	if asked_gait == HorsePose.Gait.HALT:
		speed = move_toward(speed, 0.0, _refusal_braking * delta)
		_yaw_rate = 0.0
	else:
		_loose_turn = move_toward(_loose_turn, _way_out(), 2.5 * delta)
		_aid_steer = _loose_turn
		_gather_and_go(delta)
		_advance_stride(delta)
	_move(delta)
	var judge := get_tree().get_first_node_in_group(&"round_state") as RoundState
	if _since_fall > BACK_ON and (judge == null or judge.forgiving or judge.phase == RoundState.Phase.IDLE):
		respawn()


## Which way a loose horse turns: -1 to 1, positive is left.
func _way_out() -> float:
	var ahead := forward()
	for node in get_tree().get_nodes_in_group(&"jump_fences"):
		var to := (node as Node3D).global_position - global_position
		var far := to.dot(ahead)
		var aside := to.dot(-global_basis.x)
		if far > 0.5 and far < 11.0 and absf(aside) < 3.4:
			return -1.0 if aside > 0.0 else 1.0
	var from := global_position + Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(from, from + ahead * 11.0, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return _loose_turn * 0.3
	return 1.0 if ahead.cross(hit["normal"]).y > 0.0 else -1.0


## Nobody steering, and boards ahead: she goes round with them, as any horse would.
func _follow_the_rail(delta: float) -> void:
	_unsteered = _unsteered + delta if absf(_aid_steer) < 0.05 else 0.0
	if _unsteered < 0.35 or approach != null:
		_rail_side = 0.0
		return
	var ahead := forward()
	var from := global_position + Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(from, from + ahead * 7.5, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_rail_side = move_toward(_rail_side, 0.0, 2.0 * delta)
	else:
		# Once she has picked a side she keeps to it, through a corner too.
		var side := signf(_rail_side) if _rail_side != 0.0 else 1.0 if ahead.cross(hit["normal"]).y > 0.0 else -1.0
		_rail_side = move_toward(_rail_side, side, 3.0 * delta)


# --- A mind of its own ---------------------------------------------------------------------------

func _think(delta: float) -> void:
	if state == State.RIDING:
		var asked := clampf(_aid_pace + (stride_setting if hand_on or stride_setting > 0.0 else 0.0), -1.0, 1.0)
		var seen := bond.look(self, get_tree().get_nodes_in_group(&"spooks"), asked,
				_aid_steer, _turn_load, delta)
		if seen != null:
			noticed.emit(seen, bond.worry(seen))
	if bond.has_eased():
		eased.emit()


func _update_mind(delta: float) -> void:
	var smooth := 1.0 - exp(-7.0 * delta)
	var ears := 0.0
	var at := 0.0
	if state == State.JUMPING or (approach != null and approach.distance < 18.0):
		ears = 0.8
	if bond.source != null:
		ears = 1.0
		at = clampf(bond.bearing, -0.9, 0.9)
	elif pose.gait == HorsePose.Gait.GALLOP:
		ears = -0.3
	ears -= 0.7 * bond.tension * float(bond.source == null)
	if state == State.REFUSING or pose.hit > 0.4 and pose.since_landing < 0.6:
		ears = -0.8
	pose.ears = lerpf(pose.ears, clampf(ears, -1.0, 1.0), smooth)
	pose.attention = lerpf(pose.attention, at, smooth)
	pose.doubt = lerpf(pose.doubt, bond.doubt, smooth)
	pose.tension = lerpf(pose.tension, bond.tension, 1.0 - exp(-2.0 * delta))
	pose.effort = bond.effort
	pose.pat = move_toward(pose.pat, 0.0, delta / 1.2)
	_since_pat += delta
	_hand = maxf(_hand - delta, 0.0)
	pose.stroke = move_toward(pose.stroke, float(_hand > 0.0), 3.0 * delta)


# --- Looks -------------------------------------------------------------------------------------

## Angle to the next thing on the course, as far as a rider can turn to see it.
func _bearing_to_next() -> float:
	if not is_instance_valid(eyes_on) or not eyes_on.is_inside_tree():
		return 0.0
	var next := eyes_on
	if hot and state == State.JUMPING and _jump_fence != null and next == _jump_fence.node:
		# Over the middle of it a rider is already looking for the one after.
		var judge := get_tree().get_first_node_in_group(&"round_state") as RoundState
		if judge != null and judge.after_next() != null:
			next = judge.after_next()
	var to := next.global_position - global_position
	if Vector2(to.x, to.z).length() < 2.5:
		return 0.0
	return clampf(wrapf(atan2(-to.x, -to.z) - global_rotation.y, -PI, PI), -1.2, 1.2)


func _update_pose(delta: float) -> void:
	var pull := 0.0 if state == State.JUMPING else (speed - pose.speed) / delta
	pose.surge = lerpf(pose.surge, clampf(pull, -8.0, 8.0), 1.0 - exp(-8.0 * delta))
	pose.speed = speed
	pose.balance = balance
	pose.refusing = state == State.REFUSING
	pose.airborne = state == State.JUMPING
	pose.jump_coming = _is_jump_coming()
	pose.since_landing += delta
	if not pose.airborne:
		pose.stumble = move_toward(pose.stumble, 0.0, delta / tuning.stumble_time)
	if bond != null:
		_update_mind(delta)
	elif ways != null:
		var smooth := 1.0 - exp(-7.0 * delta)
		pose.ears = lerpf(pose.ears, ways.ears, smooth)
		pose.attention = lerpf(pose.attention, ways.nose, smooth)
	pose.slipping = lerpf(pose.slipping, unseated * _slips_to, 1.0 - exp(-10.0 * delta))
	pose.turn = _steer
	pose.look = lerpf(pose.look, _bearing_to_next(), 1.0 - exp(-6.0 * delta))
	var lean := atan(_yaw_rate * speed / tuning.gravity) * 0.6
	if hot:
		pose.carried = coil
	pose.lean = lerpf(pose.lean, 0.0 if pose.airborne else lean, 1.0 - exp(-7.0 * delta))
	if pose.airborne:
		pose.airtime = _plan.airtime
		pose.flight = clampf(_air_time / _plan.airtime, 0.0, 1.0)
		pose.pitch = atan2(_vertical, speed) * 0.75
		pose.gather = 0.0
	else:
		pose.flight = 0.0
		pose.pitch = lerpf(pose.pitch, 0.0, 1.0 - exp(-12.0 * delta))
		var near := 0.0
		if approach != null and pose.gait >= HorsePose.Gait.CANTER:
			near = clampf(1.0 - distance_to_takeoff / tuning.stride_length(speed), 0.0, 1.0)
		if hot:
			near = coil
			pose.seat = lerpf(pose.seat, -1.0 if _holding else clampf(0.25 + _boost * 0.35, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
		pose.gather = lerpf(pose.gather, 1.0 if pose.refusing else near, 1.0 - exp(-10.0 * delta))
	if _visual != null:
		_visual.apply_pose(pose, delta)
