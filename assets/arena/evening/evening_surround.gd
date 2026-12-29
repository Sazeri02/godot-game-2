@tool
class_name EveningSurround
extends ArenaSurround
## The old stable court at Cobbold Park in the last hour of sun, round a small 50 x 36 m sand ring.
## Visual only: the level owns collision. The light on every wall was worked out offline for EVENING_SUN.

const HERE := DIR + "evening/"
const EVENING_SUN := Vector3(-0.5346, 0.4540, 0.7128)
const RING := Vector2(50, 36)
const PENNANTS: Array[Color] = [Color(0.03, 0.10, 0.07), Color(0.72, 0.66, 0.52), Color(0.42, 0.05, 0.04), Color(0.60, 0.36, 0.06)]
## Light on the front rows: the west stand's roof keeps the sun off, and the south stand has it behind.
const UNDER_ROOF := {"sun": Vector3(0.06, 0.05, 0.04), "sky": Vector3(0.62, 0.56, 0.52), "ground": Vector3(0.50, 0.38, 0.26)}
const BACK_LIT := {"sky": Vector3(0.66, 0.64, 0.68), "ground": Vector3(0.50, 0.40, 0.29)}
## Pictures on the plant sheet.
enum Leaf { BOX, LAUREL, MAPLE, LIME, CLIMBER, HAZEL, TRAILING, PLUME, VERONICA, HYDRANGEA, ROSE, DAISY, DELPHINIUM, PEONY, ANEMONE, IVY }

var _watching: Array[ShaderMaterial] = []
var _now := 0.0
var _hush := 0.0
var _deck: Array[int] = []
var _dealt := [-1, -1, -1]
var _last := 0
var _life: YardLife
var _near: NearGuests
var _horse: Node3D
var _round: Node
var _clock: Label3D
var _faults: Label3D

var _birds: ShaderMaterial
var _riders: MultiMesh
var _leaves: Array = []
var _leaf_picks: Array[Color] = []
var _leaf_colours: Array[Color] = []
var _solid := {}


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
	_bunting()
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
	if Engine.is_editor_hint():
		return
	_now += delta
	_find_ride()
	var near := 0.0
	var where := Vector2.ZERO
	if is_instance_valid(_horse):
		where = Vector2(_horse.global_position.x, _horse.global_position.z)
		near = float(_horse.get("strides_to_takeoff") < 4.0)
	_hush = move_toward(_hush, near, delta * (2.2 if near > _hush else 1.1))
	for material in _watching:
		material.set_shader_parameter("now", _now)
		material.set_shader_parameter("horse", where)
		material.set_shader_parameter("hush", _hush)
	if _round and _clock:
		_clock.text = "%.1f" % _round.time
		_faults.text = str(_round.total_faults())
	_walk_on()
	_life.walk_on(_now)


func _find_ride() -> void:
	if not is_instance_valid(_horse):
		_horse = get_tree().get_first_node_in_group(&"player_horse") as Node3D
		if _horse:
			_horse.connect(&"jump_finished", _on_jump)
			_horse.connect(&"rail_knocked", func(_fence: Node3D) -> void: _wave(_horse.global_position, 1, 0.9))
			_horse.connect(&"refused", func(_fence: Node3D, _why: StringName) -> void: _wave(_horse.global_position, 1, 0.7))
	if not is_instance_valid(_round):
		_round = get_tree().get_first_node_in_group(&"round_state")
		if _round:
			_round.connect(&"round_finished", _on_finished)


func _on_jump(jump: Dictionary) -> void:
	if jump.get("rail_down", false):
		return
	var perfect: bool = jump.get("quality", &"") == &"perfect"
	_wave(_horse.global_position, 0, 1.0 if perfect else 0.55)


func _on_finished(result: Dictionary) -> void:
	if result.get("eliminated", false):
		_wave(_horse.global_position, 0, 0.4)
	elif result.get("clear", false):
		_wave(_horse.global_position, 2, 1.0)
		_birds.set_shader_parameter("since", _now)
	else:
		_wave(_horse.global_position, 0, 1.0)


## Something happened at `at`: those nearest answer first. 0 claps, 1 groans, 2 is everybody up.
func _wave(at: Vector3, kind: int, strength: float) -> void:
	for material in _watching:
		material.set_shader_parameter("before", material.get_shader_parameter("event"))
		material.set_shader_parameter("event", Vector4(at.x, at.z, _now, kind + clampf(strength, 0.0, 0.99)))


