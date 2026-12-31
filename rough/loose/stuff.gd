class_name LooseStuff
extends Node3D
## The market: everything that can be knocked over, what it looks like and what it costs.
## Nothing moves until somebody comes through it. Each kind is one MultiMesh, however many there are.

signal broken(kind: StringName, price: float, at: Vector3, hard: float)

const HERE := "res://assets/arena/square/"
const FRUIT := {&"orange": [0.045, Color(0.92, 0.36, 0.03), 0.5], &"lemon": [0.036, Color(0.95, 0.78, 0.10), 0.4],
	&"tomato": [0.040, Color(0.72, 0.06, 0.03), 0.3], &"melon": [0.13, Color(0.13, 0.27, 0.08), 6.0]}
const LARGE := 1.25  ## fruit is a little bigger than it was picked, or it cannot be seen from a horse

class Part:
	var body: RigidBody3D
	var kind: StringName
	var price := 0.0
	var home := Transform3D()
	var set_ := 0
	var loose := false
	var tint := Color.WHITE
	var reach := 0.4

var parts: Array[Part] = []
var sets: Array[Vector3] = []  ## where each stall stands: x, z and how far out it reaches; reach 0 once it is wrecked
var _homes: Array[Vector3] = []
var _many := {}
var _of_kind := {}
var _meshes := {}
var _shapes := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 5
	_make_meshes()
	_set_out()
	for kind: StringName in _of_kind:
		var list: Array = _of_kind[kind]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = _meshes[kind]
		multi.instance_count = list.size()
		for i in list.size():
			multi.set_instance_transform(i, list[i].home)
			multi.set_instance_color(i, list[i].tint)
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.custom_aabb = AABB(Vector3(-30, -1, -20), Vector3(60, 12, 40))
		if FRUIT.has(kind) or kind in [&"cup", &"plate", &"bottle"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_many[kind] = multi


# What things look like ---------------------------------------------------------------------------------------------

func _wood(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(HERE + "planks.jpg")
	m.albedo_color = colour
	m.vertex_color_use_as_albedo = true
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.8
	m.roughness = 0.85
	return m


func _plain(rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _boxes(list: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for one: Array in list:
		var box := BoxMesh.new()
		box.size = one[1]
		var at := Transform3D(Basis.from_euler(one[3]) if one.size() > 3 else Basis(), one[0])
		var arrays := box.get_mesh_arrays()
		var colours := PackedColorArray()
		colours.resize(24)
		colours.fill(one[2] if one.size() > 2 else Color.WHITE)
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TANGENT] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tool.append_from(mesh, 0, at)
	return tool.commit()


func _lathe(profile: Array, around: int, colours: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		tool.set_color(colours[mini(i, colours.size() - 1)])
		for k in around:
			var t0 := TAU * k / around
			var t1 := TAU * (k + 1) / around
			var p := [Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x), Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x), Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x), Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)]
			for c: int in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(p[c])
	tool.generate_normals()
	tool.index()
	return tool.commit()


func _put(kind: StringName, mesh: Mesh, material: Material, shape: Shape3D) -> void:
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, material)
	_meshes[kind] = mesh
	_shapes[kind] = shape


