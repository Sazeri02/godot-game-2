## The first thing anyone sees: who the horse is, and one button to get on.
extends Control

signal ride_pressed
signal skip_pressed

const Touch := preload("res://ui/touch.gd")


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
	column.add_theme_constant_override("separation", 10)
	sheet.add_child(column)
	column.add_child(UIKit.label("Bramble", 96, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())
	column.add_child(UIKit.label("Chestnut mare. Stops at painted\nfences. She hasn't been over\nthe wall yet.", 24))
	var ride := UIKit.button("Get on", true)
	ride.custom_minimum_size = Vector2(440, 76)
	ride.pressed.connect(ride_pressed.emit)
	column.add_child(ride)
	var skip := UIKit.button("Skip to the menu")
	skip.pressed.connect(skip_pressed.emit)
	column.add_child(skip)
	ride.grab_focus.call_deferred()
