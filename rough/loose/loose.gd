extends Node3D
## Loose. The rider is on the floor and there is a market on. You are the horse.
##
## They come for the rope that hangs from your head. Everyone who gets hold of it slows you down; tight turns,
## tables and the fountain take them off it again. It ends when enough of them hang on long enough to stop you.

const Doing := LooseCrowd.Doing
const LINK := 0.62
const LINKS := 11  ## knots in the rope
const FIRST := 3  ## the first one a hand can reach
const GALLOP := 9.6
const DRAG := 1.55  ## metres a second for each pair of hands
const FOUNTAIN := 3.35
const NAMES := {&"cake1": "The wedding cake", &"piano": "The piano", &"cask": "The cooperative's wine", &"awning": "", &"round": ""}

var surround: SquareSurround
var stuff := LooseStuff.new()
var crowd := LooseCrowd.new()
var horse: RoughHorse
var sound := RoughSound.new()
var screen := RoughScreen.new()
var camera := Camera3D.new()
## Somebody to press the buttons in tests: called with this game.
var hands: Callable

var bill := 0.0
var clock := 0.0
var free := false
var over := false
var best := 0.0
var _shown_bill := 0.0
var _rope: Array[Vector3] = []
var _rope_was: Array[Vector3] = []
var _line := MeshInstance3D.new()
var _strip := ImmediateMesh.new()
var _walls: Array[Plane] = []
var _stuck := 0.0
var _next := 0.0
var _press := false
var _again_in := 0.0
var _shake := 0.0
var _told := 0
var _cam_way := 0.0
var _cam_at := Vector3.ZERO
var _named := {}
var _bucket: LooseCrowd.Person
var _bucket_clock := 0.0
var _eating := 0.0
var _pail := MeshInstance3D.new()
var _intro := 0.0
var _thrown := false
var _shaken := 0
var _side := false
var _body := AnimatableBody3D.new()


func _ready() -> void:
	surround = (load("res://assets/arena/square/square_surround.tscn") as PackedScene).instantiate()
	add_child(surround)
	add_child(stuff)
	add_child(crowd)
	add_child(sound)
	add_child(screen)
	_solid()
	_line.mesh = _strip
	var hemp := StandardMaterial3D.new()
	hemp.albedo_color = Color(0.72, 0.62, 0.44)
	hemp.cull_mode = BaseMaterial3D.CULL_DISABLED
	hemp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line.material_override = hemp
	_line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_line)
	_pail.mesh = stuff._lathe([Vector2(0, 0.0), Vector2(0.12, 0.0), Vector2(0.17, 0.28), Vector2(0.155, 0.28), Vector2(0.14, 0.2), Vector2(0, 0.2)], 12, [Color(0.05, 0.16, 0.36), Color(0.05, 0.16, 0.36), Color(0.05, 0.16, 0.36), Color(0.03, 0.1, 0.2), Color(0.85, 0.34, 0.05)])
	_pail.material_override = stuff._plain(0.4)
	_pail.visible = false
	add_child(_pail)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	var trunk := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 2.3
	trunk.shape = capsule
	trunk.rotation.x = PI / 2.0
	trunk.position = Vector3(0, 0.95, -0.1)
	_body.add_child(trunk)
	add_child(_body)
	stuff.broken.connect(_on_broken)
	screen.again.connect(begin)
	sound.loop("res://assets/audio/bed_piazza0.ogg", -14.0)
	sound.loop("res://assets/audio/bed_piazza1.ogg", -17.0)
	var file := ConfigFile.new()
	if file.load("user://rough.cfg") == OK:
		best = file.get_value("loose", "best", 0.0)
	begin()


