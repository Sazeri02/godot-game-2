class_name StandinHorse
extends HorseVisual
## A plain clay horse and rider posed entirely by code, for tuning the ride before the real model
## arrives. Hooves are placed from the stride itself, so they never slide on the ground.

const LEGS := {
	&"lf": Vector3(-0.17, 1.0, -0.62), &"rf": Vector3(0.17, 1.0, -0.62),
	&"lh": Vector3(-0.17, 1.12, 0.62), &"rh": Vector3(0.17, 1.12, 0.62),
}
## Share of the stride each hoof spends on the ground.
const STANCE := {
	HorsePose.Gait.REIN_BACK: 0.6, HorsePose.Gait.HALT: 1.0, HorsePose.Gait.WALK: 0.62,
	HorsePose.Gait.TROT: 0.42, HorsePose.Gait.CANTER: 0.34, HorsePose.Gait.GALLOP: 0.24,
}

var _body := Node3D.new()
var _neck := Node3D.new()
var _rider := Node3D.new()
var _tail := Node3D.new()
var _bones: Dictionary = {}
var _hooves: Dictionary = {}
var _coat := _material(Color(0.23, 0.12, 0.07), 0.55)
var _dark := _material(Color(0.05, 0.04, 0.035), 0.6)


func _ready() -> void:
	add_child(_body)
	_body.position.y = 1.2
	_ball(_body, Vector3(0, 0.06, -0.42), Vector3(0.58, 0.72, 0.85), _coat)
	_ball(_body, Vector3(0, 0.03, 0.05), Vector3(0.62, 0.68, 1.3), _coat)
	_ball(_body, Vector3(0, 0.1, 0.5), Vector3(0.6, 0.72, 0.85), _coat)
	_neck.position = Vector3(0, 0.2, -0.68)
	_body.add_child(_neck)
	_limb(_neck, Vector3(0, -0.08, 0.05), Vector3(0, 0.62, -0.5), 0.24, 0.13, _coat)
	_limb(_neck, Vector3(0, 0.0, 0.16), Vector3(0, 0.74, -0.42), 0.05, 0.04, _dark)
	_limb(_neck, Vector3(0, 0.66, -0.5), Vector3(0, 0.32, -0.95), 0.13, 0.07, _coat)
	for side: float in [-0.06, 0.06]:
		_limb(_neck, Vector3(side, 0.74, -0.47), Vector3(side * 1.4, 0.9, -0.49), 0.035, 0.008, _coat)
	_tail.position = Vector3(0, 0.26, 0.9)
	_body.add_child(_tail)
	_limb(_tail, Vector3.ZERO, Vector3(0, -0.75, 0.2), 0.07, 0.03, _dark)
	_build_rider()
	for leg: StringName in LEGS:
		var thick := 0.13 if leg.ends_with("f") else 0.17
		_bones[leg] = [_bone(thick, 0.065, _coat), _bone(0.055, 0.045, _dark)]
		_hooves[leg] = _ball(self, Vector3.ZERO, Vector3(0.13, 0.1, 0.15), _dark)


func _build_rider() -> void:
	var jacket := _material(Color(0.04, 0.06, 0.13), 0.8)
	var white := _material(Color(0.85, 0.84, 0.8), 0.8)
	_rider.position = Vector3(0, 0.42, -0.02)
	_body.add_child(_rider)
	_ball(_body, Vector3(0, 0.4, 0.06), Vector3(0.36, 0.1, 0.55), _dark)
	_limb(_rider, Vector3(0, 0.06, 0.08), Vector3(0, 0.58, -0.08), 0.15, 0.17, jacket)
	_ball(_rider, Vector3(0, 0.82, -0.14), Vector3(0.2, 0.25, 0.23), white)
	_ball(_rider, Vector3(0, 0.88, -0.14), Vector3(0.25, 0.2, 0.29), _dark)
	for side: float in [-1.0, 1.0]:
		_limb(_rider, Vector3(side * 0.1, 0.05, 0.08), Vector3(side * 0.3, -0.18, -0.3), 0.1, 0.07, white)
		_limb(_rider, Vector3(side * 0.3, -0.18, -0.3), Vector3(side * 0.31, -0.62, -0.08), 0.065, 0.05, _dark)
		_limb(_rider, Vector3(side * 0.2, 0.52, -0.08), Vector3(side * 0.2, 0.24, -0.26), 0.055, 0.045, jacket)
		_limb(_rider, Vector3(side * 0.2, 0.24, -0.26), Vector3(side * 0.08, 0.2, -0.56), 0.045, 0.035, jacket)


