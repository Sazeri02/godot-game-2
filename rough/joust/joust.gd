extends Node3D
## Joust. A village on a frozen lake, one rail, and whoever is next.
##
## The lance is heavy. Up, it costs nothing. Brought down, it is steady for about a second and then the arm goes,
## so it is lowered as late as you dare. The head takes them off at once but sits you up out of your shield.

enum Now { WAIT, RUN, HIT, PAST, DOWN }

const RAIL_Z := 19.0
const LANE := 1.02
const START := 29.0
const REACH := 3.55  ## from eye to chest when the lances meet
const STEADY := 1.05
const DOWN_IN := 0.42

## hit: how often they land one. duck, cover, sway: what they do with themselves. fast: metres a second.
const RIDERS: Array[Dictionary] = [
	{"who": "The baker", "tell": "He has never done this before.", "coat": &"juniper", "jacket": &"grey_herringbone", "pad": &"sand", "field": Color(0.85, 0.78, 0.60), "charge": Color(0.45, 0.22, 0.08), "kind": 5, "hit": 0.0, "fast": 8.0},
	{"who": "The vet", "tell": "She ducks.", "coat": &"comet", "jacket": &"bottle_green", "pad": &"white_navy", "field": Color(0.05, 0.25, 0.14), "charge": Color(0.85, 0.85, 0.80), "kind": 1, "hit": 0.35, "fast": 9.0, "duck": 0.36},
	{"who": "The postman", "tell": "He is always in a hurry.", "coat": &"atlas", "jacket": &"scarlet", "pad": &"sand", "field": Color(0.90, 0.66, 0.05), "charge": Color(0.05, 0.05, 0.06), "kind": 3, "hit": 0.45, "fast": 12.5},
	{"who": "The priest", "tell": "He hides behind his shield.", "coat": &"juniper", "jacket": &"black", "pad": &"black_silver", "field": Color(0.86, 0.86, 0.84), "charge": Color(0.45, 0.03, 0.05), "kind": 0, "hit": 0.45, "fast": 9.5, "cover": 0.40},
	{"who": "The schoolteacher", "tell": "She will not sit still.", "coat": &"bramble", "jacket": &"burgundy", "pad": &"sky", "field": Color(0.10, 0.18, 0.45), "charge": Color(0.88, 0.86, 0.80), "kind": 4, "hit": 0.5, "fast": 10.0, "sway": 0.36},
	{"who": "The undertaker", "tell": "He has not missed since 1998.", "coat": &"atlas", "jacket": &"black", "pad": &"black_silver", "field": Color(0.03, 0.03, 0.035), "charge": Color(0.55, 0.55, 0.58), "kind": 2, "hit": 0.88, "fast": 10.0},
]

var surround: LakeSurround
var me: JoustKnight
var them: JoustKnight
var sound := RoughSound.new()
var screen := RoughScreen.new()
var camera := Camera3D.new()
var hands: Callable
var hands_down := false

var state := Now.WAIT
var downed := 0
var best := 0
var aim := Vector2.ZERO  ## degrees right and up of the middle of their chest
var _pull := Vector2.ZERO
var _aim_go := Vector2.ZERO
var _since := 0.0
var _carry := 0.0  ## seconds the lance has been down
var _low := 0.0
var _rider := {}
var _look := Vector3.ZERO
var _jolt := 0.0
var _said := ""
var _shaky := false  ## a stirrup gone: the next one will do it
var _their_knocks := 0
var _will_hit := false
var _wander := FastNoiseLite.new()
var _clock := 0.0
var _splinters: Array[Dictionary] = []
var _chips := MultiMesh.new()
var _fall := {}
var _passes := 0
var _taught := false
var _slow_left := 0.0
var _side := 1.0
var _verdict := ""
var _nose := 0.0
var _start_at := 0  ## for looking at a later rider


