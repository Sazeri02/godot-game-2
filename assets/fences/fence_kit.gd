class_name FenceKit
extends RefCounted
## Finished show jump art, in metres. Ground-level origin, except poles and planks (centred, along X).

const PARTS := "res://assets/fences/fence_parts.glb"
const PLANTING := "res://assets/fences/planting.webp"
const SHOW_WALL := "res://assets/fences/show_wall.webp"
const STANDARD_HEIGHT := 1.75
const STYLES := {"vertical": "WingPicket", "planks": "WingPicket", "oxer": "WingLattice", "triple": "WingLattice", "wall": "WingColumn"}
## Three sets of poles, as one course builder brings on one lorry: navy, red and dark green, each with white.
## A fence whose accent is one of these gets the whole look. Accents differ a hair so that each can be told apart.
const THEMES: Array[Dictionary] = [
	{"accent": Color(0.020, 0.045, 0.17), "wing": "WingLattice"},
	{"accent": Color(0.55, 0.020, 0.030), "wing": "WingPicket"},
	{"accent": Color(0.020, 0.115, 0.070), "wing": "WingColumn"},
	{"accent": Color(0.53, 0.018, 0.028), "wing": "WingLattice"},
	{"accent": Color(0.022, 0.050, 0.18), "wing": "WingPicket"},
	{"accent": Color(0.022, 0.120, 0.075), "wing": "WingLattice"},
	{"accent": Color(0.56, 0.022, 0.032), "wing": "WingColumn"},
]
const PLACE_PARTS := "res://assets/fences/place_parts.glb"
## What a place builds its fences from, where it isn't the show's own lorry: poles, a stand for each fence, what lies
## under an oxer, and the wall. `plain` is the pole between its painted bands.
const PLACES := {
	"square": {"post": "OldOak", "plain": Color(0.74, 0.68, 0.55), "wall": "res://race/art/stone.jpg", "tint": Color(1.25, 1.10, 0.88), "cap": Color(0.50, 0.26, 0.15), "foot": Color(0.52, 0.46, 0.37), "themes": [
		{"accent": Color(0.30, 0.040, 0.035), "wing": "SquareBarrel"}, {"accent": Color(0.52, 0.27, 0.040), "wing": "SquareCrates"}, {"accent": Color(0.045, 0.13, 0.085), "wing": "SquareWheel"},
		{"accent": Color(0.31, 0.042, 0.035), "wing": "SquareCrates"}, {"accent": Color(0.53, 0.28, 0.042), "wing": "SquareWheel"}, {"accent": Color(0.047, 0.135, 0.087), "wing": "SquareBarrel"}]},
	"beach": {"post": "Bare", "plain": Color(0.55, 0.49, 0.41), "under": "BeachUnder", "wall": "res://assets/fences/wall_sleepers.jpg", "tint": Color(1.1, 1.0, 0.92), "cap": Color(0.42, 0.36, 0.29), "foot": Color(0.24, 0.20, 0.16), "themes": [
		{"accent": Color(0.075, 0.17, 0.25), "wing": "BeachSpars"}, {"accent": Color(0.50, 0.11, 0.045), "wing": "BeachBoat"}, {"accent": Color(0.66, 0.65, 0.60), "wing": "BeachPots"},
		{"accent": Color(0.080, 0.175, 0.255), "wing": "BeachBoat"}, {"accent": Color(0.51, 0.115, 0.047), "wing": "BeachSpars"}, {"accent": Color(0.67, 0.655, 0.605), "wing": "BeachPots"}, {"accent": Color(0.078, 0.172, 0.258), "wing": "BeachSpars"}]},
	"lake": {"post": "OldOak", "plain": Color(0.80, 0.80, 0.78), "under": "LakeUnder", "wall": "res://assets/fences/wall_snow.jpg", "tint": Color(1, 1, 1), "cap": Color(0.86, 0.89, 0.94), "foot": Color(0.80, 0.84, 0.90), "themes": [
		{"accent": Color(0.50, 0.018, 0.024), "wing": "LakeSkis"}, {"accent": Color(0.33, 0.17, 0.075), "wing": "LakeLogs"}, {"accent": Color(0.51, 0.020, 0.026), "wing": "LakeSledge"},
		{"accent": Color(0.025, 0.085, 0.055), "wing": "LakeSkis"}, {"accent": Color(0.52, 0.022, 0.028), "wing": "LakeLogs"}, {"accent": Color(0.34, 0.175, 0.077), "wing": "LakeSledge"}, {"accent": Color(0.505, 0.019, 0.025), "wing": "LakeSkis"}]},
}
const BLOOMS: Array[Color] = [Color(0.80, 0.10, 0.16), Color(0.95, 0.62, 0.12), Color(0.86, 0.36, 0.55), Color(0.50, 0.30, 0.72)]

