## Overview of the course before the bell.
extends Control

signal bell_pressed
signal back_pressed

const Touch := preload("res://ui/touch.gd")

var course: CourseData
var note := ""
var quick := false  ## she canters by herself, as in the ring


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel())
	var inset := Touch.insets(get_viewport())
	card.position = Vector2(36 + inset.x, 36 + inset.y)
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(UIKit.caption("Walking the course"))
	column.add_child(UIKit.label(course.title, 36, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())
	column.add_child(UIKit.label("%d fences, %d m. Time allowed %d s." % [
		course.obstacle_count(), roundi(course.length_m()), course.time_allowed_s()], 20, UIKit.PENCIL))
	var controls: Array = ["A and D steer. W lengthens, S shortens.",
		"Hold W between fences to gallop.",
		"Space when the chalk goes white. R to start again."]
	if Touch.active():
		controls = ["Drag to steer. Strip up to lengthen,",
			"down to shorten. Jump when the chalk is white.",
			"Strip right up between fences to gallop."]
	if quick:
		controls = ["Drag to steer. She canters by herself.",
			"Hold your right thumb before a fence,",
			"let go on the dark patch."] if Touch.active() else ["A and D steer. She canters by herself.",
			"Hold Space before a fence, let go on the dark patch.",
			"R to start again."]
	for line: String in controls:
		column.add_child(UIKit.label(line, 24 if Touch.active() else 19))
	if not note.is_empty():
		column.add_child(UIKit.label(note, 24 if Touch.active() else 19, UIKit.INK, UIKit.TYPE))
	var ring := UIKit.button("Ring the bell", true)
	ring.pressed.connect(bell_pressed.emit)
	column.add_child(ring)
	var back := UIKit.button("Back")
	back.pressed.connect(back_pressed.emit)
	column.add_child(back)
	ring.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
