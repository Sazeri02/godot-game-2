extends Node
## Keeps the browser build smooth on high-resolution screens: the 3D view is drawn
## at no more than about 1080p and scaled up. Text and HUD stay at native resolution.

const MAX_3D_PIXELS := 1920.0 * 1080.0


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	get_tree().root.size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var root := get_tree().root
	root.scaling_3d_scale = scale_for(root.size)


static func scale_for(window: Vector2i) -> float:
	var pixels := maxf(window.x * window.y, 1.0)
	return clampf(sqrt(MAX_3D_PIXELS / pixels), 0.5, 1.0)
