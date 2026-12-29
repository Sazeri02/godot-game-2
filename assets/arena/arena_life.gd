class_name ArenaLife
extends Node3D
## Things that move because of the round: the crowd's mood, what hooves throw up and leave behind, drifting seeds, the fountain.

const PRINTS := 240
const HOOVES := {&"lf": "DEF-fore_hoof.L", &"rf": "DEF-fore_hoof.R", &"lh": "DEF-hind_hoof.L", &"rh": "DEF-hind_hoof.R"}

## Colours of what the hooves throw up.
@export var footing_dark := Color(0.13, 0.08, 0.035)
@export var footing_light := Color(0.16, 0.26, 0.05)
## Dust in the air behind the horse. Its strength is the alpha.
@export var dust := Color(0.62, 0.57, 0.40, 0.34)
## Colours inside and round a hoof print.
@export var print_pressed := Color(0.17, 0.13, 0.07)
@export var print_thrown := Color(0.24, 0.24, 0.10)
## Seeds on the air and a playing fountain, for shows on the lawn.
@export var garden := true

@onready var _surround: ArenaSurround = get_parent()
var _horse: Node3D
var _round: Node
var _clap := 0.0
var _cheer := 0.0
var _clods: Array[CPUParticles3D] = []
var _puffs: Array[CPUParticles3D] = []
var _next := 0
var _cannons: Array[CPUParticles3D] = []
var _chips: CPUParticles3D
var _prints: MultiMesh
var _next_print := 0
var _skeleton: Skeleton3D
var _hooves := {}
var _torn := 0.0  ## seconds until the sliding hind feet throw up the next lump
var _sprung := false


func _ready() -> void:
	add_to_group(&"arena_life")
	var noise := _make_noise()
	for i in 8:
		_clods.append(_make_clods())
		_puffs.append(_make_puffs(noise))
	_make_prints(noise)
	_make_cannons()
	_chips = _make_chips()
	_make_seeds()
	if garden:
		_make_fountain()


func _process(delta: float) -> void:
	if not is_instance_valid(_horse):
		_horse = get_tree().get_first_node_in_group(&"player_horse") as Node3D
		if _horse:
			_horse.connect(&"footfall", _on_footfall)
			_horse.connect(&"took_off", func(_fence: Node3D, _quality: StringName) -> void: _burst(_horse.global_position - _forward() * 0.9, 1.25))
			_horse.connect(&"landed", _on_landed)
			_find_hooves()
			_horse.connect(&"rail_knocked", _on_rail_knocked)
			_horse.connect(&"refused", _on_refused)
			_horse.connect(&"rider_fell", _on_rider_fell)
	if not is_instance_valid(_round):
		_round = get_tree().get_first_node_in_group(&"round_state")
		if _round:
			_round.connect(&"round_finished", _on_round_finished)
	if is_instance_valid(_horse):
		_tear_ground(delta)
	_clap = move_toward(_clap, 0.06, delta * 0.12)
	_cheer = move_toward(_cheer, 0.0, delta * 0.10)
	_surround.set_crowd(_clap, _cheer)


## Hind feet sliding out of a turn plough a furrow and throw it outward; a hard push from behind throws it back.
func _tear_ground(delta: float) -> void:
	var slide := float(_horse.get("slide")) if "slide" in _horse else 0.0
	_torn -= delta
	if absf(slide) > 0.1 and _horse.get("speed") > 2.0 and _torn <= 0.0:
		_torn = 0.055
		var leg: StringName = [&"lh", &"rh"][_next % 2]
		var at := _hoof(leg)
		_leave_print(at, 1.0)
		_burst(at, lerpf(1.0, 2.8, smoothstep(0.1, 0.4, absf(slide))), signf(slide) * PI / 2.0)
	var spring := float(_horse.get("_springing")) if "_springing" in _horse else 0.0
	if spring > 0.15 and not _sprung:
		for leg: StringName in [&"lh", &"rh"]:
			_leave_print(_hoof(leg), 1.0)
			_burst(_hoof(leg), 0.8 + 1.2 * spring)
	_sprung = spring > 0.05


func _stir(clapping: float, cheering: float) -> void:
	_clap = clapping
	_cheer = cheering


## Lifts the stands for a moment. 0.3 is a murmur of approval, 1 brings everybody to their feet.
func excite(amount: float) -> void:
	_stir(maxf(_clap, amount * 1.3), maxf(_cheer, amount * 0.9))


func _on_landed(impact: float) -> void:
	for side: float in [-0.22, 0.22]:
		_burst(_horse.global_position + _forward() * 0.75 + _horse.global_basis.x.normalized() * side, 1.0 + impact)
	_stir(maxf(_clap, 0.32), maxf(_cheer, 0.03))


func _on_round_finished(result: Dictionary) -> void:
	if result.get("eliminated", false):
		_stir(0.3, 0.0)
	else:
		_stir(1.6, 0.9 if result.get("clear", false) else 0.12)
		# Paper cannons belong to the evening show; a county show has clapping.
		if result.get("clear", false) and get_parent() is NightSurround:
			_fire_cannons()