func _ready() -> void:
	process_priority = 3
	surround = (load("res://assets/arena/lake/lake_surround.tscn") as PackedScene).instantiate()
	add_child(surround)
	_rail()
	add_child(sound)
	screen.pointer = true
	add_child(screen)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.06
	camera.far = 1200.0
	add_child(camera)
	camera.make_current()
	_wander.frequency = 0.9
	me = JoustKnight.make(HorseRoster.BRAMBLE, &"navy", &"white_navy", Color(0.62, 0.05, 0.05), Color(0.90, 0.88, 0.82), 2)
	add_child(me)
	sound.feet(me.horse)
	var chip := BoxMesh.new()
	chip.size = Vector3(0.025, 0.02, 0.22)
	_chips.transform_format = MultiMesh.TRANSFORM_3D
	_chips.use_colors = true
	_chips.mesh = chip
	_chips.instance_count = 90
	_chips.visible_instance_count = 0
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	var node := MultiMeshInstance3D.new()
	node.multimesh = _chips
	node.material_override = wood
	node.custom_aabb = AABB(Vector3(-60, -1, -10), Vector3(120, 20, 60))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	sound.loop("res://assets/audio/bed_open0.ogg", -15.0)
	sound.loop("res://assets/audio/bed_snowind.ogg", -16.0)
	screen.again.connect(begin)
	var file := ConfigFile.new()
	if file.load("user://rough.cfg") == OK:
		best = file.get_value("joust", "best", 0)
	begin()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Planks on posts, with cloth hung over them on the side of the stand.
func _rail() -> void:
	var stripes := SurfaceTool.new()
	stripes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tones: Array[Color] = [Color(0.55, 0.05, 0.05), Color(0.86, 0.84, 0.78)]
	const PIECE := 1.1
	for i in 42:
		var x := -23.1 + i * PIECE
		stripes.set_color(tones[i % 2])
		for side: float in [-0.05, 0.05]:
			for k in 4:
				var fold := func(j: int, y: float) -> Vector3:
					return Vector3(x + j * PIECE / 4.0, y, RAIL_Z + side * (1.0 + 0.7 * sin((i * 4 + j) * 2.1) * (1.2 - y)))
				for c: Array in [[k, 1.2], [k + 1, 1.2], [k + 1, 0.12], [k, 1.2], [k + 1, 0.12], [k, 0.12]]:
					stripes.add_vertex(fold.call(c[0], c[1]))
	stripes.generate_normals()
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.95
	var node := MeshInstance3D.new()
	node.mesh = stripes.commit()
	node.material_override = cloth
	add_child(node)
	var bar := BoxMesh.new()
	bar.size = Vector3(46.5, 0.07, 0.14)
	var beam := MeshInstance3D.new()
	beam.mesh = bar
	beam.position = Vector3(0, 1.22, RAIL_Z)
	var timber := StandardMaterial3D.new()
	timber.albedo_texture = load("res://assets/arena/lake/timber.jpg")
	timber.uv1_triplanar = true
	timber.albedo_color = Color(0.9, 0.72, 0.52)
	beam.material_override = timber
	add_child(beam)


func begin() -> void:
	downed = _start_at
	_shaky = false
	_passes = 0
	me.off = false
	me.horse.visual.mount_rider()
	_next_rider()


func _next_rider() -> void:
	if them:
		remove_child(them)
		them.queue_free()
	var pick: int = downed if downed < RIDERS.size() else [1, 2, 3, 4, 5][(downed * 7 + _passes) % 5]
	_rider = RIDERS[pick].duplicate()
	if downed >= RIDERS.size():
		# Second time round they have thought about it.
		_rider.tell = "Again. %s" % _rider.tell
		_rider.hit = minf(_rider.hit + 0.08 * (downed - RIDERS.size() + 1), 0.95)
		_rider.fast += 0.4 * (downed - RIDERS.size() + 1)
	them = JoustKnight.make(_rider.coat, _rider.jacket, _rider.pad, _rider.field, _rider.charge, _rider.kind)
	add_child(them)
	_their_knocks = 0
	_line_up(true)


