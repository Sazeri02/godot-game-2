extends Control

signal ride_pressed
signal career_pressed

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
	column.offset_right = 640 + notch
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
	career.pressed.connect(career_pressed.emit)
	column.add_child(career)
	var ride := UIKit.button("Ride the grand prix")
	ride.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ride.pressed.connect(ride_pressed.emit)
	column.add_child(ride)
	career.grab_focus.call_deferred()
	var help := RidingHelp.button()
	help.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(help)
	if Touch.active():
		var buzz := Touch.vibration_button()
		buzz.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(buzz)
		var hands := Touch.hands_button()
		hands.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(hands)
	var credits := UIKit.button("Credits")
	credits.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	credits.pressed.connect(func() -> void:
		var screen := Credits.new()
		# Hidden buttons cannot take keyboard focus behind the card.
		column.visible = false
		screen.closed.connect(func() -> void:
			column.visible = true
			credits.grab_focus())
		add_child(screen))
	column.add_child(credits)
