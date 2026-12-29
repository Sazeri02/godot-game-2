## Before the bell and after the finish: the two lines of the start list that
## matter, and one button to go.
extends Control

signal go_pressed
signal menu_pressed

const Jumpoff := preload("res://ui/jumpoff.gd")
const Stamp := preload("res://ui/stamp.gd")
const Touch := preload("res://ui/touch.gd")

var rival: Dictionary
## Empty before the round; afterwards the steward's headline and line.
var verdict: Array[String] = []
var result: Dictionary = {}
var _controls: Label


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

	var after := not verdict.is_empty()
	column.add_child(UIKit.label(verdict[0] if after else "Jump-off", 76, UIKit.INK, UIKit.HEAD))
	if after:
		if verdict[0] == "You win":
			column.add_child(Stamp.make("Clear"))
		column.add_child(UIKit.label(verdict[1], 26))
	column.add_child(UIKit.rule())
	column.add_child(_line(rival.name, rival.horse, "0", UIKit.clock(rival.time)))
	var yours := ["", ""]
	if after and not result.get("eliminated", false):
		yours = [str(result.faults), UIKit.clock(result.time)]
	elif after:
		yours = ["Elim.", ""]
	column.add_child(_line("You, last to go", "Bramble", yours[0], yours[1]))
	column.add_child(UIKit.rule())
	if not after and Jumpoff.best() > 0.0:
		column.add_child(UIKit.label("Your best clear: %s" % UIKit.clock(Jumpoff.best()), 26, UIKit.BIRO, UIKit.HAND))

	if not after and (HorseController as Script).get_script_property_list().any(
			func(p: Dictionary) -> bool: return p.name == "hot"):
		_controls = UIKit.label(_how(), 22, UIKit.PENCIL)
		column.add_child(_controls)

	var go := UIKit.button("Again" if after else "Go in", true)
	go.custom_minimum_size = Vector2(440, 76)
	go.pressed.connect(go_pressed.emit)
	column.add_child(go)
	var menu := UIKit.button("Menu")
	menu.pressed.connect(menu_pressed.emit)
	column.add_child(menu)
	go.grab_focus.call_deferred()


## The first touch may come after the card is up.
func _process(_delta: float) -> void:
	if _controls:
		_controls.text = _how()


func _how() -> String:
	if Touch.in_use():
		return "Thumb up to go, down to sit up. Tap Jump."
	return "W to go, S to sit up, A and D to steer, Space to jump."


func _line(rider: String, horse: String, faults: String, time: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var widths := [220, 190, 50, 80]
	var cells := [rider, horse, faults, time]
	for i in cells.size():
		var written := i >= 2
		var cell := UIKit.label(cells[i], 26, UIKit.BIRO if written else UIKit.INK,
			UIKit.HAND if written else UIKit.TYPE)
		cell.custom_minimum_size.x = widths[i]
		row.add_child(cell)
	return row


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		menu_pressed.emit()
