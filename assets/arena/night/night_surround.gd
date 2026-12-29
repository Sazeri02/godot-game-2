@tool
class_name NightSurround
extends ArenaSurround
## The floodlit city stadium round the same 80 x 60 m ring, on sand. Visual only: the level owns collision.
## The stadium's own light is baked into its vertices; the horse, fences and sand are lit live to match.

const NIGHT := DIR + "night/"
## The bowl: a rounded rectangle, measured outward from its front wall. The model was built from the same numbers.
const CORNER := Vector2(36, 26)
const RADIUS := 7.0
const SEAT_ROWS := 12

var _cheer_boards: Array[ShaderMaterial] = []


func _ready() -> void:
	_rng.seed = 23
	_make_macro()
	_night_light()
	_stadium()
	_sand()
	_bowl_crowd()
	_ringside()
	_flares()
	_beams()


func set_crowd(clapping: float, cheering: float) -> void:
	super(clapping, cheering)
	for material in _cheer_boards:
		material.set_shader_parameter("cheer", smoothstep(0.15, 0.5, cheering))


func _night_light() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(NIGHT + "night_sky.gdshader")
	sky_material.set_shader_parameter("skyline", load(NIGHT + "skyline.webp"))
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.52
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 3.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.12, 0.17)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.96
	_lighten(env, 0.94)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_film(Vector3.ZERO, {"shade_tint": Vector3(0.93, 0.99, 1.10), "light_tint": Vector3(1.015, 1.0, 0.985), "contrast": 0.12, "saturation": 0.92, "vignette": 0.22})
	# Lamps on every side: two strong enough to throw a shadow, two that shape the far side of the horse.
	_lamp("Key", Vector3(-0.50, 0.70, 0.52), 1.08, Color(0.95, 0.97, 1.0), true)
	_lamp("Cross", Vector3(0.62, 0.62, -0.48), 0.60, Color(0.93, 0.96, 1.0), true)
	_lamp("Rim", Vector3(-0.60, 0.42, -0.68), 0.50, Color(0.86, 0.92, 1.0), false)
	_lamp("Warm", Vector3(0.72, 0.30, 0.62), 0.28, Color(1.0, 0.84, 0.66), false)


func _lamp(title: String, from: Vector3, energy: float, colour: Color, shadow: bool) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.name = title
	add_child(lamp)
	lamp.look_at_from_position(from * 10.0, Vector3.ZERO)
	lamp.light_energy = energy
	lamp.light_color = colour
	lamp.shadow_enabled = shadow and not (light_picture and title != "Key")
	lamp.shadow_blur = 1.6
	lamp.shadow_normal_bias = 2.0
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 34.0


func _stadium() -> void:
	var baked := ShaderMaterial.new()
	baked.shader = load(NIGHT + "stadium.gdshader")
	var boards := ShaderMaterial.new()
	boards.shader = load(NIGHT + "led.gdshader")
	boards.set_shader_parameter("names", load(NIGHT + "ribbon.webp"))
	_cheer_boards.append(boards)
	var lamps := _glowing(Color(5.0, 5.3, 5.8))
	var screen := _glowing(Color(1.15, 1.15, 1.15))
	screen.albedo_texture = load(NIGHT + "screen.webp")
	# The two screens were modelled with their picture running right to left.
	screen.uv1_scale = Vector3(-1, 1, 1)
	screen.uv1_offset = Vector3(1, 0, 0)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(0.10, 0.13, 0.20, 0.22)
	var looks := {"Baked": baked, "Ribbon": boards, "LampFace": lamps, "Screen": screen, "GlassN": glass}
	for node: MeshInstance3D in $Stadium.find_children("*", "MeshInstance3D"):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in node.mesh.get_surface_count():
			node.set_surface_override_material(s, looks[node.mesh.surface_get_material(s).resource_name])


