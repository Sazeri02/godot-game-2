class_name RaceGround
extends Node3D
## Draws the country between the churches on a foggy November morning. RaceCountry says what is where.

const ART := "res://race/art/"
## The sun stands low in the fog, ahead and to the left.
const TO_SUN := Vector3(-0.573, 0.42, -0.704)
const SHEET := Vector2(2.4, 1.8)  ## metres one hedge picture covers
const LENGTH := 160.0  ## metres of course drawn or left out together
const GRID := Rect2i(-52, -40, 104, 1420)  ## the metres that grass is drawn on

var country: RaceCountry
var light := ArenaSurround.light_picture
var crowd: ShaderMaterial

var _rng := RandomNumberGenerator.new()
var _macro: Texture2D
var _paints := {}
var _spots: Array[Transform3D] = []
var _picks := PackedColorArray()


func _init(over: RaceCountry) -> void:
	country = over


func _ready() -> void:
	_rng.seed = 12
	_make_macro()
	_light()
	_land()
	_grass()
	_hedgerows()
	_walls()
	_timber()
	_rails()
	_water()
	_wood()
	_far_trees()
	_bales()
	_churches()
	_people()
	_flags()


# --- Light and materials ----------------------------------------------------------------------

func _make_macro() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var picture := noise.get_seamless_image(256, 256)
	picture.generate_mipmaps()
	_macro = ImageTexture.create_from_image(picture)


func _light() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://race/sky.gdshader")
	sky_material.set_shader_parameter("panorama", load(ART + "sky.jpg"))
	# The sun is at 0.47 across the picture and has to stand over TO_SUN.
	sky_material.set_shader_parameter("turn", 0.47 - (atan2(TO_SUN.x, -TO_SUN.z) / TAU + 0.5))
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
	env.tonemap_white = 3.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.69, 0.72)
	env.fog_density = 0.0032
	env.fog_sun_scatter = 0.06
	env.fog_sky_affect = 0.0
	env.fog_height = 3.0
	env.fog_height_density = 0.025
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(TO_SUN * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.945, 0.86)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.92
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if light else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 34.0 if light else 62.0
	sun.directional_shadow_split_1 = 0.25
	RenderingServer.directional_shadow_atlas_set_size(2048 if light else 4096, true)
	if not light:
		var film := ArenaFilm.new()
		film.to_sun = TO_SUN
		add_child(film)


func _paint(kind: String, tint := Color.WHITE, scale_by := 1.0, bumps := "") -> StandardMaterial3D:
	var key := "%s%s%s" % [kind, tint, scale_by]
	if not _paints.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = load(ART + kind + ".jpg")
		paint.albedo_color = tint
		paint.uv1_scale = Vector3.ONE * scale_by
		paint.roughness = 0.92
		paint.metallic_specular = 0.2
		paint.vertex_color_use_as_albedo = true
		if bumps != "":
			paint.normal_enabled = true
			paint.normal_texture = load(ART + bumps + ".jpg")
			paint.normal_scale = 1.2
		_paints[key] = paint
	return _paints[key]


## `far`: metres from which it is not drawn any more, 0 for always.
func _show(tool: SurfaceTool, paint: Material, shadow := true, normals := true, far := 0.0) -> Array[MeshInstance3D]:
	if normals:
		tool.generate_normals()
		tool.generate_tangents()
	var out: Array[MeshInstance3D] = []
	for arrays: Array in _lengths(tool.commit_to_arrays()):
		out.append(_stretch(arrays, paint, shadow, far))
	return out


func _stretch(arrays: Array, paint: Material, shadow: bool, far := 0.0) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = far
	add_child(node)
	return node


## Cuts loose triangles into lengths of the course, so that what is behind the camera is not drawn.
func _lengths(arrays: Array) -> Array:
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if spots.size() < 6000 or arrays[Mesh.ARRAY_INDEX] != null:
		return [arrays]
	var parts := {}
	var from := 0
	var length := floori(spots[0].z / LENGTH)
	for i in range(3, spots.size() + 3, 3):
		var here := floori(spots[i].z / LENGTH) if i < spots.size() else 1 << 30
		if here == length:
			continue
		if not parts.has(length):
			parts[length] = []
			parts[length].resize(Mesh.ARRAY_MAX)
		for kind in arrays.size():
			if arrays[kind] == null:
				continue
			var each := 4 if kind == Mesh.ARRAY_TANGENT else 1
			var run: Variant = arrays[kind].slice(from * each, i * each)
			if parts[length][kind] == null:
				parts[length][kind] = run
			else:
				parts[length][kind] += run
		from = i
		length = here
	return parts.values()


func _tool(sharp := false) -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color.WHITE)
	if sharp:
		tool.set_smooth_group(-1)
	return tool


## Four corners, clockwise from the bottom left as you look at the front.
func _quad(tool: SurfaceTool, corners: Array[Vector3], uvs: Array[Vector2], colours: Array[Color] = []) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		if not colours.is_empty():
			tool.set_color(colours[i])
		tool.set_uv(uvs[i])
		tool.add_vertex(corners[i])


## A box with its picture laid on in metres.
func _box(tool: SurfaceTool, at: Transform3D, size: Vector3, tile := 1.0, shade := Color.WHITE) -> void:
	var h := size * 0.5
	var luck := Vector2(_rng.randf(), _rng.randf())
	for face: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
			[Vector3.FORWARD, Vector3.UP, Vector3.RIGHT], [Vector3.BACK, Vector3.UP, Vector3.LEFT],
			[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.RIGHT, Vector3.BACK, Vector3.DOWN]]:
		var u: Vector3 = face[0]
		var v: Vector3 = face[1]
		var n: Vector3 = face[2]
		var wide := absf(u.dot(size)) * tile
		var tall := absf(v.dot(size)) * tile
		var corners: Array[Vector3] = []
		for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
			corners.append(at * ((u * c.x + v * c.y + n) * h))
		var c4: Array[Color] = [shade, shade, shade, shade]
		_quad(tool, corners, [luck + Vector2(0, tall), luck, luck + Vector2(wide, 0), luck + Vector2(wide, tall)], c4)


func _spread(mesh: Mesh, spots: Array[Transform3D], paint: Material, picks: PackedColorArray = [], shadow := true, custom := true, far := 0.0, whole := false) -> Array[MultiMeshInstance3D]:
	var parts := {}
	for i in spots.size():
		var length := 0 if whole else floori(spots[i].origin.z / LENGTH)
		if not parts.has(length):
			parts[length] = PackedInt32Array()
		parts[length].append(i)
	var out: Array[MultiMeshInstance3D] = []
	for length: int in parts:
		var chosen: PackedInt32Array = parts[length]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		if not picks.is_empty():
			many.use_custom_data = custom
			many.use_colors = not custom
		many.mesh = mesh
		many.instance_count = chosen.size()
		for k in chosen.size():
			many.set_instance_transform(k, spots[chosen[k]])
			if not picks.is_empty():
				if custom:
					many.set_instance_custom_data(k, picks[chosen[k]])
				else:
					many.set_instance_color(k, picks[chosen[k]])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = far
		add_child(node)
		out.append(node)
	return out


func _on_ground(x: float, s: float, above := 0.0) -> Vector3:
	return RaceCountry.world(x, s, country.height(x, s) + above)


# --- The land ---------------------------------------------------------------------------------

