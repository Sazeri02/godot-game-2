class_name RaceSound
extends Node
## Six horses on wet ground, the wind, and the bells you are riding towards. Recordings only.

const SEEN := 26.0  ## metres at which another horse is still heard

var race: Race
var _bank: SoundBank = preload("res://assets/audio/ride.res")
var _splashes: Array[AudioStream] = []
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _wind: AudioStreamPlayer
var _wood: AudioStreamPlayer
var _bells: AudioStreamPlayer
var _people: AudioStreamPlayer
var _breath := 0
var _later: Array[Dictionary] = []
var _to_decode: Array[AudioStream] = []
var _home := false


func _init(of: Race) -> void:
	race = of


func _ready() -> void:
	for i in 7:
		_splashes.append(load("res://race/sound/splash_%d.ogg" % i))
	# Left, middle and right: a browser plays these as plain samples, and only knows what it is told at the start.
	for i in 30:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Master"
		add_child(voice)
		_voices.append(voice)
	_wind = _loop("res://assets/audio/bed_wind.ogg")
	_wood = _loop("res://assets/audio/bed_leaves.ogg")
	_people = _loop("res://assets/audio/bed_few0.ogg")
	_bells = _loop("res://race/sound/bells.ogg")
	if AudioServer.has_method(&"register_stream_as_sample") and OS.has_feature("web"):
		for kind: String in ["hoof", "hoof_hard", "hoof_light", "puff", "huff", "draw", "creak", "body", "grunt", "heave", "iron", "ring", "brush", "sweep", "bark"]:
			if _bank.takes.has(kind):
				_to_decode.append_array(_bank.takes[kind])
		_to_decode.append_array(_splashes)
	for horse in race.horses:
		horse.footfall.connect(_foot.bind(horse))
		horse.splashed.connect(func(strength: float) -> void:
			_play(_splashes[randi() % _splashes.size()], lerpf(-12.0, -1.0, strength) + _far(horse), randf_range(0.8, 1.15)))
		horse.landed.connect(func(impact: float) -> void:
			_say("body", lerpf(-8.0, 0.0, impact) + _far(horse), 0.92)
			_say("hoof_hard", _far(horse) + 1.0, 0.92, 0.02)
			_say("hoof_hard", _far(horse), 0.97, 0.10)
			if horse == race.player:
				_say("grunt", -7.0, 0.95, 0.05)
				_say("iron", -8.0, 1.0, 0.06))
		horse.crossed.connect(_crossed.bind(horse))
	var me := race.player
	me.took_off.connect(func(_kind: StringName) -> void:
		_say("body", -5.0, 0.98)
		_say("heave", -5.0, 0.95, 0.03)
		_say("creak", -6.0, 0.8, 0.1))
	me.bumped.connect(func(_other: RaceHorse, strength: float) -> void:
		_say("body", lerpf(-7.0, 1.0, strength), 1.05)
		_say("creak", -5.0, 0.9, 0.03)
		_say("iron", -6.0, 1.0, 0.02)
		if strength > 0.45:
			_say("snort", -8.0, 1.0, 0.12))
	me.hit_thing.connect(func(_what: StringName) -> void:
		_say("knock", 0.0, 0.6)
		_say("grunt", 0.0, 0.9, 0.05))
	me.propped.connect(func() -> void: _say("snort", -5.0))
	me.fell.connect(func() -> void:
		_say("body", 3.0, 0.8)
		_say("scrapesand", 0.0, 0.85, 0.06)
		_say("grunt", 0.0, 0.85, 0.08)
		_say("gasp", -6.0, 1.0, 0.25))
	race.finished.connect(func(place: int, _time: float) -> void:
		_say("roar" if place <= 2 else "clap", -7.0 if place <= 2 else -10.0))


func _loop(path: String) -> AudioStreamPlayer:
	var stream: AudioStreamOggVorbis = load(path)
	stream.loop = true
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -60.0
	player.autoplay = true
	add_child(player)
	return player


