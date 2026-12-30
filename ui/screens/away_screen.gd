## The three shows away from home. Each is a different ground, seen full size before it is chosen.
extends Control

signal course_chosen(course: CourseData)
signal back_pressed

const Touch := preload("res://ui/touch.gd")
const PLACES := {
	"square": "Six fences round the fountain. Short turns.",
	"beach": "A hundred metres of sand, and the tide in the last line.",
	"lake": "Big ring on the ice. Let them gallop.",
}

## Where the course is looked over from before the bell, and at what.
const WALK := {
	"square": [Vector3(-29, 25, 5), Vector3(-2, 0, -2)],
	"beach": [Vector3(-14, 34, 44), Vector3(-9, 0, -2)],
	"lake": [Vector3(-10, 36, 50), Vector3(-9, 0, 0)],
}

## Kept while the game is open, to come back to the same one.
static var last := "square"


static func course(place: String) -> CourseData:
	var data := CourseData.from_dict(JSON.parse_string(FileAccess.get_file_as_string("res://levels/courses/%s.json" % place)))
	data.id = "away-" + place
	return data


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(picture)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	sheet.offset_left = 48 + Touch.insets(get_viewport()).x
	sheet.offset_right = sheet.offset_left
	add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	sheet.add_child(column)
	column.add_child(UIKit.label("Away shows", 56, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())
	var about := UIKit.label("", 22, UIKit.PENCIL)
	for place: String in PLACES:
		var data := course(place)
		var row := UIKit.button(data.title, true)
		var show_it := func() -> void:
			last = place
			picture.texture = load("res://ui/pictures/away_%s.jpg" % place)
			about.text = PLACES[place]
		row.focus_entered.connect(show_it)
		row.mouse_entered.connect(row.grab_focus)
		row.pressed.connect(func() -> void: course_chosen.emit(data))
		column.add_child(row)
		if place == last:
			show_it.call()
			row.grab_focus.call_deferred()
	column.add_child(about)
	column.add_child(UIKit.rule())
	var back := UIKit.button("Back")
	back.pressed.connect(back_pressed.emit)
	column.add_child(back)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
