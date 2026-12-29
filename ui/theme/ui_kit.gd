## The game looks like the show photographer's pictures with a few words set on them:
## white Besley straight on the picture, big and not much of it. The one colour is the
## red of the right-hand flag. No cards, boards or frames.
class_name UIKit
extends RefCounted

const INK := Color(0.98, 0.972, 0.95)
const PENCIL := Color(0.98, 0.972, 0.95, 0.92)
const CHALK := INK
const RED := Color(0.87, 0.13, 0.10)
## For what has to be drawn dark: the shade under words, the back of a marker.
const DARK := Color(0.07, 0.065, 0.06)
## Faults and lost time.
const FAULT := Color(1.0, 0.42, 0.34)

const HEAD := preload("res://ui/fonts/besley_800.tres")
const TYPE := preload("res://ui/fonts/besley_500.tres")
const TYPE_BOLD := preload("res://ui/fonts/besley_600.tres")

const Row := preload("res://ui/theme/flag_button.gd")
## A button under a thumb is at least 44 points on a phone.
const THUMB := 76.0

static var _shades := {}


## Darkens the left of the picture, top to bottom, so that words can be read there. It has no edge.
static func panel(alpha := 1.0) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = _shade("left")
	box.modulate_color = Color(1, 1, 1, alpha)
	box.expand_margin_left = 600
	box.expand_margin_right = 420
	box.expand_margin_top = 1200
	box.expand_margin_bottom = 1200
	return box


## The same behind something in the middle: the whole picture goes down a stop.
static func dim() -> ColorRect:
	var node := ColorRect.new()
	node.color = Color(DARK, 0.62)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node


## Words said while riding: a soft dark patch behind them and nothing else.
static func board(alpha := 1.0) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = _shade("round")
	box.modulate_color = Color(1, 1, 1, alpha)
	box.set_expand_margin_all(70)
	return box


## Along the top of the picture, for the clock to be read against a pale sky.
static func top_shade(tall := 290.0) -> TextureRect:
	var node := TextureRect.new()
	node.texture = _shade("top")
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	node.offset_bottom = tall
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## The same along the foot, for a row of buttons over a bright picture.
static func foot_shade(tall := 260.0) -> TextureRect:
	var node := top_shade()
	node.flip_v = true
	node.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	node.offset_top = -tall
	return node


static func label(text: String, size: int, colour := INK, font: Font = TYPE) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", font)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", colour)
	shadow(node)
	return node


## Enough to lift white letters off pale sand.
static func shadow(node: Control) -> void:
	node.add_theme_color_override("font_shadow_color", Color(DARK, 0.5))
	node.add_theme_constant_override("shadow_offset_x", 0)
	node.add_theme_constant_override("shadow_offset_y", 1)
	node.add_theme_constant_override("shadow_outline_size", 9)


static func caption(text: String, colour := PENCIL) -> Label:
	return label(text, 20, colour, TYPE_BOLD)


## Words to press. The one you are on stands between the flags, white on the left and red on the right.
static func button(text: String, primary := false) -> Button:
	var node: Button = Row.new()
	node.text = text
	node.add_theme_font_override("font", HEAD if primary else TYPE_BOLD)
	node.add_theme_font_size_override("font_size", 42 if primary else 27)
	node.custom_minimum_size.y = 64 if primary else 46
	return node


## Room between two parts of a screen, where a line used to be.
static func rule(width := 0.0, _colour := INK) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(width, 14)
	return node


static func clock(seconds: float) -> String:
	return "%.2f" % seconds


static func _shade(kind: String) -> Texture2D:
	if not _shades.has(kind):
		var fall := Gradient.new()
		# Eased by hand: a straight ramp shows where it begins.
		fall.offsets = PackedFloat32Array([0.0, 0.35, 0.6, 0.8, 1.0])
		var most: float = {"left": 0.84, "round": 0.5, "top": 0.55}[kind]
		fall.colors = PackedColorArray([Color(DARK, most), Color(DARK, most * 0.86), Color(DARK, most * 0.48), Color(DARK, most * 0.14), Color(DARK, 0.0)])
		var picture := GradientTexture2D.new()
		picture.gradient = fall
		picture.width = 128
		picture.height = 64
		if kind == "top":
			picture.fill_from = Vector2.ZERO
			picture.fill_to = Vector2(0.0, 1.0)
		elif kind == "round":
			picture.fill = GradientTexture2D.FILL_RADIAL
			picture.fill_from = Vector2(0.5, 0.5)
			picture.fill_to = Vector2(1.0, 0.5)
		_shades[kind] = picture
	return _shades[kind]
