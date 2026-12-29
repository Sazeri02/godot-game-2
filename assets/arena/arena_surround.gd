@tool
class_name ArenaSurround
extends Node3D
## Everything you see around the 80 x 60 m grand prix ring. Visual only: the level owns collision.
## Light on buildings, trees and people is rendered offline for this sun, so do not move the sun alone.

const DIR := "res://assets/arena/"
## Direction toward the sun: south-west, 33 degrees up.
const TO_SUN := Vector3(-0.7213, 0.5446, 0.4278)
const FLAG_COLOURS: Array[Color] = [Color(0.03, 0.07, 0.24), Color(0.40, 0.03, 0.05), Color(0.75, 0.70, 0.58), Color(0.62, 0.36, 0.05)]
const TREE_CARD := Vector2(13.0, 19.5)
## Clipped trees fill their card at their own real size.
const SMALL_CARDS := {"yew": Vector2(3.25, 4.9), "pleach": Vector2(4.0, 6.0)}
const FLOWERS: Array[Color] = [Color(0.80, 0.07, 0.12), Color(0.95, 0.90, 0.82), Color(0.88, 0.30, 0.48), Color(0.95, 0.58, 0.08)]

## A phone browser gets the same scene with the costly finishing left out: no full-screen film, no glow,
## fewer blades of grass and one short shadow map. Start the game with "-- --light-picture" to see it on a computer.
static var light_picture := (OS.has_feature("web_ios") or OS.has_feature("web_android")
		or (OS.has_feature("web_macos") and DisplayServer.is_touchscreen_available())
		or "--light-picture" in OS.get_cmdline_user_args())

@export_range(0.0, 1.0) var crowd_fill := 0.95

var _rng := RandomNumberGenerator.new()
var _macro: NoiseTexture2D
var _crowd: Array[ShaderMaterial] = []
var _turf: Array[ShaderMaterial] = []


func _ready() -> void:
	_rng.seed = 11
	_make_macro()
	_light()
	_buildings()
	_ground()
	_blades()
	_trees()
	_seated()
	_standing()
	_flags()
	_hedges()
	if not Engine.is_editor_hint():
		_tread.call_deferred()


## Tells the grass where the fences stand, so it is worn where horses take off and land.
func _tread() -> void:
	var places := PackedVector4Array()
	var sizes := PackedVector2Array()
	for fence: Node3D in get_tree().get_nodes_in_group(&"jump_fences"):
		if places.size() == 20:
			break
		var way := -fence.global_basis.z
		places.append(Vector4(fence.global_position.x, fence.global_position.z, way.x, way.z))
		sizes.append(Vector2(float(fence.get("width_m")) / 2.0, float(fence.get("spread_m"))))
	for material in _turf:
		material.set_shader_parameter("fences", places)
		material.set_shader_parameter("fence_size", sizes)
		material.set_shader_parameter("fence_count", places.size())


## Soft, large blotches that break up every ground.
func _make_macro() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	_macro = NoiseTexture2D.new()
	_macro.width = 256
	_macro.height = 256
	_macro.seamless = true
	_macro.noise = noise


## How lively the spectators are: the share clapping, and the share on their feet cheering.
func set_crowd(clapping: float, cheering: float) -> void:
	for material in _crowd:
		material.set_shader_parameter("clapping", clapping)
		material.set_shader_parameter("cheering", cheering)


func _light() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(DIR + "sky.gdshader")
	sky_material.set_shader_parameter("panorama", load(DIR + "sky_summer.jpg"))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 3.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.80, 0.80, 0.78)
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.15
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.03
	env.adjustment_saturation = 1.0
	_lighten(env, 0.84)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_film(TO_SUN, {"saturation": 0.84, "contrast": 0.05, "sharpen": 0.16, "vignette": 0.10, "shade_tint": Vector3(0.985, 1.0, 1.03), "light_tint": Vector3(1.01, 1.0, 0.975)})
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(TO_SUN * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.94, 0.85)
	sun.light_energy = 2.35
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_normal_bias = 3.5
	sun.shadow_bias = 0.22
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 48.0
	sun.directional_shadow_split_1 = 0.22
	if light_picture:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 26.0
	# Light bounced back from the yard and the pale sky low in the north, so the side away from the sun keeps its shape.
	var bounce := DirectionalLight3D.new()
	bounce.name = "Bounce"
	add_child(bounce)
	bounce.look_at_from_position(Vector3(0.55, 0.45, -0.7) * 10.0, Vector3.ZERO)
	bounce.light_color = Color(0.93, 0.95, 1.0)
	bounce.light_energy = 0.55
	bounce.light_specular = 0.3


