## The opening ride: a small fence, the wall she stops at, a rub on the neck and
## another go. It only watches the horse and says what to do next, in a strip
## along the top that leaves both thumbs their room.
extends Control

signal finished

const Touch := preload("res://ui/touch.gd")
const NextMarker := preload("res://ui/screens/next_marker.gd")

enum Step { GREET, FIRST_FENCE, TO_WALL, STOPPED, AGAIN, OVER, DONE }

## Where the horse is put back to have another go: 28 m short of the wall.
const AGAIN_AT := Vector3(23.0, 0.0, 13.0)
## Time to see her drop her head and look, and to see the pat.
const LOOK_S := 1.5
const PAT_S := 2.0
const LOST_S := 30.0

var arena: GrandPrixArena
var horse: HorseController
var step := Step.GREET

var _words: Label
var _button: Button
var _shade: ColorRect
var _clock := 0.0
var _turning_back := false
var _waiting := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade = ColorRect.new()
	_shade.color = Color.BLACK
	_shade.modulate.a = 0.0
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", UIKit.board(0.94))
	strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	strip.offset_top = 16 + Touch.insets(get_viewport()).y
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	_words = UIKit.label("", 30, UIKit.CHALK, UIKit.TYPE_BOLD)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.add_child(_words)

	_button = UIKit.button("Ride on", true)
	_button.focus_mode = Control.FOCUS_NONE
	_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_button.offset_top = 150 + Touch.insets(get_viewport()).y
	_button.pressed.connect(ride_off)
	add_child(_button)

	var marker := NextMarker.new()
	marker.horse = horse
	add_child(marker)
	move_child(marker, 0)

	for gate: String in ["Start", "Finish"]:
		(arena.get_node("Course/" + gate) as Node3D).visible = false
	horse.jump_finished.connect(_on_jump)
	horse.refused.connect(_on_refused)
	horse.patted.connect(_on_patted)
	if horse.has_signal("stroked"):
		horse.connect("settled", func(_thing: Variant) -> void: _on_settled())
		_say("Give her a rub on the neck.", "Rub her neck with your thumb.", "(Space)")
	else:
		_say("Ride on when you're ready.", "Ride on when you're ready.")


func ride_off() -> void:
	if step != Step.GREET:
		return
	step = Step.FIRST_FENCE
	_button.visible = false
	_say("Steer with A and D.\nPress Space when the chalk goes white.",
		"Drag to steer.\nTap Jump when the chalk goes white.")
	horse.eyes_on = arena.fences[0]
	horse.move_off()


func _say(keys: String, touch: String, key_hint := "") -> void:
	_words.text = touch if Touch.active() else (keys if key_hint.is_empty() else "%s %s" % [keys, key_hint])


func _to_wall() -> void:
	step = Step.TO_WALL
	_clock = 0.0
	horse.eyes_on = arena.fences[1]
	_say("Bring her round to the wall.\nIt's new to her.", "Bring her round to the wall.\nIt's new to her.")


func _on_jump(result: Dictionary) -> void:
	if step == Step.FIRST_FENCE and result.fence == arena.fences[0]:
		_to_wall()
	elif step in [Step.TO_WALL, Step.AGAIN] and result.fence == arena.fences[1]:
		step = Step.OVER
		_clock = 0.0
		# Nothing left to point at.
		horse.eyes_on = null
		_say("She's over. Give her a pat: Space.", "She's over. Give her a pat: tap Jump.")


func _on_refused(fence: Node3D, _reason: StringName) -> void:
	if fence == arena.fences[1] and step in [Step.TO_WALL, Step.AGAIN]:
		step = Step.STOPPED
		_clock = 0.0
		# Her ears say where she is looking; the number would sit under the words.
		horse.eyes_on = null
		_say("She's stopped. Don't pull her about.\nRub her neck: Space.",
			"She's stopped. Don't pull her about.\nRub her neck with your thumb.")
	elif step == Step.FIRST_FENCE:
		_come_round()


func _on_patted() -> void:
	if step == Step.OVER:
		_wait(PAT_S, _finish)


func _on_settled() -> void:
	if step == Step.GREET:
		ride_off()
	elif step == Step.STOPPED:
		_wait(LOOK_S, _come_round)


## Runs `then` shortly, once, unless the opening has gone by then.
func _wait(seconds: float, then: Callable) -> void:
	if _waiting:
		return
	_waiting = true
	var tween := create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(func() -> void:
		_waiting = false
		then.call())


## A short blink, and the horse is back on the line with the fence ahead.
func _come_round() -> void:
	if _turning_back:
		return
	_turning_back = true
	var tween := create_tween()
	tween.tween_property(_shade, "modulate:a", 1.0, 0.3)
	tween.tween_callback(func() -> void:
		var at := arena.spawn_transform()
		var at_wall := step != Step.FIRST_FENCE
		if at_wall:
			at = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(AGAIN_AT.x, at.origin.y, AGAIN_AT.z))
		# Lost before she has ever seen it: she has still to stop.
		if step == Step.TO_WALL:
			_say("Once more. Keep her straight at the wall.", "Once more. Keep her straight at the wall.")
		elif at_wall:
			step = Step.AGAIN
			_say("Keep her straight and hold W.", "Keep her straight and push the strip up.")
		for fence in arena.fences:
			fence.reset()
		horse.respawn(at)
		horse.eyes_on = arena.fences[1 if at_wall else 0]
		horse.move_off()
		_clock = 0.0
		_turning_back = false)
	tween.tween_property(_shade, "modulate:a", 0.0, 0.3)


func _finish() -> void:
	step = Step.DONE
	visible = false
	finished.emit()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(horse):
		return
	_clock += delta
	match step:
		Step.STOPPED:
			# Where the horse cannot be stroked yet, a moment's wait does.
			if not horse.has_signal("stroked") and _clock > 3.0:
				_come_round()
		Step.OVER:
			if _clock > 5.0:
				_finish()
		Step.FIRST_FENCE, Step.TO_WALL, Step.AGAIN:
			var fence: Node3D = arena.fences[0 if step == Step.FIRST_FENCE else 1]
			var local := fence.global_transform.affine_inverse() * horse.global_position
			if horse.state == HorseController.State.RIDING and (local.z < -4.0 or _clock > LOST_S
					or absf(horse.global_position.x) > 37.0 or absf(horse.global_position.z) > 27.0):
				_come_round()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart_round"):
		get_viewport().set_input_as_handled()
		if step != Step.GREET and step < Step.OVER and not _waiting:
			_come_round()
