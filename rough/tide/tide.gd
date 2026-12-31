extends Node3D
## Tide. The ponies have been out on the sandbanks all day, and the sea is coming back.
##
## You do not steer them. You ride where they do not want to be. Too close and they scatter, too far and they stop
## to eat, and none of them will go into the water first. There is no clock but the water.

const LOW := -1.2
const HIGH := 1.45
const RISES := 104.0  ## seconds from low water to nothing left to stand on

var flats := TideFlats.new()
var herd := TideHerd.new()
var spray := TideSpray.new()
var horse: RoughHorse
var sound := RoughSound.new()
var screen := RoughScreen.new()
var camera := Camera3D.new()
var hands: Callable

var clock := 0.0
var in_ := 0
var gone := 0
var over := false
var best := 0
var _press := false
var _shout_rest := 0.0
var _way := 0.0
var _at := Vector3.ZERO
var _told := {}
var _end_in := -1.0
var _back := 7.0
var _steps := 0.0


func _ready() -> void:
	add_child(flats)
	herd.flats = flats
	add_child(herd)
	add_child(spray)
	add_child(sound)
	add_child(screen)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.far = 1200.0
	camera.near = 0.15
	add_child(camera)
	camera.make_current()
	horse = RoughHorse.make(HorseRoster.BRAMBLE)
	horse.turn_rate = 1.75
	horse.quickens = 5.5
	add_child(horse)
	horse.visual._model.dress(&"country_tweed", &"havana", &"sand")
	sound.feet(horse, true)
	horse.footfall.connect(func(_leg: StringName, _s: float) -> void: _splash(horse.position, horse.ahead() * horse.speed, 1.0))
	herd.home.connect(func(one: TideHerd.Pony) -> void:
		in_ += 1
		screen.corner(str(in_), "in")
		if one == herd.mare and in_ < 26:
			_tell("mare", "The grey is in. The rest will want to be.", 2.6))
	herd.lost.connect(func(one: TideHerd.Pony) -> void:
		gone += 1
		sound.say("neigh", -8.0, 1.1)
		_tell("lost", "The tide has one of them.", 2.2)
		if one == herd.foal:
			screen.say("The foal.", 2.6))
	herd.balked.connect(func() -> void:
		_tell("balk", "Nobody wants to go in first. Shout." if screen.on_phone() else "Nobody wants to go in first. Space to shout.", 3.6))
	sound.loop("res://assets/audio/bed_surf.ogg", -14.0)
	sound.loop("res://assets/audio/bed_wind.ogg", -24.0)
	screen.again.connect(begin)
	var file := ConfigFile.new()
	if file.load("user://rough.cfg") == OK:
		best = file.get_value("tide", "best", 0)
	begin()


func begin() -> void:
	clock = 0.0
	in_ = 0
	gone = 0
	over = false
	_end_in = -1.0
	_told.clear()
	_shout_rest = 0.0
	flats.level = LOW
	herd.turn_out()
	horse.position = Vector3(4, 0, 10)
	horse.way = 0.0
	horse.speed = 7.0
	horse.sink = 0.0
	horse.ground = flats.height(4, 10)
	horse.reset_physics_interpolation()
	_way = 0.0
	_at = horse.position
	screen.corner("0", "in")
	screen.say("Thirty-two ponies out there. The tide has turned.", 3.4)
	sound.say("neigh", -12.0, 1.0, 1.2)


func _tell(what: String, words: String, seconds: float) -> void:
	if not _told.has(what):
		_told[what] = true
		screen.say(words, seconds)


func _physics_process(delta: float) -> void:
	clock += delta
	flats.level = lerpf(LOW, HIGH, pow(clampf(clock / RISES, 0.0, 1.0), 1.25))
	_ride(delta)
	herd.step(delta, horse)
	for one in herd.ponies:
		if one.go.length() > 2.5 and randf() < one.go.length() * delta * 0.85:
			_splash(one.at, one.go, one.size, one.at.distance_to(camera.position))
	if over:
		return
	# Nothing left to go back for: everybody is in, or gone.
	if in_ + gone >= herd.ponies.size() and _end_in < 0.0:
		_end_in = 1.6
	if clock > RISES + 26.0 and _end_in < 0.0:
		_end_in = 0.0
	if _end_in >= 0.0:
		_end_in -= delta
		if _end_in <= 0.0:
			_finish()