static func rows() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var s := -130.0
	while s < 2200.0:
		out.append(s)
		var fine := absf(s - 322.0) < 4.0 or absf(s - 350.0) < 4.0 or absf(s - 478.0) < 7.0 or absf(s - 826.0) < 3.0 or absf(s - 1096.0) < 5.0 or absf(s - 642.0) < 5.0
		# Fine enough to draw the worn ground before a fence.
		var worn := RaceCountry.LINES.any(func(l: Dictionary) -> bool: return absf(s + 4.0 - l.s) < 5.0 + 9.0 * absf(l.tilt))
		s += 0.7 if fine else (1.2 if worn else 2.6 if s > -20.0 and s < 1310.0 else (8.0 if s < 1500.0 else 45.0))
	return out


static func columns() -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	var x := 2.4
	while x < 1000.0:
		out.append(x)
		out.append(-x)
		x += 2.4 if x < 50.0 else (9.0 if x < 130.0 else 50.0)
	out.sort()
	return out


func _land() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://race/land.gdshader")
	paint.set_shader_parameter("ground", load(ART + "ground.jpg"))
	paint.set_shader_parameter("bumps", load(ART + "ground_n.jpg"))
	paint.set_shader_parameter("macro_tex", _macro)
	paint.set_shader_parameter("half_width", RaceCountry.HALF)
	var near := PackedFloat32Array()
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	for x in columns():
		if absf(x) < 48.0:
			near.append(x)
		if x < -44.0:
			left.append(x)
		if x > 44.0:
			right.append(x)
	var fine := rows()
	# Beyond the hedges a row every dozen metres is plenty. The seam is behind the thorn.
	var coarse := PackedFloat32Array()
	for i in fine.size():
		if i == fine.size() - 1 or coarse.is_empty() or fine[i] - coarse[-1] > 11.0:
			coarse.append(fine[i])
	_field(near, fine, paint, 0.0)
	_field(left, coarse, paint, -0.12)
	_field(right, coarse, paint, -0.12)


func _field(across: PackedFloat32Array, along: PackedFloat32Array, paint: Material, sunk: float) -> void:
	var tool := _tool()
	for s in along:
		for x in across:
			var kinds := country.cover(x, s) if absf(x) < 60.0 else PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
			tool.set_color(Color(kinds[0], kinds[1], kinds[2], kinds[3]))
			tool.set_uv2(Vector2(kinds[4], 0.0))
			tool.add_vertex(_on_ground(x, s, sunk))
	var n := across.size()
	for j in along.size() - 1:
		for i in n - 1:
			var a := j * n + i
			for k: int in [a, a + n, a + 1, a + 1, a + n, a + n + 1]:
				tool.add_index(k)
	tool.generate_normals()
	var arrays := tool.commit_to_arrays()
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var from := 0
	while from < along.size() - 1:
		var to := from + 1
		while to < along.size() - 1 and along[to] - along[from] < LENGTH * 0.75:
			to += 1
		var part := []
		part.resize(Mesh.ARRAY_MAX)
		for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]:
			part[kind] = arrays[kind].slice(from * n, (to + 1) * n)
		var every := (n - 1) * 6
		var index := order.slice(from * every, to * every)
		for i in index.size():
			index[i] -= from * n
		part[Mesh.ARRAY_INDEX] = index
		_stretch(part, paint, false)
		from = to


func _grass() -> void:
	const PATCH := 34.0
	var lie := Image.create_empty(GRID.size.x, GRID.size.y, false, Image.FORMAT_RF)
	var growth := Image.create_empty(GRID.size.x, GRID.size.y, false, Image.FORMAT_RGB8)
	for j in GRID.size.y:
		for i in GRID.size.x:
			var x := float(GRID.position.x + i)
			var s := float(GRID.position.y + j)
			lie.set_pixel(i, j, Color(country.height(x, s), 0, 0))
			var kinds := country.cover(x, s)
			var bare := maxf(maxf(kinds[0], kinds[4]), maxf(kinds[2] * 0.9, kinds[3]))
			if absf(s - RaceCountry.brook(x)) < 2.6:
				bare = 1.0
			growth.set_pixel(i, j, Color(1.0 - bare, kinds[1] * 0.9, 0.0))
	var tool := _tool()
	for i in 9:
		var foot := Vector3(_rng.randf_range(-0.19, 0.19), 0, _rng.randf_range(-0.19, 0.19))
		var turn := _rng.randf() * TAU
		var side := Vector3(cos(turn), 0, sin(turn)) * _rng.randf_range(0.006, 0.012)
		var tall := _rng.randf_range(0.07, 0.21)
		var bend := Vector3(sin(turn), 0, -cos(turn)) * tall * _rng.randf_range(0.2, 0.7)
		tool.set_color(Color(0, 0, 0))
		tool.add_vertex(foot - side)
		tool.set_color(Color(1, 0, 0))
		tool.add_vertex(foot + bend + Vector3.UP * tall)
		tool.set_color(Color(0, 0, 0))
		tool.add_vertex(foot + side)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://race/tufts.gdshader")
	paint.set_shader_parameter("lie", ImageTexture.create_from_image(lie))
	paint.set_shader_parameter("growth", ImageTexture.create_from_image(growth))
	paint.set_shader_parameter("macro_tex", _macro)
	paint.set_shader_parameter("frame", Vector4(GRID.position.x, GRID.position.y, GRID.size.x, GRID.size.y))
	paint.set_shader_parameter("patch_size", PATCH)
	var spots: Array[Transform3D] = []
	for i in (3600 if light else 9500):
		spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(0.8, 1.3),
				Vector3(_rng.randf() * PATCH, 0, _rng.randf() * PATCH)))
	var node := _spread(tool.commit(), spots, paint, [], false, true, 0.0, true)[0]
	node.custom_aabb = AABB(Vector3(-2000, -100, -3000), Vector3(4000, 300, 6000))


# --- Hedges -----------------------------------------------------------------------------------

func _leaves(picture: String, tint := Color.WHITE) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://race/leaves.gdshader")
	paint.set_shader_parameter("sheet", load(ART + picture))
	paint.set_shader_parameter("tint", tint)
	return paint


func _hedgerows() -> void:
	var sides := _tool()
	var tops := _tool()
	var wild := _tool()
	var core := _tool()
	for line in RaceCountry.LINES:
		for part: Array in line.parts:
			if part[2] in [&"brush", &"bullfinch", &"ditch"]:
				var spots := PackedVector2Array()
				var steps := maxi(ceili((part[1] - part[0]) / 1.2), 1)
				for i in steps + 1:
					var x := lerpf(part[0], part[1], float(i) / steps)
					spots.append(Vector2(x, RaceCountry.line_at(line, x)))
				_hedge(sides, tops, core, spots, part[3], 1.0)
				if part[2] == &"bullfinch":
					_whips(wild, spots, part[3])
	# Thorn along both sides, let go years ago.
	for side: float in [-1.0, 1.0]:
		var spots := PackedVector2Array()
		var s := -40.0
		while s < 1300.0:
			spots.append(Vector2(side * (RaceCountry.HALF + 0.8 + 0.5 * sin(s * 0.11)), s))
			s += 1.6
		if side < 0.0:
			spots.reverse()
		_hedge(sides, tops, core, spots, 2.7, 1.5, true)
		_whips(wild, spots, 2.6, 0.7)
	_show(sides, _leaves("hedge_side.webp"), false, false)
	_sprays()
	_show(tops, _leaves("hedge_top.webp"), false, false)
	_show(wild, _leaves("hedge_wild.webp"), false, false, 200.0 if light else 360.0)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.035, 0.035, 0.02)
	dark.roughness = 1.0
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	_show(core, dark)


