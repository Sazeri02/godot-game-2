class_name ModelHorse
extends HorseVisual
## Drives the animated horse in assets/horse from the stride itself. Clips are never "played": each
## frame they are set to the exact phase the controller is in, so hooves, sound and physics agree.
##
## The body moves between physics ticks (interpolation), so the legs do too: every frame is drawn
## from a pose between the last two ticks. Without that the legs stutter against the ground.

const META_PATH := "res://assets/horse/horse_meta.json"
const CLIPS: Array[StringName] = [
	&"idle", &"walk", &"trot", &"canter_l", &"canter_r", &"gallop", &"stop", &"jump", &"jump_l"]
## Seconds to blend into each kind of movement.
const GAIT_BLEND := 0.16
const JUMP_BLEND := 0.05

## Clips are made for one stride length. Legs swing wider or narrower from here to match the real one.
const LEGS := {"DEF-scapula.L": "DEF-fore_hoof.L", "DEF-scapula.R": "DEF-fore_hoof.R",
	"DEF-femur.L": "DEF-hind_hoof.L", "DEF-femur.R": "DEF-hind_hoof.R"}
const NECK: Array[String] = ["DEF-neck_01", "DEF-neck_02", "DEF-neck_03", "DEF-neck_04", "DEF-neck_05", "DEF-head"]
const RIDER_LOOK: Array[String] = ["Rider_spine_02", "Rider_spine_03", "Rider_neck_01", "Rider_head"]
## Bend through the neck at full rein, in radians, and how much of the way the rider turns to look.
@export var neck_bend := 0.34
@export var rider_look := 0.7

var _model: HorseModel
var _tree := AnimationTree.new()
var _skeleton: Skeleton3D
var _bones: Dictionary = {}
var _strides: Dictionary = {}
var _from := HorsePose.new()
var _to := HorsePose.new()
var _shown := HorsePose.new()
var _bend := 0.0
var _look := 0.0
var _attend := 0.0
var _lengths: Dictionary = {}
var _weights: Dictionary = {}
var _clips: Array[StringName] = []  ## the ones this model really has
var _jumps: Dictionary = {}  ## timing of each jump clip, from the metadata
var _jump := &"jump"  ## the one for the current lead, fixed from the last push to the canter away
var _idle_time := 0.0
var _stop_time := 0.0
var _shuffle := 0.0
var _landing_done := true
var _body := BodyMotion.new()
var _tumble: RiderTumble  ## the rider, once off
var _throw: Array = []


func _ready() -> void:
	_model = (load(MODEL_PATH) as PackedScene).instantiate() as HorseModel
	var model := _model
	add_child(model)
	model.wear(HorseRoster.chosen)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.stop()
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_find_bones()
	_body.setup(_skeleton)
	_read_meta()
	_build_tree(player)


func _read_meta() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	for clip: String in meta["clips"]:
		_strides[StringName(clip)] = meta["clips"][clip].get("stride", 0.0)
		if clip.begins_with("jump"):
			_jumps[StringName(clip)] = meta["clips"][clip]


## One seekable input per clip, laid over each other in the order of CLIPS.
func _build_tree(player: AnimationPlayer) -> void:
	var graph := AnimationNodeBlendTree.new()
	var below := &""
	for clip in CLIPS:
		if not player.has_animation(clip):
			continue
		_clips.append(clip)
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


## The exporter adds numbers to the bone names, so match on how they start.
func _find_bones() -> void:
	var wanted: Array = LEGS.keys() + LEGS.values() + NECK + RIDER_LOOK
	for i in _skeleton.get_bone_count():
		var bone := _skeleton.get_bone_name(i)
		for each: String in wanted:
			if bone == each or bone.begins_with(each + "_"):
				_bones[each] = i


func apply_pose(pose: HorsePose, _delta: float) -> void:
	_from.copy_from(_to)
	_to.copy_from(pose)
	rotation.z = pose.lean
	if _to.airborne and not _from.airborne:
		_body.push_off(pose.impact)
	elif _from.airborne and not _to.airborne:
		_body.land(pose.impact, pose.stumble)
		if pose.stumble > 0.5:
			_body.pitch_on_her_nose(pose.stumble - 0.25)
	if _to.refusing and not _from.refusing:
		_body.balk()
		_stop_time = 0.0
	if _to.hit > _from.hit:
		_body.knock(_to.hit)


func _process(delta: float) -> void:
	_mix_ticks(Engine.get_physics_interpolation_fraction())
	_draw_pose(_shown, delta)


