class_name RideGhost
extends Node3D
## A pale horse that rides an earlier round again, starting now.

const LOOK := preload("res://gameplay/replay/ghost.gdshader")
## Fades out this close to the player's own horse, so it never hides the fence.
const NEAR := 2.5
const FAR := 6.0

var recording: RideRecording
var rider: Node3D

var _tick := 0
var _pose := HorsePose.new()
var _visual: HorseVisual
var _look := ShaderMaterial.new()
var _shown := 0.0


func _ready() -> void:
	top_level = true
	_tick = recording.clock_from
	_look.shader = LOOK
	_visual = HorseVisual.create()
	add_child(_visual)
	for mesh: GeometryInstance3D in _visual.find_children("*", "GeometryInstance3D", true, false):
		mesh.material_override = _look
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_show_tick(1.0 / RideRecording.TICKS_PER_SECOND)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_tick += 1
	_show_tick(delta)
	var over := _tick >= recording.ticks() - 1
	var apart := FAR
	if is_instance_valid(rider):
		apart = global_position.distance_to(rider.global_position)
	var wanted := 0.0 if over else smoothstep(NEAR, FAR, apart)
	_shown = move_toward(_shown, wanted, delta * 2.0)
	_look.set_shader_parameter(&"strength", _shown)
	visible = _shown > 0.01
	if over and not visible:
		queue_free()


func _show_tick(delta: float) -> void:
	global_transform = recording.transform(_tick)
	recording.read_pose(_tick, _pose)
	_visual.apply_pose(_pose, delta)
