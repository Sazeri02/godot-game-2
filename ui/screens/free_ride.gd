## Any course in either arena, unlocked or not. Nothing ridden here is recorded,
## so the career's stars and locks stay as they are.
extends Control

signal course_chosen(course: CourseData)
signal back_pressed

const Career := preload("res://ui/career.gd")
const CARD := Vector2(300, 66)
## Venue ids as GrandPrixArena knows them, and what they are called here.
const ARENAS := {"floodlit": "Sand, floodlit stadium", "ashbourne": "Grass, country house"}

## Kept while the game is open, so that coming back from a round changes nothing.
static var arena_chosen := "floodlit"

var _first: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(UIKit.NAVY, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 36)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	margin.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 30)
	var title := UIKit.label("Free ride", 58, UIKit.IVORY, UIKit.SERIF)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var arena := UIKit.button("", true)
	arena.custom_minimum_size.x = 520
	var name_arena := func() -> void:
		arena.text = ("Arena: %s  ›" % ARENAS[arena_chosen]).to_upper()
	name_arena.call()
	arena.pressed.connect(func() -> void:
		var ids := ARENAS.keys()
		arena_chosen = ids[(ids.find(arena_chosen) + 1) % ids.size()]
		name_arena.call())
	head.add_child(arena)
	var back := UIKit.button("Back")
	back.custom_minimum_size.x = 160
	back.pressed.connect(back_pressed.emit)
	head.add_child(back)
	column.add_child(head)
	column.add_child(UIKit.label("Every course is open. No stars or rosettes are won here.", 19, UIKit.MUTED))

	var courses: Array[CourseData] = [CourseData.new()]
	courses.append_array(Career.courses())
	var row: HBoxContainer
	for i in courses.size():
		var course := courses[i]
		# The grand prix stands alone, then one row for each show.
		if i == 0 or (i - 1) % Career.PER_SHOW == 0:
			column.add_child(UIKit.caption(course.title.get_slice(" · ", 0)))
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			column.add_child(row)
		var height := 0.0
		for fence: Dictionary in course.fences:
			height = maxf(height, fence.height)
		var name := "Grand prix" if i == 0 else course.title.get_slice(" · ", 1)
		var card := UIKit.button("%s\n%.2f m  ·  %d fences" % [name, height, course.obstacle_count()])
		card.custom_minimum_size = CARD
		card.pressed.connect(func() -> void: course_chosen.emit(copy_for(course, arena_chosen)))
		row.add_child(card)
		_first = _first if _first else card
	_first.grab_focus.call_deferred()


## The same course standing in `venue`, under an id of its own so that the
## career and the daily take no notice of it.
static func copy_for(course: CourseData, venue: String) -> CourseData:
	var copy := CourseData.from_dict(course.to_dict())
	copy.id = "free-" + course.id
	copy.venue = venue
	# The built grand prix has a track drawn by hand.
	copy._track = course.track()
	return copy


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