## The crowd here answers each fence by itself; ArenaLife's even mood only lifts the background.
func set_crowd(clapping: float, _cheering: float) -> void:
	for material in _watching:
		material.set_shader_parameter("murmur", minf(clapping, 0.25))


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
	env.fog_light_color = Color(0.80, 0.70, 0.58)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.0
	_lighten(env, 0.96)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_film(EVENING_SUN, {"saturation": 0.95, "contrast": 0.10, "sharpen": 0.18, "vignette": 0.14, "shade_tint": Vector3(0.97, 1.0, 1.05), "light_tint": Vector3(1.02, 1.0, 0.96)})
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(EVENING_SUN * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.83, 0.62)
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
	bounce.light_color = Color(1.0, 0.86, 0.72)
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
					m.set_shader_parameter("albedo", Color.WHITE)
					m.set_shader_parameter("albedo_tex", load(HERE + pictures[from.resource_name] + ".jpg"))
				elif from.resource_name == "Sponsors":
					m.set_shader_parameter("albedo", Color.WHITE)
					m.set_shader_parameter("albedo_tex", load(DIR + "structures_sponsors.jpg"))
					m.set_shader_parameter("least", Vector3(0.75, 0.72, 0.68))
				elif from.resource_name in ["Bulb", "LitPane"]:
					m.set_shader_parameter("glow", Color(1.0, 0.70, 0.36) * (3.2 if from.resource_name == "Bulb" else 0.95))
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
		spots, picks, {"light": Vector3(0.62, 0.60, 0.62), "roofed": 0.25, "rim": Vector3(1.5, 0.95, 0.50)})


## The row nearest the ring, which also has figures. `from` is one seat, the blocks run along x or z; the rows behind are
## in `spots` and `picks` already.
func _front_row(from: Vector3, facing: float, blocks: Array, light: Dictionary, spots: Array, picks: Array[Color], look: Dictionary) -> void:
	var seats: Array = []
	var guests: Array[Color] = []
	for block: Array in blocks:
		_fill(block[0], block[1], 0.86, func(along: float) -> void:
			seats.append(_stood(from + (Vector3(0, 0, along) if from.x != 0.0 else Vector3(along, 0, 0)), facing + _rng.randf_range(-0.12, 0.12)))
			guests.append(_guest(false)))
	_with_figures(seats, guests, light, spots, picks, look)


## Draws `spots` as pictures and, in front of them, `seats` as pictures or figures, whichever is near enough.
func _with_figures(seats: Array, guests: Array[Color], light: Dictionary, spots: Array, picks: Array[Color], look: Dictionary) -> void:
	var first := spots.size()
	for i in seats.size():
		spots.append(seats[i])
		picks.append(NearGuests.picture(guests[i]))
	var pictures := _people_live(spots, picks, look)
	_watching.append(_near.add(seats, guests, pictures, first, light))


## Dealt like cards, so that the same face does not turn up twice within a few seats.
func _guest(stands: bool) -> Color:
	var who := -1
	while who < 0:
		if _deck.is_empty():
			for i in Guests.KINDS:
				_deck.insert(_rng.randi_range(0, i), i)
			for i in 3: # whoever was dealt last does not come first
				if _deck.back() in _dealt:
					_deck.push_front(_deck.pop_back())
		who = _deck.pop_back()
		if who == Guests.ON_FOOT and not stands:
			who = -1
	_dealt = [who, _dealt[0], _dealt[1]]
	return Color(who, _rng.randf(), _rng.randf_range(0.9, 1.08), float(stands))


## People come in twos and fours and leave gaps between.
func _fill(from: float, to: float, full: float, put: Callable) -> void:
	var at := from + 0.3
	while at < to:
		var together := _rng.randi_range(1, 5)
		if _rng.randf() < full:
			for i in together:
				if at < to:
					put.call(at + _rng.randf_range(-0.05, 0.05))
				at += 0.60
			at += 0.12
		else:
			at += 0.60 * _rng.randi_range(1, 2)


