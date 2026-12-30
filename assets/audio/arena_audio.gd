class_name ArenaAudio
extends Node
## All sound of a ride, cut from field recordings. Finds the horse and the round by group, so it works in any arena.
##
## The horse is nearest: feet, breath and leather are played when its body does them, never as a loop.
## The people sit in places round the ring, and each place murmurs, hushes and answers for itself.

const DIR := "res://assets/audio/"
const SPEED_OF_SOUND := 343.0
## Where people sit or stand if the arena doesn't say: [place, share of the crowd 0..1, how close to the ring 0..1].
const ROUND_THE_RING := [[Vector3(-34, 3, -8), 1.0, 0.3], [Vector3(-34, 3, 14), 0.8, 0.2], [Vector3(36, 2, 6), 0.7, 0.6], [Vector3(4, 2, -30), 0.5, 0.8], [Vector3(2, 2, 32), 0.7, 0.5]]
const PLACES_IN_YARD := [Vector3(30, 1.5, -24), Vector3(38, 1.5, -10), Vector3(-20, 1.5, -34), Vector3(14, 1.5, -36)]

## The horse in front, the people behind it, the yard behind them. Measured over whole rounds: nothing clips.
const MIX: Dictionary[StringName, float] = {&"Horse": -8.0, &"Stand": -5.0, &"Yard": -4.0}

## Overall level of the crowd and birds, in dB.
@export var ambience_db := -8.0
@export var birds := true
## Brick all round: a knocked pole comes back off the walls.
@export var walled := false
## People at work near the stables, and the loudspeaker of the ring next door.
@export var yard := true
## What this place has of its own: its ground underfoot, its birds, its echo. Used before the ring's sounds.
@export var place: SoundBank
## Always there, whoever rides: [recording, where, level in dB, metres it carries].
@export var air: Array = []
## Talk where people are, if not the ring's.
@export var talk: PackedStringArray = ["bed_open0", "bed_open2", "bed_open1", "bed_open3", "bed_far"]
@export var bird_calls: PackedStringArray = ["sparrow", "sparrow", "pigeon", "swallow", "rook"]
@export var bird_wait := Vector2(2.5, 9.0)
@export var work_calls: PackedStringArray = ["bucket", "sweep", "latch", "hammer", "neigh", "bark", "bucket", "neigh"]
## Once in a long while, from far off.
@export var far_call := "tannoy"
@export var far_from := Vector3(44, 7, -40)
@export var far_db := 3.0

var _bank: SoundBank = preload("res://assets/audio/ride.res")
var _horse: Node3D
var _round: Node
var _pools := {}
var _later: Array[Dictionary] = []
var _seats: Array[Dictionary] = []
var _wind: AudioStreamPlayer
var _leaves: AudioStreamPlayer
var _bell: AudioStreamPlayer
var _to_decode: Array[AudioStream] = []

var _clock := 0.0
var _hush := 0.0
var _alone := 0.0  ## while the rider strokes the horse, the showground falls away
var _swell := 0.0
var _held_breath := 0.0  ## seconds until the stand knows whether a rolling rail stays up
var _finished := false
var _clean := 0  ## fences jumped clean in a row
var _next_answer := 0.0

var _work := 0.0  ## how hard the horse has been working, 0..1; it blows for a while after
var _next_breath := 0.0
var _breath_in := false
var _next_blow := 8.0
var _next_foot := {}
var _next_slide := 0.0
var _springing := false
var _airborne := false
var _falling := {}
var _next_seat := 0.0
var _next_yard := 4.0
var _next_bird := 2.0
var _next_call := 9.0


func _ready() -> void:
	add_to_group(&"arena_life")
	for bus: StringName in MIX:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_volume_db(AudioServer.bus_count - 1, MIX[bus])
	_pools[&"Horse"] = _players(&"Horse", 14, 9.0)
	_pools[&"Stand"] = _players(&"Stand", 18, 24.0)
	_pools[&"Yard"] = _players(&"Yard", 5, 22.0)
	_pools[&"Walls"] = _players(&"Horse", 6, 20.0)
	for sound: Array in air:
		_blowing(sound[0], sound[1], sound[2], sound[3])
	_wind = _loop("bed_wind", &"Horse")
	_leaves = _loop("bed_leaves", &"Yard")
	_leaves.volume_db = ambience_db - 16.0
	_bell = _loop("bell", &"Yard", false)
	_seat_people()
	if AudioServer.has_method(&"register_stream_as_sample") and OS.has_feature("web"):
		for kind in _bank.takes:
			if place == null or not place.takes.has(kind):
				_to_decode.append_array(_bank.takes[kind])
		if place:
			for kind in place.takes:
				_to_decode.append_array(place.takes[kind])