func _line_up(new_one: bool) -> void:
	Engine.time_scale = 1.0
	state = Now.WAIT
	_since = 0.0
	_passes += 1
	_low = 0.0
	_carry = 0.0
	aim = Vector2(randf_range(-5, 5), randf_range(3, 7))
	_pull = aim
	_aim_go = Vector2.ZERO
	screen.take_aim()
	me.shown = false
	me.broken = false
	them.broken = false
	me.lowered = 0.0
	them.lowered = 0.0
	me.horse.position = Vector3(-START, 0, RAIL_Z + LANE)
	me.horse.way = -PI / 2.0
	them.horse.position = Vector3(START, 0, RAIL_Z - LANE)
	them.horse.way = PI / 2.0
	for one: JoustKnight in [me, them]:
		one.horse.speed = 0.0
		one.horse.wanted = 0.0
		one.horse.quickens = 7.5
		one.horse.rear = 0.0
		one.horse.pose.phase = 0.0
		one.horse.reset_physics_interpolation()
	_will_hit = randf() < _rider.hit
	screen.corner(str(downed) if downed > 0 else "", "off their horses" if downed > 0 else "")
	if new_one:
		screen.say("%s. %s" % [_rider.who, _rider.tell], 3.0)
	else:
		screen.say(_verdict, 2.4)
	_verdict = ""
	_look = Vector3.ZERO
	surround._horse = me.horse


func _eye() -> Vector3:
	var at := me.horse.get_global_transform_interpolated().origin
	var stride := sin((me.horse.pose.phase - 0.30) * TAU) * clampf(me.horse.speed / 9.0, 0.0, 1.0)
	return at + Vector3(0.10, 2.42 + 0.055 * stride, 0.0) + Vector3(0, me.horse.lift * 0.0, 0)


func _physics_process(delta: float) -> void:
	_since += delta
	_clock += delta
	match state:
		Now.WAIT:
			var wait := 1.5 if _passes > 1 else 2.2
			if _since > wait:
				state = Now.RUN
				_since = 0.0
				me.horse.wanted = 9.6 + minf(downed, 8) * 0.25
				them.horse.wanted = _rider.fast
				sound.say("clap", -10.0)
			elif _since > wait - 0.7:
				them.horse.rear = 0.12 * sin((_since - wait + 0.7) / 0.7 * PI)
		Now.PAST, Now.HIT, Now.DOWN:
			if state == Now.DOWN and me.horse.position.x > 30.0:
				me.horse.wanted = 0.0
	for one: JoustKnight in [me, them]:
		if one:
			one.horse.step(delta)
			if absf(one.horse.position.x) > START + 3.0:
				one.horse.wanted = 0.0
	if state == Now.RUN:
		_carry_lance(delta)
		_they(delta)
		if them.horse.position.x - me.horse.position.x < REACH - 0.55:
			_meet()


func _carry_lance(delta: float) -> void:
	var down: bool = hands_down if hands.is_valid() else screen.held
	if hands.is_valid():
		hands.call(self)
	else:
		var moved := screen.take_aim() * 0.055 * (1.35 if screen.on_phone() else 1.0)
		_pull += Vector2(moved.x, -moved.y)
		_pull += Vector2(-screen.steer, screen.pace) * 26.0 * delta * float(not screen.on_phone())
	_pull = _pull.clamp(Vector2(-16, -12), Vector2(16, 22))
	if down:
		if _low <= 0.0:
			sound.say("creak", 0.0, 0.8)
			sound.say("iron", -4.0, 0.8)
		_low = move_toward(_low, 1.0, delta / DOWN_IN)
	else:
		_low = move_toward(_low, 0.0, delta / 0.55)
	_carry = _carry + delta if _low > 0.6 else maxf(_carry - delta * 1.5, 0.0)
	# Eleven pounds at the end of a long stick: it comes after the hand, and swings past.
	_aim_go += ((_pull - aim) * 90.0 - _aim_go * 13.0) * delta
	aim += _aim_go * delta
	me.lowered = smoothstep(0.0, 1.0, _low)


## Where the point really is: the hand, the stride, and how tired the arm has got.
func _true_aim() -> Vector2:
	var tired := maxf(_carry - STEADY, 0.0)
	var pace := clampf(me.horse.speed / 10.0, 0.0, 1.2)
	var bob := sin((me.horse.pose.phase - 0.22) * TAU) * (0.95 + 1.1 * tired) * pace
	var stray := Vector2(_wander.get_noise_1d(_clock * 1.7), _wander.get_noise_1d(_clock * 2.1 + 50.0)) * (1.4 + 7.0 * tired)
	return aim + Vector2(stray.x, bob + stray.y - 2.6 * tired * tired)


