class_name JoustKnight
extends Node3D
## Somebody from the village in a helmet, on a horse, with a lance.

var horse: RoughHorse
var lance := Node3D.new()
var shield := MeshInstance3D.new()
var helm := MeshInstance3D.new()
## Where the point of the lance is, in the world, or null for upright.
var point := Vector3.ZERO
var lowered := 0.0  ## 0 upright, 1 couched
var lean := Vector2.ZERO  ## how far the body is out of the middle of the saddle: right, and up
var guard := 0.0  ## how high the shield is held, metres above its place
var broken := false
var off := false  ## on the floor
var shown := true

var _skeleton: Skeleton3D
var _bones := {}
var _whole: MeshInstance3D
var _stump: MeshInstance3D


static func make(coat: StringName, jacket: StringName, pad: StringName, field: Color, charge: Color, kind: int) -> JoustKnight:
	var one := JoustKnight.new()
	one.horse = RoughHorse.make(coat)
	one.add_child(one.horse)
	one.ready.connect(func() -> void:
		one.horse.visual._model.dress(jacket, &"black", pad)
		one._arm(field, charge, kind))
	return one


func _arm(field: Color, charge: Color, kind: int) -> void:
	process_priority = 5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_skeleton = horse.visual._model.find_child("Skeleton3D", true, false)
	for want: String in ["Rider_head", "Rider_spine_03", "Rider_spine_01", "Rider_upperarm_r", "Rider_lowerarm_r", "Rider_hand_r", "Rider_upperarm_l", "Rider_lowerarm_l", "Rider_hand_l"]:
		_bones[want] = _skeleton.find_bone(want)
		if _bones[want] < 0:
			for i in _skeleton.get_bone_count():
				if _skeleton.get_bone_name(i).begins_with(want):
					_bones[want] = i
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.63, 0.65)
	steel.metallic = 0.85
	steel.roughness = 0.38
	steel.vertex_color_use_as_albedo = true
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	helm.mesh = _helm_mesh()
	helm.material_override = steel
	shield.mesh = _shield_mesh()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://rough/joust/shield.gdshader")
	paint.set_shader_parameter("field", field)
	paint.set_shader_parameter("charge", charge)
	paint.set_shader_parameter("kind", kind)
	shield.material_override = paint
	_whole = _lance_mesh(3.6, field, charge, false)
	_stump = _lance_mesh(1.5, field, charge, true)
	lance.add_child(_whole)
	lance.add_child(_stump)
	# Nothing of the riding hat may show round the edges.
	var gone := ShaderMaterial.new()
	gone.shader = Shader.new()
	gone.shader.code = "shader_type spatial; render_mode unshaded; void fragment() { ALBEDO = vec3(0.0); ALPHA = 0.0; ALPHA_SCISSOR_THRESHOLD = 0.5; }"
	for part: MeshInstance3D in horse.visual._model.find_children("Rider", "MeshInstance3D", true, false):
		for s in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(s).resource_name in ["Helmet", "HelmetTrim", "RiderHair", "RiderSkin", "RiderEyes", "RiderBrows"]:
				part.set_surface_override_material(s, gone)
	for node: Node3D in [helm, shield, lance]:
		node.top_level = true
		add_child(node)


