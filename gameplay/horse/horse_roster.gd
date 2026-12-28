class_name HorseRoster
extends RefCounted
## The horses a player can ride. Each is the base horse in horse_tuning.gd with a few numbers
## changed, so a better base makes all of them better.

const JUNIPER := &"juniper"
const COMET := &"comet"
const BRAMBLE := &"bramble"
const ATLAS := &"atlas"
const IDS: Array[StringName] = [JUNIPER, COMET, BRAMBLE, ATLAS]

## For menus: what they are called and how they ride.
const ABOUT := {
	JUNIPER: {"name": "Juniper", "character": "Honest and steady"},
	COMET: {"name": "Comet", "character": "Quick and nimble, a little careless"},
	BRAMBLE: {"name": "Bramble", "character": "Careful, but wants a straight line and some pace"},
	ATLAS: {"name": "Atlas", "character": "Huge stride and power, needs room to turn"},
}

## The horse the next round is ridden on.
static var chosen := JUNIPER


static func tuning(id: StringName, base: HorseTuning) -> HorseTuning:
	if id == JUNIPER:
		return base
	var t := base.duplicate() as HorseTuning
	match id:
		COMET:
			# A quicker stride of the same length, so related distances still ride as built.
			t.canter_speed = Vector3(4.8, 6.6, 8.6)
			t.canter_stride.x -= 0.14
			t.stride_acceleration *= 1.25
			t.steer_response *= 1.2
			t.turn_radius = _scaled(t.turn_radius, 0.88)
			t.margin_balanced -= 0.04
			t.scope_reserve -= 0.03
		BRAMBLE:
			t.margin_balanced += 0.06
			t.stride_acceleration *= 0.9
			t.max_jump_angle_deg = 22.0
			t.min_jump_speed_small = 4.0
			t.min_jump_speed_big = 5.0
			t.min_chip_balance = 0.62
		ATLAS:
			# Stays above the built distances, so lines have to be ridden with a hold.
			t.canter_stride.x += 0.22
			t.stride_acceleration *= 0.85
			t.steer_response *= 0.85
			t.turn_radius = _scaled(t.turn_radius, 1.15)
			t.max_takeoff_speed += 0.25
			t.scope_reserve += 0.05
	return t


static func _scaled(radius: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in radius:
		out.append(Vector2(point.x, point.y * by))
	return out
