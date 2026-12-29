class_name HorseModel
extends Node3D
## Visual horse: 1 unit = 1 m, faces -Z, origin on the ground under the girth.
## Clips are in place; whoever owns the horse moves this node and seeks the clips.

const LOOPS: Array[StringName] = [&"idle", &"walk", &"trot", &"canter_r", &"canter_l", &"gallop"]
const META_PATH := "res://assets/horse/horse_meta.json"
## How often the weave repeats across the jacket's own picture layout.
const CLOTH_REPEATS := 85.0
## How much of the horse's own speed the tail does not feel.
const TAIL_SHELTER := 0.68
## Metres in one frame that no horse covers on its own legs.
const SET_DOWN := 2.0

## How each horse is turned out. "hair" tints the pale hair picture; without it the hair stays black.
const LOOKS := {
	&"juniper": {},
	&"comet": {"coat": "coat_comet", "hair": Color(0.60, 0.60, 0.62), "pad": Color(0.06, 0.09, 0.22), "trim": Color(0.80, 0.80, 0.80)},
	&"bramble": {"coat": "coat_bramble", "hair": Color(0.40, 0.18, 0.085), "pad": Color(0.05, 0.17, 0.10), "trim": Color(0.75, 0.62, 0.32)},
	&"atlas": {"coat": "coat_atlas", "pad": Color(0.42, 0.04, 0.08), "trim": Color(0.85, 0.83, 0.78)},
}

## The rider's coat. "cloth" is a weave picture; "buttons", "helmet" and "breeches" follow the coat when given.
const JACKETS := {
	&"navy": {"coat": Color(0.10, 0.133, 0.235), "collar": Color(0.05, 0.07, 0.133)},
	&"black": {"coat": Color(0.055, 0.055, 0.062), "collar": Color(0.02, 0.02, 0.022), "helmet": Color(0.06, 0.06, 0.065), "buttons": Color(0.72, 0.73, 0.75)},
	&"bottle_green": {"coat": Color(0.055, 0.16, 0.11), "collar": Color(0.025, 0.08, 0.055), "helmet": Color(0.07, 0.075, 0.07)},
	&"burgundy": {"coat": Color(0.27, 0.045, 0.08), "collar": Color(0.11, 0.02, 0.035), "helmet": Color(0.085, 0.065, 0.07)},
	&"scarlet": {"coat": Color(0.46, 0.03, 0.035), "collar": Color(0.03, 0.03, 0.035), "helmet": Color(0.05, 0.05, 0.055), "breeches": Color(0.78, 0.78, 0.76)},
	&"grey_herringbone": {"coat": Color(0.44, 0.46, 0.50), "collar": Color(0.13, 0.14, 0.17), "cloth": "cloth_herringbone", "helmet": Color(0.12, 0.13, 0.15), "buttons": Color(0.25, 0.25, 0.27)},
	&"country_tweed": {"coat": Color(0.42, 0.34, 0.23), "collar": Color(0.20, 0.12, 0.07), "cloth": "cloth_herringbone", "helmet": Color(0.16, 0.10, 0.07), "buttons": Color(0.28, 0.15, 0.07), "breeches": Color(0.62, 0.55, 0.42)},
}

## Saddle, bridle and reins, with metalwork and leg boots to go with them.
const TACK := {
	&"havana": {"leather": Color(0.26, 0.16, 0.10)},
	&"black": {"leather": Color(0.065, 0.062, 0.062), "boots": Color(0.05, 0.05, 0.055)},
	&"london_tan": {"leather": Color(0.37, 0.215, 0.115), "boots": Color(0.36, 0.20, 0.10), "metal": Color(0.86, 0.68, 0.38)},
	&"oak_brass": {"leather": Color(0.145, 0.085, 0.055), "boots": Color(0.12, 0.075, 0.05), "metal": Color(0.86, 0.68, 0.38)},
}