## Off where the venue puts something bigger beside its fences.
static var small_planters := true
## One of PLACES, or nothing for the show's own fences. The arena sets it before it builds.
static var place := ""

static var _parts := {}
static var _wear: NoiseTexture2D


## One upright with its wing reaching out along +X; turn it round for the left side.
## `rails` lists the heights that need a cup. The far side of a spread may be a bare post.
static func standard(accent: Color, style := "vertical", rails: Array = [], front := true) -> Node3D:
	var theme := _theme(accent)
	var node: MeshInstance3D
	if front or place not in PLACES:
		node = _part(theme.get("wing", STYLES.get(style, "WingPicket")), accent)
	else:
		node = _part("Post" + PLACES[place].post, accent)
	for height: float in rails:
		var cup := _part("Cup", accent)
		cup.position = Vector3(-0.06, height - 0.05, 0)
		node.add_child(cup)
	return node


## `luck` (0 to 1) decides how worn this one is, and now and then it comes from another set altogether.
static func pole(width: float, accent: Color, bands := 9, luck := 0.5) -> Mesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.05
	mesh.height = width
	mesh.radial_segments = 14
	mesh.rings = 2
	return _lie_down(mesh, _paint(accent, width, float(bands), 0.0, 0.0, luck))


## `size` is (depth, height).
static func plank(width: float, size: Vector2, accent: Color, luck := 0.5) -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, size.y, size.x)
	mesh.material = _paint(accent, width, 1.0, 1.0, size.y / 2.0, luck)
	return mesh


## A show wall: boards painted as brickwork on a plinth, capped with loose blocks, `top` metres high.
static func wall(width: float, top: float, accent: Color) -> Node3D:
	var root := Node3D.new()
	var here: Dictionary = PLACES.get(place, {})
	var body := _part("WallBody", accent)
	body.position.y = 0.16
	body.scale = Vector3(width, top - 0.24, 1)
	root.add_child(body)
	var mesh := body.mesh
	for s in mesh.get_surface_count():
		var brick := (mesh.surface_get_material(s) as BaseMaterial3D).duplicate() as BaseMaterial3D
		brick.albedo_texture = load(here.get("wall", SHOW_WALL))
		brick.albedo_color = here.get("tint", brick.albedo_color)
		brick.normal_enabled = false
		brick.uv1_scale = Vector3(width, top - 0.24, 1)
		body.set_surface_override_material(s, brick)
	_block(root, Vector3(width + 0.06, 0.16, 0.38), 0.08, here.get("foot", Color(0.62, 0.60, 0.54)), 0.85)
	# The top comes apart: separate blocks, none sitting quite true.
	var count := maxi(1, roundi((width + 0.06) / 0.42))
	var each := (width + 0.06) / count
	for i in count:
		var x := -(width + 0.06) / 2.0 + (i + 0.5) * each
		var settle := 0.004 * sin(i * 7.3)
		for piece: Array in [[Vector3(each - 0.014, 0.075, 0.39), top - 0.044, here.get("cap", Color(0.80, 0.77, 0.68))], [Vector3(each - 0.05, 0.028, 0.30), top + 0.004, here.get("cap", accent)]]:
			_block(root, piece[0], piece[1] + settle, piece[2], 0.5)
			(root.get_child(-1) as Node3D).position.x = x
	return root


