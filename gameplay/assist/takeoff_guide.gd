class_name TakeoffGuide
extends Node3D
## Help for learning to see a stride, drawn on the sand in front of the next fence.
##
## The outlined box is where the horse should leave the ground. The bars are where its coming
## strides will push off. Lengthen or shorten until a bar falls in the box, then press jump while
## the box is lit.

enum Help { NONE, ZONE, ZONE_AND_STRIDES }

const SHOW_FROM := 24.0
const ZONE_HALF_DEPTH := 0.6
const BARS := 6
const CHALK := Color(0.95, 0.92, 0.84)
const BRASS := Color(1.0, 0.74, 0.26)

## Shared by every ride, so a settings screen can change it at any time.
static var help := Help.ZONE_AND_STRIDES

@export var horse_path: NodePath = ^".."

var _horse: HorseController
var _zone: MeshInstance3D
var _bars: Array[MeshInstance3D] = []
var _lit := 0.0
var _fade := 0.0
var _fence: Node3D


func _ready() -> void:
	_horse = get_node(horse_path) as HorseController
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_zone = _mark(Vector2(3.6, ZONE_HALF_DEPTH * 2.0), 1.0)
	for i in BARS:
		_bars.append(_mark(Vector2(2.9, 0.2), 0.0))


func _process(delta: float) -> void:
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
	_paint(_zone, CHALK.lerp(BRASS, _lit), lerpf(0.75, 1.0, _lit) * _fade)
	(_zone.material_override as ShaderMaterial).set_shader_parameter(&"hollow", 1.0 - 0.75 * _lit)
	for i in BARS:
		var used := i < offs.size() and help == Help.ZONE_AND_STRIDES
		_bars[i].visible = used and _fade > 0.0
		if not used:
			continue
		# The list counts from the horse; keep each bar with its own place on the sand instead.
		var at := _spot(_horse.distance_to_takeoff - offs[i])
		_bars[i].global_transform = _nearest(at, soft, 0.0 if fresh else 1.6)
		var good := clampf(1.0 - (absf(offs[i]) - 0.3) / 0.4, 0.0, 1.0)
		_paint(_bars[i], CHALK.lerp(BRASS, good), lerpf(0.65, 1.0, good) * _fade)


## True while pressing jump now would give a good takeoff.
func is_good_moment() -> bool:
	var offs := _horse.coming_push_offs()
	return not offs.is_empty() and absf(offs[0]) <= ZONE_HALF_DEPTH


func _dim() -> void:
	_zone.visible = _fade > 0.0 and _fence != null
	_paint(_zone, CHALK, 0.75 * _fade)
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


func _mark(size: Vector2, hollow: float) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var material := ShaderMaterial.new()
	material.shader = preload("res://gameplay/assist/sand_mark.gdshader")
	material.set_shader_parameter(&"size", size)
	material.set_shader_parameter(&"hollow", hollow)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


func _paint(mark: MeshInstance3D, colour: Color, strength: float) -> void:
	var material := mark.material_override as ShaderMaterial
	material.set_shader_parameter(&"tint", colour)
	material.set_shader_parameter(&"strength", strength)