func _chest() -> Vector3:
	return them.horse.get_global_transform_interpolated().origin + Vector3(0, 1.98, 0)


func _tip() -> Vector3:
	var eye := _eye()
	var to := (_chest() - eye).normalized()
	var side := to.cross(Vector3.UP).normalized()
	var high := side.cross(to)
	var off := _true_aim()
	return eye + (to + side * tan(deg_to_rad(off.x)) + high * tan(deg_to_rad(off.y))).normalized() * 2.9


func _they(delta: float) -> void:
	var gap := them.horse.position.x - me.horse.position.x
	var left := gap / maxf(me.horse.speed + them.horse.speed, 4.0)
	them.lowered = move_toward(them.lowered, 1.0 if left < 1.7 else 0.0, delta * 2.4)
	var goal := _eye() + Vector3(0.0, -0.35, -0.12)
	var wobble := Vector3(0, _wander.get_noise_1d(_clock * 2.0 + 7.0), _wander.get_noise_1d(_clock * 2.0 + 99.0)) * (0.5 if _will_hit else 1.6)
	if not _will_hit:
		goal += Vector3(0, 0.62, -0.35) * smoothstep(1.2, 0.2, left)
	them.point = goal + wobble * clampf(left, 0.0, 1.0)
	var lean := Vector2.ZERO
	if _rider.has("duck"):
		lean.y = -_rider.duck * smoothstep(0.62, 0.38, left)
	if _rider.has("sway"):
		lean.x = _rider.sway * sin(_clock * 3.1)
	them.lean = lean
	if _rider.has("cover"):
		them.guard = _rider.cover * smoothstep(1.6, 1.0, left)
	# The sound of it coming.
	if fmod(_since, 0.22) < delta:
		sound.say("hoof", -20.0 + 18.0 * clampf(1.0 - gap / 60.0, 0.0, 1.0), 0.8)


## The lances meet.
func _meet() -> void:
	state = Now.HIT
	_since = 0.0
	var eye := _eye()
	var ray := (_tip() - eye).normalized()
	var near := func(spot: Vector3) -> float:
		return (spot - eye).cross(ray).length()
	var head: float = near.call(them.head())
	var boss: float = near.call(them.boss())
	var body: float = near.call(_chest() + Vector3(0, -0.1, 0))
	var struck := ""
	var covered: bool = them.guard > 0.2
	if _low > 0.9:
		if head < 0.21 and not covered:
			struck = "head"
		elif boss < 0.11:
			struck = "boss"
		elif boss < 0.36 or (covered and head < 0.25):
			struck = "shield"
		elif body < 0.42:
			struck = "body"
	_nose = minf(head, boss)
	var fell := struck == "head" or struck == "boss" or (struck != "" and _their_knocks >= 1)
	# Sat up to reach for the head, there is nothing between you and his lance.
	var open := aim.y > 7.0
	var hit := _will_hit and not (fell and randf() < 0.6)
	var i_fall := hit and (open or _shaky)
	if struck != "":
		me.broken = true
		_burst(them.boss() if struck != "head" else them.head(), Color(0.62, 0.05, 0.05), 40)
		sound.say("knock", 5.0, 0.55)
		sound.say("clash", 3.0, 0.7)
		sound.say("rattle", 2.0, 0.7, 0.03)
		sound.say("hammer", -4.0, 1.4, 0.0)
	if hit:
		them.broken = true
		_burst(eye + Vector3(0.45, -0.4, -0.15), _rider.charge, 34)
		sound.say("knock", 5.0, 0.45, 0.02)
		sound.say("body", 4.0, 0.7)
		_jolt = 1.4
	if fell:
		downed += 1
		them.off = true
		var out := Vector3(me.horse.speed * 0.55, 3.6 if struck != "head" else 4.6, -1.2)
		them.horse.visual.throw_rider(out, Vector3(0, 0, -6.5 if struck == "head" else -4.0), 0.02)
		sound.say("roar", 3.0, 1.0, 0.5)
		sound.say("body", 3.0, 0.8, 1.1)
		surround._wave(them.horse.position, 2, 0.99)
	elif struck != "":
		_their_knocks += 1
		sound.say("clap", 0.0, 1.0, 0.3)
		them.horse.pose.hit = 1.0
		_verdict = "%s is hanging on by the mane." % _rider.who
	else:
		sound.say("ooh", 0.0, 1.0, 0.2)
		_verdict = _why(eye, ray)
	if hit and not i_fall:
		_shaky = true
		_verdict = "You have lost a stirrup. One more and you are off." if struck == "" else "Both lances gone, and one of your stirrups."
	if i_fall:
		_go_down()
		return
	if struck != "" or hit:
		# From the side, slowly, because it took all winter to get here.
		me.shown = true
		_slow_left = 1.9 if fell else 1.1
		_side = 1.0
		Engine.time_scale = 0.16
	else:
		state = Now.PAST


