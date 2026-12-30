## A show jump built at real-world scale. The horse travels along local -Z.
## The origin is on the ground under the middle of the front rail; spread
## extends toward -Z.
## The art comes from FenceKit; physics, positions and signals live here.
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

## What a horse that looks at things makes of this fence, 0 (plain) to 1.
@export var spook_kind: StringName
@export_range(0.0, 1.0) var spook := 0.0
@export var number := 1
## Letter within a combination ("A", "B"), empty otherwise.
@export var element := ""
@export_enum("vertical", "planks", "wall", "oxer", "triple") var type := "vertical"
@export_range(0.6, 1.7, 0.05) var height_m := 1.4
@export_range(0.0, 2.2, 0.05) var spread_m := 0.0
## Rail length between the standards.
@export_range(2.5, 4.0, 0.1) var width_m := 3.6
@export var accent := Color(0.06, 0.16, 0.34)
var knocked := false
var _poles: Array[RigidBody3D] = []
var _homes: Array[Transform3D] = []
var _entries := {}


func _ready() -> void:
	add_to_group("jump_fences")
	var planes := _planes()
	for i in planes.size():
		_build_plane(planes[i].x, planes[i].y, i == 0)
	if type == "wall":
		add_child(FenceKit.wall(width_m, height_m - 0.22, accent))
	_build_clear_zone()
	_build_dressing()
	FenceKit.gather(self)


## Each entry is (z offset, top pole height), approach side first.
func _planes() -> Array[Vector2]:
	match type:
		"oxer":
			return [Vector2(0, height_m - 0.05), Vector2(-spread_m, height_m)]
		"triple":
			return [Vector2(0, height_m - 0.5), Vector2(-spread_m / 2.0, height_m - 0.25), Vector2(-spread_m, height_m)]
	return [Vector2(0, height_m)]


func _build_plane(z: float, top: float, front: bool) -> void:
	var count := 4 if front and type != "triple" else (1 if type == "triple" else 2)
	if type == "wall":
		count = 1
	var rails: Array = []
	var y := top
	for i in count:
		if y < 0.2:
			break
		rails.append(y)
		if type == "planks":
			_add_pole(Vector3(0, y, z), Vector2(0.06, 0.26))
		else:
			_add_pole(Vector3(0, y, z))
		y -= 0.3
	for side: float in [-1.0, 1.0]:
		var standard := FenceKit.standard(accent, type, rails, front)
		standard.position = Vector3(side * (width_m / 2.0 + 0.12), 0, z)
		standard.rotation.y = PI if side < 0 else 0.0
		add_child(standard)
	# A clipped hedge fills the space under an oxer's front rail.
	if front and type == "oxer":
		var hedge := FenceKit.hedge(width_m - 0.2, number)
		hedge.position.z = z
		add_child(hedge)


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

	var art := MeshInstance3D.new()
	# The same pole is always worn the same way, so a course looks alike each time it is ridden.
	var luck := fposmod(number * 0.618 + _poles.size() * 0.377 + at.x, 1.0)
	art.mesh = FenceKit.pole(width_m, accent, 9, luck) if plank == Vector2.ZERO else FenceKit.plank(width_m, plank, accent, luck)
	body.add_child(art)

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


## Flags, number board and planters.
func _build_dressing() -> void:
	var x := width_m / 2.0 + 0.12
	# Red flag on the rider's right, white on the left.
	for side: float in [-1.0, 1.0]:
		var flag := FenceKit.flag(side > 0)
		flag.position = Vector3(side * x, 1.8, 0)
		flag.scale.x = side
		add_child(flag)
		if FenceKit.small_planters:
			var planter := FenceKit.planter(number, accent)
			planter.position = Vector3(side * 2.95, 0, 0)
			add_child(planter)
	var board := FenceKit.number_board(str(number) + element, accent)
	# The second part of a combination has its board closer in.
	board.position = Vector3(x + 0.85, 0, 0.2 if element == "B" or element == "C" else 0.6)
	add_child(board)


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
