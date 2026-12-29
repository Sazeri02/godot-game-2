## What you are riding today, on the sheet of paper that hangs in the lorry: your own
## horse, and whoever has rung because they are a rider short.
extends Control

signal jumpoff_pressed
signal catch_pressed(id: StringName)
signal race_pressed
signal practice_pressed
signal horses_pressed

const Catch := preload("res://ui/catch_ride.gd")
const Credits := preload("res://ui/screens/credits_screen.gd")
const Touch := preload("res://ui/touch.gd")
const WIDE := 460.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	sheet.offset_left = 48 + Touch.insets(get_viewport()).x
	sheet.offset_right = sheet.offset_left
	add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	sheet.add_child(column)
	column.add_child(UIKit.label("Clear Round", 80, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())

	var own := _ride("Bramble", "yours. Jump-off")
	own.pressed.connect(jumpoff_pressed.emit)
	column.add_child(own)
	column.add_child(UIKit.rule(120.0, Color(UIKit.INK, 0.25)))
	var race := _ride("Church to church", "six of you")
	race.pressed.connect(race_pressed.emit)
	column.add_child(race)
	for id: StringName in Catch.HORSES:
		column.add_child(UIKit.rule(120.0, Color(UIKit.INK, 0.25)))
		var about: Dictionary = Catch.HORSES[id]
		var row := _ride(about.name, "%s. No rider" % about.whose)
		row.pressed.connect(catch_pressed.emit.bind(id))
		column.add_child(row)
	column.add_child(UIKit.rule())

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 26)
	column.add_child(foot)
	_small(foot, "The horses").pressed.connect(horses_pressed.emit)
	_small(foot, "Practice").pressed.connect(practice_pressed.emit)
	var credits := _small(foot, "Credits")
	credits.pressed.connect(func() -> void:
		var screen := Credits.new()
		# Hidden buttons cannot take keyboard focus behind the card.
		sheet.visible = false
		screen.closed.connect(func() -> void:
			sheet.visible = true
			credits.grab_focus())
		add_child(screen))
	own.grab_focus.call_deferred()


## A line on the sheet: the horse in print, the rest in biro. The whole line is the button.
func _ride(horse: String, rest: String) -> Button:
	var row := _line(74.0)
	row.custom_minimum_size.x = WIDE
	var words := HBoxContainer.new()
	words.add_theme_constant_override("separation", 14)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.offset_left = 8
	row.add_child(words)
	var name_label := UIKit.label(horse, 44, UIKit.INK, UIKit.HEAD)
	name_label.custom_minimum_size.x = 128
	var rest_label := UIKit.label(rest, 25, UIKit.BIRO, UIKit.HAND)
	for part: Label in [name_label, rest_label]:
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(part)
	return row


func _small(into: Control, text: String) -> Button:
	var node := _line(54.0)
	node.text = text
	node.add_theme_font_override("font", UIKit.TYPE_BOLD)
	node.add_theme_font_size_override("font_size", 24)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, UIKit.INK)
	into.add_child(node)
	return node


## Plain paper, and a highlighter over the line you are on.
func _line(tall: float) -> Button:
	var node := Button.new()
	node.custom_minimum_size.y = maxf(tall, UIKit.THUMB) if Touch.active() else tall
	var marked := StyleBoxFlat.new()
	marked.bg_color = Color(UIKit.YELLOW, 0.55)
	var plain := StyleBoxEmpty.new()
	for box: StyleBox in [marked, plain]:
		box.content_margin_left = 8
		box.content_margin_right = 8
	node.add_theme_stylebox_override("normal", plain)
	node.add_theme_stylebox_override("focus", marked)
	for state in ["hover", "pressed", "hover_pressed"]:
		node.add_theme_stylebox_override(state, plain)
	node.mouse_entered.connect(node.grab_focus)
	node.pressed.connect(func() -> void:
		preload("res://ui/chime.gd").play(node.get_tree().root, [1318.5], -18.0))
	return node
