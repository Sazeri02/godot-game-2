## Words to press, with a flag either side of the ones you are on.
extends Button

const Touch := preload("res://ui/touch.gd")
const FLAG := Vector2(15, 11)
const GAP := 34.0


func _init() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var room := StyleBoxEmpty.new()
	room.content_margin_left = GAP
	room.content_margin_right = GAP
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, room)
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, UIKit.INK)
	add_theme_color_override("font_color", UIKit.PENCIL)
	add_theme_color_override("font_disabled_color", Color(UIKit.INK, 0.35))
	UIKit.shadow(self)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	# A small tick on every press. On the root, so it outlives the screen.
	pressed.connect(func() -> void:
		if is_inside_tree():
			preload("res://ui/chime.gd").play(get_tree().root, [1318.5], -18.0))


func _ready() -> void:
	# Once in the tree, so that a screen's own size cannot undercut the thumb.
	if Touch.active():
		custom_minimum_size.y = maxf(custom_minimum_size.y, UIKit.THUMB)


func _draw() -> void:
	if not has_focus():
		return
	var font := get_theme_font("font")
	var tall := get_theme_font_size("font_size")
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	var high := tall * 0.86
	var top := (size.y - high) * 0.5
	_flag(6.0, top, high, UIKit.INK)
	_flag(GAP + wide + 12.0, top, high, UIKit.RED)


## A stick with its cloth at the top.
func _flag(x: float, top: float, high: float, colour: Color) -> void:
	draw_rect(Rect2(x, top, 2.0, high), Color(UIKit.INK, 0.9))
	draw_rect(Rect2(x + 2.0, top, FLAG.x, FLAG.y), colour)
