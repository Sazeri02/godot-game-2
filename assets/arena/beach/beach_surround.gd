@tool
class_name BeachSurround
extends LivingSurround
## The sands at low water, an hour before the sun goes: a long strip between two groynes, the sea running up one side of
## it and a rope along the other. Nothing here is baked but the people; the light is the sun's own.
## Visual only: the level owns collision.

const HERE := DIR + "beach/"
## The sun in the photograph stands lower than this; a little height keeps shadows a rideable length.
const LOW_SUN := Vector3(-0.2690, 0.1650, -0.9489)
const LIT := {"sun": Vector3(0.75, 0.50, 0.30), "sky": Vector3(0.52, 0.56, 0.64), "ground": Vector3(0.40, 0.33, 0.25), "to_sun": LOW_SUN}
const PICTURES := {"light": Vector3(1.05, 0.95, 0.84), "rim": Vector3(0.42, 0.27, 0.14)}
## Model, where, which way, how deep it has settled.
const BOATS := [["rx", Vector3(-27.5, -0.05, 25.6), 0.42, 0.0], ["smallboat", Vector3(14.5, -0.12, 24.8), 2.75, 0.10], ["dinghy", Vector3(-15.0, -0.10, 21.4), -0.5, -0.07],
	["drift", Vector3(-44.0, -0.03, 22.4), 0.3, 0.0], ["drift", Vector3(63.2, -0.05, 6.0), 2.1, 0.0], ["pot", Vector3(-17.7, 0, 22.7), 0.4, 0.0], ["pot", Vector3(-18.5, 0, 22.4), 1.5, 0.0], ["pot", Vector3(-18.1, 0.38, 22.55), 0.1, 0.0]]
const PAINT := {"Weed": Color(0.40, 0.37, 0.30), "Drift": Color(0.86, 0.80, 0.72), "Rope": Color(0.62, 0.50, 0.33), "Withy": Color(0.34, 0.27, 0.21), "HutBlue": Color(0.40, 0.52, 0.58),
	"HutOchre": Color(0.80, 0.66, 0.42), "HutWhite": Color(1.05, 1.03, 0.95), "HutRed": Color(0.46, 0.21, 0.17), "HutGrey": Color(0.70, 0.74, 0.72), "Roof": Color(0.30, 0.30, 0.31),
	"Trim": Color(1.10, 1.08, 1.0), "Float": Color(1.30, 0.42, 0.14)}

var _lumps := FastNoiseLite.new()


func _ready() -> void:
	_rng.seed = 33
	FenceKit.small_planters = false
	_lumps.seed = 4
	_lumps.frequency = 0.045
	_lumps.fractal_octaves = 3
	_make_macro()
	_evening()
	_strand()
	_dunes()
	_timber_and_boats()
	_near = NearGuests.new()
	_near.most = 8 if light_picture else 18 # the sea has taken some of what there is to spend
	add_child(_near)
	_people_everywhere()
	if not Engine.is_editor_hint():
		_tread.call_deferred()


func _exit_tree() -> void:
	FenceKit.small_planters = true


## Where people are, for the sound: [place, share of the crowd, how near the ring].
func crowd_places() -> Array:
	return [[Vector3(-30, 1.6, 19), 0.7, 0.8], [Vector3(-6, 1.6, 19), 0.7, 0.8], [Vector3(20, 1.6, 19), 0.7, 0.8], [Vector3(42, 1.6, 19), 0.6, 0.8]]


func _evening() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(DIR + "photo_sky.gdshader")
	sky_material.set_shader_parameter("panorama", load(HERE + "sky.jpg"))
	sky_material.set_shader_parameter("ground", Color(0.40, 0.34, 0.27))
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
	env.glow_intensity = 0.2
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	_lighten(env, 0.9)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_film(LOW_SUN, {"saturation": 0.92})
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(LOW_SUN * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.74, 0.48)
	sun.light_energy = 4.0
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_normal_bias = 2.0
	sun.shadow_bias = 0.12
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if light_picture else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_max_distance = 36.0 if light_picture else 60.0
	# Pale sky over the land, so that a horse against the light keeps its shape.
	var bounce := DirectionalLight3D.new()
	bounce.name = "Bounce"
	add_child(bounce)
	bounce.look_at_from_position(Vector3(0.35, 0.6, 0.8) * 10.0, Vector3.ZERO)
	bounce.light_color = Color(0.86, 0.90, 1.0)
	bounce.light_energy = 0.7
	bounce.light_specular = 0.2