## Draws the latest tick at once, for someone posing the horse faster than frames come by.
func draw_now(delta: float) -> void:
	_shown.copy_from(_to)
	_draw_pose(_shown, delta)
	_model.swing_now(delta)


## Back to the usual way after draw_now().
func draw_by_frames() -> void:
	_model.let_swing()


func _mix_ticks(part: float) -> void:
	_shown.copy_from(_to)
	for property: StringName in [&"turn", &"look", &"stride_length", &"speed", &"attention", &"doubt", &"pat"]:
		_shown.set(property, lerpf(_from.get(property), _to.get(property), part))
	if _from.airborne == _to.airborne:
		_shown.phase = fposmod(_from.phase + wrapf(_to.phase - _from.phase, -0.5, 0.5) * part, 1.0)
	if _to.airborne:
		_shown.flight = lerpf(_from.flight, _to.flight, part)


func _draw_pose(pose: HorsePose, delta: float) -> void:
	_idle_time = fmod(_idle_time + delta, _lengths[&"idle"])
	_stop_time += delta  # Runs on after the refusal, while the clip fades out.
	# Turning on the spot still needs steps.
	_shuffle = fposmod(_shuffle + absf(pose.turn) * 0.7 * delta, 1.0)
	if pose.airborne:
		_landing_done = false
	elif _is_jump_over(pose):
		_landing_done = true

	var clip := _clip_for(pose)
	_blend_to(clip, delta)
	for each in _clips:
		if _weights[each] > 0.001:
			_tree.set("parameters/%s_seek/seek_request" % each, _time_in(each, pose))
	_tree.advance(0.0)
	_fit_stride(pose)
	_body.apply(pose, global_transform.affine_inverse() * _skeleton.global_transform, delta)
	_bend_into_turn(pose, delta)
	if _tumble == null:
		_slip(pose)
	_model.live(pose, delta)
	if not _throw.is_empty():
		_tumble = RiderTumble.new()
		_tumble.walls = _throw[3]
		_tumble.start(_skeleton, _throw[0], _throw[1], global_position.y if _throw[2] == null else _throw[2])
		_throw = []
		_model.drop_reins(true)
	if _tumble != null:
		_tumble.apply(delta)


## The saddle goes out from under the rider, who hangs on with a knee and a handful of mane.
func _slip(pose: HorsePose) -> void:
	if absf(pose.slipping) < 0.01:
		return
	var off := pose.slipping + 0.12 * absf(pose.slipping) * sin(pose.phase * TAU)
	var bone: int = _body._bones[BodyMotion.BACK[0]]
	bone = _skeleton.get_bone_parent(bone)
	var at := _skeleton.get_bone_global_pose(bone)
	var left := (_skeleton.global_basis.inverse() * -global_basis.x).normalized()
	var ahead := (_skeleton.global_basis.inverse() * -global_basis.z).normalized()
	var place := at.origin + (left * 0.36 * off + Vector3.DOWN * 0.1 * absf(off) + ahead * 0.1 * absf(off)) / _skeleton.global_basis.get_scale().x
	_skeleton.set_bone_pose_position(bone, _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).affine_inverse() * place)
	_turn_bone(bone, global_basis.z, 0.95 * off)
	_turn_bone(bone, global_basis.x, -0.3 * absf(off))


func throw_rider(velocity: Vector3, spin: Vector3, ground: Variant = null, walls: Array[Plane] = []) -> void:
	_throw = [velocity, spin, ground, walls]


func mount_rider() -> void:
	_throw = []
	if _tumble != null:
		_tumble = null
		_model.drop_reins(false)
		for bone in _skeleton.get_bone_count():
			if _skeleton.get_bone_name(bone).begins_with("Rider_"):
				_skeleton.reset_bone_pose(bone)


func rider_place() -> Variant:
	return null if _tumble == null else _tumble.place()


## Swings each leg wider or narrower about its top joint, so hooves stay planted at any speed.
func _fit_stride(pose: HorsePose) -> void:
	var share := 0.0
	var made_for := 0.0
	for clip: StringName in _strides:
		if _strides[clip] > 0.0:
			share += _weights.get(clip, 0.0)
			made_for += _weights.get(clip, 0.0) * _strides[clip]
	if share < 0.01 or pose.stride_length < 0.1 or pose.gait == HorsePose.Gait.HALT:
		return
	var scale_by := clampf(pose.stride_length * share / made_for, 0.6, 1.35)
	for top: String in LEGS:
		var joint := _skeleton.get_bone_global_pose(_bones[top])
		var hoof := _skeleton.get_bone_global_pose(_bones[LEGS[top]]).origin
		var reach := (_skeleton.global_basis * (hoof - joint.origin)) * global_basis
		var angle := atan2(reach.z, -reach.y) * (scale_by - 1.0) * share
		_turn_bone(_bones[top], global_basis.x, -angle)


