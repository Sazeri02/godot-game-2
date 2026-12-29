## The photographer's print: the picture on white card, with the rider's name and
## time written along the bottom edge.
extends Control

const EDGE := 0.028
const FOOT := 0.115

var picture: Texture2D
var rider := ""
var horse := "Bramble"
var time := 0.0
var faults := 0


static func shape(width: float) -> Vector2:
	return Vector2(width, width * (1.0 - EDGE * 2.0) * 2.0 / 3.0 + width * (EDGE + FOOT))


func fit(width: float) -> void:
	custom_minimum_size = shape(width)
	size = custom_minimum_size


func set_rider(to: String) -> void:
	rider = to
	queue_redraw()


func _draw() -> void:
	var w := size.x
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.965, 0.962, 0.95))
	var hole := Rect2(w * EDGE, w * EDGE, w * (1.0 - EDGE * 2.0), w * (1.0 - EDGE * 2.0) * 2.0 / 3.0)
	if picture:
		draw_texture_rect(picture, hole, false)
	var line := hole.end.y + w * 0.072
	var hand := int(w * 0.047)
	var score := UIKit.clock(time) if faults == 0 else "%d faults, %s" % [faults, UIKit.clock(time)]
	var who := horse if rider.is_empty() else "%s, %s" % [rider, horse]
	draw_string(UIKit.HAND, Vector2(hole.position.x + w * 0.01, line), who, HORIZONTAL_ALIGNMENT_LEFT, -1, hand, UIKit.BIRO)
	draw_string(UIKit.HAND, Vector2(hole.position.x, line), score, HORIZONTAL_ALIGNMENT_RIGHT, hole.size.x - w * 0.01, hand, UIKit.BIRO)


## The whole print as a file to send. Waits for it to be drawn.
func develop(width := 1200) -> Image:
	var view := SubViewport.new()
	view.size = Vector2i(shape(width))
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var copy: Control = (get_script() as Script).new()
	copy.picture = picture
	copy.rider = rider
	copy.horse = horse
	copy.time = time
	copy.faults = faults
	view.add_child(copy)
	add_child(view)
	copy.fit(width)
	for i in 2:
		await RenderingServer.frame_post_draw
	var out := view.get_texture().get_image()
	view.queue_free()
	return out
