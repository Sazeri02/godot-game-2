@tool
class_name EveningSurround
extends LivingSurround
## The old stable court at Cobbold Park in the last hour of sun, round a small 50 x 36 m sand ring.
## Visual only: the level owns collision. The light on every wall was worked out offline for EVENING_SUN.

const HERE := DIR + "evening/"
const EVENING_SUN := Vector3(-0.5346, 0.4540, 0.7128)
const RING := Vector2(50, 36)
## Light on the front rows: the west stand's roof keeps the sun off, and the south stand has it behind.
const UNDER_ROOF := {"sun": Vector3(0.06, 0.05, 0.04), "sky": Vector3(0.62, 0.56, 0.52), "ground": Vector3(0.50, 0.38, 0.26)}
const BACK_LIT := {"sky": Vector3(0.66, 0.64, 0.68), "ground": Vector3(0.50, 0.40, 0.29)}
var _life: YardLife
var _clock: Label3D
var _faults: Label3D

var _birds: ShaderMaterial
var _riders: MultiMesh


func _ready() -> void:
	_rng.seed = 7
	FenceKit.small_planters = false
	_make_macro()
	_evening_light()
	_court()
	_footing()
	_near = NearGuests.new()
	add_child(_near)
	_seats()
	_rail_birds()
	_life = YardLife.new()
	add_child(_life)
	_watching.append_array(_life.watching)
	_greenery()
	_board()
	_pigeons()
	_other_riders()
	if not Engine.is_editor_hint():
		_tread.call_deferred()
		_dress.call_deferred()


## Where people are, for the sound: [place, share of the crowd, how near the ring].
func crowd_places() -> Array:
	return [[Vector3(-31, 3, -6), 0.9, 0.4], [Vector3(-31, 3, 8), 0.9, 0.4], [Vector3(-14.4, 1.6, 21.5), 0.8, 0.8],
		[Vector3(1, 1.6, 21.5), 0.8, 0.8], [Vector3(14.4, 1.6, 21.5), 0.8, 0.8], [Vector3(6, 1.6, -19), 0.4, 1.0], [Vector3(26, 1.6, 4), 0.35, 1.0]]


func _exit_tree() -> void:
	FenceKit.small_planters = true


func _process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint():
		return
	if _round and _clock:
		_clock.text = "%.1f" % _round.time
		_faults.text = str(_round.total_faults())
	_walk_on()
	_life.walk_on(_now)


func _on_finished(result: Dictionary) -> void:
	super(result)
	if result.get("clear", false) and not result.get("eliminated", false):
		_birds.set_shader_parameter("since", _now)


func _evening_light() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(HERE + "evening_sky.gdshader")
	sky_material.set_shader_parameter("panorama", load(HERE + "sky_evening.jpg"))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 4.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.84, 0.80)
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.0
	_lighten(env, 0.82)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_film(EVENING_SUN, {})
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(EVENING_SUN * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.92, 0.81)
	sun.light_energy = 2.3
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.0
	sun.shadow_normal_bias = 3.0
	sun.shadow_bias = 0.2
	# One shadow map draws everything that casts once, not twice. From the saddle the ring
	# is small enough that it stays as sharp as two.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0 if light_picture else 34.0
	# Brick and sand throw warm light back up.
	var bounce := DirectionalLight3D.new()
	bounce.name = "Bounce"
	add_child(bounce)
	bounce.look_at_from_position(Vector3(0.62, 0.30, -0.72) * 10.0, Vector3.ZERO)
	bounce.light_color = Color(1.0, 0.93, 0.86)
	bounce.light_energy = 0.42
	bounce.light_specular = 0.2


