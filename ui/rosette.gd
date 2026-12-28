## A rosette drawn in code: a pleated round with two ribbons.
extends Control

const COLOURS := {1: Color("b3202c"), 2: Color("1f4fa8"), 3: Color("d8a916"), 4: Color("2e7d46"),
	5: Color("6d3b8c"), 6: Color("cf6a1e")}
const CLEAR := Color("e9e4d4")

var colour := CLEAR
var text := ""


static func make(place_colour: Color, centre: String, width := 84.0) -> Control:
	var node: Control = load("res://ui/rosette.gd").new()
	node.colour = place_colour
	node.text = centre
	node.custom_minimum_size = Vector2(width, width * 1.45)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _draw() -> void:
	var r := size.x * 0.5
	var centre := Vector2(r, r)
	for side: float in [-1.0, 1.0]:
		var top := centre + Vector2(side * r * 0.25, r * 0.5)
		var end := centre + Vector2(side * r * 0.6, r * 1.85)
		var half := Vector2(r * 0.22, 0)
		draw_colored_polygon(PackedVector2Array([top - half, top + half, end + half,
			end + Vector2(0, -r * 0.18), end - half]), colour.darkened(0.15))
	var edge := PackedVector2Array()
	for i in 48:
		var reach := r * (1.0 if i % 2 == 0 else 0.88)
		edge.append(centre + Vector2.from_angle(TAU * i / 48.0) * reach)
	draw_colored_polygon(edge, colour)
	draw_circle(centre, r * 0.66, colour.darkened(0.25), true, -1.0, true)
	draw_circle(centre, r * 0.54, UIKit.IVORY, true, -1.0, true)
	var points := int(r * 0.5)
	var width := UIKit.SANS_BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	draw_string(UIKit.SANS_BOLD, centre + Vector2(-width / 2.0, points * 0.35), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, points, UIKit.NAVY)