## How much quieter a horse is for being over there, in dB.
func _far(horse: RaceHorse) -> float:
	if horse == race.player:
		return 0.0
	return -5.0 - 19.0 * clampf(horse.at.distance_to(race.player.at) / SEEN, 0.0, 1.6)


func _say(kind: String, level: float, pitch := 1.0, wait := 0.0) -> void:
	if not _bank.takes.has(kind):
		return
	if wait > 0.0:
		_later.append({"at": wait, "kind": kind, "level": level, "pitch": pitch})
		return
	_play(_bank.pick(kind), level, pitch * randf_range(0.95, 1.05))


func _play(stream: AudioStream, level: float, pitch: float) -> void:
	if level < -26.0:
		return
	var voice := _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = level - 5.0
	voice.pitch_scale = pitch
	voice.play()


func _foot(leg: StringName, strength: float, horse: RaceHorse) -> void:
	var mine := horse == race.player
	var away := _far(horse)
	if not mine and (away < -20.0 or leg == &"rh" or leg == &"rf"):
		return
	var soft := horse.ground_now == RaceCountry.Ground.PLOUGH or horse.ground_now == RaceCountry.Ground.LEAVES
	var kind := "hoof_hard" if horse.ground_now == RaceCountry.Ground.LANE else "hoof"
	_say(kind, lerpf(-10.0, 1.5, strength) - (4.0 if soft else 0.0) + away, 0.88 if soft else (0.95 if leg == &"lh" else 1.02))
	if not mine:
		return
	if leg == &"rf":
		var tired := horse.pose.effort
		_say("huff" if tired > 0.6 else "puff", lerpf(-13.0, -1.0, tired), lerpf(0.95, 1.06, tired))
		if randf() < 0.4:
			_say("ring", randf_range(-14.0, -7.0))
	elif leg == &"lh":
		_say("draw", lerpf(-22.0, -7.0, horse.pose.effort), 1.0)
		_say("creak", randf_range(-13.0, -8.0))


func _crossed(kind: StringName, _quality: float, what: StringName, horse: RaceHorse) -> void:
	var away := _far(horse)
	var hedge := what in [&"brush", &"bullfinch", &"ditch"]
	if hedge and kind != &"clean":
		_say("brush", 1.0 + away, 0.8)
		_say("sweep", -3.0 + away, 1.5)
	elif kind == &"hit" or kind == &"fell":
		_say("knock", 2.0 + away, 0.72)
		_say("rattle", -3.0 + away, 0.8, 0.03)
	if kind == &"fell" and horse != race.player:
		_say("body", away + 3.0, 0.85)
		_say("scrapesand", away, 0.8, 0.1)


func _process(delta: float) -> void:
	for i in mini(2, _to_decode.size()):
		AudioServer.register_stream_as_sample(_to_decode.pop_back())
	for i in range(_later.size() - 1, -1, -1):
		_later[i].at -= delta
		if _later[i].at <= 0.0:
			var due := _later[i]
			_later.remove_at(i)
			_say(due.kind, due.level, due.pitch)
	var me := race.player
	var pace := clampf(me.speed / 17.0, 0.0, 1.0)
	_wind.volume_db = lerpf(-46.0, -13.0, pow(pace, 0.7)) + (3.0 if me.airborne else 0.0)
	_wind.pitch_scale = lerpf(0.8, 1.25, pace)
	_wood.volume_db = lerpf(_wood.volume_db, -16.0 if RaceCountry.in_wood(me.at.y) else -34.0, 1.0 - exp(-delta * 3.0))
	var left := maxf(RaceCountry.FINISH - me.at.y, 0.0)
	_bells.volume_db = -5.0 - 30.0 * pow(clampf(left / 1250.0, 0.0, 1.0), 0.6)
	var near := minf(left, absf(me.at.y) * 2.0 + 20.0)
	_people.volume_db = -8.0 - 40.0 * clampf(near / 170.0, 0.0, 1.0)
	if not _home and left < 75.0 and race.running:
		_home = true
		_say("roar", -13.0)
	elif left > 200.0:
		_home = false