## Sheets of leaves along `spots` (x and s), one behind the other, with a dark heart so nothing shines through.
func _hedge(sides: SurfaceTool, tops: SurfaceTool, core: SurfaceTool, spots: PackedVector2Array, tall: float, thick: float, rough := false) -> void:
	var run := 0.0
	for i in spots.size() - 1:
		var a := spots[i]
		var b := spots[i + 1]
		var long := a.distance_to(b)
		var on := (b - a) / long
		var out := Vector2(-on.y, on.x)
		var ha := tall * (1.0 + (0.13 if rough else 0.045) * sin(a.x * 0.8 + a.y * 0.37) + (0.10 if rough else 0.0) * sin(a.y * 0.13))
		var hb := tall * (1.0 + (0.13 if rough else 0.045) * sin(b.x * 0.8 + b.y * 0.37) + (0.10 if rough else 0.0) * sin(b.y * 0.13))
		for sheet in 4:
			var deep := sheet / 3.0
			var off := out * thick * (deep - 0.12)
			var shift := sheet * 0.37
			var shade := 0.35 * sin(deep * PI)
			# The picture is dense up to four fifths of its height, and ragged above.
			var over := 1.22
			var low := 0.0
			while low < tall * over - 0.05:
				var from := maxf(tall * over - low - SHEET.y, 0.0)
				var v1 := minf((tall * over - low) / SHEET.y, 1.0)
				var top_row := low == 0.0
				var v0 := 0.025 if top_row else 0.22
				if not top_row:
					v1 = minf(v0 + (tall * over - low) / SHEET.y, 0.95)
				var step := (v1 - v0) * SHEET.y
				var y1a := (tall * over - low) * ha / tall
				var y1b := (tall * over - low) * hb / tall
				var y0a := maxf(y1a - step * ha / tall, -0.15)
				var y0b := maxf(y1b - step * hb / tall, -0.15)
				var ga := _on_ground(a.x + off.x, a.y + off.y)
				var gb := _on_ground(b.x + off.x, b.y + off.y)
				var ua := run / SHEET.x + shift
				var ub := (run + long) / SHEET.x + shift
				var c := Color(shade, 1.0 if top_row else 0.0, 0)
				_quad(sides, [ga + Vector3.UP * y0a, ga + Vector3.UP * y1a, gb + Vector3.UP * y1b, gb + Vector3.UP * y0b],
						[Vector2(ua, v1), Vector2(ua, v0), Vector2(ub, v0), Vector2(ub, v1)], [c, c, c, c])
				low += step
				if from <= 0.0:
					break
		for layer in 2:
			var share := 0.97 - 0.09 * layer
			var c := Color(0.25 * layer, 0.3, 0)
			var near_a := _on_ground(a.x - out.x * 0.12 * thick, a.y - out.y * 0.12 * thick, ha * share)
			var near_b := _on_ground(b.x - out.x * 0.12 * thick, b.y - out.y * 0.12 * thick, hb * share)
			var far_a := _on_ground(a.x + out.x * 0.9 * thick, a.y + out.y * 0.9 * thick, ha * share)
			var far_b := _on_ground(b.x + out.x * 0.9 * thick, b.y + out.y * 0.9 * thick, hb * share)
			var u := run / SHEET.x + layer * 0.43
			_quad(tops, [near_a, far_a, far_b, near_b], [Vector2(u, 0.9), Vector2(u, 0.1), Vector2(u + long / SHEET.x, 0.1), Vector2(u + long / SHEET.x, 0.9)], [c, c, c, c])
		var in_a := _on_ground(a.x + out.x * 0.12 * thick, a.y + out.y * 0.12 * thick)
		var in_b := _on_ground(b.x + out.x * 0.12 * thick, b.y + out.y * 0.12 * thick)
		var on_a := _on_ground(a.x + out.x * 0.64 * thick, a.y + out.y * 0.64 * thick)
		var on_b := _on_ground(b.x + out.x * 0.64 * thick, b.y + out.y * 0.64 * thick)
		var up_a := Vector3.UP * ha * 0.86
		var up_b := Vector3.UP * hb * 0.86
		var none: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		_quad(core, [in_a - Vector3.UP * 0.2, in_a + up_a, in_b + up_b, in_b - Vector3.UP * 0.2], none)
		_quad(core, [in_a + up_a, on_a + up_a, on_b + up_b, in_b + up_b], none)
		_quad(core, [on_b - Vector3.UP * 0.2, on_b + up_b, on_a + up_a, on_a - Vector3.UP * 0.2], none)
		# Where it has grown out since it was last cut.
		for k in ceili(long * (2.0 if rough else 4.5)):
			var t := _rng.randf()
			var p := a.lerp(b, t)
			var y := lerpf(ha, hb, t)
			var top := _rng.randf() < (0.4 if rough else 0.5)
			var off := out * thick * (_rng.randf_range(-0.05, 0.85) if top else -0.16)
			var up := y * (0.97 if top else _rng.randf_range(0.25, 0.92))
			var size := _rng.randf_range(0.55, 0.95) * (1.35 if rough else 1.0)
			var turn := Basis(Vector3.UP, atan2(-on.x, on.y) - PI / 2.0 + _rng.randf_range(-0.9, 0.9)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.7, 0.2)) * Basis(Vector3.BACK, _rng.randf_range(-0.5, 0.5))
			_spots.append(Transform3D(turn.scaled(Vector3(size * 1.2, size, 1)), _on_ground(p.x + off.x, p.y + off.y, up)))
			_picks.append(Color(_rng.randf(), _rng.randf_range(0.05, 0.4), 0.0 if top else 0.25, 0))
		run += long


## The loose ends of a hedge, on the face and along the top.
func _sprays() -> void:
	var card := _tool()
	_quad(card, [Vector3(-0.5, -0.5, 0), Vector3(-0.5, 0.5, 0), Vector3(0.5, 0.5, 0), Vector3(0.5, -0.5, 0)], [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)])
	card.generate_normals()
	var paint := _leaves("hedge_side.webp")
	paint.set_shader_parameter("spray", true)
	_spread(card.commit(), _spots, paint, _picks, false)


## Thin stuff a horse goes through rather than over.
func _whips(tool: SurfaceTool, spots: PackedVector2Array, from: float, share := 1.0) -> void:
	var run := 0.0
	for i in spots.size() - 1:
		var a := spots[i]
		var b := spots[i + 1]
		var long := a.distance_to(b)
		for sheet in 3:
			var off := 0.1 + 0.3 * sheet
			var ga := _on_ground(a.x, a.y + off, from - 0.35)
			var gb := _on_ground(b.x, b.y + off, from - 0.35)
			var tall := Vector3.UP * (1.75 + 0.35 * sin(run * 0.35 + sheet * 2.0)) * share
			var u := run / 2.1 + sheet * 0.31
			var c := Color(0.1, 1.0, 0)
			_quad(tool, [ga, ga + tall, gb + tall, gb], [Vector2(u, 1), Vector2(u, 0.05), Vector2(u + long / 2.1, 0.05), Vector2(u + long / 2.1, 1)], [c, c, c, c])
		run += long


# --- Stone and timber -------------------------------------------------------------------------

