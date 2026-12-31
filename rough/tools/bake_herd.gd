extends SceneTree
## Bakes the horse, without tack, into a mesh of a few thousand triangles and a picture of where each corner is in every
## step, so that a herd is one draw. xvfb-run godot --rendering-driver opengl3 --path . -s rough/tools/bake_herd.gd

const OUT := "res://rough/tide/"
## Clip, frames. Neighbours in this list are blended, so they run from standing to flat out.
const CLIPS := [["idle", 10, 1.0], ["idle", 10, 0.0], ["walk", 14, 0.0], ["canter_r", 14, 0.0], ["gallop", 14, 0.0]]

var _skeleton: Skeleton3D
var _model: HorseModel


func _initialize() -> void:
	_model = (load("res://assets/horse/horse.tscn") as PackedScene).instantiate()
	root.add_child(_model)
	await process_frame
	_skeleton = _model.skeleton
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var kinds := PackedColorArray()
	var bones: Array = []
	var weights: Array = []
	var indices := PackedInt32Array()
	var shade := PackedInt32Array()
	var tallest := {}
	for part: Array in [["HorseBody", 0, 2600, 0.0], ["Tail", 0, 1500, 1.0], ["Plaits", 0, 99999, -1.0]]:
		var node: MeshInstance3D = _model.find_child(part[0], true, false)
		var mesh: ArrayMesh = node.mesh
		var arrays := mesh.surface_get_arrays(part[1])
		var data := RenderingServer.mesh_get_surface(mesh.get_rid(), part[1])
		var use: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for lod: Dictionary in data.lods:
			var bytes: PackedByteArray = lod.index_data
			var short: bool = arrays[Mesh.ARRAY_VERTEX].size() <= 65536
			var count := bytes.size() / (2 if short else 4)
			if count / 3 <= part[2]:
				use = PackedInt32Array()
				for i in count:
					use.append(bytes.decode_u16(i * 2) if short else bytes.decode_u32(i * 4))
				break
		var per: int = arrays[Mesh.ARRAY_BONES].size() / arrays[Mesh.ARRAY_VERTEX].size()
		var pull := func(v: int) -> Array:
			var list := []
			for k in per:
				var w: float = arrays[Mesh.ARRAY_WEIGHTS][v * per + k]
				if w > 0.001:
					list.append([arrays[Mesh.ARRAY_BONES][v * per + k], w])
			return list
		if part[3] < 0.0:
			# The plaits say where the crest is and what it moves with. A mane is hung from there.
			for v: int in arrays[Mesh.ARRAY_VERTEX].size():
				var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][v]
				var at := int(p.z / 0.045)
				if not tallest.has(at) or tallest[at][0].y < p.y:
					tallest[at] = [p, pull.call(v)]
			continue
		var seen := {}
		for v in use:
			if not seen.has(v):
				seen[v] = points.size()
				points.append(arrays[Mesh.ARRAY_VERTEX][v])
				normals.append(arrays[Mesh.ARRAY_NORMAL][v])
				uvs.append(arrays[Mesh.ARRAY_TEX_UV][v])
				kinds.append(Color(part[3] * 0.5, 0, 0))
				bones.append(pull.call(v))
			indices.append(seen[v])
		if part[0] == "HorseBody":
			var small: PackedByteArray = []
			for lod: Dictionary in data.lods:
				var bytes: PackedByteArray = lod.index_data
				if bytes.size() / 6 <= 700:
					small = bytes
					break
			for i in small.size() / 2:
				var v := small.decode_u16(i * 2)
				if not seen.has(v):
					seen[v] = points.size()
					points.append(arrays[Mesh.ARRAY_VERTEX][v])
					normals.append(arrays[Mesh.ARRAY_NORMAL][v])
					uvs.append(arrays[Mesh.ARRAY_TEX_UV][v])
					kinds.append(Color(0, 0, 0))
					bones.append(pull.call(v))
				shade.append(seen[v])
	var keys := tallest.keys()
	keys.sort()
	print("crest ", keys.size(), " from ", tallest[keys[0]][0], " to ", tallest[keys[-1]][0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for side: float in [1.0, 0.55]:
		var before := -1
		for i in keys.size():
			var top: Vector3 = tallest[keys[i]][0]
			var first := points.size()
			for row in 3:
				var t := row / 2.0
				var long := 0.30 * (0.8 + 0.35 * rng.randf()) * (0.75 + 0.25 * side)
				points.append(top + Vector3(side * (0.03 + 0.085 * sqrt(t)), 0.015 - long * t, 0.03 * t))
				normals.append(Vector3(1, 0.3, 0).normalized())
				uvs.append(Vector2(i * 0.35, t))
				kinds.append(Color(1.0, 0, 0))
				bones.append(tallest[keys[i]][1])
			if before >= 0:
				for row in 2:
					for c: int in [before + row, first + row, first + row + 1, before + row, first + row + 1, before + row + 1]:
						indices.append(c)
			before = first
	print("corners ", points.size(), " triangles ", indices.size() / 3, " shadow ", shade.size() / 3)
	var node: MeshInstance3D = _model.find_child("HorseBody", true, false)
	var skin := node.skin
	var binds: Array = []
	var which: Array[int] = []
	for i in skin.get_bind_count():
		binds.append(skin.get_bind_pose(i))
		var bone := skin.get_bind_bone(i)
		which.append(bone if bone >= 0 and skin.get_bind_name(i) == "" else _skeleton.find_bone(skin.get_bind_name(i)))
	var frames := 0
	for clip: Array in CLIPS:
		frames += clip[1]
	var picture := Image.create(points.size(), frames, false, Image.FORMAT_RGBAH)
	var player := _model.animation_player
	var row_ := 0
	for clip: Array in CLIPS:
		var long := player.get_animation(clip[0]).length
		for f: int in clip[1]:
			player.play(clip[0])
			player.seek(long * f / clip[1], true)
			if clip[2] > 0.0:
				_graze(clip[2], f / float(clip[1]))
			var moves: Array[Transform3D] = []
			for i in binds.size():
				moves.append(_skeleton.global_transform * _skeleton.get_bone_global_pose(which[i]) * binds[i])
			for v in points.size():
				var p := Vector3.ZERO
				var n := Vector3.ZERO
				var sum := 0.0
				for pair: Array in bones[v]:
					p += moves[pair[0]] * points[v] * pair[1]
					n += moves[pair[0]].basis * normals[v] * pair[1]
					sum += pair[1]
				p /= sum
				picture.set_pixel(v, row_, Color(p.x, p.y, p.z, _pack(n.normalized())))
			row_ += 1
	ResourceSaver.save(ImageTexture.create_from_image(picture), OUT + "herd_steps.res", ResourceSaver.FLAG_COMPRESS)
	for pair: Array in [["herd_horse", indices], ["herd_shade", shade]]:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = kinds
		arrays[Mesh.ARRAY_INDEX] = pair[1]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		ResourceSaver.save(mesh, OUT + pair[0] + ".res", ResourceSaver.FLAG_COMPRESS)
	print("rows ", row_)
	quit()


## The neck let down to the grass, the poll bent so that the nose hangs.
func _graze(share: float, t: float) -> void:
	for pair: Array in [["DEF-neck_01", 0.52], ["DEF-neck_02", 0.42], ["DEF-neck_03", 0.28], ["DEF-neck_04", 0.16], ["DEF-head", -0.20]]:
		for i in _skeleton.get_bone_count():
			if _skeleton.get_bone_name(i).begins_with(pair[0]):
				var parent := _skeleton.get_bone_parent(i)
				var frame := _skeleton.global_basis * _skeleton.get_bone_global_pose(parent).basis
				var axis := (frame.inverse() * Vector3.RIGHT).normalized()
				_skeleton.set_bone_pose_rotation(i, Quaternion(axis, -pair[1] * share * (1.0 + 0.04 * sin(t * TAU))) * _skeleton.get_bone_pose_rotation(i))
				break


## Five bits each way of an octahedron, as in guests.gdshader.
func _pack(n: Vector3) -> float:
	n /= absf(n.x) + absf(n.y) + absf(n.z)
	var e := Vector2(n.x, n.z)
	if n.y < 0.0:
		e = Vector2((1.0 - absf(n.z)) * (1.0 if n.x >= 0.0 else -1.0), (1.0 - absf(n.x)) * (1.0 if n.z >= 0.0 else -1.0))
	return roundf((e.x * 0.5 + 0.5) * 31.0) + 32.0 * roundf((e.y * 0.5 + 0.5) * 31.0)
