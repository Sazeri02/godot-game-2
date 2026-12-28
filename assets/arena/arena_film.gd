class_name ArenaFilm
extends CanvasLayer
## Finishes the picture under the HUD: colour grade, a sense of speed, and the sun in the lens.

## Direction toward the sun. Zero when there is none.
var to_sun := Vector3.ZERO
var look := {}

var _material := ShaderMaterial.new()
var _horse: Node3D
var _rush := 0.0


func _ready() -> void:
	layer = -1
	_material.shader = load("res://assets/arena/film.gdshader")
	for key: String in look:
		_material.set_shader_parameter(key, look[key])
	var sheet := ColorRect.new()
	sheet.material = _material
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sheet)


func _process(delta: float) -> void:
	if not is_instance_valid(_horse):
		_horse = get_tree().get_first_node_in_group(&"player_horse") as Node3D
	var wanted := 0.0
	var camera := get_viewport().get_camera_3d()
	# Only from the saddle: replays and the title have cameras of their own.
	if is_instance_valid(_horse) and camera is RidingCamera:
		wanted = clampf((absf(_horse.get("speed")) - 4.5) / 5.0, 0.0, 1.0)
	_rush = lerpf(_rush, wanted, 1.0 - exp(-3.0 * delta))
	_material.set_shader_parameter("rush", _rush)
	var sun := Vector3.ZERO
	if camera and to_sun != Vector3.ZERO:
		var at := camera.global_position + to_sun * 100.0
		if not camera.is_position_behind(at):
			var place := camera.unproject_position(at) / get_viewport().get_visible_rect().size
			var off := maxf(absf(place.x - 0.5), absf(place.y - 0.5))
			sun = Vector3(place.x, place.y, 1.0 - smoothstep(0.5, 0.95, off))
	_material.set_shader_parameter("sun", sun)
