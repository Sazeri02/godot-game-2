## A show jump built at real-world scale. The horse travels along local -Z.
## The origin is on the ground under the middle of the front rail; spread
## extends toward -Z.
## Set `standard_scene` / `pole_mesh` to swap in finished art; collision and
## signals stay the same.
@tool
class_name JumpFence
extends Node3D

signal fence_knocked(number: int)
signal fence_cleared(number: int)
signal fence_refused(number: int)

const POLE_RADIUS := 0.05
const LAYER_WORLD := 1
const LAYER_HORSE := 2
const LAYER_POLES := 4
## A pole this far from where it started has left its cups.
const FALLEN_M := 0.08

@export var number := 1
## Letter within a combination ("A", "B"), empty otherwise.
@export var element := ""
@export_enum("vertical", "planks", "wall", "oxer", "triple") var type := "vertical"
@export_range(0.6, 1.7, 0.05) var height_m := 1.4
@export_range(0.0, 2.2, 0.05) var spread_m := 0.0
## Rail length between the standards.
@export_range(2.5, 4.0, 0.1) var width_m := 3.6
@export var accent := Color(0.06, 0.16, 0.34)
## Optional finished art for one upright, origin at ground level.
@export var standard_scene: PackedScene
## Optional finished art for one pole, centred, lying along X, width_m long.
@export var pole_mesh: Mesh

var knocked := false
var _poles: Array[RigidBody3D] = []
var _homes: Array[Transform3D] = []
var _entries := {}
var _white: StandardMaterial3D
var _colour: StandardMaterial3D


func _ready() -> void:
	add_to_group("jump_fences")
	_white = _material(Color(0.93, 0.92, 0.88), 0.45)
	_colour = _material(accent, 0.4)
	var planes := _planes()
	for i in planes.size():
		_build_plane(planes[i].x, planes[i].y, i == 0)
	if type == "wall":
		_build_wall()
	_build_clear_zone()
	_build_flags_and_number()


## Each entry is (z offset, top pole height), approach side first.
func _planes() -> Array[Vector2]:
	match type:
		"oxer":
			return [Vector2(0, height_m - 0.05), Vector2(-spread_m, height_m)]
		"triple":
			return [Vector2(0, height_m - 0.5), Vector2(-spread_m / 2.0, height_m - 0.25), Vector2(-spread_m, height_m)]
	return [Vector2(0, height_m)]


func _build_plane(z: float, top: float, with_filler: bool) -> void:
	var x := width_m / 2.0 + 0.12
	for side in [-1.0, 1.0]:
		if standard_scene:
			var art := standard_scene.instantiate() as Node3D
			add_child(art)
			art.position = Vector3(side * x, 0, z)
		else:
			_box(Vector3(0.14, top + 0.25, 0.14), Vector3(side * x, (top + 0.25) / 2.0, z), _white)
			_box(Vector3(0.18, 0.12, 0.18), Vector3(side * x, top + 0.31, z), _colour)
			_box(Vector3(0.7, 0.08, 0.3), Vector3(side * (x + 0.2), 0.04, z), _white)
			for i in 3:
				_box(Vector3(0.08, top * (0.9 - i * 0.22), 0.05), Vector3(side * (x + 0.17 + i * 0.14), top * (0.9 - i * 0.22) / 2.0, z), _colour if i == 1 else _white)
	var y := top
	var count := 4 if with_filler and type != "triple" else (1 if type == "triple" else 2)
	if type == "wall":
		count = 1
	for i in count:
		if y < 0.2:
			break
		if type == "planks":
			_add_pole(Vector3(0, y, z), Vector2(0.06, 0.26))
		else:
			_add_pole(Vector3(0, y, z))
		y -= 0.3


## A solid-looking wall under one loose top rail.
func _build_wall() -> void:
	var brick := _material(Color(0.42, 0.14, 0.09), 0.9)
	var mortar := _material(Color(0.6, 0.55, 0.47), 0.95)
	var top := height_m - 0.22
	var courses := 6
	var tall := top / courses
	for row in courses:
		var blocks := 8
		var wide := width_m / blocks
		for i in blocks + (row % 2):
			var left := maxf(-width_m / 2.0, -width_m / 2.0 + i * wide - (row % 2) * wide / 2.0)
			var right := minf(width_m / 2.0, -width_m / 2.0 + (i + 1) * wide - (row % 2) * wide / 2.0)
			_box(Vector3(right - left - 0.015, tall - 0.015, 0.32), Vector3((left + right) / 2.0, (row + 0.5) * tall, 0), brick)
	_box(Vector3(width_m, top, 0.28), Vector3(0, top / 2.0, 0), mortar)
	_box(Vector3(width_m + 0.04, 0.07, 0.4), Vector3(0, top + 0.035, 0), _white)


