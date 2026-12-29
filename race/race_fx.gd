class_name RaceFx
extends Node3D
## What a horse throws up behind it: clods, water, leaves, and its own breath in the cold.

const CLODS := 260
const PUFFS := 200

enum Kind { CLOD, LEAF, DROP, SPRAY, BREATH }

var race: Race
var _clods: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _next_clod := 0
var _next_puff := 0
var _solid := MultiMesh.new()
var _soft := MultiMesh.new()


func _init(of: Race) -> void:
	race = of


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var lump := SphereMesh.new()
	lump.radius = 0.5
	lump.height = 0.8
	lump.radial_segments = 5
	lump.rings = 2
	var earth := StandardMaterial3D.new()
	earth.vertex_color_use_as_albedo = true
	earth.roughness = 0.95
	_solid = _many(lump, earth, CLODS)
	var card := QuadMesh.new()
	var air := ShaderMaterial.new()
	air.shader = load("res://assets/arena/puff.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	air.set_shader_parameter("noise_tex", ImageTexture.create_from_image(noise.get_seamless_image(128, 128)))
	_soft = _many(card, air, PUFFS)
	for i in CLODS:
		_clods.append({"left": 0.0})
	for i in PUFFS:
		_puffs.append({"left": 0.0})
	for horse in race.horses:
		horse.footfall.connect(_foot.bind(horse))
		horse.landed.connect(func(impact: float) -> void:
			for i in 9:
				_throw_up(horse, 0.6 + impact))
		horse.splashed.connect(_splash.bind(horse))
		horse.crossed.connect(_through.bind(horse))


func _many(mesh: Mesh, paint: Material, count: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-200, -100, -3000), Vector3(400, 300, 6000))
	add_child(node)
	return many


func _near(horse: RaceHorse) -> bool:
	var gap := horse.at.y - race.player.at.y
	return gap > -6.0 and gap < 45.0


func _foot(leg: StringName, _strength: float, horse: RaceHorse) -> void:
	if not _near(horse):
		return
	if horse.speed > 8.0 and (leg == &"lh" or leg == &"rh" or randf() < 0.3):
		_throw_up(horse, 0.7)
		if randf() < 0.6:
			_throw_up(horse, 0.5)
	if leg == &"rf" and horse.speed > 5.0:
		# Out as the leading leg comes down, white in the cold, and left behind at once.
		var nose := horse.to_global(Vector3(randf_range(-0.05, 0.05), 1.72, -1.95))
		_puff(Kind.BREATH, nose, _ahead(horse) * horse.speed * 0.72 + Vector3(0, 0.2, 0), 0.2, Color(0.86, 0.88, 0.90, 0.12 + 0.18 * horse.pose.effort), 0.75)


func _ahead(horse: RaceHorse) -> Vector3:
	return -horse.global_basis.z


func _throw_up(horse: RaceHorse, hard: float) -> void:
	var ground := horse.ground_now
	if ground == RaceCountry.Ground.WATER or ground == RaceCountry.Ground.FORD:
		return
	var leaf := ground == RaceCountry.Ground.LEAVES and randf() < 0.65
	var from := horse.to_global(Vector3(randf_range(-0.3, 0.3), 0.08, randf_range(0.4, 1.1)))
	var push := _ahead(horse) * horse.speed * randf_range(0.12, 0.42) + Vector3(randf_range(-1.3, 1.3), randf_range(2.4, 5.2) * hard, 0)
	var tone := Color(0.20, 0.15, 0.10) if randf() < 0.6 else Color(0.20, 0.23, 0.09)
	if ground == RaceCountry.Ground.STUBBLE:
		tone = Color(0.34, 0.27, 0.14)
	if leaf:
		tone = Color(0.36, 0.17, 0.06).lerp(Color(0.40, 0.29, 0.09), randf())
	_clods[_next_clod] = {"left": 1.5, "at": from, "go": push, "size": randf_range(0.02, 0.065) if not leaf else 0.07, "leaf": leaf,
		"turn": Vector3(randf(), randf(), randf()).normalized(), "spin": randf_range(-14, 14), "tone": tone * randf_range(0.8, 1.3)}
	_next_clod = (_next_clod + 1) % CLODS


