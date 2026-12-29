## Top-corner pause for phones, which have no Esc. Big enough for a thumb
## (44 points on the smallest landscape phone) and it keeps its own touches.
extends Control

signal pressed

const Touch := preload("res://ui/touch.gd")
const SIDE := 132.0
const MARGIN := 24.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_place()
	get_viewport().size_changed.connect(_place)


func _place() -> void:
	var inset := Touch.insets(get_viewport())
	offset_right = -(MARGIN + inset.z)
	offset_left = offset_right - SIDE
	offset_top = MARGIN + inset.y
	offset_bottom = offset_top + SIDE


func _process(_delta: float) -> void:
	visible = Touch.active()


## Touches are read directly: only the first finger is turned into a mouse, and
## the other thumb is usually steering.
func _gui_input(event: InputEvent) -> void:
	var touched: bool = event is InputEventScreenTouch and event.pressed
	var clicked: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION
	if touched or clicked:
		accept_event()
		pressed.emit()


func _draw() -> void:
	draw_circle(size / 2.0, 46.0, Color(UIKit.DARK, 0.28), true, -1.0, true)
	for x: float in [-1.0, 1.0]:
		draw_rect(Rect2(size.x / 2.0 + x * 17.0 - 8.0, size.y / 2.0 - 28.0, 16, 56), UIKit.CHALK)
