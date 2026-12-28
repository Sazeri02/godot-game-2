extends Control

## Gameplay's RoundState. Null until there is a horse to ride.
var _state: Node
var _allowed := 0
var _fences := 0
var _time: Label
var _faults: Label
var _fence: Label
var _notice: Label
var _tween: Tween


func setup(state: Node, time_allowed_s: float, fences: int) -> void:
	_state = state
	_allowed = ceili(time_allowed_s)
	_fences = fences


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UIKit.panel())
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -28
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 44)
	bar.add_child(row)
	_time = _cell(row, "Time", "0.00", 170)
	_faults = _cell(row, "Faults", "0", 80)
	_fence = _cell(row, "Next fence", "1", 110)

	var allowed := UIKit.label("TIME ALLOWED  %d" % _allowed, 17, UIKit.IVORY, UIKit.SANS_BOLD, 2)
	allowed.position = Vector2(32, 26)
	allowed.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	add_child(allowed)

	_notice = UIKit.label("", 46, UIKit.IVORY, UIKit.SERIF)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_top = 90
	_notice.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_notice.modulate.a = 0
	add_child(_notice)

	if not _state:
		return
	_state.time_changed.connect(_on_time)
	_state.faults_changed.connect(_on_faults)
	_state.next_fence_changed.connect(_on_next_fence)
	if _state.has_signal("jump_result"):
		_state.jump_result.connect(_on_jump)
	flash("Ride through the start")


func flash(text: String) -> void:
	_notice.text = text
	_notice.modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(1.8)
	_tween.tween_property(_notice, "modulate:a", 0.0, 0.6)


func _on_time(seconds: float) -> void:
	_time.text = UIKit.clock(seconds)
	_time.add_theme_color_override("font_color", UIKit.FAULT if seconds > _allowed else UIKit.IVORY)


func _on_faults(total: int) -> void:
	_faults.text = str(total)
	_faults.add_theme_color_override("font_color", UIKit.FAULT if total > 0 else UIKit.IVORY)


func _on_next_fence(number: int) -> void:
	_fence.text = str(number) if number <= _fences else "Finish"


func _on_jump(result: Dictionary) -> void:
	var quality: String = result.get("quality", "")
	if quality == "refused":
		flash("Refusal")
	elif result.get("rail_down", false):
		flash("Fence down")
	else:
		var words := {"perfect": "Perfect", "good": "Good", "long": "A little long", "deep": "A little deep"}
		flash(words.get(quality, ""))


func _cell(row: HBoxContainer, title: String, value: String, width: float) -> Label:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", -4)
	cell.custom_minimum_size.x = width
	cell.add_child(UIKit.caption(title))
	# Barlow's default figures are proportional; fix the cell width instead.
	var number := UIKit.label(value, 46, UIKit.IVORY, UIKit.SANS_BOLD)
	cell.add_child(number)
	row.add_child(cell)
	return number