func _strand() -> void:
	var strand := _sea("strand.gdshader")
	strand.set_shader_parameter("sand_tex", load(HERE + "ribs.jpg"))
	strand.set_shader_parameter("ribs_tex", load(HERE + "ribs_n.jpg"))
	strand.set_shader_parameter("footing_tex", load(PEOPLE + "footing.webp"))
	strand.set_shader_parameter("macro_tex", _macro)
	_turf.append(strand)
	_plane(Vector2(820, 820), 0.0, strand)
	var surf := PlaneMesh.new()
	surf.size = Vector2(330, 82)
	surf.subdivide_width = 44 if light_picture else 84
	surf.subdivide_depth = 62 if light_picture else 116
	var waves := MeshInstance3D.new()
	waves.mesh = surf
	waves.material_override = _sea("breakers.gdshader")
	waves.position = Vector3(0, 0.0, -60)
	waves.custom_aabb = AABB(Vector3(-165, -1, -41), Vector3(330, 4, 82))
	waves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(waves)
	# The bay itself, all the way round.
	const FAR := 400.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 65:
		var turn := (i / 64.0 - 0.5) * TAU
		var way := Vector3(sin(turn), 0, -cos(turn)) * FAR
		for j in 5: # even steps of angle, as in the picture
			var angle := lerpf(-0.343, 24.0, j / 4.0)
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
	m.shader = load(HERE + "backdrop.gdshader")
	m.set_shader_parameter("photo", load(HERE + "backdrop.webp"))
	m.render_priority = -20
	bay.material_override = m
	bay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bay)


func _sea(which: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + which)
	m.set_shader_parameter("foam_tex", load(HERE + "foam.jpg"))
	m.set_shader_parameter("ripple_tex", load(HERE + "ripple.jpg"))
	m.set_shader_parameter("sky_tex", load(HERE + "sky.jpg"))
	return m


## Low dunes along the land side and past the groynes.
func _height(x: float, z: float) -> float:
	var back := z - 21.5 - _lumps.get_noise_2d(x * 0.6, 40.0) * 5.0
	var ends := maxf(absf(x) - 66.0, 0.0) * 0.35
	var rise := smoothstep(0.0, 17.0, back + ends) * (3.4 + _lumps.get_noise_2d(x * 0.5, z * 0.7) * 2.6)
	return rise + smoothstep(2.0, 9.0, back) * _lumps.get_noise_2d(x * 2.2, z * 2.2) * 0.9 - 0.04


func _dunes() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const WIDE := 90
	const DEEP := 20
	for i in WIDE + 1:
		for j in DEEP + 1:
			var x := lerpf(-170.0, 170.0, i / float(WIDE))
			var z := 17.5 + pow(j / float(DEEP), 1.5) * 62.0
			var side := Vector3(0.5, _height(x + 0.5, z) - _height(x, z), 0)
			var back := Vector3(0, _height(x, z + 0.5) - _height(x, z), 0.5)
			tool.set_normal(back.cross(side).normalized())
			tool.add_vertex(Vector3(x, _height(x, z), z))
	for i in WIDE:
		for j in DEEP:
			var at := i * (DEEP + 1) + j
			for corner: int in [at, at + DEEP + 1, at + DEEP + 2, at, at + DEEP + 2, at + 1]:
				tool.add_index(corner)
	var sand := ShaderMaterial.new()
	sand.shader = load(HERE + "dune.gdshader")
	sand.set_shader_parameter("sand_tex", load(HERE + "ribs.jpg"))
	sand.set_shader_parameter("ribs_tex", load(HERE + "ribs_n.jpg"))
	sand.set_shader_parameter("macro_tex", _macro)
	var dunes := MeshInstance3D.new()
	dunes.mesh = tool.commit()
	dunes.material_override = sand
	dunes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dunes)

	var tuft := SurfaceTool.new()
	tuft.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn: float in [0.0, PI / 2.0]:
		var side := Vector3(cos(turn), 0, sin(turn)) * 0.62
		for corner: Array in [[-1, 0], [-1, 1], [1, 1], [-1, 0], [1, 1], [1, 0]]:
			tuft.set_uv(Vector2(corner[0] * 0.5 + 0.5, 1.0 - corner[1]))
			tuft.add_vertex(side * corner[0] + Vector3.UP * (corner[1] * 0.95 - 0.06))
	var spots: Array = []
	var wanted := 800 if light_picture else 1500
	while spots.size() < wanted:
		var x := _rng.randf_range(-120.0, 120.0)
		var z := 21.0 + pow(_rng.randf(), 1.4) * 34.0
		var high := _height(x, z)
		if high < 0.35 or _lumps.get_noise_2d(x * 3.0, z * 3.0 + 90.0) + smoothstep(0.3, 3.0, high) * 0.55 < _rng.randf_range(0.05, 0.42):
			continue
		if x > 27.0 and x < 52.0 and z < 27.5: # the bathing huts
			continue
		var size := _rng.randf_range(0.65, 1.25)
		spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size * _rng.randf_range(0.85, 1.2), size)), Vector3(x, high, z)))
	spots.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.z > b.origin.z)
	var grass := ShaderMaterial.new()
	grass.shader = load(HERE + "marram.gdshader")
	grass.set_shader_parameter("tufts", load(HERE + "marram.webp"))
	_scatter(tuft.commit(), spots, grass)


