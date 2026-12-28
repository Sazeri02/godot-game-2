extends Node3D
## The smallest fence that honours the jump_fences contract, so gameplay tests need no level art.

signal fence_knocked(number: int)

var number := 1
var element := ""
var height_m := 1.4
var spread_m := 0.0
var width_m := 3.6


func _ready() -> void:
	add_to_group(&"jump_fences")
	_add_pole(height_m, 0.0)
	_add_pole(height_m - 0.3, 0.0)
	if spread_m > 0.0:
		_add_pole(height_m, -spread_m)


func _add_pole(top: float, z: float) -> void:
	var pole := RigidBody3D.new()
	pole.mass = 12.0
	pole.freeze = true
	pole.collision_layer = 4
	pole.collision_mask = 5
	pole.position = Vector3(0, top - 0.05, z)
	pole.add_to_group(&"poles")
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = 0.05
	shape.shape.height = width_m
	shape.rotation.z = PI / 2.0
	pole.add_child(shape)
	add_child(pole)
