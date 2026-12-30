## The name, and who there is to ride, set on a picture that is already moving.
extends Control

signal ride_pressed
signal catch_pressed(id: StringName)
signal race_pressed
signal away_pressed
signal practice_pressed
signal horses_pressed

const Catch := preload("res://ui/catch_ride.gd")
const Credits := preload("res://ui/screens/credits_screen.gd")
const Touch := preload("res://ui/touch.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var inset := Touch.insets(get_viewport())
	sheet.offset_left = 56 + inset.x
	sheet.offset_right = sheet.offset_left
	# A phone held sideways has little height for this many rows: a smaller name, set lower.
	var short := get_viewport_rect().size.y < 760.0
	sheet.offset_bottom = (-16 if short else -44) - inset.w
	sheet.offset_top = sheet.offset_bottom
	add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	sheet.add_child(column)
	column.add_child(UIKit.label("Clear Round", 80 if short else 104, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())

	var first := _row(column, "Ride Bramble", true)
	first.pressed.connect(ride_pressed.emit)
	_row(column, "Church to church", true).pressed.connect(race_pressed.emit)
	_row(column, "Away shows", true).pressed.connect(away_pressed.emit)
	for id: StringName in Catch.HORSES:
		var about: Dictionary = Catch.HORSES[id]
		_row(column, "Ride %s for %s" % [about.name, about.by]).pressed.connect(catch_pressed.emit.bind(id))
	column.add_child(UIKit.rule())

	var foot := HBoxContainer.new()
	column.add_child(foot)
	_row(foot, "Horses").pressed.connect(horses_pressed.emit)
	_row(foot, "Practice").pressed.connect(practice_pressed.emit)
	var credits := _row(foot, "Credits")
	credits.pressed.connect(func() -> void:
		var screen := Credits.new()
		# Hidden buttons cannot take keyboard focus behind the credits.
		sheet.visible = false
		screen.closed.connect(func() -> void:
			sheet.visible = true
			credits.grab_focus())
		add_child(screen))
	first.grab_focus.call_deferred()


## Buttons stand in from the edge to make room for a flag, so set them back under the name.
func _row(into: Control, text: String, large := false) -> Button:
	var node := UIKit.button(text, large)
	into.add_child(node)
	return node