func _process(delta: float) -> void:
	_clock += delta
	# A browser unpacks a sound the first time it is played. Do it beforehand, a few at a time.
	for i in mini(3, _to_decode.size()):
		AudioServer.register_stream_as_sample(_to_decode.pop_back())
	_find_ride()
	if is_instance_valid(_horse):
		_follow_ride(delta)
	_murmur(delta)
	_yard_noise()
	for i in range(_later.size() - 1, -1, -1):
		if _later[i].at <= _clock:
			_start(_later[i])
			_later.remove_at(i)


func _find_ride() -> void:
	if not is_instance_valid(_horse):
		_horse = get_tree().get_first_node_in_group(&"player_horse") as Node3D
		if _horse:
			var answers := {&"footfall": _on_footfall, &"took_off": _on_took_off, &"landed": _on_landed,
				&"rail_rubbed": _on_rubbed, &"rail_knocked": _on_knocked, &"refused": _on_refused,
				&"jump_finished": _on_jump_finished, &"stumbled": _on_stumbled, &"eased": _on_eased, &"felt": _on_felt, &"rider_fell": _on_fell}
			for moment: StringName in answers:
				if _horse.has_signal(moment):
					_horse.connect(moment, answers[moment])
	if not is_instance_valid(_round):
		_round = get_tree().get_first_node_in_group(&"round_state")
		if _round:
			_finished = false
			_clean = 0
			_round.connect(&"round_finished", _on_round_finished)


# --- The horse -------------------------------------------------------------------------------

func _follow_ride(delta: float) -> void:
	var pace := _pace()
	_wind.volume_db = lerpf(-52.0, -17.0, pow(pace, 0.8))
	_wind.pitch_scale = lerpf(0.75, 1.2, pace)
	_work = move_toward(_work, clampf(pace * 1.15, 0.0, 1.0), delta * (0.035 if pace > _work else 0.022))
	_alone = move_toward(_alone, 0.0, delta * 0.28)
	_swell = move_toward(_swell, 0.0, delta * 0.16)
	_breathe(pace)
	_slide(pace)
	_watch_poles()
	var spring := float(_horse.get("_springing")) if "_springing" in _horse else 0.0
	if spring > 0.15 and not _springing:
		_ride("heave", lerpf(-7.0, 0.0, spring), 0.9)
		_ride("puff", lerpf(-6.0, 0.0, spring), 0.92, 0.04)
	_springing = spring > 0.05
	if _held_breath > 0.0:
		_held_breath -= delta
		if _held_breath <= 0.0:
			_answer("ooh", 0.55, 0.92)  # It stayed up. Everybody lets go.


func _pace() -> float:
	return clampf(absf(_horse.get("speed")) / 9.5, 0.0, 1.0)


## In a canter the horse can only breathe with its legs, so that is done in _on_footfall.
## Standing or walking it blows, fast after hard work and slower as it recovers.
func _breathe(pace: float) -> void:
	if pace > 0.45 or _airborne:
		_next_breath = _clock + 0.5
		return
	if _clock >= _next_breath and _work > 0.12:
		_ride("draw" if _breath_in else ("huff" if _work > 0.5 else "puff"), lerpf(-20.0, -5.0, _work) - (5.0 if _breath_in else 0.0), randf_range(0.88, 0.98))
		_breath_in = not _breath_in
		_next_breath = _clock + lerpf(1.6, 0.42, _work) * randf_range(0.9, 1.12)
	if _clock >= _next_blow:
		_next_blow = _clock + randf_range(9.0, 26.0)
		_on_eased() if randf() < 0.6 else _ride("ring", -4.0)


