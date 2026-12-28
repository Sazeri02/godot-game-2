class_name HorseModel
extends Node3D
## Visual horse: 1 unit = 1 m, faces -Z, origin on the ground under the girth.
## Clips are in place; whoever owns the horse moves this node and seeks the clips.

const LOOPS: Array[StringName] = [&"idle", &"walk", &"trot", &"canter_r", &"canter_l", &"gallop"]
const META_PATH := "res://assets/horse/horse_meta.json"

## How each horse is turned out. "hair" tints the pale hair picture; without it the hair stays black.
const LOOKS := {
	&"juniper": {},
	&"comet": {"coat": "coat_comet", "hair": Color(0.60, 0.60, 0.62), "pad": Color(0.06, 0.09, 0.22), "trim": Color(0.80, 0.80, 0.80)},
	&"bramble": {"coat": "coat_bramble", "hair": Color(0.52, 0.27, 0.13), "pad": Color(0.05, 0.17, 0.10), "trim": Color(0.75, 0.62, 0.32)},
	&"atlas": {"coat": "coat_atlas", "pad": Color(0.42, 0.04, 0.08), "trim": Color(0.85, 0.83, 0.78)},
}

## Turn off to see the horse alone.
@export var rider_visible := true:
	set(value):
		rider_visible = value
		if is_node_ready():
			_show_rider()

@onready var animation_player: AnimationPlayer = $Model/AnimationPlayer
@onready var skeleton: Skeleton3D = find_child("Skeleton3D", true, false)
@onready var saddle_socket: BoneAttachment3D = $SaddleSocket


## Gives the horse the coat, mane, tail and saddle pad of one of the horses in LOOKS.
func wear(horse: StringName) -> void:
	var look: Dictionary = LOOKS.get(horse, {})
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for s in part.mesh.get_surface_count():
			part.set_surface_override_material(s, _turned_out(part.mesh.surface_get_material(s) as BaseMaterial3D, look))


## A changed copy of `material`, or null when this look leaves it alone.
func _turned_out(material: BaseMaterial3D, look: Dictionary) -> BaseMaterial3D:
	var changed := material.duplicate() as BaseMaterial3D
	match material.resource_name:
		"HorseBody" when look.has("coat"):
			changed.albedo_texture = load("res://assets/horse/%s.webp" % look.coat)
		"Horse_Hair_Mat" when look.has("hair"):
			changed.albedo_texture = load("res://assets/horse/hair_pale.webp")
			changed.albedo_color = look.hair
		"HorseBraids" when look.has("hair"):
			changed.albedo_color = (look.hair as Color).darkened(0.3)
		"SaddlePad" when look.has("pad"):
			changed.albedo_color = look.pad
		"PadTrim" when look.has("trim"):
			changed.albedo_color = look.trim
		_:
			return null
	return changed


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