func _walls() -> void:
	var tool := _tool()
	var caps: Array[Transform3D] = []
	for line in RaceCountry.LINES:
		for part: Array in line.parts:
			if part[2] != &"wall":
				continue
			var steps := maxi(ceili((part[1] - part[0]) / 0.8), 1)
			for i in steps:
				var x0 := lerpf(part[0], part[1], float(i) / steps)
				var x1 := lerpf(part[0], part[1], float(i + 1) / steps)
				_wall_piece(tool, line, x0, x1, part[3] - 0.18)
			var x: float = part[0] + 0.1
			while x < part[1]:
				var s := RaceCountry.line_at(line, x) + 0.24
				var turn := Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)) * Basis(Vector3.BACK, _rng.randf_range(-0.22, 0.22)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
				var wide := _rng.randf_range(0.14, 0.26)
				caps.append(Transform3D(turn.scaled(Vector3(wide, _rng.randf_range(0.20, 0.33), _rng.randf_range(0.42, 0.56))), _on_ground(x, s, part[3] - 0.07 + 0.05 * sin(x * 1.7))))
				x += wide * 0.93
	# The walls that keep the churchyards.
	_show(tool, _paint("stone", Color.WHITE, 0.55, "stone_n"))
	_spread(_cobble(), caps, _paint("stone", Color(1.1, 1.08, 1.0), 0.9), [], true, true, 90.0 if light else 170.0)


func _wall_piece(tool: SurfaceTool, line: Dictionary, x0: float, x1: float, tall: float) -> void:
	const FOOT := 0.32
	const HEAD := 0.22
	var mid := 0.24
	var s0 := RaceCountry.line_at(line, x0) + mid
	var s1 := RaceCountry.line_at(line, x1) + mid
	var g0 := _on_ground(x0, s0)
	var g1 := _on_ground(x1, s1)
	var t0 := tall + 0.05 * sin(x0 * 1.7)
	var t1 := tall + 0.05 * sin(x1 * 1.7)
	for way: float in [1.0, -1.0]:
		var foot := Vector3(0, -0.3, FOOT * way)
		var head := Vector3(0, 0, HEAD * way)
		var corners: Array[Vector3] = [g0 + foot, g0 + head + Vector3.UP * t0, g1 + head + Vector3.UP * t1, g1 + foot]
		var uvs: Array[Vector2] = [Vector2(x0, tall + 0.3), Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, tall + 0.3)]
		if way < 0.0:
			corners.reverse()
			uvs.reverse()
		_quad(tool, corners, uvs)
	_quad(tool, [g0 + Vector3(0, t0, HEAD), g0 + Vector3(0, t0, -HEAD), g1 + Vector3(0, t1, -HEAD), g1 + Vector3(0, t1, HEAD)],
			[Vector2(x0, 0.4), Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 0.4)])


## A rough stone, one unit across.
func _cobble() -> ArrayMesh:
	var tool := _tool()
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 7
	ball.rings = 3
	var arrays := ball.get_mesh_arrays()
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for k: int in arrays[Mesh.ARRAY_INDEX]:
		var v := spots[k]
		var square := v / maxf(maxf(absf(v.x), absf(v.y)), absf(v.z)) * 0.5
		v = v.lerp(square, 0.62)
		v += Vector3(sin(v.y * 31.0), sin(v.z * 27.0), sin(v.x * 33.0)) * 0.025
		tool.set_uv(Vector2(v.x + v.z, v.y))
		tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


func _beam(tool: SurfaceTool, a: Vector3, b: Vector3, thick: Vector2, shade: Color) -> void:
	var on := (b - a).normalized()
	var side := on.cross(Vector3.UP).normalized() if absf(on.y) < 0.9 else Vector3.RIGHT
	var up := side.cross(on).normalized()
	_box(tool, Transform3D(Basis(side, up, -on), (a + b) * 0.5), Vector3(thick.x, thick.y, a.distance_to(b)), 1.3, shade)


func _timber() -> void:
	var tool := _tool(true)
	var logs := _tool()
	for line in RaceCountry.LINES:
		for part: Array in line.parts:
			var tall: float = part[3]
			if part[2] == &"rails":
				var x: float = part[0]
				var before := Vector3.ZERO
				while x <= part[1] + 0.1:
					var post := _on_ground(minf(x, part[1]), RaceCountry.line_at(line, x))
					var grey := Color.WHITE * _rng.randf_range(0.75, 1.1)
					_beam(tool, post - Vector3.UP * 0.3, post + Vector3(_rng.randf_range(-0.03, 0.03), tall + 0.12, 0), Vector2(0.15, 0.12), grey)
					if before != Vector3.ZERO:
						for rail in 3:
							var y := tall * (0.96 - 0.33 * rail) - 0.05
							grey = Color.WHITE * _rng.randf_range(0.8, 1.2)
							_beam(tool, before + Vector3(-0.1, y + _rng.randf_range(-0.03, 0.03), 0.10), post + Vector3(0.1, y + _rng.randf_range(-0.03, 0.03), 0.10), Vector2(0.06, 0.13), grey)
					before = post
					x += 2.4
			elif part[2] == &"log":
				var r := tall * 0.5 + 0.02
				var s: float = line.s + r * 0.7
				var a := _on_ground(part[0], s, r - 0.04)
				var b := _on_ground(part[1], s, r - 0.04)
				_trunk(logs, a, b, r, r * 0.84, 14)
	_show(tool, _paint("timber", Color(1.5, 1.45, 1.35)))
	_show(logs, _paint("bark", Color(1.25, 1.15, 1.0), 1.0, "bark_n"))


## White rails all the way round, as on any racecourse, with a gap at every fence and a wing to say so.
func _rails() -> void:
	var tool := _tool(true)
	for side: float in [-1.0, 1.0]:
		var before := Vector3.ZERO
		var s := -14.0
		while s < 1312.0:
			var x := RaceCountry.middle(s) + side * RaceCountry.out_at(s)
			var shut := RaceCountry.room(s) > 13.5 or absf(s - RaceCountry.brook(x)) < 3.4 or absf(s - 1071.0) < 9.0
			for line in RaceCountry.LINES:
				if absf(s - RaceCountry.line_at(line, x)) < 0.9:
					shut = true
			if shut:
				before = Vector3.ZERO
				s += 0.8
				continue
			var post := _on_ground(x, s)
			var tone := Color.WHITE * _rng.randf_range(0.88, 1.0)
			_beam(tool, post - Vector3.UP * 0.3, post + Vector3.UP * 1.06, Vector2(0.07, 0.07), tone)
			if before != Vector3.ZERO:
				_beam(tool, before + Vector3.UP * 1.1, post + Vector3.UP * 1.1, Vector2(0.09, 0.12), tone)
				_beam(tool, before + Vector3.UP * 0.58, post + Vector3.UP * 0.58, Vector2(0.045, 0.09), tone * 0.96)
			before = post
			s += 2.6 / sqrt(1.0 + pow(RaceCountry.bend(s), 2.0))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(0.80, 0.80, 0.77)
	paint.roughness = 0.55
	_show(tool, paint)


