extends Node3D
## Stand-in shown until a menu or arena scene exists. Confirms sky, shadows and text render.


func _ready() -> void:
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -40, 0)
	sun.shadow_enabled = true
	add_child(sun)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.8, 6)
	camera.rotation_degrees = Vector3(-8, 0, 0)
	add_child(camera)

	_box(Vector3(60, 0.2, 60), Vector3(0, -0.1, 0), Color(0.55, 0.43, 0.28))
	for x in [-2.0, 2.0]:
		_box(Vector3(0.15, 1.6, 0.15), Vector3(x, 0.8, 0), Color(0.9, 0.9, 0.88))
	for y in [0.5, 0.85, 1.2]:
		_box(Vector3(3.85, 0.1, 0.1), Vector3(0, y, 0), Color(0.6, 0.08, 0.08))

	var label := Label.new()
	label.text = "Show Jumping: base build %s" % Engine.get_version_info().string
	label.position = Vector2(32, 24)
	label.add_theme_font_size_override("font_size", 36)
	add_child(label)


func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)