func _solid() -> void:
	var still := StaticBody3D.new()
	still.collision_layer = 1
	add_child(still)
	var floor_ := CollisionShape3D.new()
	floor_.shape = WorldBoundaryShape3D.new()
	still.add_child(floor_)
	var ring := surround.outline
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var wall := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(a.distance_to(b), 1.2, 0.2)
		wall.shape = box
		wall.position = Vector3((a.x + b.x) / 2.0, 0.6, (a.y + b.y) / 2.0)
		wall.rotation.y = -(b - a).angle()
		still.add_child(wall)
		var inward := Vector2(a.y - b.y, b.x - a.x).normalized()
		if inward.dot(-a) < 0.0:
			inward = -inward
		_walls.append(Plane(Vector3(inward.x, 0, inward.y), inward.dot(a)))
	var basin := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = 3.0
	drum.height = 1.4
	basin.shape = drum
	basin.position.y = 0.7
	still.add_child(basin)


## She comes round the corner with somebody on top, sees the melons, and that is that.
func begin() -> void:
	if horse:
		remove_child(horse)
		horse.queue_free()
	horse = RoughHorse.make(HorseRoster.BRAMBLE)
	horse.turn_rate = 2.5
	horse.quickens = 9.0
	horse.stops = 12.0
	add_child(horse)
	horse.position = Vector3(20.0, 0, 0.6)
	horse.way = PI / 2.0
	horse.speed = 7.0
	horse.wanted = 7.0
	horse.reset_physics_interpolation()
	surround._horse = horse
	sound.feet(horse)
	horse.landed.connect(func(_i: float) -> void: _shake = maxf(_shake, 0.35))
	stuff.tidy()
	crowd.people.clear()
	bill = 0.0
	_shown_bill = 0.0
	clock = 0.0
	free = false
	over = false
	_stuck = 0.0
	_about = 0.0
	_next = 1.2
	_intro = 0.0
	_thrown = false
	_named.clear()
	_bucket = null
	_bucket_clock = 0.0
	_pail.visible = false
	_eating = 0.0
	_shaken = 0
	_cam_way = horse.way
	_cam_at = horse.position
	_rope.clear()
	for i in LINKS:
		_rope.append(_head())
	_rope_was = _rope.duplicate()
	screen.corner("")
	screen.say("")


func _head() -> Vector3:
	return horse.position + horse.ahead() * 1.35 + Vector3.UP * (1.45 + horse.lift * 0.0)


func _physics_process(delta: float) -> void:
	if over:
		horse.wanted = 0.0
		horse.steer = 0.0
		horse.step(delta)
		_follow_rope(delta)
		_people(delta)
		return
	if not free:
		_throw_off(delta)
	else:
		clock += delta
		_ride(delta)
	horse.step(delta)
	_keep_in()
	_smash()
	_follow_rope(delta)
	_people(delta)
	_body.position = horse.position
	_body.rotation = Vector3(0, horse.way, 0)


func _throw_off(delta: float) -> void:
	_intro += delta
	horse.wanted = 6.5
	horse.steer = 0.0
	# Round the fountain, since it is there.
	horse.steer = clampf(wrapf(PI / 2.0 + (0.55 if horse.position.x > 4.0 else -0.35) - horse.way, -PI, PI) * 2.0, -1.0, 1.0)
	if _intro > 0.75 and not _thrown:
		_thrown = true
		horse.kick = 1.0
		sound.say("neigh", 0.0, 1.0)
		horse.visual.throw_rider(horse.ahead() * 4.0 + Vector3.UP * 5.2 + horse.side() * 2.0, horse.side() * -7.0, 0.02)
		sound.say("gasp", 0.0, 1.0, 0.25)
		sound.say("ooh", 0.0, 1.0, 0.3)
		sound.say("body", 2.0, 0.8, 1.05)
		surround._wave(horse.position, 1, 0.9)
	if _intro > 1.7:
		free = true
		screen.say("You are the horse. Don't get caught.", 3.2)


