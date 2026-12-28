class_name HorsePose
extends RefCounted
## Everything a horse model needs to know to draw itself this tick. The controller fills it in;
## the model never talks to the controller directly, so models can be swapped freely.

enum Gait { REIN_BACK, HALT, WALK, TROT, CANTER, GALLOP }

var gait := Gait.HALT
var phase := 0.0  ## 0..1 through the stride, 0 is the left hind footfall
var lead := 1  ## canter lead: 1 right, -1 left
var speed := 0.0
var stride_length := 0.0
var lean := 0.0  ## radians, positive leans left
var turn := 0.0  ## -1..1, positive is left
var balance := 1.0
var gather := 0.0  ## 0..1, how much the horse is sitting back for the takeoff
var refusing := false
var jump_coming := false  ## true through the last push before the horse leaves the ground
var airborne := false
var flight := 0.0  ## 0..1 from takeoff to landing
var airtime := 0.0
var pitch := 0.0  ## radians along the flight path, positive is nose up
var since_landing := 99.0