func _box_shape(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape


func _make_meshes() -> void:
	for kind: StringName in FRUIT:
		var ball := SphereMesh.new()
		ball.radius = FRUIT[kind][0] * LARGE * 1.25
		ball.height = ball.radius * (2.5 if kind == &"lemon" else 1.9)
		ball.radial_segments = 10
		ball.rings = 5
		var skin := _plain(0.45)
		var shape := SphereShape3D.new()
		shape.radius = ball.radius
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ball.get_mesh_arrays())
		_put(kind, mesh, skin, shape)
	var crate: Array = []
	for y in 3:
		for z: float in [-0.19, 0.19]:
			crate.append([Vector3(0, 0.045 + y * 0.085, z), Vector3(0.56, 0.065, 0.012)])
		for x: float in [-0.28, 0.28]:
			crate.append([Vector3(x, 0.045 + y * 0.085, 0), Vector3(0.012, 0.065, 0.38)])
	crate.append([Vector3(0, 0.01, 0), Vector3(0.56, 0.012, 0.38)])
	for x: float in [-0.26, 0.26]:
		for z: float in [-0.17, 0.17]:
			crate.append([Vector3(x, 0.13, z), Vector3(0.03, 0.26, 0.03)])
	for one: Array in crate:
		one[0].y -= 0.13
	_put(&"crate", _boxes(crate), _wood(Color(1.5, 1.25, 0.95)), _box_shape(Vector3(0.57, 0.26, 0.4)))
	_put(&"board", _boxes([[Vector3.ZERO, Vector3(2.7, 0.045, 0.95)]]), _wood(Color(1.0, 0.82, 0.62)), _box_shape(Vector3(2.7, 0.05, 0.95)))
	_put(&"trestle", _boxes([[Vector3(0, 0.36, 0), Vector3(0.06, 0.06, 0.86)], [Vector3(0.1, 0, 0.36), Vector3(0.04, 0.76, 0.05), Color.WHITE, Vector3(0, 0, 0.26)], [Vector3(-0.1, 0, 0.36), Vector3(0.04, 0.76, 0.05), Color.WHITE, Vector3(0, 0, -0.26)],
		[Vector3(0.1, 0, -0.36), Vector3(0.04, 0.76, 0.05), Color.WHITE, Vector3(0, 0, 0.26)], [Vector3(-0.1, 0, -0.36), Vector3(0.04, 0.76, 0.05), Color.WHITE, Vector3(0, 0, -0.26)]]), _wood(Color(0.9, 0.72, 0.52)), _box_shape(Vector3(0.4, 0.76, 0.86)))
	_put(&"pole", _boxes([[Vector3.ZERO, Vector3(0.055, 2.5, 0.055)]]), _wood(Color(0.85, 0.7, 0.52)), _box_shape(Vector3(0.06, 2.5, 0.06)))
	# Striped canvas, sagging between its poles.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var stripe := Color(0.93, 0.90, 0.82) if i % 2 else Color.WHITE
		tool.set_color(stripe if i % 2 else Color(1, 1, 1, 0.0))
		for j in 8:
			var spot := func(a: int, b: int) -> Vector3:
				var u := a / 12.0
				var v := b / 8.0
				var fall := 0.0 if v < 0.85 else -(v - 0.85) * 1.7
				return Vector3((u - 0.5) * 3.0, 0.35 * (0.5 - v) - 0.22 * sin(PI * u) * sin(PI * v) + fall, (minf(v, 0.88) - 0.5) * 2.2)
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				tool.add_vertex(spot.call(i + c[0], j + c[1]))
	tool.generate_normals()
	var canvas := ShaderMaterial.new()
	canvas.shader = load("res://rough/loose/canvas.gdshader")
	_put(&"awning", tool.commit(), canvas, _box_shape(Vector3(3.0, 0.16, 2.0)))
	var red := Color(0.30, 0.035, 0.03)
	_put(&"chair", _boxes([[Vector3(0, 0, 0), Vector3(0.40, 0.03, 0.40), red], [Vector3(0, 0.40, -0.19), Vector3(0.38, 0.10, 0.02), red], [Vector3(0, 0.24, -0.19), Vector3(0.38, 0.05, 0.02), red],
		[Vector3(-0.18, 0.0, -0.19), Vector3(0.03, 0.92, 0.03), red], [Vector3(0.18, 0.0, -0.19), Vector3(0.03, 0.92, 0.03), red], [Vector3(-0.18, -0.23, 0.18), Vector3(0.03, 0.46, 0.03), red], [Vector3(0.18, -0.23, 0.18), Vector3(0.03, 0.46, 0.03), red]]),
		_plain(0.5), _box_shape(Vector3(0.42, 0.9, 0.42)))
	var iron := Color(0.06, 0.07, 0.065)
	_put(&"round", _lathe([Vector2(0.0, 0.37), Vector2(0.36, 0.37), Vector2(0.36, 0.34), Vector2(0.03, 0.34), Vector2(0.03, -0.32), Vector2(0.22, -0.36), Vector2(0.0, -0.36)], 14, [Color(0.86, 0.84, 0.80), Color(0.7, 0.7, 0.68), iron]), _plain(0.4), _box_shape(Vector3(0.6, 0.74, 0.6)))
	var china := Color(0.95, 0.94, 0.91)
	_put(&"cup", _lathe([Vector2(0.0, 0.0), Vector2(0.10, 0.012), Vector2(0.03, 0.014), Vector2(0.045, 0.10), Vector2(0.038, 0.10), Vector2(0.03, 0.07), Vector2(0, 0.07)], 9, [china, china, china, china, Color(0.2, 0.09, 0.04)]), _plain(0.25), _box_shape(Vector3(0.12, 0.10, 0.12)))
	_put(&"plate", _lathe([Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.16, 0.03), Vector2(0.09, 0.008), Vector2(0.0, 0.008)], 12, [china]), _plain(0.25), _box_shape(Vector3(0.28, 0.03, 0.28)))
	var glass := Color(0.05, 0.12, 0.05)
	_put(&"bottle", _lathe([Vector2(0.0, -0.15), Vector2(0.045, -0.15), Vector2(0.045, 0.05), Vector2(0.016, 0.10), Vector2(0.016, 0.18), Vector2(0, 0.18)], 9, [glass, glass, glass, glass, Color(0.45, 0.05, 0.06)]), _plain(0.15), _box_shape(Vector3(0.09, 0.32, 0.09)))
	var oak := Color(0.95, 0.80, 0.62)
	var hoop := Color(0.16, 0.15, 0.15)
	var cask := _lathe([Vector2(0.0, -0.44), Vector2(0.27, -0.44), Vector2(0.295, -0.36), Vector2(0.31, -0.30), Vector2(0.345, -0.08), Vector2(0.345, 0.08), Vector2(0.31, 0.30), Vector2(0.295, 0.36), Vector2(0.27, 0.44), Vector2(0.27, 0.41), Vector2(0.0, 0.41)], 16, [oak, hoop, oak, oak, hoop, oak, oak, hoop, oak, oak])
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.33
	cylinder.height = 0.88
	_put(&"cask", cask, _wood(Color(0.85, 0.66, 0.46)), cylinder)
	var clay := Color(0.62, 0.30, 0.17)
	var pot: ArrayMesh = _lathe([Vector2(0.0, -0.22), Vector2(0.16, -0.22), Vector2(0.23, 0.12), Vector2(0.26, 0.12), Vector2(0.26, 0.2), Vector2(0.21, 0.2), Vector2(0.21, 0.15), Vector2(0, 0.17)], 12, [clay, clay, clay, clay, clay, clay, Color(0.08, 0.06, 0.04)])
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves.append_from(pot, 0, Transform3D())
	for i in 46:
		var turn := _rng.randf() * TAU
		var out := Vector3(cos(turn), 0, sin(turn)) * sqrt(_rng.randf()) * 0.30
		var bloom := i > 26
		var size := 0.045 if bloom else 0.085
		var box := BoxMesh.new()
		box.size = Vector3(size, size * 0.3, size * (1.0 if bloom else 1.6))
		var arrays := box.get_mesh_arrays()
		var colours := PackedColorArray()
		colours.resize(24)
		colours.fill(Color(0.80, 0.05, 0.10) if bloom else Color(0.09, 0.20, 0.05) * _rng.randf_range(0.7, 1.5))
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TANGENT] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		leaves.append_from(mesh, 0, Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.9, 0.9), turn, _rng.randf_range(-0.9, 0.9))), out + Vector3.UP * (0.24 + (0.30 - out.length()) * _rng.randf_range(0.3, 1.0) + (0.06 if bloom else 0.0))))
	_put(&"pot", leaves.commit(), _plain(0.8), _box_shape(Vector3(0.48, 0.5, 0.48)))
	# The long table's cloth is part of it, down to the ground.
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.set_color(Color(0.93, 0.92, 0.88))
	var ring: Array[Vector3] = []
	for i in 48:
		var t := i / 48.0
		var p := Vector2.ZERO
		if t < 0.36: p = Vector2(lerpf(-1.25, 1.25, t / 0.36), 0.48)
		elif t < 0.5: p = Vector2(1.25, lerpf(0.48, -0.48, (t - 0.36) / 0.14))
		elif t < 0.86: p = Vector2(lerpf(1.25, -1.25, (t - 0.5) / 0.36), -0.48)
		else: p = Vector2(-1.25, lerpf(-0.48, 0.48, (t - 0.86) / 0.14))
		ring.append(Vector3(p.x, 0.38, p.y))
	for i in 48:
		var a := ring[i]
		var b := ring[(i + 1) % 48]
		var fold := func(v: Vector3, k: int) -> Vector3:
			var out := Vector3(v.x / 1.25, 0, v.z / 0.48).normalized() * (0.05 + 0.05 * (k % 2))
			return Vector3(v.x + out.x, -0.33, v.z + out.z)
		var a2: Vector3 = fold.call(a, i)
		var b2: Vector3 = fold.call(b, i + 1)
		for v: Vector3 in [a, b, b2, a, b2, a2, Vector3(0, 0.38, 0), b, a]:
			cloth.add_vertex(v)
	cloth.generate_normals()
	_put(&"long", cloth.commit(), _plain(0.9), _box_shape(Vector3(2.5, 0.76, 0.96)))
	var icing := Color(0.98, 0.96, 0.92)
	for tier: Array in [[&"cake1", 0.34, 0.20], [&"cake2", 0.24, 0.18], [&"cake3", 0.15, 0.16]]:
		var r: float = tier[1]
		var h: float = tier[2]
		var body := SurfaceTool.new()
		body.begin(Mesh.PRIMITIVE_TRIANGLES)
		body.append_from(_lathe([Vector2(0.0, -h / 2), Vector2(r, -h / 2), Vector2(r, h / 2 - 0.02), Vector2(r - 0.02, h / 2), Vector2(0.0, h / 2)], 22, [icing]), 0, Transform3D())
		var pearl := SphereMesh.new()
		pearl.radius = 0.018
		pearl.height = 0.036
		pearl.radial_segments = 6
		pearl.rings = 3
		var arrays := pearl.get_mesh_arrays()
		var colours := PackedColorArray()
		colours.resize(arrays[Mesh.ARRAY_VERTEX].size())
		colours.fill(Color(0.93, 0.72, 0.70))
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TANGENT] = null
		var bead := ArrayMesh.new()
		bead.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var count := int(TAU * r / 0.05)
		for i in count:
			body.append_from(bead, 0, Transform3D(Basis(), Vector3(cos(TAU * i / count) * r, -h / 2 + 0.018, sin(TAU * i / count) * r)))
		var round_ := CylinderShape3D.new()
		round_.radius = r
		round_.height = h
		_put(tier[0], body.commit(), _plain(0.6), round_)
	_piano()