## `plank` is (depth, height); zero means a round pole.
func _add_pole(at: Vector3, plank := Vector2.ZERO) -> void:
	var body := RigidBody3D.new()
	body.mass = 12.0
	body.freeze = true
	body.collision_layer = LAYER_POLES
	body.collision_mask = LAYER_WORLD | LAYER_POLES
	body.position = at
	body.add_to_group("poles")
	add_child(body)

	if pole_mesh:
		var art := MeshInstance3D.new()
		art.mesh = pole_mesh
		body.add_child(art)
	else:
		var bands := 9
		for i in (bands if plank == Vector2.ZERO else 0):
			var mesh := CylinderMesh.new()
			mesh.top_radius = POLE_RADIUS
			mesh.bottom_radius = POLE_RADIUS
			mesh.height = width_m / bands
			mesh.radial_segments = 12
			mesh.rings = 0
			mesh.material = _white if i % 2 == 0 else _colour
			var band := MeshInstance3D.new()
			band.mesh = mesh
			band.rotation.z = PI / 2.0
			band.position.x = -width_m / 2.0 + (i + 0.5) * width_m / bands
			body.add_child(band)

	var collider := CollisionShape3D.new()
	if plank == Vector2.ZERO:
		var round_shape := CylinderShape3D.new()
		round_shape.radius = POLE_RADIUS
		round_shape.height = width_m
		collider.shape = round_shape
		collider.rotation.z = PI / 2.0
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(width_m, plank.y, plank.x)
		collider.shape = box
		for stripe in [[_white, plank.y, plank.x], [_colour, plank.y * 0.35, plank.x + 0.006]]:
			var mesh := BoxMesh.new()
			mesh.size = Vector3(width_m, stripe[1], stripe[2])
			mesh.material = stripe[0]
			var board := MeshInstance3D.new()
			board.mesh = mesh
			body.add_child(board)
	body.add_child(collider)

	_poles.append(body)
	_homes.append(body.transform)


func _build_clear_zone() -> void:
	var zone := Area3D.new()
	zone.name = "ClearZone"
	zone.collision_layer = 0
	zone.collision_mask = LAYER_HORSE
	var box := BoxShape3D.new()
	box.size = Vector3(width_m, 5.0, _depth() + 2.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(0, 2.5, -_depth() / 2.0)
	zone.add_child(shape)
	add_child(zone)
	zone.body_entered.connect(_on_zone_entered)
	zone.body_exited.connect(_on_zone_exited)


func _build_flags_and_number() -> void:
	var front := 0.0
	var x := width_m / 2.0 + 0.12
	# Red flag on the rider's right, white on the left.
	for side in [-1.0, 1.0]:
		var cloth := _material(Color(0.72, 0.04, 0.05) if side > 0 else Color(0.95, 0.95, 0.92), 0.8)
		var top := height_m + 0.6
		_box(Vector3(0.02, 0.4, 0.02), Vector3(side * x, top - 0.05, front), _white)
		_box(Vector3(0.26, 0.17, 0.008), Vector3(side * (x + 0.13), top + 0.06, front), cloth)
	var at := Vector3(x + 0.85, 0.3, front + 0.5)
	if element == "B" or element == "C":
		at.z = front + 0.2
	_box(Vector3(0.36, 0.36, 0.06), at, _white)
	var label := Label3D.new()
	label.text = str(number) + element
	label.font_size = 96
	label.pixel_size = 0.0028
	label.modulate = Color(0.04, 0.05, 0.08)
	label.outline_size = 0
	label.position = at + Vector3(0, 0, 0.035)
	add_child(label)


func _on_zone_entered(body: Node3D) -> void:
	_entries[body] = to_local(body.global_position).z


func _on_zone_exited(body: Node3D) -> void:
	if not _entries.has(body):
		return
	var from: float = _entries[body]
	_entries.erase(body)
	var to := to_local(body.global_position).z
	if from > -_depth() / 2.0 and to < -_depth() / 2.0 and not knocked:
		fence_cleared.emit(number)


func _physics_process(_delta: float) -> void:
	if knocked or Engine.is_editor_hint():
		return
	for i in _poles.size():
		if not _poles[i].freeze and _poles[i].position.distance_to(_homes[i].origin) > FALLEN_M:
			knocked = true
			fence_knocked.emit(number)
			return


func _depth() -> float:
	return 0.0 if type == "vertical" else spread_m


func notify_refused() -> void:
	fence_refused.emit(number)


func reset() -> void:
	knocked = false
	_entries.clear()
	for i in _poles.size():
		_poles[i].freeze = true
		_poles[i].transform = _homes[i]


func _box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)


static func _material(colour: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	return m