func _why(eye: Vector3, ray: Vector3) -> String:
	if _low <= 0.9:
		return "Your lance was still up." if _low < 0.3 else "You brought it down too late."
	if _carry > STEADY + 0.9:
		return "You had it down too long. Your arm went."
	var off := _chest() - eye
	var side := off.normalized().cross(Vector3.UP).normalized()
	var spot := eye + ray * off.dot(ray)
	var miss := spot - _chest()
	if miss.y > 0.55:
		return "Over the top."
	if miss.y < -0.4:
		return "Too low."
	return "Wide." if absf(miss.dot(side)) > 0.3 else "It slid off."


func _go_down() -> void:
	state = Now.DOWN
	Engine.time_scale = 0.35
	_fall = {"at": camera.global_position, "go": Vector3(-1.5, 3.2, 1.2), "turn": camera.global_basis.get_rotation_quaternion(), "spin": 0.0, "landed": false}
	me.off = true
	me.shown = false
	sound.say("gasp", 3.0, 0.9)
	sound.say("roar", -2.0, 1.0, 0.6)
	me.horse.visual._model.rider_visible = false


func _burst(at: Vector3, tone: Color, count: int) -> void:
	for i in count:
		if _splinters.size() >= 90:
			_splinters.pop_front()
		_splinters.append({"at": at, "go": Vector3(randf_range(-6, 6), randf_range(0.5, 7.5), randf_range(-5, 5)), "turn": Vector3(randf(), randf(), randf()).normalized(), "spin": randf_range(-20, 20), "age": 0.0,
			"size": randf_range(0.5, 2.6), "tone": tone if randf() < 0.45 else Color(0.80, 0.62, 0.40)})


func _process(delta: float) -> void:
	_chip(delta)
	_jolt = move_toward(_jolt, 0.0, delta * 2.2)
	if state == Now.WAIT or state == Now.RUN:
		_ride_eye(delta)
	elif state == Now.HIT:
		_slow_left -= delta / Engine.time_scale
		_watch(delta)
		if _slow_left < 0.35:
			Engine.time_scale = lerpf(Engine.time_scale, 0.9, 0.12)
		if _slow_left <= 0.0:
			Engine.time_scale = 1.0
			if them.off:
				if _slow_left < -0.9:
					_next_rider()
			else:
				_line_up(false)
	elif state == Now.PAST:
		_ride_eye(delta)
		if _since > 0.75:
			_line_up(false)
	elif state == Now.DOWN:
		_tumble(delta)


