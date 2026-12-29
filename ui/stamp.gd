## The secretary's rubber stamp: put on slightly askew, inked unevenly.
extends Control

var text := ""


static func make(words: String) -> Control:
	var node: Control = load("res://ui/stamp.gd").new()
	node.text = words.to_upper()
	node.custom_minimum_size = Vector2(230, 62)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _draw() -> void:
	draw_set_transform(Vector2(12, 8), -0.06)
	var width := UIKit.HEAD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var box := Rect2(0, 0, width + 36, 50)
	draw_rect(box, UIKit.STAMP, false, 4.0)
	draw_rect(box.grow(-6), Color(UIKit.STAMP, 0.6), false, 1.5)
	draw_string(UIKit.HEAD, Vector2(18, 39), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UIKit.STAMP)
