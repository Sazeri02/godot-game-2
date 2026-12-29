class_name HorseTuning
extends Resource
## Every number that decides how the horse rides. Distances in metres, speeds in m/s.
## All distances to a fence are measured from the horse's root (under the girth) to the first rail.

@export_group("Gaits")
## Slowest, working and fastest speed. Leg and rein move between them; letting go returns to working.
@export var walk_speed := Vector3(1.4, 1.7, 2.1)
@export var trot_speed := Vector3(3.2, 3.7, 4.2)
@export var canter_speed := Vector3(4.7, 6.25, 8.0)
@export var gallop_speed := Vector3(8.8, 9.8, 11.0)
@export var rein_back_speed := 0.9
## Between fences a horse kept going forward opens up into a hand gallop: this much faster than its
## longest canter, after this many seconds of asking. It comes back by itself at gallop_until metres
## from the takeoff, and a real turn takes it away.
@export var gallop_extra := 1.7
@export var gallop_ask := 0.35
@export var gallop_until := 15.0
## Length of a canter stride: x metres, plus y for every m/s. At 6.25 m/s that is 3.6 m.
@export var canter_stride := Vector2(1.6, 0.32)
## The arena only needs a canter. Cross country can open the gallop.
@export var allow_gallop := false
## Change of speed inside a gait, and between gaits.
@export var stride_acceleration := 2.6
@export var gait_acceleration := 4.2
@export var gait_braking := 5.0
## Holding the leg or rein this long at the end of a gait moves to the next one.
@export var hold_to_change_gait := 0.08
## Breaking canter is a bigger decision, and never happens in front of a fence.
@export var hold_to_break_canter := 1.2

@export_group("Turning")
## Tightest circle at each speed: x is speed, y is radius.
@export var turn_radius: PackedVector2Array = [Vector2(0.0, 0.9), Vector2(1.7, 2.4), Vector2(3.7, 4.6),
	Vector2(4.7, 4.9), Vector2(6.25, 6.8), Vector2(8.0, 10.5), Vector2(11.0, 24.0)]
@export var max_yaw_rate := 1.2
## How fast the horse answers the rein, and how fast it straightens when the rein is released.
@export var steer_response := 9.0
@export var straighten_response := 13.0
## A key is all or nothing, so a held turn starts at this share and tightens over steer_build
## seconds. Taps make small corrections and holds make tight turns.
@export var steer_start := 0.7
@export var steer_build := 0.35
## Share of pace lost in the tightest turn.
@export var turn_speed_loss := 0.1
## How strongly the horse locks on to a fence it is already pointed at, in rad/s.
@export var line_assist := 0.3

@export_group("Balance")
@export var balance_recovery := 0.55
@export var balance_loss := 1.1

@export_group("Jump")
@export var gravity := 9.81
## Height of the folded hooves above the root in flight, and how far fore and hind they are from it.
@export var tuck_height := 0.95
@export var hoof_reach := 0.75
## Clearance a balanced and an unbalanced horse aim for over the rail.
@export var margin_balanced := 0.16
@export var margin_unbalanced := 0.0
## Extra push a balanced horse can find to rescue a bad distance (share of takeoff speed).
@export var scope_reserve := 0.13
## How much it can shorten or stretch in the air to rescue one.
@export var bascule_adjust := 0.08
## Share of push lost for every metre the horse has to reach from a long takeoff.
@export var long_power_loss := 0.16
@export var max_takeoff_speed := 4.9
@export var min_takeoff_speed := 1.9
## Clearance under which a hoof touches the rail, and under which the rail falls.
@export var rub_clearance := 0.05
@export var knock_clearance := 0.0
## A leg this far below the top of the rail hits it as hard as it can, in metres.
@export var hard_hit := 0.2
## Share of pace a full stumble costs, and seconds until the horse has found its feet.
@export var stumble_speed_loss := 0.18
@export var stumble_time := 0.7
## Furthest ahead of the ideal spot the horse will leave the ground.
@export var max_long := 1.4
## Closest the forefeet can come to the first rail and still leave the ground.
@export var min_forefoot_distance := 0.6
## Clearance lost when the rider gives no jump aid and the horse decides alone.
@export var self_takeoff_loss := 0.15
## A jump aid this late, in seconds after the horse went by itself, still counts in full.
@export var late_aid_grace := 0.14
## Clearance lost when the horse has to squeeze in a short last stride.
@export var chip_loss := 0.12
## How much the horse helps by adjusting its own strides toward the ideal spot: x is the height of
## the fence, y the share of a stride. The rider's lengthening and shortening has to do the rest,
## so this is the main difficulty setting. Targets are in docs/game-design.md, section 5.
@export var stride_adjust: PackedVector2Array = [Vector2(1.0, 0.06), Vector2(1.3, 0.02), Vector2(1.6, 0.0)]
@export var stride_adjust_distance := 14.0
## Landing this close to the next part of a double or treble there is no time to ride a stride, so
## the horse sorts out more of it alone.
@export var combination_distance := 8.5
@export var combination_adjust := 0.18

