class_name TideHerd
extends Node3D
## Thirty-odd ponies with minds of their own. They keep together, keep off the rider, will not go into deep water
## unless something is worse behind them or somebody has gone first, and look to the grey mare.

signal home(pony: Pony)
signal lost(pony: Pony)
signal balked

const SAFE := 27.0  ## past here they have grass under them and need nobody
const DEEP := 1.18  ## metres at which their feet leave the ground
const WARY := 0.38

enum Is { OUT, HOME, LOST }

class Pony:
	var at := Vector3.ZERO
	var go := Vector3.ZERO
	var way := 0.0
	var fear := 0.0
	var phase := 0.0
	var gait := 0.0
	var coat := 0
	var luck := 0.0
	var size := 1.0
	var state := Is.OUT
	var swum := 0.0  ## seconds out of its depth
	var wet := false
	var bank := 0
	var near: Array[Pony] = []
	var mother: Pony
	var lead := false
	var balk := 0.0
	var wander := 0.0
	var rest := 0.0

var ponies: Array[Pony] = []
var flats: TideFlats
var mare: Pony
var foal: Pony
var clock := 0.0
var _many := MultiMesh.new()
var _shade := MultiMesh.new()
var _turn := 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var skin := ShaderMaterial.new()
	skin.shader = load("res://rough/tide/herd.gdshader")
	skin.set_shader_parameter("steps", load("res://rough/tide/herd_steps.res"))
	skin.set_shader_parameter("bay", load("res://assets/horse/horse_color_f.jpg"))
	skin.set_shader_parameter("chestnut", load("res://assets/horse/coat_bramble.webp"))
	skin.set_shader_parameter("grey", load("res://assets/horse/coat_comet.webp"))
	skin.set_shader_parameter("black", load("res://assets/horse/coat_atlas.webp"))
	skin.set_shader_parameter("hair", load("res://assets/horse/hair_pale.webp"))
	flats._wet.append(skin)
	for pair: Array in [[_many, "herd_horse"], [_shade, "herd_shade"]]:
		var multi: MultiMesh = pair[0]
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = load("res://rough/tide/%s.res" % pair[1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = skin
		node.custom_aabb = AABB(Vector3(-200, -3, -220), Vector3(400, 12, 330))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if pair[1] == "herd_horse" else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(node)


func turn_out() -> void:
	ponies.clear()
	clock = 0.0
	mare = null
	foal = null
	for n in TideFlats.BANKS.size():
		var bank: Array = TideFlats.BANKS[n]
		for i: int in [13, 9, 9][n]:
			var one := Pony.new()
			var turn := randf() * TAU
			var out := sqrt(randf()) * float(bank[2]) * 0.55
			one.at = Vector3(bank[0] + cos(turn) * out, 0, bank[1] + sin(turn) * out)
			one.way = randf() * TAU
			one.coat = [0, 0, 1, 0, 3, 1, 0, 3][randi() % 8]
			one.luck = randf()
			one.size = randf_range(0.86, 0.97)
			one.bank = n
			one.phase = randf()
			ponies.append(one)
	mare = ponies[14]
	mare.lead = true
	mare.coat = 2
	mare.size = 1.0
	foal = Pony.new()
	foal.mother = ponies[24]
	foal.mother.coat = 1
	foal.at = foal.mother.at + Vector3(1.5, 0, 1)
	foal.size = 0.56
	foal.coat = 1
	foal.luck = 0.3
	foal.bank = 2
	ponies.append(foal)
	for multi: MultiMesh in [_many, _shade]:
		multi.instance_count = ponies.size()


func shout(from: Vector3) -> void:
	for one in ponies:
		var gap := one.at - from
		if one.state == Is.OUT and gap.length() < 30.0:
			one.fear = maxf(one.fear, 1.15 - gap.length() / 60.0)
			one.go += gap.normalized() * 4.0 * (1.0 - gap.length() / 34.0)
			one.balk = 0.0


func step(delta: float, rider: RoughHorse) -> void:
	clock += delta
	_turn += 1
	for i in ponies.size():
		var one := ponies[i]
		if (i + _turn) % 6 == 0:
			_look_round(one)
		_think(one, delta, rider)


func _look_round(one: Pony) -> void:
	one.near.clear()
	for other in ponies:
		if other != one and other.state != Is.LOST and absf(other.at.x - one.at.x) < 20.0 and absf(other.at.z - one.at.z) < 20.0:
			one.near.append(other)


func _think(one: Pony, delta: float, rider: RoughHorse) -> void:
	var deep := flats.depth(one.at.x, one.at.z)
	var swims := deep > DEEP * one.size
	if one.state == Is.LOST:
		one.go = one.go.lerp(Vector3(1.2, 0, -1.0), delta)
		_move(one, delta, deep, true)
		return
	var gap := one.at - rider.position
	gap.y = 0.0
	var far := maxf(gap.length(), 0.1)
	var away := gap / far
	var want := Vector3.ZERO
	# Off the rider: the faster it comes, the sooner they go, and rather with it than back past it.
	# Some let you nearer than others, so they run in a bunch and not in a rank.
	var room := (8.0 + 1.05 * rider.speed) * (0.62 + 0.62 * one.luck)
	if far < room and one.state == Is.OUT:
		var press := 1.0 - far / room
		one.fear = maxf(one.fear, minf(0.25 + press * 1.1, 1.0))
		want += (away + rider.ahead() * 0.45 * clampf(rider.speed / 6.0, 0.0, 1.0)).normalized() * (1.6 + 6.0 * press)
	one.fear = maxf(one.fear - delta * 0.17, 0.0)
	# Frightened, they would rather it was towards land.
	if one.fear > 0.2 and one.state == Is.OUT:
		want += Vector3(-clampf((absf(one.at.x) - 30.0) / 30.0, 0.0, 1.5) * signf(one.at.x), 0, 1.1) * one.fear * 1.6
	# With the others.
	var middle := Vector3.ZERO
	var going := Vector3.ZERO
	var weight := 0.0
	var waders := 0
	for other in one.near:
		var to := other.at - one.at
		to.y = 0.0
		var d := maxf(to.length(), 0.05)
		if d < 2.3:
			want -= to / d * (2.3 - d) * 3.0
		if other.state != Is.OUT:
			continue
		if other.fear * 0.90 > one.fear and d < 13.0:
			one.fear = lerpf(one.fear, other.fear * 0.90, 1.0 - exp(-2.6 * delta))
		var w := 5.0 if other.lead else (3.0 if other == one.mother else 1.0)
		if other == foal:
			w = 0.2
		middle += to * w
		going += other.go * w
		weight += w
		if other.wet and d < 11.0:
			waders += 1
	if weight > 0.0:
		middle /= weight
		going /= weight
		if middle.length() > 3.5:
			want += middle.normalized() * minf(middle.length() * 0.22, 3.4) * (0.35 + 1.5 * one.fear)
		want += going * 0.62 * minf(one.fear * 2.0 + float(mare in one.near) * 0.25, 1.0)
	if one.mother and one.mother.state == Is.OUT:
		var to := one.mother.at - one.at
		if to.length() > 2.5:
			want += to.normalized() * minf(to.length(), 5.0)
	elif foal and foal.mother == one and foal.state == Is.OUT:
		# She will not leave it, whatever is behind her.
		var to := foal.at - one.at
		if to.length() > 9.0:
			want = to.normalized() * 6.0
			one.fear = minf(one.fear, 0.5)
	# Left alone they graze, and drift.
	if one.fear < 0.12 and not swims:
		one.rest -= delta
		if one.rest < 0.0:
			one.rest = randf_range(2.0, 7.0)
			one.wander = randf() * TAU if randf() < 0.45 else -1.0
		if one.wander >= 0.0:
			want += Vector3(sin(one.wander), 0, cos(one.wander)) * 0.8
	var pace := lerpf(1.3, 11.2, clampf(one.fear * 1.15, 0.0, 1.0)) * (0.92 if one.mother else 0.90 + 0.18 * fposmod(one.luck * 7.3, 1.0))
	if one.fear < 0.12 and want.length() < 0.6:
		want = Vector3.ZERO
	want = want.limit_length(1.0) * pace if want.length() > 1.0 else want * pace
	if one.state == Is.HOME:
		one.fear = minf(one.fear, 0.6)
		if one.at.z < SAFE + 9.0 + one.luck * 16.0:
			want = Vector3(sin(one.luck * 40.0) * 0.8, 0, 6.0)
		else:
			want *= 0.15
	# Water in front. Nobody wants to be first.
	var up := flats.uphill(one.at.x, one.at.z)
	if want.length() > 0.5 and deep < WARY and one.state == Is.OUT:
		var ahead := one.at + want.normalized() * 4.5
		if flats.depth(ahead.x, ahead.z) > WARY + 0.1:
			var brave := one.fear > 0.86 or waders >= 2 or (one.lead and one.fear > 0.62) or (one.mother and one.mother.wet)
			if not brave:
				var slope := up.normalized()
				# Along the edge instead, and back if it is pushed at.
				want -= slope * minf(want.dot(slope), 0.0)
				want = want * 0.8 + slope * 1.0
				one.balk += delta
				if one.balk > 0.8:
					one.balk = -3.0
					balked.emit()
	if swims:
		one.swum += delta
		# Out of its depth it makes for the land it can smell.
		var land := up.normalized() * 0.35 + Vector3(-signf(one.at.x) * 0.2, 0, 1.0)
		want = want.limit_length(1.0) * 0.6 + land * 1.6
		if far < 16.0:
			want += away * 1.6
		want = want.normalized() * 3.3 + Vector3(0.7, 0, -0.35)
		if one.swum > (16.0 if one.mother else 24.0):
			one.state = Is.LOST
			lost.emit(one)
	else:
		one.swum = maxf(one.swum - delta * 2.0, 0.0)
		want *= 1.0 - 0.55 * smoothstep(0.15, DEEP, deep)
	one.wet = deep > WARY
	one.go = one.go.move_toward(want, (9.0 if want.length() > one.go.length() else 7.0) * delta * (0.5 if swims else 1.0))
	_move(one, delta, deep, swims)
	if one.state == Is.OUT and one.at.z > SAFE:
		one.state = Is.HOME
		home.emit(one)


func _move(one: Pony, delta: float, deep: float, swims: bool) -> void:
	one.at += one.go * delta
	one.at.x = clampf(one.at.x, -150.0, 150.0)
	var fast := one.go.length()
	if fast > 0.35:
		one.way = lerp_angle(one.way, atan2(-one.go.x, -one.go.z), 1.0 - exp(-delta * (5.0 if fast > 2.0 else 2.0)))
	var goal := (0.0 if one.luck + 0.3 * sin(clock * 0.2 + one.luck * 50.0) > 0.35 else 1.0)
	if swims:
		goal = 3.0
	elif fast > 8.6:
		goal = 4.0
	elif fast > 3.2:
		goal = 3.0
	elif fast > 0.4:
		goal = 2.0
	elif one.fear > 0.1:
		goal = 1.0
	one.gait = move_toward(one.gait, goal, delta * 4.5)
	var length := (1.8 if fast < 3.0 else clampf(2.7 + 0.29 * fast, 3.0, 6.4)) * one.size
	one.phase = fposmod(one.phase + maxf(fast, 2.4 if swims else 0.0) / length * delta, 1.0)
	var bed := flats.height(one.at.x, one.at.z)
	one.at.y = lerpf(one.at.y, maxf(bed, flats.level - DEEP * one.size - 0.12), 1.0 - exp(-delta * 12.0))
	if one.state == Is.LOST and one.at.z < -150.0:
		one.go = Vector3.ZERO


func _process(_delta: float) -> void:
	for i in ponies.size():
		var one := ponies[i]
		var place := Transform3D(Basis(Vector3.UP, one.way).scaled(Vector3.ONE * one.size), one.at)
		var custom := Color(one.phase, one.gait, one.coat, one.luck)
		for multi: MultiMesh in [_many, _shade]:
			multi.set_instance_transform(i, place)
			multi.set_instance_custom_data(i, custom)
