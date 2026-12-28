class_name ModelHorse
extends HorseVisual
## Drives the animated horse in assets/horse from the stride itself. Clips are never "played": each
## tick they are set to the exact phase the controller is in, so hooves, sound and physics agree.

const META_PATH := "res://assets/horse/horse_meta.json"
const CLIPS: Array[StringName] = [
	&"idle", &"walk", &"trot", &"canter_l", &"canter_r", &"gallop", &"stop", &"jump"]
## Seconds to blend into each kind of movement.
const GAIT_BLEND := 0.16
const JUMP_BLEND := 0.05

var _tree := AnimationTree.new()
var _lengths: Dictionary = {}
var _weights: Dictionary = {}
var _takeoff := 0.32
var _landing := 0.97
var _jump_end := 1.43
var _jump_start_phase := 0.76
var _idle_time := 0.0
var _stop_time := 0.0
var _shuffle := 0.0
var _landing_done := true


func _ready() -> void:
	var model := (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	add_child(model)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.stop()
	_read_meta()
	_build_tree(player)


func _read_meta() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	var jump: Dictionary = meta["clips"]["jump"]
	_takeoff = jump["takeoff"]
	_landing = jump["landing"]
	_jump_end = jump["end"]
	_jump_start_phase = jump["start_phase"]


## One seekable input per clip, laid over each other in the order of CLIPS.
func _build_tree(player: AnimationPlayer) -> void:
	var graph := AnimationNodeBlendTree.new()
	var below := &""
	for clip in CLIPS:
		_lengths[clip] = player.get_animation(clip).length
		_weights[clip] = 1.0 if clip == &"idle" else 0.0
		var source := AnimationNodeAnimation.new()
		source.animation = clip
		graph.add_node(clip, source)
		var seek := StringName(clip + "_seek")
		graph.add_node(seek, AnimationNodeTimeSeek.new())
		graph.connect_node(seek, 0, clip)
		if below == &"":
			below = seek
			continue
		var mix := StringName(clip + "_mix")
		graph.add_node(mix, AnimationNodeBlend2.new())
		graph.connect_node(mix, 0, below)
		graph.connect_node(mix, 1, seek)
		below = mix
	graph.connect_node(&"output", 0, below)
	_tree.tree_root = graph
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true


func apply_pose(pose: HorsePose, delta: float) -> void:
	_idle_time = fmod(_idle_time + delta, _lengths[&"idle"])
	_stop_time = _stop_time + delta if pose.refusing else 0.0
	# Turning on the spot still needs steps.
	_shuffle = fposmod(_shuffle + absf(pose.turn) * 0.7 * delta, 1.0)
	if pose.airborne:
		_landing_done = false
	elif pose.phase < HorseController.LANDING_PHASE or pose.gait < HorsePose.Gait.CANTER:
		_landing_done = true

	var clip := _clip_for(pose)
	_blend_to(clip, delta)
	for each in CLIPS:
		if _weights[each] > 0.001:
			_tree.set("parameters/%s_seek/seek_request" % each, _time_in(each, pose))
	_tree.advance(0.0)
	rotation.z = pose.lean


func _clip_for(pose: HorsePose) -> StringName:
	if pose.refusing:
		return &"stop"
	if pose.airborne or not _landing_done:
		return &"jump"
	if pose.jump_coming and _phase_into_jump(pose.phase) >= 0.0:
		return &"jump"
	match pose.gait:
		HorsePose.Gait.HALT:
			return &"walk" if absf(pose.turn) > 0.15 else &"idle"
		HorsePose.Gait.WALK, HorsePose.Gait.REIN_BACK:
			return &"walk"
		HorsePose.Gait.TROT:
			return &"trot"
		HorsePose.Gait.CANTER:
			return &"canter_l" if pose.lead < 0 else &"canter_r"
		HorsePose.Gait.GALLOP:
			return &"gallop"
	return &"idle"


## 0..1 through the last push before takeoff, negative before it starts.
func _phase_into_jump(phase: float) -> float:
	var span := HorseController.TAKEOFF_PHASE + 1.0 - _jump_start_phase
	var into := fposmod(phase - _jump_start_phase, 1.0)
	return into / span if into <= span else -1.0


func _time_in(clip: StringName, pose: HorsePose) -> float:
	match clip:
		&"idle":
			return _idle_time
		&"stop":
			return minf(_stop_time, _lengths[clip])
		&"jump":
			if pose.airborne:
				return lerpf(_takeoff, _landing, pose.flight)
			if not _landing_done:
				var through := (pose.phase - HorseController.LANDING_PHASE) / (1.0 - HorseController.LANDING_PHASE)
				return lerpf(_landing, _jump_end, through)
			var into := _phase_into_jump(pose.phase)
			return _jump_end if into < 0.0 else _takeoff * into
		&"walk":
			if pose.gait == HorsePose.Gait.HALT:
				return _shuffle * _lengths[clip]
	return pose.phase * _lengths[clip]


func _blend_to(clip: StringName, delta: float) -> void:
	var fast := clip == &"jump" or clip == &"stop"
	var share := 1.0 - exp(-delta / (JUMP_BLEND if fast else GAIT_BLEND))
	# Leaving the jump needs no blend: its last frame is the first frame of the canter.
	if clip == &"canter_r" and _weights[&"jump"] > 0.9:
		share = 1.0
	var below := 0.0
	for each in CLIPS:
		_weights[each] = lerpf(_weights[each], 1.0 if each == clip else 0.0, share)
		if _weights[each] < 0.001:
			_weights[each] = 0.0
		below += _weights[each]
		if each != &"idle":
			_tree.set("parameters/%s_mix/blend_amount" % each, _weights[each] / below if below > 0.0 else 0.0)
