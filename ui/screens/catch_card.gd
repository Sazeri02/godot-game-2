## Somebody has a horse and no rider. The horse stands at the rail; the owner says
## what they think you ought to know.
extends Control

signal ride_pressed
signal back_pressed

const Catch := preload("res://ui/catch_ride.gd")
const Touch := preload("res://ui/touch.gd")
const MODEL := preload("res://assets/horse/horse.tscn")

var arena: GrandPrixArena


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var about := Catch.about()
	var model := MODEL.instantiate() as HorseModel
	model.position = about.at
	model.rotation_degrees.y = about.facing
	arena.add_child(model)
	model.wear(Catch.id)
	model.rider_visible = false
	var turned := Basis(Vector3.UP, deg_to_rad(about.facing))
	var camera := Camera3D.new()
	camera.fov = 34
	arena.add_child(camera)
	camera.look_at_from_position(about.at + turned * Vector3(-2.7, 1.65, -4.0), about.at + turned * Vector3(0.95, 1.38, -0.5))
	camera.make_current()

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
	column.add_child(UIKit.label(about.name, 76, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.label(about.why, 24))
	column.add_child(UIKit.rule())
	column.add_child(UIKit.caption(about.from))
	column.add_child(UIKit.label(about.says, 27, UIKit.INK, UIKit.TYPE_BOLD))
	var ride := UIKit.button("Get on", true)
	ride.custom_minimum_size = Vector2(400, 72)
	ride.pressed.connect(ride_pressed.emit)
	column.add_child(ride)
	var back := UIKit.button("Say no")
	back.pressed.connect(back_pressed.emit)
	column.add_child(back)
	ride.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