func _on_footfall(leg: StringName, strength: float) -> void:
	var pace := _pace()
	# Two feet never touch down on the same instant.
	var wait := 0.0
	for other: StringName in _next_foot:
		if other != leg and absf(_clock - _next_foot[other]) < 0.03:
			wait = maxf(wait, _next_foot[other] - _clock + randf_range(0.045, 0.07))
	_next_foot[leg] = _clock + wait
	var hard := clampf(strength * 0.65 + pace * 0.45 + randf_range(-0.12, 0.12), 0.0, 1.0)
	var kind := "hoof_light" if hard < 0.42 else ("hoof_hard" if hard > 0.88 else "hoof")
	var hind := leg == &"lh" or leg == &"rh"
	var side := -0.35 if leg == &"lh" or leg == &"lf" else 0.35
	_ride(kind, lerpf(-15.0, 1.0, sqrt(hard)) + randf_range(-1.4, 0.8), (0.95 if hind else 1.02) * randf_range(0.96, 1.04), wait, side, 0.8 if hind else -0.8)
	if hard > 0.3 and place and place.takes.has("hoof_back"):
		# The nearer row of houses gives it back.
		var here := _horse.global_position
		_queue(&"Walls", _take("hoof_back"), Vector3(here.x, 5.0, 17.0 if here.z > 0.0 else -17.0), lerpf(-12.0, -1.0, hard), randf_range(0.97, 1.03), wait)
	if pace < 0.45:
		if hind and randf() < 0.30:
			_ride("creak", -10.0, randf_range(0.95, 1.1), 0.05)
		return
	# One breath to a stride: out as the leading foreleg takes the weight, in as she gathers behind.
	var pose: Object = _horse.get("pose")
	var leading := &"rf" if pose == null or int(pose.get("lead")) > 0 else &"lf"
	if leg == leading:
		_ride("puff", lerpf(-15.0, -4.5, _work) + randf_range(-2.0, 1.5), lerpf(0.94, 1.03, _work) * randf_range(0.95, 1.05), wait + 0.02)
		if _work > 0.7 and randf() < 0.35:
			_ride("huff", -11.0, 0.95, wait + 0.03)
		if randf() < 0.55:
			_ride("ring", randf_range(-13.0, -3.0), randf_range(0.92, 1.1), wait + 0.05)
	elif leg == (&"lh" if leading == &"rf" else &"rh"):
		_ride("creak", randf_range(-11.0, -5.0), randf_range(0.88, 1.06), wait + 0.03)
		if _work > 0.3:
			_ride("draw", lerpf(-22.0, -10.0, _work), randf_range(0.95, 1.08), wait + 0.01)


## A long soft blow through loose nostrils, or a snort; the head goes with it.
func _on_eased() -> void:
	_ride("blow" if randf() < 0.65 else "snort", -3.0, randf_range(0.92, 1.0))
	get_tree().call_group(&"horse_life", &"snort")


func _on_took_off(_fence: Node3D, _quality: StringName) -> void:
	_airborne = true
	var pose: Object = _horse.get("pose")
	var effort: float = clampf(float(pose.get("impact")), 0.0, 1.0) if pose else 0.6
	# Both hind feet drive, one a breath after the other, then leather and air.
	_ride("hoof_hard", lerpf(-2.0, 3.0, effort), 0.92, 0.0, -0.3, 0.8)
	_ride("hoof_hard", lerpf(-3.0, 2.0, effort), 0.97, 0.045, 0.3, 0.8)
	_ride("body", lerpf(-9.0, -2.0, effort), 0.95)
	if randf() < 0.25 + 0.6 * effort:
		_ride("grunt", lerpf(-10.0, -2.0, effort), randf_range(0.94, 1.04), 0.04)
	else:
		_ride("puff", -3.0, 0.95, 0.03)
	_ride("creak", -3.0, 0.78, 0.09)


func _on_landed(impact: float) -> void:
	_airborne = false
	_ride("body", lerpf(-7.0, 1.5, impact), lerpf(1.05, 0.88, impact), 0.03)
	_ride("heave", lerpf(-9.0, -1.0, impact), 0.92, 0.07)
	_ride("iron", lerpf(-10.0, -4.0, impact), randf_range(0.94, 1.06), 0.05)
	_ride("ring", -3.0, 0.95, 0.09)
	if randf() < 0.35 + 0.5 * impact:
		_ride("grunt", lerpf(-11.0, -4.0, impact), randf_range(0.9, 0.98), 0.06)
	_work = minf(_work + 0.03, 1.0)


