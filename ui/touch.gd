## What the menus and HUD need to know about playing on a phone.
extends RefCounted

const AIDS_PATH := "res://gameplay/input/touch_aids.gd"
const SAVE_PATH := "user://settings.cfg"


static func active() -> bool:
	return DisplayServer.is_touchscreen_available() or in_use()


static func vibration() -> bool:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	return bool(file.get_value("touch", "vibration", true))


## Jump and stride on the left, for left-handed players.
static func swapped() -> bool:
	return bool(_read("swapped", false))


static func apply() -> void:
	if ResourceLoader.exists(AIDS_PATH):
		var aids: Script = load(AIDS_PATH)
		aids.set("vibration", vibration())
		aids.set("swapped", swapped())


static func in_use() -> bool:
	return ResourceLoader.exists(AIDS_PATH) and load(AIDS_PATH).get("in_use") == true


static func vibration_button() -> Button:
	return _toggle("vibration", vibration, "VIBRATION: ON", "VIBRATION: OFF")


static func hands_button() -> Button:
	return _toggle("swapped", swapped, "JUMP HAND: LEFT", "JUMP HAND: RIGHT")


static func _toggle(key: String, value: Callable, on: String, off: String) -> Button:
	var node := UIKit.button("")
	var refresh := func() -> void:
		node.text = on if value.call() else off
	refresh.call()
	node.pressed.connect(func() -> void:
		var file := ConfigFile.new()
		file.load(SAVE_PATH)
		file.set_value("touch", key, not value.call())
		file.save(SAVE_PATH)
		apply()
		refresh.call())
	return node


static func _read(key: String, fallback: Variant) -> Variant:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	return file.get_value("touch", key, fallback)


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
