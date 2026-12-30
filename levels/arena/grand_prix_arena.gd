## The grand prix arena at real scale (80 x 60 m footing): course, gates and
## collision here, everything you see around them in the art's surround scene.
@tool
class_name GrandPrixArena
extends Node3D

const FenceScene := preload("res://levels/jumps/jump_fence.tscn")
## What is around the ring at each venue. Loaded when needed, so only one is ever in memory.
const SURROUNDS := {
	"ashbourne": "res://assets/arena/arena_surround.tscn",
	"floodlit": "res://assets/arena/night/night_surround.tscn",
	"evening": "res://assets/arena/evening/evening_surround.tscn",
	"square": "res://assets/arena/square/square_surround.tscn",
	"beach": "res://assets/arena/beach/beach_surround.tscn",
	"lake": "res://assets/arena/lake/lake_surround.tscn",
}

## Seconds. Worked out from the course when left at zero.
@export var time_allowed_s := 0.0

var fences: Array[JumpFence] = []
## The course to build. Set it before the arena enters the tree.
var data: CourseData
## Off for headless course checks, which only need the fences.
var scenery := true


func _ready() -> void:
	if not data:
		data = CourseData.new()
	if time_allowed_s <= 0.0:
		time_allowed_s = data.time_allowed_s()
	if scenery:
		var surround := (load(SURROUNDS.get(data.venue, SURROUNDS.ashbourne)) as PackedScene).instantiate()
		surround.name = "Surround"
		add_child(surround)
	_build_collision()
	_build_course()


func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(data.spawn.heading)), data.spawn.position)


func _build_collision() -> void:
	_solid(Vector3(400, 1, 400), Vector3(0, -0.5, 0))
	var corners := data.rails()
	for i in corners.size():
		var from := corners[i]
		var to := corners[(i + 1) % corners.size()]
		var middle := (from + to) / 2.0
		_solid(Vector3(from.distance_to(to) + 0.15, 1.9, 0.15), Vector3(middle.x, 0.45, middle.y), -(to - from).angle())
	for island in data.islands:
		var round_shape := CylinderShape3D.new()
		round_shape.radius = island.z
		round_shape.height = 1.9
		_body(round_shape, Vector3(island.x, 0.45, island.y))


func _solid(size: Vector3, at: Vector3, turn := 0.0) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_body(box, at, turn)


func _body(what: Shape3D, at: Vector3, turn := 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = at
	body.rotation.y = turn
	var shape := CollisionShape3D.new()
	shape.shape = what
	body.add_child(shape)
	add_child(body)


func _build_course() -> void:
	var course := _group("Course")
	fences.clear()
	FenceKit.place = data.venue
	var themes := FenceKit.themes()
	for row: Dictionary in data.fences:
		var fence := FenceScene.instantiate() as JumpFence
		fence.name = "Fence%d%s" % [row.number, row.element]
		fence.number = row.number
		fence.element = row.element
		fence.type = row.type
		fence.height_m = row.height
		fence.spread_m = row.spread
		fence.spook_kind = StringName(row.get("spook_kind", ""))
		fence.spook = row.get("spook", 0.0)
		fence.accent = themes[(row.number - 1) % themes.size()].accent
		fence.position = row.position
		fence.rotation_degrees.y = row.heading
		course.add_child(fence)
		fences.append(fence)
	var spawn := Marker3D.new()
	spawn.name = "HorseSpawn"
	spawn.transform = spawn_transform()
	add_child(spawn)
	_build_gate(course, "START", data.start)
	_build_gate(course, "FINISH", data.finish)


func _build_gate(parent: Node3D, title: String, mark: Dictionary) -> void:
	var gate := Area3D.new()
	gate.name = title.capitalize()
	gate.add_to_group(title.to_lower() + "_line")
	gate.collision_layer = 0
	gate.collision_mask = JumpFence.LAYER_HORSE
	gate.position = mark.position
	gate.rotation_degrees.y = mark.heading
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
		label.font = load("res://ui/fonts/besley_800.tres")
		label.font_size = 72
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