func _on_stumbled(strength: float) -> void:
	_ride("body", lerpf(-4.0, 2.0, strength), 0.85)
	_ride("scrapesand", lerpf(-6.0, 0.0, strength), 0.95, 0.05)
	_ride("grunt", -2.0, 0.92, 0.08)
	_ride("iron", -3.0, 1.0, 0.12)
	_answer("gasp", 0.35 + 0.5 * strength)


## Out of the saddle there is a moment with no sound in it, and then the ground.
func _on_fell(how: StringName) -> void:
	_held_breath = 0.0
	_clean = 0
	_ride("creak", 0.0, 0.7)
	_ride("iron", -1.0, 0.95, 0.05)
	_answer("gasp", 1.0)
	var falls := 0.42 if how == &"slipped" else 0.85  # Time runs slower for the first of it.
	_ride("body", 4.0, 0.72, falls)
	_ride("fallsand", 1.0, 0.8, falls)
	_ride("scrapesand", -1.0, 0.8, falls + 0.08)
	_ride("grunt", -1.0, 1.3, falls + 0.1)


## Moments the rider should feel in the hands and the seat.
func _on_felt(kind: StringName, strength: float) -> void:
	var level := lerpf(-10.0, 0.0, strength)
	match kind:
		&"gather":
			_ride("heave", level - 2.0, 0.84)
			_ride("creak", level - 3.0, 0.8, 0.03)
		&"deep":
			_ride("grunt", level, 0.95)
			_ride("iron", level - 3.0, 1.0, 0.04)
		&"reach":
			_ride("heave", level, 0.8)
			_ride("creak", level, 0.74, 0.05)
			_answer("gasp", 0.4 * strength)
		&"first_push":
			_ride("body", level - 4.0, 0.95)
			_ride("puff", level - 1.0, 1.0, 0.02)
		&"push":
			# The breath of it comes with the spring, in _follow_ride; this is the ground.
			_ride("body", level - 6.0, 1.05)
			_ride("skidsand", level - 7.0, 1.1, 0.03)
		&"against":
			_ride("ring", level - 4.0, 0.88)
			_ride("creak", level - 3.0, 1.2, 0.03)
			_ride("grunt", level - 9.0, 0.85, 0.08)


## Hind feet that slide out of a turn: one scrape runs into the next, lower the further they go.
func _slide(pace: float) -> void:
	var slide := absf(float(_horse.get("slide"))) if "slide" in _horse else 0.0
	if slide < 0.08 or pace < 0.2 or _airborne or _clock < _next_slide:
		return
	var worry := smoothstep(0.08, 0.38, slide)
	_ride("skidsand" if randf() < 0.5 else "scrapesand", lerpf(-15.0, 1.0, sqrt(worry)), lerpf(1.08, 0.82, worry), 0.0, 0.0, 0.8)
	_next_slide = _clock + randf_range(0.20, 0.30)


## A hand runs down the horse's neck. HorseLife calls this at the start of every stroke.
func stroked() -> void:
	_alone = 1.0
	_ride("pat", -5.0)
	_ride("brush", -8.0, randf_range(0.8, 0.9), 0.08)
	_ride("brush", -10.0, randf_range(0.78, 0.86), 0.38)
	if randf() < 0.3:
		_ride("blow", -8.0, 0.95, 0.7)


# --- Poles -----------------------------------------------------------------------------------

func _on_rubbed(fence: Node3D) -> void:
	var hit := _hit()
	var at := _top(fence)
	_wood("rub", at, lerpf(-6.0, 0.0, hit))
	_wood("knock", at, lerpf(-15.0, -5.0, hit), 0.0, 0.0, 0.35)
	# The pole drops back into its cups, one end and then the other.
	var hot: bool = "hot" in _horse and _horse.get("hot")
	var wait := randf_range(0.13, 0.2)
	for i in (4 if hot else 2):
		_wood("seat", at + Vector3(randf_range(-1.6, 1.6), 0, 0), lerpf(-9.0, -2.0, hit) - 2.0 * i, wait, 0.0, 1.0)
		wait += randf_range(0.09, 0.17)
	_wood("rattle", at, -6.0, 0.05)
	if hot:
		_held_breath = 0.7
		_answer("gasp", 0.35)


