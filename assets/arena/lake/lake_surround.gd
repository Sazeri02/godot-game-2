@tool
class_name LakeSurround
extends LivingSurround
## February on a frozen lake high in the mountains: a wide oval ploughed out of the snow, pavilions and a timber stand on
## the ice, and the hills in full sun all the way round. Only the hills are a picture; they were drawn from survey heights.
## Visual only: the level owns collision.

const HERE := DIR + "lake/"
const LOW_SUN := Vector3(-0.4803, 0.4226, 0.7686)
const LIT := {"sun": Vector3(0.62, 0.57, 0.50), "sky": Vector3(0.60, 0.68, 0.80), "ground": Vector3(0.66, 0.70, 0.76), "to_sun": LOW_SUN}
const PICTURES := {"light": Vector3(1.10, 1.10, 1.10)}
const PAINT := {"Timber": Color(0.98, 0.80, 0.60), "Log": Color(0.62, 0.40, 0.26), "Canvas": Color(1.55, 1.52, 1.45), "CanvasDark": Color(1.20, 1.18, 1.14), "Snow": Color(1.6, 1.64, 1.72),
	"Straw": Color(1.25, 1.12, 0.85), "Pole": Color(1.4, 1.38, 1.32), "Red": Color(0.80, 0.10, 0.07), "Iron": Color(0.10, 0.10, 0.11), "Rug": Color(0.4, 0.1, 0.1)}
const DYES: Array[Color] = [Color(0.52, 0.045, 0.045), Color(0.80, 0.78, 0.72), Color(0.05, 0.11, 0.25)]

@export var outline := PackedVector2Array()


func _ready() -> void:
	_rng.seed = 51
	_winter = true
	FenceKit.small_planters = false
	if outline.is_empty():
		for i in 24:
			var turn := i / 24.0 * TAU
			outline.append(Vector2(45.5 * pow(absf(cos(turn)), 0.8) * signf(cos(turn)), 28.5 * pow(absf(sin(turn)), 0.8) * signf(sin(turn))))
	_make_macro()
	_evening()
	_hills()
	_snow()
	_bank()
	_firs()
	_timber()
	_banners()
	_near = NearGuests.new()
	add_child(_near)
	_people_everywhere()
	if not Engine.is_editor_hint():
		_tread.call_deferred()


func _exit_tree() -> void:
	FenceKit.small_planters = true


## Where people are, for the sound: [place, share of the crowd, how near the ring].
func crowd_places() -> Array:
	return [[Vector3(-14, 2, 33), 1.0, 0.7], [Vector3(-5, 2, 33), 0.9, 0.7], [Vector3(9, 2, 33), 0.9, 0.7], [Vector3(-16, 1.6, -32), 0.6, 0.8], [Vector3(4, 1.6, -32), 0.6, 0.8]]


func _evening() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(DIR + "photo_sky.gdshader")
	sky_material.set_shader_parameter("panorama", load(HERE + "sky.jpg"))
	sky_material.set_shader_parameter("ground", Color(0.80, 0.83, 0.90))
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
	env.glow_enabled = true
	env.glow_intensity = 0.15
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	_lighten(env, 0.9)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_film(LOW_SUN, {"saturation": 0.95})
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(LOW_SUN * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_normal_bias = 2.0
	sun.shadow_bias = 0.12
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if light_picture else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_max_distance = 36.0 if light_picture else 60.0
	# Snow throws the light back up under everything.
	var bounce := DirectionalLight3D.new()
	bounce.name = "Bounce"
	add_child(bounce)
	bounce.look_at_from_position(Vector3(0.3, 0.25, -0.9) * 10.0, Vector3.ZERO)
	bounce.light_color = Color(0.88, 0.94, 1.0)
	bounce.light_energy = 0.35
	bounce.light_specular = 0.2


func _hills() -> void:
	# The hills, all the way round.
	const FAR := 400.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 65:
		var turn := (i / 64.0 - 0.5) * TAU
		var way := Vector3(sin(turn), 0, -cos(turn)) * FAR
		for j in 5: # even steps of angle, as in the picture
			var angle := lerpf(-0.352, 30.0, j / 4.0)
			tool.set_uv(Vector2(i / 64.0, 1.0 - j / 4.0))
			tool.add_vertex(way + Vector3.UP * (tan(deg_to_rad(angle)) * FAR + 2.0))
	for i in 64:
		for j in 4:
			var at := i * 5 + j
			for corner: int in [at, at + 5, at + 6, at, at + 6, at + 1]:
				tool.add_index(corner)
	var bay := MeshInstance3D.new()
	bay.mesh = tool.commit()
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "beach/backdrop.gdshader")
	m.set_shader_parameter("photo", load(HERE + "backdrop.webp"))
	m.render_priority = -20
	bay.material_override = m
	bay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bay)


