class_name HorseVisual
extends Node3D
## Base for anything that draws the horse. Origin on the ground under the girth, facing -Z.
## The controller moves the root; a visual only poses the body from a HorsePose.


## Called every physics tick.
func apply_pose(_pose: HorsePose, _delta: float) -> void:
	pass
