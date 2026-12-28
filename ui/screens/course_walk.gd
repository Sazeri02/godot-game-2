## Overview of the course before the bell.
extends Control

signal bell_pressed

const Course := preload("res://levels/courses/grand_prix_01.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel())
	card.position = Vector2(36, 36)
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(UIKit.caption("Course walk"))
	column.add_child(UIKit.label(Course.NAME, 36, UIKit.IVORY, UIKit.SERIF))
	column.add_child(UIKit.rule())
	column.add_child(UIKit.label("%d fences  ·  %d m  ·  time allowed %d s" % [
		Course.obstacle_count(), roundi(Course.length_m()), Course.time_allowed_s()], 20, UIKit.MUTED))
	column.add_child(UIKit.label("E / Q change gait.  W / S lengthen and shorten the stride.", 19))
	column.add_child(UIKit.label("Put a bar in the box, then press Space when it turns gold.", 19))
	var ring := UIKit.button("Ring the bell", true)
	ring.pressed.connect(bell_pressed.emit)
	column.add_child(ring)
	ring.grab_focus.call_deferred()
