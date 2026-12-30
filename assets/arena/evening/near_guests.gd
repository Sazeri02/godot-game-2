@tool
class_name NearGuests
extends Node3D
## Everyone at the front has a figure and a picture. The few nearest the camera are shown as figures, the rest as pictures,
## so a full ring costs no more than a small party.

const FAR := 19.0
## The picture of each person in crowd.webp: as scanned, in a dyed top, and standing.
const SEATED: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 0, 9, 10]
const SEATED_DYED: Array[int] = [11, 12, 2, 3, 4, 14, 15, 16, 17, 0, 9, 18]
const STANDING: Array[int] = [20, 21, 22, 22, 26, 28, 23, 24, 25, 19, 27, 24]

var _most := 20 if ArenaSurround.light_picture else 28
var _spots: Array[Transform3D] = []
var _picks: Array[Color] = []
var _group: Array[int] = [] # which light they stand in
var _place: Array[int] = [] # their number among the pictures
var _shown := {}
var _figures: Array[MultiMesh] = []
var _pictures: Array[MultiMesh] = []
var _wait := 0.0
var _seen_from := Vector3.INF


## Which picture goes with this figure.
static func picture(pick: Color) -> Color:
	var who := int(pick.r)
	var dyed := fposmod(pick.g * 23.9, 1.0) >= 0.34
	return Color(STANDING[who] if pick.a > 0.5 else SEATED_DYED[who] if dyed else SEATED[who], pick.g, pick.b, 0.0)


## A group in one light. Their pictures are already in `pictures`, from number `first` on.
func add(spots: Array, picks: Array[Color], pictures: MultiMesh, first: int, look: Dictionary) -> ShaderMaterial:
	for i in spots.size():
		_spots.append(spots[i])
		_picks.append(picks[i])
		_group.append(_figures.size())
		_place.append(first + i)
	var nobody: Array = []
	for i in _most:
		nobody.append(spots[0])
	var none: Array[Color] = []
	none.resize(_most)
	var material := Guests.row(self, nobody, none, look)
	var node: MultiMeshInstance3D = get_child(-1)
	var box := AABB(spots[0].origin, Vector3.ZERO)
	for spot: Transform3D in spots:
		box = box.expand(spot.origin)
	node.custom_aabb = box.grow(3.0)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.multimesh.visible_instance_count = 0
	_figures.append(node.multimesh)
	_pictures.append(pictures)
	return material


func _process(delta: float) -> void:
	_wait -= delta
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	if _wait > 0.0 and eye.distance_to(_seen_from) < 2.0:
		return
	_wait = 0.12
	_seen_from = eye
	var ahead := -camera.global_basis.z
	var near: Array[Vector2] = []
	for i in _spots.size():
		var to := _spots[i].origin - eye
		var far := to.length()
		if to.dot(ahead) < -2.0:
			far += 9.0
		if i in _shown:
			far -= 2.0 # no going back and forth
		if far < FAR:
			near.append(Vector2(far, i))
	near.sort()
	if near.size() > _most:
		near.resize(_most)
	var now := {}
	for one in near:
		now[int(one.y)] = true
	if now.size() == _shown.size() and now.has_all(_shown.keys()):
		return
	for i: int in _shown:
		if i not in now:
			_pictures[_group[i]].set_instance_custom_data(_place[i], picture(_picks[i]))
	var counts: Array[int] = []
	counts.resize(_figures.size())
	for i: int in now:
		if i not in _shown:
			var gone := picture(_picks[i])
			gone.a = 1.0
			_pictures[_group[i]].set_instance_custom_data(_place[i], gone)
		var g := _group[i]
		_figures[g].set_instance_transform(counts[g], _spots[i])
		_figures[g].set_instance_custom_data(counts[g], _picks[i])
		counts[g] += 1
	for g in counts.size():
		_figures[g].visible_instance_count = counts[g]
	_shown = now
