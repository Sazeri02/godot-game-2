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

enum State { RIDING, JUMPING, REFUSING }

## Where in the stride the hind legs finish their push, and where the forelegs land again.
const TAKEOFF_PHASE := 0.15
const LANDING_PHASE := 0.3
const REFUSAL_TIME := 1.2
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

@export var tuning: HorseTuning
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
var _stood_at: FenceView  ## the fence it stopped at and is still standing in front of
var _slides_into: FenceView  ## the fence a late refusal is about to take down
var _fences: Dictionary = {}
var _spawn: Transform3D
var _visual: HorseVisual
## The partnership this horse is ridden in, or null.
var bond: Bond
var _since_pat := INF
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
	tuning = HorseRoster.tuning(HorseRoster.chosen, tuning)
	bond = Bond.current
	if bond != null:
		bond.begin_round()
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
	pose = HorsePose.new()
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
	_look_for_fence()
	if bond != null:
		_think(delta)
	match state:
		State.RIDING:
			_ride(delta)
		State.JUMPING:
			_fly(delta)
		State.REFUSING:
			_refuse(delta)
	_update_pose(delta)


func _read_aids() -> void:
	if _external_aids:
		return
	if not accepts_input:
		_aid_steer = 0.0
		_aid_pace = 0.0
		_aid_gait = 0
		return
	_aid_steer = Input.get_axis(&"steer_right", &"steer_left")
	_aid_pace = Input.get_axis(&"pace_down", &"pace_up")
	_aid_gait = 0
	if InputMap.has_action(&"gait_up"):
		_aid_gait = int(Input.is_action_just_pressed(&"gait_up")) \
				- int(Input.is_action_just_pressed(&"gait_down"))
	if Input.is_action_just_pressed(&"jump"):
		ask_to_jump()


# --- On the flat -------------------------------------------------------------------------------

func _ride(delta: float) -> void:
	_update_pace(delta)
	_update_turn(delta)
	_update_balance(delta)
	_advance_stride(delta)
	if approach == null:
		_jump_armed = false
	elif _consider_jump():
		return
	_move(delta)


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
	if asked_gait == HorsePose.Gait.CANTER and (at_top or approach != null):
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
	if distance_to_takeoff < INF and gait >= HorsePose.Gait.CANTER:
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
	if is_on_wall():
		# Hitting the boards costs the pace, brushing along them does not.
		var kept := get_real_velocity().dot(forward())
		if absf(kept) < absf(speed):
			speed = move_toward(speed, kept, tuning.refusal_braking * delta)
			if speed < tuning.trot_speed.x:
				asked_gait = mini(asked_gait, HorsePose.Gait.WALK) as HorsePose.Gait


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
		var ideal := JumpSolver.ideal(tuning, approach.fence.height, approach.spread, speed)
		distance_to_takeoff = approach.distance - ideal.distance
		strides_to_takeoff = distance_to_takeoff / tuning.stride_length(speed)


## The jump aid means "at the next push-off", so it is only taken inside the last stride or so.
func ask_to_jump() -> void:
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
	return bond != null and bond.calm < 1.0 and absf(speed) < 0.3 and is_on_floor() \
			and (state == State.RIDING or state == State.REFUSING and _refusal_time > 0.6)


## Is it still in front of the fence it said no to?
func has_stopped() -> bool:
	return _stood_at != null


## Height of the fence it is in the air over, or 0.
func jumping_height() -> float:
	return _jump_fence.height if _jump_fence != null else 0.0


## Would the jump aid be a pat right now?
func can_pat() -> bool:
	return can_stroke() or bond != null and state == State.RIDING \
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
	var stop_at := tuning.refusal_stop_distance + speed * speed / (2.0 * tuning.refusal_braking)
	var no := _reason_to_refuse()
	if no != &"" and approach.fence == _stood_at:
		# Still the same stop. It will not go on from here, only turn away or step back.
		speed = move_toward(speed, 0.0, tuning.refusal_braking * get_physics_process_delta_time())
		if approach.distance <= tuning.refusal_stop_distance + 0.3:
			speed = 0.0
			asked_gait = mini(asked_gait, HorsePose.Gait.HALT) as HorsePose.Gait
		return false
	if no != &"":
		if approach.distance <= stop_at + 0.1:
			_start_refusal(no)
			return true
		return false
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