## A round, tapering, slightly knobbly length of tree with a sawn end.
func _trunk(tool: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, round: int, bend := Vector3.ZERO, rings := 5) -> void:
	var on := (b - a).normalized()
	var side := on.cross(Vector3.UP if absf(on.y) < 0.9 else Vector3.BACK).normalized()
	var up := side.cross(on)
	var luck := _rng.randf() * 9.0
	var last: Array[Vector3] = []
	for ring in rings + 1:
		var t := float(ring) / rings
		var mid := a.lerp(b, t) + bend * sin(t * PI)
		var r := lerpf(ra, rb, t)
		if absf(on.y) > 0.9 and ring == 0:
			r *= 1.55  # the spread of the roots
		var now: Array[Vector3] = []
		for k in round + 1:
			var angle := TAU * (k % round) / round
			var knob := 1.0 + 0.07 * sin(angle * 3.0 + luck + t * 4.0) + 0.04 * sin(angle * 5.0 - luck)
			now.append(mid + (side * cos(angle) + up * sin(angle)) * r * knob)
		if ring > 0:
			var v0 := (t - 1.0 / rings) * a.distance_to(b) * 0.4
			var v1 := t * a.distance_to(b) * 0.4
			for k in round:
				var u0 := float(k) / round
				var u1 := float(k + 1) / round
				_quad(tool, [last[k], now[k], now[k + 1], last[k + 1]], [Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0)])
		last = now
	for k in round:
		tool.set_uv(Vector2(0.4, 0.4))
		for v: Vector3 in [b + bend * 0.0, last[k + 1], last[k]]:
			tool.add_vertex(v)


func _bales() -> void:
	var square := _tool(true)
	var round := _tool()
	var ends := _tool(true)
	for line in RaceCountry.LINES:
		for part: Array in line.parts:
			if part[2] == &"bales":
				var x: float = part[0] + 1.2
				while x < part[1]:
					var at := _on_ground(x, line.s + 0.55, part[3] * 0.5 - 0.03)
					_box(square, Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.05, 0.05)), at), Vector3(2.34, part[3], 1.15), 0.9, Color.WHITE * _rng.randf_range(0.85, 1.1))
					x += 2.4
	for thing in country.things:
		if thing.kind == &"bale":
			var place := Transform3D(Basis(Vector3.UP, thing.turn), _on_ground(thing.x, thing.s, 0.68))
			var luck := _rng.randf()
			var shade := Color.WHITE * _rng.randf_range(0.8, 1.0)
			var tones: Array[Color] = [shade, shade, shade, shade]
			# Net-wrapped: slack over the shoulders and settled flat underneath.
			var rings := [Vector2(-0.61, 0.66), Vector2(-0.54, 0.735), Vector2(0.0, 0.76), Vector2(0.54, 0.735), Vector2(0.61, 0.66)]
			var turn := func(r: Vector2, k: int) -> Vector3:
				var around := TAU * k / 28.0
				return place * Vector3(r.x, maxf(sin(around) * r.y, -0.73), cos(around) * r.y)
			for k in 28:
				var u := k / 28.0 * 3.0 + luck
				for ring in 4:
					var from: Vector2 = rings[ring]
					var to: Vector2 = rings[ring + 1]
					_quad(round, [turn.call(from, k), turn.call(from, k + 1), turn.call(to, k + 1), turn.call(to, k)] as Array[Vector3],
							[Vector2(from.x, u), Vector2(from.x, u + 0.107), Vector2(to.x, u + 0.107), Vector2(to.x, u)] as Array[Vector2], tones)
				for end: float in [-1.0, 1.0]:
					var rim := Vector2(end * 0.61, 0.66)
					var mid: Vector3 = place * Vector3(end * 0.64, 0, 0)
					var a: Vector3 = turn.call(rim, k + (0 if end > 0.0 else 1))
					var b: Vector3 = turn.call(rim, k + (1 if end > 0.0 else 0))
					# Wound round and round, so the stalks run with the rim.
					_quad(ends, [mid, a, b, mid] as Array[Vector3], [Vector2(0, u), Vector2(0.7, u), Vector2(0.7, u + 0.107), Vector2(0, u + 0.107)] as Array[Vector2],
							[shade * 0.6, shade * 0.9, shade * 0.9, shade * 0.6] as Array[Color])
	_show(ends, _paint("straw", Color(0.9, 0.86, 0.8), 1.6))
	_show(square, _paint("straw"))
	_show(round, _paint("straw", Color(0.95, 0.93, 0.9), 2.0))


# --- Water ------------------------------------------------------------------------------------

func _water() -> void:
	var tool := _tool()
	var x := -RaceCountry.HALF - 24.0
	while x < RaceCountry.HALF + 24.0:
		for strip: Array in [[RaceCountry.brook(x), RaceCountry.brook(x + 3.0), 2.6, -0.16], [1071.0, 1071.0, 11.5, -0.33]]:
			var bank0: float = country.height(x, strip[0] - 14.0 if strip[2] > 5.0 else strip[0] - 3.4)
			var bank1: float = country.height(x + 3.0, strip[1] - 14.0 if strip[2] > 5.0 else strip[1] - 3.4)
			if strip[2] > 5.0:
				bank0 = country.height(x, 1071.0) + 0.55
				bank1 = country.height(x + 3.0, 1071.0) + 0.55
			var a := RaceCountry.world(x, strip[0], bank0 + strip[3])
			var b := RaceCountry.world(x + 3.0, strip[1], bank1 + strip[3])
			var w := Vector3(0, 0, strip[2])
			_quad(tool, [a + w, a - w, b - w, b + w], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		x += 3.0
	var paint := ShaderMaterial.new()
	paint.shader = load("res://race/water.gdshader")
	paint.set_shader_parameter("macro_tex", _macro)
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Trees ------------------------------------------------------------------------------------

const ROW_OF := {"lime": 0, "beech": 1, "oak": 2, "birch": 3}

func _crowns(spots: Array[Transform3D], picks: PackedColorArray, trim := 1.0, pull := 0.0) -> void:
	# Farthest from the start first, so nearer ones are drawn over them.
	var order := range(spots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return spots[a].origin.z < spots[b].origin.z)
	var sorted: Array[Transform3D] = []
	var colours := PackedColorArray()
	for i: int in order:
		sorted.append(spots[i])
		colours.append(picks[i])
	var card := _tool()
	_quad(card, [Vector3(-0.5, 0, 0), Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0), Vector3(0.5, 0, 0)], [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)])
	var paint := ShaderMaterial.new()
	paint.shader = load("res://race/tree.gdshader")
	paint.set_shader_parameter("sheet", load("res://assets/arena/trees_a.webp"))
	paint.set_shader_parameter("trim", trim)
	paint.set_shader_parameter("pull", pull)
	# The cards are turned and set up in the shader, so each length has to say how far its trees reach.
	for node in _spread(card.commit(), sorted, paint, colours, false):
		node.custom_aabb = node.multimesh.get_aabb().grow(16.0)


