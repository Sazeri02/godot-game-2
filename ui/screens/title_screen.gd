extends Control

signal ride_pressed
signal career_pressed
signal daily_pressed
signal school_pressed
signal rosettes_pressed
signal tack_pressed

const Career := preload("res://ui/career.gd")
const Tack := preload("res://ui/tack.gd")
const Credits := preload("res://ui/screens/credits_screen.gd")
const RidingHelp := preload("res://ui/riding_help.gd")
const Touch := preload("res://ui/touch.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(UIKit.NAVY, 0.94))
	gradient.set_color(1, Color(UIKit.NAVY, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0.72, 0)
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	var notch := Touch.insets(get_viewport()).x
	column.offset_left = 84 + notch
	column.offset_right = 744 + notch
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	add_child(column)

	column.add_child(UIKit.caption("Show jumping"))
	var title := UIKit.label("Clear Round", 82, UIKit.IVORY, UIKit.SERIF)
	column.add_child(title)
	column.add_child(UIKit.rule(150))
	var grand_prix := CourseData.new()
	column.add_child(UIKit.label("%s  ·  %d fences  ·  %d m  ·  %d s allowed" % [
		grand_prix.title, grand_prix.obstacle_count(), roundi(grand_prix.length_m()), grand_prix.time_allowed_s()], 19, UIKit.MUTED))
	var gap := Control.new()
	gap.custom_minimum_size.y = 34
	column.add_child(gap)
	var career := UIKit.button("Career", true)
	career.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	career.custom_minimum_size.x = 440
	career.pressed.connect(career_pressed.emit)
	column.add_child(career)
	var menu := GridContainer.new()
	menu.columns = 2
	menu.add_theme_constant_override("h_separation", 12)
	menu.add_theme_constant_override("v_separation", 12)
	column.add_child(menu)
	var daily := _entry(menu, UIKit.button("Daily course"))
	daily.pressed.connect(daily_pressed.emit)
	var school := _entry(menu, UIKit.button("Riding school"))
	school.pressed.connect(school_pressed.emit)
	var ride := _entry(menu, UIKit.button("Ride the grand prix"))
	ride.pressed.connect(ride_pressed.emit)
	var rosettes := _entry(menu, UIKit.button("Rosettes"))
	rosettes.pressed.connect(rosettes_pressed.emit)
	if Tack.available():
		_entry(menu, UIKit.button("Tack room")).pressed.connect(tack_pressed.emit)
	# A newcomer starts at the school.
	(school if not Career.school_done() and Career.total_stars() == 0 else career).grab_focus.call_deferred()
	_entry(menu, RidingHelp.button())
	if Touch.active():
		_entry(menu, Touch.vibration_button())
		_entry(menu, Touch.hands_button())
	var credits := _entry(menu, UIKit.button("Credits"))
	credits.pressed.connect(func() -> void:
		var screen := Credits.new()
		# Hidden buttons cannot take keyboard focus behind the card.
		column.visible = false
		screen.closed.connect(func() -> void:
			column.visible = true
			credits.grab_focus())
		add_child(screen))


func _entry(menu: GridContainer, button: Button) -> Button:
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(button)
	return button
