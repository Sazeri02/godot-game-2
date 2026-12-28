## A row of stars, drawn, because the fonts have no star and a browser has no
## system font to fall back on.
extends Control

var won := 0
var total := 3
var radius := 9.0
var colour := UIKit.BRASS


static func make(stars: int, of := 3, size_px := 9.0) -> Control:
	var node: Control = (load("res://ui/stars.gd") as Script).new()
	node.won = stars
	node.total = of
	node.radius = size_px
	node.custom_minimum_size = Vector2(of * size_px * 2.4, size_px * 2.0)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _draw() -> void:
	for i in total:
		var centre := Vector2(radius + i * radius * 2.4, size.y / 2.0)
		var points := PackedVector2Array()
		for k in 10:
			var reach := radius if k % 2 == 0 else radius * 0.45
			points.append(centre + Vector2.UP.rotated(k * PI / 5.0) * reach)
		if i < won:
			draw_colored_polygon(points, colour)
		else:
			points.append(points[0])
			draw_polyline(points, colour, 1.5, true)
