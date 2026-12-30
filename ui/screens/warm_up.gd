## A minute in the ring on a horse you have not sat on before, with two fences that
## somebody keeps putting back up. Nothing is judged and nothing is explained.
extends Control

signal finished

const Catch := preload("res://ui/catch_ride.gd")
const Touch := preload("res://ui/touch.gd")
## Somebody on the ground puts a fence up again once you are this far away.
const CLEAR_OF := 13.0

var arena: GrandPrixArena
var horse: HorseController

var _left := Catch.WARM_UP_S
var _clock: Label
var _how: Label
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gate: String in ["Start", "Finish"]:
		(arena.get_node("Course/" + gate) as Node3D).visible = false
	add_child(UIKit.top_shade())
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 18 + Touch.insets(get_viewport()).y
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", UIKit.board(0.0))
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(strip)
	_clock = UIKit.label("", 32, UIKit.CHALK, UIKit.TYPE_BOLD)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(lines)
	lines.add_child(_clock)
	_how = UIKit.label("", 24, UIKit.CHALK, UIKit.TYPE_BOLD)
	_how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(_how)
	var ready := UIKit.button("Go in now")
	ready.focus_mode = Control.FOCUS_NONE
	ready.custom_minimum_size.x = 170
	ready.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ready.position = Vector2(24, 18) + Vector2(Touch.insets(get_viewport()).x, Touch.insets(get_viewport()).y)
	ready.pressed.connect(_finish)
	add_child(ready)


func _physics_process(delta: float) -> void:
	if _done or not is_instance_valid(horse):
		return
	_left -= delta
	_clock.text = "In the ring in %d" % ceili(maxf(_left, 0.0))
	_how.visible = _left > Catch.WARM_UP_S - 9.0
	_how.text = "Hold your right thumb to gather. Let go to jump." if Touch.in_use() \
		else "A and D steer. Hold Space to gather, let go to jump."
	for fence: JumpFence in arena.fences:
		if fence.knocked and fence.global_position.distance_to(horse.global_position) > CLEAR_OF:
			fence.reset()
	# Nobody is called in over a fence.
	if _left <= 0.0 and horse.state == HorseController.State.RIDING:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