## Will this stride end in a takeoff? Lets the model start its last push in time.
func _is_jump_coming() -> bool:
	if approach == null or state != State.RIDING or pose.gait < HorsePose.Gait.CANTER:
		return false
	var to_push := fposmod(TAKEOFF_PHASE - pose.phase, 1.0) * pose.stride_length
	var room_after := approach.distance - to_push - pose.stride_length - tuning.min_takeoff_distance()
	return to_push < 0.62 * pose.stride_length and distance_to_takeoff - to_push <= tuning.max_long \
			and (_jump_armed or room_after < 0.0) and _reason_to_refuse() == &""


## Would it stop at the fence ahead if nothing changed?
func will_refuse() -> bool:
	return approach != null and _reason_to_refuse() != &""


func _reason_to_refuse() -> StringName:
	if approach.cos_angle < cos(deg_to_rad(tuning.max_jump_angle_deg)):
		return &"angle"
	if absf(approach.lateral) > approach.fence.width * 0.5 - tuning.side_clearance:
		return &"line"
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
	_vertical = _plan.takeoff_speed
	speed = _plan.ground_speed
	_air_time = 0.0
	_jump_armed = false
	state = State.JUMPING
	pose.phase = TAKEOFF_PHASE
	pose.impact = clampf(_vertical / tuning.max_takeoff_speed, 0.0, 1.0)
	pose.hit = 0.0
	pose.stumble = 0.0
	took_off.emit(_jump_fence.node, quality)
	if was_saved:
		saved.emit(_jump_fence.node)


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
	_take_rein(delta)
	_yaw_rate = _steer * 0.3
	rotate_y(_yaw_rate * delta)
	_air_time += delta
	var heading := forward()
	var before := global_position
	var flat := heading * speed
	velocity = Vector3(flat.x, _vertical - 0.5 * tuning.gravity * delta, flat.z)
	_vertical -= tuning.gravity * delta
	move_and_slide()
	_check_rails(before, global_position, heading)
	if _vertical < 0.0 and is_on_floor():
		_land()


func _check_rails(from: Vector3, to: Vector3, heading: Vector3) -> void:
	for reach: float in [tuning.hoof_reach, -tuning.hoof_reach]:
		var hoof := heading * reach + Vector3.UP * tuning.tuck_height
		var hit := {}
		var clearance := _jump_fence.hoof_clearance(from + hoof, to + hoof, hit)
		if clearance < tuning.knock_clearance:
			hit_strength = clampf(-clearance / tuning.hard_hit, 0.0, 1.0)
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


func _land() -> void:
	var impact := clampf(-_vertical / tuning.max_takeoff_speed, 0.0, 1.0)
	var clumsy := clampf(absf(_plan.error) - 0.3, 0.0, 1.0)
	pose.impact = impact
	pose.stumble = clampf((absf(_plan.error) - 0.8) / 0.6, 0.0, 1.0) * 0.6 + maxf(pose.hit - 0.4, 0.0) * 1.3
	_vertical = 0.0
	speed *= lerpf(0.97, 0.85, clumsy) * (1.0 - tuning.stumble_speed_loss * pose.stumble)
	balance = clampf(balance - 0.08 - 0.35 * clumsy, 0.0, 1.0)
	state = State.RIDING
	pose.phase = LANDING_PHASE
	_just_landed = true
	pose.since_landing = 0.0
	if absf(_steer) > 0.25:
		pose.lead = -1 if _steer > 0.0 else 1  # Lands already bending toward the next fence.
	landed.emit(impact)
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


func _start_refusal(reason: StringName) -> void:
	state = State.REFUSING
	_stood_at = approach.fence
	_refusal_time = 0.0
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
	if _slides_into != null and speed < 1.5:
		_slides_into.push_over(forward() * maxf(before, 1.0))
		_slides_into = null
	asked_gait = HorsePose.Gait.HALT
	balance = move_toward(balance, 0.3, delta)
	_yaw_rate = 0.0
	_move(delta)
	if speed == 0.0 and _refusal_time > REFUSAL_TIME:
		state = State.RIDING


# --- A mind of its own ---------------------------------------------------------------------------

func _think(delta: float) -> void:
	if state == State.RIDING:
		var seen := bond.look(self, get_tree().get_nodes_in_group(&"spooks"),
				clampf(_aid_pace + (stride_setting if hand_on or stride_setting > 0.0 else 0.0), -1.0, 1.0),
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
	var to := eyes_on.global_position - global_position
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
	pose.turn = _steer
	pose.look = lerpf(pose.look, _bearing_to_next(), 1.0 - exp(-6.0 * delta))
	var lean := atan(_yaw_rate * speed / tuning.gravity) * 0.6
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
		pose.gather = lerpf(pose.gather, 1.0 if pose.refusing else near, 1.0 - exp(-10.0 * delta))
	if _visual != null:
		_visual.apply_pose(pose, delta)
