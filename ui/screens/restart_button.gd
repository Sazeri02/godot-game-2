## Beside pause once a fence has gone wrong, so another go is one tap. On
## screens with no R key to press.
extends "res://ui/screens/pause_button.gd"

var wanted := false


## Show it from the first rail down or stop in `state`'s round.
func watch(state: Node) -> void:
	state.jump_result.connect(_on_jump)
	state.fence_down.connect(_on_fence_down)


func _on_jump(result: Dictionary) -> void:
	if result.get("quality", "") == "refused":
		wanted = true


func _on_fence_down(_number: int) -> void:
	wanted = true


func _place() -> void:
	super()
	offset_left -= SIDE + MARGIN
	offset_right -= SIDE + MARGIN


func _process(_delta: float) -> void:
	visible = wanted and Touch.active()


## An arrow going round.
func _draw() -> void:
	draw_circle(size / 2.0, 46.0, Color(UIKit.DARK, 0.28), true, -1.0, true)
	var middle := size / 2.0
	draw_arc(middle, 30.0, deg_to_rad(-40.0), deg_to_rad(250.0), 32, UIKit.CHALK, 11.0, true)
	var end := middle + Vector2.from_angle(deg_to_rad(250.0)) * 30.0
	var on := Vector2.from_angle(deg_to_rad(250.0 + 90.0))
	draw_colored_polygon(PackedVector2Array([
		end + on * 22.0, end + on.orthogonal() * 16.0, end - on.orthogonal() * 16.0]), UIKit.CHALK)
