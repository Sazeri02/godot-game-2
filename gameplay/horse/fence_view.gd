class_name FenceView
extends RefCounted
## What the horse knows about one fence. Works with any Node3D in group "jump_fences" that has
## number, height_m, spread_m and width_m, whose origin is on the ground under the front rail and
## whose spread runs toward -Z. Rails are frozen RigidBody3D children in group "poles".


class Approach:
	var fence: FenceView
	var distance: float  ## along the horse's heading to the first rail
	var lateral: float  ## where the line crosses the rail, metres right of its middle
	var cos_angle: float
	var spread: float  ## along the heading, so longer when jumped at an angle
	var backwards: bool


var node: Node3D
var number: int
var height: float
var spread: float
var width: float
var _poles: Array[RigidBody3D] = []


func _init(fence: Node3D) -> void:
	node = fence
	number = _read(&"number", 0)
	height = _read(&"height_m", 1.1)
	spread = _read(&"spread_m", 0.0)
	width = _read(&"width_m", 3.6)
	for body in fence.find_children("*", "RigidBody3D", true, false):
		if body.is_in_group(&"poles"):
			_poles.append(body)
	# Jump what is really there: the top edge of the highest rail, not the nominal height.
	var top := 0.0
	for pole in _poles:
		top = maxf(top, (fence.global_transform.affine_inverse() * pole.global_position).y + _half_height(pole))
	if top > 0.0:
		height = top


func approach(position: Vector3, forward: Vector3) -> Approach:
	var inverse := node.global_transform.affine_inverse()
	var p := inverse * position
	var f := (inverse.basis * forward).normalized()
	var a := Approach.new()
	a.fence = self
	a.backwards = f.z > 0.0
	a.cos_angle = absf(f.z)
	if a.cos_angle < 0.05:
		return null
	var plane := -spread if a.backwards else 0.0
	a.distance = (plane - p.z) / f.z
	a.lateral = p.x + f.x * a.distance
	a.spread = spread / a.cos_angle
	return a


## Checks a hoof that moved between two world points against the rails it crossed.
## Returns the clearance over the highest rail still up, or INF if it crossed none.
func hoof_clearance(from: Vector3, to: Vector3, hit: Dictionary) -> float:
	var inverse := node.global_transform.affine_inverse()
	var a := inverse * from
	var b := inverse * to
	var clearance := INF
	for pole in _poles:
		if not is_instance_valid(pole) or not pole.freeze:
			continue
		var c := inverse * pole.global_position
		if (a.z - c.z) * (b.z - c.z) > 0.0 or is_equal_approx(a.z, b.z):
			continue
		var at := a.lerp(b, (c.z - a.z) / (b.z - a.z))
		if absf(at.x - c.x) > width * 0.5:
			continue
		var gap := at.y - (c.y + _half_height(pole))
		if gap < clearance:
			clearance = gap
			hit["pole"] = pole
			hit["offset"] = at.x - c.x
	return clearance


## Takes a rail out of its cups. A brush (strength 0) only rolls it off; a clout (1) sends it flying
## end over end and shakes loose the one below.
func knock(hit: Dictionary, push: Vector3, strength: float) -> void:
	var pole: RigidBody3D = hit["pole"]
	_loosen(pole)
	var along := Vector3(push.x, 0.0, push.z)
	var across := node.global_basis.x.normalized() * clampf(hit["offset"], -1.4, 1.4)
	pole.apply_impulse((along * lerpf(0.09, 0.65, strength) + Vector3.UP * lerpf(0.25, 2.4, strength)) * pole.mass, across)
	# The leg drags over the top of the rail and sets it rolling.
	pole.angular_velocity += node.global_basis.x.normalized() * -lerpf(2.0, 7.0, strength)
	var below: RigidBody3D = null
	for other in _poles:
		if other == pole or not is_instance_valid(other) or not other.freeze:
			continue
		if absf((node.global_basis.inverse() * (other.global_position - pole.global_position)).z) < 0.3 \
				and (below == null or other.global_position.y > below.global_position.y):
			below = other
	if below != null and strength > 0.75:
		_loosen(below)
		below.apply_impulse((along * 0.12 + Vector3.UP * 0.4) * below.mass, across * 0.5)
	elif below != null:
		_shake(below, 0.3 + 0.7 * strength)


## A touch that leaves the rail up: it hops and rolls in its cups.
func rattle(hit: Dictionary, strength: float) -> void:
	if hit.has("pole"):
		_shake(hit["pole"], strength)


func _loosen(pole: RigidBody3D) -> void:
	pole.freeze = false
	pole.sleeping = false


## Only the picture moves; the rail itself stays where the judge can count on it.
func _shake(pole: RigidBody3D, strength: float) -> void:
	for art in pole.get_children():
		if art is not VisualInstance3D or art.has_meta(&"shaking"):
			continue
		var home: Transform3D = art.transform
		art.set_meta(&"shaking", true)
		var tween := pole.create_tween()
		tween.tween_method(func(t: float) -> void:
			var fade := exp(-5.0 * t) * strength
			art.transform = Transform3D(Basis(Vector3.BACK, sin(t * 47.0) * 0.022 * fade), Vector3(0.0, absf(sin(t * 26.0)) * 0.075 * fade,
					sin(t * 33.0) * 0.03 * fade)) * home, 0.0, 0.9, 0.9)
		tween.tween_callback(func() -> void:
			art.transform = home
			art.remove_meta(&"shaking"))


## A horse that slid into the fence takes the top front rail with it.
func push_over(push: Vector3) -> void:
	var inverse := node.global_transform.affine_inverse()
	var top := {}
	var best := -INF
	for pole in _poles:
		if not is_instance_valid(pole) or not pole.freeze:
			continue
		var at := inverse * pole.global_position
		if at.y + at.z > best:  # The highest rail, and the nearest of those.
			best = at.y + at.z
			top = {"pole": pole, "offset": 0.4}
	if not top.is_empty():
		knock(top, push, 0.5)


func _half_height(pole: RigidBody3D) -> float:
	for child in pole.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			return child.shape.size.y * 0.5
		if child is CollisionShape3D and child.shape != null and "radius" in child.shape:
			return child.shape.radius
	return 0.05


func _read(property: StringName, fallback: Variant) -> Variant:
	var value: Variant = node.get(property)
	return fallback if value == null else value
