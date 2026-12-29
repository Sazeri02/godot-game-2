class_name RaceCamera
extends Camera3D
## Runs at the horse's quarters, low, and is thrown about by what the horse does.

@export var back := 3.8
@export var up := 1.98
@export var side := 0.95

var horse: RaceHorse
var home := false  ## past the church: let her go and watch her pull up
var _way := 0.0
var _floor := 0.0
var _dip := BodyMotion.Spring.new(12.0, 0.4)
var _roll := BodyMotion.Spring.new(9.0, 0.35)
var _jolt := 0.0
var _clock := 0.0
var _fast := 0.0
var _low := 0.0
var _home_for := 0.0
var _over := 0.0  ## stood up to see over whoever is galloping where the picture is taken from
var _rough := FastNoiseLite.new()


func follow(ridden: RaceHorse) -> void:
	horse = ridden
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	far = 1600.0
	near = 0.12
	_rough.frequency = 1.0
	horse.took_off.connect(func(_k: StringName) -> void: _dip.speed += 1.6)
	horse.landed.connect(func(impact: float) -> void:
		_dip.speed -= 2.2 + 5.5 * impact
		_jolt = maxf(_jolt, 0.35 + 0.5 * impact))
	horse.bumped.connect(func(_o: RaceHorse, strength: float) -> void:
		_roll.speed += signf(horse.shove) * -1.8 * strength
		_jolt = maxf(_jolt, 0.35 + 0.5 * strength))
	horse.hit_thing.connect(func(_w: StringName) -> void:
		_roll.speed += signf(horse.shove) * -1.5
		_jolt = 0.9)
	horse.crossed.connect(func(kind: StringName, _q: float, _w: StringName) -> void:
		if kind == &"hit":
			_dip.speed -= 5.0
			_jolt = 1.0)
	horse.fell.connect(func() -> void: _jolt = 1.3)
	snap()
	make_current()


func snap() -> void:
	_way = horse.way
	_floor = horse.position.y - horse.lift
	_low = 0.0
	fov = 68.0


func _process(delta: float) -> void:
	if horse == null:
		return
	delta = minf(delta, 0.05)
	_clock += delta
	var from := horse.get_global_transform_interpolated().origin
	var ground := from.y - horse.lift
	_floor = lerpf(_floor, ground + horse.lift * 0.45, 1.0 - exp(-delta * 9.0))
	_way = lerp_angle(_way, horse.way, 1.0 - exp(-delta * 5.0))
	_dip.step(delta)
	_roll.step(delta)
	_jolt = move_toward(_jolt, 0.0, delta * 1.9)
	_fast = lerpf(_fast, clampf((horse.speed - 9.0) / 9.0, 0.0, 1.1), 1.0 - exp(-delta * 3.0))
	var fallen := float(horse.down > 0.0)
	_low = lerpf(_low, fallen, 1.0 - exp(-delta * (10.0 if fallen > 0.0 else 2.5)))
	var stride := sin((horse.pose.phase - 0.30) * TAU) * float(not horse.airborne) * clampf(horse.speed / 13.0, 0.0, 1.2)
	var behind := Basis(Vector3.UP, _way * 1.12)
	var spot := Vector3(from.x, _floor, from.z) + behind * Vector3(side, up - 0.42 * _fast - 1.45 * _low + clampf(_dip.value, -0.75, 0.5) + stride * 0.055,
			back - 0.55 * _fast + 0.8 * _low)
	var race := get_parent() as Race
	if race != null:
		var full := 0.0
		for other in race.horses:
			if other != horse:
				full = maxf(full, smoothstep(2.9, 1.3, Vector2(other.position.x - spot.x, (other.position.z - spot.z) * 0.8).length()))
		_over = lerpf(_over, full, 1.0 - exp(-delta * 5.0))
		spot.y += 1.05 * _over
	# Never under the turf.
	var under := horse.country.height(spot.x, -spot.z)
	spot.y = maxf(spot.y, under + lerpf(0.75, 0.35, _low))
	if home:
		_home_for += delta
		# Out to the side and round to her face, while she comes back to a canter.
		var share := smoothstep(0.0, 1.0, _home_for / 3.6)
		var beside := Basis(Vector3.UP, _way - 2.35 * share) * Vector3(side * (1.0 - share), up - 0.35 * share, lerpf(back, 5.4, share))
		spot = Vector3(from.x, _floor, from.z) + beside
		spot.x = clampf(spot.x, -7.6, 7.6)
		spot.y = maxf(spot.y, horse.country.height(spot.x, -spot.z) + 0.8)
	else:
		_home_for = 0.0
	position = spot
	var ahead := horse.country.height(from.x - sin(_way) * 14.0, -from.z + 14.0)
	var aim := Vector3(from.x, lerpf(_floor + 1.45, ahead + 1.5, 0.38), from.z) + behind * Vector3(side * 0.55, 0.0, -7.0)
	if fallen > 0.0 and horse.visual.has_method(&"rider_place"):
		var them: Variant = horse.visual.call(&"rider_place")
		if them != null:
			aim = aim.lerp(them as Vector3 + Vector3.UP * 0.3, 0.75 * _low)
	if home:
		aim = aim.lerp(from + Vector3(0, 1.6, 0) + behind * Vector3(-0.9, 0, 0), smoothstep(0.0, 0.5, _home_for / 3.6))
	look_at(aim, Vector3.UP)
	var shake := (_jolt * _jolt * 0.035 + 0.0035 * _fast)
	rotate_object_local(Vector3.BACK, _roll.value * 0.35 + horse.pose.lean * 0.5 + _rough.get_noise_1d(_clock * 17.0) * shake * 2.0 + _low * 0.28)
	rotate_object_local(Vector3.RIGHT, _rough.get_noise_1d(_clock * 23.0 + 90.0) * shake * 2.0 + stride * 0.006)
	fov = lerpf(fov, 66.0 + 17.0 * _fast, 1.0 - exp(-delta * 4.0))
