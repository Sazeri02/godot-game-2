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
var _tack: AudioStreamPlayer3D
var _body: AudioStreamPlayer3D
var _swell := 0.0
var _impact: AudioStreamPlayer3D
var _crowd: AudioStreamPlayer
var _reaction: AudioStreamPlayer
var _applause: AudioStreamPlayer
var _cheer: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _hush := 0.0
var _alone := 0.0  ## while the rider strokes the horse, the showground falls away
var _bell: AudioStreamPlayer
var _skid: AudioStreamPlayer3D
var _springing := false
var _held_breath := 0.0  ## seconds until the stand knows whether a rolling rail stays up


func _ready() -> void:
	for i in 5:
		_hooves.append(_at_horse(14.0))
	add_to_group(&"arena_life")
	_voice = _at_horse(9.0)
	_tack = _at_horse(7.0)
	_body = _at_horse(26.0)
	_impact = _at_horse(24.0)
	_skid = _at_horse(16.0)
	_skid.stream = _sound("skid_loop")
	_skid.stream.loop = true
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
			_horse.connect(&"jump_finished", _on_jump_finished)
			if _horse.has_signal(&"stumbled"):
				_horse.connect(&"stumbled", _on_stumbled)
			if _horse.has_signal(&"eased"):
				_horse.connect(&"eased", _snort.bind(-2.0))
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
		_body.global_position = here
		_tack.global_position = here + Vector3.UP * 0.7
		_follow_ride(delta)


## Air rushes past at speed, and the stand goes quiet while a fence is coming.
func _follow_ride(delta: float) -> void:
	var pace := clampf(absf(_horse.get("speed")) / 11.0, 0.0, 1.0)
	_wind.volume_db = lerpf(-46.0, -13.0, pow(pace, 0.75))
	_wind.pitch_scale = lerpf(0.75, 1.25, pace)
	_follow_feet(pace)
	var near: bool = _horse.get("strides_to_takeoff") < 3.5 and pace > 0.2
	_hush = move_toward(_hush, 1.0 if near else 0.0, delta * (1.6 if near else 0.7))
	_swell = move_toward(_swell, 0.0, delta * 0.16)
	_alone = move_toward(_alone, 0.0, delta * 0.28)
	if _held_breath > 0.0:
		_held_breath -= delta
		_hush = 1.6
		if _held_breath <= 0.0:
			# It stayed up. Everybody lets go.
			_react("gasp", -15.0)
			_reaction.pitch_scale = 0.78
	_crowd.volume_db = ambience_db - 7.0 * _hush - 12.0 * smoothstep(0.0, 0.7, _alone) + 9.0 * _swell


## Hind feet that slide out of a turn, and the push when the power under her is let go.
func _follow_feet(pace: float) -> void:
	var slide := absf(float(_horse.get("slide"))) if "slide" in _horse else 0.0
	if slide > 0.08 and pace > 0.2:
		if not _skid.playing:
			_skid.play(randf() * 1.2)
		var worry := smoothstep(0.08, 0.38, slide)
		_skid.global_position = _horse.global_position + _horse.global_basis.z.normalized() * 0.8
		_skid.volume_db = lerpf(-20.0, 3.0, sqrt(worry))
		_skid.pitch_scale = lerpf(1.12, 0.80, worry)
	elif _skid.playing:
		_skid.stop()
	var spring := float(_horse.get("_springing")) if "_springing" in _horse else 0.0
	if spring > 0.15 and not _springing:
		_play(_body, "takeoff", lerpf(-11.0, -1.0, spring))
		_body.pitch_scale = 0.82
		_say("breath", lerpf(-12.0, -4.0, spring))
	_springing = spring > 0.05


## Lifts the stands for a moment, 0 to 1. Reached through the group "arena_life", as in ArenaLife.
func excite(amount: float) -> void:
	_swell = maxf(_swell, amount)
	_react("cheer_short_%d" % randi_range(1, 2), lerpf(-15.0, -3.0, clampf(amount, 0.0, 1.0)))


