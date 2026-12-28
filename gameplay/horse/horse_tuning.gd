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
## How much the horse helps by adjusting its own strides toward the ideal spot. The rider's
## lengthening and shortening has to do the rest, so this is the main difficulty setting.
@export var stride_adjust := 0.04
@export var stride_adjust_distance := 14.0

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
	return 1.6 + 0.32 * v


func min_turn_radius(speed: float) -> float:
	var v := absf(speed)
	for i in range(1, turn_radius.size()):
		var a := turn_radius[i - 1]
		var b := turn_radius[i]
		if v <= b.x:
			return lerpf(a.y, b.y, (v - a.x) / (b.x - a.x))
	return turn_radius[-1].y


func min_jump_speed(height: float) -> float:
	return min_jump_speed_big if height >= 1.2 else min_jump_speed_small


## Closest takeoff the horse can manage, root to first rail.
func min_takeoff_distance() -> float:
	return hoof_reach + min_forefoot_distance