## Saddle pads: [cloth, edging]. Without one the horse wears its own from LOOKS.
const PADS := {
	&"white_navy": [Color(0.69, 0.69, 0.69), Color(0.11, 0.16, 0.29)],
	&"navy_gold": [Color(0.05, 0.075, 0.19), Color(0.75, 0.58, 0.26)],
	&"black_silver": [Color(0.045, 0.045, 0.05), Color(0.72, 0.73, 0.76)],
	&"sky": [Color(0.36, 0.52, 0.68), Color(0.88, 0.88, 0.86)],
	&"sand": [Color(0.58, 0.50, 0.38), Color(0.20, 0.12, 0.07)],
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


## Ears, breath, sweat and the like. Whoever poses the skeleton calls live() after it.
var life := HorseLife.new()

var _driven := false
var _standing := HorsePose.new()
var _reins := HorseReins.new()
var _horse := &"juniper"
var _jacket := &"navy"
var _tack := &"havana"
var _pad := &""
var _tail := SpringBoneSimulator3D.new()
var _air := Node3D.new()
var _was := Vector3.ZERO


## Gives the horse the coat, mane, tail and saddle pad of one of the horses in LOOKS.
func wear(horse: StringName) -> void:
	_horse = horse
	_turn_out()


## Puts on a coat from JACKETS, tack from TACK and a pad from PADS. An empty pad means the horse's own.
func dress(jacket: StringName, tack: StringName, pad: StringName = &"") -> void:
	_jacket = jacket
	_tack = tack
	_pad = pad
	_turn_out()


func _turn_out() -> void:
	var changes := _changes()
	_reins.leather.albedo_color = changes.TackLeather.albedo_color
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for s in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(s) as BaseMaterial3D
			if part == _reins:
				continue
			var change: Dictionary = changes.get(material.resource_name, {})
			if material.resource_name == "HorseBody":
				part.set_surface_override_material(s, _coat(material, change))
				continue
			if material.resource_name == "Horse_Hair_Mat":
				part.set_surface_override_material(s, _hair(material, change, 0.055 if part.name.begins_with("Tail") else 0.0))
				continue
			if not change.is_empty():
				material = material.duplicate()
				for property: String in change:
					material.set(property, change[property])
			part.set_surface_override_material(s, null if change.is_empty() else material)


func _coat(from: BaseMaterial3D, change: Dictionary) -> ShaderMaterial:
	var coat := ShaderMaterial.new()
	coat.shader = load("res://assets/horse/horse_coat.gdshader")
	coat.set_shader_parameter("albedo_tex", change.get("albedo_texture", from.albedo_texture))
	coat.set_shader_parameter("normal_tex", from.normal_texture)
	coat.set_shader_parameter("orm_tex", from.roughness_texture)
	coat.set_shader_parameter("hair_tex", load("res://assets/horse/coat_hair.webp"))
	life.wear_coat(coat)
	return coat


func _hair(from: BaseMaterial3D, change: Dictionary, loose: float) -> ShaderMaterial:
	var hair := ShaderMaterial.new()
	hair.shader = load("res://assets/horse/hair.gdshader")
	hair.set_shader_parameter("albedo_tex", change.get("albedo_texture", from.albedo_texture))
	hair.set_shader_parameter("tint", change.get("albedo_color", from.albedo_color))
	hair.set_shader_parameter("loose", loose)
	return hair


## Material name to the properties this turnout gives it.
func _changes() -> Dictionary:
	const HERE := "res://assets/horse/%s.webp"
	var horse: Dictionary = LOOKS.get(_horse, {})
	var jacket: Dictionary = JACKETS.get(_jacket, JACKETS[&"navy"])
	var tack: Dictionary = TACK.get(_tack, TACK[&"havana"])
	var changes := {
		"RidingJacket": {"albedo_color": jacket.coat, "albedo_texture": load(HERE % jacket.get("cloth", "cloth_twill")), "uv1_scale": Vector3.ONE * CLOTH_REPEATS},
		"CoatTrim": {"albedo_color": jacket.collar},
		"TackLeather": {"albedo_color": tack.leather},
	}
	for pair: Array in [["buttons", "CoatButtons"], ["helmet", "Helmet"], ["breeches", "Breeches"]]:
		if jacket.has(pair[0]):
			changes[pair[1]] = {"albedo_color": jacket[pair[0]]}
	for pair: Array in [["metal", "TackMetal"], ["boots", "TendonBoots"]]:
		if tack.has(pair[0]):
			changes[pair[1]] = {"albedo_color": tack[pair[0]]}
	if horse.has("coat"):
		changes["HorseBody"] = {"albedo_texture": load(HERE % horse.coat)}
	if horse.has("hair"):
		changes["Horse_Hair_Mat"] = {"albedo_texture": load(HERE % "hair_pale"), "albedo_color": horse.hair}
		changes["HorseBraids"] = {"albedo_color": (horse.hair as Color).darkened(0.3)}
	var pad: Array = PADS.get(_pad, [horse.pad, horse.trim] if horse.has("pad") else [])
	if not pad.is_empty():
		changes["SaddlePad"] = {"albedo_color": pad[0]}
		changes["PadTrim"] = {"albedo_color": pad[1]}
	return changes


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
	_loosen_tail()
	add_child(life)
	life.setup(skeleton, self)
	animation_player.mixer_applied.connect(_live_alone)
	animation_player.play(&"idle")
	add_child(_reins)
	_reins.follow(skeleton)
	_turn_out()
	_show_rider()


## Adds the signs of life for this frame, once the clips and the body's motion are in the skeleton.
func live(pose: HorsePose, delta: float) -> void:
	_driven = true
	life.live(pose, delta)


## With nobody riding it, in a menu or a picture, the horse still breathes and looks about.
func _live_alone() -> void:
	if not _driven:
		life.live(_standing, get_process_delta_time())


## A hand on the neck of a horse that nobody is riding.
func rub(on: bool) -> void:
	_standing.stroke = float(on)


## The dock follows the clip; the hair below it swings on its own, streams out at speed and settles after a landing.
func _loosen_tail() -> void:
	var swing := _tail
	swing.name = "TailSwing"
	skeleton.add_child(swing)
	swing.setting_count = 1
	swing.set_root_bone_name(0, _bone("DEF-tail_03"))
	swing.set_end_bone_name(0, _bone("DEF-tail_hair_04"))
	swing.set_extend_end_bone(0, true)
	swing.set_end_bone_length(0, 0.3)
	# The dock is muscle and is carried; the hair below it has next to no stiffness and simply falls.
	swing.set_stiffness(0, 1.5)
	swing.set_stiffness_damping_curve(0, _along(1.0, 0.08))
	swing.set_drag(0, 0.42)
	swing.set_gravity(0, 5.0)
	swing.set_gravity_damping_curve(0, _along(0.15, 1.0))
	swing.set_radius(0, 0.03)
	# In plain world space the tail would stand out like a board at a canter: hair is heavier than that.
	_air.top_level = true
	add_child(_air)
	swing.set_center_from(0, SpringBoneSimulator3D.CENTER_FROM_NODE)
	swing.set_center_node(0, swing.get_path_to(_air))
	_was = global_position


## A value that runs from one end of the tail to the other, quickest at the top.
func _along(root: float, tip: float) -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, root))
	curve.add_point(Vector2(0.4, lerpf(root, tip, 0.75)))
	curve.add_point(Vector2(1.0, tip))
	return curve


## Moves the air the tail hangs in most of the way with the horse, so only the rest of the speed pulls at it.
func _process(_delta: float) -> void:
	var moved := global_position - _was
	_was = global_position
	# Set down somewhere else rather than ridden there: the hair goes along and starts again.
	if moved.length_squared() > SET_DOWN * SET_DOWN:
		_air.position += moved
		_tail.reset()
		return
	_air.position += Vector3(moved.x, moved.y * 0.9, moved.z) * Vector3(TAIL_SHELTER, 1.0, TAIL_SHELTER)


## Swings the tail on by `delta` at once, for someone posing the horse faster than frames come by: left
## to the frames, it would be swung once across however far the horse had got. let_swing() hands it back.
func swing_now(delta: float) -> void:
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	_process(delta)
	skeleton.advance(delta)
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


func let_swing() -> void:
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE


func _bone(start: String) -> String:
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).begins_with(start):
			return skeleton.get_bone_name(i)
	return ""


## The reins without a rider's hands on them.
func drop_reins(let_go: bool) -> void:
	_reins.dropped = let_go


func _show_rider() -> void:
	for part: String in ["Rider", "RiderShadow"]:
		(find_child(part, true, false) as Node3D).visible = rider_visible
	_reins.visible = rider_visible
