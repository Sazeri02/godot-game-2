@tool
class_name YardLife
extends Node3D
## Whoever is not simply watching: the two on the gate with their dogs, and people going somewhere.

const HERE := "res://assets/arena/evening/"
## The bays of the rail that had no board: middle, the way it faces, length, and which board hangs there.
const BAYS := [
	[Vector3(-7.5, 0, -17.94), 0.0, 4.88, 2], [Vector3(12.5, 0, -17.94), 0.0, 4.88, 1],
	[Vector3(-17.5, 0, 17.94), PI, 4.88, 3], [Vector3(2.5, 0, 17.94), PI, 4.88, 5], [Vector3(22.5, 0, 17.94), PI, 4.88, 0],
	[Vector3(-24.94, 0, -6.75), PI / 2.0, 4.38, 4], [Vector3(-24.94, 0, 6.75), PI / 2.0, 4.38, 0],
	[Vector3(24.94, 0, -15.75), -PI / 2.0, 4.38, 3], [Vector3(24.94, 0, 11.25), -PI / 2.0, 4.38, 2]]
## Who walks, between which two places, how fast, and how long they stay at either end.
const WALKS := [
	{"who": 8, "from": Vector3(-26.62, -0.03, 21.5), "to": Vector3(-26.62, -0.03, -21.5), "pace": 1.25, "stay": 9.0},
	{"who": 0, "from": Vector3(-24.0, -0.03, -20.95), "to": Vector3(23.0, -0.03, -20.95), "pace": 1.42, "stay": 14.0},
	{"who": 7, "from": Vector3(27.9, -0.03, 17.0), "to": Vector3(27.9, -0.03, 4.4), "pace": 1.1, "stay": 21.0},
	{"who": 5, "from": Vector3(21.0, -0.03, -21.7), "to": Vector3(-20.0, -0.03, -21.7), "pace": 1.3, "stay": 6.0}]
const STRIDE := 1.45

## Every material here that wants to know the time and where the horse is.
var watching: Array[ShaderMaterial] = []
var _walkers: MultiMesh


func _ready() -> void:
	_boards()
	_gate()
	var spots := []
	var picks: Array[Color] = []
	for walk: Dictionary in WALKS:
		spots.append(Transform3D(Basis(), walk.from))
		picks.append(Color(walk.who, 0.31 + 0.17 * spots.size(), 0.95, 1.0))
	watching.append(Guests.row(self, spots, picks, {}))
	var node: MultiMeshInstance3D = get_child(-1)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.custom_aabb = AABB(Vector3(-28, -0.1, -23), Vector3(57, 2.4, 46))
	_walkers = node.multimesh
	walk_on(0.0)


## Puts everybody where they are at this time.
func walk_on(now: float) -> void:
	for i in WALKS.size():
		var walk: Dictionary = WALKS[i]
		var way: Vector3 = walk.to - walk.from
		var takes: float = way.length() / walk.pace
		var t := fposmod(now + i * 23.7 + 8.0, 2.0 * (takes + walk.stay))
		var back: bool = t >= takes + walk.stay
		if back:
			t -= takes + walk.stay
		var gone := minf(t, takes) / takes
		var ahead := atan2(way.x, way.z)
		var facing := ahead + (PI if back else 0.0)
		var on: float = 2.0 + fposmod(gone * way.length() / STRIDE, 1.0) * 0.99
		if t > takes:
			# Stands about, then turns round to go.
			on = 1.0
			facing += PI * smoothstep(walk.stay - 0.9, walk.stay, t - takes)
		_walkers.set_instance_transform(i, Transform3D(Basis(Vector3.UP, facing), walk.from + way * (1.0 - gone if back else gone)))
		var pick := _walkers.get_instance_custom_data(i)
		pick.a = on
		_walkers.set_instance_custom_data(i, pick)


func _gate() -> void:
	var towards := -PI / 2.0
	watching.append(Guests.row(self, [Transform3D(Basis(Vector3.UP, towards + 0.25), Vector3(25.75, -0.03, -1.45)), Transform3D(Basis(Vector3.UP, towards - 0.2), Vector3(25.8, -0.03, 1.55))],
		[Color(8, 0.36, 1.0, 1.0), Color(0, 0.27, 1.0, 1.0)], {}))
	_dog("dog_labrador.glb", Transform3D(Basis(Vector3.UP, towards + 0.3), Vector3(25.55, -0.03, 0.85)), Vector2(0.42, 0.10))
	# Asleep against the stone tub; its back was scanned against a wall and is flat.
	_dog("dog_brindle.glb", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(25.85, -0.03, -2.39)), Vector2(9.0, 0.0))


func _dog(which: String, at: Transform3D, neck: Vector2) -> void:
	var dog: Node3D = (load(HERE + which) as PackedScene).instantiate()
	dog.transform = at
	add_child(dog)
	var body: MeshInstance3D = dog.find_children("*", "MeshInstance3D")[0]
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "dog.gdshader")
	m.set_shader_parameter("coat", (body.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
	m.set_shader_parameter("neck", neck)
	body.material_override = m
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	watching.append(m)


func _boards() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bay: Array in BAYS:
		var turn := Basis(Vector3.UP, bay[1])
		tool.set_normal(turn.z)
		for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(Vector2(lerpf(0.004, 0.996, k.x), (bay[3] + lerpf(0.03, 0.97, k.y)) / 6.0))
			tool.add_vertex(bay[0] + turn * Vector3((k.x - 0.5) * bay[2], lerpf(0.80, 0.17, k.y), 0.0))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(HERE + "boards.jpg")
	m.albedo_color = Color(0.62, 0.62, 0.62)
	m.roughness = 0.7
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