static func _ring_mesh(rings: Array, around: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		for k in around:
			var p: Array[Vector3] = []
			for c: Vector2i in [Vector2i(i, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1), Vector2i(i + 1, k)]:
				var r: Array = rings[c.x]
				var t := TAU * c.y / around
				p.append(Vector3(sin(t) * r[1], r[0], -cos(t) * r[2] + (r[3] if r.size() > 3 else 0.0)))
			for c: int in [0, 2, 1, 0, 3, 2]:
				tool.set_color(Color.WHITE)
				tool.add_vertex(p[c])
	tool.generate_normals()
	tool.index()
	return tool.commit()


## A bucket of a helmet with a slot to look out of and a brass cross on the front.
static func _helm_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(_ring_mesh([[0.21, 0.0, 0.0], [0.20, 0.09, 0.10], [0.165, 0.125, 0.145], [0.06, 0.135, 0.165], [0.05, 0.138, 0.170], [-0.10, 0.125, 0.165], [-0.17, 0.130, 0.150], [-0.18, 0.137, 0.158]], 18), 0, Transform3D())
	var bar := func(at: Vector3, size: Vector3, tone: Color) -> void:
		var box := BoxMesh.new()
		box.size = size
		var arrays := box.get_mesh_arrays()
		var colours := PackedColorArray()
		colours.resize(24)
		colours.fill(tone)
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TANGENT] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tool.append_from(mesh, 0, Transform3D(Basis(), at))
	for side: float in [-1.0, 1.0]:
		bar.call(Vector3(side * 0.058, 0.035, -0.158), Vector3(0.085, 0.018, 0.02), Color(0.01, 0.01, 0.01))
	bar.call(Vector3(0, 0.0, -0.166), Vector3(0.022, 0.33, 0.016), Color(1.1, 0.78, 0.32))
	bar.call(Vector3(0, 0.062, -0.160), Vector3(0.20, 0.018, 0.024), Color(1.1, 0.78, 0.32))
	for i in 6:
		bar.call(Vector3(0.05 + 0.02 * (i % 2), -0.06 - 0.03 * (i / 2), -0.150), Vector3(0.009, 0.009, 0.02), Color(0.01, 0.01, 0.01))
	return tool.commit()


static func _shield_mesh() -> ArrayMesh:
	const W := 0.29
	const H := 0.72
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spot := func(i: int, j: int) -> Vector3:
		var v := j / 10.0
		var wide := W * (1.0 if v < 0.4 else sqrt(maxf(1.0 - pow((v - 0.4) / 0.6, 2.0), 0.0)))
		var u := i / 8.0 * 2.0 - 1.0
		return Vector3(u * wide, H * (0.42 - v), 0.09 * u * u * (wide / W))
	for i in 8:
		for j in 10:
			for c: Array in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				var p: Vector3 = spot.call(i + c[0], j + c[1])
				tool.set_uv(Vector2(p.x / W * 0.5 + 0.5, 0.42 - p.y / H))
				tool.add_vertex(p)
	tool.generate_normals()
	return tool.commit()


## From the grip along -Z, painted round like a barber's pole. The broken one ends in splinters.
static func _lance_mesh(long: float, field: Color, charge: Color, snapped_: bool) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const AROUND := 10
	var steps := int(long / 0.09)
	var thick := func(z: float) -> float:
		if z < -0.05: return 0.038
		if z < 0.02: return 0.022
		return lerpf(0.043, 0.017, clampf(z / 3.6, 0.0, 1.0))
	for i in range(-9, steps):
		for k in AROUND:
			var turn := i * 0.35 + TAU * k / AROUND
			tool.set_color(field if fposmod((TAU * k / AROUND - i * 0.55) / TAU, 1.0) < 0.5 else charge)
			var p: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var z := (i + c.x) * 0.09
				var r: float = thick.call(z)
				var t := TAU * (k + c.y) / AROUND
				if snapped_ and i + c.x == steps:
					z += 0.28 * absf(sin(t * 2.0 + 0.7))
					r *= 0.6
				p.append(Vector3(cos(t) * r, sin(t) * r, -z))
			for c: int in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(p[c])
			if turn > 99.0: break
	# The guard in front of the hand, and the coronel.
	var cone: Array = [[0.03, 0.03], [0.05, 0.10], [0.10, 0.088], [0.24, 0.042]]
	for i in 3:
		for k in 14:
			tool.set_color(Color(0.5, 0.5, 0.52))
			var p: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var t := TAU * (k + c.y) / 14.0
				p.append(Vector3(cos(t) * cone[i + c.x][1], sin(t) * cone[i + c.x][1], -cone[i + c.x][0]))
			for c: int in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(p[c])
	if not snapped_:
		for k in 3:
			var t := TAU * k / 3.0
			tool.set_color(Color(0.95, 0.95, 0.95))
			var root := Vector3(cos(t) * 0.028, sin(t) * 0.028, -long)
			for s: Vector3 in [Vector3(0.02, 0, 0), Vector3(-0.02, 0, 0), Vector3(0, 0.02, 0)]:
				tool.add_vertex(root + s)
			for s: Vector3 in [Vector3(0.02, 0, 0), Vector3(0, 0.02, 0), Vector3(0, 0, -0.07), Vector3(-0.02, 0, 0), Vector3(0.02, 0, 0), Vector3(0, 0, -0.07), Vector3(0, 0.02, 0), Vector3(-0.02, 0, 0), Vector3(0, 0, -0.07)]:
				tool.add_vertex(root + s)
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = m
	return node