func _ride(delta: float) -> void:
	if hands.is_valid():
		hands.call(self)
	else:
		horse.steer = screen.steer
	var press: bool = screen.held if not hands.is_valid() else _hands_press
	var on := holders()
	var pull := 0.0
	for one in on:
		pull += DRAG * lerpf(1.0, 0.6, one.tip)
	horse.wanted = maxf(GALLOP - pull, 0.5)
	if _eating > 0.0:
		_eating -= delta
		horse.wanted = 0.0
		horse.steer = 0.0
	else:
		_smell(delta)
	if _about != 0.0:
		_about_for += delta
		horse.wanted = 1.0
		horse.stops = 26.0
		horse.steer = 0.0
		horse.rear = lerpf(horse.rear, 0.75 if _about_for < 0.35 else 0.0, 1.0 - exp(-14.0 * delta))
		horse.way = wrapf(horse.way + _about * 4.6 * delta, -PI, PI)
		var open := horse.position + horse.ahead() * 4.5
		var clear := Vector2(open.x, open.z).length() > FOUNTAIN + 0.5
		for wall in _walls:
			clear = clear and wall.distance_to(open) > 0.4
		if (clear and _about_for > 0.25) or _about_for > 1.3:
			_about = 0.0
			horse.speed = maxf(horse.speed, 4.0)
	else:
		horse.rear = move_toward(horse.rear, 0.0, delta * 3.0)
		horse.stops = 12.0
	_again_in -= delta
	if press and not _press and _again_in <= 0.0:
		if horse.speed > 5.2 and on.size() < 3:
			horse.jump(1.05)
			sound.say("heave", -3.0)
			_again_in = 0.3
			for one in on:
				one.grip -= 0.9
		elif not horse.airborne:
			_buck(on)
	_press = press
	if horse.speed < 2.2 and on.size() >= 3:
		_stuck += delta
		if not screen.saying():
			screen.say("Kick" if screen.on_phone() else "Space, Space, Space", 0.5)
		if _stuck > 2.6:
			_caught()
	else:
		_stuck = maxf(_stuck - delta * 1.5, 0.0)
	_teach()
	_shown_bill = move_toward(_shown_bill, bill, maxf(absf(bill - _shown_bill) * 5.0, 60.0) * delta)
	screen.corner("€%s" % _thousands(_shown_bill), "%d:%02d" % [int(clock) / 60, int(clock) % 60])


var _hands_press := false
var _about := 0.0  ## which way she is coming round off a rail
var _about_for := 0.0


func _teach() -> void:
	if screen.saying():
		return
	var on := holders()
	if _told == 0 and clock > 3.4:
		_told = 1
		screen.say("Drag to steer, right thumb to jump" if screen.on_phone() else "Left and right to steer, Space to jump", 3.0)
	elif _told == 1 and on.size() > 0:
		_told = 2
		screen.say("They have your rope. Swing them into something.", 3.0)


static func _thousands(value: float) -> String:
	var text := str(int(value))
	return text if text.length() < 4 else text.left(-3) + "," + text.right(3)


func holders() -> Array[LooseCrowd.Person]:
	var out: Array[LooseCrowd.Person] = []
	for one in crowd.people:
		if one.doing == Doing.HOLD:
			out.append(one)
	return out


## Heels up. Whoever is nearest behind her lets go, and whatever stands there goes flying.
func _buck(on: Array[LooseCrowd.Person]) -> void:
	_again_in = 0.42
	horse.kick = 1.0
	sound.say("grunt", 0.0, 0.8)
	sound.say("body", -2.0, 1.1)
	var behind := horse.position - horse.ahead() * 1.9
	if stuff.plough(behind, 0.9, -horse.ahead() * 9.0) > 0.0:
		_shake = 0.6
	stuff.scatter(behind, 1.1, -horse.ahead() * 8.0)
	for one in on:
		one.grip -= randf_range(0.5, 1.7)
		if one.grip <= 0.0:
			_fling(one, (one.at - horse.position).normalized() * 5.0 + Vector3.UP * 3.8)
	for one in crowd.people:
		if one.doing == Doing.RUN and one.at.distance_to(behind) < 1.5:
			_fling(one, -horse.ahead() * 6.5 + Vector3.UP * 3.5)


