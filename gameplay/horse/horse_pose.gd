class_name HorsePose
extends RefCounted
## Everything a horse model needs to know to draw itself this tick. The controller fills it in;
## the model never talks to the controller directly, so models can be swapped freely.

const FIELDS: Array[StringName] = [&"gait", &"phase", &"lead", &"speed", &"stride_length", &"lean",
	&"turn", &"look", &"balance", &"gather", &"refusing", &"jump_coming", &"airborne", &"flight", &"airtime",
	&"pitch", &"since_landing", &"surge", &"impact",
	&"stumble", &"hit",
	&"ears", &"attention", &"doubt", &"tension", &"effort", &"pat", &"stroke", &"seat", &"ahead", &"carried", &"slipping"]

enum Gait { REIN_BACK, HALT, WALK, TROT, CANTER, GALLOP }

var gait := Gait.HALT
var phase := 0.0  ## 0..1 through the stride, 0 is the left hind footfall
var lead := 1  ## canter lead: 1 right, -1 left
var speed := 0.0
var stride_length := 0.0
var lean := 0.0  ## radians, positive leans left
var turn := 0.0  ## -1..1, positive is left
var look := 0.0  ## where the rider is looking, radians left of straight ahead
var balance := 1.0
var gather := 0.0  ## 0..1, how much the horse is sitting back for the takeoff
var refusing := false
var jump_coming := false  ## true through the last push before the horse leaves the ground
var airborne := false
var flight := 0.0  ## 0..1 from takeoff to landing
var airtime := 0.0
var pitch := 0.0  ## radians along the flight path, positive is nose up
var since_landing := 99.0
var impact := 0.0  ## 0..1, the power of this takeoff, then the weight of the landing
var stumble := 0.0  ## 0..1, how badly the horse pecked on landing; fades as it recovers
var hit := 0.0  ## 0..1, how hard a leg hit a rail in this jump
var surge := 0.0  ## forward acceleration in m/s2, smoothed
# What a horse with a Bond is thinking. All 0 without one.
var ears := 0.0  ## -1 pinned back, 0 soft, 1 pricked
var attention := 0.0  ## where the horse is looking, radians left of straight ahead
var doubt := 0.0  ## 0..1, backing off from what it sees
var tension := 0.0  ## 0..1, how wound up it is
var effort := 0.0  ## 0..1, how hard it is breathing
var pat := 0.0  ## 1 as the rider reaches down to pat the neck, fading to 0
var stroke := 0.0  ## 0..1, the rider's hand is moving along the neck of a standing horse
var seat := 0.0  ## against the clock: -1 the rider sits up and holds, 1 is off the back and sending it on

var ahead := 0.0  ## metres the rider's weight is before (+) or behind her, against the clock
var slipping := 0.0  ## -1..1, how far the rider has slid off to the left (+) or the right of the saddle
var carried := 0.0  ## 0..1, how much of herself she carries behind: light in front, or flat on her shoulders


func copy_from(other: HorsePose) -> void:
	for property in FIELDS:
		set(property, other.get(property))
