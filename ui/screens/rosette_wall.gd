## Every rosette won: the best placing in each career class, clear rounds, the
## riding school and the weeks of daily riding.
extends Control

signal back_pressed

const Career := preload("res://ui/career.gd")
const Daily := preload("res://ui/daily.gd")
const Rosette := preload("res://ui/rosette.gd")
const ORDINALS := ["", "1st", "2nd", "3rd", "4th", "5th", "6th"]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(UIKit.NAVY, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 48)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)

	var head := HBoxContainer.new()
	var title := UIKit.label("Rosettes", 58, UIKit.IVORY, UIKit.SERIF)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var back := UIKit.button("Back")
	back.custom_minimum_size.x = 160
	back.pressed.connect(back_pressed.emit)
	head.add_child(back)
	column.add_child(head)
	back.grab_focus.call_deferred()

	var wall := HFlowContainer.new()
	wall.add_theme_constant_override("h_separation", 26)
	wall.add_theme_constant_override("v_separation", 22)
	column.add_child(wall)
	if Career.school_done():
		_hang(wall, Rosette.CLEAR, "✓", "Riding school")
	for course in Career.courses():
		var name := "%s\n%s" % [course.title.get_slice(" · ", 0), course.title.get_slice(" · ", 1)]
		var place := Career.best_place(course.id)
		if Rosette.COLOURS.has(place):
			_hang(wall, Rosette.COLOURS[place], ORDINALS[place], name)
		if Career.went_clear(course.id):
			_hang(wall, Rosette.CLEAR, "CLEAR", name)
	for i in Daily.week_rosettes():
		_hang(wall, UIKit.BRASS, str(i + 1), "A week of\ndaily courses")
	if wall.get_child_count() == 0:
		column.add_child(UIKit.label("The wall is empty. Finish in the first six of a class, or jump a clear round.", 22, UIKit.MUTED))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


func _hang(wall: HFlowContainer, colour: Color, centre: String, under: String) -> void:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = 190
	var rosette := Rosette.make(colour, centre)
	rosette.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cell.add_child(rosette)
	var label := UIKit.label(under, 16, UIKit.MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(label)
	wall.add_child(cell)