func _timber_and_boats() -> void:
	var timber: Node3D = (load(HERE + "timber.glb") as PackedScene).instantiate()
	add_child(timber)
	for node: MeshInstance3D in timber.find_children("*", "MeshInstance3D"):
		if node.name in ["Huts", "Groynes", "Withies"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if node.name == "Rope":
			node.lod_bias = 0.35
			if light_picture:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if node.name == "Groynes" and light_picture:
			node.lod_bias = 0.3
		for s in node.mesh.get_surface_count():
			var m := StandardMaterial3D.new()
			m.albedo_texture = load(HERE + "timber.jpg")
			m.albedo_color = PAINT[node.mesh.surface_get_material(s).resource_name]
			m.roughness = 0.9
			m.metallic_specular = 0.2
			node.set_surface_override_material(s, m)
	for boat: Array in BOATS:
		var node: Node3D = (load(HERE + boat[0] + ".glb") as PackedScene).instantiate()
		node.position = boat[1]
		node.rotation = Vector3(0, boat[2], boat[3])
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D"):
			part.lod_bias = 0.25 if boat[0] == "pot" or light_picture else 0.45
			if boat[0] == "pot" or light_picture:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _people_everywhere() -> void:
	# Along the rope in knots, thicker by the boats, and sitting about on the face of the dune.
	var spots: Array = []
	var picks: Array[Color] = []
	var sitting: Array[Vector3] = []
	for i in 420:
		var x := _rng.randf_range(-62, 62)
		var z := _rng.randf_range(23.0, 33.0)
		var high := _height(x, z)
		var knot := _lumps.get_noise_2d(x * 1.6, 700.0) + 0.12
		if high < 0.5 or high > 3.4 or knot < _rng.randf_range(-0.15, 0.35) or (x > 27.0 and x < 53.0) or absf(x + 27.5) < 4.5 or absf(x - 14.5) < 4.0:
			continue
		sitting.append(Vector3(x, high, z))
	sitting.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	for at in sitting:
		spots.append(_stood(at - Vector3.UP * 0.42, PI + _rng.randf_range(-0.3, 0.3)))
		picks.append(_person(0, 19, 1.0))
	var seats: Array = []
	var guests: Array[Color] = []
	for deep: int in [2, 1, 0]:
		_fill(-54.0, 54.0, [0.62, 0.42, 0.24][deep], func(x: float) -> void:
			if _lumps.get_noise_2d(x * 1.1, 300.0) < -0.16:
				return
			var at := _stood(Vector3(x, 0, 17.15 + deep * 0.85 + _rng.randf() * 0.35), PI + _rng.randf_range(-0.35, 0.35))
			if deep == 0:
				seats.append(at)
				guests.append(_guest(true))
			else:
				spots.append(at)
				picks.append(_person(19, 10, 1.0)))
	_with_figures(seats, guests, LIT, spots, picks, PICTURES)
