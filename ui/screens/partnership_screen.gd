## Bramble and her three courses.
extends Control

signal course_chosen(course: CourseData)
signal back_pressed

const Partnership := preload("res://ui/partnership.gd")
const Touch := preload("res://ui/touch.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel(0.92))
	var inset := Touch.insets(get_viewport())
	card.position = Vector2(48 + inset.x, 48 + inset.y)
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	column.add_child(UIKit.label("Bramble", 58, UIKit.IVORY, UIKit.SERIF))
	column.add_child(UIKit.rule())
	for line: String in ["Careful, clever and easily worried.", "Brave for a rider she believes in.",
			"She remembers how you treated her."]:
		column.add_child(UIKit.label(line, 21, UIKit.MUTED))
	var next: Button
	for i in Partnership.rows().size():
		var row: Dictionary = Partnership.rows()[i]
		var ridden: bool = Partnership.done(row.id)
		var button := UIKit.button("%d.  %s%s\n%s" % [i + 1, row.title, "  ✓" if ridden else "", row.question], not ridden and not next)
		button.custom_minimum_size = Vector2(440, 76)
		button.pressed.connect(func() -> void: course_chosen.emit(Partnership.course(i)))
		column.add_child(button)
		if not ridden and not next:
			next = button
	var back := UIKit.button("Back")
	back.pressed.connect(back_pressed.emit)
	column.add_child(back)
	(next if next else back).grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
