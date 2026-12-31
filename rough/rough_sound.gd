class_name RoughSound
extends Node
## Plays the game's own recordings, now or in a moment. Loops are named and turned up and down.

var bank: SoundBank = preload("res://assets/audio/ride.res")
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _later: Array[Dictionary] = []
var _loops := {}
var _decode: Array[AudioStream] = []
var _rest := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 32:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	if AudioServer.has_method(&"register_stream_as_sample") and OS.has_feature("web"):
		for kind in bank.takes:
			_decode.append_array(bank.takes[kind])


func loop(path: String, level := -60.0) -> AudioStreamPlayer:
	if not _loops.has(path):
		var stream: AudioStreamOggVorbis = load(path)
		stream.loop = true
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = level
		player.autoplay = true
		add_child(player)
		_loops[path] = player
	return _loops[path]


## `rest` is the least time between two of a kind, so that forty lemons are not forty lemons at once.
func say(kind: String, level := 0.0, pitch := 1.0, wait := 0.0, rest := 0.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if rest > 0.0:
		if now - float(_rest.get(kind, -9.0)) < rest:
			return
		_rest[kind] = now
	if wait > 0.0:
		_later.append({"at": wait, "kind": kind, "level": level, "pitch": pitch})
	else:
		play(bank.pick(kind), level, pitch * randf_range(0.94, 1.06))


func play(stream: AudioStream, level := 0.0, pitch := 1.0) -> void:
	if level < -28.0:
		return
	var voice := _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = level - 5.0
	voice.pitch_scale = pitch
	voice.play()


func _process(delta: float) -> void:
	for i in mini(2, _decode.size()):
		AudioServer.register_stream_as_sample(_decode.pop_back())
	for i in range(_later.size() - 1, -1, -1):
		_later[i].at -= delta
		if _later[i].at <= 0.0:
			var due := _later[i]
			_later.remove_at(i)
			say(due.kind, due.level, due.pitch)


func feet(horse: RoughHorse, soft := false, away := 0.0) -> void:
	horse.footfall.connect(func(leg: StringName, strength: float) -> void:
		say("hoof", lerpf(-12.0, 1.0, strength) - away, 0.88 if soft else (0.95 if leg == &"lh" else 1.02))
		if leg == &"rf" and away < 6.0:
			say("puff", -11.0, 1.0))
	horse.landed.connect(func(impact: float) -> void:
		say("body", lerpf(-8.0, 0.0, impact) - away, 0.92)
		say("hoof_hard", 0.0 - away, 0.92, 0.02))