func _piano() -> void:
	var black := Color(0.012, 0.012, 0.014)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The case from above: straight on the bass side, curved on the other.
	var edge: Array[Vector2] = [Vector2(-0.74, 0.75), Vector2(0.74, 0.75), Vector2(0.74, 0.1), Vector2(0.70, -0.25), Vector2(0.50, -0.50), Vector2(0.30, -0.70), Vector2(0.20, -0.95), Vector2(0.0, -1.15), Vector2(-0.35, -1.22), Vector2(-0.74, -1.10)]
	tool.set_color(black)
	for i in edge.size():
		var a := edge[i]
		var b := edge[(i + 1) % edge.size()]
		var p := [Vector3(a.x, 0.42, a.y), Vector3(b.x, 0.42, b.y), Vector3(b.x, 0.10, b.y), Vector3(a.x, 0.10, a.y)]
		for c: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(p[c])
		for y: float in [0.38, 0.10]:
			for v: Vector2 in [Vector2(0, -0.2), a, b]:
				tool.add_vertex(Vector3(v.x, y, v.y))
		# The lid, propped open.
		var up := func(v: Vector2) -> Vector3: return Vector3(-0.74 + (v.x + 0.74) * 0.72, 0.44 + (v.x + 0.74) * 0.70, v.y)
		if i != 0:
			for v: Vector2 in [Vector2(0, -0.2), a, b]:
				tool.add_vertex(up.call(Vector2(v.x, minf(v.y, 0.35))))
	tool.generate_normals()
	tool.index()
	var case_ := tool.commit()
	var rest := [[Vector3(0, 0.24, 0.80), Vector3(1.30, 0.03, 0.18), Color(0.93, 0.92, 0.86)], [Vector3(0, 0.36, 0.70), Vector3(1.48, 0.22, 0.03), black], [Vector3(0, 0.17, 0.82), Vector3(1.48, 0.10, 0.30), black],
		[Vector3(-0.62, -0.25, 0.60), Vector3(0.10, 0.75, 0.10), black], [Vector3(0.62, -0.25, 0.60), Vector3(0.10, 0.75, 0.10), black], [Vector3(-0.30, -0.25, -0.95), Vector3(0.10, 0.75, 0.10), black], [Vector3(0.42, 0.6, -0.1), Vector3(0.02, 0.6, 0.02), Color(0.4, 0.3, 0.12)]]
	for i in 36:
		if i % 7 in [0, 1, 3, 4, 5]:
			rest.append([Vector3(-0.62 + i * 0.0355, 0.262, 0.76), Vector3(0.016, 0.02, 0.10), black])
	var both := SurfaceTool.new()
	both.begin(Mesh.PRIMITIVE_TRIANGLES)
	both.append_from(case_, 0, Transform3D())
	both.append_from(_boxes(rest), 0, Transform3D())
	_put(&"piano", both.commit(), _plain(0.12), _box_shape(Vector3(1.4, 1.0, 1.9)))


