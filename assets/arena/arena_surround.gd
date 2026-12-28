@tool
class_name ArenaSurround
extends Node3D
## Everything you see around the 80 x 60 m grand prix ring. Visual only: the level owns collision.

const SUN_FROM := Vector3(-0.78, 0.0, -0.52)
## Where the sun sits in the panorama: horizontal fraction, degrees above the horizon.
const SUN_IN_SKY := Vector2(0.6025, 19.0)
const FLAG_COLOURS: Array[Color] = [Color(0.02, 0.05, 0.16), Color(0.25, 0.02, 0.04), Color(0.02, 0.13, 0.07), Color(0.45, 0.28, 0.05)]

@export var crowd_fill := 0.86

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	_light()
	_ground()
	_crowd()
	_trees()
	_flags()
	_hedges()


func _light() -> void:
	var sun_sky := SUN_IN_SKY
	var from := (SUN_FROM.normalized() * cos(deg_to_rad(sun_sky.y)) + Vector3.UP * sin(deg_to_rad(sun_sky.y))).normalized()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://assets/arena/sky.gdshader")
	sky_material.set_shader_parameter("panorama", load("res://assets/arena/sky_late_afternoon.jpg"))
	sky_material.set_shader_parameter("turn", sun_sky.x - (atan2(from.x, -from.z) / TAU + 0.5))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.35
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.68, 0.62)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.1
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(from * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.86, 0.67)
	sun.light_energy = 1.9
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_split_1 = 0.16


func _ground() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var macro := NoiseTexture2D.new()
	macro.width = 256
	macro.height = 256
	macro.seamless = true
	macro.noise = noise
	var sand := _ground_material("sand", macro, {"tint": Color(0.80, 0.80, 0.80), "tile": 0.42, "harrow": 0.4, "macro_amount": 0.16, "saturation": 0.72})
	var turf := _ground_material("grass", macro, {"tint": Color(0.36, 0.66, 0.24), "tile": 0.5, "mown": 1.0, "macro_amount": 0.25, "saturation": 0.9})
	_plane(Vector2(80, 60), 0.0, sand)
	_plane(Vector2(1600, 1600), -0.05, turf)
	# Gravel walk between the ring and the stand and tents.
	var gravel := _ground_material("sand", macro, {"tint": Color(1.05, 1.02, 0.98), "tile": 0.9, "macro_amount": 0.2, "saturation": 0.35})
	_plane(Vector2(88, 3.2), -0.02, gravel, Vector3(0, 0, 32.1))
	_plane(Vector2(88, 4.0), -0.02, gravel, Vector3(0, 0, -33.4))
	_plane(Vector2(3.2, 70), -0.021, gravel, Vector3(42.6, 0, -0.6))
	_plane(Vector2(3.2, 70), -0.021, gravel, Vector3(-42.6, 0, -0.6))