## Sliding to a stop ploughs up the ground under the hind feet.
func _on_refused(_fence: Node3D, _reason: StringName) -> void:
	for i in 6:
		if not is_instance_valid(_horse) or not _horse.is_inside_tree():
			return
		var leg: StringName = [&"lh", &"rh"][i % 2]
		_leave_print(_hoof(leg), 1.0)
		_burst(_hoof(leg), 1.5)
		await get_tree().create_timer(0.09, false).timeout


## The sand takes the rider's weight too.
func _on_rider_fell(_how: StringName) -> void:
	_stir(0.0, 0.0)
	var thumps := 0
	for i in 240:
		await get_tree().process_frame
		if not is_instance_valid(_horse) or not _horse.is_inside_tree() or _horse.get("state") != HorseController.State.FALLEN:
			return
		var at: Vector3 = _horse.call(&"rider_place")
		if at.y < _horse.global_position.y + 0.5:
			at.y = 0.0
			_burst(at, 2.6 - thumps * 0.6)
			thumps += 1
			if thumps > 2:
				return
			await get_tree().create_timer(0.14, false).timeout


## Dust and flakes of paint where the hoof met the pole.
func _on_rail_knocked(fence: Node3D) -> void:
	_stir(0.0, 0.0)
	if not fence:
		return
	var at := _horse.global_position + _forward() * 0.4
	at.y = fence.global_position.y + float(fence.get("height_m") if "height_m" in fence else 1.2)
	_chips.global_transform = Transform3D(_horse.global_basis.orthonormalized(), at)
	_chips.restart()


func _fire_cannons() -> void:
	for i in _cannons.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := _horse.global_position + _forward() * (12.0 + 9.0 * floorf(i / 2.0)) + _horse.global_basis.x.normalized() * side * 6.0
		at = at.clamp(Vector3(-38, 0.4, -28), Vector3(38, 0.4, 28))
		_cannons[i].global_transform = Transform3D(_horse.global_basis.orthonormalized(), at)
		_cannons[i].restart()


func _on_footfall(leg: StringName, strength: float) -> void:
	var at := _hoof(leg)
	_leave_print(at, strength)
	if strength > 0.3:
		_burst(at, strength)


func _forward() -> Vector3:
	return -_horse.global_basis.z.normalized()


## The exporter adds numbers to the bone names, so match on how they start.
func _find_hooves() -> void:
	_hooves.clear()
	_skeleton = _horse.find_child("Skeleton3D", true, false) as Skeleton3D
	if not _skeleton:
		return
	for i in _skeleton.get_bone_count():
		for leg: StringName in HOOVES:
			if _skeleton.get_bone_name(i).begins_with(HOOVES[leg]):
				_hooves[leg] = i


func _hoof(leg: StringName) -> Vector3:
	var at := _horse.global_position
	if _hooves.has(leg):
		at = _skeleton.global_transform * _skeleton.get_bone_global_pose(_hooves[leg]).origin
	at.y = 0.0
	return at


## Thrown out behind the horse, or `turned` from there.
func _burst(at: Vector3, power: float, turned := 0.0) -> void:
	var facing := Transform3D(_horse.global_basis.orthonormalized() * Basis(Vector3.UP, turned), at + Vector3.UP * 0.04)
	var clods := _clods[_next]
	var puff := _puffs[_next]
	_next = (_next + 1) % _clods.size()
	clods.global_transform = facing
	clods.initial_velocity_max = 1.4 + power * 2.3
	clods.restart()
	puff.global_transform = facing
	puff.initial_velocity_max = 0.7 + power * 1.0
	puff.scale_amount_max = 0.7 + power * 0.75
	puff.restart()


func _leave_print(at: Vector3, strength: float) -> void:
	var turn := Basis(Vector3.UP, _horse.global_rotation.y + randf_range(-0.12, 0.12)).scaled(Vector3.ONE * randf_range(0.95, 1.1))
	_prints.set_instance_transform(_next_print, Transform3D(turn, Vector3(at.x, 0.012, at.z)))
	_prints.set_instance_custom_data(_next_print, Color(clampf(0.45 + strength * 0.6, 0.0, 1.0), 0, 0))
	_next_print = (_next_print + 1) % PRINTS


func _make_noise() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var picture := NoiseTexture2D.new()
	picture.width = 128
	picture.height = 128
	picture.seamless = true
	picture.noise = noise
	return picture


## Every hoof leaves its mark. The oldest is taken up again when the last one has been used.
func _make_prints(noise: Texture2D) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.27, 0.27) if garden else Vector2(0.25, 0.25)
	_prints = MultiMesh.new()
	_prints.transform_format = MultiMesh.TRANSFORM_3D
	_prints.use_custom_data = true
	_prints.mesh = quad
	_prints.instance_count = PRINTS
	for i in PRINTS:
		_prints.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -5, 0)))
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/arena/hoof_print.gdshader")
	material.set_shader_parameter("noise_tex", noise)
	material.set_shader_parameter("pressed", print_pressed)
	material.set_shader_parameter("thrown", print_thrown)
	material.set_shader_parameter("ragged", 1.0 if garden else 0.0)
	material.render_priority = 1
	var node := MultiMeshInstance3D.new()
	node.multimesh = _prints
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-42, -1, -32), Vector3(84, 2, 64))
	add_child(node)


