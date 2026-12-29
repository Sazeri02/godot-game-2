class_name HorseVisual
extends Node3D
## Base for anything that draws the horse. Origin on the ground under the girth, facing -Z.
## The controller moves the root; a visual only poses the body from a HorsePose.

const MODEL_PATH := "res://assets/horse/horse.tscn"


## The real horse when its model is in the project, otherwise the plain stand-in.
static func create() -> HorseVisual:
	if ResourceLoader.exists(MODEL_PATH):
		return ModelHorse.new()
	return StandinHorse.new()


## Called every physics tick.
func apply_pose(_pose: HorsePose, _delta: float) -> void:
	pass


## The rider comes off, with this speed and spin in the world.
func throw_rider(_velocity: Vector3, _spin: Vector3, _ground: Variant = null, _walls: Array[Plane] = []) -> void:
	pass


## Back in the saddle.
func mount_rider() -> void:
	pass


## Where a rider who has come off is, or null.
func rider_place() -> Variant:
	return null