## `facing` turns the instance's +Z, the way this person looks when nothing is happening.
func _stood(at: Vector3, facing: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, facing).scaled(Vector3.ONE * _rng.randf_range(0.95, 1.06)), at)


func _person(first: int, kinds: int, bright: float) -> Color:
	_last = (_last + _rng.randi_range(1, kinds - 1)) % kinds
	return Color(first + _last, _rng.randf(), bright * _rng.randf_range(0.88, 1.1), 0)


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
	_with_figures(seats[true], guests[true], {}, spots[true], picks[true], {"light": Vector3(1.28, 1.04, 0.80)})
	_with_figures(seats[false], guests[false], UNDER_ROOF, spots[false], picks[false], {"light": Vector3(0.56, 0.54, 0.54), "roofed": 0.4})


func _people_live(spots: Array, picks: Array[Color], look: Dictionary) -> MultiMesh:
	var material := ShaderMaterial.new()
	material.shader = load(HERE + "people_live.gdshader")
	material.set_shader_parameter("sheet", load(HERE + "crowd.webp"))
	material.set_shader_parameter("dye", load(HERE + "crowd_dye.webp"))
	material.set_shader_parameter("event", Vector4(0, 0, -99, 0))
	material.set_shader_parameter("before", Vector4(0, 0, -99, 0))
	for key: String in look:
		material.set_shader_parameter(key, look[key])
	_watching.append(material)
	var node := _scatter(_card(), spots, material, picks)
	node.extra_cull_margin = 2.0
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return node.multimesh


## Three who have been round already or are still to go, walking on the cobbles under the arcade.
func _other_riders() -> void:
	var material := ShaderMaterial.new()
	material.shader = load(HERE + "rider.gdshader")
	material.set_shader_parameter("sheet", load(HERE + "riders.webp"))
	material.set_shader_parameter("light", Vector3(1.30, 1.05, 0.80))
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


## Brick troughs, stone urns, barrels and straw beside every fence, and shrubs behind the corners of the ring.
func _dress() -> void:
	for fence: Node3D in get_tree().get_nodes_in_group(&"jump_fences"):
		var place := fence.global_transform
		var number: int = fence.get("number")
		for side: float in [-1.0, 1.0]:
			_beside(place, side, 2.55 if fence.get("element") == "" else 2.5, number)
	for corner: Vector2 in [Vector2(-25.9, -18.9), Vector2(25.9, -18.9), Vector2(25.9, 18.9), Vector2(-25.9, 18.9)]:
		var place := Transform3D(Basis(), Vector3(corner.x, 0, corner.y))
		_trough(place, Vector3.ZERO, Vector3(1.5, 0.75, 1.5), "brick")
		_shrub(place, Vector3(0, 0.75, 0), Vector3(0.75, 1.3, 0.75), [Leaf.LAUREL, Leaf.BOX, Leaf.HAZEL], 16)
		_shrub(place, Vector3(0, 0.75, 0), Vector3(0.85, 0.5, 0.85), [Leaf.HYDRANGEA, Leaf.PEONY], 10, Color(0.86, 0.50, 0.58))
	# Either side of the way in.
	for z: float in [-3.1, 3.1]:
		var place := Transform3D(Basis(), Vector3(25.9, 0, z))
		_trough(place, Vector3.ZERO, Vector3(0.8, 1.15, 0.8), "stone")
		_shrub(place, Vector3(0, 1.15, 0), Vector3(0.42, 0.95, 0.42), [Leaf.BOX], 9)
		_shrub(place, Vector3(0, 1.10, 0), Vector3(0.45, 0.25, 0.45), [Leaf.ANEMONE, Leaf.ROSE], 7, Color(0.88, 0.80, 0.70))
	var material := ShaderMaterial.new()
	material.shader = load(HERE + "plant.gdshader")
	material.set_shader_parameter("sheet", load(HERE + "plants.webp"))
	var plants := _scatter(_card(), _leaves, material, _leaf_picks, _leaf_colours)
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for look: String in _solid:
		var node := MeshInstance3D.new()
		var tool: SurfaceTool = _solid[look]
		tool.generate_normals()
		node.mesh = tool.commit()
		var m := StandardMaterial3D.new()
		m.roughness = 0.9
		m.metallic_specular = 0.2
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = load(HERE + look + ".jpg")
		node.material_override = m
		add_child(node)


