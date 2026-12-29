## The game's look comes from the showground: printed schedules and start lists
## filled in by hand, rubber stamps, and hand-painted boards.
class_name UIKit
extends RefCounted

const INK := Color(0.12, 0.11, 0.1)
const PENCIL := Color(0.12, 0.11, 0.1, 0.68)
const CHALK := Color(0.96, 0.94, 0.87)
const PAPER := Color(0.953, 0.945, 0.914)
const BOARD := Color(0.118, 0.243, 0.184)
const RED := Color(0.62, 0.13, 0.1)
## The secretary's ballpoint and the rubber stamp.
const BIRO := Color(0.09, 0.16, 0.52)
const STAMP := Color(0.44, 0.12, 0.42, 0.86)
const YELLOW := Color(0.93, 0.73, 0.19)
## Faults and lost time, bright enough to read over grass and sky.
const FAULT := Color(0.95, 0.45, 0.34)

## Poster lettering for headings and boards, a printer's sans for schedules, and
## handwriting for what gets written in on the day.
const HEAD := preload("res://ui/fonts/LeagueGothic.ttf")
const TYPE := preload("res://ui/fonts/BarlowSemiCondensed-Medium.ttf")
const TYPE_BOLD := preload("res://ui/fonts/BarlowSemiCondensed-SemiBold.ttf")
const HAND := preload("res://ui/fonts/Kalam-Regular.ttf")

const _PAPER := preload("res://ui/theme/paper.png")
const _GREEN := preload("res://ui/theme/board_green.png")
const _WHITE := preload("res://ui/theme/board_white.png")
const _RED := preload("res://ui/theme/board_red.png")
const _YELLOW := preload("res://ui/theme/board_yellow.png")


## A button under a thumb is at least 44 points on a phone.
const THUMB := 76.0
const _Touch := preload("res://ui/touch.gd")


## A sheet of paper. Write on it in ink.
static func panel(alpha := 1.0) -> StyleBoxTexture:
	return _surface(_PAPER, alpha, 24, 18)


## A painted board. Letter it in chalk.
static func board(alpha := 1.0) -> StyleBoxTexture:
	return _surface(_GREEN, alpha, 22, 14)


static func label(text: String, size: int, colour := INK, font: Font = TYPE) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", font)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", colour)
	return node


## A heading over part of a sheet.
static func caption(text: String, colour := INK) -> Label:
	return label(text, 18, colour, TYPE_BOLD)


## A sign: white for the ordinary ones, red for the way on, yellow under the hand.
static func button(text: String, primary := false) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(300, 54)
	node.add_theme_font_override("font", HEAD)
	node.add_theme_font_size_override("font_size", 30)
	var normal := _surface(_RED if primary else _WHITE, 1.0, 22, 6)
	var active := _surface(_YELLOW, 1.0, 22, 6)
	node.add_theme_stylebox_override("normal", normal)
	node.add_theme_stylebox_override("hover", active)
	node.add_theme_stylebox_override("pressed", active)
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	node.add_theme_color_override("font_color", CHALK if primary else INK)
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, INK)
	# Keyboard focus uses the same look as hover.
	node.focus_entered.connect(func() -> void:
		node.add_theme_stylebox_override("normal", active)
		node.add_theme_color_override("font_color", INK))
	node.focus_exited.connect(func() -> void:
		node.add_theme_stylebox_override("normal", normal)
		node.add_theme_color_override("font_color", CHALK if primary else INK))
	node.mouse_entered.connect(node.grab_focus)
	# Once in the tree, so that a screen's own size cannot undercut the thumb.
	node.ready.connect(func() -> void:
		if _Touch.active():
			node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, THUMB))
	# A small tick on every press. On the root, so it outlives the screen.
	node.pressed.connect(func() -> void:
		if node.is_inside_tree():
			preload("res://ui/chime.gd").play(node.get_tree().root, [1318.5], -18.0))
	return node


## A line ruled across a sheet.
static func rule(width := 120.0, colour := INK) -> ColorRect:
	var node := ColorRect.new()
	node.color = colour
	node.custom_minimum_size = Vector2(width, 2)
	node.size_flags_horizontal = Control.SIZE_FILL
	return node


static func clock(seconds: float) -> String:
	return "%.2f" % seconds


static func _surface(texture: Texture2D, alpha: float, side: int, top: int) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	box.set_texture_margin_all(16)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.modulate_color = Color(1, 1, 1, alpha)
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = top
	box.content_margin_bottom = top
	return box