## A bucket is a bucket. She will go to it unless she is ridden away, and there is nobody riding.
func _smell(delta: float) -> void:
	if _bucket == null or _bucket.doing != Doing.BUCKET:
		return
	var to := _bucket.at - horse.position
	to.y = 0.0
	var far := to.length()
	if far > 11.0:
		return
	var off := wrapf(atan2(-to.x, -to.z) - horse.way, -PI, PI)
	if absf(off) > 1.9:
		return
	horse.steer = clampf(horse.steer * 0.72 + clampf(off * 1.6, -1.0, 1.0) * 0.55 * smoothstep(11.0, 5.0, far), -1.0, 1.0)
	horse.wanted *= lerpf(0.72, 1.0, smoothstep(3.0, 11.0, far))
	if far < 2.0:
		_eating = 1.9
		_bucket_clock = 0.0
		_bucket.doing = Doing.RUN
		_bucket = null
		screen.say("Carrots.", 1.6)
		sound.say("snort", 0.0)
		for i in 3:
			sound.say("rub", -2.0, 0.9, 0.3 + i * 0.4)


func _keep_in() -> void:
	for spot: float in [1.25, -0.9]:
		var at := horse.position + horse.ahead() * spot
		for wall in _walls:
			var over_ := wall.distance_to(at) - 0.45
			if over_ < 0.0:
				horse.position -= wall.normal * over_
				_glance(wall.normal)
		var out := Vector3(at.x, 0, at.z)
		if out.length() < FOUNTAIN + 0.35 and horse.lift < 0.9:
			horse.position += out.normalized() * (FOUNTAIN + 0.35 - out.length())
			_glance(out.normalized())


## Along a rail or round a rim she slides, and loses pace for running at it square.
func _glance(normal: Vector3) -> void:
	var into := -horse.ahead().dot(normal)
	if into <= 0.0 or _about != 0.0:
		return
	# Run at it square, she sits down, goes up in front and comes round on her hocks.
	if into > 0.72 or (into > 0.25 and horse.speed < 3.5):
		var to_open := wrapf(atan2(horse.position.x, horse.position.z) - horse.way, -PI, PI)
		_about = signf(horse.steer) if absf(horse.steer) > 0.4 and absf(to_open) > 1.2 else signf(to_open)
		_about_for = 0.0
		if horse.speed > 5.0:
			sound.say("snort", 0.0)
			sound.say("knock", -2.0, 0.6)
			_shake = 0.5
		return
	if into > 0.4 and horse.speed > 4.0:
		horse.speed *= 1.0 - 0.5 * into
		_shake = maxf(_shake, 0.5 * into)
		sound.say("knock", 0.0, 0.6, 0.0, 0.3)
	var along := normal.cross(Vector3.UP)
	if along.dot(horse.ahead()) < 0.0:
		along = -along
	var to := wrapf(atan2(-along.x, -along.z) - horse.way, -PI, PI)
	horse.way += clampf(to, -0.09, 0.09) * (0.5 + into)


func _smash() -> void:
	if horse.speed < 1.5:
		return
	var going := horse.ahead() * horse.speed
	var bottom := horse.lift
	for spot: float in [0.9, -0.5]:
		var at := horse.position + horse.ahead() * spot
		var met := stuff.plough(at, 0.55, going, bottom, bottom + 2.3)
		if met > 0.0:
			horse.speed *= 1.0 - clampf(met / 520.0, 0.02, 0.24)
			_shake = maxf(_shake, clampf(met / 60.0, 0.25, 0.9))
			horse.pose.hit = 0.5
		if horse.lift < 0.5:
			stuff.scatter(at, 0.5, going)