func _court() -> void:
	var pictures := {"Brick": "brick", "Stone": "stone", "Slate": "slate", "Planks": "planks"}
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.03, 0.035, 0.045)
	glass.roughness = 0.08
	glass.metallic_specular = 0.9
	for side: String in ["north", "east", "west", "south", "rail"]:
		var part: Node3D = (load(HERE + side + ".glb") as PackedScene).instantiate()
		add_child(part)
		var light: Texture2D = load(HERE + "light_%s.jpg" % side)
		for node: MeshInstance3D in part.find_children("*", "MeshInstance3D"):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in node.mesh.get_surface_count():
				var from := node.mesh.surface_get_material(s) as BaseMaterial3D
				if from.resource_name == "Pane":
					node.set_surface_override_material(s, glass)
					continue
				var m := ShaderMaterial.new()
				m.shader = load(HERE + "wall.gdshader")
				m.set_shader_parameter("light_tex", light)
				m.set_shader_parameter("least", Vector3(0.40, 0.38, 0.38) if side in ["west", "rail"] else Vector3(0.24, 0.27, 0.32))
				m.set_shader_parameter("albedo", from.albedo_color)
				m.set_shader_parameter("strength", {"Slate": Vector3(0.60, 0.60, 0.63), "Planks": Vector3(0.85, 0.82, 0.78), "Brick": Vector3(0.86, 0.77, 0.71), "Stone": Vector3(0.76, 0.75, 0.74)}.get(from.resource_name, Vector3(1.10, 1.08, 1.04)))
				if from.resource_name in pictures:
					m.set_shader_parameter("weathered", {"Brick": 0.5, "Stone": 0.55, "Slate": 0.6}.get(from.resource_name, 0.3))
					m.set_shader_parameter("albedo", Color.WHITE)
					m.set_shader_parameter("albedo_tex", load(HERE + pictures[from.resource_name] + ".jpg"))
				elif from.resource_name == "Sponsors":
					m.set_shader_parameter("albedo", Color.WHITE)
					m.set_shader_parameter("albedo_tex", load(DIR + "structures_sponsors.jpg"))
					m.set_shader_parameter("least", Vector3(0.75, 0.72, 0.68))
				elif from.resource_name in ["Bulb", "LitPane"]:
					m.set_shader_parameter("glow", Color(1.0, 0.84, 0.62) * (1.6 if from.resource_name == "Bulb" else 0.35))
				node.set_surface_override_material(s, m)


func _footing() -> void:
	for part: Array in [["ring.gdshader", RING, 0.0], ["cobbles.gdshader", Vector2(120, 100), -0.03]]:
		var m := ShaderMaterial.new()
		m.shader = load(HERE + part[0])
		m.set_shader_parameter("sand_tex", load(DIR + "sand_color.jpg"))
		m.set_shader_parameter("footing_tex", load(HERE + "footing.webp"))
		m.set_shader_parameter("macro_tex", _macro)
		m.set_shader_parameter("light_tex", load(HERE + "light_ground.jpg"))
		if part[0] == "cobbles.gdshader":
			m.set_shader_parameter("cobble_tex", load(HERE + "cobbles.jpg"))
			m.set_shader_parameter("grass_tex", load(DIR + "turf_color.jpg"))
		else:
			m.set_shader_parameter("sand_tex", load(HERE + "ring_sand.jpg"))
			m.set_shader_parameter("relief_tex", load(HERE + "ring_sand_n.jpg"))
			_turf.append(m)
		_plane(part[1], part[2], m)


## Everyone in the stands, back row first so that nearer people are drawn over those behind.
func _seats() -> void:
	var spots: Array = []
	var picks: Array[Color] = []
	for row in range(7, 0, -1):
		var x := -27.2 - (0.30 + row * 0.88) * 1.14
		for block: Array in [[-19.0, -7.7], [-5.8, 5.8], [7.7, 19.0]]:
			_fill(block[0], block[1], 0.92 - row * 0.03, func(along: float) -> void:
				spots.append(_stood(Vector3(x, (0.75 + row * 0.46) * 1.14, along), PI / 2.0))
				picks.append(_person(0, 19, lerpf(1.1, 0.7, row / 7.0))))
	_front_row(Vector3(-27.2 - 0.30 * 1.14, 0.75 * 1.14, 0), PI / 2.0, [[-19.0, -7.7], [-5.8, 5.8], [7.7, 19.0]], UNDER_ROOF,
		spots, picks, {"light": Vector3(0.56, 0.48, 0.41), "roofed": 0.7})
	spots = []
	picks = []
	for row in range(4, 0, -1):
		for block: float in [-14.4, 0.0, 14.4]:
			_fill(block - 6.3, block + 6.3, 0.88, func(along: float) -> void:
				spots.append(_stood(Vector3(along, 0.45 + row * 0.42, 20.22 + row * 0.85), PI))
				picks.append(_person(0, 19, 1.0)))
	_front_row(Vector3(0, 0.45, 20.22), PI, [[-20.7, -8.1], [-6.3, 6.3], [8.1, 20.7]], BACK_LIT,
		spots, picks, {"light": Vector3(0.62, 0.60, 0.62), "roofed": 0.25, "rim": Vector3(1.0, 0.85, 0.68)})


