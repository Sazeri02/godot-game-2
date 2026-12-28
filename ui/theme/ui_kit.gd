## The game's look: deep navy glass, ivory text, brass rules.
class_name UIKit
extends RefCounted

const NAVY := Color(0.035, 0.06, 0.11)
const IVORY := Color(0.95, 0.93, 0.87)
const BRASS := Color(0.79, 0.64, 0.34)
const MUTED := Color(0.95, 0.93, 0.87, 0.62)
const FAULT := Color(0.89, 0.38, 0.3)

const SERIF := preload("res://ui/fonts/CormorantGaramond.ttf")
const SANS := preload("res://ui/fonts/BarlowSemiCondensed-Medium.ttf")
const SANS_BOLD := preload("res://ui/fonts/BarlowSemiCondensed-SemiBold.ttf")


static func panel(alpha := 0.86) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(NAVY, alpha)
	box.border_color = BRASS
	box.border_width_top = 2
	box.set_content_margin_all(18)
	box.content_margin_left = 26
	box.content_margin_right = 26
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 14
	return box


static func label(text: String, size: int, colour := IVORY, font: Font = SANS, tracking := 0) -> Label:
	var node := Label.new()
	node.text = text
	var face: Font = font
	if tracking != 0:
		var spaced := FontVariation.new()
		spaced.base_font = font
		spaced.spacing_glyph = tracking
		face = spaced
	node.add_theme_font_override("font", face)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", colour)
	return node


static func caption(text: String) -> Label:
	return label(text.to_upper(), 15, BRASS, SANS_BOLD, 3)


static func button(text: String, primary := false) -> Button:
	var node := Button.new()
	node.text = text.to_upper()
	node.custom_minimum_size = Vector2(300, 54)
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var spaced := FontVariation.new()
	spaced.base_font = SANS_BOLD
	spaced.spacing_glyph = 3
	node.add_theme_font_override("font", spaced)
	node.add_theme_font_size_override("font_size", 19)
	var normal := _button_box(BRASS if primary else Color(NAVY, 0.72))
	var active := _button_box(IVORY)
	node.add_theme_stylebox_override("normal", normal)
	node.add_theme_stylebox_override("hover", active)
	node.add_theme_stylebox_override("pressed", active)
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	node.add_theme_color_override("font_color", NAVY if primary else IVORY)
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, NAVY)
	# Keyboard focus uses the same look as hover.
	node.focus_entered.connect(func() -> void: node.add_theme_stylebox_override("normal", active))
	node.focus_exited.connect(func() -> void:
		node.add_theme_stylebox_override("normal", normal)
		node.add_theme_color_override("font_color", NAVY if primary else IVORY))
	node.focus_entered.connect(func() -> void: node.add_theme_color_override("font_color", NAVY))
	node.mouse_entered.connect(node.grab_focus)
	# A small tick on every press. On the root, so it outlives the screen.
	node.pressed.connect(func() -> void:
		if node.is_inside_tree():
			preload("res://ui/chime.gd").play(node.get_tree().root, [1318.5], -18.0))
	return node


static func rule(width := 120.0) -> ColorRect:
	var node := ColorRect.new()
	node.color = BRASS
	node.custom_minimum_size = Vector2(width, 2)
	node.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return node


static func clock(seconds: float) -> String:
	return "%.2f" % seconds


static func _button_box(colour: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.border_color = BRASS
	box.border_width_left = 4
	box.content_margin_left = 24
	return box
