## The moment after the finish line: the verdict across the screen while the
## horse canters away, with confetti for a clear round. Jump or a click moves on.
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
	plate.add_theme_stylebox_override("panel", UIKit.panel(0.9))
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
	var title := UIKit.label(headline.to_upper(), 96, Color(1.0, 0.85, 0.45) if happy else UIKit.IVORY, UIKit.SERIF, 6)
	var under := UIKit.label(line, 34, UIKit.IVORY, UIKit.SANS_BOLD)
	for node: Label in [title, under]:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(node)
	var size_now := get_viewport_rect().size
	plate.pivot_offset = plate.get_combined_minimum_size() / 2.0
	plate.scale = Vector2.ONE * 1.3
	plate.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(plate, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(plate, "modulate:a", 1.0, 0.15)
	if happy:
		_confetti(size_now)
		Chime.play(self, [523.25, 659.25, 783.99, 1046.5, 1318.5], -5.0)


func _confetti(size_now: Vector2) -> void:
	var paper := CPUParticles2D.new()
	paper.position = Vector2(size_now.x / 2.0, -20)
	paper.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	paper.emission_rect_extents = Vector2(size_now.x / 2.0, 10)
	paper.amount = 220
	paper.lifetime = 3.5
	paper.one_shot = true
	paper.explosiveness = 0.55
	paper.direction = Vector2(0, 1)
	paper.spread = 40.0
	paper.initial_velocity_min = 80.0
	paper.initial_velocity_max = 320.0
	paper.gravity = Vector2(0, 180)
	paper.angle_min = -180.0
	paper.angle_max = 180.0
	paper.angular_velocity_min = -300.0
	paper.angular_velocity_max = 300.0
	paper.scale_amount_min = 6.0
	paper.scale_amount_max = 12.0
	var colours := Gradient.new()
	colours.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	colours.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colours.colors = PackedColorArray([UIKit.BRASS, UIKit.IVORY, Color("b3202c"), Color("1f4fa8")])
	paper.color_initial_ramp = colours
	add_child(paper)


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