## Those who would rather lean on the rail: three deep in front of the arcade, along the clock range, by the stand.
func _rail_birds() -> void:
	var places: Array[Vector3] = [] # x, z, and the way they face
	for deep in 3:
		var x := -24.0
		while x < 25.0:
			if _rng.randf() < 0.80 - deep * 0.22:
				places.append(Vector3(x + _rng.randf_range(-0.12, 0.12), -18.72 - deep * 0.85 - _rng.randf() * 0.3, 0.0))
			x += _rng.randf_range(0.62, 0.95) + deep * 0.2
	for i in 16:
		places.append(Vector3(_rng.randf_range(-29, 28), -21.6 - _rng.randf() * 0.5, _rng.randf() * TAU))
	for z in range(-17, 18):
		if absi(z) < 4:
			continue
		for deep in 2:
			if _rng.randf() < 0.8 - deep * 0.35:
				places.append(Vector3(25.72 + deep * 0.9 + _rng.randf() * 0.3, z + _rng.randf_range(-0.3, 0.3), -PI / 2.0))
	for i in 24:
		places.append(Vector3(-25.75 - _rng.randf() * 0.4, _rng.randf_range(-17.5, 17.5), PI / 2.0))
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x, a.y).length() > Vector2(b.x, b.y).length())
	var spots := {true: [], false: []}
	var picks := {true: [] as Array[Color], false: [] as Array[Color]}
	var seats := {true: [], false: []}
	var guests := {true: [] as Array[Color], false: [] as Array[Color]}
	for place in places:
		var in_sun := place.x > -20.0
		# Whoever stands at the rail is seen from four metres and has a figure as well.
		if absf(place.x) > 25.0 and absf(place.x) < 26.4 or place.y > -20.1 and place.y < -18.0:
			seats[in_sun].append(_stood(Vector3(place.x, -0.03, place.y), place.z + _rng.randf_range(-0.3, 0.3)))
			guests[in_sun].append(_guest(true))
		else:
			spots[in_sun].append(_stood(Vector3(place.x, -0.03, place.y), place.z))
			picks[in_sun].append(_person(19, 10, 1.0))
	_with_figures(seats[true], guests[true], {}, spots[true], picks[true], {"light": Vector3(1.14, 1.03, 0.92)})
	_with_figures(seats[false], guests[false], UNDER_ROOF, spots[false], picks[false], {"light": Vector3(0.56, 0.54, 0.54), "roofed": 0.4})


## Three who have been round already or are still to go, walking on the cobbles under the arcade.
func _other_riders() -> void:
	var material := ShaderMaterial.new()
	material.shader = load(HERE + "rider.gdshader")
	material.set_shader_parameter("sheet", load(HERE + "riders.webp"))
	material.set_shader_parameter("light", Vector3(1.14, 1.03, 0.92))
	var spots: Array = [Transform3D(), Transform3D(), Transform3D(), Transform3D(Basis(Vector3.UP, 1.9), Vector3(29.2, 0, -1.3)), Transform3D(Basis(Vector3.UP, 1.2), Vector3(31.5, 0, 0.9))]
	var picks: Array[Color] = [Color(0, 0, 1), Color(1, 0, 1), Color(0, 0, 0.8), Color(1, 1, 1), Color(0, 2, 0.55)]
	var node := _scatter(_card(), spots, material, picks)
	node.custom_aabb = AABB(Vector3(-32, -1, -32), Vector3(66, 5, 40))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_riders = node.multimesh
	_walk_on()


func _walk_on() -> void:
	for i in 3:
		var gone := fposmod(_now * 1.45 + [0.0, 7.5, 58.0][i], 104.0)
		var out := gone < 52.0
		var x := 26.0 - gone if out else gone - 78.0
		# Turning at either end takes a few strides.
		var turn := clampf(minf(minf(gone, 104.0 - gone), absf(gone - 52.0)) / 2.0, 0.0, 1.0)
		var z := -24.1 + (-1.0 if out else 1.0) * -0.9 * turn
		var heading := (PI / 2.0 if out else -PI / 2.0) * turn
		_riders.set_instance_transform(i, Transform3D(Basis(Vector3.UP, heading), Vector3(x, 0, z)))
		_riders.set_instance_custom_data(i, Color(i % 2, fposmod(_now * 1.45 / 1.7 * 4.0 + i, 4.0), 0.95, 0))


## A small conifer at either wing of every other fence, as far as the budget of a district show goes.
func _dress() -> void:
	if not is_inside_tree():
		return
	var dressing := FenceDressing.new()
	for fence: Node3D in get_tree().get_nodes_in_group(&"jump_fences"):
		if fence.get("number") % 2 == 1:
			for side: float in [-1.0, 1.0]:
				dressing.beside(fence.global_transform, side, 2.55 if fence.get("element") == "" else 2.5)
	var material := ShaderMaterial.new()
	material.shader = load(HERE + "dressing.gdshader")
	material.set_shader_parameter("sheet", load(HERE + "dressing.webp"))
	var node := MeshInstance3D.new()
	node.name = "Dressing"
	node.mesh = dressing.mesh()
	node.material_override = material
	add_child(node)
	add_child(YardThings.new())