@export_group("Against the clock")
## Only for a horse that is ridden `hot`. It keeps the speed it has been given instead of going back
## to a working canter. x is collected, y what it drifts back to, z flat out.
@export var hot_speed := Vector3(4.6, 6.7, 10.4)
## Pace gained by the leg from a working canter and near the top, and lost by itself, in m/s2.
@export var hot_drive := Vector2(3.4, 1.5)
@export var hot_drift := 0.6
@export var hot_collect := 6.5
## Share of its pace a horse left alone gives up in a tight turn, and how fast.
@export var hot_ease := 0.27
@export var hot_easing := 3.0
## A rider who sits up brings the hind legs under: the turn gets this much tighter.
@export var sit_turn := 0.62
@export var hot_yaw_rate := 1.9
## Sideways pull the feet can hold, in m/s2. Ask for more and the quarters slide out.
@export var grip := 6.8
## Pace a slide costs, in m/s2 for every radian, and how far it can go before the horse loses its feet.
@export var slide_drag := 9.0
@export var slide_limit := 0.42
## Power stored by sitting up, per second: on a straight line, and in a tight turn.
@export var store := Vector2(0.45, 1.0)
@export var store_fade := 0.3
## What all of it is worth: extra drive in m/s2 when the leg comes on, or extra height in metres.
@export var spring_drive := 8.0
@export var spring_lift := 0.14
## Clearance a flat, fast jump loses for every m/s over flat_from.
@export var flat_from := 7.6
@export var flat_loss := 0.05
## How far off a fast horse will stand back, for every m/s over 5, and the turn it can make in the air.
@export var stand_back := 0.12
@export var air_turn := 1.15
## The sharpest slice across a fence it will jump.
@export var hot_angle := 35.0
## A rail touched no deeper than this rolls in its cups for teeter_time seconds before it falls.
@export var teeter := 0.035
@export var teeter_time := 0.55
## How much the horse sorts out its own strides against the clock.
@export var hot_spin := 1.3  ## rad/s she comes round from a standstill, on her hocks
@export var hot_least := 3.8  ## slowest canter that still gets over: a collected one always does
@export var hot_adjust := 0.07

@export_group("Ridden body")
## For a `hot` horse without the easier riding: a HorseBody under a rider's hands, legs and weight.
@export var own_forward := 2.1  ## how much she likes to go
@export var own_strength := 1.2
@export var own_least := 3.2  ## slowest canter she will try a fence from
## The clearance she jumps for when she can, in metres.
@export var own_margin := 0.11
## Legs need time to fold. Over a fence taken faster than the first number they hang lower by the second
## for every m/s.
@export var own_flat := Vector2(6.9, 0.1)
@export var gets_strong := Vector2(6.6, 8.0)  ## m/s: the gallop that sets her alight, a little and fully
@export var pulls := 0.8  ## how much more she wants to go then
@export var trails := 0.22  ## m her legs hang lower then
## Share of the push that is lost when the rider does not go with her, or still holds her in front.
@export var left_behind := 0.13
@export var held_back := 0.06
## Share by which a fence can ask more than she has before she says no: at no trust, and at full trust.
@export var bravery := Vector2(0.28, 0.46)
## Pace she takes off in m/s2 when she has to put in a stride half as long as hers.
@export var chip_props := 7.0
@export var own_heart := 0.25  ## share of what a trusting horse finds extra that is left in this riding
## How much of a turn she takes on herself to stay on her line to a fence: at no trust, and at full trust.
@export var locks_on := Vector2(0.2, 1.1)
## Share of a stride she gives or takes by herself to meet a fence, from this many metres out.
@export var own_eye := Vector2(0.045, 11.0)
@export var own_long := 1.45  ## furthest before the ideal spot that she will go when she is asked
@export var own_late_grace := 0.07