func _snow() -> void:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "snow.gdshader")
	m.set_shader_parameter("snow_tex", load(HERE + "snow_n.jpg"))
	m.set_shader_parameter("footing_tex", load(PEOPLE + "footing.webp"))
	m.set_shader_parameter("ice_tex", load(HERE + "ice.jpg"))
	m.set_shader_parameter("sky_tex", load(HERE + "sky.jpg"))
	m.set_shader_parameter("macro_tex", _macro)
	m.set_shader_parameter("ring", outline)
	m.set_shader_parameter("ring_corners", outline.size())
	_turf.append(m)
	_plane(Vector2(820, 820), 0.0, m)


## What the plough pushed aside: steep on the ring side, lumpy, higher where it turned.
func _bank() -> void:
	const ACROSS: Array[Vector2] = [Vector2(-0.10, -0.05), Vector2(0.12, 0.34), Vector2(0.34, 0.74), Vector2(0.70, 1.0), Vector2(1.10, 0.90), Vector2(1.70, 0.50), Vector2(2.5, 0.16), Vector2(3.4, -0.05)]
	var lumps := FastNoiseLite.new()
	lumps.frequency = 0.35
	lumps.fractal_octaves = 3
	var curve := Curve2D.new()
	for corner in outline:
		curve.add_point(corner)
	curve.add_point(outline[0])
	var around := int(curve.get_baked_length() / 0.55)
	var rows: Array[PackedVector3Array] = []
	for i in around:
		var along := i * curve.get_baked_length() / around
		var here := curve.sample_baked(along)
		var way := (curve.sample_baked(fposmod(along + 1.5, curve.get_baked_length())) - curve.sample_baked(fposmod(along - 1.5, curve.get_baked_length()))).normalized()
		var out := Vector2(way.y, -way.x)
		if out.dot(here) < 0.0:
			out = -out
		var high := 0.62 + lumps.get_noise_2d(here.x * 0.25, here.y * 0.25) * 0.5
		var row := PackedVector3Array()
		for step in ACROSS:
			var rough := lumps.get_noise_3d(here.x * 1.7, step.x * 4.0, here.y * 1.7)
			var at := here + out * (step.x + rough * 0.30 * step.y)
			row.append(Vector3(at.x, step.y * high * (1.0 + rough * 0.7), at.y))
		rows.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in around + 1:
		for j in ACROSS.size():
			tool.set_uv(Vector2(i * 0.55, ACROSS[j].x + ACROSS[j].y))
			tool.set_color(Color(clampf(ACROSS[j].y + 0.4, 0.0, 1.0), 0, 0))
			tool.add_vertex(rows[i % around][j])
	for i in around:
		for j in ACROSS.size() - 1:
			var at := i * ACROSS.size() + j
			var next := at + ACROSS.size()
			for corner: int in [at, next + 1, next, at, at + 1, next + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	tool.generate_tangents()
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "bank.gdshader")
	m.set_shader_parameter("snow_tex", load(HERE + "snow_n.jpg"))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## The wood that comes down to the shore, close enough to need trees of its own.
func _firs() -> void:
	var spots: Array = []
	var picks: Array[Color] = []
	for i in 150:
		var turn := deg_to_rad(_rng.randf_range(4.0, 66.0))
		var far := _rng.randf_range(250.0, 320.0) + 40.0 * absf(turn - 0.6)
		var high := _rng.randf_range(13.0, 25.0) * (1.0 - 0.45 * absf(turn - 0.61) / 0.55)
		spots.append(Transform3D(Basis.from_scale(Vector3(high * 0.40, high, high * 0.4)), Vector3(sin(turn) * far, 0.4, -cos(turn) * far)))
	spots.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.length() > b.origin.length())
	for i in spots.size():
		picks.append(Color(_rng.randi() % 4, _rng.randi() % 2, _rng.randf_range(0.8, 1.1)))
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "fir.gdshader")
	m.set_shader_parameter("firs", load(HERE + "firs.webp"))
	m.render_priority = -10
	_scatter(_card(), spots, m, picks).custom_aabb = AABB(Vector3(0, -1, -340), Vector3(340, 40, 340))