## Bits of turf or sand thrown up and back.
func _make_clods() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3(0.036, 0.016, 0.026) if garden else Vector3(0.018, 0.014, 0.016)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	bit.material = material
	p.mesh = bit
	p.amount = 26 if garden else 30
	p.lifetime = 0.85
	p.one_shot = true
	p.explosiveness = 0.96
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, 1.0, 0.9)
	p.spread = 32.0
	p.initial_velocity_min = 0.8
	p.angular_velocity_max = 600.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.7
	var colours := Gradient.new()
	colours.set_color(0, footing_dark)
	colours.set_color(1, footing_light)
	p.color_initial_ramp = colours
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Paper shot up on both sides of the horse's way after a clear round.
func _make_cannons() -> void:
	var colours := Gradient.new()
	colours.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colours.offsets = PackedFloat32Array([0.0, 0.3, 0.55, 0.8])
	colours.colors = PackedColorArray([Color(0.95, 0.72, 0.22), Color(0.96, 0.95, 0.90), Color(0.10, 0.18, 0.46), Color(0.70, 0.07, 0.11)])
	var paper := QuadMesh.new()
	paper.size = Vector2(0.06, 0.16)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.35
	paper.material = material
	for i in 4:
		var p := CPUParticles3D.new()
		p.mesh = paper
		p.amount = 170
		p.lifetime = 6.5
		p.one_shot = true
		p.explosiveness = 0.93
		p.emitting = false
		p.direction = Vector3(0, 1.0, 0.25)
		p.spread = 24.0
		p.initial_velocity_min = 6.0
		p.initial_velocity_max = 15.0
		p.gravity = Vector3(0.3, -3.2, 0.1)
		p.damping_min = 2.2
		p.damping_max = 4.0
		p.particle_flag_rotate_y = true
		p.angle_max = 360.0
		p.angular_velocity_min = -500.0
		p.angular_velocity_max = 500.0
		p.color_initial_ramp = colours
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_cannons.append(p)


func _make_chips() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var flake := BoxMesh.new()
	flake.size = Vector3(0.035, 0.006, 0.014)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.92, 0.91, 0.87)
	flake.material = paint
	p.mesh = flake
	p.amount = 34
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.35, 0.04, 0.05)
	p.direction = Vector3(0, 0.6, -1)
	p.spread = 55.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.5
	p.angle_max = 360.0
	p.angular_velocity_max = 900.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Dust that hangs behind for a moment and drifts off.
func _make_puffs(noise: Texture2D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var card := QuadMesh.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/arena/puff.gdshader")
	material.set_shader_parameter("noise_tex", noise)
	material.render_priority = 2
	card.material = material
	p.mesh = card
	p.amount = 9
	p.lifetime = 1.5
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, 0.55, 1)
	p.spread = 48.0
	p.gravity = Vector3(0.25, 0.12, 0.05)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.initial_velocity_min = 0.2
	p.angle_max = 360.0
	p.scale_amount_min = 0.35
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(0.25, 0.75))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, dust)
	fade.set_color(1, Color(dust, 0.0))
	fade.add_point(0.25, Color(dust, dust.a * 0.75))
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Seeds and midges that catch the low sun, or dust in the floodlights.
func _make_seeds() -> void:
	var p := CPUParticles3D.new()
	var dot := QuadMesh.new()
	dot.size = Vector2(0.022, 0.022)
	dot.material = _soft(Color(1.0, 0.93, 0.74, 0.75) if garden else Color(0.80, 0.88, 1.0, 0.30), true)
	p.mesh = dot
	p.amount = 260
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(38, 2.6, 28)
	p.position.y = 2.8
	p.gravity = Vector3.ZERO
	p.direction = Vector3(1, 0.1, -0.4)
	p.spread = 50.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	add_child(p)


func _make_fountain() -> void:
	for jet: Array in [[Vector3(0, 4.4, -53), 5.2, 90], [Vector3(-3.6, 0.7, -53), 5.6, 40], [Vector3(3.6, 0.7, -53), 5.6, 40]]:
		var p := CPUParticles3D.new()
		var drop := QuadMesh.new()
		drop.size = Vector2(0.16, 0.42)
		drop.material = _soft(Color(0.95, 0.97, 1.0, 0.34), false)
		p.mesh = drop
		p.amount = jet[2]
		p.lifetime = 1.25
		p.preprocess = 2.0
		p.position = jet[0]
		p.direction = Vector3.UP
		p.spread = 9.0
		p.initial_velocity_min = float(jet[1]) * 0.85
		p.initial_velocity_max = jet[1]
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		add_child(p)


func _soft(colour: Color, glowing: bool) -> StandardMaterial3D:
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color.WHITE)
	fade.gradient.set_color(1, Color(1, 1, 1, 0))
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	fade.width = 32
	fade.height = 32
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = fade
	m.albedo_color = colour * (Color(1.5, 1.5, 1.5, 1.0) if glowing else Color.WHITE)
	return m