## Without the film the colours are graded by the environment, which costs one cheap pass.
func _lighten(env: Environment, saturation: float) -> void:
	if light_picture:
		env.glow_enabled = false
		env.adjustment_saturation = saturation
		RenderingServer.directional_shadow_atlas_set_size(2048, true)


func _film(to_sun: Vector3, look: Dictionary) -> void:
	if light_picture:
		return
	if Engine.is_editor_hint():
		return
	var film := ArenaFilm.new()
	film.name = "Film"
	film.to_sun = to_sun
	film.look = look
	add_child(film)


## Gives each building the light that was rendered for it. Shade on the ground is in the ground's own picture.
func _buildings() -> void:
	var lights := {"Grandstand": "stand_light.jpg", "Hospitality": "tents_light.jpg"}
	for scene: String in ["Structures", "Yard"]:
		for node: MeshInstance3D in get_node(scene).find_children("*", "MeshInstance3D"):
			var title := String(node.name)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if title in ["Yard", "YardShade"]:
				var material := ShaderMaterial.new()
				material.shader = load(DIR + ("yard.gdshader" if title == "Yard" else "yard_shade.gdshader"))
				node.material_override = material
			elif title in lights:
				for s in node.mesh.get_surface_count():
					var old := node.mesh.surface_get_material(s) as BaseMaterial3D
					if not old or old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						continue
					var material := ShaderMaterial.new()
					material.shader = load(DIR + "baked_light.gdshader")
					material.set_shader_parameter("albedo", old.albedo_color)
					if old.albedo_texture:
						material.set_shader_parameter("albedo_tex", old.albedo_texture)
					material.set_shader_parameter("light_tex", load(DIR + lights[title]))
					if old.resource_name == "Concrete":
						material.set_shader_parameter("grey", 0.8)
						material.set_shader_parameter("albedo", Color(1.75, 1.70, 1.60))
					elif title == "Grandstand" and old.resource_name in ["WhitePaint", "LightSteel"]:
						material.set_shader_parameter("steady", 0.85)
					node.set_surface_override_material(s, material)


func _ground() -> void:
	var turf := {"tint": Color(0.47, 0.54, 0.40), "tile": 0.55, "macro_amount": 0.18}
	_plane(Vector2(80, 60), 0.0, _ground_material("turf", turf.merged({"mown": 1.0, "wear_tex": load(DIR + "ring_wear.jpg")})))
	_plane(Vector2(1600, 1600), -0.05, _ground_material("turf", turf.merged({"tint": Color(0.45, 0.51, 0.38), "macro_amount": 0.3}, true)))
	# Gravel walk between the ring and the stand and tents.
	var gravel := _ground_material("sand", {"tint": Color(1.05, 0.95, 0.80), "tile": 0.9, "macro_amount": 0.2})
	_plane(Vector2(88, 3.2), -0.02, gravel, Vector3(0, 0, 32.1))
	_plane(Vector2(88, 3.0), -0.02, gravel, Vector3(0, 0, -32.5))
	_plane(Vector2(3.2, 70), -0.021, gravel, Vector3(42.6, 0, -0.6))
	_plane(Vector2(3.2, 70), -0.021, gravel, Vector3(-42.6, 0, -0.6))


func _ground_material(prefix: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "ground.gdshader")
	_turf.append(m)
	m.set_shader_parameter("albedo_tex", load(DIR + prefix + "_color.jpg"))
	m.set_shader_parameter("normal_tex", load(DIR + prefix + "_normal.jpg"))
	m.set_shader_parameter("macro_tex", _macro)
	m.set_shader_parameter("shade_tex", load(DIR + "ground_light.jpg"))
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


