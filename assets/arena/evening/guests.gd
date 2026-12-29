@tool
class_name Guests
extends RefCounted
## The people nearest the ring: twelve scanned figures, each in many poses, drawn a row at a time.

const HERE := "res://assets/arena/evening/"
const CORNERS := 2754
const KINDS := 12
## Holds a coat over the arm and never sits.
const ON_FOOT := 9

static var _body: ArrayMesh


## `spots`: where their feet are, +Z the way they face. `picks`: person, random number, brightness, 1 standing.
static func row(parent: Node3D, spots: Array, picks: Array[Color], look: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(HERE + "guests.gdshader")
	material.set_shader_parameter("poses", load(HERE + "guest_poses.res"))
	material.set_shader_parameter("corners", load(HERE + "guest_corners.res"))
	material.set_shader_parameter("colours", load(HERE + "guests.webp"))
	material.set_shader_parameter("dye", load(HERE + "guests_dye.webp"))
	for event in ["event", "before"]:
		material.set_shader_parameter(event, Vector4(0, 0, -99, 0))
	for key: String in look:
		material.set_shader_parameter(key, look[key])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _mesh()
	many.instance_count = spots.size()
	var box := AABB(spots[0].origin, Vector3.ZERO)
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
		many.set_instance_custom_data(i, picks[i])
		box = box.expand(spots[i].origin)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = box.grow(1.0).merge(AABB(box.position, box.size + Vector3.UP * 2.3))
	parent.add_child(node)
	return material


## Only a count of corners. The shader finds each one's place.
static func _mesh() -> ArrayMesh:
	if _body == null:
		var places := PackedVector3Array()
		places.resize(CORNERS)
		for i in CORNERS:
			places[i] = Vector3(i % 3, i % 2, 0)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = places
		_body = ArrayMesh.new()
		_body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _body