func _wood() -> void:
	var trunks := _tool()
	var shade := _tool()
	var spots: Array[Transform3D] = []
	var picks := PackedColorArray()
	for thing in country.things:
		if thing.kind != &"trunk" and thing.kind != &"oak":
			continue
		var alone: bool = thing.kind == &"oak"
		var foot := _on_ground(thing.x, thing.s, -0.15)
		var tall := _rng.randf_range(5.5, 8.0) if not alone else 8.5
		var bend := Vector3(_rng.randf_range(-0.35, 0.35), 0, _rng.randf_range(-0.3, 0.3))
		var top := foot + Vector3(_rng.randf_range(-0.6, 0.6), tall, _rng.randf_range(-0.5, 0.5))
		_trunk(trunks, foot, top, thing.r, thing.r * (0.62 if not alone else 0.35), 7, bend, 3)
		for bough in (5 if alone else 3):
			var turn := _rng.randf() * TAU
			var from := foot.lerp(top, _rng.randf_range(0.45, 0.85) if alone else _rng.randf_range(0.62, 0.98)) + bend * 0.4
			_trunk(trunks, from, from + Vector3(cos(turn) * 2.6, _rng.randf_range(1.8, 3.6), sin(turn) * 2.6), thing.r * 0.42, thing.r * 0.12, 4, Vector3(0, -0.2, 0), 2)
		var crown := _rng.randf_range(12.0, 16.0) if not alone else 15.0
		spots.append(Transform3D(Basis.from_scale(Vector3(crown * 0.80, crown, crown * 0.80)), foot + Vector3.UP * (tall * 0.42 if not alone else 1.6)))
		var row: int = [0, 2, 1, 2, 0][_rng.randi() % 5]
		picks.append(Color(_rng.randi() % 6, row, _rng.randf(), _rng.randf_range(0.7, 0.95)))
		# What the crown keeps the sun from.
		for blob in (5 if alone else 3):
			var at := top + Vector3(_rng.randf_range(-3.4, 3.4), _rng.randf_range(0.5, 5.0), _rng.randf_range(-3.4, 3.4))
			_leaf_shadow(shade, at, _rng.randf_range(1.2, 2.3))
	_show(trunks, _paint("bark", Color.WHITE, 1.0, "bark_n"))
	var plain := StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	for node in _show(shade, plain):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_crowns(spots, picks, 0.80)


func _leaf_shadow(tool: SurfaceTool, at: Vector3, r: float) -> void:
	for i in 16:
		var spot := at + Vector3(_rng.randfn(0, 0.55), _rng.randfn(0, 0.4), _rng.randfn(0, 0.55)) * r
		var a := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-1, 1)).normalized() * r * 0.36
		var b := a.cross(Vector3.UP + Vector3(_rng.randf(), 0, _rng.randf())).normalized() * r * 0.36
		for v: Vector3 in [spot - a, spot + b, spot + a]:
			tool.set_uv(Vector2.ZERO)
			tool.add_vertex(v)


## Hedgerow oaks and copses between here and the fog.
func _far_trees() -> void:
	var spots: Array[Transform3D] = []
	var picks := PackedColorArray()
	var add := func(x: float, s: float, tall: float, small := false) -> void:
		spots.append(Transform3D(Basis.from_scale(Vector3(tall * 0.72, tall, tall * 0.72)), _on_ground(x, s, -0.5 - tall * 0.03)))
		picks.append(Color(_rng.randi() % 6, [0, 2, 1, 2, 3][_rng.randi() % 5], _rng.randf(), _rng.randf_range(0.75, 1.0)))
	for side: float in [-1.0, 1.0]:
		var s := -60.0
		while s < 1330.0:
			if not RaceCountry.in_wood(s):
				add.call(side * _rng.randf_range(RaceCountry.HALF + 3.0, RaceCountry.HALF + 7.0), s, _rng.randf_range(7.0, 13.0))
			s += _rng.randf_range(9.0, 48.0)
	# The wood goes on to both sides.
	for i in 170:
		var side := -1.0 if i % 2 == 0 else 1.0
		add.call(side * (RaceCountry.HALF + 10.0 + 150.0 * pow(_rng.randf(), 1.6)), _rng.randf_range(684.0, 826.0), _rng.randf_range(11.0, 17.0))
	# Along the edges of the fields drawn in land.gdshader.
	for i in (260 if light else 460):
		var cell := Vector2(_rng.randi_range(-7, 7), _rng.randi_range(-17, 2))
		var along := _rng.randf()
		var q := (cell + (Vector2(along, 0) if _rng.randf() < 0.5 else Vector2(0, along))) * Vector2(150.0, 115.0)
		var p := Vector2(0.97 * q.x + 0.24 * q.y, -0.24 * q.x + 0.97 * q.y)
		if absf(p.x) > RaceCountry.HALF + 14.0 and -p.y > -120.0:
			add.call(p.x, -p.y, _rng.randf_range(6.0, 14.0))
	for i in 26:
		var middle := Vector2(_rng.randf_range(90.0, 600.0) * (1.0 if _rng.randf() < 0.5 else -1.0), _rng.randf_range(100.0, 1900.0))
		for k in 9:
			add.call(middle.x + _rng.randfn(0, 14.0), middle.y + _rng.randfn(0, 9.0), _rng.randf_range(9.0, 15.0))
	_crowns(spots, picks)
	var bushes: Array[Transform3D] = []
	var tones := PackedColorArray()
	for side: float in [-1.0, 1.0]:
		# Thorns and elders that have got away along the hedge, or it stands there like a wall.
		var s := -30.0
		while s < 1290.0:
			var tall := _rng.randf_range(3.0, 4.6) if _rng.randf() < 0.75 else _rng.randf_range(4.6, 6.5)
			bushes.append(Transform3D(Basis.from_scale(Vector3(tall * 1.15, tall, tall)), _on_ground(side * (RaceCountry.HALF - _rng.randf_range(-0.1, 0.9)), s, -0.26 * tall)))
			tones.append(Color(_rng.randi() % 6, [0, 2, 1, 2][_rng.randi() % 4], _rng.randf(), _rng.randf_range(0.42, 0.72)))
			s += _rng.randf_range(1.6, 5.2) * (1.6 if light else 1.0)
	_crowns(bushes, tones, 1.0, 2.2)


# --- Churches ---------------------------------------------------------------------------------

func _churches() -> void:
	var stone := _tool(true)
	var roof := _tool(true)
	var dark := _tool(true)
	_church(stone, roof, dark, Vector3(0, 0, -1354.0), 0.0, 27.0, 1.25)
	_church(stone, roof, dark, Vector3(-14, 0, 62.0), PI, 0.0)
	for house: Array in [[-58, 1262, 0.3], [-49, 1300, -0.2], [54, 1276, -0.5], [63, 1312, 0.4], [46, 1330, 0.1], [-62, 1336, 0.8]]:
		_cottage(stone, roof, dark, house[0], house[1], house[2])
	# The wall round the churchyard, and the stones in it.
	var graves := _tool(true)
	for i in 42:
		var x := _rng.randf_range(-30.0, 30.0)
		var s := _rng.randf_range(1326.0, 1352.0)
		if absf(x) < 8.0:
			continue
		var tall := _rng.randf_range(0.7, 1.2)
		var lean := Basis(Vector3.UP, _rng.randf_range(-0.25, 0.25)) * Basis(Vector3.BACK, _rng.randf_range(-0.12, 0.12)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.14, 0.14))
		_headstone(graves, Transform3D(lean, _on_ground(x, s, -0.15)), _rng.randf_range(0.42, 0.62), tall, _rng.randf_range(0.0, 0.30), Color.WHITE * _rng.randf_range(0.55, 1.0))
	_show(graves, _paint("church"))
	_show(stone, _paint("church", Color.WHITE, 0.42))
	_show(roof, _paint("slates", Color.WHITE, 0.45))
	var night := StandardMaterial3D.new()
	night.albedo_color = Color(0.035, 0.037, 0.042)
	night.roughness = 0.35
	_show(dark, night)


