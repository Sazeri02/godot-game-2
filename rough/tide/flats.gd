class_name TideFlats
extends BeachSurround
## Sandbanks off a beach, and the sea on its way back over them.

const LEAST := Vector2(-170, -190)
const SIZE := Vector2(340, 280)
const ACROSS := 170
const ALONG := 140
## Where the sand stands highest: x, z, how far it reaches, and how high.
const BANKS := [[4.0, -56.0, 24.0, 0.98], [-46.0, -86.0, 21.0, 0.86], [40.0, -98.0, 22.0, 0.80]]

var level := -1.2:
	set(value):
		level = value
		for m in _wet:
			m.set_shader_parameter("level", value)
		if _sheet:
			_sheet.position.y = value
var _heights := PackedFloat32Array()
var _wet: Array[ShaderMaterial] = []
var _sheet: MeshInstance3D


func _ready() -> void:
	_rng.seed = 33
	_lumps.seed = 4
	_lumps.frequency = 0.03
	_lumps.fractal_octaves = 3
	_make_macro()
	_evening()
	for j in ALONG + 1:
		for i in ACROSS + 1:
			_heights.append(_shape(LEAST.x + SIZE.x * i / ACROSS, LEAST.y + SIZE.y * j / ALONG))
	_ground()
	_water()
	_bay()
	_grass()
	level = level


func _shape(x: float, z: float) -> float:
	var high := -0.92 + 3.9 * smoothstep(-4.0, 52.0, z) + maxf(z - 52.0, 0.0) * 0.05
	for bank: Array in BANKS:
		var d := Vector2(x - bank[0], (z - bank[1]) * 1.15).length() / float(bank[2])
		high += (float(bank[3]) + 0.92) * exp(-pow(d, 3.0))
	high -= 1.6 * smoothstep(72.0, 105.0, absf(x)) * smoothstep(30.0, 0.0, z)
	# The channel, which fills first and is the last thing between them and the land.
	var mid := -20.0 + 7.0 * sin(x * 0.035 + 0.6)
	high -= 0.75 * exp(-pow((z - mid) / 9.0, 2.0))
	high -= 0.35 * exp(-pow((z + 86.0 + 9.0 * sin(x * 0.05)) / 8.0, 2.0)) * smoothstep(10.0, 60.0, absf(x))
	high += _lumps.get_noise_2d(x, z) * (0.16 if z < 10.0 else 0.16 + (z - 10.0) * 0.035)
	return high


func height(x: float, z: float) -> float:
	var u := clampf((x - LEAST.x) / SIZE.x * ACROSS, 0.0, ACROSS - 0.001)
	var v := clampf((z - LEAST.y) / SIZE.y * ALONG, 0.0, ALONG - 0.001)
	var i := int(u)
	var j := int(v)
	var at := j * (ACROSS + 1) + i
	return lerpf(lerpf(_heights[at], _heights[at + 1], u - i), lerpf(_heights[at + ACROSS + 1], _heights[at + ACROSS + 2], u - i), v - j)


func depth(x: float, z: float) -> float:
	return level - height(x, z)


## Which way is up out of the water from here.
func uphill(x: float, z: float) -> Vector3:
	return Vector3(height(x + 4.0, z) - height(x - 4.0, z), 0, height(x, z + 4.0) - height(x, z - 4.0))


