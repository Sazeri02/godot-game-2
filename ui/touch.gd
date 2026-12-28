## What the menus and HUD need to know about playing on a phone.
extends RefCounted

const AIDS_PATH := "res://gameplay/input/touch_aids.gd"
const SAVE_PATH := "user://settings.cfg"


static func active() -> bool:
	if DisplayServer.is_touchscreen_available():
		return true
	return ResourceLoader.exists(AIDS_PATH) and load(AIDS_PATH).get("in_use") == true


static func vibration() -> bool:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	return bool(file.get_value("touch", "vibration", true))


static func apply() -> void:
	if ResourceLoader.exists(AIDS_PATH):
		load(AIDS_PATH).set("vibration", vibration())


static func vibration_button() -> Button:
	var node := UIKit.button("")
	var refresh := func() -> void:
		node.text = "VIBRATION: %s" % ("ON" if vibration() else "OFF")
	refresh.call()
	node.pressed.connect(func() -> void:
		var file := ConfigFile.new()
		file.load(SAVE_PATH)
		file.set_value("touch", "vibration", not vibration())
		file.save(SAVE_PATH)
		apply()
		refresh.call())
	return node


## How far the notch and rounded corners reach in from each edge, in canvas pixels.
## Returns (left, top, right, bottom).
static func insets(view: Viewport) -> Vector4:
	var window := Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if window.size.x <= 0 or safe.size.x <= 0 or not active():
		return Vector4.ZERO
	var scale := view.get_visible_rect().size / window.size
	return Vector4(
		maxf(safe.position.x - window.position.x, 0.0) * scale.x,
		maxf(safe.position.y - window.position.y, 0.0) * scale.y,
		maxf(window.end.x - safe.end.x, 0.0) * scale.x,
		maxf(window.end.y - safe.end.y, 0.0) * scale.y)