# Where they stand --------------------------------------------------------------------------------------------------

func _add(kind: StringName, set_: int, at: Transform3D, price: float, weight: float, tint := Color.WHITE) -> Part:
	var part := Part.new()
	part.kind = kind
	part.set_ = set_
	part.home = at
	part.price = price
	part.tint = tint
	var body := RigidBody3D.new()
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = true
	body.mass = weight
	body.collision_layer = 4
	body.collision_mask = 5
	body.angular_damp = 0.6
	body.linear_damp = 0.08
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shape := CollisionShape3D.new()
	shape.shape = _shapes[kind]
	body.add_child(shape)
	var rub := PhysicsMaterial.new()
	rub.bounce = 0.35 if FRUIT.has(kind) else 0.15
	rub.friction = 0.6
	body.physics_material_override = rub
	body.transform = at
	add_child(body)
	part.body = body
	part.reach = (_meshes[kind] as Mesh).get_aabb().size.length() * 0.32
	parts.append(part)
	if not _of_kind.has(kind):
		_of_kind[kind] = []
	_of_kind[kind].append(part)
	return part


func _stall(x: float, z: float, turn: float, goods: Array, cloth: Color) -> void:
	var here := Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, z))
	var n := sets.size()
	sets.append(Vector3(x, z, 1.7))
	_add(&"trestle", n, here * Transform3D(Basis(), Vector3(-1.0, 0.39, 0)), 15, 6)
	_add(&"trestle", n, here * Transform3D(Basis(), Vector3(1.0, 0.39, 0)), 15, 6)
	_add(&"board", n, here * Transform3D(Basis(), Vector3(0, 0.80, 0)), 40, 12)
	for px: float in [-1.42, 1.42]:
		for pz: float in [-0.95, 0.8]:
			_add(&"pole", n, here * Transform3D(Basis(), Vector3(px, 1.25, pz)), 12, 4)
	_add(&"awning", n, here * Transform3D(Basis(), Vector3(0, 2.52, 0)), 140, 7, cloth)
	for i in 4:
		var fruit: StringName = goods[i % goods.size()]
		var at := Vector3(-0.98 + i * 0.65, 0.96, 0.10)
		_add(&"crate", n, here * Transform3D(Basis(Vector3.RIGHT, 0.0), at), 6, 2.0)
		var melon := fruit == &"melon"
		for k in 3 if melon else 11:
			var spot := Vector3((k % 4 - 1.5) * 0.125, 0.11 + (0.075 if k > 7 else 0.0), (k / 4 - 0.8) * 0.13) if not melon else Vector3((k - 1) * 0.19, 0.12, 0.02 * (k % 2))
			if k > 7 and not melon:
				spot = Vector3((k - 9) * 0.125, 0.19, 0.0)
			_add(fruit, n, here * Transform3D(Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * 6.0), at + spot), FRUIT[fruit][2], 2.0 if melon else 0.25, FRUIT[fruit][1] * _rng.randf_range(0.85, 1.12))