func _ground() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ALONG + 1:
		for i in ACROSS + 1:
			var x := LEAST.x + SIZE.x * i / ACROSS
			var z := LEAST.y + SIZE.y * j / ALONG
			tool.set_normal(Vector3(height(x - 1.0, z) - height(x + 1.0, z), 2.0, height(x, z - 1.0) - height(x, z + 1.0)).normalized())
			tool.add_vertex(Vector3(x, _heights[j * (ACROSS + 1) + i], z))
	for j in ALONG:
		for i in ACROSS:
			var at := j * (ACROSS + 1) + i
			for corner: int in [at, at + 1, at + ACROSS + 2, at, at + ACROSS + 2, at + ACROSS + 1]:
				tool.add_index(corner)
	var m := ShaderMaterial.new()
	m.shader = load("res://rough/tide/flats.gdshader")
	m.set_shader_parameter("sand_tex", load(HERE + "ribs.jpg"))
	m.set_shader_parameter("ribs_tex", load(HERE + "ribs_n.jpg"))
	m.set_shader_parameter("macro_tex", _macro)
	m.set_shader_parameter("sky_tex", load(HERE + "sky.jpg"))
	m.set_shader_parameter("to_sun", LOW_SUN)
	_wet.append(m)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _water() -> void:
	var picture := Image.create_from_data(ACROSS + 1, ALONG + 1, false, Image.FORMAT_RF, _heights.to_byte_array())
	picture.convert(Image.FORMAT_RH)
	var m := ShaderMaterial.new()
	m.shader = load("res://rough/tide/water.gdshader")
	m.set_shader_parameter("ground", ImageTexture.create_from_image(picture))
	m.set_shader_parameter("area", Vector4(LEAST.x, LEAST.y, SIZE.x, SIZE.y))
	m.set_shader_parameter("ripple_tex", load(HERE + "ripple.jpg"))
	m.set_shader_parameter("foam_tex", load(HERE + "foam.jpg"))
	m.set_shader_parameter("sky_tex", load(HERE + "sky.jpg"))
	m.set_shader_parameter("to_sun", LOW_SUN)
	_wet.append(m)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(820, 820)
	_sheet = MeshInstance3D.new()
	_sheet.mesh = mesh
	_sheet.material_override = m
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet)


## The hills across the bay, all the way round, as on the beach.
func _bay() -> void:
	const FAR := 400.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 65:
		var turn := (i / 64.0 - 0.5) * TAU
		var way := Vector3(sin(turn), 0, -cos(turn)) * FAR
		for j in 5:
			tool.set_uv(Vector2(i / 64.0, 1.0 - j / 4.0))
			tool.add_vertex(way + Vector3.UP * (tan(deg_to_rad(lerpf(-0.343, 24.0, j / 4.0))) * FAR + 2.0))
	for i in 64:
		for j in 4:
			var at := i * 5 + j
			for corner: int in [at, at + 5, at + 6, at, at + 6, at + 1]:
				tool.add_index(corner)
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "backdrop.gdshader")
	m.set_shader_parameter("photo", load(HERE + "backdrop.webp"))
	m.render_priority = -20
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _grass() -> void:
	var tuft := SurfaceTool.new()
	tuft.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn: float in [0.0, PI / 2.0]:
		var side := Vector3(cos(turn), 0, sin(turn)) * 0.62
		for corner: Array in [[-1, 0], [-1, 1], [1, 1], [-1, 0], [1, 1], [1, 0]]:
			tuft.set_uv(Vector2(corner[0] * 0.5 + 0.5, 1.0 - corner[1]))
			tuft.add_vertex(side * corner[0] + Vector3.UP * (corner[1] * 0.95 - 0.06))
	var spots: Array = []
	while spots.size() < (500 if light_picture else 1100):
		var x := _rng.randf_range(-130.0, 130.0)
		var z := _rng.randf_range(34.0, 88.0)
		var high := height(x, z)
		if high < 2.1 or _lumps.get_noise_2d(x * 3.0, z * 3.0 + 90.0) + (high - 2.1) * 0.12 < _rng.randf_range(-0.05, 0.35):
			continue
		var size := _rng.randf_range(0.7, 1.4)
		spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, high, z)))
	spots.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.z > b.origin.z)
	var grass := ShaderMaterial.new()
	grass.shader = load(HERE + "marram.gdshader")
	grass.set_shader_parameter("tufts", load(HERE + "marram.webp"))
	_scatter(tuft.commit(), spots, grass)