func _place(bone: String) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[bone])


func head() -> Vector3:
	return helm.global_position


func boss() -> Vector3:
	return shield.global_position


func _process(_delta: float) -> void:
	if _skeleton == null:
		return
	horse.visual._model.rider_visible = shown
	helm.visible = shown
	shield.visible = shown
	_whole.visible = not broken
	_stump.visible = broken
	var ahead := -horse.visual.global_basis.z.normalized()
	var right := horse.visual.global_basis.x.normalized()
	if not off:
		if lean != Vector2.ZERO:
			_turn("Rider_spine_01", ahead, lean.x * 1.3)
			_turn("Rider_spine_01", right, minf(lean.y, 0.0) * 1.6)
		var chest := _place("Rider_spine_03").origin
		_reach("Rider_upperarm_r", "Rider_lowerarm_r", "Rider_hand_r", chest + right * 0.30 + ahead * 0.24 - Vector3.UP * lerpf(0.10, 0.02, lowered))
		_reach("Rider_upperarm_l", "Rider_lowerarm_l", "Rider_hand_l", chest - right * 0.20 + ahead * 0.30 - Vector3.UP * 0.22)
	var skull := _place("Rider_head")
	var up := (skull.origin - _place("Rider_spine_03").origin).normalized()
	var look := ahead if not off else (skull.basis * (skull.basis.inverse() * ahead)).normalized()
	var side := look.cross(up).normalized()
	helm.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled_local(Vector3.ONE * 1.1), skull.origin + up * 0.10 - side.cross(up) * 0.035)
	var chest := _place("Rider_spine_03").origin
	var way := (ahead * 0.8 - right * 0.6).normalized()
	if off:
		way = up.cross(right).normalized()
	var flat := up.cross(-way).normalized()
	shield.global_transform = Transform3D(Basis(flat, up, flat.cross(up)), chest - right * 0.19 + ahead * 0.30 + up * (guard - 0.06))
	var hand := _place("Rider_hand_r").origin if shown else chest + right * 0.31 + ahead * 0.28
	var to := (Vector3.UP * 0.96 + ahead * 0.28).normalized()
	if lowered > 0.0 and point != Vector3.ZERO:
		to = to.slerp((point - hand).normalized(), lowered)
	if off:
		lance.visible = false
	else:
		lance.visible = true
		lance.global_transform = Transform3D(Basis.looking_at(to, Vector3.UP if absf(to.y) < 0.98 else ahead), hand)


func _turn(bone: String, axis: Vector3, angle: float) -> void:
	horse.visual._turn_bone(_bones[bone], axis, angle)


## Shoulder and elbow bend so that the hand gets to `to`.
func _reach(shoulder: String, elbow: String, hand: String, to: Vector3) -> void:
	var a := _place(shoulder).origin
	var b := _place(elbow).origin
	var c := _place(hand).origin
	var upper := a.distance_to(b)
	var under := b.distance_to(c)
	var far := clampf(a.distance_to(to), absf(upper - under) + 0.01, (upper + under) * 0.995)
	var axis := (b - a).cross(c - b)
	if axis.length() < 0.0001:
		return
	axis = axis.normalized()
	var now := (a - b).angle_to(c - b)
	var then := acos(clampf((upper * upper + under * under - far * far) / (2.0 * upper * under), -1.0, 1.0))
	_turn(elbow, axis, now - then)
	c = _place(hand).origin
	var from := (c - a).normalized()
	var want := (to - a).normalized()
	var about := from.cross(want)
	if about.length() > 0.0005:
		_turn(shoulder, about.normalized(), from.angle_to(want))
