## One lesson of the riding school over the live arena. No judge and no way to
## fail: a missed fence brings the horse back to try again.
extends Control

signal passed
signal left

const Touch := preload("res://ui/touch.gd")
const School := preload("res://levels/courses/school.gd")
## A lesson that goes on this long starts over.
const TIMEOUT_S := 40.0
## Time to land and canter away before the next thing happens.
const SETTLE_S := 1.8

var index := 0
var arena: GrandPrixArena
var horse: HorseController

var _jumped := 0
var _clock := 0.0
var _settle := 0.0
var _done := false
var _prompt: Label
var _word: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var data: Dictionary = School.LESSONS[index]
	var inset := Touch.insets(get_viewport())
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UIKit.panel())
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = 24 + inset.y
	add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	box.add_child(column)
	var caption := UIKit.caption("Riding school  %d of %d  ·  %s" % [index + 1, School.LESSONS.size() + 1, data.name])
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(caption)
	_prompt = UIKit.label(data.touch if Touch.active() else data.keys, 30, UIKit.IVORY, UIKit.SERIF)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_prompt)

	_word = UIKit.label("", 46, UIKit.IVORY, UIKit.SERIF)
	_word.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word.offset_top = 170
	_word.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	add_child(_word)

	var skip := UIKit.button("Skip lesson")
	skip.focus_mode = Control.FOCUS_NONE
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip.offset_top = 24 + inset.y
	skip.offset_right = -36 - inset.z
	skip.pressed.connect(passed.emit)
	add_child(skip)

	# Flags are numbered by where they stand, not judged.
	for pair: Array in data.get("flags", []):
		for side: float in [-1.0, 1.0]:
			var flag := FenceKit.flag(side > 0)
			flag.position = Vector3(pair[0], 1.2, pair[1] + side * 2.0)
			flag.rotation.y = -PI / 2
			arena.add_child(flag)
			var post := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.04
			mesh.bottom_radius = 0.05
			mesh.height = 1.2
			post.mesh = mesh
			post.position = Vector3(pair[0], 0.6, pair[1] + side * 2.0)
			arena.add_child(post)
	for gate: String in ["Start", "Finish"]:
		(arena.get_node("Course/" + gate) as Node3D).visible = false
	horse.jump_finished.connect(_on_jump)
	horse.refused.connect(func(_fence: Node3D, _reason: StringName) -> void: _again())
	_set_off.call_deferred()


func _set_off() -> void:
	horse.eyes_on = arena.fences[_jumped]
	horse.move_off()


func _on_jump(result: Dictionary) -> void:
	if _done or _settle > 0.0 or result.fence != arena.fences[_jumped]:
		return
	_word.text = "Lovely" if result.quality == &"perfect" else "Well done"
	_jumped += 1
	if _jumped == arena.fences.size():
		_done = true
		_settle = SETTLE_S
	else:
		horse.eyes_on = arena.fences[_jumped]


func _again() -> void:
	if not _done and _settle <= 0.0:
		_word.text = "Round again"
		_settle = SETTLE_S


func _physics_process(delta: float) -> void:
	if not is_instance_valid(horse):
		return
	_clock += delta
	if _settle > 0.0:
		_settle -= delta
		if _settle > 0.0:
			return
		if _done:
			set_physics_process(false)
			passed.emit()
		else:
			_restart()
		return
	# Past the fence without jumping it, at the ring's edge, or lost for too long.
	var local := arena.fences[_jumped].global_transform.affine_inverse() * horse.global_position
	if horse.state == HorseController.State.RIDING and (local.z < -4.0 or _clock > TIMEOUT_S
			or absf(horse.global_position.x) > 37.0 or absf(horse.global_position.z) > 27.0):
		_again()


func _restart() -> void:
	_clock = 0.0
	_jumped = 0
	_word.text = ""
	for fence in arena.fences:
		fence.reset()
	horse.respawn()
	_set_off()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart_round"):
		get_viewport().set_input_as_handled()
		_restart()