## A hand runs down the horse's neck. HorseLife calls this at the start of every stroke.
func stroked() -> void:
	_alone = 1.0
	_play(_tack, "stroke_%d" % randi_range(1, 3), -9.0)
	if randf() < 0.3:
		_say("breath", -13.0)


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
	# Collected she is light on her feet; flat out she pounds.
	var pace := clampf((absf(_horse.get("speed")) - 4.5) / 6.0, 0.0, 1.0)
	player.volume_db = lerpf(-14.0, 1.0, clampf(strength, 0.0, 1.0)) + lerpf(-3.0, 4.0, pace) + randf_range(-1.5, 1.0)
	player.pitch_scale = lerpf(1.08, 0.90, pace) * randf_range(0.94, 1.06)
	player.play()
	# A working horse breathes out once a stride.
	_steps += 1
	if strength > 0.35 and _steps % 4 == 1:
		_play(_tack, "tack_%d" % randi_range(1, 3), -15.0 + 5.0 * strength)
	if strength > 0.55 and _steps % 4 == 0 and not _voice.playing:
		_say("breath", lerpf(-17.0, -5.0, pace))
		_voice.pitch_scale = lerpf(0.95, 1.22, pace)


## The horse blows out, and its head goes with it.
func _snort(level: float) -> void:
	_say("snort_%d" % randi_range(1, 3), level)
	get_tree().call_group(&"horse_life", &"snort")


func _on_took_off(_fence: Node3D, _quality: StringName) -> void:
	_say("breath", -4.0)
	_play(_body, "takeoff", -7.0)


func _on_landed(impact: float) -> void:
	_impact.stream = _sound("landing")
	_impact.volume_db = lerpf(-6.0, 3.0, clampf(impact, 0.0, 1.0))
	_impact.play()
	_play(_body, "landing_heavy", lerpf(-9.0, 2.0, clampf(impact, 0.0, 1.0)))
	if randf() < 0.3:
		_snort(-5.0)


## A clean jump gets a burst from the stands, a perfect one a bigger one.
func _on_jump_finished(jump: Dictionary) -> void:
	if jump.get("rail_down", false):
		return
	var perfect: bool = jump.get("quality", &"") == &"perfect"
	_swell = maxf(_swell, 0.45 if perfect else 0.2)
	_react("cheer_short_%d" % randi_range(1, 2), -10.0 if perfect else -17.0)


func _on_stumbled(strength: float) -> void:
	_play(_body, "landing_heavy", lerpf(-8.0, 1.0, strength))
	_snort(-3.0)
	_react("gasp", lerpf(-16.0, -6.0, strength))


func _on_rail(fence: Node3D, fell: bool) -> void:
	var player := AudioStreamPlayer3D.new()
	# In the jump-off a touched rail rolls in its cups before it makes up its mind.
	var rolls: bool = not fell and "hot" in _horse and _horse.get("hot")
	if rolls:
		_held_breath = 0.7
	elif fell:
		_held_breath = 0.0
	player.stream = _sound("pole_fall_%d" % randi_range(1, 2) if fell else "rail_roll_%d" % randi_range(1, 2) if rolls else "pole_rattle")
	player.unit_size = 18.0
	# A brush ticks, a clout cracks.
	var hit: float = _horse.get("hit_strength") if "hit_strength" in _horse else 0.6
	player.volume_db = 2.0 if rolls else lerpf(-9.0, 3.0, hit)
	player.pitch_scale = lerpf(1.14, 0.90, hit) * randf_range(0.97, 1.03)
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


func _play(player: AudioStreamPlayer3D, sound: String, volume: float) -> void:
	player.stream = _sound(sound)
	player.volume_db = volume + randf_range(-1.0, 1.0)
	player.pitch_scale = randf_range(0.94, 1.06)
	player.play()


func _say(sound: String, volume: float) -> void:
	_voice.stream = _sound(sound)
	_voice.volume_db = volume
	_voice.pitch_scale = randf_range(0.94, 1.06)
	_voice.play()


func _react(sound: String, volume: float) -> void:
	_reaction.stream = _sound(sound)
	_reaction.volume_db = volume
	_reaction.pitch_scale = 1.0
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