static func planter(style := 0, accent := Color(0.05, 0.13, 0.30)) -> Node3D:
	var bloom: Color = _theme(accent).get("bloom", BLOOMS[style % BLOOMS.size()])
	return _part("Urn" if style % 2 else "Planter", accent, bloom)


## Clipped hedge and flowers for under a front rail, `width` metres long.
static func hedge(width: float, style := 0) -> Node3D:
	var root := Node3D.new()
	var count := maxi(1, roundi(width / 0.9))
	for i in count:
		var piece := _part(PLACES.get(place, {}).get("under", "HedgeLow"), Color.WHITE, BLOOMS[style % BLOOMS.size()])
		piece.position.x = (i + 0.5) * width / count - width / 2.0
		piece.rotation.y = PI * (i % 2)
		root.add_child(piece)
	return root


## Origin at the foot of the flag stick; the cloth flies toward +X.
static func flag(is_red: bool) -> Node3D:
	return _part("FlagPart", Color(0.62, 0.02, 0.03) if is_red else Color(0.94, 0.93, 0.89))


## Faces +Z, toward the rider.
static func number_board(text: String, accent := Color(0.05, 0.13, 0.30)) -> Node3D:
	var root := _part("NumberBoard", accent)
	var label := Label3D.new()
	label.text = text
	label.font = load("res://ui/fonts/besley_800.tres")
	label.font_size = 128 if text.length() < 2 else 92
	label.pixel_size = 0.0026
	label.outline_size = 0
	label.modulate = Color(0.02, 0.03, 0.06)
	label.position = Vector3(0, 0.32, 0.022)
	label.rotation.x = -0.12
	label.shaded = true
	root.add_child(label)
	return root


## Joins everything still inside `root` into a few meshes, so a dressed fence costs a handful of draw calls.
## Rails keep their own nodes because they can fall. Call it once, when the fence is complete.
static func gather(root: Node3D) -> void:
	var tools := {}
	var materials := {}
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if node.mesh is not ArrayMesh or _is_loose(node, root):
			continue
		var place := _place_in(node, root)
		var kept := false
		for s in node.mesh.get_surface_count():
			var look := node.get_active_material(s) as BaseMaterial3D
			if not look or look.uv1_scale != Vector3.ONE:
				kept = true
				continue
			var key := "%s %s %s" % [look.albedo_texture, look.transparency, look.shading_mode]
			if key not in tools:
				tools[key] = SurfaceTool.new()
				materials[key] = _shared(look)
			var arrays := node.mesh.surface_get_arrays(s)
			var colours := PackedColorArray()
			colours.resize(arrays[Mesh.ARRAY_VERTEX].size())
			colours.fill(look.albedo_color)
			arrays[Mesh.ARRAY_COLOR] = colours
			arrays[Mesh.ARRAY_TANGENT] = null
			var piece := ArrayMesh.new()
			piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			(tools[key] as SurfaceTool).append_from(piece, 0, place)
		if not kept:
			# Labels sit under their board, so keep the node and drop only its mesh.
			node.mesh = null
	for key: String in tools:
		var joined := MeshInstance3D.new()
		joined.mesh = (tools[key] as SurfaceTool).commit()
		joined.material_override = materials[key]
		if materials[key] is BaseMaterial3D and materials[key].shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			joined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(joined)


static func _is_loose(node: Node, root: Node) -> bool:
	while node != root:
		if node is RigidBody3D:
			return true
		node = node.get_parent()
	return false


static func _place_in(node: Node3D, root: Node3D) -> Transform3D:
	var place := node.transform
	var above := node.get_parent() as Node3D
	while above != root:
		place = above.transform * place
		above = above.get_parent() as Node3D
	return place