func _on_broken(kind: StringName, price: float, _at: Vector3, hard: float) -> void:
	if over:
		return
	bill += price
	var level := clampf(-8.0 + hard, -8.0, 2.0)
	match kind:
		&"crate", &"board", &"trestle", &"pole", &"chair", &"round":
			sound.say("knock", level, 0.8, 0.0, 0.03)
			sound.say("rattle", level - 5.0, 0.9, 0.04, 0.12)
		&"cup", &"plate", &"bottle", &"pot":
			sound.say("ring", level, 1.5, 0.0, 0.025)
			sound.say("clash", level - 2.0, 1.7, 0.05, 0.1)
		&"cask":
			sound.say("knock", level + 3.0, 0.45, 0.0, 0.05)
			sound.say("hoof_hard", level, 0.6, 0.12, 0.1)
		&"cake1":
			sound.say("pat", 5.0, 0.5)
			sound.say("ooh", 3.0, 1.0, 0.1)
			sound.say("roar", 0.0, 1.0, 0.7)
		&"piano":
			_shake = 1.0
			sound.play(load("res://rough/loose/piano.ogg"), 6.0)
			sound.say("roar", 0.0, 1.0, 0.8)
		&"awning":
			sound.say("brush", 2.0, 0.6)
			sound.say("ooh", -5.0, 1.0, 0.15, 2.5)
			surround._wave(horse.position, 0, 0.7)
	if NAMES.get(kind, "") != "" and not _named.has(kind):
		_named[kind] = true
		screen.say("%s. €%s." % [NAMES[kind], _thousands(900.0 if kind == &"cake1" else (1710.0 if kind == &"cask" else price))], 2.2)
		surround._wave(horse.position, 2, 0.99)


# The rope ----------------------------------------------------------------------------------------------------------

func _follow_rope(delta: float) -> void:
	var held := {}
	for one in crowd.people:
		if one.doing == Doing.HOLD:
			held[one.node] = one
	for i in range(1, LINKS):
		var go := (_rope[i] - _rope_was[i])
		_rope_was[i] = _rope[i]
		var grips: bool = held.has(i)
		var rub := 0.90 if grips else 0.965
		_rope[i] += Vector3(go.x * rub, go.y * 0.95 - (0.0 if grips else 9.8 * delta * delta), go.z * rub)
	_rope[0] = _head()
	_rope_was[0] = _rope[0]
	for round_ in 9:
		for i in range(1, LINKS):
			var apart := _rope[i] - _rope[i - 1]
			var far := apart.length()
			if far > LINK:
				var pull := apart * ((far - LINK) / far)
				if i == 1:
					_rope[i] -= pull
				else:
					# Someone hanging on it weighs more than hemp does.
					var share := 0.5
					if held.has(i) != held.has(i - 1):
						share = 0.12 if held.has(i) else 0.88
					_rope[i] -= pull * (share if i - 1 > 0 else 1.0)
					_rope[i - 1] += pull * (1.0 - share)
		for i in range(1, LINKS):
			if held.has(i):
				var one: LooseCrowd.Person = held[i]
				_rope[i].y = lerpf(1.05, 0.30, one.tip)
			_rope[i].y = maxf(_rope[i].y, 0.03)
			# Not through the horse.
			var from := _rope[i] - horse.position
			var along := clampf(from.dot(horse.ahead()), -1.2, 0.9)
			var off := from - horse.ahead() * along
			off.y = 0.0
			if off.length() < 0.55 and from.y < 1.6 and i > 1:
				var out := off.normalized() if off.length() > 0.02 else horse.side()
				_rope[i] += out * (0.55 - off.length())


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_draw_rope()
	_film(delta)


func _draw_rope() -> void:
	_strip.clear_surfaces()
	var eye := camera.global_position
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in LINKS:
		var next := _rope[mini(i + 1, LINKS - 1)] - _rope[maxi(i - 1, 0)]
		var wide := next.cross(eye - _rope[i]).normalized() * 0.020
		_strip.surface_add_vertex(_rope[i] - wide)
		_strip.surface_add_vertex(_rope[i] + wide)
	_strip.surface_end()


# People ------------------------------------------------------------------------------------------------------------

