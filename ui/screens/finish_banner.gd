## The moment after the finish line: the verdict across the screen while the
## horse canters away. Jump or a click moves on.
extends Control

signal done

const Chime := preload("res://ui/chime.gd")
## Too soon to skip: the last Jump press may still be coming.
const HOLD_S := 0.7

var headline := ""
var line := ""
var happy := false

var _age := 0.0
var _left := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The words sit on a dark plate: the ride-out behind them is often bright.
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UIKit.board(0.9))
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	plate.offset_top = -100
	plate.offset_bottom = -100
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	plate.add_child(column)
	var title := UIKit.label(headline, 120, UIKit.CHALK, UIKit.HEAD)
	var under := UIKit.label(line, 34, UIKit.CHALK, UIKit.HEAD)
	for node: Label in [title, under]:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(node)
	plate.pivot_offset = plate.get_combined_minimum_size() / 2.0
	plate.scale = Vector2.ONE * 1.3
	plate.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(plate, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(plate, "modulate:a", 1.0, 0.15)
	if happy:
		Chime.play(self, [523.25, 659.25, 783.99, 1046.5, 1318.5], -5.0)


func _process(delta: float) -> void:
	_age += delta
	if _age > (2.8 if happy else 1.8):
		_move_on()


func _input(event: InputEvent) -> void:
	var press: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("jump") \
			or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if press and _age > HOLD_S:
		get_viewport().set_input_as_handled()
		_move_on()


func _move_on() -> void:
	if not _left:
		_left = true
		done.emit()