## A slab with a rounded head. The scan is stretched wide over it, so that it reads as one stone and not as masonry.
func _headstone(tool: SurfaceTool, at: Transform3D, wide: float, tall: float, crown: float, shade: Color) -> void:
	var thick := 0.055
	var from := Vector2(_rng.randf(), _rng.randf())
	var steps := 8
	var colours: Array[Color] = [shade, shade, shade, shade]
	var last := Vector2.ZERO
	for i in steps + 1:
		var u := lerpf(-1.0, 1.0, float(i) / steps)
		var here := Vector2(u * wide * 0.5, tall - crown * wide * 2.0 * (1.0 - sqrt(maxf(1.0 - u * u * 0.96, 0.0))))
		if i > 0:
			for face: float in [1.0, -1.0]:
				var a := last if face > 0.0 else here
				var b := here if face > 0.0 else last
				var corners: Array[Vector3] = [at * Vector3(a.x, 0, thick * face), at * Vector3(a.x, a.y, thick * face), at * Vector3(b.x, b.y, thick * face), at * Vector3(b.x, 0, thick * face)]
				_quad(tool, corners, [from + Vector2(a.x, 0) * 0.2, from + Vector2(a.x, -a.y) * 0.2, from + Vector2(b.x, -b.y) * 0.2, from + Vector2(b.x, 0) * 0.2] as Array[Vector2], colours)
			_quad(tool, [at * Vector3(last.x, last.y, thick), at * Vector3(last.x, last.y, -thick), at * Vector3(here.x, here.y, -thick), at * Vector3(here.x, here.y, thick)] as Array[Vector3], [from, from + Vector2(0.02, 0), from + Vector2(0.02, 0.02), from + Vector2(0, 0.02)] as Array[Vector2], colours)
		last = here


func _church(stone: SurfaceTool, roof: SurfaceTool, dark: SurfaceTool, at: Vector3, turn: float, spire: float, size := 1.0) -> void:
	at.y = country.height(at.x, -at.z) - 0.4
	var place := Transform3D(Basis(Vector3.UP, turn) * size, at)
	var box := func(tool: SurfaceTool, spot: Vector3, size: Vector3, shade := 1.0) -> void:
		_box(tool, place * Transform3D(Basis(), spot), size, 1.0, Color(shade, shade, shade))
	# The tower in three stages, each a little narrower, with a string course at every step.
	box.call(stone, Vector3(0, 6.0, 0), Vector3(8.0, 12.0, 8.0))
	box.call(stone, Vector3(0, 12.15, 0), Vector3(8.4, 0.35, 8.4), 1.15)
	box.call(stone, Vector3(0, 16.0, 0), Vector3(7.6, 8.0, 7.6))
	box.call(stone, Vector3(0, 20.1, 0), Vector3(8.0, 0.35, 8.0), 1.15)
	box.call(stone, Vector3(0, 23.4, 0), Vector3(7.2, 6.8, 7.2))
	box.call(stone, Vector3(0, 26.9, 0), Vector3(7.9, 0.45, 7.9), 1.15)
	for side in 4:
		var around := Basis(Vector3.UP, side * PI / 2.0)
		for i in 5:
			_box(stone, place * Transform3D(around, around * Vector3(-3.0 + i * 1.5, 27.6, 3.6)), Vector3(0.85, 1.0, 0.4), 1.0)
		for edge: float in [-1.0, 1.0]:
			# Clasping buttresses, stepping in as they go up.
			_box(stone, place * Transform3D(around, around * Vector3(edge * 3.55, 5.5, 4.35)), Vector3(0.95, 11.0, 0.9), 1.0)
			_box(stone, place * Transform3D(around, around * Vector3(edge * 3.45, 14.0, 4.1)), Vector3(0.85, 7.0, 0.6), 1.0)
			_arch(dark, place * Transform3D(around, around * Vector3(edge * 1.35, 21.3, 3.64)), 1.05, 3.6)
		_arch(dark, place * Transform3D(around, around * Vector3(0, 14.5, 3.84)), 0.8, 2.4)
		_box(stone, place * Transform3D(around, around * Vector3(3.5, 28.6, 3.5)), Vector3(0.6, 3.0, 0.6), 1.0)
	_arch(dark, place * Transform3D(Basis(), Vector3(0, 0.6, 4.05)), 2.2, 4.4)
	_arch(dark, place * Transform3D(Basis(), Vector3(0, 6.8, 4.05)), 2.4, 4.6)
	if spire > 0.0:
		var last: Array[Vector3] = []
		for k in 9:
			var angle := TAU * (k + 0.5) / 8.0
			last.append(Vector3(cos(angle), 0, sin(angle)) * 3.5 + Vector3.UP * 27.0)
		var tip := Vector3.UP * (27.0 + spire)
		for band in 6:
			var t0 := band / 6.0
			var t1 := (band + 1) / 6.0
			var tone := Color.WHITE * (1.0 if band % 2 == 0 else 0.93)
			for k in 8:
				_quad(stone, [place * last[k + 1].lerp(tip, t0), place * last[k + 1].lerp(tip, t1), place * last[k].lerp(tip, t1), place * last[k].lerp(tip, t0)],
						[Vector2(k * 2.7, spire * (1 - t0)), Vector2(k * 2.7, spire * (1 - t1)), Vector2(k * 2.7 + 2.7 * (1 - t1), spire * (1 - t1)), Vector2(k * 2.7 + 2.7 * (1 - t0), spire * (1 - t0))], [tone, tone, tone, tone])
		_box(dark, place * Transform3D(Basis(), tip + Vector3.UP * 0.8), Vector3(0.09, 2.2, 0.09))
		_box(dark, place * Transform3D(Basis(), tip + Vector3.UP * 1.3), Vector3(0.9, 0.09, 0.09))
	# Nave and aisles behind it.
	box.call(stone, Vector3(0, 4.6, -16.0), Vector3(8.6, 9.2, 24.0))
	box.call(stone, Vector3(0, 2.6, -16.0), Vector3(16.5, 5.2, 20.0))
	_gable(roof, stone, place * Transform3D(Basis(), Vector3(0, 9.2, -16.0)), Vector3(9.4, 5.2, 24.4))
	for edge: float in [-1.0, 1.0]:
		var a := Vector3(edge * 8.7, 5.0, -5.8)
		var b := Vector3(edge * 4.3, 7.4, -5.8)
		var long := Vector3(0, 0, -20.4)
		var corners: Array[Vector3] = [place * a, place * b, place * (b + long), place * (a + long)]
		if edge > 0.0:
			corners.reverse()
		_quad(roof, corners, [Vector2(0, 5), Vector2(0, 0), Vector2(20, 0), Vector2(20, 5)])
		_arch(dark, place * Transform3D(Basis(), Vector3(edge * 6.2, 1.4, -5.95)), 1.2, 2.6)
		for i in 5:
			_arch(dark, place * Transform3D(Basis(Vector3.UP, edge * PI / 2.0), Vector3(edge * 8.3, 1.4, -8.0 - i * 4.0)), 1.3, 2.8)


## A pointed window or door, a finger's width before the wall.
func _arch(tool: SurfaceTool, at: Transform3D, wide: float, tall: float) -> void:
	var rim: Array[Vector3] = [Vector3(-wide / 2, 0, 0), Vector3(-wide / 2, tall * 0.62, 0), Vector3(-wide * 0.36, tall * 0.82, 0), Vector3(0, tall, 0),
		Vector3(wide * 0.36, tall * 0.82, 0), Vector3(wide / 2, tall * 0.62, 0), Vector3(wide / 2, 0, 0)]
	for i in rim.size() - 1:
		tool.set_uv(Vector2.ZERO)
		for v: Vector3 in [Vector3(0, tall * 0.4, 0), rim[i], rim[i + 1]]:
			tool.add_vertex(at * v)
	tool.set_uv(Vector2.ZERO)
	for v: Vector3 in [Vector3(0, tall * 0.4, 0), rim[-1], rim[0]]:
		tool.add_vertex(at * v)