func _ride_eye(delta: float) -> void:
	var eye := _eye()
	me.point = _tip()
	var to := (_chest() - eye).normalized() if state != Now.PAST else Vector3(1, -0.02, -0.1).normalized()
	# The head turns with him, but not all the way: he goes past.
	var want := Vector3(1, 0.0, 0).lerp(to, 0.86).normalized()
	_look = want if _look == Vector3.ZERO else _look.lerp(want, 1.0 - exp(-delta * 9.0)).normalized()
	camera.position = eye
	camera.look_at(eye + _look - Vector3.UP * 0.035, Vector3.UP)
	var fast := clampf(me.horse.speed / 10.0, 0.0, 1.2)
	camera.rotate_object_local(Vector3.BACK, sin(me.horse.pose.phase * TAU) * 0.012 * fast + randf_range(-0.05, 0.05) * _jolt)
	camera.rotate_object_local(Vector3.RIGHT, sin((me.horse.pose.phase + 0.2) * TAU) * 0.008 * fast + randf_range(-0.05, 0.05) * _jolt)
	# It narrows as he comes.
	var gap := them.horse.position.x - me.horse.position.x
	camera.fov = lerpf(44.0, 27.0, smoothstep(0.0, 1.6, _since) if state == Now.RUN else 0.0) + 33.0 * pow(smoothstep(24.0, 4.0, gap), 1.5)
	sound.loop("res://assets/audio/bed_snowind.ogg").volume_db = -20.0 + 12.0 * fast
	if not _taught and state == Now.RUN and _since > 0.6:
		screen.say("Hold the right thumb to lower the lance" if screen.on_phone() else "Hold the mouse button to lower the lance", 1.6)
		_taught = true
	elif state == Now.RUN and _passes == 1 and _since > 1.5 and _low > 0.0:
		screen.say("Drag to aim at him" if screen.on_phone() else "Move the mouse to aim", 0.4)


func _watch(_delta: float) -> void:
	var middle := (them.horse.position + me.horse.position) / 2.0
	var who: Variant = them.horse.visual.rider_place() if them.off else null
	var on: Vector3 = who if who != null else middle + Vector3.UP * 1.8
	camera.position = Vector3(middle.x + 3.4, 1.35, RAIL_Z - 6.4)
	camera.look_at(on.lerp(middle + Vector3.UP * 1.7, 0.35), Vector3.UP)
	camera.fov = 46.0


func _tumble(delta: float) -> void:
	if not _fall.landed:
		_fall.go.y -= 9.8 * delta
		_fall.at += _fall.go * delta
		_fall.spin += delta * 3.2
		if _fall.at.y < 0.28:
			_fall.at.y = 0.28
			_fall.landed = true
			_jolt = 1.5
			_since = 0.0
			Engine.time_scale = 1.0
			sound.say("body", 4.0, 0.7)
			sound.say("scrapesand", 2.0, 1.2, 0.05)
			_end()
	var up_ := Quaternion(Vector3.RIGHT, minf(_fall.spin, 1.15))
	var over_ := smoothstep(0.0, 1.0, clampf(_fall.spin / 1.4, 0.0, 1.0))
	camera.position = _fall.at
	camera.quaternion = (_fall.turn as Quaternion) * Quaternion(Vector3.BACK, 0.38 * over_) * up_
	camera.rotate_object_local(Vector3.BACK, randf_range(-0.03, 0.03) * _jolt)
	camera.fov = lerpf(camera.fov, 74.0, 1.0 - exp(-delta * 4.0))


func _end() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var lines: Array[String] = []
	var count: String = ["Nobody", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"][downed] if downed < 11 else str(downed)
	lines.append("%s of them went first." % count if downed > 0 else "Nobody went before you.")
	if downed > best:
		if best > 0:
			lines.append("You had never done more than %d." % best)
		best = downed
		var file := ConfigFile.new()
		file.load("user://rough.cfg")
		file.set_value("joust", "best", best)
		file.save("user://rough.cfg")
	elif best > 0:
		lines.append("Your best is %d." % best)
	screen.finish("%s had you off" % _rider.who, lines)


func _chip(delta: float) -> void:
	var n := 0
	for bit in _splinters:
		bit.age += delta
		if bit.age > 4.0:
			continue
		bit.go.y -= 9.8 * delta
		bit.go *= 1.0 - 0.5 * delta
		bit.at += bit.go * delta
		if bit.at.y < 0.02:
			bit.at.y = 0.02
			bit.go = Vector3.ZERO
			bit.spin = 0.0
		_chips.set_instance_transform(n, Transform3D(Basis(bit.turn, bit.age * bit.spin).scaled_local(Vector3(1, 1, bit.size)), bit.at))
		_chips.set_instance_color(n, bit.tone)
		n += 1
	_chips.visible_instance_count = n
