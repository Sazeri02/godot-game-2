## Canter stride length, with a beat marker that flashes on each footfall.
## Reads gameplay's HorseController without depending on its class.
extends Control

const Touch := preload("res://ui/touch.gd")
const SHORTEST := 3.1
const LONGEST := 4.2
const WORKING := 3.6
const SIZE := Vector2(360, 64)

var _horse: Node
var _beat := 0.0
var _stride := 3.6


func setup(horse: Node) -> void:
	_horse = horse


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -SIZE.x / 2.0
	offset_right = SIZE.x / 2.0
	offset_bottom = -30.0 - Touch.insets(get_viewport()).w
	offset_top = offset_bottom - SIZE.y
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _horse and _horse.has_signal("footfall"):
		_horse.footfall.connect(_on_footfall)


func _on_footfall(_leg: Variant, strength: float) -> void:
	_beat = clampf(strength, 0.35, 1.0)


func _process(delta: float) -> void:
	# On touch the horse's own strip shows the stride.
	visible = not Touch.in_use()
	_beat = move_toward(_beat, 0.0, delta * 5.0)
	var pose: Variant = _horse.get("pose") if is_instance_valid(_horse) else null
	if pose != null and pose.get("stride_length") != null:
		_stride = pose.get("stride_length")
	queue_redraw()


func _draw() -> void:
	draw_style_box(UIKit.panel(0.78), Rect2(Vector2.ZERO, SIZE))
	draw_string(UIKit.SANS_BOLD, Vector2(20, 24), "STRIDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIKit.BRASS)
	draw_string(UIKit.SANS_BOLD, Vector2(20, 24), "%.1f m" % _stride if _stride > 0.1 else "–", HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 76, 16, UIKit.IVORY)
	var left := 20.0
	var width := SIZE.x - 76.0
	draw_rect(Rect2(left, 40, width, 3), Color(UIKit.IVORY, 0.25))
	# The working canter, where the horse settles by itself.
	draw_rect(Rect2(left + width * inverse_lerp(SHORTEST, LONGEST, WORKING) - 1, 34, 2, 15), UIKit.BRASS)
	var at := left + width * clampf(inverse_lerp(SHORTEST, LONGEST, _stride), 0.0, 1.0)
	draw_rect(Rect2(at - 4, 33, 8, 17), UIKit.IVORY)
	var centre := Vector2(SIZE.x - 30, 34)
	draw_circle(centre, 9.0 + _beat * 5.0, Color(UIKit.BRASS, 0.2 + _beat * 0.8))
	draw_arc(centre, 14.0, 0, TAU, 32, UIKit.BRASS, 1.5, true)
