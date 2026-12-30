## The controls, said on the way to the first fences and only until they have been used:
## three rounds at most, a line at a time, along the bottom.
extends Control

const Career := preload("res://ui/career.gd")
const Touch := preload("res://ui/touch.gd")
const ROUNDS := 3
const NEAR_M := 16.0

var horse: HorseController
var judge: RoundState

var _line: Label
var _jumped := 0
var _age := 0.0
var _gathered := 0.0  ## seconds held between fences


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var file := Career._load()
	var told := int(file.get_value("rider", "told", 0))
	if told >= ROUNDS:
		set_process(false)
		queue_free()
		return
	file.set_value("rider", "told", told + 1)
	file.save(Career.save_path)
	_line = UIKit.label("", 34, UIKit.INK, UIKit.TYPE_BOLD)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_line.offset_bottom = -34 - Touch.insets(get_viewport()).w
	_line.offset_top = _line.offset_bottom
	add_child(UIKit.foot_shade(170.0))
	add_child(_line)
	horse.took_off.connect(func(_fence: Node3D, _how: StringName) -> void: _jumped += 1)


func _process(delta: float) -> void:
	_age += delta
	if is_instance_valid(horse) and horse.coil > 0.8 and _jumped > 0:
		_gathered += delta
	if not is_instance_valid(horse) or _jumped >= 4 \
			or judge and judge.phase == RoundState.Phase.FINISHED:
		queue_free()
		return
	_line.text = _now()


func _now() -> String:
	var touch := Touch.in_use()
	var near := horse.eyes_on != null and horse.global_position.distance_to(horse.eyes_on.global_position) < NEAR_M
	if _jumped < 3 and near:
		if horse.coil < 0.35:
			return "Hold your right thumb" if touch else "Hold Space"
		return "Let go on the dark patch"
	if _jumped == 0:
		return "Drag to steer" if touch else "A and D to steer"
	return "Hold through the turn, let go to send her on" if _gathered < 1.0 else ""
