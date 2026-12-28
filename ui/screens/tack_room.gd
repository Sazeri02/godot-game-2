## What the rider wears, tried on a horse standing in the ring.
extends Control

signal changed
signal back_pressed

const Tack := preload("res://ui/tack.gd")
const Touch := preload("res://ui/touch.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel())
	var inset := Touch.insets(get_viewport())
	card.position = Vector2(36 + inset.x, 36 + inset.y)
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	column.add_child(UIKit.label("Tack room", 46, UIKit.IVORY, UIKit.SERIF))
	column.add_child(UIKit.rule())
	var first: Button
	for slot: String in Tack.SLOTS:
		var button := UIKit.button("")
		button.custom_minimum_size.x = 440
		var refresh := func() -> void:
			button.text = ("%s: %s  ›" % [Tack.SLOT_NAMES[slot], Tack.title(slot, Tack.chosen(slot))]).to_upper()
		refresh.call()
		button.pressed.connect(func() -> void:
			Tack.choose_next(slot)
			refresh.call()
			changed.emit())
		column.add_child(button)
		first = first if first else button
	var reward := Tack.next_reward()
	if not reward.is_empty():
		column.add_child(UIKit.label(reward, 19, UIKit.BRASS))
	var back := UIKit.button("Back")
	back.pressed.connect(back_pressed.emit)
	column.add_child(back)
	first.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
