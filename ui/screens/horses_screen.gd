## The horses, held by the rail before the class. Walk along, read the card on
## each one's door, rub a neck.
extends Control

## With the id of the horse on the card.
signal ride_pressed(id: StringName)
signal story_pressed
signal back_pressed

const Jumpoff := preload("res://ui/jumpoff.gd")
const Touch := preload("res://ui/touch.gd")
const MODEL := preload("res://assets/horse/horse.tscn")
## `id` is the turnout and tuning the horse uses; `note` is what somebody wrote on her door.
const HORSES := [
	{"id": &"bramble", "name": "Bramble", "about": "Chestnut mare, eleven.",
		"note": "Looks at everything.\nDon't haul on her.\nLikes a pat.", "ready": true,
		"at": Vector3(21.5, 0, 13.0), "facing": 60.0, "size": 1.0, "from": 0.0},
	{"id": &"comet", "name": "Dolly", "about": "Grey mare, eight. Raced twice.",
		"note": "Goes left. Vet's looked,\nback lady's looked.\nDon't try pulling her mane.", "ready": true,
		"at": Vector3(22.6, 0, 9.6), "facing": 44.0, "size": 0.97, "from": 1.3},
	{"id": &"juniper", "name": "Stan", "about": "Riding school's. Fourteen, sold twice.", "his": true,
		"note": "Needs plenty of leg.", "ready": true,
		"at": Vector3(22.8, 0, 5.4), "facing": 52.0, "size": 1.0, "from": 2.1},
]
const WALK_S := 0.9
const RUB_S := 1.8

var arena: GrandPrixArena
var _models: Array[HorseModel] = []
var _camera := Camera3D.new()
var _shown := 0
var _column: VBoxContainer
var _rubbing := 0.0
var _held := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	for horse: Dictionary in HORSES:
		var model := MODEL.instantiate() as HorseModel
		model.position = horse.at
		model.rotation_degrees.y = horse.facing
		model.scale = Vector3.ONE * horse.size
		arena.add_child(model)
		model.wear(horse.id)
		model.rider_visible = false
		# Out of step with each other.
		model.animation_player.seek(horse.from, true)
		_models.append(model)
	_camera.fov = 34
	arena.add_child(_camera)
	_camera.global_transform = _view(0)
	_camera.make_current()

	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	sheet.offset_left = 48 + Touch.insets(get_viewport()).x
	sheet.offset_right = sheet.offset_left
	add_child(sheet)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 10)
	sheet.add_child(_column)
	_fill()


## From in front and to one side, the horse right of the card.
func _view(index: int) -> Transform3D:
	var horse: Dictionary = HORSES[index]
	var turned := Basis(Vector3.UP, deg_to_rad(horse.facing))
	var from: Vector3 = horse.at + turned * Vector3(-2.7, 1.65, -4.0)
	return Transform3D(Basis(), from).looking_at(horse.at + turned * Vector3(0.95, 1.38, -0.5))


func _fill() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	var horse: Dictionary = HORSES[_shown]
	_column.add_child(UIKit.label(horse.name, 76, UIKit.INK, UIKit.HEAD))
	_column.add_child(UIKit.label(horse.about, 24))
	_column.add_child(UIKit.rule())
	_column.add_child(UIKit.label(horse.note, 27, UIKit.BIRO, UIKit.HAND))
	var first: Button
	if horse.ready:
		if horse.id == &"bramble" and Jumpoff.best() > 0.0:
			_column.add_child(UIKit.label("Best clear: %s" % UIKit.clock(Jumpoff.best()), 22, UIKit.PENCIL))
		first = UIKit.button("Ride him" if horse.get("his") else "Ride her", true)
		first.pressed.connect(ride_pressed.emit.bind(horse.id))
		_column.add_child(first)
	else:
		_column.add_child(UIKit.label("Not going out yet.", 22, UIKit.PENCIL))
	var rub := UIKit.button("Rub his neck" if horse.get("his") else "Rub her neck")
	rub.pressed.connect(func() -> void: _rubbing = RUB_S)
	var along := UIKit.button(HORSES[(_shown + 1) % HORSES.size()].name)
	along.pressed.connect(_walk_along)
	var back := UIKit.button("Back")
	back.pressed.connect(back_pressed.emit)
	if horse.id == &"bramble":
		var story := UIKit.button("Her first day")
		story.pressed.connect(story_pressed.emit)
		_pair(rub, story)
	else:
		_column.add_child(rub)
	_pair(along, back)
	(first if first else rub).grab_focus.call_deferred()


func _pair(left: Button, right: Button) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_column.add_child(row)
	for button: Button in [left, right]:
		button.custom_minimum_size.x = 190
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)


func _walk_along() -> void:
	_let_go()
	_shown = (_shown + 1) % HORSES.size()
	_fill()
	var from := _camera.global_transform
	var to := _view(_shown)
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_method(
		func(part: float) -> void: _camera.global_transform = from.interpolate_with(to, part), 0.0, 1.0, WALK_S)


func _let_go() -> void:
	_held = false
	_rubbing = 0.0
	_models[_shown].rub(false)


func _process(delta: float) -> void:
	_rubbing = maxf(_rubbing - delta, 0.0)
	_models[_shown].rub(_held or _rubbing > 0.0)


## A thumb anywhere on her, off the card, does the same as the button.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()
