## The stable board that meets you: Bramble, the rest of the riding, credits.
extends Control

signal bramble_pressed
signal practice_pressed
signal story_pressed

const Credits := preload("res://ui/screens/credits_screen.gd")
const Touch := preload("res://ui/touch.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sign := PanelContainer.new()
	sign.add_theme_stylebox_override("panel", UIKit.board())
	sign.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sign.grow_vertical = Control.GROW_DIRECTION_BOTH
	var notch := Touch.insets(get_viewport()).x
	sign.offset_left = 48 + notch
	sign.offset_right = sign.offset_left
	add_child(sign)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	sign.add_child(column)

	var name_board := UIKit.label("Clear Round", 96, UIKit.CHALK, UIKit.HEAD)
	name_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_board)
	var ride := UIKit.button("Ride Bramble", true)
	ride.custom_minimum_size = Vector2(420, 72)
	ride.pressed.connect(bramble_pressed.emit)
	column.add_child(ride)
	var practice := UIKit.button("Practice and shows")
	practice.pressed.connect(practice_pressed.emit)
	column.add_child(practice)
	var story := UIKit.button("Her first day again")
	story.pressed.connect(story_pressed.emit)
	column.add_child(story)
	var credits := UIKit.button("Credits")
	credits.pressed.connect(func() -> void:
		var screen := Credits.new()
		# Hidden buttons cannot take keyboard focus behind the card.
		sign.visible = false
		screen.closed.connect(func() -> void:
			sign.visible = true
			credits.grab_focus())
		add_child(screen))
	column.add_child(credits)
	ride.grab_focus.call_deferred()