func _beside(place: Transform3D, side: float, x: float, number: int) -> void:
	var at := Vector3(side * (x + 0.45), 0, -0.05)
	match (number - 1) % 4:
		0:
			# A standard bay in a brick trough, hydrangeas at its foot.
			_trough(place, at, Vector3(1.05, 0.52, 0.62), "brick")
			_standard(place, at + Vector3(side * 0.12, 0.5, -0.08), 1.25, 0.46)
			_shrub(place, at + Vector3(0, 0.46, 0.0), Vector3(0.55, 0.46, 0.30), [Leaf.HYDRANGEA, Leaf.LAUREL, Leaf.HYDRANGEA], 22, Color(0.42, 0.50, 0.86))
		1:
			_urn(place, at, 0.95)
			_shrub(place, at + Vector3(0, 0.90, 0), Vector3(0.42, 0.78, 0.42), [Leaf.ROSE, Leaf.BOX, Leaf.ROSE, Leaf.MAPLE], 20, Color(0.72, 0.09, 0.12))
			_shrub(place, at + Vector3(0, 0.40, 0), Vector3(0.38, 0.58, 0.38), [Leaf.TRAILING, Leaf.IVY], 7, Color(0.9, 0.86, 0.76))
			_pot(place, at + Vector3(side * 0.48, 0, 0.22), 0.36)
			_shrub(place, at + Vector3(side * 0.48, 0.34, 0.22), Vector3(0.22, 0.48, 0.22), [Leaf.LIME, Leaf.PEONY], 9, Color(0.90, 0.72, 0.70))
		2:
			for bale: Array in [[Vector3(0, 0, 0), 0.06], [Vector3(side * 0.12, 0.42, -0.05), -0.12]]:
				_bale(place * Transform3D(Basis(Vector3.UP, bale[1]), at + bale[0]))
			_pot(place, at + Vector3(-side * 0.12, 0.83, 0), 0.30)
			_shrub(place, at + Vector3(-side * 0.12, 1.10, 0), Vector3(0.24, 0.50, 0.24), [Leaf.DAISY, Leaf.BOX, Leaf.DAISY], 10, Color(0.95, 0.92, 0.84))
			_shrub(place, at + Vector3(side * 0.30, 0, 0.40), Vector3(0.42, 0.95, 0.24), [Leaf.DELPHINIUM, Leaf.PLUME, Leaf.VERONICA], 12, Color(0.30, 0.34, 0.72))
		3:
			# Three clay pots, the big one with a clipped tree.
			_pot(place, at + Vector3(side * 0.10, 0, -0.18), 0.55)
			_standard(place, at + Vector3(side * 0.10, 0.52, -0.18), 1.30, 0.50)
			_shrub(place, at + Vector3(side * 0.10, 0.50, -0.18), Vector3(0.26, 0.30, 0.26), [Leaf.IVY, Leaf.DAISY], 8)
			_pot(place, at + Vector3(-side * 0.28, 0, 0.26), 0.36)
			_shrub(place, at + Vector3(-side * 0.28, 0.32, 0.26), Vector3(0.28, 0.55, 0.28), [Leaf.ANEMONE, Leaf.BOX, Leaf.DAISY], 14, Color(0.92, 0.58, 0.20))
			_pot(place, at + Vector3(side * 0.42, 0, 0.30), 0.32)
			_shrub(place, at + Vector3(side * 0.42, 0.28, 0.30), Vector3(0.25, 0.46, 0.25), [Leaf.PEONY, Leaf.HAZEL], 12, Color(0.86, 0.80, 0.74))


## A clipped ball on a bare stem.
func _standard(place: Transform3D, at: Vector3, stem: float, ball: float) -> void:
	_box(place * Transform3D(Basis(Vector3.UP, 0.6), at), Vector3(0.055, stem, 0.055), 0.0, "planks", Color(0.55, 0.42, 0.30))
	var middle := at + Vector3(0, stem + ball * 0.6, 0)
	for i in 26:
		var up := 1.0 - 2.0 * (i + 0.5) / 26.0
		var angle := i * 2.39996
		var out := Vector3(cos(angle) * sqrt(1.0 - up * up), up, sin(angle) * sqrt(1.0 - up * up))
		var across := out.cross(Vector3.UP).normalized()
		var size := ball * _rng.randf_range(1.0, 1.2)
		# Laid on the ball like shingles, facing outward.
		var turn := Basis(across, across.cross(out).normalized() * -1.0, out).orthonormalized()
		_leaves.append(place * Transform3D(turn.scaled_local(Vector3(size, size, size)), middle + out * ball * 0.72 - turn.y * size * 0.5))
		_leaf_picks.append(Color(Leaf.BOX, _rng.randf(), clampf(0.55 + 0.4 * up, 0.15, 1.0), 0))
		_leaf_colours.append(Color(0.9, 0.9, 0.85))


