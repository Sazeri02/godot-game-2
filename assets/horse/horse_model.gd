class_name HorseModel
extends Node3D
## Visual horse: 1 unit = 1 m, faces -Z, origin on the ground under the girth.
## Clips are in place; whoever owns the horse moves this node and seeks the clips.

const LOOPS: Array[StringName] = [&"idle", &"walk", &"trot", &"canter_r", &"canter_l", &"gallop"]
const META_PATH := "res://assets/horse/horse_meta.json"

## Turn off to see the horse alone.
@export var rider_visible := true:
	set(value):
		rider_visible = value
		if is_node_ready():
			_show_rider()

@onready var animation_player: AnimationPlayer = $Model/AnimationPlayer
@onready var skeleton: Skeleton3D = find_child("Skeleton3D", true, false)
@onready var saddle_socket: BoneAttachment3D = $SaddleSocket


static func load_meta() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(META_PATH))


func _ready() -> void:
	for clip in LOOPS:
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	saddle_socket.set_use_external_skeleton(true)
	saddle_socket.set_external_skeleton(saddle_socket.get_path_to(skeleton))
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).begins_with("DEF-spine_02"):
			saddle_socket.bone_name = skeleton.get_bone_name(i)
			break
	# Two plain stand-ins cast the shadow, which costs a fraction of drawing the detailed horse again.
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if part.name.ends_with("Shadow")
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	animation_player.play(&"idle")
	_show_rider()


func _show_rider() -> void:
	for part: String in ["Rider", "Reins", "RiderShadow"]:
		(find_child(part, true, false) as Node3D).visible = rider_visible
