extends Node
## Keeps the browser build smooth on high-resolution screens: the 3D view is drawn
## at no more than about 1080p (less on a phone or tablet) and scaled up. Text and
## HUD stay at native resolution.

const MAX_3D_PIXELS := 1920.0 * 1080.0
## A phone's screen is small and dense, and its graphics chip shares one battery.
const MAX_PHONE_PIXELS := 1440.0 * 810.0

var _budget := MAX_3D_PIXELS


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	# Godot puts the project's name on the tab; the project keeps its old name so saves survive.
	DisplayServer.window_set_title("Clear Round")
	if JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches"):
		_budget = MAX_PHONE_PIXELS
	get_tree().root.size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var root := get_tree().root
	root.scaling_3d_scale = scale_for(root.size, _budget)


static func scale_for(window: Vector2i, budget := MAX_3D_PIXELS) -> float:
	var pixels := maxf(window.x * window.y, 1.0)
	return clampf(sqrt(budget / pixels), 0.5, 1.0)