func _on_knocked(fence: Node3D) -> void:
	_held_breath = 0.0
	_clean = 0
	var hit := _hit()
	var at := _top(fence)
	_wood("knock", at, lerpf(-4.0, 4.0, hit), 0.0, 0.35 + 0.4 * hit, 0.6 + 0.4 * hit)
	_wood("loose", at, lerpf(-6.0, 0.0, hit), 0.02)
	if walled:
		_wood("echo", Vector3(-at.x, 4.0, -at.z), lerpf(-8.0, 0.0, hit))
	_answer("groan", 0.6 + 0.4 * hit)
	for pole: Node in get_tree().get_nodes_in_group(&"poles"):
		if pole is RigidBody3D and pole.global_position.distance_to(fence.global_position) < 5.0:
			_falling[pole] = {"speed": 0.0, "until": _clock + 5.0, "hits": 0, "quiet": 0.0}


## A pole sounds when it really meets the ground: heavy first, then hopping, then it rolls out.
func _watch_poles() -> void:
	for pole: Variant in _falling.keys():
		if not is_instance_valid(pole) or _clock > _falling[pole].until:
			_falling.erase(pole)
			continue
		var body := pole as RigidBody3D
		var state: Dictionary = _falling[pole]
		var speed := body.linear_velocity.y
		var stopped: float = speed - state.speed
		state.speed = speed
		if stopped < 0.7 or _clock < state.quiet or body.freeze:
			continue
		var blow := clampf(stopped / 4.5, 0.0, 1.0)
		var low := body.global_position.y < 0.35
		_wood(("fallsand" if state.hits == 0 else "hopsand") if low else "clash", body.global_position, lerpf(-12.0, 2.0, sqrt(blow)))
		if low and state.hits == 0:
			_wood("rollsand", body.global_position, -5.0, 0.16)
			_wood("clash", body.global_position, -12.0, 0.01)
		state.hits += int(low)
		state.quiet = _clock + 0.09


func _hit() -> float:
	return clampf(float(_horse.get("hit_strength")), 0.0, 1.0) if "hit_strength" in _horse else 0.6


func _top(fence: Node3D) -> Vector3:
	return fence.global_position + Vector3.UP if fence else _horse.global_position + Vector3.UP


func _wood(kind: String, at: Vector3, level: float, wait := 0.0, from := 0.0, to := 1.0) -> void:
	_queue(&"Horse", _take(kind, from, to), at, level + 2.0, randf_range(0.97, 1.03), wait)


# --- The people ------------------------------------------------------------------------------

func _seat_people() -> void:
	var places: Array = get_parent().call(&"crowd_places") if get_parent().has_method(&"crowd_places") else ROUND_THE_RING
	var near := ["bed_few0", "bed_few1", "bed_kids"]
	for i in places.size():
		var seat := {"at": places[i][0], "share": places[i][1], "near": places[i][2], "mood": 1.0, "lag": randf_range(1.1, 2.4)}
		seat["beds"] = [_murmuring(talk[i % talk.size()], places[i][0], -5.0 + 10.0 * log(maxf(places[i][1], 0.05)) / log(10.0))]
		if places[i][2] > 0.35:
			seat["beds"].append(_murmuring(near[i % near.size()], places[i][0] + Vector3(2, 0, 1), -11.0 + 8.0 * places[i][2]))
		_seats.append(seat)


func _murmuring(sound: String, at: Vector3, level: float) -> AudioStreamPlayer3D:
	var player := _player(&"Stand", 20.0)
	player.stream = load(DIR + sound + ".ogg")
	player.stream.loop = true
	player.position = at
	player.pitch_scale = randf_range(0.95, 1.05)
	player.set_meta(&"level", level)
	player.volume_db = level + ambience_db
	player.play.call_deferred(randf() * player.stream.get_length() * 0.9)
	return player


## Talk dies away before a fence, first where people see it best, and comes back slowly after.
func _murmur(delta: float) -> void:
	var near := false
	if is_instance_valid(_horse):
		near = _airborne or (float(_horse.get("strides_to_takeoff")) < 4.5 and _pace() > 0.3)
	_hush = 1.0 if near or _held_breath > 0.0 else 0.0
	for seat in _seats:
		var riding := 0.35 if is_instance_valid(_horse) and _pace() > 0.4 and not _finished else 0.0
		var wish := 1.0 - maxf(_hush * 0.95, riding)
		seat.mood = move_toward(seat.mood, wish, delta * seat.lag * (0.9 if wish < seat.mood else 0.35))
		for bed: AudioStreamPlayer3D in seat.beds:
			bed.volume_db = bed.get_meta(&"level") + ambience_db - 20.0 * pow(1.0 - seat.mood, 1.3) - 14.0 * smoothstep(0.0, 0.7, _alone) + 5.0 * _swell