## A bush of `count` cards standing round `at`, taller in the middle.
func _shrub(place: Transform3D, at: Vector3, size: Vector3, kinds: Array, count: int, bloom := Color(0.9, 0.9, 0.85)) -> void:
	for i in count:
		var angle := i * 2.39996 + _rng.randf() * 0.5
		var out := sqrt((i + 0.5) / count)
		var kind: int = kinds[i % kinds.size()]
		var tall := size.y * _rng.randf_range(0.80, 1.1) * (1.0 - 0.25 * out)
		var wide := maxf(tall, minf(size.x, size.z) * 1.5)
		var root := at + Vector3(cos(angle) * size.x, 0, sin(angle) * size.z) * out * 0.62
		var turn := Basis(Vector3.UP, PI / 2.0 - angle) * Basis(Vector3.RIGHT, 0.05 + 0.24 * out)
		if kind == Leaf.IVY or kind == Leaf.TRAILING:
			turn = Basis(Vector3.UP, PI / 2.0 - angle) if size.z > 0.1 else Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2))
			root = at + (Vector3(cos(angle) * size.x, 0, sin(angle) * size.z) if size.z > 0.1 else Vector3((i - (count - 1) / 2.0) * size.x * 0.75, 0, 0))
		_leaves.append(place * Transform3D(turn.scaled_local(Vector3(wide, tall, wide)), root))
		_leaf_picks.append(Color(kind, _rng.randf(), 0.25 + 0.75 * out, 0))
		_leaf_colours.append(Color(bloom.r, bloom.g, bloom.b) * _rng.randf_range(0.85, 1.12))


func _tool(look: String) -> SurfaceTool:
	if look not in _solid:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_solid[look] = tool
	return _solid[look]


## Brick or stone box with a coping round the rim and earth inside.
func _trough(place: Transform3D, at: Vector3, size: Vector3, look: String) -> void:
	_box(place * Transform3D(Basis(), at), Vector3(size.x + 0.08, 0.10, size.z + 0.08), 0.0, "stone", Color(0.72, 0.68, 0.60))
	_box(place * Transform3D(Basis(), at), Vector3(size.x, size.y - 0.08, size.z), 0.0, look, Color(0.95, 0.92, 0.88))
	_box(place * Transform3D(Basis(), at), Vector3(size.x + 0.10, 0.08, size.z + 0.10), size.y - 0.08, "stone", Color(0.92, 0.87, 0.77))
	_box(place * Transform3D(Basis(), at), Vector3(size.x - 0.12, 0.015, size.z - 0.12), size.y, "planks", Color(0.16, 0.11, 0.07))


func _bale(place: Transform3D) -> void:
	_box(place, Vector3(1.02, 0.41, 0.50), 0.0, "straw", Color(1.0, 0.92, 0.72))


func _box(place: Transform3D, size: Vector3, y: float, look: String, colour: Color) -> void:
	var tool := _tool(look)
	var repeat: float = {"brick": 1.1, "stone": 1.6, "planks": 1.2, "straw": 0.6}[look]
	var h := size / 2.0
	for face: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK, h.x, h.y, h.z], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD, h.x, h.y, h.z], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT, h.z, h.y, h.x], [Vector3.BACK, Vector3.UP, Vector3.LEFT, h.z, h.y, h.x], [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, h.x, h.z, h.y]]:
		var corners: Array[Vector3] = []
		var uvs: Array[Vector2] = []
		for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
			corners.append(face[0] * c.x * face[3] + face[1] * c.y * face[4] + face[2] * face[5] + Vector3(0, y + h.y, 0))
			uvs.append(Vector2(c.x * face[3], -c.y * face[4]) / repeat)
		for k: int in [0, 1, 2, 0, 2, 3]:
			tool.set_color(colour)
			tool.set_uv(uvs[k])
			tool.add_vertex(place * corners[k])


