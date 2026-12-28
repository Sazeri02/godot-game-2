## Six shows of four classes, with the stars won in each.
extends Control

signal course_chosen(course: CourseData)
signal back_pressed

const Career := preload("res://ui/career.gd")
const Stars := preload("res://ui/stars.gd")
const CARD := Vector2(300, 96)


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
	for side: String in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 60)
	for side: String in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 36)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	margin.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 40)
	var title := UIKit.label("Career", 58, UIKit.IVORY, UIKit.SERIF)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var star := Stars.make(1, 1, 11.0)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tally := HBoxContainer.new()
	tally.add_theme_constant_override("separation", 8)
	head.add_child(tally)
	tally.add_child(star)
	tally.add_child(UIKit.label("%d of %d" % [Career.total_stars(), Career.courses().size() * 3], 24, UIKit.BRASS, UIKit.SANS_BOLD))
	var horse := UIKit.button("")
	horse.custom_minimum_size.x = 440
	var name_horse := func() -> void:
		var about: Dictionary = HorseRoster.ABOUT[Career.horse()]
		var more := "  ›" if Career.horses().size() > 1 else "  ·  more join later"
		horse.text = ("Horse: %s%s" % [about.name, more]).to_upper()
		horse.tooltip_text = about.character
	name_horse.call()
	horse.pressed.connect(func() -> void:
		Career.next_horse()
		name_horse.call())
	head.add_child(horse)
	var back := UIKit.button("Back")
	back.custom_minimum_size.x = 160
	back.pressed.connect(back_pressed.emit)
	head.add_child(back)
	column.add_child(head)

	var next: Button
	var courses := Career.courses()
	for show in courses.size() / Career.PER_SHOW:
		var first: CourseData = courses[show * Career.PER_SHOW]
		var caption := first.title.get_slice(" · ", 0)
		if not Career.is_open(show * Career.PER_SHOW):
			caption += "  —  win %d stars in the show before" % Career.SHOW_GATE
		column.add_child(UIKit.caption(caption))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		column.add_child(row)
		for c in Career.PER_SHOW:
			var index := show * Career.PER_SHOW + c
			var card := _card(courses[index], Career.is_open(index))
			row.add_child(card)
			if not card.disabled and Career.stars(courses[index].id) == 0 and not next:
				next = card
	(next if next else back).grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


func _card(course: CourseData, open: bool) -> Button:
	var height := 0.0
	for fence: Dictionary in course.fences:
		height = maxf(height, fence.height)
	var won: int = Career.stars(course.id)
	var card := UIKit.button("%s\n%.2f m  ·  %d fences\n%s" % [course.title.get_slice(" · ", 1), height,
		course.obstacle_count(), " " if open else "Locked"])
	card.custom_minimum_size = CARD
	if open:
		var row := Stars.make(won)
		row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		row.offset_left = 28
		row.offset_right = 28 + row.custom_minimum_size.x
		row.offset_top = -32
		row.offset_bottom = -14
		card.add_child(row)
	card.disabled = not open
	var locked := StyleBoxFlat.new()
	locked.bg_color = Color(UIKit.NAVY, 0.4)
	locked.content_margin_left = 28
	card.add_theme_stylebox_override("disabled", locked)
	card.add_theme_color_override("font_disabled_color", Color(UIKit.IVORY, 0.6))
	card.pressed.connect(course_chosen.emit.bind(course))
	return card