func _glowing(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	return m


func _sand() -> void:
	var ring := ShaderMaterial.new()
	ring.shader = load(NIGHT + "sand.gdshader")
	ring.set_shader_parameter("albedo_tex", load(DIR + "sand_color.jpg"))
	ring.set_shader_parameter("normal_tex", load(DIR + "sand_normal.jpg"))
	ring.set_shader_parameter("wear_tex", load(DIR + "ring_wear.jpg"))
	ring.set_shader_parameter("macro_tex", _macro)
	_cheer_boards.append(ring)
	_plane(Vector2(80, 60), 0.0, ring)
	var outside: ShaderMaterial = ring.duplicate()
	outside.set_shader_parameter("ring", 0.0)
	outside.set_shader_parameter("tint", Color(0.30, 0.29, 0.30))
	_plane(Vector2(260, 220), -0.06, outside)


## A place in the bowl: segment along it (whole numbers match the model), metres out from the front wall, height.
func _bowl(at: float, out: float, up: float) -> Vector3:
	at = fposmod(at, 164.0)
	var reach := RADIUS + out
	for part: Array in [[36, Vector2(-1, -1), Vector2(1, 0)], [10, Vector2(1, -1), Vector2.ZERO], [26, Vector2(1, -1), Vector2(0, 1)], [10, Vector2(1, 1), Vector2.ZERO], [36, Vector2(1, 1), Vector2(-1, 0)], [10, Vector2(-1, 1), Vector2.ZERO], [26, Vector2(-1, 1), Vector2(0, -1)], [10, Vector2(-1, -1), Vector2.ZERO]]:
		if at > part[0]:
			at -= part[0]
			continue
		var along: Vector2 = part[2]
		var corner: Vector2 = CORNER * part[1]
		var place: Vector2
		if along == Vector2.ZERO:
			# Corners start on the outward side of the straight before them and turn clockwise seen from above.
			var first := {Vector2(1, -1): -PI / 2, Vector2(1, 1): 0.0, Vector2(-1, 1): PI / 2, Vector2(-1, -1): PI}
			place = corner + Vector2.from_angle(first[part[1]] + at / 10.0 * PI / 2) * reach
		else:
			place = corner + along * at * 2.0 + Vector2(along.y, -along.x) * reach
		return Vector3(place.x, up, place.y)
	return Vector3.ZERO


func _bowl_crowd() -> void:
	const CARD := Vector2(1.142, 1.72)
	# One batch a side, so the sides behind the camera cost nothing.
	for side: Array in [[-5.0, 41.0], [41.0, 77.0], [77.0, 123.0], [123.0, 159.0]]:
		var spots: Array = []
		var picks: Array[Color] = []
		# Back row first, so nearer people are drawn over the ones behind.
		for row in range(SEAT_ROWS - 1, -1, -1):
			var at: float = side[0]
			while at < side[1]:
				var out := 0.42 + 0.9 * row
				var step := 0.57 / _bowl(at, out, 0).distance_to(_bowl(at + 0.2, out, 0)) * 0.2
				at += step
				var segment := posmod(floori(at), 164)
				if segment % 13 == 6 or (segment >= 138 and segment <= 143) or _rng.randf() > crowd_fill:
					continue
				var size := _rng.randf_range(0.93, 1.06)
				var here := _bowl(at + _rng.randf_range(-0.04, 0.04), out, 0.93 + 0.42 * row)
				spots.append(Transform3D(Basis.from_scale(Vector3(CARD.x, CARD.y, CARD.x) * size), here))
				picks.append(Color(_rng.randi() % 18, _rng.randf(), _rng.randf_range(0.75, 1.2) * lerpf(1.25, 0.55, row / 11.0), _rng.randi() % 2))
		_people(spots, picks, Vector3(0.62, 0.66, 0.78), 1.0)


## Grooms, stewards and photographers behind the boards, and guests in the glass gallery.
func _ringside() -> void:
	const CARD := Vector2(1.328, 2.0)
	var add := func(count: int, from: float, to: float, out: Vector2, up: float, light: Vector3) -> void:
		var spots: Array = []
		var picks: Array[Color] = []
		for i in count:
			var here := _bowl(_rng.randf_range(from, to), _rng.randf_range(out.x, out.y), up)
			spots.append(Transform3D(Basis.from_scale(Vector3(CARD.x, CARD.y, CARD.x) * _rng.randf_range(0.93, 1.04)), here))
			picks.append(Color(18 + _rng.randi() % 12, _rng.randf(), _rng.randf_range(0.85, 1.1), 0))
		_people(spots, picks, light, 1.0)
	add.call(75, 1.0, 35.0, Vector2(13.9, 15.6), 5.9, Vector3(0.62, 0.44, 0.27))
	add.call(16, 2.0, 34.0, Vector2(-1.9, -1.0), 0.0, Vector3(0.60, 0.64, 0.72))
	add.call(16, 84.0, 116.0, Vector2(-1.9, -1.0), 0.0, Vector3(0.60, 0.64, 0.72))
	# The guard rail in front of the tunnel stays clear.
	add.call(10, 126.0, 137.0, Vector2(-1.9, -1.0), 0.0, Vector3(0.60, 0.64, 0.72))


func _flares() -> void:
	var spots: Array = []
	var custom: Array[Color] = []
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			spots.append(Transform3D(Basis(), Vector3(x * 54.8, 29.4, z * 44.9)))
			custom.append(Color(22.0, 0.75, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		for i in 30:
			spots.append(Transform3D(Basis(), Vector3(-37.7 + 2.6 * i, 15.25, side * 33.9)))
			custom.append(Color(4.6, 0.42, 0.0, 0.0))
	# Telephones and cameras going off in the stands.
	for i in 150:
		var row := _rng.randi() % SEAT_ROWS
		spots.append(Transform3D(Basis(), _bowl(_rng.randf_range(0, 164), 0.3 + 0.9 * row, 2.0 + 0.42 * row)))
		custom.append(Color(1.1, 1.6, _rng.randf_range(0.5, 1.1), _rng.randf()))
	var material := ShaderMaterial.new()
	material.shader = load(NIGHT + "flare.gdshader")
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	material.render_priority = 5
	_scatter(card, spots, material, custom).custom_aabb = AABB(Vector3(-70, -1, -70), Vector3(140, 50, 140))


## Air lit by the corner masts.
func _beams() -> void:
	var material := ShaderMaterial.new()
	material.shader = load(NIGHT + "beam.gdshader")
	material.render_priority = 4
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for aim: Vector3 in [Vector3(x * 26, 0, z * 4), Vector3(x * 4, 0, z * 12), Vector3(x * 12, 0, -z * 12)]:
				var from := Vector3(x * 54.8, 29.4, z * 44.9)
				var card := MeshInstance3D.new()
				card.mesh = _card()
				card.material_override = material
				card.set_instance_shader_parameter("aim", aim - from)
				card.position = from
				card.custom_aabb = AABB(Vector3(-80, -32, -80), Vector3(160, 40, 160))
				card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(card)
