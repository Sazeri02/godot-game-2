class_name ArenaAudio
extends Node
## All sound for a round. Finds the horse and the round by group, so it works in any arena.

const DIR := "res://assets/audio/"
const HOOVES := 6

## Overall level of the crowd and birds, in dB.
@export var ambience_db := -8.0
@export var birds := true

var _horse: Node3D
var _round: Node
var _hooves: Array[AudioStreamPlayer3D] = []
var _next_hoof := 0
var _last_hoof := -1
var _steps := 0
var _voice: AudioStreamPlayer3D
var _impact: AudioStreamPlayer3D
var _crowd: AudioStreamPlayer
var _reaction: AudioStreamPlayer
var _applause: AudioStreamPlayer
var _cheer: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _hush := 0.0
var _bell: AudioStreamPlayer


func _ready() -> void:
	for i in 5:
		_hooves.append(_at_horse(14.0))
	_voice = _at_horse(9.0)
	_impact = _at_horse(24.0)
	_crowd = _flat("crowd_loop", ambience_db, true)
	_crowd.play()
	if birds:
		_flat("birds_loop", ambience_db - 3.0, true).play()
	_applause = _flat("applause_loop", -60.0, true)
	_cheer = _flat("cheer", 0.0)
	_wind = _flat("wind_loop", -60.0, true)
	_wind.play()
	_reaction = _flat("gasp", -4.0)
	_bell = _flat("bell", 4.0)


func _process(delta: float) -> void:
	if not is_instance_valid(_horse):
		_horse = get_tree().get_first_node_in_group(&"player_horse") as Node3D
		if _horse:
			_horse.connect(&"footfall", _on_footfall)
			_horse.connect(&"took_off", _on_took_off)
			_horse.connect(&"landed", _on_landed)
			_horse.connect(&"rail_rubbed", _on_rail.bind(false))
			_horse.connect(&"rail_knocked", _on_rail.bind(true))
			_horse.connect(&"refused", _on_refused)
	if not is_instance_valid(_round):
		_round = get_tree().get_first_node_in_group(&"round_state")
		if _round:
			_round.connect(&"round_finished", _on_round_finished)
	if is_instance_valid(_horse):
		var here := _horse.global_position + Vector3.UP * 0.5
		for player in _hooves:
			player.global_position = here
		_voice.global_position = here + Vector3.UP
		_impact.global_position = here
		_follow_ride(delta)


## Air rushes past at speed, and the stand goes quiet while a fence is coming.
func _follow_ride(delta: float) -> void:
	var pace := clampf(absf(_horse.get("speed")) / 11.0, 0.0, 1.0)
	_wind.volume_db = lerpf(-46.0, -17.0, sqrt(pace))
	_wind.pitch_scale = lerpf(0.8, 1.15, pace)
	var near: bool = _horse.get("strides_to_takeoff") < 3.5 and pace > 0.2
	_hush = move_toward(_hush, 1.0 if near else 0.0, delta * (1.6 if near else 0.7))
	_crowd.volume_db = ambience_db - 7.0 * _hush


## Call when the starting bell goes.
func ring_bell() -> void:
	_bell.play()


func _on_footfall(_leg: StringName, strength: float) -> void:
	var pick := randi() % HOOVES
	if pick == _last_hoof:
		pick = (pick + 1) % HOOVES
	_last_hoof = pick
	var player := _hooves[_next_hoof]
	_next_hoof = (_next_hoof + 1) % _hooves.size()
	player.stream = _sound("hoof_%d" % (pick + 1))
	player.volume_db = lerpf(-14.0, 1.0, clampf(strength, 0.0, 1.0)) + randf_range(-1.5, 1.0)
	player.pitch_scale = randf_range(0.92, 1.08)
	player.play()
	# A working horse breathes out once a stride.
	_steps += 1
	if strength > 0.55 and _steps % 4 == 0 and not _voice.playing:
		_say("breath", -12.0)


func _on_took_off(_fence: Node3D, _quality: StringName) -> void:
	_say("breath", -4.0)


func _on_landed(impact: float) -> void:
	_impact.stream = _sound("landing")
	_impact.volume_db = lerpf(-6.0, 3.0, clampf(impact, 0.0, 1.0))
	_impact.play()
	if randf() < 0.3:
		_say("snort_%d" % randi_range(1, 3), -5.0)


func _on_rail(fence: Node3D, fell: bool) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = _sound("pole_fall_%d" % randi_range(1, 2) if fell else "pole_rattle")
	player.unit_size = 18.0
	player.finished.connect(player.queue_free)
	add_child(player)
	player.global_position = fence.global_position + Vector3.UP if fence else _horse.global_position
	player.play()
	if fell:
		_react("gasp", -5.0)


func _on_refused(_fence: Node3D, _reason: StringName) -> void:
	_say("snort_%d" % randi_range(1, 3), 0.0)
	_react("gasp_big", -9.0)


func _on_round_finished(result: Dictionary) -> void:
	if result.get("eliminated", false):
		return
	var clear: bool = result.get("clear", false)
	if clear:
		_cheer.play()
	_applause.volume_db = -40.0
	_applause.play()
	var tween := create_tween()
	tween.tween_property(_applause, "volume_db", -9.0 if clear else -13.0, 0.5)
	tween.tween_interval(7.0 if clear else 2.5)
	tween.tween_property(_applause, "volume_db", -50.0, 3.0)
	tween.tween_callback(_applause.stop)


func _say(sound: String, volume: float) -> void:
	_voice.stream = _sound(sound)
	_voice.volume_db = volume
	_voice.pitch_scale = randf_range(0.94, 1.06)
	_voice.play()


func _react(sound: String, volume: float) -> void:
	_reaction.stream = _sound(sound)
	_reaction.volume_db = volume
	_reaction.play()


func _at_horse(reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.unit_size = reach
	player.max_polyphony = 2
	add_child(player)
	return player


func _flat(sound: String, volume: float, loop := false) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var stream := _sound(sound)
	if loop:
		stream.loop = true
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


func _sound(title: String) -> AudioStreamOggVorbis:
	return load(DIR + title + ".ogg")
