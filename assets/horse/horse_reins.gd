class_name HorseReins
extends MeshInstance3D
## Reins drawn fresh for every pose: tight from the bit to the hand, resting on the neck instead of sinking into it.

const STATIONS := 11
## Half the strap's width and thickness, in metres.
const STRAP := Vector2(0.0085, 0.0024)
## Places in the resting pose, in metres: the rings of the bit, left and right, and the rider's left fist.
## The head rests turned a little to one side, so the rings do not mirror each other.
const BITS: Array[Vector3] = [Vector3(0.145, 1.716, 1.476), Vector3(0.005, 1.699, 1.489)]
const FIST := Vector3(0.077, 1.736, 0.735)
const NECK: Array[StringName] = [&"DEF-neck_01_51", &"DEF-neck_02_50", &"DEF-neck_03_49", &"DEF-neck_04_48", &"DEF-neck_05_47", &"DEF-head_46"]
## Half width of the neck at each of those bones, the height of its widest part above the bone, and half its height.
const WIDTH: Array[float] = [0.246, 0.170, 0.159, 0.143, 0.142, 0.138]
const MIDDLE: Array[float] = [-0.02, 0.01, 0.02, 0.01, 0.0, 0.0]
const HEIGHT: Array[float] = [0.46, 0.35, 0.255, 0.24, 0.21, 0.18]

var leather := StandardMaterial3D.new()
var _skeleton: Skeleton3D
var _neck: Array[int] = []
var _head := -1
var _hands: Array[int] = []
var _bits: Array[Vector3] = []
var _fists: Array[Vector3] = []
var _scale := 1.0
## Nobody holds them: they lie over the neck.
var dropped := false


func follow(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_scale = skeleton.global_basis.get_scale().x / maxf(get_parent_node_3d().global_basis.get_scale().x, 0.001)
	for bone in NECK:
		_neck.append(skeleton.find_bone(bone))
	_head = _neck[-1]
	for side: Array in [["l", 1.0, BITS[0]], ["r", -1.0, BITS[1]]]:
		var hand := skeleton.find_bone("Rider_hand_" + side[0])
		var mirror := Vector3(side[1], 1.0, 1.0)
		_hands.append(hand)
		_bits.append(skeleton.get_bone_global_rest(_head).affine_inverse() * (side[2] / _scale))
		_fists.append(skeleton.get_bone_global_rest(hand).affine_inverse() * (FIST * mirror / _scale))
	leather.roughness = 0.42
	mesh = ImmediateMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.5
	skeleton.skeleton_updated.connect(_draw_reins)
	_draw_reins()


func _draw_reins() -> void:
	if not is_inside_tree() or not _skeleton.is_inside_tree() or not is_visible_in_tree():
		return
	var to_here := global_transform.affine_inverse() * _skeleton.global_transform
	var neck: Array[Vector3] = []
	for bone in _neck:
		neck.append(to_here * _skeleton.get_bone_global_pose(bone).origin)
	var drawing := mesh as ImmediateMesh
	drawing.clear_surfaces()
	drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES, leather)
	var fists: Array[Vector3] = []
	for side in 2:
		var bit := to_here * (_skeleton.get_bone_global_pose(_head) * _bits[side])
		var fist := to_here * (_skeleton.get_bone_global_pose(_hands[side]) * _fists[side])
		if dropped:
			fist = neck[1] + Vector3(0.0, 0.3, 0.06) + Vector3(0.05 * signf(bit.x - neck[-1].x), 0.0, 0.0)
		fists.append(fist)
		var outward := signf(fist.x - neck[0].x)
		var path := PackedVector3Array()
		for i in STATIONS:
			var t := float(i) / (STATIONS - 1)
			var at := bit.lerp(fist, t) + Vector3.DOWN * 0.018 * sin(PI * t)
			if i > 0 and i < STATIONS - 1:
				at.x = _clear_of_neck(at, neck, outward)
			path.append(at)
		for pass_ in 2:
			for i in range(1, STATIONS - 1):
				var even := (path[i - 1].x + path[i + 1].x) * 0.5
				path[i].x = maxf(path[i].x * outward, even * outward) * outward
		_strap(drawing, path, Vector3(outward, 0.0, 0.0))
	# The end of the reins hangs in a small loop between the hands.
	var bight := PackedVector3Array()
	for i in STATIONS:
		var t := float(i) / (STATIONS - 1)
		bight.append(fists[0].lerp(fists[1], t) + Vector3(0.0, -0.012, -0.03) * sin(PI * t))
	_strap(drawing, bight, Vector3(0.0, 0.5, -1.0).normalized())
	drawing.surface_end()


## How far to the side the strap must lie at this place to stay outside the neck.
func _clear_of_neck(at: Vector3, neck: Array[Vector3], outward: float) -> float:
	var needed := at.x * outward
	for i in neck.size() - 1:
		var along := neck[i + 1] - neck[i]
		var flat := Vector3(0.0, along.y, along.z)
		var t := (at - neck[i]).dot(flat) / maxf(flat.length_squared(), 0.0001)
		if t < (-1.0 if i == 0 else 0.0) or t > 1.0:
			continue
		var up := Vector3(0.0, along.z, -along.y).normalized()
		if up.y < 0.0:
			up = -up
		var bone := neck[i] + along * t
		var weight := clampf(t, 0.0, 1.0)
		var high := ((at - bone).dot(up) - lerpf(MIDDLE[i], MIDDLE[i + 1], weight)) / lerpf(HEIGHT[i], HEIGHT[i + 1], weight)
		if absf(high) < 1.0:
			needed = maxf(needed, bone.x * outward + lerpf(WIDTH[i], WIDTH[i + 1], weight) * sqrt(1.0 - high * high))
	return needed * outward


## A flat strap along `path`, its broad side facing `face`.
func _strap(drawing: ImmediateMesh, path: PackedVector3Array, face: Vector3) -> void:
	var last: Array[Vector3] = []
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := along.cross(face).normalized()
		var out := across.cross(along).normalized()
		var ring: Array[Vector3] = [path[i] + across * STRAP.x, path[i] + out * STRAP.y, path[i] - across * STRAP.x, path[i] - out * STRAP.y]
		if i > 0:
			for k in 4:
				var next := (k + 1) % 4
				var normals: Array[Vector3] = [across, out, -across, -out]
				for corner: Array in [[last[k], k], [ring[k], k], [ring[next], next], [last[k], k], [ring[next], next], [last[next], next]]:
					drawing.surface_set_normal(normals[corner[1]])
					drawing.surface_add_vertex(corner[0])
		last = ring