## Real blades close to the camera; the ground picture takes over farther out.
func _blades() -> void:
	const PATCH := 26.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var foot := Vector3(_rng.randf_range(-0.10, 0.10), 0, _rng.randf_range(-0.10, 0.10))
		var turn := _rng.randf() * TAU
		var side := Vector3(cos(turn), 0, sin(turn)) * _rng.randf_range(0.005, 0.0085)
		var tip := foot + Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(0.05, 0.105), _rng.randf_range(-0.05, 0.05))
		for corner: Array in [[foot - side, 0.0], [foot + side, 0.0], [tip, 1.0]]:
			tool.set_color(Color(corner[1], 0, 0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(corner[0])
	var spots: Array = []
	for i in 3600 if light_picture else 9000:
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.35))
		spots.append(Transform3D(turn, Vector3(_rng.randf() * PATCH, 0, _rng.randf() * PATCH)))
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "blades.gdshader")
	_turf.append(material)
	material.set_shader_parameter("macro_tex", _macro)
	material.set_shader_parameter("patch_size", PATCH)
	material.set_shader_parameter("shade_tex", load(DIR + "ground_light.jpg"))
	material.set_shader_parameter("wear_tex", load(DIR + "ring_wear.jpg"))
	var node := _scatter(tool.commit(), spots, material)
	node.custom_aabb = AABB(Vector3(-60, -1, -60), Vector3(120, 3, 120))


func _trees() -> void:
	var layout: Dictionary = (load(DIR + "grounds.json") as JSON).data
	var kinds: Array = layout.kinds
	var spots: Array = []
	var picks: Array[Color] = []
	# Listed far to near, which is the order soft edges must be drawn in.
	var trees: Array = layout.trees.filter(func(tree: Array) -> bool: return kinds[int(tree[0])] not in ["yew", "pleach"])
	# Rough shelter belt behind the yard: thick in places, thin in others.
	for i in 64:
		var x := _rng.randf_range(-72.0, 72.0)
		var z := -104.0 - _rng.randf() * 34.0
		if absf(x + 4.0) < 9.0 or (x > 26.0 and x < 38.0):
			continue
		trees.append([[0, 0, 1, 2, 2, 3][_rng.randi() % 6], x, z, _rng.randf_range(0.55, 1.15)])
	for lone: Array in [[1, -41.0, -88.0, 0.95], [3, 6.0, -90.0, 0.62], [0, 41.5, -80.0, 0.8], [3, -5.0, -74.0, 0.42], [2, 63.0, -84.0, 1.0], [0, -55.0, -71.0, 0.7]]:
		trees.append(lone)
	trees.sort_custom(func(a: Array, b: Array) -> bool: return Vector2(a[1], a[2]).length() > Vector2(b[1], b[2]).length())
	for tree: Array in trees:
		var kind := int(tree[0])
		var card: Vector2 = SMALL_CARDS.get(kinds[kind], TREE_CARD) * float(tree[3])
		var at := Vector3(tree[1], -0.06, tree[2])
		spots.append(Transform3D(Basis.from_scale(Vector3(card.x, card.y, card.x)), at))
		var view := posmod(roundi(atan2(at.z, at.x) / TAU * 6.0), 6)
		picks.append(Color(view, kind % 4, floorf(kind / 4.0), _rng.randf_range(0.72, 1.15)))
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "tree_card.gdshader")
	material.set_shader_parameter("sheet_a", load(DIR + "trees_a.webp"))
	material.set_shader_parameter("sheet_b", load(DIR + "trees_b.webp"))
	material.render_priority = -10
	_scatter(_card(), spots, material, picks).custom_aabb = AABB(Vector3(-250, -1, -250), Vector3(500, 60, 500))


func _seated() -> void:
	const CARD := Vector2(1.142, 1.72)
	var spots: Array = []
	var picks: Array[Color] = []
	# Back row first, so nearer people are drawn over the ones behind.
	for row: int in [6, 5, 4, 3, 2, 1, 0]:
		var last := -1
		# People come in twos and fours, and leave gaps between them.
		var left := 0
		var taken := false
		for block in 10:
			# The far end is half empty; the best view fills first.
			var full := crowd_fill * lerpf(0.93, 0.50, absf(block - 5.5) / 5.5) * lerpf(1.05, 0.75, row / 6.0)
			for seat in 9:
				if left == 0:
					taken = _rng.randf() < full
					left = _rng.randi_range(1, 4) if taken else _rng.randi_range(1, 2)
				left -= 1
				if not taken:
					continue
				var size := _rng.randf_range(0.93, 1.06)
				var at := Vector3(-27.9 + block * 6.2 + (seat - 4) * 0.57 + _rng.randf_range(-0.05, 0.05), 0.47 + row * 0.45, 34.0 + row * 0.9)
				spots.append(Transform3D(Basis.from_scale(Vector3(CARD.x, CARD.y, CARD.x) * size), at))
				var person := _rng.randi() % 18
				if person == last:
					person = (person + 5) % 18
				last = person
				picks.append(Color(person, _rng.randf(), _rng.randf_range(0.85, 1.2) * lerpf(1.1, 0.72, row / 6.0), _rng.randi() % 2))
	# The stand is in shade, so its people are a little softer and duller than those on the lawn.
	_people(spots, picks, Vector3.ONE, 0.4)