func _people(delta: float) -> void:
	if free and not over:
		_next -= delta
		if _next <= 0.0 and crowd.people.size() < LooseCrowd.MOST:
			_next = lerpf(4.4, 2.2, clampf(clock / 60.0, 0.0, 1.0))
			_send_one()
		_bucket_clock += delta
		if _bucket == null and _bucket_clock > 17.0:
			_bring_bucket()
	var taken := {}
	for one in crowd.people:
		if one.doing == Doing.HOLD:
			taken[one.node] = true
	for one in crowd.people:
		one.clock += delta
		match one.doing:
			Doing.RUN: _run(one, delta, taken)
			Doing.HOLD: _hang_on(one, delta)
			Doing.FLY, Doing.DIVE: _fly(one, delta)
			Doing.LIE:
				one.go = one.go.move_toward(Vector3.ZERO, 9.0 * delta)
				one.at += one.go * delta
				if one.clock > one.grip:
					one.tip = move_toward(one.tip, 0.0, delta * 1.6)
					if one.tip <= 0.0:
						one.roll = 0.0
						one.doing = Doing.RUN
						one.clock = 0.0
			Doing.BUCKET:
				var to := horse.position - one.at
				one.facing = lerp_angle(one.facing, atan2(to.x, to.z), 6.0 * delta)
				_pail.position = one.at + Vector3(sin(one.facing), 0, cos(one.facing)) * 0.42 + Vector3.UP * (0.72 + 0.05 * absf(sin(one.clock * 9.0)))
				if fmod(one.clock, 0.9) < delta:
					sound.say("bucket", -4.0, 1.2)
				if horse.position.distance_to(one.at) < 1.5 and horse.speed > 5.0:
					_dive(one)
					_bucket = null
	_pail.visible = _bucket != null


func _send_one() -> void:
	# Over the boards, from wherever the horse is not.
	var spots: Array[Vector3] = [Vector3(21.2, 0, -5), Vector3(21.2, 0, 5), Vector3(-21.2, 0, -5), Vector3(-21.2, 0, 5), Vector3(-10, 0, -12.6), Vector3(0, 0, -12.6), Vector3(9, 0, -12.6), Vector3(0, 0, 12.6), Vector3(12, 0, 12.6)]
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(horse.position) > b.distance_to(horse.position))
	crowd.join(spots[randi() % 4])


func _bring_bucket() -> void:
	for one in crowd.people:
		if one.doing == Doing.RUN and one.at.distance_to(horse.position) > 7.0:
			one.doing = Doing.BUCKET
			one.clock = 0.0
			one.tip = 0.0
			_bucket = one
			screen.say("Somebody has a bucket.", 2.0)
			return


func _run(one: LooseCrowd.Person, delta: float, taken: Dictionary) -> void:
	# Go for the nearest bit of rope nobody has, a little ahead of where it is.
	var aim := Vector3.INF
	var node := -1
	for i in range(FIRST, LINKS):
		if taken.has(i):
			continue
		var lead: Vector3 = _rope[i] + horse.ahead() * minf(horse.speed * 0.45, 4.0)
		if one.at.distance_to(lead) < one.at.distance_to(aim) or node < 0:
			aim = lead
			node = i
	if over:
		aim = horse.position - horse.ahead() * 3.0 + horse.side() * (one.luck * 6.0 - 3.0)
	if node < 0:
		aim = horse.position - horse.ahead() * 4.0
	var to := aim - one.at
	to.y = 0.0
	var want := to.normalized() * one.pace * (1.0 if to.length() > 0.6 else 0.2)
	# Round the things that are still standing, and round each other.
	for stand in stuff.sets:
		if stand.z > 0.0:
			var gap := Vector3(one.at.x - stand.x, 0, one.at.z - stand.y)
			if gap.length() < stand.z + 0.7:
				want += gap.normalized() * 5.0 * (stand.z + 0.7 - gap.length())
	var rim := Vector3(one.at.x, 0, one.at.z)
	if rim.length() < FOUNTAIN + 1.0:
		want += rim.normalized() * 6.0 * (FOUNTAIN + 1.0 - rim.length()) + rim.normalized().cross(Vector3.UP) * 3.0
	for other in crowd.people:
		var gap := one.at - other.at
		if other != one and gap.length() < 0.9:
			want += gap.normalized() * 3.0
	one.go = one.go.lerp(want.limit_length(one.pace), 1.0 - exp(-6.0 * delta))
	one.go.y = 0.0
	one.at += one.go * delta
	one.at.y = 0.0
	_keep_person_in(one)
	one.stride += one.go.length() / 2.3 * delta
	if one.go.length() > 0.4:
		one.facing = lerp_angle(one.facing, atan2(one.go.x, one.go.z), 9.0 * delta)
	if over:
		return
	# In front of a horse at a gallop is no place to stand.
	var from := one.at - horse.position
	var near := from.length()
	if horse.speed > 5.0 and near < 3.4 and from.normalized().dot(horse.ahead()) > 0.80 and not horse.airborne:
		_dive(one)
		return
	for i in range(FIRST, LINKS):
		if not taken.has(i) and Vector2(_rope[i].x - one.at.x, _rope[i].z - one.at.z).length() < 0.75 and one.clock > 0.4:
			one.doing = Doing.HOLD
			one.node = i
			one.clock = 0.0
			one.grip = randf_range(4.5, 7.5) + maxf(clock - 45.0, 0.0) * 0.12  # they learn
			taken[i] = true
			sound.say("grunt", -4.0, 1.4)
			return


