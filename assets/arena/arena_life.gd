class_name ArenaLife
extends Node3D
## Things that move because of the round: the crowd's mood, turf kicked up by hooves, drifting seeds, the fountain.

## Colours of what the hooves throw up.
@export var footing_dark := Color(0.10, 0.06, 0.03)
@export var footing_light := Color(0.14, 0.20, 0.05)
## Seeds on the air and a playing fountain, for shows on the lawn.
@export var garden := true

@onready var _surround: ArenaSurround = get_parent()
var _horse: Node3D
var _round: Node
var _clap := 0.0
var _cheer := 0.0
var _clods: Array[CPUParticles3D] = []
var _next := 0


func _ready() -> void:
	for i in 6:
		_clods.append(_make_clods())
	_make_seeds()
	if garden:
		_make_fountain()


func _process(delta: float) -> void:
	if not is_instance_valid(_horse):
		_horse = get_tree().get_first_node_in_group(&"player_horse") as Node3D
		if _horse:
			_horse.connect(&"footfall", _on_footfall)
			_horse.connect(&"landed", _on_landed)
			_horse.connect(&"rail_knocked", func(_fence: Node3D) -> void: _stir(0.0, 0.0))
	if not is_instance_valid(_round):
		_round = get_tree().get_first_node_in_group(&"round_state")
		if _round:
			_round.connect(&"round_finished", _on_round_finished)
	_clap = move_toward(_clap, 0.06, delta * 0.12)
	_cheer = move_toward(_cheer, 0.0, delta * 0.10)
	_surround.set_crowd(_clap, _cheer)


func _stir(clapping: float, cheering: float) -> void:
	_clap = clapping
	_cheer = cheering


func _on_landed(_impact: float) -> void:
	_burst(1.6)
	_stir(maxf(_clap, 0.32), maxf(_cheer, 0.03))


func _on_round_finished(result: Dictionary) -> void:
	if result.get("eliminated", false):
		_stir(0.3, 0.0)
	else:
		_stir(1.6, 0.9 if result.get("clear", false) else 0.12)


func _on_footfall(_leg: StringName, strength: float) -> void:
	if strength > 0.45:
		_burst(strength)


func _burst(power: float) -> void:
	var clods := _clods[_next]
	_next = (_next + 1) % _clods.size()
	clods.global_transform = Transform3D(_horse.global_basis.orthonormalized(), _horse.global_position + _horse.global_basis.z * randf_range(-0.6, 0.9))
	clods.initial_velocity_max = 1.4 + power * 1.8
	clods.restart()


## Small bits of turf thrown up and back.
func _make_clods() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3(0.028, 0.014, 0.022)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	bit.material = material
	p.mesh = bit
	p.amount = 9
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, 0.9, 1)
	p.spread = 34.0
	p.initial_velocity_min = 0.8
	p.angular_velocity_max = 500.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	var colours := Gradient.new()
	colours.set_color(0, footing_dark)
	colours.set_color(1, footing_light)
	p.color_initial_ramp = colours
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