## Every place answers for itself: a little later the further off it is, with voices of its own.
func _answer(kind: String, size: float, rate := 1.0) -> void:
	if _clock < _next_answer and kind != "groan":
		return
	_next_answer = _clock + 0.5
	for seat in _seats:
		if randf() > seat.share + 0.35:
			continue
		var wait: float = randf_range(0.16, 0.42) + _away(seat.at) / SPEED_OF_SOUND
		_queue(&"Stand", _take(kind), seat.at, lerpf(-15.0, 1.0, sqrt(size)) + 6.0 * log(seat.share) / log(10.0), rate * randf_range(0.94, 1.06), wait)


## Hands and voices for some seconds. They begin one after another and end that way.
func _applaud(size: float, seconds: float, voices: bool) -> void:
	for seat in _seats:
		var began: float = randf_range(0.15, 0.6) + _away(seat.at) / SPEED_OF_SOUND
		var level: float = lerpf(-16.0, 1.0, size) + 6.0 * log(seat.share) / log(10.0)
		var ends: float = seconds * randf_range(0.75, 1.05)
		var hands := "clap" if size > 0.45 and seat.share > 0.45 else "some"
		var at := began
		while at < ends:
			var long := minf(4.4, ends - at + 0.8)
			_queue(&"Stand", _take(hands), seat.at, level, randf_range(0.96, 1.05), at, long, 0.35 if at == began else 0.7)
			at += 3.5
		if voices:
			_queue(&"Stand", _take("roar"), seat.at, level - 1.0, randf_range(0.95, 1.06), began * 0.6, minf(seconds * 0.7, 6.0), 0.2)
		for i in 1 + int(seat.near * 2.5):
			_queue(&"Stand", _take("one"), seat.at + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), level - randf_range(4.0, 9.0), randf_range(0.95, 1.05), ends - randf_range(0.6, 1.8), 2.2, 0.1)


## Lifts the stands for a moment, 0 to 1. Reached through the group "arena_life", as in ArenaLife.
func excite(amount: float) -> void:
	_swell = maxf(_swell, amount)
	_applaud(0.25 + 0.6 * clampf(amount, 0.0, 1.0), 1.6 + 2.5 * amount, amount > 0.5)


## The stand counts with you. Nothing for the first fences, then a breath let out, then hands.
func _on_jump_finished(jump: Dictionary) -> void:
	if jump.get("rail_down", false) or _finished:
		return
	_clean += 1
	var perfect: bool = jump.get("quality", &"") == &"perfect"
	_swell = maxf(_swell, 0.35 if perfect else 0.15)
	if _held_breath > 0.0:
		return
	if _clean >= 5:
		_applaud(clampf(0.12 + 0.05 * _clean, 0.0, 0.6), 1.7, _clean >= 8)
	elif perfect or _clean == 3:
		_answer("ooh", 0.22 if perfect else 0.12)


func _on_refused(_fence: Node3D, _reason: StringName) -> void:
	_clean = 0
	_ride("skidsand", 1.0, 0.9)
	_ride("scrapesand", -1.0, 0.88, 0.2)
	_ride("snort", 1.0, 0.96, 0.5)
	_ride("iron", -3.0, 1.0, 0.25)
	_answer("groan", 0.45)


func _on_round_finished(result: Dictionary) -> void:
	_finished = true
	if result.get("eliminated", false):
		return
	var clear: bool = result.get("clear", false)
	_swell = 1.0 if clear else 0.4
	_applaud(0.95 if clear else 0.42, 9.0 if clear else 4.0, clear)


func _away(at: Vector3) -> float:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position.distance_to(at) if camera else 30.0


# --- Round the ring --------------------------------------------------------------------------

## Call when the starting bell goes.
func ring_bell() -> void:
	_finished = false
	_bell.volume_db = 2.0
	_bell.play()