func _dive(one: LooseCrowd.Person) -> void:
	var from := one.at - horse.position
	var side := horse.side() * (1.0 if from.dot(horse.side()) > 0.0 else -1.0)
	one.doing = Doing.DIVE
	one.go = side * 4.6 + Vector3.UP * 2.6 + horse.ahead() * 0.8
	one.facing = atan2(side.x, side.z)
	one.clock = 0.0
	one.spin = 0.0
	one.grip = randf_range(0.8, 1.5)
	sound.say("gasp", -3.0, 1.0, 0.0, 0.25)


func _hang_on(one: LooseCrowd.Person, delta: float) -> void:
	var was := one.at
	var rope := _rope[one.node]
	var back := rope - _rope[one.node - 1]
	back.y = 0.0
	back = back.normalized() if back.length() > 0.01 else -horse.ahead()
	# Feet on the ground while they can keep up, flat on their face when they can't.
	var pace := (one.go).length()
	one.tip = move_toward(one.tip, 1.0 if pace > 4.4 else (-0.22 if pace < 2.5 else 0.2), delta * 4.0)
	var stand_off := lerpf(0.45, 1.55, clampf(one.tip, 0.0, 1.0))
	var there := rope + back * stand_off
	one.at = Vector3(there.x, 0.0, there.z)
	one.facing = lerp_angle(one.facing, atan2(-back.x, -back.z), 12.0 * delta)
	one.go = one.go.lerp((one.at - was) / delta, 0.35)
	if one.tip > 0.7:
		one.at.y = 0.05 * absf(sin(one.clock * 17.0 + one.luck * 9.0))
		one.roll = 0.35 * sin(one.clock * 6.0 + one.luck * 20.0)
		one.grip -= delta * 0.9
		if randf() < delta * 7.0:
			sound.say("scrapesand", -9.0, 1.0, 0.0, 0.2)
	else:
		one.roll = move_toward(one.roll, 0.0, delta * 3.0)
		one.grip = minf(one.grip + delta * 0.25, maxf(one.grip, 7.5))
	if over:
		return
	# Tables, rails, the fountain: whatever they are swung into takes them off, and they take it with them.
	var fast := one.go.length()
	if fast > 3.6:
		var spot := one.at + Vector3.UP * 0.4
		if stuff.plough(spot, 0.45, one.go, 0.0, 1.2) > 4.0:
			_shake = maxf(_shake, 0.4)
			_fling(one, one.go * 0.5 + Vector3.UP * 3.0)
			return
		stuff.scatter(spot, 0.4, one.go * 0.7)
		for wall in _walls:
			if wall.distance_to(one.at) < 0.3:
				sound.say("knock", 3.0, 0.7)
				_fling(one, one.go.bounce(wall.normal) * 0.4 + Vector3.UP * 3.4)
				return
		if Vector2(one.at.x, one.at.z).length() < FOUNTAIN + 0.2:
			# Over the rim and in.
			sound.play(load("res://race/sound/splash_%d.ogg" % (randi() % 7)), 3.0)
			_fling(one, -one.at.normalized() * 2.0 + Vector3.UP * 4.6)
			return
	if one.grip <= 0.0:
		_fling(one, one.go * 0.7 + Vector3.UP * 1.6)


