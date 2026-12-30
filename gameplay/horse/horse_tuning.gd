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
## Only for a horse that is ridden `hot`. Slowest and fastest she will ever go, and between them what she does
## by herself, all in m/s.
@export var hot_speed := Vector3(4.6, 7.4, 10.6)
@export var hot_drive := Vector2(5.0, 3.6)  ## m/s2 up and down
## How fast the rein goes through. Higher is quicker.
@export var hot_response := 15.0
## rad/s she comes round at full rein: left to run, and gathered.
@export var turns := Vector2(0.92, 1.5)
@export var runs_wide := 0.13  ## share of her pace a tight turn costs when she is not gathered
@export var wind_up := 0.7  ## seconds of holding until there is no more to come
## m/s that holding takes off her at once, and after two seconds of it.
@export var hold_back := Vector2(1.0, 1.4)
@export var boost_fade := 1.5  ## m/s2
## Good fences in a row until it does not get any better, and what that is worth in m/s.
@export var flows := 6.0
@export var flow_pace := 1.7
@export var catches := 0.24  ## seconds before the landing in which taking her up again loses nothing

## The best place to leave the ground, in metres before the first rail. How far off it a jump is still worth
## something, and how much further off she will go at all.
@export var hot_spot := 2.5
@export var spot_room := 1.7
@export var furthest := 2.4
@export var keeps_ask := 9.0  ## metres from which she waits with a jump asked for too soon
@export var runs_out := 0.9  ## share of the winding lost in a second of that
@export var guesses := 1.8  ## m/s of push lost in a second of that
## Push of her hind legs in m/s: with nothing wound up, and what all of it adds.
@export var push := Vector2(3.5, 1.4)
## The clearance she jumps for when she can, and what a really good one shows on top, in metres.
## She comes down as quickly as she goes up: a jump against the clock hangs less than one in the schooling ring.
@export var hot_gravity := 11.5
@export var own_margin := 0.11
@export var shows_off := 0.2
@export var air_turn := 1.15  ## rad/s
## The sharpest slice across a fence she will jump.
@export var hot_angle := 48.0
## A rail touched no deeper than this rolls in its cups for teeter_time seconds before it falls.
@export var teeter := 0.035
@export var teeter_time := 0.55
@export var hot_least := 2.6  ## slowest she will try a fence from

@export_group("Staying on")
## Only for a `hot` horse. A stop from a pace over this, met without holding her, sends the rider on over her head.
@export var throws_from := 8.2
## How bad a landing can be (0 to 1) before the seat goes, and how much of the seat goes with the rest.
@export var seat_holds := 0.34
@export var seat_goes := 1.15
## A leg this far under the rail, in metres, takes the fence with it; from the second number the rider goes too.
@export var goes_through := Vector2(0.15, 0.26)
@export var climbs_back := 0.75  ## share of a lost seat won back in a second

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