func _set_out() -> void:
	_stall(-13.0, -9.6, 0.05, [&"orange", &"lemon"], Color(0.55, 0.05, 0.04))
	_stall(-7.6, -10.0, -0.04, [&"tomato"], Color(0.06, 0.22, 0.12))
	_stall(-15.2, 8.2, PI - 0.6, [&"melon"], Color(0.62, 0.36, 0.04))
	_stall(-8.4, 10.0, PI + 0.04, [&"lemon", &"orange"], Color(0.08, 0.13, 0.32))
	_stall(6.8, 10.0, PI - 0.03, [&"orange", &"tomato"], Color(0.55, 0.05, 0.04))
	_stall(17.6, 6.6, -PI / 2.0 - 0.5, [&"melon", &"lemon"], Color(0.06, 0.22, 0.12))
	_stall(-6.2, -4.6, 0.5, [&"melon", &"orange"], Color(0.62, 0.36, 0.04))
	_stall(-7.4, 4.9, 2.4, [&"tomato", &"lemon"], Color(0.55, 0.05, 0.04))
	_stall(7.2, -5.4, -0.45, [&"lemon", &"orange"], Color(0.08, 0.13, 0.32))
	# The cafe has put its tables out.
	for spot: Vector2 in [Vector2(-17.4, -2.6), Vector2(-15.0, -0.4), Vector2(-17.6, 1.9), Vector2(-13.0, 2.8), Vector2(-12.6, -3.6)]:
		var n := sets.size()
		sets.append(Vector3(spot.x, spot.y, 1.0))
		_add(&"round", n, Transform3D(Basis(), Vector3(spot.x, 0.37, spot.y)), 60, 9)
		var from := _rng.randf() * TAU
		for i in 3:
			var turn := from + i * TAU / 3.0
			_add(&"chair", n, Transform3D(Basis(Vector3.UP, turn + PI + _rng.randf_range(-0.3, 0.3)), Vector3(spot.x + sin(turn) * 0.72, 0.46, spot.y + cos(turn) * 0.72)), 35, 4)
			_add(&"cup", n, Transform3D(Basis(), Vector3(spot.x + sin(turn) * 0.2, 0.745, spot.y + cos(turn) * 0.2)), 8, 0.3)
	# Somebody is getting married at six.
	for i in 3:
		var n := sets.size()
		var z := -5.0 + i * 2.62
		sets.append(Vector3(12.6, z, 1.6))
		_add(&"long", n, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(12.6, 0.38, z)), 60, 14)
		for side: float in [-1.0, 1.0]:
			for k in 3:
				var at := Vector3(12.6 + side * 0.86, 0.46, z + (k - 1) * 0.8)
				_add(&"chair", n, Transform3D(Basis(Vector3.UP, -side * PI / 2.0 + _rng.randf_range(-0.12, 0.12)), at), 35, 4)
				_add(&"plate", n, Transform3D(Basis(), Vector3(12.6 + side * 0.30, 0.765, at.z)), 12, 0.4)
				if k != 1 and i != 1:
					_add(&"bottle", n, Transform3D(Basis(), Vector3(12.6 + side * 0.06, 0.92, at.z + 0.3 * side)), 18, 0.8)
		if i == 1:
			_add(&"cake1", n, Transform3D(Basis(), Vector3(12.6, 0.87, z)), 500, 5)
			_add(&"cake2", n, Transform3D(Basis(), Vector3(12.6, 1.06, z)), 250, 3)
			_add(&"cake3", n, Transform3D(Basis(), Vector3(12.6, 1.23, z)), 150, 2)
	# Wine from the cooperative.
	var pile := sets.size()
	sets.append(Vector3(3.0, -10.6, 1.7))
	var lying := Basis(Vector3.RIGHT, PI / 2.0)
	for i in 4:
		_add(&"cask", pile, Transform3D(lying, Vector3(1.96 + i * 0.70, 0.34, -10.6)), 190, 30)
	for i in 3:
		_add(&"cask", pile, Transform3D(lying, Vector3(2.31 + i * 0.70, 0.94, -10.6)), 190, 30)
	for i in 2:
		_add(&"cask", pile, Transform3D(lying, Vector3(2.66 + i * 0.70, 1.54, -10.6)), 190, 30)
	# And flowers wherever there was room.
	for bed: Array in [[Vector2(8.6, -10.6), 5, 0.0], [Vector2(-3.6, 10.8), 5, 0.0], [Vector2(18.8, -4.6), 4, 1.2], [Vector2(-19.6, -6.0), 3, 0.8]]:
		var n := sets.size()
		sets.append(Vector3(bed[0].x, bed[0].y, 1.5))
		for i: int in bed[1]:
			var along: Vector2 = Vector2.from_angle(bed[2]) * (i - (bed[1] - 1) / 2.0) * 0.62
			_add(&"pot", n, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(bed[0].x + along.x, 0.23, bed[0].y + along.y)), 28, 5, Color.WHITE)
	var stage := sets.size()
	sets.append(Vector3(5.6, 4.9, 1.5))
	_add(&"piano", stage, Transform3D(Basis(Vector3.UP, 2.5), Vector3(5.6, 0.63, 4.9)), 14000, 90)
	_homes = sets.duplicate()