func _ground_material(prefix: String, macro: Texture2D, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/arena/ground.gdshader")
	m.set_shader_parameter("albedo_tex", load("res://assets/arena/%s_color.jpg" % prefix))
	m.set_shader_parameter("normal_tex", load("res://assets/arena/%s_normal.jpg" % prefix))
	m.set_shader_parameter("macro_tex", macro)
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


func _plane(size: Vector2, y: float, material: Material, at := Vector3.ZERO) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at + Vector3.UP * y
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _crowd() -> void:
	var people := _meshes("res://assets/arena/crowd.glb")
	var spots: Array[Array] = []
	for i in people.size():
		spots.append([])
	for row in 7:
		for block in 10:
			for seat in 9:
				if _rng.randf() > crowd_fill:
					continue
				var at := Vector3(-27.9 + block * 6.2 + (seat - 4) * 0.57 + _rng.randf_range(-0.05, 0.05), 0.92 + row * 0.45, 34.02 + row * 0.9)
				var turn := Basis(Vector3.UP, PI + _rng.randf_range(-0.22, 0.22)).scaled(Vector3.ONE * _rng.randf_range(0.93, 1.05))
				spots[_rng.randi() % people.size()].append(Transform3D(turn, at))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.9
	var i := 0
	for person: Mesh in people.values():
		var node := _scatter(person, spots[i], material)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in spots[i].size():
			var tint := Color.from_hsv(_rng.randf(), _rng.randf_range(0.0, 0.45), 1.0)
			node.multimesh.set_instance_color(k, tint.lerp(Color(0.95, 0.88, 0.80), 0.55) * _rng.randf_range(0.5, 0.95))
		i += 1


func _trees() -> void:
	var oaks := _meshes("res://assets/arena/trees.glb")
	var spots := {}
	for key: String in oaks:
		spots[key] = []
	var keys: Array = oaks.keys()
	for ring in 4:
		var count: int = [38, 46, 52, 84][ring]
		for i in count:
			var angle := TAU * (i + _rng.randf_range(-0.35, 0.35)) / count
			var reach := Vector2([66, 81, 96, 150][ring], [58, 72, 86, 140][ring]) + Vector2.ONE * _rng.randf_range(-3, 5) * (1.0 if ring < 3 else 5.0)
			var at := Vector3(cos(angle) * reach.x, -0.05, sin(angle) * reach.y)
			var size: float = _rng.randf_range(0.8, 1.2) * [0.9, 1.1, 1.35, 1.9][ring]
			spots[keys[_rng.randi() % keys.size()]].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size * _rng.randf_range(0.9, 1.1), size)), at))
	for key: String in oaks:
		var mesh: ArrayMesh = oaks[key].duplicate()
		for s in mesh.get_surface_count():
			var old := mesh.surface_get_material(s) as BaseMaterial3D
			if old and old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				var leaves := ShaderMaterial.new()
				leaves.shader = load("res://assets/arena/foliage.gdshader")
				leaves.set_shader_parameter("albedo_tex", old.albedo_texture)
				leaves.set_shader_parameter("tint", Color(0.42, 0.56, 0.33))
				mesh.surface_set_material(s, leaves)
		_scatter(mesh, spots[key], null)


## Clipped, flowering hedge outside the boards on the three open sides, and round the flag poles.
func _hedges() -> void:
	var piece: Mesh = _meshes("res://assets/fences/fence_parts.glb")["HedgeLow"]
	var spots: Array = []
	var add := func(at: Vector3, turn: float) -> void:
		var size := _rng.randf_range(0.95, 1.08)
		spots.append(Transform3D(Basis(Vector3.UP, turn + PI * (_rng.randi() % 2)).scaled(Vector3(1.72, 2.1 * size, 2.2)), at))
	for i in 53:
		add.call(Vector3(-40.0 + i * 1.54, -0.05, -30.65), 0.0)
	for side: float in [-1.0, 1.0]:
		for i in 40:
			add.call(Vector3(side * 40.65, -0.05, -30.0 + i * 1.54), PI / 2.0)
	var node := _scatter(piece, spots, null)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _flags() -> void:
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(1.9, 1.15)
	cloth.subdivide_width = 14
	cloth.subdivide_depth = 3
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.center_offset = Vector3(0.95, 0, 0)
	var spots: Array = []
	for x: float in [-1.0, 1.0]:
		for i in 9:
			var z := -20.0 + i * 5.0
			if (x > 0 and z > -13 and z < -2) or (x < 0 and z > -12 and z < 0):
				continue
			spots.append(Transform3D(Basis(Vector3.UP, -0.5 + _rng.randf_range(-0.15, 0.15)), Vector3(x * 43.0 + 0.05, 6.95, z)))
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/arena/flag.gdshader")
	var node := _scatter(cloth, spots, material)
	for i in spots.size():
		node.multimesh.set_instance_color(i, FLAG_COLOURS[i % FLAG_COLOURS.size()])


func _scatter(mesh: Mesh, spots: Array, material: Material) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = material != null
	multi.mesh = mesh
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	add_child(node)
	return node


## Mesh name to mesh, for every mesh in a model file.
func _meshes(path: String) -> Dictionary:
	var found := {}
	var scene: Node = load(path).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		found[String(node.name)] = node.mesh
	scene.free()
	return found
