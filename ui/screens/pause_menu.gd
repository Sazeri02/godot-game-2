extends Control

const Touch := preload("res://ui/touch.gd")
const RidingHelp := preload("res://ui/riding_help.gd")

signal retry_pressed
signal title_pressed

## In the jump-off there are no marks on the ground to switch, only how much she does for you.
var against_clock := false

var _resume: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.4)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel())
	centre.add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	sheet.add_child(column)
	column.add_child(UIKit.label("Paused", 58, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())
	_resume = UIKit.button("Resume", true)
	_resume.pressed.connect(toggle)
	column.add_child(_resume)
	var again := UIKit.button("Restart round")
	again.pressed.connect(func() -> void:
		toggle()
		retry_pressed.emit())
	column.add_child(again)
	column.add_child(RidingHelp.easier_button() if against_clock else RidingHelp.button())
	if Touch.active():
		column.add_child(Touch.vibration_button())
		column.add_child(Touch.hands_button())
	var back := UIKit.button("Main menu")
	back.pressed.connect(func() -> void:
		toggle()
		title_pressed.emit())
	column.add_child(back)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	# P as well as the pause action: browsers reserve Escape in fullscreen.
	var key := event as InputEventKey
	var p := key != null and key.pressed and not key.echo and key.physical_keycode == KEY_P
	if p or event.is_action_pressed("pause"):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		_resume.grab_focus()