# Being knocked over ------------------------------------------------------------------------------------------------

## Somebody comes through at `at` with this velocity. Returns how much there was in the way.
func plough(at: Vector3, reach: float, going: Vector3, bottom := 0.0, top := 2.2) -> float:
	var met := 0.0
	for n in sets.size():
		var stand := sets[n]
		if Vector2(at.x - stand.x, at.z - stand.y).length() > reach + maxf(stand.z, 1.7) + 0.4:
			continue
		for part in parts:
			if part.set_ != n or part.loose:
				continue
			var there := part.body.position
			if there.y + part.reach * 0.6 < bottom or there.y - part.reach > top:
				continue
			var gap := Vector2(there.x - at.x, there.z - at.z)
			if gap.length() > reach + part.reach:
				continue
			_let_go(part, going, gap)
			met += part.body.mass
			# What it held up comes down as well.
			if part.kind in [&"board", &"trestle", &"pole", &"round", &"long", &"cake1", &"cask"]:
				for other in parts:
					if other.set_ == n and not other.loose and (part.kind != &"pole" or other.kind in [&"pole", &"awning"]):
						if other.kind != &"chair":
							_let_go(other, going * 0.45, Vector2(other.body.position.x - at.x, other.body.position.z - at.z))
							met += other.body.mass * 0.3
				sets[n].z = 0.0
	return met