## The same material with its colour moved to the vertices.
static func _shared(look: BaseMaterial3D) -> Material:
	# White paint and plain colours alike; brick and leaves keep their own pictures.
	if (not look.albedo_texture or look.resource_name == "KitWhite") and look.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not look.transparency:
		var worn := ShaderMaterial.new()
		worn.shader = load("res://assets/fences/weathered.gdshader")
		worn.set_shader_parameter("wear", _wear_picture())
		return worn
	var material := look.duplicate() as BaseMaterial3D
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.normal_enabled = false
	if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not look.albedo_texture:
		material.metallic = 0.0
		material.roughness = 0.5
	return material


## The sets of poles in use here.
static func themes() -> Array:
	return PLACES[place].themes if place in PLACES else THEMES


static func _theme(accent: Color) -> Dictionary:
	for theme: Dictionary in themes():
		if accent.is_equal_approx(theme.accent):
			return theme
	return {}


static func _part(title: String, accent: Color, bloom := Color.WHITE) -> MeshInstance3D:
	if _parts.is_empty():
		_open(PARTS)
	if title not in _parts:
		_open(PLACE_PARTS)
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = _parts[title]
	if title in ["Cup", "FlagPart"]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var theme := _theme(accent)
	for s in node.mesh.get_surface_count():
		var material := node.mesh.surface_get_material(s) as BaseMaterial3D
		var second: Color = theme.get("second", accent)
		if bloom == Color.WHITE:
			bloom = theme.get("bloom", bloom)
		var tint: Variant = {"Accent": accent, "Second": second, "Bloom": bloom}.get(material.resource_name)
		if tint != null:
			material = material.duplicate()
			material.albedo_color = tint
			node.set_surface_override_material(s, material)
		if material.resource_name in ["Planting", "Bloom"]:
			# Leaves and petals let the sun through.
			# Leaves and blossom pictured from scanned plants, over the drawn ones inside the model.
			material = material.duplicate()
			material.albedo_texture = load(PLANTING)
			material.backlight_enabled = true
			material.backlight = Color(0.26, 0.27, 0.17)
			node.set_surface_override_material(s, material)
		if title == "FlagPart":
			# Flags are mirrored to fly outward, which turns their normals inside out; thin cloth needs no shading.
			material = material.duplicate()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			node.set_surface_override_material(s, material)
	return node


static func _open(kit: String) -> void:
	var scene: Node = (load(kit) as PackedScene).instantiate()
	for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		_parts[String(found.name)] = found.mesh
	scene.free()


static func _wear_picture() -> NoiseTexture2D:
	if not _wear:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.02
		_wear = NoiseTexture2D.new()
		_wear.width = 256
		_wear.height = 256
		_wear.seamless = true
		_wear.noise = noise
	return _wear


static func _paint(accent: Color, width: float, bands: float, is_plank: float, half_height: float, luck := 0.5) -> ShaderMaterial:
	_wear_picture()
	if luck > 0.9:
		accent = themes()[int(luck * 997.0) % themes().size()].accent
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/fences/pole.gdshader")
	m.set_shader_parameter("accent", accent)
	m.set_shader_parameter("second", _theme(accent).get("second", accent))
	if place in PLACES:
		m.set_shader_parameter("plain", PLACES[place].plain)
	m.set_shader_parameter("bands", bands)
	m.set_shader_parameter("half_width", width / 2.0)
	m.set_shader_parameter("plank", is_plank)
	m.set_shader_parameter("half_height", maxf(half_height, 0.01))
	m.set_shader_parameter("wear", _wear)
	m.set_shader_parameter("luck", luck)
	return m


## Capsules stand upright; rails lie along X.
static func _lie_down(source: PrimitiveMesh, material: Material) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.append_from(source, 0, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO))
	tool.set_material(material)
	return tool.commit()


static func _block(parent: Node3D, size: Vector3, y: float, colour: Color, roughness: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	mesh.material = m
	var node := MeshInstance3D.new()
	# As a plain mesh, so that gather() wears it down with the rest of the fence.
	var tool := SurfaceTool.new()
	tool.append_from(mesh, 0, Transform3D())
	tool.set_material(m)
	node.mesh = tool.commit()
	node.position.y = y
	parent.add_child(node)
