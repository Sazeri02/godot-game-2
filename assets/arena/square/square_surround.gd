@tool
class_name SquareSurround
extends LivingSurround
## Piazza Sant'Eligio on the evening of the saint's feast: a town square with earth laid over the paving, a fountain left
## where it always stood, and the last sun coming down one lane. Visual only: the level owns collision.
## The fronts are straightened photographs. The light on everything built in front of them was worked out for LOW_SUN.

const HERE := DIR + "square/"
const LOW_SUN := Vector3(-0.2314, 0.3746, 0.8979)
const SHADE := {"sun": Vector3(0.05, 0.04, 0.03), "sky": Vector3(0.60, 0.62, 0.68), "ground": Vector3(0.46, 0.35, 0.27), "to_sun": LOW_SUN}
const PICTURES := {"light": Vector3(0.66, 0.63, 0.62), "roofed": 0.15}
## Houses that keep the sun off the ring: middle and size.
const HOUSES := [[Vector3(-28.5, 9.4, 26.5), Vector3(31, 18.8, 13)], [Vector3(7.8, 9.0, 32), Vector3(21.6, 18.0, 24)], [Vector3(-38, 8, 5), Vector3(11, 16, 56)]]

@export var outline := PackedVector2Array([Vector2(-22, -8), Vector2(-16.5, -13.5), Vector2(16.5, -13.5), Vector2(22, -8),
	Vector2(22, 8), Vector2(16.5, 13.5), Vector2(-16.5, 13.5), Vector2(-22, 8)])


func _ready() -> void:
	_rng.seed = 21
	FenceKit.small_planters = false
	_make_macro()
	_evening()
	_fronts()
	_built("roofs", {"Tiles": "tiles.jpg"}, Vector3(1.35, 1.25, 1.18))
	_built("extras", {"Planks": "planks.jpg"}, Vector3(1.45, 1.40, 1.38))
	_built("fountain", {"Fountain": "fountain.jpg"}, Vector3(1.35, 1.30, 1.26))
	_ground_and_water()
	_church()
	_trees_below()
	_near = NearGuests.new()
	add_child(_near)
	_people_everywhere()
	_ground_the_horse()
	if not Engine.is_editor_hint():
		_tread.call_deferred()


func _exit_tree() -> void:
	FenceKit.small_planters = true


## Where people are, for the sound: [place, share of the crowd, how near the ring].
func crowd_places() -> Array:
	return [[Vector3(-26, 2, -4), 0.9, 0.7], [Vector3(-26, 2, 5), 0.8, 0.7], [Vector3(2, 2, 17), 0.8, 0.9], [Vector3(13, 2, 17), 0.8, 0.9],
		[Vector3(-8, 1.6, -15.5), 0.6, 1.0], [Vector3(9, 1.6, -15.5), 0.6, 1.0], [Vector3(24, 1.6, 0), 0.4, 1.0]]


func _evening() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(DIR + "photo_sky.gdshader")
	sky_material.set_shader_parameter("panorama", load(HERE + "sky.jpg"))
	sky_material.set_shader_parameter("ground", Color(0.46, 0.34, 0.25))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	_lighten(env, 0.9)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_film(LOW_SUN, {"saturation": 0.92})
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(LOW_SUN * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.76, 0.50)
	sun.light_energy = 3.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.0
	sun.shadow_normal_bias = 2.0
	sun.shadow_bias = 0.15
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if light_picture else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.3
	sun.directional_shadow_max_distance = 52.0
	sun.directional_shadow_fade_start = 0.97
	# The lit palace throws its colour back across the square.
	var bounce := DirectionalLight3D.new()
	bounce.name = "Bounce"
	add_child(bounce)
	bounce.look_at_from_position(Vector3(0.1, 0.55, -0.8) * 10.0, Vector3.ZERO)
	bounce.light_color = Color(1.0, 0.84, 0.66)
	bounce.light_energy = 0.55
	bounce.light_specular = 0.25
	for house: Array in HOUSES:
		var mesh := BoxMesh.new()
		mesh.size = house[1]
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = house[0]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(node)