func _let_go(part: Part, going: Vector3, gap: Vector2) -> void:
	part.loose = true
	var body := part.body
	body.freeze = false
	var hard := going.length()
	var light := clampf(6.0 / body.mass, 0.25, 1.0)
	var out := Vector3(gap.x, 0, gap.y).normalized()
	body.linear_velocity = (going * _rng.randf_range(0.5, 1.1) + out * hard * 0.25 + Vector3.UP * hard * _rng.randf_range(0.15, 0.62)) * light
	body.angular_velocity = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * hard * 0.55 * light
	broken.emit(part.kind, part.price, body.position, hard)


## What is already on the ground is kicked along.
func scatter(at: Vector3, reach: float, going: Vector3) -> void:
	for part in parts:
		if not part.loose or part.body.position.y > 1.6:
			continue
		var gap := part.body.position - at
		gap.y = 0.0
		if gap.length() < reach + part.reach * 0.6 and part.body.linear_velocity.dot(going) < going.length_squared() * 0.5:
			var light := clampf(5.0 / part.body.mass, 0.15, 1.0)
			part.body.sleeping = false
			part.body.linear_velocity = (going * _rng.randf_range(0.6, 1.1) + gap.normalized() * going.length() * 0.5 + Vector3.UP * _rng.randf_range(0.5, 2.5)) * light


## Everything back where it was.
func tidy() -> void:
	sets = _homes.duplicate()
	for part in parts:
		part.loose = false
		part.body.freeze = true
		part.body.linear_velocity = Vector3.ZERO
		part.body.angular_velocity = Vector3.ZERO
		part.body.transform = part.home
	_draw_all(true)


func _process(_delta: float) -> void:
	_draw_all(false)


func _draw_all(every: bool) -> void:
	for kind: StringName in _many:
		var multi: MultiMesh = _many[kind]
		var list: Array = _of_kind[kind]
		for i in list.size():
			var part: Part = list[i]
			if every or (part.loose and not part.body.sleeping):
				multi.set_instance_transform(i, part.home if every else part.body.transform)
