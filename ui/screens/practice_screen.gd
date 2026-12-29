## Everything that is not Bramble's: shows, the daily, any course, the school.
extends Control

signal bramble_pressed
signal career_pressed
signal continue_pressed(course: CourseData)
signal daily_pressed
signal school_pressed
signal free_pressed
signal rosettes_pressed
signal tack_pressed
signal back_pressed

const Career := preload("res://ui/career.gd")
const Tack := preload("res://ui/tack.gd")
const RidingHelp := preload("res://ui/riding_help.gd")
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
	column.add_child(UIKit.label("Practice and shows", 56, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())

	var newcomer := not Career.school_done() and Career.total_stars() == 0
	var next := Career.next_course()
	var primary: Button
	if newcomer:
		primary = UIKit.button("Riding school: start here", true)
		primary.pressed.connect(school_pressed.emit)
		column.add_child(primary)
	elif next:
		primary = UIKit.button("Next class: %s" % next.title.get_slice(" · ", 1), true)
		primary.pressed.connect(func() -> void: continue_pressed.emit(next))
		column.add_child(primary)

	var menu := GridContainer.new()
	menu.columns = 2
	menu.add_theme_constant_override("h_separation", 12)
	menu.add_theme_constant_override("v_separation", 10)
	column.add_child(menu)
	_entry(menu, UIKit.button("Free ride")).pressed.connect(free_pressed.emit)
	_entry(menu, UIKit.button("Bramble's courses")).pressed.connect(bramble_pressed.emit)
	_entry(menu, UIKit.button("Shows")).pressed.connect(career_pressed.emit)
	_entry(menu, UIKit.button("Today's course")).pressed.connect(daily_pressed.emit)
	if not newcomer:
		_entry(menu, UIKit.button("Riding school")).pressed.connect(school_pressed.emit)
	_entry(menu, UIKit.button("Rosettes")).pressed.connect(rosettes_pressed.emit)
	if Tack.available():
		_entry(menu, UIKit.button("Tack room")).pressed.connect(tack_pressed.emit)
	_entry(menu, RidingHelp.button())
	if Touch.active():
		_entry(menu, Touch.vibration_button())
		_entry(menu, Touch.hands_button())
	var back := _entry(menu, UIKit.button("Back"))
	back.pressed.connect(back_pressed.emit)
	(primary if primary else back).grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


func _entry(menu: GridContainer, button: Button) -> Button:
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(button)
	return button
