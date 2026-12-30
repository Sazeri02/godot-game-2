class_name LooseCrowd
extends Node3D
## People on their feet in the ring: they run at the horse, take hold of the rope, and are shaken off it.

enum Doing { AWAY, RUN, HOLD, FLY, LIE, DIVE, BUCKET, GONE }

const MOST := 14
const LOOKS: Array[int] = [0, 5, 7, 8]
const ARMS_UP := 20
const DISMAY := 19
const STAND := 13

class Person:
	var doing := Doing.AWAY
	var at := Vector3.ZERO
	var go := Vector3.ZERO
	var facing := 0.0
	var who := 0
	var luck := 0.0
	var node := 0  ## where on the rope
	var grip := 0.0
	var clock := 0.0
	var stride := 0.0
	var tip := 0.0  ## 0 upright, 1 flat on their front
	var roll := 0.0
	var spin := 0.0
	var pace := 5.0
	var brave := 1.0

var people: Array[Person] = []
var _multi := MultiMesh.new()


func _ready() -> void:
	var light := SquareSurround.SHADE.duplicate()
	light["sun"] = Vector3(0.30, 0.26, 0.20)
	light["sky"] = Vector3(0.72, 0.72, 0.76)
	var material := ShaderMaterial.new()
	material.shader = load("res://rough/people_loose.gdshader")
	for pair: Array in [["poses", "guest_poses.res"], ["corners", "guest_corners.res"], ["colours", "guests.webp"], ["dye", "guests_dye.webp"]]:
		material.set_shader_parameter(pair[0], load(Guests.HERE + pair[1]))
	for key: String in light:
		material.set_shader_parameter(key, light[key])
	_multi.transform_format = MultiMesh.TRANSFORM_3D
	_multi.use_custom_data = true
	_multi.mesh = Guests._mesh()
	_multi.instance_count = MOST
	_multi.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _multi
	node.material_override = material
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-30, -1, -20), Vector3(60, 8, 40))
	add_child(node)


func join(at: Vector3) -> Person:
	if people.size() >= MOST:
		return null
	var one := Person.new()
	one.at = at
	one.who = LOOKS[people.size() % LOOKS.size()]
	one.luck = fposmod(people.size() * 0.381 + 0.07, 1.0)
	one.doing = Doing.RUN
	one.pace = randf_range(4.6, 5.9)
	one.stride = randf()
	people.append(one)
	return one


func _process(_delta: float) -> void:
	_multi.visible_instance_count = people.size()
	for i in people.size():
		var one := people[i]
		var turn := Basis(Vector3.UP, one.facing)
		var pose := float(STAND)
		match one.doing:
			Doing.RUN, Doing.GONE:
				pose = -1.0 - fposmod(one.stride, 1.0) * 0.99
				turn = turn * Basis(Vector3.RIGHT, 0.24)
			Doing.HOLD:
				pose = ARMS_UP
			Doing.FLY, Doing.DIVE:
				pose = ARMS_UP
			Doing.LIE:
				pose = DISMAY if one.tip < 0.4 else float(ARMS_UP)
		# Flat out behind a horse, arms first, on their front; standing, they lean back against it.
		turn = turn * Basis(Vector3.RIGHT, one.tip * PI * 0.47) * Basis(Vector3.UP, one.roll)
		_multi.set_instance_transform(i, Transform3D(turn, one.at + Vector3.UP * 0.16 * maxf(one.tip, 0.0)))
		_multi.set_instance_custom_data(i, Color(one.who, one.luck, pose, 1.0))
