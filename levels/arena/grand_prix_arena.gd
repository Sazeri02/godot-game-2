## Block-out of the grand prix arena at real scale (80 x 60 m footing).
## Materials are exported and each area sits under its own node, so finished
## models can replace any part. Add your own "Lighting" child to override the
## placeholder sky and sun.
@tool
class_name GrandPrixArena
extends Node3D

const Course := preload("res://levels/courses/grand_prix_01.gd")
const FenceScene := preload("res://levels/jumps/jump_fence.tscn")
const HALF_X := 40.0
const HALF_Z := 30.0
const ACCENTS: Array[Color] = [
	Color(0.05, 0.13, 0.3), Color(0.02, 0.22, 0.13), Color(0.3, 0.03, 0.07),
	Color(0.03, 0.03, 0.04), Color(0.42, 0.27, 0.04), Color(0.05, 0.2, 0.3),
]

## Seconds. Worked out from the course when left at zero.
@export var time_allowed_s := 0.0
@export var footing_material: Material
@export var turf_material: Material
@export var boards_material: Material

var fences: Array[JumpFence] = []


func _ready() -> void:
	if time_allowed_s <= 0.0:
		time_allowed_s = Course.time_allowed_s()
	_default_materials()
	if not has_node("Lighting"):
		_build_lighting()
	_build_ground()
	_build_boards()
	_build_stands()
	_build_dressing()
	_build_course()


func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(Course.SPAWN.heading)), Course.SPAWN.position)


func _default_materials() -> void:
	if not footing_material:
		footing_material = _noisy(Color(0.56, 0.46, 0.33), 0.16, 0.35, 0.95)
	if not turf_material:
		turf_material = _noisy(Color(0.1, 0.2, 0.06), 0.3, 0.5, 1.0)
	if not boards_material:
		boards_material = _flat(Color(0.9, 0.89, 0.84), 0.6)


func _build_lighting() -> void:
	var holder := _group("Lighting")
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.2, 0.36, 0.62)
	sky_material.sky_horizon_color = Color(0.86, 0.76, 0.62)
	sky_material.ground_horizon_color = Color(0.5, 0.45, 0.38)
	sky_material.ground_bottom_color = Color(0.16, 0.14, 0.11)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 1.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.72, 0.63)
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 38, 0)
	sun.light_color = Color(1.0, 0.9, 0.74)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	holder.add_child(sun)


func _build_ground() -> void:
	var ground := _group("Ground")
	_slab(ground, Vector3(HALF_X * 2, 0.02, HALF_Z * 2), Vector3(0, -0.01, 0), footing_material)
	_slab(ground, Vector3(400, 0.02, 400), Vector3(0, -0.04, 0), turf_material)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	ground.add_child(body)


func _build_boards() -> void:
	var boards := _group("Boards")
	var navy := _flat(Color(0.03, 0.07, 0.16), 0.5)
	for side in [-1.0, 1.0]:
		_wall(boards, Vector3(HALF_X * 2 + 0.3, 0.9, 0.15), Vector3(0, 0.45, side * HALF_Z), navy)
		_wall(boards, Vector3(0.15, 0.9, HALF_Z * 2), Vector3(side * HALF_X, 0.45, 0), navy)
		_slab(boards, Vector3(HALF_X * 2 + 0.3, 0.09, 0.22), Vector3(0, 0.94, side * HALF_Z), boards_material)
		_slab(boards, Vector3(0.22, 0.09, HALF_Z * 2), Vector3(side * HALF_X, 0.94, 0), boards_material)
	# House hoardings. No real brands.
	var names := ["ASHBOURNE", "GRAND PRIX", "MERIDIAN", "HARTWELL & CO", "LONGMEADOW"]
	for side in [-1.0, 1.0]:
		for i in 7:
			var label := Label3D.new()
			label.text = names[(i + int(side + 1)) % names.size()]
			label.font = load("res://ui/fonts/CormorantGaramond.ttf")
			label.font_size = 120
			label.pixel_size = 0.004
			label.outline_size = 0
			label.modulate = Color(0.93, 0.85, 0.66)
			label.position = Vector3(-33 + i * 11, 0.45, side * (HALF_Z - 0.09))
			label.rotation.y = PI if side > 0 else 0.0
			boards.add_child(label)