func apply_pose(pose: HorsePose, _delta: float) -> void:
	var beat := pose.phase * TAU
	var bob := 0.0
	var rock := 0.0
	match pose.gait:
		HorsePose.Gait.WALK:
			bob = 0.012 * sin(beat * 2.0)
		HorsePose.Gait.TROT:
			bob = 0.035 * sin(beat * 2.0)
		HorsePose.Gait.CANTER, HorsePose.Gait.GALLOP:
			bob = 0.05 * sin(beat - 2.6)
			rock = 0.075 * sin(beat + 0.9)
	if pose.airborne:
		bob = 0.0
		rock = 0.0
	var landing := exp(-pose.since_landing * 6.0) * (0.0 if pose.airborne else 1.0)
	_body.position.y = 1.2 + bob - 0.07 * pose.gather - 0.08 * landing
	_body.rotation = Vector3(pose.pitch + rock + 0.06 * pose.gather - 0.1 * landing, 0, pose.lean)
	# The neck stretches over the fence and balances the canter.
	var arc := sin(pose.flight * PI) if pose.airborne else 0.0
	_neck.rotation = Vector3(-rock * 1.4 - 0.45 * arc + 0.12 * pose.gather, pose.turn * 0.22, 0)
	_tail.rotation.x = -0.12 * pose.speed / 6.0 - 0.5 * arc
	# Rider: upright on the flat, folding into a two-point seat over the fence.
	_rider.rotation.x = -0.28 * clampf(pose.speed / 6.0, 0.0, 1.0) - 0.5 * arc - pose.pitch * 0.5
	_rider.position.y = 0.42 + 0.1 * arc + bob * 0.4
	for leg: StringName in LEGS:
		_place_leg(leg, pose)


func _place_leg(leg: StringName, pose: HorsePose) -> void:
	var fore := leg.ends_with("f")
	var hip: Vector3 = LEGS[leg]
	var top := _body.transform * (hip - Vector3(0, 1.2, 0))
	var hoof := Vector3(hip.x, 0.05, hip.z)
	if pose.airborne:
		hoof = _flight_hoof(fore, hip, pose.flight)
	elif pose.gait != HorsePose.Gait.HALT:
		var beats: Dictionary = HorseController.FOOTFALLS[pose.gait]
		var stance: float = STANCE[pose.gait]
		var at := fposmod(pose.phase - beats[leg], 1.0)
		var travel := pose.stride_length * stance
		if at < stance:
			hoof.z += lerpf(-travel * 0.5, travel * 0.5, at / stance)
		else:
			var swing := (at - stance) / (1.0 - stance)
			hoof.z += lerpf(travel * 0.5, -travel * 0.5, smoothstep(0.0, 1.0, swing))
			hoof.y += sin(swing * PI) * clampf(0.08 + pose.speed * 0.045, 0.08, 0.36)
	var knee := _joint(top, hoof, 0.56, 0.56 if fore else 0.64, -1.0 if fore else 1.0)
	_stretch(_bones[leg][0], top, knee)
	_stretch(_bones[leg][1], knee, hoof)
	_hooves[leg].position = hoof


## Folded through the middle of the flight, reaching for the ground at each end.
func _flight_hoof(fore: bool, hip: Vector3, flight: float) -> Vector3:
	var fold := smoothstep(0.0, 0.16, flight) * (1.0 - smoothstep(0.74, 1.0, flight)) if fore \
			else smoothstep(0.08, 0.4, flight) * (1.0 - smoothstep(0.88, 1.0, flight))
	var open := Vector3(hip.x, 0.1, hip.z - 0.3) if fore else Vector3(hip.x, 0.05, hip.z + 0.35)
	var tucked := Vector3(hip.x, 0.95, hip.z - 0.2) if fore else Vector3(hip.x, 0.95, hip.z + 0.5)
	return open.lerp(tucked, fold)


## Two-bone knee or hock position, bending toward -Z (bend < 0) or +Z.
func _joint(a: Vector3, b: Vector3, upper: float, lower: float, bend: float) -> Vector3:
	var span := b - a
	var reach := clampf(span.length(), 0.05, upper + lower - 0.002)
	var along := (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
	var out := sqrt(maxf(upper * upper - along * along, 0.0))
	var direction := span.normalized()
	var side := direction.cross(Vector3.RIGHT).normalized()
	if side.z * bend < 0.0:
		side = -side
	return a + direction * along + side * out


func _bone(top: float, bottom: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = 1.0
	mesh.radial_segments = 14
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	add_child(node)
	return node


## Lays a unit cylinder between two points, its top at `from`.
func _stretch(node: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var axis := from - to
	var up := axis.normalized()
	var side := up.cross(Vector3.BACK).normalized()
	node.transform = Transform3D(Basis(side, axis, side.cross(up)), (from + to) * 0.5)


func _limb(parent: Node3D, from: Vector3, to: Vector3, start: float, end: float, material: Material) -> void:
	var node := _bone(start, end, material)
	node.reparent(parent, false)
	_stretch(node, from, to)
	_ball(parent, from, Vector3.ONE * start * 2.0, material)
	_ball(parent, to, Vector3.ONE * end * 2.0, material)


func _ball(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 12
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.scale = size
	parent.add_child(node)
	return node


static func _material(colour: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	return m