## People along the rails and among the parasols, in the sun.
func _standing() -> void:
	const CARD := Vector2(1.328, 2.0)
	var places: Array[Vector2] = []
	for i in 46:
		var x := _rng.randf_range(-41, 41)
		places.append(Vector2(x, _rng.randf_range(-33.4, -31.6)))
	for side: float in [-1.0, 1.0]:
		for i in 26:
			places.append(Vector2(side * _rng.randf_range(41.7, 43.6), _rng.randf_range(2.0, 29.0)))
		for i in 14:
			places.append(Vector2(side * _rng.randf_range(44.5, 52.0), _rng.randf_range(4.0, 28.0)))
	places.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length() > b.length())
	var spots: Array = []
	var picks: Array[Color] = []
	for at in places:
		spots.append(Transform3D(Basis.from_scale(Vector3(CARD.x, CARD.y, CARD.x) * _rng.randf_range(0.93, 1.04)), Vector3(at.x, -0.03, at.y)))
		picks.append(Color(18 + _rng.randi() % 12, _rng.randf(), _rng.randf_range(0.85, 1.05), 0))
	_people(spots, picks)


func _people(spots: Array, picks: Array[Color], light := Vector3.ONE, evening := 0.0) -> void:
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "people.gdshader")
	material.set_shader_parameter("sheet", load(DIR + "people.webp"))
	material.set_shader_parameter("dye", load(DIR + "people_dye.webp"))
	material.set_shader_parameter("light", light)
	material.set_shader_parameter("evening", evening)
	_crowd.append(material)
	_scatter(_card(), spots, material, picks)


## Clipped, flowering hedge outside the boards on the three open sides.
func _hedges() -> void:
	var piece: Mesh = _meshes("res://assets/fences/fence_parts.glb")["HedgeLow"]
	var spots: Array[Array] = [[], [], [], []]
	var add := func(at: Vector3, turn: float, i: int) -> void:
		var size := _rng.randf_range(0.95, 1.08)
		spots[(i / 3) % 4].append(Transform3D(Basis(Vector3.UP, turn + PI * (_rng.randi() % 2)).scaled(Vector3(1.72, 2.1 * size, 2.2)), at))
	for i in 53:
		add.call(Vector3(-40.0 + i * 1.54, -0.05, -30.65), 0.0, i)
	for side: float in [-1.0, 1.0]:
		for i in 40:
			add.call(Vector3(side * 40.65, -0.05, -30.0 + i * 1.54), PI / 2.0, i)
	for c in 4:
		var mesh: ArrayMesh = piece.duplicate()
		for s in mesh.get_surface_count():
			var bloom := mesh.surface_get_material(s) as BaseMaterial3D
			if bloom.resource_name == "Bloom":
				bloom = bloom.duplicate()
				bloom.albedo_color = FLOWERS[c]
				mesh.surface_set_material(s, bloom)
		_scatter(mesh, spots[c], null)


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
			# One was never put back up after the wind on Sunday.
			if x > 0 and i == 5:
				continue
			if (x > 0 and z > -13 and z < -2) or (x < 0 and z > -12 and z < 0):
				continue
			spots.append(Transform3D(Basis(Vector3.UP, -0.5 + _rng.randf_range(-0.15, 0.15)), Vector3(x * 43.0 + 0.05, 6.95, z)))
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "flag.gdshader")
	var colours: Array[Color] = []
	for i in spots.size():
		colours.append(FLAG_COLOURS[[0, 2, 2, 1, 0, 3, 2, 0, 1, 1, 2][i % 11]])
	_scatter(cloth, spots, material, [], colours)


## One upright square, a metre wide and tall, standing on its lower edge.
func _card() -> QuadMesh:
	var card := QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	return card


func _scatter(mesh: Mesh, spots: Array, material: Material, custom: Array[Color] = [], colours: Array[Color] = []) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = not custom.is_empty()
	multi.use_colors = not colours.is_empty()
	multi.mesh = mesh
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
		if multi.use_custom_data:
			multi.set_instance_custom_data(i, custom[i])
		if multi.use_colors:
			multi.set_instance_color(i, colours[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