func _fronts() -> void:
	var part: Node3D = (load(HERE + "fronts.glb") as PackedScene).instantiate()
	add_child(part)
	for node: MeshInstance3D in part.find_children("*", "MeshInstance3D"):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in node.mesh.get_surface_count():
			var which := node.mesh.surface_get_material(s).resource_name.to_lower()
			var m := ShaderMaterial.new()
			m.shader = load(HERE + "front.gdshader")
			m.set_shader_parameter("photo", load(HERE + ("front_c" if which == "lane_c" else which) + ".webp"))
			if which == "lane_c":
				m.set_shader_parameter("strength", Vector3(2.3, 1.75, 1.25))
			if which == "front_e":
				m.set_shader_parameter("band", Vector4(0.7, 7.3, 7.4, 0.0))
			node.set_surface_override_material(s, m)
	# The street that leaves by the lower corner: the same fronts seen the other way round, further off.
	for house: Array in [["front_f", 18.6, 42.1, 19.1], ["front_d", 42.1, 67.1, 15.4]]:
		var m := ShaderMaterial.new()
		m.shader = load(HERE + "front.gdshader")
		m.set_shader_parameter("photo", load(HERE + house[0] + ".webp"))
		var wall := QuadMesh.new()
		wall.size = Vector2(house[2] - house[1], house[3])
		var node := MeshInstance3D.new()
		node.mesh = wall
		node.material_override = m
		node.position = Vector3((house[1] + house[2]) / 2.0, house[3] / 2.0 - 0.2, 33.0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _built(what: String, pictures: Dictionary, strength: Vector3) -> void:
	var part: Node3D = (load(HERE + what + ".glb") as PackedScene).instantiate()
	add_child(part)
	for node: MeshInstance3D in part.find_children("*", "MeshInstance3D"):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in node.mesh.get_surface_count():
			var from := node.mesh.surface_get_material(s) as BaseMaterial3D
			var m := ShaderMaterial.new()
			m.shader = load(HERE + "built.gdshader")
			m.set_shader_parameter("light_tex", load(HERE + "light_%s.jpg" % what))
			m.set_shader_parameter("strength", strength)
			if from.resource_name in pictures:
				m.set_shader_parameter("albedo_tex", load(HERE + pictures[from.resource_name]))
			else:
				m.set_shader_parameter("albedo", from.albedo_color * (2.2 if from.resource_name == "Ink" else 1.0))
			if from.resource_name in ["Oxblood", "Mustard", "Bottle", "Ink", "Bone"]:
				m.set_shader_parameter("sway", 1.0)
			node.set_surface_override_material(s, m)


func _ground_and_water() -> void:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "ground.gdshader")
	m.set_shader_parameter("earth_tex", load(HERE + "earth.jpg"))
	m.set_shader_parameter("relief_tex", load(HERE + "earth_n.jpg"))
	m.set_shader_parameter("footing_tex", load(PEOPLE + "footing.webp"))
	m.set_shader_parameter("paving_tex", load(HERE + "paving.jpg"))
	m.set_shader_parameter("macro_tex", _macro)
	m.set_shader_parameter("light_tex", load(HERE + "light_ground.jpg"))
	m.set_shader_parameter("ring", outline)
	m.set_shader_parameter("ring_corners", outline.size())
	_turf.append(m)
	_plane(Vector2(260, 260), 0.0, m, Vector3(40, 0, 0))
	var water := ShaderMaterial.new()
	water.shader = load(HERE + "water.gdshader")
	water.set_shader_parameter("macro_tex", _macro)
	var disc := CylinderMesh.new()
	disc.top_radius = 2.45
	disc.bottom_radius = 2.45
	disc.height = 0.02
	disc.radial_segments = 8
	var node := MeshInstance3D.new()
	node.mesh = disc
	node.position.y = 0.62
	node.rotation.y = PI / 8.0
	node.material_override = water
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## The church across the lower square, with its garden and palms, cut from the photograph.
func _church() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load(HERE + "church.webp")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var card := QuadMesh.new()
	card.size = Vector2(148.6, 67.0)
	var node := MeshInstance3D.new()
	node.mesh = card
	node.material_override = m
	node.position = Vector3(84, 32.4, -22.0)
	node.rotation.y = -PI / 2.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Planes and holm oaks round the lower square, over the foot of the church.