func _timber() -> void:
	var timber: Node3D = (load(HERE + "timber.glb") as PackedScene).instantiate()
	add_child(timber)
	for node: MeshInstance3D in timber.find_children("*", "MeshInstance3D"):
		for s in node.mesh.get_surface_count():
			var what := node.mesh.surface_get_material(s).resource_name
			var m := StandardMaterial3D.new()
			m.albedo_color = PAINT[what]
			if what in ["Timber", "Log"]:
				m.albedo_texture = load(HERE + "timber.jpg")
			elif what == "Straw":
				m.albedo_texture = load("res://race/art/straw.jpg")
			else:
				m.albedo_color = PAINT[what] * 0.58
			m.roughness = 0.9
			m.metallic_specular = 0.2
			if what.begins_with("Canvas"):
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.backlight_enabled = true
				m.backlight = Color(0.42, 0.41, 0.38)
			node.set_surface_override_material(s, m)


func _banners() -> void:
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(0.85, 4.8)
	cloth.subdivide_depth = 10
	cloth.center_offset = Vector3(0.45, -2.4, 0)
	var spots: Array = []
	var picks: Array[Color] = []
	for i in 9:
		spots.append(Transform3D(Basis(Vector3.UP, 0.15), Vector3(-31 + i * 7.75, 8.3, -39.8)))
		picks.append(DYES[[0, 1, 0, 2, 1, 0, 1, 2, 0][i]])
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "banner.gdshader")
	_scatter(cloth, spots, m, picks).custom_aabb = AABB(Vector3(-34, 0, -42), Vector3(68, 10, 4))


func _people_everywhere() -> void:
	var spots: Array = []
	var picks: Array[Color] = []
	for steps: Array in [[-20.8, -1.4, 5], [1.4, 17.3, 4]]:
		for row in range(steps[2], 0, -1):
			_fill(steps[0], steps[1], 0.93, func(along: float) -> void:
				spots.append(_stood(Vector3(along, 0.57 + row * 0.42, 31.18 + row * 0.84), PI))
				picks.append(_person(0, 19, 1.0)))
	_front_row(Vector3(0, 0.57, 31.18), PI, [[-20.8, -1.4], [1.4, 17.3]], LIT, spots, picks, {"light": Vector3(0.92, 0.94, 0.99), "rim": Vector3(0.45, 0.41, 0.35)})
	# On their feet along the bank, outside the pavilions and wandering about on the ice.
	spots = []
	picks = []
	for i in 46:
		spots.append(_stood(Vector3(_rng.randf_range(-28, 9), 0.05, _rng.randf_range(-35.0, -32.9)), _rng.randf_range(-1.2, 1.2)))
		picks.append(_person(19, 10, 1.0))
	for i in 34:
		var turn := _rng.randf() * TAU
		var far := _rng.randf_range(1.22, 1.6)
		var at := Vector3(cos(turn) * 45.0 * far, 0, sin(turn) * 28.5 * far)
		if absf(at.x) > 25.0:
			spots.append(_stood(at, _rng.randf() * TAU))
			picks.append(_person(19, 10, 1.0))
	var seats: Array = []
	var guests: Array[Color] = []
	for part: Array in [[0.60, 0.72], [0.76, 0.90], [0.31, 0.44], [0.05, 0.13]]:
		var turn: float = part[0]
		while turn < part[1]:
			var a := turn * TAU
			var here := Vector2(47.9 * pow(absf(cos(a)), 0.8) * signf(cos(a)), 30.9 * pow(absf(sin(a)), 0.8) * signf(sin(a)))
			if not (here.y > 28.0 and absf(here.x) < 22.0) and _rng.randf() < 0.62:
				seats.append(_stood(Vector3(here.x, 0.12, here.y) * _rng.randf_range(1.0, 1.02), atan2(-here.x, -here.y) + _rng.randf_range(-0.4, 0.4)))
				guests.append(_guest(true))
			turn += _rng.randf_range(0.0022, 0.0045)
	_with_figures(seats, guests, LIT, spots, picks, PICTURES)