## Stone urn on a plinth.
func _urn(place: Transform3D, at: Vector3, tall: float) -> void:
	_box(place * Transform3D(Basis(), at), Vector3(0.56, 0.34, 0.56), 0.0, "stone", Color(0.85, 0.80, 0.70))
	_box(place * Transform3D(Basis(), at), Vector3(0.62, 0.05, 0.62), 0.34, "stone", Color(0.95, 0.90, 0.80))
	_lathe(place, at, [Vector2(0.20, 0.39), Vector2(0.21, 0.42), Vector2(0.09, 0.48), Vector2(0.08, 0.53), Vector2(0.22, 0.60), Vector2(0.33, 0.70), Vector2(0.35, 0.80), Vector2(0.31, 0.87), Vector2(0.39, 0.92), Vector2(0.40, tall), Vector2(0.34, tall), Vector2(0.0, tall - 0.04)], Color(0.92, 0.87, 0.77))


## Clay pot, `tall` metres high.
func _pot(place: Transform3D, at: Vector3, tall: float) -> void:
	var r := tall * 0.52
	_lathe(place, at, [Vector2(r * 0.68, 0.0), Vector2(r * 0.94, tall * 0.76), Vector2(r * 1.08, tall * 0.76), Vector2(r * 1.12, tall), Vector2(r * 0.96, tall), Vector2(0.0, tall * 0.93)], Color(0.80, 0.40, 0.24))


## Turned on a lathe: `outline` is radius and height from the foot up; the last stretch is earth.
func _lathe(place: Transform3D, at: Vector3, outline: Array[Vector2], colour: Color) -> void:
	var tool := _tool("stone")
	for i in outline.size() - 1:
		for j in 16:
			var ring: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := TAU * (j + corner.y) / 16.0
				var p := outline[i + corner.x]
				ring.append(place * (at + Vector3(cos(a) * p.x, p.y, sin(a) * p.x)))
				uvs.append(Vector2(a * 0.25, -p.y) / 1.2)
			for k: int in [0, 2, 1, 0, 3, 2]:
				tool.set_color(Color(0.20, 0.14, 0.09) if i == outline.size() - 2 else colour)
				tool.set_uv(uvs[k])
				tool.add_vertex(ring[k])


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


## Pennants on strings from the stand to the ranges, and along the back of the open seats.
func _bunting() -> void:
	var cloth := _triangles([Vector3(-0.15, 0, 0), Vector3(0.15, 0, 0), Vector3(0, -0.40, 0)])
	var spots: Array = []
	var colours: Array[Color] = []
	for line: Array in [[Vector3(-26, 8.2, -19.5), Vector3(-14, 5.6, -26.3), 0.7], [Vector3(-20.8, 4.2, 24.4), Vector3(-7.8, 4.2, 24.4), 0.5], [Vector3(-6.4, 4.2, 24.4), Vector3(6.4, 4.2, 24.4), 0.5], [Vector3(7.8, 4.2, 24.4), Vector3(20.8, 4.2, 24.4), 0.5],
			[Vector3(-26, 8.2, 19.5), Vector3(-20.8, 4.2, 24.4), 0.3], [Vector3(20.8, 4.2, 24.4), Vector3(30.2, 7.4, 21), 0.5], [Vector3(18, 5.6, -26.3), Vector3(30, 7.6, -17), 0.6]]:
		var from: Vector3 = line[0]
		var to: Vector3 = line[1]
		var count := int(from.distance_to(to) / 0.42)
		for i in count:
			var u := (i + 0.5) / count
			var at := from.lerp(to, u) + Vector3.DOWN * float(line[2]) * sin(PI * u)
			spots.append(Transform3D(Basis(Vector3.UP, atan2(-(to - from).z, (to - from).x)), at))
			colours.append(PENNANTS[[0, 1, 2, 1, 3, 1, 0, 2][i % 8]])
	var material := ShaderMaterial.new()
	material.shader = load(HERE + "pennant.gdshader")
	_scatter(cloth, spots, material, [], colours)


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
	label.font = load("res://ui/fonts/LeagueGothic.ttf")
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
