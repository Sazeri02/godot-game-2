class_name JumpSolver
extends RefCounted
## The maths of a jump, with no nodes in it so it can be tested and tuned on its own.
## The flight is a plain ballistic arc. A rail falls when a folded hoof really passes below it.


class Ideal:
	var distance: float  ## root to first rail at the perfect takeoff
	var takeoff_speed: float
	var airtime: float


class Plan:
	var takeoff_speed: float
	var ground_speed: float
	var airtime: float
	var error: float  ## metres from the ideal spot; positive is long, negative is deep
	var apex: float


static func ideal(t: HorseTuning, height: float, spread: float, speed: float) -> Ideal:
	var v := maxf(speed, 1.0)
	var need := maxf(height - t.tuck_height + t.margin_balanced, 0.0)
	var half_window := (t.hoof_reach + spread * 0.5) / v
	var apex := need + 0.5 * t.gravity * half_window * half_window
	var out := Ideal.new()
	out.takeoff_speed = clampf(sqrt(2.0 * t.gravity * apex), t.min_takeoff_speed, t.max_takeoff_speed)
	out.airtime = 2.0 * out.takeoff_speed / t.gravity
	out.distance = v * out.airtime * 0.5 - spread * 0.5
	return out


## Takeoff speed at which the hooves pass `margin` above the rails, for a jump that was planned.
static func push_to_clear(t: HorseTuning, jump: Plan, distance: float, height: float, spread: float,
		margin: float) -> float:
	var need := height - t.tuck_height + margin
	var t_fore := maxf(distance - t.hoof_reach, 0.05) / jump.ground_speed
	var t_hind := (distance + spread + t.hoof_reach) / jump.ground_speed
	return maxf(need / t_fore + 0.5 * t.gravity * t_fore, need / t_hind + 0.5 * t.gravity * t_hind)


static func plan(t: HorseTuning, distance: float, height: float, spread: float, speed: float,
		balance: float, margin_loss := 0.0) -> Plan:
	var best := ideal(t, height, spread, speed)
	var out := Plan.new()
	out.error = distance - best.distance
	# A horse that is too close shortens over the fence, one that is too far off reaches for it.
	var reach := clampf(out.error / best.distance, -t.bascule_adjust, t.bascule_adjust)
	out.ground_speed = speed * (1.0 + reach * balance)
	var margin := lerpf(t.margin_unbalanced, t.margin_balanced, balance) - margin_loss
	var wanted := push_to_clear(t, out, distance, height, spread, margin)
	var push := 1.0 + t.scope_reserve * balance - t.long_power_loss * maxf(out.error - 0.2, 0.0)
	var limit := minf(best.takeoff_speed * push,
			t.max_takeoff_speed * lerpf(0.8, 1.0, balance))
	out.takeoff_speed = clampf(wanted, t.min_takeoff_speed, maxf(limit, t.min_takeoff_speed))
	out.airtime = 2.0 * out.takeoff_speed / t.gravity
	out.apex = out.takeoff_speed * out.takeoff_speed / (2.0 * t.gravity)
	return out


## The jump of a horse that gets no help: from where she is, at the pace she has, with the push her hind
## legs have in them. She aims to pass `margin` over the rails and gives no more than she needs.
static func leap(t: HorseTuning, distance: float, height: float, spread: float, speed: float,
		push: float, margin: float) -> Plan:
	var out := Plan.new()
	out.error = distance - ideal(t, height, spread, speed).distance
	out.ground_speed = speed
	out.takeoff_speed = clampf(push_to_clear(t, out, distance, height, spread, margin),
			t.min_takeoff_speed, maxf(push, t.min_takeoff_speed))
	out.airtime = 2.0 * out.takeoff_speed / t.gravity
	out.apex = out.takeoff_speed * out.takeoff_speed / (2.0 * t.gravity)
	return out


## Stride length factor that makes a push-off (phase == takeoff_phase) land on the ideal spot.
static func stride_factor(t: HorseTuning, most: float, remaining: float, stride: float,
		phase: float, takeoff_phase: float) -> float:
	if remaining <= 0.0 or remaining > t.stride_adjust_distance:
		return 1.0
	var to_push := fposmod(takeoff_phase - phase, 1.0)
	var strides := remaining / stride
	var count := maxf(roundf(strides - to_push), 0.0) + to_push
	if count < 0.05:
		return 1.0
	return clampf(strides / count, 1.0 - most, 1.0 + most)


static func quality(error: float, balance: float) -> StringName:
	if absf(error) <= 0.28 and balance > 0.6:
		return &"perfect"
	if absf(error) <= 0.6:
		return &"good"
	return &"long" if error > 0.0 else &"deep"