func _ride(delta: float) -> void:
	var steer := screen.steer
	var pace := screen.pace
	var press := screen.held
	if hands.is_valid():
		var asked: Vector3 = hands.call(self)
		steer = asked.x
		pace = asked.y
		press = asked.z > 0.5
	var deep := flats.depth(horse.position.x, horse.position.z)
	var swims := deep > 1.25
	horse.steer = steer
	horse.wanted = 7.6 + (5.0 * pace if pace > 0.0 else 5.8 * pace)
	horse.turn_rate = 1.75 if horse.speed > 4.0 else 2.4
	if over:
		horse.wanted = 0.0
	if swims:
		horse.wanted = minf(horse.wanted, 3.4)
		horse.stops = 9.0
	else:
		horse.wanted *= 1.0 - 0.45 * smoothstep(0.2, 1.25, deep)
		horse.stops = 7.0
	horse.sink = 0.0
	var bed := flats.height(horse.position.x, horse.position.z)
	horse.ground = lerpf(horse.ground, maxf(bed, flats.level - 1.32), 1.0 - exp(-delta * 10.0))
	horse.sink = 0.31 if swims else 0.0
	horse.ground += horse.sink if swims else 0.0
	var next := horse.position + horse.ahead() * 2.0
	horse.tilt = lerpf(horse.tilt, (flats.height(next.x, next.z) - bed) / 2.0 if not swims else 0.12, 1.0 - exp(-delta * 5.0))
	horse.step(delta)
	if swims:
		horse.ground -= horse.sink
	horse.position.x = clampf(horse.position.x, -105.0, 105.0)
	horse.position.z = clampf(horse.position.z, -150.0, 50.0)
	_shout_rest -= delta
	if press and not _press and _shout_rest <= 0.0 and not over:
		_shout_rest = 1.6
		herd.shout(horse.position + horse.ahead() * 4.0)
		horse.visual._model.rub(false)
		sound.say("heave", 4.0, 1.25)
		sound.say("clash", 0.0, 0.6)
		sound.say("clap", -20.0)
		sound.say("snort", -6.0, 1.1, 0.3)
	_press = press
	_teach()
	if deep > 0.1:
		_steps -= delta * horse.speed
		if _steps < 0.0:
			_steps = 2.2
			sound.play(load("res://race/sound/splash_%d.ogg" % (randi() % 7)), lerpf(-14.0, -3.0, clampf(deep, 0.0, 1.0)), randf_range(0.85, 1.15))


func _teach() -> void:
	if screen.saying() or over:
		return
	if clock > 3.6:
		_tell("ride", "Drag to steer, up to gallop, down to walk" if screen.on_phone() else "Arrows to steer, up to gallop, down to walk", 3.4)
	if clock > 8.0 and clock < 30.0:
		_tell("behind", "Get round behind them. They move away from you.", 3.4)
	if clock > 44.0:
		_tell("half", "It is over the flats now.", 2.4)
	if clock > 74.0:
		_tell("late", "The banks are going under.", 2.6)


func _splash(at: Vector3, go: Vector3, size: float, far := 0.0) -> void:
	var deep := flats.depth(at.x, at.z)
	if deep < 0.02 or far > 90.0:
		return
	var strong := clampf(go.length() / 10.0, 0.2, 1.2)
	var top := Vector3(at.x, flats.level + 0.05, at.z)
	for i in 1 if far > 40.0 else 4:
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		spray.throw_up(top + out * 0.55 * size, go * randf_range(0.25, 0.75) + out * 1.6 + Vector3.UP * randf_range(1.6, 5.4) * strong, randf_range(0.10, 0.30) * size * (2.4 if far > 40.0 else 1.0),
				Color(0.92, 0.84, 0.76, randf_range(0.30, 0.70)), randf_range(0.4, 0.8))


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var at := horse.get_global_transform_interpolated().origin
	var fast := clampf(horse.speed / 12.0, 0.0, 1.0)
	_way = lerp_angle(_way, horse.way + horse.turning * 0.25, 1.0 - exp(-delta * 3.2))
	_at = _at.lerp(at, 1.0 - exp(-delta * 16.0))
	if over:
		_way += delta * 0.12
	var behind := Vector3(sin(_way), 0, cos(_way))
	# High enough to see them over the horse's ears.
	var spot := _at + behind * (7.2 - 0.6 * fast) + Vector3.UP * (3.7 - 0.5 * fast)
	spot.y = maxf(spot.y, maxf(flats.height(spot.x, spot.z), flats.level) + 1.0)
	camera.position = spot
	camera.look_at(_at - behind * 9.0 + Vector3.UP * 1.0, Vector3.UP)
	camera.fov = lerpf(camera.fov, 58.0 + 9.0 * fast, 1.0 - exp(-delta * 3.0))
	var share := clampf(clock / RISES, 0.0, 1.0)
	sound.loop("res://assets/audio/bed_surf.ogg").volume_db = lerpf(-20.0, -7.0, share)
	# The drumming of all of them, when they run.
	var drum := 0.0
	for one in herd.ponies:
		if one.gait > 2.5:
			drum += clampf(1.0 - one.at.distance_to(at) / 45.0, 0.0, 1.0)
	if randf() < drum * delta * 5.0:
		sound.say("hoof", lerpf(-20.0, -7.0, clampf(drum / 12.0, 0.0, 1.0)), randf_range(0.75, 1.0))


func _finish() -> void:
	over = true
	gone = herd.ponies.size() - in_
	var all := herd.ponies.size()
	var lines: Array[String] = []
	if gone == 0:
		lines.append("Every one of them.")
	else:
		lines.append("%d went with the tide." % gone if gone > 1 else "One went with the tide.")
		if herd.foal.state != TideHerd.Is.HOME:
			lines.append("The foal was not one of the %d." % in_ if in_ > 0 else "Nor did the foal.")
		elif gone > 4:
			lines.append("You got the foal.")
	if in_ > best:
		if best > 0:
			lines.append("You had never got more than %d." % best)
		best = in_
		var file := ConfigFile.new()
		file.load("user://rough.cfg")
		file.set_value("tide", "best", best)
		file.save("user://rough.cfg")
	elif best > 0:
		lines.append("Your best is %d of %d." % [best, all])
	screen.finish("%d in" % in_, lines)