## Things that happen whether you ride or not. Never while the ring holds its breath.
func _yard_noise() -> void:
	if _hush > 0.0 or _finished:
		return
	if birds and _clock > _next_bird:
		_next_bird = _clock + randf_range(bird_wait.x, bird_wait.y)
		var bird: String = bird_calls[randi() % bird_calls.size()]
		_queue(&"Yard", _take(bird), Vector3(randf_range(-36, 36), 9.0, randf_range(-32, 32)), ambience_db - randf_range(2.0, 9.0), randf_range(0.96, 1.04))
	if not yard:
		return
	if _clock > _next_yard:
		_next_yard = _clock + randf_range(6.0, 17.0)
		var work: String = work_calls[randi() % work_calls.size()]
		_queue(&"Yard", _take(work), PLACES_IN_YARD.pick_random(), ambience_db + randf_range(-3.0, 3.0), randf_range(0.95, 1.05))
	if _clock > _next_call:
		_next_call = _clock + randf_range(16.0, 40.0)
		_queue(&"Yard", _take(far_call), far_from, ambience_db + far_db, 1.0)


# --- Playing ---------------------------------------------------------------------------------

func _take(kind: String, from := 0.0, to := 1.0) -> AudioStream:
	return (place if place and place.takes.has(kind) else _bank).pick(kind, from, to)


func _blowing(sound: String, at: Vector3, level: float, reach: float) -> void:
	var player := _player(&"Yard", reach)
	player.stream = load(DIR + sound + ".ogg")
	player.stream.loop = true
	player.position = at
	player.volume_db = level
	player.pitch_scale = randf_range(0.97, 1.03)
	player.play.call_deferred(randf() * player.stream.get_length() * 0.9)


## Something the horse or its tack does. `side` and `back` are metres from the middle of the horse.
func _ride(kind: String, level: float, rate := 1.0, wait := 0.0, side := 0.0, back := 0.0) -> void:
	_queue(&"Horse", _take(kind), Vector3(side, 0.6, back), level, rate, wait, 0.0, 0.0, true)


## `seconds` cuts the take short with a fade; `rise` lets it come up. `on_horse`: `at` goes with the horse.
func _queue(bus: StringName, stream: AudioStream, at: Vector3, level: float, rate: float, wait := 0.0, seconds := 0.0, rise := 0.0, on_horse := false) -> void:
	var sound := {"bus": bus, "stream": stream, "place": at, "level": level, "rate": rate, "at": _clock + wait, "seconds": seconds, "rise": rise, "on_horse": on_horse}
	if wait <= 0.0:
		_start(sound)
	else:
		_later.append(sound)


func _start(sound: Dictionary) -> void:
	var pool: Array = _pools[sound.bus]
	var player: AudioStreamPlayer3D = pool[0]
	for free: AudioStreamPlayer3D in pool:
		if not free.playing:
			player = free
			break
	# All busy: the one at the head of the list has played longest.
	pool.erase(player)
	pool.append(player)
	if player.has_meta(&"fade"):
		(player.get_meta(&"fade") as Tween).kill()
		player.remove_meta(&"fade")
	player.stream = sound.stream
	player.pitch_scale = sound.rate
	player.volume_db = sound.level
	var place: Vector3 = sound.place
	if sound.on_horse and is_instance_valid(_horse):
		place = _horse.global_transform * place
	player.global_position = place
	if sound.seconds > 0.0:
		var fade := create_tween()
		if sound.rise > 0.0:
			player.volume_db = sound.level - 30.0
			fade.tween_property(player, "volume_db", sound.level, sound.rise).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		var tail: float = minf(1.2, sound.seconds * 0.5)
		fade.tween_interval(maxf(sound.seconds - sound.rise - tail, 0.01))
		fade.tween_property(player, "volume_db", sound.level - 36.0, tail).set_ease(Tween.EASE_IN)
		fade.tween_callback(player.stop)
		player.set_meta(&"fade", fade)
	player.play()


func _players(bus: StringName, count: int, reach: float) -> Array:
	var pool := []
	for i in count:
		pool.append(_player(bus, reach))
	return pool


func _player(bus: StringName, reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.unit_size = reach
	player.bus = bus
	player.attenuation_filter_cutoff_hz = 20500.0
	add_child(player)
	return player


func _loop(sound: String, bus: StringName, on := true) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(DIR + sound + ".ogg")
	player.stream.loop = on
	player.volume_db = -60.0
	player.bus = bus
	add_child(player)
	if on:
		player.play()
	return player