func _greenery() -> void:
	var trees: Array = []
	for i in 64:
		var angle := _rng.randf() * TAU
		var at := Vector2(cos(angle) * _rng.randf_range(62, 84), sin(angle) * _rng.randf_range(54, 76))
		trees.append([[0, 1, 2, 2, 3, 4][_rng.randi() % 6], at.x, at.y, _rng.randf_range(0.8, 1.25)])
	# Old limes and a cedar standing over the roofs and behind the open seats.
	for big: Array in [[0, -22, 33, 0.95], [2, -9, 36, 1.05], [0, 5, 34, 0.9], [4, 19, 38, 1.15], [2, 33, 34, 1.0], [2, -33, 27, 1.0], [0, -34, -27, 1.0], [4, -20, -48, 1.1], [1, 2, -50, 1.1], [2, 24, -47, 1.0], [0, 50, -26, 1.1], [1, 56, 22, 1.15]]:
		trees.append(big)
	trees.sort_custom(func(a: Array, b: Array) -> bool: return Vector2(a[1], a[2]).length() > Vector2(b[1], b[2]).length())
	var spots: Array = []
	var picks: Array[Color] = []
	for tree: Array in trees:
		var card: Vector2 = TREE_CARD * float(tree[3])
		spots.append(Transform3D(Basis.from_scale(Vector3(card.x, card.y, card.x)), Vector3(tree[1], -0.06, tree[2])))
		picks.append(Color(posmod(roundi(atan2(tree[2], tree[1]) / TAU * 6.0), 6), int(tree[0]) % 4, floorf(tree[0] / 4.0), _rng.randf_range(0.8, 1.1)))
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "tree_card.gdshader")
	material.set_shader_parameter("sheet_a", load(DIR + "trees_a.webp"))
	material.set_shader_parameter("sheet_b", load(DIR + "trees_b.webp"))
	material.set_shader_parameter("gain", 1.12)
	material.render_priority = -10
	_scatter(_card(), spots, material, picks).custom_aabb = AABB(Vector3(-120, -1, -120), Vector3(240, 60, 240))


func _triangles(points: Array[Vector3]) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(points)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Painted board over the open seats with the time and faults of the round being ridden.
func _board() -> void:
	var root := Node3D.new()
	root.name = "Board"
	root.position = Vector3(9.5, 5.4, 25.6)
	root.rotation.y = PI
	add_child(root)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.022, 0.060, 0.040)
	dark.roughness = 0.6
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color(0.62, 0.57, 0.45)
	cream.roughness = 0.7
	for part: Array in [[Vector3(6.4, 2.9, 0.16), Vector3.ZERO, dark], [Vector3(6.7, 0.14, 0.26), Vector3(0, 1.5, 0), cream], [Vector3(6.7, 0.14, 0.26), Vector3(0, -1.5, 0), cream],
			[Vector3(0.14, 3.1, 0.26), Vector3(3.3, 0, 0), cream], [Vector3(0.14, 3.1, 0.26), Vector3(-3.3, 0, 0), cream], [Vector3(0.2, 7, 0.2), Vector3(2.6, -2.2, -0.2), cream], [Vector3(0.2, 7, 0.2), Vector3(-2.6, -2.2, -0.2), cream]]:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		mesh.material = part[2]
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = part[1]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	_letters(root, "COBBOLD PARK", 100, Vector3(0, 1.0, 0.1))
	_letters(root, "TIME", 60, Vector3(-1.4, 0.42, 0.1))
	_letters(root, "FAULTS", 60, Vector3(1.8, 0.42, 0.1))
	_clock = _letters(root, "0.0", 230, Vector3(-1.4, -0.55, 0.1))
	_faults = _letters(root, "0", 230, Vector3(1.8, -0.55, 0.1))


func _letters(parent: Node3D, text: String, size: int, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = load("res://ui/fonts/besley_800.tres")
	label.font_size = size
	label.pixel_size = 0.0062
	label.outline_size = 0
	label.modulate = Color(0.93, 0.88, 0.72)
	label.position = at
	parent.add_child(label)
	return label


## Pigeons on the roof ridge. A great roar puts them up.
func _pigeons() -> void:
	var bird := _triangles([Vector3(0, 0, -0.20), Vector3(0.05, 0, 0.18), Vector3(-0.05, 0, 0.18), Vector3(0, 0.02, -0.10), Vector3(0.38, 0.02, 0.04), Vector3(0, 0.02, 0.09), Vector3(0, 0.02, -0.10), Vector3(0, 0.02, 0.09), Vector3(-0.38, 0.02, 0.04)])
	var spots: Array = []
	var custom: Array[Color] = []
	for i in 22:
		spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(_rng.randf_range(-10, 24), 9.55, -30.85)))
		custom.append(Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	_birds = ShaderMaterial.new()
	_birds.shader = load(HERE + "pigeon.gdshader")
	_birds.set_shader_parameter("since", -99.0)
	_watching.append(_birds)
	_scatter(bird, spots, _birds, custom).custom_aabb = AABB(Vector3(-60, 0, -60), Vector3(120, 50, 120))