@export_group("Staying on")
## Only for a `hot` horse. Going faster than this she cannot stop any more and tries it, whatever it looks like.
@export var past_stopping := 6.6
## A stop from a pace over this, met without sitting up, sends the rider on over her head.
@export var throws_from := 6.35
## How bad a landing can be (0 to 1) before the seat goes, and how much of the seat goes with the rest.
@export var seat_holds := 0.34
@export var seat_goes := 1.15
## Share of it that is saved by sitting up in time.
@export var braced := 0.45
## A leg this far under the rail, in metres, takes the fence with it; from the second number the rider goes too.
@export var goes_through := Vector2(0.15, 0.26)
## Share of a lost seat won back in a second on a straight line, and the sideways pull in m/s2 against which none is.
@export var climbs_back := 0.75
@export var slips_at := 2.2

@export_group("Willingness")
## Slowest pace for a fence under and over 1.2 m. The horse will not trot a big one.
@export var min_jump_speed_small := 3.0
@export var min_jump_speed_big := 4.5
@export var max_jump_angle_deg := 35.0
@export var min_jump_balance := 0.18
## Below this balance the horse stops instead of squeezing in a short extra stride.
@export var min_chip_balance := 0.5
## Room needed between the horse's centre and the end of the rail.
@export var side_clearance := 0.35
@export var refusal_braking := 14.0
@export var refusal_stop_distance := 1.15
## Where a horse that stops too late slides to: chest into the rails.
@export var refusal_slide_distance := 0.8


func speeds(gait: HorsePose.Gait) -> Vector3:
	match gait:
		HorsePose.Gait.WALK:
			return walk_speed
		HorsePose.Gait.TROT:
			return trot_speed
		HorsePose.Gait.CANTER:
			return canter_speed
		HorsePose.Gait.GALLOP:
			return gallop_speed
		HorsePose.Gait.REIN_BACK:
			return Vector3.ONE * -rein_back_speed
	return Vector3.ZERO


## The gait a horse moving at this speed is really in, whatever was asked.
func gait_at(speed: float) -> HorsePose.Gait:
	if speed < -0.05:
		return HorsePose.Gait.REIN_BACK
	if speed < 0.15:
		return HorsePose.Gait.HALT
	if speed < (walk_speed.z + trot_speed.x) * 0.5:
		return HorsePose.Gait.WALK
	if speed < (trot_speed.z + canter_speed.x) * 0.5:
		return HorsePose.Gait.TROT
	if speed < (canter_speed.z + gallop_speed.x) * 0.5:
		return HorsePose.Gait.CANTER
	return HorsePose.Gait.GALLOP


func stride_length(speed: float) -> float:
	var v := absf(speed)
	match gait_at(v):
		HorsePose.Gait.HALT, HorsePose.Gait.WALK:
			return 0.9 + 0.53 * v
		HorsePose.Gait.TROT:
			return 1.3 + 0.35 * v
	return canter_stride.x + canter_stride.y * v


func min_turn_radius(speed: float) -> float:
	return _read_table(turn_radius, absf(speed))


## How far the horse will change its own stride for a fence this high.
func stride_adjust_for(height: float) -> float:
	return _read_table(stride_adjust, height)


## Straight lines between the points of a table, flat beyond its ends.
static func _read_table(table: PackedVector2Array, x: float) -> float:
	for i in table.size():
		if x <= table[i].x:
			if i == 0:
				return table[0].y
			return remap(x, table[i - 1].x, table[i].x, table[i - 1].y, table[i].y)
	return table[-1].y


func min_jump_speed(height: float) -> float:
	return min_jump_speed_big if height >= 1.2 else min_jump_speed_small


## Closest takeoff the horse can manage, root to first rail.
func min_takeoff_distance() -> float:
	return hoof_reach + min_forefoot_distance
