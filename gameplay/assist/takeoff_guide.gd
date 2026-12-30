class_name TakeoffGuide
extends Node3D
## Help for learning to see a stride, scuffed in chalk on the ground in front of the next fence.
##
## The wide patch is where the horse should leave the ground. The thin marks are where its coming
## strides will push off. Lengthen or shorten until a mark falls in the patch, then press jump while
## the patch is white.
##
## Against the clock there is no chalk. The sand before every fence is trodden dark where one horse after the
## other has left the ground, and that is the place to let her go.

enum Help { NONE, ZONE, ZONE_AND_STRIDES }

const SHOW_FROM := 24.0
const ZONE_HALF_DEPTH := 0.6
const BARS := 6
const CHALK := Color(0.95, 0.92, 0.84)
const TRODDEN := Color(0.2, 0.15, 0.1)
const FAINT := 0.34  ## share of the ground the chalk covers
const FULL := 0.55

## Shared by every ride, so a settings screen can change it at any time.
static var help := Help.ZONE_AND_STRIDES

@export var horse_path: NodePath = ^".."

var _horse: HorseController
var _zone: MeshInstance3D
var _bars: Array[MeshInstance3D] = []
var _worn: Array[MeshInstance3D] = []
var _lit := 0.0
var _fade := 0.0
var _fence: Node3D


func _ready() -> void:
	_horse = get_node(horse_path) as HorseController
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_zone = _mark(Vector2(4.2, ZONE_HALF_DEPTH * 2.0 + 0.6))
	for i in BARS:
		_bars.append(_mark(Vector2(3.0, 0.5)))


## Where horses have been jumping all day.
func _tread() -> void:
	for fence: Node3D in get_tree().get_nodes_in_group(&"jump_fences"):
		var wide: float = fence.get(&"width_m") if &"width_m" in fence else 3.6
		var mark := _mark(Vector2(wide * 0.8, 1.5))
		var material := mark.material_override as ShaderMaterial
		material.set_shader_parameter(&"tint", TRODDEN)
		mark.global_transform = fence.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.015, _horse.tuning.hot_spot))
		mark.visible = true
		_paint(mark, 0.62, 0.7)
		_worn.append(mark)


func _process(delta: float) -> void:
	if _horse.hot:
		if _worn.is_empty():
			_tread()
		return
	var seen := _horse.approach
	var wanted := seen != null and help != Help.NONE and not seen.backwards \
			and _horse.pose.gait >= HorsePose.Gait.CANTER and seen.distance < SHOW_FROM
	_fade = move_toward(_fade, 1.0 if wanted else 0.0, delta * (3.0 if wanted else 6.0))
	if not wanted:
		_dim()
		return
	# A new fence starts clean; marks never slide across the arena from the last one.
	var fresh := _fence != seen.fence.node or _fade < 0.1
	_fence = seen.fence.node
	var soft := 1.0 if fresh else 1.0 - exp(-delta / 0.07)
	_put(_zone, _horse.distance_to_takeoff, soft)

	var offs := _horse.coming_push_offs()
	_lit = lerpf(_lit, 1.0 if is_good_moment() else 0.0, 1.0 - exp(-delta / 0.04))
	_paint(_zone, lerpf(FAINT, FULL, _lit), _fade)
	for i in BARS:
		var used := i < offs.size() and help == Help.ZONE_AND_STRIDES
		_bars[i].visible = used and _fade > 0.0
		if not used:
			continue
		# The list counts from the horse; keep each bar with its own place on the sand instead.
		var at := _spot(_horse.distance_to_takeoff - offs[i])
		_bars[i].global_transform = _nearest(at, soft, 0.0 if fresh else 1.6)
		var good := clampf(1.0 - (absf(offs[i]) - 0.3) / 0.4, 0.0, 1.0)
		_paint(_bars[i], lerpf(0.46, FULL, good), _fade)


## True while pressing jump now would give a good takeoff. Never when the horse is going to say no.
func is_good_moment() -> bool:
	if _horse.hot:
		var seen := _horse.approach
		return seen != null and _horse.state == HorseController.State.RIDING and absf(_horse.distance_to_takeoff) < 0.5
	var offs := _horse.coming_push_offs()
	return not offs.is_empty() and absf(offs[0]) <= ZONE_HALF_DEPTH and not _horse.will_refuse()


func _dim() -> void:
	_zone.visible = _fade > 0.0 and _fence != null
	_paint(_zone, FAINT, _fade)
	for bar in _bars:
		bar.visible = false


## A flat place on the sand, this far ahead of the horse.
func _spot(ahead: float) -> Transform3D:
	var place := _horse.global_position + _horse.forward() * ahead
	place.y = _horse.global_position.y + 0.02
	return Transform3D(Basis(Vector3.UP, _horse.global_rotation.y), place)


func _put(mark: MeshInstance3D, ahead: float, soft: float) -> void:
	mark.visible = true
	mark.global_transform = mark.global_transform.interpolate_with(_spot(ahead), soft)


## Eases from the bar that was already closest to this place, so bars stay put as the horse passes.
func _nearest(at: Transform3D, soft: float, reach: float) -> Transform3D:
	var best := at
	var closest := reach
	for bar in _bars:
		var gap := bar.global_position.distance_to(at.origin)
		if bar.visible and gap < closest:
			closest = gap
			best = bar.global_transform
	return best.interpolate_with(at, soft)


func _mark(size: Vector2) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var material := ShaderMaterial.new()
	material.shader = preload("res://gameplay/assist/sand_mark.gdshader")
	material.set_shader_parameter(&"size", size)
	material.set_shader_parameter(&"tint", CHALK)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


func _paint(mark: MeshInstance3D, cover: float, strength: float) -> void:
	var material := mark.material_override as ShaderMaterial
	material.set_shader_parameter(&"cover", cover)
	material.set_shader_parameter(&"strength", strength)
