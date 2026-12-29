## What somebody who opened a sent round sees first: whose it is, what there is
## to beat, and the way in.
extends Control

signal go_pressed
signal learn_pressed
signal menu_pressed

const Touch := preload("res://ui/touch.gd")

var guest: Dictionary
## The course has been changed since the round was sent.
var stale := false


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
	column.add_child(UIKit.label(guest.name, 76, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())
	var went := "clear" if guest.faults == 0 else "%d faults" % guest.faults
	column.add_child(UIKit.label("%s, %s, %s" % [guest.horse, went, UIKit.clock(guest.time)], 30, UIKit.BIRO, UIKit.HAND))
	if guest.easier:
		column.add_child(UIKit.label("with easier riding on", 24, UIKit.BIRO, UIKit.HAND))
	column.add_child(UIKit.label("The course has been changed since,\nso that time doesn't count." if stale
		else "Same horse, same fences.\nYou're next in.", 24))
	var go := UIKit.button("Go in", true)
	go.custom_minimum_size = Vector2(440, 76)
	go.pressed.connect(go_pressed.emit)
	column.add_child(go)
	var learn := UIKit.button("Never ridden her? Start here")
	learn.pressed.connect(learn_pressed.emit)
	# On a borrowed horse everybody gets the warm-up anyway.
	learn.visible = guest.horse_id == HorseRoster.BRAMBLE
	column.add_child(learn)
	var menu := UIKit.button("Menu")
	menu.pressed.connect(menu_pressed.emit)
	column.add_child(menu)
	go.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		menu_pressed.emit()