func _build_stands() -> void:
	var stands := _group("Stands")
	var concrete := _noisy(Color(0.55, 0.53, 0.49), 0.1, 0.2, 0.9)
	var roof := _flat(Color(0.92, 0.91, 0.87), 0.7)
	var steel := _flat(Color(0.12, 0.13, 0.15), 0.4)
	var seats: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for side in [1.0]:
		for row in 7:
			var z: float = side * (HALF_Z + 4.0 + row * 0.9)
			var y := 0.5 + row * 0.45
			_slab(stands, Vector3(62, y, 0.9), Vector3(0, y / 2.0, z), concrete)
			for i in 100:
				if rng.randf() < 0.82:
					seats.append(Transform3D(Basis(), Vector3(-29.7 + i * 0.6 + rng.randf_range(-0.08, 0.08), y + 0.38, z)))
		_slab(stands, Vector3(64, 0.15, 8.5), Vector3(0, 6.4, side * (HALF_Z + 7.4)), roof)
		for i in 9:
			_slab(stands, Vector3(0.18, 6.4, 0.18), Vector3(-31 + i * 7.75, 3.2, side * (HALF_Z + 10.8)), steel)
	_build_crowd(stands, seats, rng)
	for i in 7:
		var at := Vector3(-30 + i * 10.0, 0, -(HALF_Z + 7.0))
		_slab(stands, Vector3(7.6, 2.4, 4.0), at + Vector3(0, 1.2, 0), roof)
		_slab(stands, Vector3(6.8, 1.5, 0.05), at + Vector3(0, 1.0, 2.01), steel)
		_cylinder(stands, 0.0, 5.0, 2.2, at + Vector3(0, 3.5, 0), roof)


func _build_crowd(parent: Node3D, seats: Array[Transform3D], rng: RandomNumberGenerator) -> void:
	var coats: Array[Color] = [
		Color(0.09, 0.11, 0.18), Color(0.55, 0.52, 0.45), Color(0.3, 0.06, 0.07),
		Color(0.12, 0.2, 0.14), Color(0.75, 0.73, 0.69), Color(0.2, 0.15, 0.11),
	]
	for part in [[0.19, 0.62, 0.0, false], [0.11, 0.22, 0.43, true]]:
		var mesh := CapsuleMesh.new()
		mesh.radius = part[0]
		mesh.height = part[1]
		mesh.radial_segments = 8
		mesh.rings = 2
		var material := _flat(Color.WHITE, 0.9)
		material.vertex_color_use_as_albedo = true
		mesh.material = material
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = mesh
		multi.instance_count = seats.size()
		for i in seats.size():
			multi.set_instance_transform(i, seats[i].translated(Vector3(0, part[2], 0)))
			var colour := Color(0.62, 0.43, 0.32) if part[3] else coats[rng.randi() % coats.size()]
			multi.set_instance_color(i, colour)
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