func _bend_into_turn(pose: HorsePose, delta: float) -> void:
	_bend = lerpf(_bend, pose.turn, 1.0 - exp(-7.0 * delta))
	_look = pose.look
	# The base of the neck turns to what worries the horse, even when that is straight ahead of the rider.
	_attend = lerpf(_attend, pose.attention, 1.0 - exp(-5.0 * delta))
	for bone in NECK:
		_turn_bone(_bones[bone], global_basis.y, (_bend * neck_bend + _attend * 0.35) / NECK.size())
	for bone in RIDER_LOOK:
		_turn_bone(_bones[bone], global_basis.y, _look * rider_look / RIDER_LOOK.size())


## Adds a turn about a world axis on top of the clip.
func _turn_bone(bone: int, axis: Vector3, angle: float) -> void:
	var parent := _skeleton.get_bone_parent(bone)
	var frame := _skeleton.global_basis
	if parent >= 0:
		frame = frame * _skeleton.get_bone_global_pose(parent).basis
	var local := (frame.inverse() * axis).normalized()
	_skeleton.set_bone_pose_rotation(bone,
			Quaternion(local, angle) * _skeleton.get_bone_pose_rotation(bone))


func _clip_for(pose: HorsePose) -> StringName:
	if pose.refusing:
		return &"stop"
	if pose.airborne or not _landing_done:
		return _jump
	if pose.jump_coming:
		_jump = &"jump_l" if pose.lead < 0 and _jumps.has(&"jump_l") else &"jump"
		if _phase_into_jump(pose.phase) >= 0.0:
			return _jump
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
	var start: float = _jumps[_jump]["start_phase"]
	var span := HorseController.TAKEOFF_PHASE + 1.0 - start
	var into := fposmod(phase - start, 1.0)
	return into / span if into <= span else -1.0


## 0..1 from the forelegs landing to the first canter stride.
func _phase_after_jump(phase: float) -> float:
	var end: float = _jumps[_jump].get("end_phase", 0.0)
	var span := fposmod(end - HorseController.LANDING_PHASE, 1.0)
	return fposmod(phase - HorseController.LANDING_PHASE, 1.0) / span


func _is_jump_over(pose: HorsePose) -> bool:
	return _landing_done or pose.gait < HorsePose.Gait.CANTER or _phase_after_jump(pose.phase) >= 1.0 \
			or pose.since_landing > 0.8


func _time_in(clip: StringName, pose: HorsePose) -> float:
	match clip:
		&"idle":
			return _idle_time
		&"stop":
			return minf(_stop_time, _lengths[clip])
		&"jump", &"jump_l":
			var jump: Dictionary = _jumps[clip]
			if pose.airborne:
				return lerpf(jump["takeoff"], jump["landing"], pose.flight)
			if not _landing_done:
				return lerpf(jump["landing"], jump["end"], _phase_after_jump(pose.phase))
			var into := _phase_into_jump(pose.phase)
			return jump["end"] if into < 0.0 else jump["takeoff"] * into
		&"walk":
			if pose.gait == HorsePose.Gait.HALT:
				return _shuffle * _lengths[clip]
	return pose.phase * _lengths[clip]


func _blend_to(clip: StringName, delta: float) -> void:
	var fast := clip == _jump or clip == &"stop"
	var share := 1.0 - exp(-delta / (JUMP_BLEND if fast else GAIT_BLEND))
	# Leaving the jump needs no blend: its last frame is the first frame of the canter.
	if clip == StringName(_jumps[_jump].get("end_clip", "canter_r")) and _weights[_jump] > 0.9:
		share = 1.0
	var below := 0.0
	for each in _clips:
		_weights[each] = lerpf(_weights[each], 1.0 if each == clip else 0.0, share)
		if _weights[each] < 0.001:
			_weights[each] = 0.0
		below += _weights[each]
		if each != &"idle":
			_tree.set("parameters/%s_mix/blend_amount" % each, _weights[each] / below if below > 0.0 else 0.0)
