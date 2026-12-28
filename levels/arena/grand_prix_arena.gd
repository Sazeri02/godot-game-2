## The grand prix arena at real scale (80 x 60 m footing): course, gates and
## collision here, everything you see around them in the art's surround scene.
@tool
class_name GrandPrixArena
extends Node3D

const Course := preload("res://levels/courses/grand_prix_01.gd")
const FenceScene := preload("res://levels/jumps/jump_fence.tscn")
const SurroundScene := preload("res://assets/arena/arena_surround.tscn")
const HALF_X := 40.0
const HALF_Z := 30.0
const ACCENTS: Array[Color] = [
	Color(0.05, 0.13, 0.3), Color(0.02, 0.22, 0.13), Color(0.3, 0.03, 0.07),
	Color(0.03, 0.03, 0.04), Color(0.42, 0.27, 0.04), Color(0.05, 0.2, 0.3),
]

## Seconds. Worked out from the course when left at zero.
@export var time_allowed_s := 0.0

var fences: Array[JumpFence] = []


func _ready() -> void:
	if time_allowed_s <= 0.0:
		time_allowed_s = Course.time_allowed_s()
	var surround := SurroundScene.instantiate()
	surround.name = "Surround"
	add_child(surround)
	_build_collision()
	_build_course()


func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(Course.SPAWN.heading)), Course.SPAWN.position)


func _build_collision() -> void:
	_solid(Vector3(400, 1, 400), Vector3(0, -0.5, 0))
	for side: float in [-1.0, 1.0]:
		_solid(Vector3(HALF_X * 2 + 0.3, 1.9, 0.15), Vector3(0, 0.45, side * HALF_Z))
		_solid(Vector3(0.15, 1.9, HALF_Z * 2), Vector3(side * HALF_X, 0.45, 0))


func _solid(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = at
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)


func _build_course() -> void:
	var course := _group("Course")
	fences.clear()
	for data in Course.FENCES:
		var fence := FenceScene.instantiate() as JumpFence
		fence.name = "Fence%d%s" % [data.number, data.element]
		fence.number = data.number
		fence.element = data.element
		fence.type = data.type
		fence.height_m = data.height
		fence.spread_m = data.spread
		fence.accent = ACCENTS[(data.number - 1) % ACCENTS.size()]
		fence.position = data.position
		fence.rotation_degrees.y = data.heading
		course.add_child(fence)
		fences.append(fence)
	var spawn := Marker3D.new()
	spawn.name = "HorseSpawn"
	spawn.transform = spawn_transform()
	add_child(spawn)
	_build_gate(course, "START", Course.START)
	_build_gate(course, "FINISH", Course.FINISH)


func _build_gate(parent: Node3D, title: String, data: Dictionary) -> void:
	var gate := Area3D.new()
	gate.name = title.capitalize()
	gate.add_to_group(title.to_lower() + "_line")
	gate.collision_layer = 0
	gate.collision_mask = JumpFence.LAYER_HORSE
	gate.position = data.position
	gate.rotation_degrees.y = data.heading
	var box := BoxShape3D.new()
	box.size = Vector3(6, 4, 0.6)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = 2
	gate.add_child(shape)
	parent.add_child(gate)
	var white := _flat(Color(0.86, 0.85, 0.8), 0.5)
	var navy := _flat(Color(0.03, 0.07, 0.16), 0.5)
	for side: float in [-1.0, 1.0]:
		var x := side * 3.2
		_slab(gate, Vector3(0.09, 1.2, 0.09), Vector3(x, 0.6, 0), white)
		_slab(gate, Vector3(0.6, 0.05, 0.3), Vector3(x, 0.025, 0), white)
		_slab(gate, Vector3(0.7, 0.24, 0.04), Vector3(x, 0.85, 0), navy)
		# Red on the rider's right, white on the left.
		var flag := FenceKit.flag(side > 0)
		flag.position = Vector3(x, 1.2, 0)
		flag.scale.x = side
		gate.add_child(flag)
		var label := Label3D.new()
		label.text = title
		label.font = load("res://ui/fonts/BarlowSemiCondensed-SemiBold.ttf")
		label.font_size = 96
		label.pixel_size = 0.0018
		label.outline_size = 0
		label.modulate = Color(0.93, 0.9, 0.82)
		label.position = Vector3(x, 0.85, 0.025)
		gate.add_child(label)


func _group(title: String) -> Node3D:
	var node := Node3D.new()
	node.name = title
	add_child(node)
	return node


func _slab(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parent.add_child(node)


func _flat(colour: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	return m