func _build_dressing() -> void:
	var dressing := _group("Dressing")
	var steel := _flat(Color(0.16, 0.17, 0.19), 0.35)
	var trunk := _flat(Color(0.14, 0.09, 0.05), 0.95)
	var leaves := _noisy(Color(0.07, 0.15, 0.05), 0.4, 1.5, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var at := Vector3(x * 44, 0, z * 36)
			_cylinder(dressing, 0.16, 0.24, 18.0, at + Vector3(0, 9, 0), steel)
			_slab(dressing, Vector3(2.6, 1.1, 0.4), at + Vector3(0, 18.4, 0), steel)
		# Flag line behind each short side.
		for i in 9:
			var base := Vector3(x * 45, 0, -20 + i * 5.0)
			_cylinder(dressing, 0.04, 0.06, 7.0, base + Vector3(0, 3.5, 0), boards_material)
			_slab(dressing, Vector3(0.03, 0.9, 1.5), base + Vector3(0, 6.5, 0.78), _flat(ACCENTS[i % ACCENTS.size()], 0.8))
	for i in 110:
		var angle := TAU * i / 110.0 + rng.randf() * 0.04
		var at := Vector3(cos(angle) * rng.randf_range(68, 90), 0, sin(angle) * rng.randf_range(58, 80))
		var h := rng.randf_range(5.0, 10.0)
		_cylinder(dressing, 0.2, 0.3, h * 0.5, at + Vector3(0, h * 0.25, 0), trunk)
		var crown := SphereMesh.new()
		crown.radius = h * 0.36
		crown.height = h * 0.85
		crown.radial_segments = 12
		crown.rings = 7
		crown.material = leaves
		_instance(dressing, crown, at + Vector3(0, h * 0.72, 0))


func _build_course() -> void:
	var course := _group("Course")
	var hedge := _noisy(Color(0.06, 0.16, 0.05), 0.5, 3.0, 1.0)
	var bloom: Array[Material] = [_flat(Color(0.85, 0.84, 0.8), 0.9), _flat(Color(0.55, 0.05, 0.1), 0.9), _flat(Color(0.85, 0.55, 0.05), 0.9)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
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
		# Planting at the foot of each wing.
		for side in [-1.0, 1.0]:
			var tub := Vector3(side * 2.95, 0, 0)
			_slab(fence, Vector3(0.6, 0.35, 0.9), tub + Vector3(0, 0.175, 0), boards_material)
			_slab(fence, Vector3(0.55, 0.3, 0.85), tub + Vector3(0, 0.47, 0), hedge)
			for i in 14:
				var flower := SphereMesh.new()
				flower.radius = 0.055
				flower.height = 0.09
				flower.radial_segments = 6
				flower.rings = 3
				flower.material = bloom[data.number % bloom.size()]
				_instance(fence, flower, tub + Vector3(rng.randf_range(-0.25, 0.25), 0.63, rng.randf_range(-0.4, 0.4)))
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
	var post := _flat(Color(0.03, 0.07, 0.16), 0.4)
	for side in [-1.0, 1.0]:
		_slab(gate, Vector3(0.18, 1.3, 0.18), Vector3(side * 3.2, 0.65, 0), post)
		var label := Label3D.new()
		label.text = title
		label.font = load("res://ui/fonts/BarlowSemiCondensed-SemiBold.ttf")
		label.font_size = 80
		label.pixel_size = 0.003
		label.position = Vector3(side * 3.2, 1.55, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		gate.add_child(label)


func _group(title: String) -> Node3D:
	var node := Node3D.new()
	node.name = title
	add_child(node)
	return node


func _instance(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parent.add_child(node)
	return node


func _slab(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	_instance(parent, mesh, at)


func _wall(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	_slab(parent, size, at, material)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = at
	var box := BoxShape3D.new()
	box.size = size + Vector3(0, 1.0, 0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.material = material
	_instance(parent, mesh, at)


func _flat(colour: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	return m


## Mottled colour in world space, so big surfaces do not look like plastic.
func _noisy(colour: Color, variation: float, scale: float, roughness: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.04
	noise.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0 - variation, 1.0 - variation, 1.0 - variation))
	ramp.set_color(1, Color(1.0 + variation * 0.5, 1.0 + variation * 0.5, 1.0 + variation * 0.5))
	var texture := NoiseTexture2D.new()
	texture.width = 512
	texture.height = 512
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	var m := _flat(colour, roughness)
	m.albedo_texture = texture
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale * 0.25
	return m