func _trees_below() -> void:
	var spots: Array = []
	var picks: Array[Color] = []
	for tree: Array in [[2, 82, 62, 1.25], [0, 80, 50, 1.15], [4, 78, 40, 1.05], [2, 76, 32, 0.80], [2, 74, 26, 0.55], [0, 72, 45, 0.85], [0, 80, -47, 0.7], [2, 78, -55, 0.95]]:
		var card: Vector2 = TREE_CARD * float(tree[3])
		spots.append(Transform3D(Basis.from_scale(Vector3(card.x, card.y, card.x)), Vector3(tree[1], -0.06, tree[2])))
		picks.append(Color(posmod(roundi(atan2(tree[2], tree[1]) / TAU * 6.0), 6), int(tree[0]) % 4, floorf(tree[0] / 4.0), _rng.randf_range(0.8, 0.95)))
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "tree_card.gdshader")
	material.set_shader_parameter("sheet_a", load(DIR + "trees_a.webp"))
	material.set_shader_parameter("sheet_b", load(DIR + "trees_b.webp"))
	material.set_shader_parameter("gain", 1.0)
	_scatter(_card(), spots, material, picks).custom_aabb = AABB(Vector3(60, -1, -70), Vector3(40, 40, 150))


func _people_everywhere() -> void:
	# Timber steps under the yellow house, facing the palace.
	var spots: Array = []
	var picks: Array[Color] = []
	for row in range(4, 0, -1):
		_fill(-2.6, 17.4, 0.94, func(along: float) -> void:
			spots.append(_stood(Vector3(along, 0.57 + row * 0.42, 15.48 + row * 0.84), PI))
			picks.append(_person(0, 19, 1.0)))
	_front_row(Vector3(0, 0.57, 15.48), PI, [[-2.6, 17.4]], SHADE, spots, picks, PICTURES)
	spots = []
	picks = []
	for row in range(5, 0, -1):
		_fill(-8.8, 8.8, 0.95, func(along: float) -> void:
			spots.append(_stood(Vector3(-24.18 - row * 0.84, 0.57 + row * 0.42, along), PI / 2.0))
			picks.append(_person(0, 19, 1.0)))
	_front_row(Vector3(-24.18, 0.57, 0), PI / 2.0, [[-8.8, 8.8]], SHADE, spots, picks, PICTURES)
	# On their feet at the planks, three deep under the palace, and out on the balconies.
	var places: Array[Vector3] = []
	for deep in 3:
		var x := -16.0
		while x < 16.4:
			if _rng.randf() < 0.86 - deep * 0.2:
				places.append(Vector3(x + _rng.randf_range(-0.12, 0.12), -14.1 - deep * 0.8 - _rng.randf() * 0.25, 0.0))
			x += _rng.randf_range(0.58, 0.9) + deep * 0.15
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var along := (i + 0.5) / 9.0
			var corner := Vector2(16.7, -13.7).lerp(Vector2(22.2, -8.2), along) + Vector2(0.45, -0.45)
			places.append(Vector3(corner.x * side, corner.y, -side * PI / 4.0))
	for i in range(-8, 9):
		if _rng.randf() < 0.8:
			places.append(Vector3(22.65 + _rng.randf() * 0.4, i + _rng.randf_range(-0.3, 0.3), -PI / 2.0))
		if _rng.randf() < 0.35:
			places.append(Vector3(23.7 + _rng.randf() * 0.5, i + _rng.randf_range(-0.3, 0.3), -PI / 2.0))
	for i in 26:
		places.append(Vector3(_rng.randf_range(24, 40), _rng.randf_range(-14, 14), _rng.randf() * TAU))
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x, a.y).length() > Vector2(b.x, b.y).length())
	spots = []
	picks = []
	for balcony: Array in [[-27.0, -20.5, 8.2], [-17.6, -10.0, 8.2], [-8.6, -6.2, 8.2], [-3.6, 3.8, 8.3], [9.0, 14.0, 8.1], [15.8, 19.2, 8.1], [21.0, 29.0, 8.1], [9.0, 14.4, 13.5], [21.5, 29.0, 13.5]]:
		_fill(balcony[0], balcony[1], 0.42, func(along: float) -> void:
			spots.append(_stood(Vector3(along, balcony[2], -19.25), 0.0))
			picks.append(_person(19, 10, 0.95)))
	var seats: Array = []
	var guests: Array[Color] = []
	for place in places:
		if place.x < 24.0 and place.y > -14.9:
			seats.append(_stood(Vector3(place.x, 0, place.y), place.z + _rng.randf_range(-0.3, 0.3)))
			guests.append(_guest(true))
		else:
			spots.append(_stood(Vector3(place.x, 0, place.y), place.z))
			picks.append(_person(19, 10, 1.0))
	_with_figures(seats, guests, SHADE, spots, picks, {"light": Vector3(0.95, 0.90, 0.86)})