func _fling(one: LooseCrowd.Person, going: Vector3) -> void:
	one.doing = Doing.FLY
	one.go = going
	one.clock = 0.0
	one.spin = randf_range(-9.0, 9.0)
	one.at.y = maxf(one.at.y, 0.1)
	one.grip = randf_range(1.6, 3.4)
	_shaken += 1
	if not over:
		bill += 60.0  # a clean pair of trousers
	sound.say("gasp", 0.0, 0.9)
	sound.say("body", 0.0, 0.85, 0.4)
	surround._wave(one.at, 0, 0.6)
	if _shaken % 4 == 0:
		sound.say("clap", -5.0)


func _fly(one: LooseCrowd.Person, delta: float) -> void:
	one.go.y -= 11.0 * delta
	one.at += one.go * delta
	one.tip = move_toward(one.tip, 1.0, delta * 4.5)
	one.roll += one.spin * delta
	_keep_person_in(one)
	if one.go.y < 0.0 and stuff.plough(one.at, 0.4, one.go, 0.0, 1.0) > 0.0:
		one.go *= 0.7
	if one.at.y <= 0.0 and one.go.y < 0.0:
		one.at.y = 0.0
		one.go.y = 0.0
		one.go *= 0.5
		one.doing = Doing.LIE
		one.clock = 0.0


func _keep_person_in(one: LooseCrowd.Person) -> void:
	for wall in _walls:
		var over_ := wall.distance_to(one.at) - 0.35
		if over_ < 0.0:
			one.at -= wall.normal * over_


# The picture -------------------------------------------------------------------------------------------------------

func _film(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 1.9)
	var at := horse.get_global_transform_interpolated().origin
	at.y = 0.0
	_cam_at = at
	var fast := clampf(horse.speed / GALLOP, 0.0, 1.0)
	_cam_way = lerp_angle(_cam_way, horse.way + horse.turning * 0.22, 1.0 - exp(-delta * (3.6 if free else 2.0)))
	var on := holders().size()
	var back := 5.4 + 0.35 * on + (1.0 - fast) * 0.6
	var high := 2.75 + 0.2 * on
	if over:
		_cam_way += delta * 0.25
		back = 7.5
	var behind := Vector3(sin(_cam_way), 0, cos(_cam_way))
	var spot := at + behind * back
	# Inside the houses there is nothing to see.
	spot.x = clampf(spot.x, -25.0, 27.0)
	spot.z = clampf(spot.z, -16.0, 17.0)
	var lost := (at + behind * back - spot).length()
	spot.y = high + lost * 0.55
	# Not in the fountain either.
	camera.position = camera.position.lerp(spot, 1.0 - exp(-delta * 14.0)) if camera.position != Vector3.ZERO else spot
	var aim := at - behind * 3.2 + Vector3.UP * 1.05
	camera.look_at(aim, Vector3.UP)
	var jolt := _shake * _shake * 0.05
	camera.rotate_object_local(Vector3.BACK, randf_range(-jolt, jolt))
	camera.rotate_object_local(Vector3.RIGHT, randf_range(-jolt, jolt))
	camera.fov = lerpf(camera.fov, 62.0 + 10.0 * fast, 1.0 - exp(-delta * 4.0))


func _caught() -> void:
	over = true
	horse.speed = 0.0
	sound.say("snort", 2.0)
	sound.say("roar", -2.0, 1.0, 0.2)
	var hands_on := holders().size()
	surround._wave(horse.position, 2, 0.99)
	var record := bill > best
	var lines: Array[String] = ["Loose for %d:%02d. It took %s people." % [int(clock) / 60, int(clock) % 60, ["no", "one", "two", "three", "four", "five", "six", "seven", "eight"][mini(hands_on, 8)]]]
	if record and best > 0.0:
		lines.append("Your worst yet. It was €%s." % _thousands(best))
	elif best > 0.0:
		lines.append("Your worst is €%s." % _thousands(best))
	if record:
		best = bill
		var file := ConfigFile.new()
		file.load("user://rough.cfg")
		file.set_value("loose", "best", best)
		file.save("user://rough.cfg")
	screen.finish("€%s of damage" % _thousands(bill), lines)
