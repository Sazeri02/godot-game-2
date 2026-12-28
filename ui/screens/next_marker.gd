## Shows where to go: the number of the next fence floats over it, and when it
## is out of view an arrow at the edge of the screen says which way to turn.
extends Control

const MARGIN := Vector2(70, 90)
## The marker gets out of the way for the approach.
const CLOSE_M := 14.0
const FAR_M := 20.0

var horse: HorseController

var _at := Vector2.ZERO
var _point := Vector2.DOWN
var _text := ""
var _edge := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	visible = camera != null and is_instance_valid(horse) and is_instance_valid(horse.eyes_on)
	if not visible:
		return
	var target := horse.eyes_on
	var fence := target as JumpFence
	_text = str(fence.number) + fence.element if fence else "FINISH"
	var spot := target.global_position + Vector3.UP * 3.0
	var room := Rect2(MARGIN, size - MARGIN * 2.0)
	var behind := camera.is_position_behind(spot)
	var seen := Vector2.ZERO if behind else camera.unproject_position(spot)
	_edge = behind or not room.has_point(seen)
	if _edge:
		var local := camera.global_transform.affine_inverse() * spot
		# Behind the rider, turn towards whichever side it is on.
		_point = Vector2(1.0 if local.x >= 0.0 else -1.0, 0.0) if behind else (seen - size / 2.0).normalized()
		var half := room.size / 2.0
		var reach := minf(half.x / maxf(absf(_point.x), 0.001), half.y / maxf(absf(_point.y), 0.001))
		_at = size / 2.0 + _point * reach
		modulate.a = 1.0
	else:
		_at = seen
		_point = Vector2.DOWN
		modulate.a = clampf(inverse_lerp(CLOSE_M, FAR_M, horse.global_position.distance_to(target.global_position)), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var side := _point.orthogonal()
	var bob := sin(Time.get_ticks_msec() / 160.0) * 4.0
	var tip := _at + _point * (26.0 + bob if _edge else bob)
	var back := tip - _point * 26.0
	var arrow := PackedVector2Array([tip, back + side * 20.0, back - side * 20.0])
	draw_colored_polygon(arrow, UIKit.BRASS)
	arrow.append(tip)
	draw_polyline(arrow, UIKit.NAVY, 3.0, true)
	var font := UIKit.SANS_BOLD
	var width := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	var middle := back - _point * 30.0
	var box := Rect2(middle - Vector2(width / 2.0 + 12.0, 22.0), Vector2(width + 24.0, 44.0))
	draw_rect(box, Color(UIKit.NAVY, 0.9))
	draw_rect(box, UIKit.BRASS, false, 2.0)
	draw_string(font, middle + Vector2(-width / 2.0, 12.0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UIKit.IVORY)
