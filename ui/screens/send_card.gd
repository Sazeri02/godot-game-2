## After a round: the photographer's print, the name to go with it, and the
## round sent to somebody who has to beat it.
extends Control

signal back_pressed

const Challenge := preload("res://ui/share/challenge.gd")
const SendOut := preload("res://ui/share/send_out.gd")
const Photographer := preload("res://ui/share/photographer.gd")
const PhotoPrint := preload("res://ui/share/photo_print.gd")
const Touch := preload("res://ui/touch.gd")

## name, horse, horse_id, easier, faults, time, splits.
var entry: Dictionary
var course_version := 1
var ride: RideRecording
var horse: HorseController
var half_ring := Vector2(25, 18)
## Whose round this answers, if it came by a link.
var answering := ""

var _print: Control
var _said: Label
var _picture_button: Button
var _file: Image


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry = entry.duplicate()
	entry.name = Challenge.rider_name()
	var inset := Touch.insets(get_viewport())
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	sheet.offset_left = 48 + inset.x
	sheet.offset_right = sheet.offset_left
	add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	sheet.add_child(column)
	column.add_child(UIKit.label("Send it to %s" % answering if answering else "Send this round", 56, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.label("They open the link and ride\nagainst your time.", 24))
	column.add_child(_name_row())
	var send := UIKit.button("Send", true)
	send.custom_minimum_size = Vector2(400, 72)
	send.pressed.connect(_send)
	column.add_child(send)
	_picture_button = UIKit.button("Keep the photo")
	_picture_button.pressed.connect(_keep_photo)
	_picture_button.visible = false
	column.add_child(_picture_button)
	var back := UIKit.button("Back")
	back.pressed.connect(back_pressed.emit)
	column.add_child(back)
	_said = UIKit.label("", 22, UIKit.PENCIL)
	_said.visible = false
	column.add_child(_said)
	send.grab_focus.call_deferred()
	_photograph(inset.z)


func _photograph(right: float) -> void:
	var photographer := Photographer.new()
	add_child(photographer)
	var image: Image = await photographer.take(ride, horse, half_ring)
	photographer.queue_free()
	if image == null or not is_inside_tree():
		return
	var room := get_viewport_rect().size
	_print = PhotoPrint.new()
	_print.picture = ImageTexture.create_from_image(image)
	_print.time = entry.time
	_print.faults = entry.faults
	_print.rider = entry.name
	_print.horse = entry.horse
	_print.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_print)
	var width := minf(room.x - 560.0 - right - 40.0, (room.y - 90.0) * 1.28)
	_print.fit(width)
	_print.position = Vector2(room.x - right - width - 44.0, (room.y - _print.size.y) * 0.5)
	_print.pivot_offset = _print.size * 0.5
	_print.rotation = 0.022
	_picture_button.visible = true
	await _develop()


## Ready before it is asked for: a share sheet only opens straight after a tap.
func _develop() -> void:
	var made: Image = await _print.develop()
	if is_inside_tree():
		_file = made


func _name_row() -> Control:
	if OS.has_feature("web") and Touch.active():
		var button := UIKit.button("")
		var refresh := func() -> void:
			button.text = "Name: %s" % entry.name if entry.name else "Put your name on it"
		refresh.call()
		button.pressed.connect(func() -> void:
			_rename(SendOut.ask("Your name", entry.name))
			refresh.call())
		return button
	var line := LineEdit.new()
	line.text = entry.name
	line.placeholder_text = "Your name"
	line.max_length = Challenge.NAME_LENGTH
	line.custom_minimum_size = Vector2(300, 54)
	line.add_theme_font_override("font", UIKit.HAND)
	line.add_theme_font_size_override("font_size", 28)
	line.add_theme_color_override("font_color", UIKit.BIRO)
	line.add_theme_color_override("font_placeholder_color", UIKit.PENCIL)
	line.add_theme_color_override("caret_color", UIKit.BIRO)
	var ruled := StyleBoxFlat.new()
	ruled.bg_color = Color.TRANSPARENT
	ruled.border_color = UIKit.INK
	ruled.border_width_bottom = 2
	for state: String in ["normal", "focus"]:
		line.add_theme_stylebox_override(state, ruled)
	line.text_changed.connect(_rename)
	return line


func _rename(to: String) -> void:
	entry.name = Challenge.clean_name(to)
	Challenge.keep_name(entry.name)
	if _print:
		_print.set_rider(entry.name)
		_develop()


func _send() -> void:
	var address := Challenge.address(Challenge.write(entry, course_version))
	SendOut.message(Challenge.words(entry), address, _tell)


func _keep_photo() -> void:
	if _file:
		SendOut.picture(_file, "%s-%s.jpg" % [entry.horse.to_lower(), UIKit.clock(entry.time).replace(".", "-")], _tell)


func _tell(what: String) -> void:
	if not is_inside_tree():
		return
	var lines := {"sent": "Sent.", "copied": "Link copied. Paste it to them.", "saved": "Photo saved.",
		"failed": "Your browser wouldn't let us send it."}
	_said.text = lines.get(what, "")
	_said.visible = not _said.text.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