func _puff(_kind: Kind, from: Vector3, go: Vector3, size: float, tone: Color, lasts: float, falls := 0.0, grow := 1.6) -> void:
	_puffs[_next_puff] = {"left": lasts, "life": lasts, "at": from, "go": go, "size": size, "tone": tone, "falls": falls, "grow": grow, "turn": randf() * TAU}
	_next_puff = (_next_puff + 1) % PUFFS


func _splash(strength: float, horse: RaceHorse) -> void:
	if not _near(horse):
		return
	for i in int(5 + 13 * strength):
		var side := -1.0 if randf() < 0.5 else 1.0
		var from := horse.to_global(Vector3(side * randf_range(0.1, 0.5), 0.25, randf_range(-1.0, 0.8)))
		var go := _ahead(horse) * horse.speed * randf_range(0.35, 0.95) + horse.global_basis.x * side * randf_range(0.6, 3.4) + Vector3.UP * randf_range(1.2, 4.6) * (0.5 + strength)
		_puff(Kind.SPRAY, from, go, randf_range(0.10, 0.34), Color(0.80, 0.83, 0.85, randf_range(0.35, 0.75)), randf_range(0.4, 0.8), 9.0, 1.4)


## Twigs and leaves out of the top of a hedge.
func _through(kind: StringName, _quality: float, what: StringName, horse: RaceHorse) -> void:
	if not _near(horse) or kind == &"clean" or what in [&"wall", &"rails", &"log", &"water", &"bales"]:
		return
	for i in 34:
		var from := horse.to_global(Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.3), randf_range(-1.2, 0.4)))
		var tone := Color(0.10, 0.12, 0.045).lerp(Color(0.30, 0.14, 0.05), randf())
		_clods[_next_clod] = {"left": 1.7, "at": from, "go": _ahead(horse) * horse.speed * randf_range(0.3, 0.9) + Vector3(randf_range(-2.2, 2.2), randf_range(0.5, 4.0), 0),
			"size": randf_range(0.04, 0.11), "leaf": true, "turn": Vector3(randf(), randf(), randf()).normalized(), "spin": randf_range(-20, 20), "tone": tone}
		_next_clod = (_next_clod + 1) % CLODS


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var eye := get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else Vector3.INF
	var shown := 0
	for bit in _clods:
		if bit.left <= 0.0:
			continue
		bit.left -= delta
		var drag := 2.6 if bit.leaf else 0.25
		bit.go *= 1.0 - drag * delta
		bit.go.y -= (4.0 if bit.leaf else 9.8) * delta
		bit.at += bit.go * delta
		if bit.go.y < 0.0 and bit.at.y < race.country.height(bit.at.x, -bit.at.z):
			bit.left = 0.0
			continue
		if bit.at.distance_squared_to(eye) < 3.2:
			continue
		var size := Vector3(bit.size, bit.size * (0.16 if bit.leaf else 0.75), bit.size * 1.2)
		_solid.set_instance_transform(shown, Transform3D(Basis(bit.turn, bit.spin * bit.left).scaled_local(size), bit.at))
		_solid.set_instance_color(shown, bit.tone)
		shown += 1
	_solid.visible_instance_count = shown
	shown = 0
	for bit in _puffs:
		if bit.left <= 0.0:
			continue
		bit.left -= delta
		var age: float = 1.0 - bit.left / bit.life
		bit.go *= 1.0 - 1.2 * delta
		bit.go.y -= bit.falls * delta
		bit.at += bit.go * delta
		var tone: Color = bit.tone
		tone.a *= smoothstep(0.0, 0.12, age) * (1.0 - age)
		_soft.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * bit.size * (1.0 + bit.grow * age)), bit.at))
		_soft.set_instance_color(shown, tone)
		_soft.set_instance_custom_data(shown, Color(bit.turn, 0, 0))
		shown += 1
	_soft.visible_instance_count = shown