func _gable(roof: SurfaceTool, stone: SurfaceTool, at: Transform3D, size: Vector3) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var slant := Vector2(x, size.y).length()
	for edge: float in [-1.0, 1.0]:
		var corners: Array[Vector3] = [at * Vector3(edge * (x + 0.25), -0.25, z), at * Vector3(0, size.y, z), at * Vector3(0, size.y, -z), at * Vector3(edge * (x + 0.25), -0.25, -z)]
		if edge > 0.0:
			corners.reverse()
		_quad(roof, corners, [Vector2(0, slant), Vector2(0, 0), Vector2(size.z, 0), Vector2(size.z, slant)])
		stone.set_color(Color.WHITE)
		var end: Array[Vector3] = [Vector3(-x + 0.4, 0, edge * (z - 0.25)), Vector3(0, size.y - 0.2, edge * (z - 0.25)), Vector3(x - 0.4, 0, edge * (z - 0.25))]
		if edge < 0.0:
			end.reverse()
		for v in end:
			stone.set_uv(Vector2(v.x, -v.y))
			stone.add_vertex(at * v)


func _cottage(stone: SurfaceTool, roof: SurfaceTool, dark: SurfaceTool, x: float, s: float, turn: float) -> void:
	var place := Transform3D(Basis(Vector3.UP, turn + PI / 2.0), _on_ground(x, s, -0.5))
	_box(stone, place * Transform3D(Basis(), Vector3(0, 2.6, 0)), Vector3(6.4, 5.2, 11.0), 1.0, Color.WHITE * _rng.randf_range(0.85, 1.25))
	_gable(roof, stone, place * Transform3D(Basis(), Vector3(0, 5.2, 0)), Vector3(6.6, 3.4, 11.4))
	for end: float in [-1.0, 1.0]:
		_box(stone, place * Transform3D(Basis(), Vector3(0, 9.0, end * 4.7)), Vector3(0.8, 2.0, 1.2), 1.0, Color.WHITE * 0.8)
		for row in 2:
			for i in 3:
				_box(dark, place * Transform3D(Basis(), Vector3(end * 3.2, 1.6 + row * 2.3, -3.4 + i * 3.4)), Vector3(0.06, 1.1, 0.95))


# --- People -----------------------------------------------------------------------------------

func _people() -> void:
	var places: Array[Vector2] = []
	var beside := func(side: float, s: float, back: float) -> void:
		places.append(Vector2(RaceCountry.middle(s) + side * (RaceCountry.out_at(s) + 0.7 + back), s))
	for i in 170:
		beside.call(-1.0 if i % 2 == 0 else 1.0, 1312.0 - 74.0 * pow(_rng.randf(), 1.5), 3.6 * pow(_rng.randf(), 2.0))
	for i in 24:
		places.append(Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(1308.0, 1318.0)))
	for i in 46:
		beside.call(-1.0 if i % 2 == 0 else 1.0, _rng.randf_range(-14.0, 40.0), 5.0 * pow(_rng.randf(), 2.0))
	# Whoever walked out to a fence stands at the rail beside it, most of them at the big ones.
	for line in RaceCountry.LINES:
		if RaceCountry.room(line.s) > 13.5:
			continue
		var tall: float = line.parts.map(func(p: Array) -> float: return p[3]).max()
		for i in roundi(lerpf(3.0, 22.0, smoothstep(1.2, 1.75, tall))):
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			var x: float = line.mid + side * RaceCountry.room(line.s)
			beside.call(side, RaceCountry.line_at(line, x) + _rng.randf_range(2.0, 14.0) * (1.0 if _rng.randf() < 0.7 else -1.0), 2.6 * pow(_rng.randf(), 2.0))
	places.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
	var spots: Array[Transform3D] = []
	var picks := PackedColorArray()
	for at in places:
		spots.append(Transform3D(Basis.from_scale(Vector3(1.328, 2.0, 1.328) * _rng.randf_range(0.88, 0.98)), _on_ground(at.x, at.y, -0.03)))
		picks.append(Color([18, 19, 20, 22, 24, 25, 26][_rng.randi() % 7], _rng.randf(), _rng.randf_range(0.8, 1.05), 0))
	crowd = ShaderMaterial.new()
	crowd.shader = load("res://assets/arena/people.gdshader")
	crowd.set_shader_parameter("sheet", load("res://assets/arena/people.webp"))
	crowd.set_shader_parameter("dye", load("res://assets/arena/people_dye.webp"))
	crowd.set_shader_parameter("evening", 1.0)
	crowd.set_shader_parameter("light", Vector3(0.82, 0.84, 0.88))
	crowd.set_shader_parameter("clapping", 0.2)
	var card := _tool()
	_quad(card, [Vector3(-0.5, 0, 0), Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0), Vector3(0.5, 0, 0)], [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)])
	_spread(card.commit(), spots, crowd, picks, false, true, 380.0)


## Red on the right, white on the left: the start, the last fence and the finish.
func _flags() -> void:
	var poles := _tool()
	var cloth := _tool()
	for pair: Array in [[-8.0, 1296.0], [8.0, 1296.0], [-10.6, 1239.4], [10.6, 1239.4], [-13.0, 0.0], [13.0, 0.0]]:
		var foot := _on_ground(pair[0], pair[1])
		_beam(poles, foot, foot + Vector3.UP * 3.4, Vector2(0.05, 0.05), Color(1.3, 1.3, 1.25))
		var c := Color(0.62, 0.035, 0.03) if pair[0] > 0.0 else Color(0.82, 0.82, 0.78)
		var a := foot + Vector3(0.03, 3.35, 0)
		for i in 4:
			var u := Vector3(0.2, -0.02, 0.05 * (1 if i % 2 == 0 else -1))
			_quad(cloth, [a + Vector3.DOWN * 0.55, a, a + u, a + u + Vector3.DOWN * 0.55], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [c, c, c, c])
			a += u
	# At the ends of every fence, small ones, to be ridden between.
	for line in RaceCountry.LINES:
		if RaceCountry.room(line.s) > 13.5 or absf(line.s - 1240.0) < 1.0:
			continue
		for side: float in [-1.0, 1.0]:
			var x: float = line.mid + side * RaceCountry.room(line.s) * line.square
			var foot := _on_ground(x, RaceCountry.line_at(line, x) - 0.2)
			_beam(poles, foot, foot + Vector3.UP * 2.3, Vector2(0.045, 0.045), Color(1.3, 1.3, 1.25))
			var c := Color(0.62, 0.035, 0.03) if side > 0.0 else Color(0.86, 0.86, 0.82)
			var a := foot + Vector3(0, 2.28, 0)
			for i in 3:
				var u := Vector3(0.17 * side, -0.02, 0.05 * (1 if i % 2 == 0 else -1))
				_quad(cloth, [a + Vector3.DOWN * 0.36, a, a + u, a + u + Vector3.DOWN * 0.36], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [c, c, c, c])
				a += u
	_show(poles, _paint("timber"), false, true, 340.0)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.9
	_show(cloth, paint, false, true, 340.0)
