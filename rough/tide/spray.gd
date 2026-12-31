class_name TideSpray
extends Node3D
## Water thrown up by feet.

const MOST := 700
var _bits: Array[Dictionary] = []
var _next := 0
var _many := MultiMesh.new()


func _ready() -> void:
	for i in MOST:
		_bits.append({"left": 0.0})
	var air := ShaderMaterial.new()
	air.shader = load("res://assets/arena/puff.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	air.set_shader_parameter("noise_tex", ImageTexture.create_from_image(noise.get_seamless_image(128, 128)))
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.use_custom_data = true
	_many.mesh = QuadMesh.new()
	_many.instance_count = MOST
	_many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _many
	node.material_override = air
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.custom_aabb = AABB(Vector3(-200, -5, -220), Vector3(400, 30, 330))
	add_child(node)


func throw_up(at: Vector3, go: Vector3, size: float, tone: Color, lasts := 0.7, falls := 9.0) -> void:
	_bits[_next] = {"left": lasts, "life": lasts, "at": at, "go": go, "size": size, "tone": tone, "falls": falls, "turn": randf() * TAU}
	_next = (_next + 1) % MOST


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var n := 0
	for bit in _bits:
		if bit.left <= 0.0:
			continue
		bit.left -= delta
		var age: float = 1.0 - bit.left / bit.life
		bit.go.y -= bit.falls * delta
		bit.at += bit.go * delta
		var tone: Color = bit.tone
		tone.a *= smoothstep(0.0, 0.10, age) * (1.0 - age)
		_many.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * bit.size * (1.0 + 1.7 * age)), bit.at))
		_many.set_instance_color(n, tone)
		_many.set_instance_custom_data(n, Color(bit.turn, 0, 0))
		n += 1
	_many.visible_instance_count = n
