extends Control

const Touch := preload("res://ui/touch.gd")
const Chime := preload("res://ui/chime.gd")

## Gameplay's RoundState. Null until there is a horse to ride.
var _state: Node
const REASONS := {"circle": "crossed your track", "run_out": "ran out", "angle": "too crooked",
	"line": "off your line", "pace": "too slow", "balance": "unbalanced", "distance": "bad distance",
	"doubt": "wasn't sure"}
## What brought the rail down, where the horse knows.
const RAILS := {"long": "Took off too far away", "deep": "Got too close", "flat": "Too fast and flat",
	"dull": "No leg on", "hand": "Still holding her", "turning": "Still turning", "early": "Asked too soon"}
const WORDS := {"perfect": "Perfect", "good": "Good", "long": "A little long", "deep": "A little deep"}
# Brighter than the menu colours: these are read at a glance over sky and trees.
const AHEAD := Color(0.52, 1.0, 0.6)
const BEHIND := Color(1.0, 0.62, 0.52)
const GOLD := Color(1.0, 0.85, 0.45)
var _allowed := 0
var _fences := 0
## The time to beat, and how far along the track each obstacle stands (0 to 1).
var _leader := 0.0
## Obstacle number to the time to beat there. Where set, the gap stands beside
## the clock at those fences.
var checks := {}
## Clear jumps pass without a word or a chime.
var quiet := false
## What stands against you, where it is more than a time.
var to_beat := ""
var _gap: Label
var _marks: Array[float] = []
var _time: Label
var _faults: Label
var _fence: Label
var _notice: Label
var _verdict: PanelContainer
var _word: Label
var _detail: Label
var _pips: Array[Panel] = []
var _streak := 0
var _last_number := 0
var _shown_faults := 0
## Fence numbers with a rail on the floor: their marks stay red.
var _down := {}
var _tween: Tween
var _pop: Tween


func setup(state: Node, time_allowed_s: float, fences: int, leader := 0.0, marks: Array[float] = []) -> void:
	_state = state
	_allowed = ceili(time_allowed_s)
	_fences = fences
	_leader = leader
	_marks = marks


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 24 + Touch.insets(get_viewport()).y
	top.add_theme_constant_override("separation", 8)
	add_child(top)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UIKit.board())
	top.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	bar.add_child(row)
	_time = _cell(row, "Time", "0.00", 130)
	if not checks.is_empty():
		var cell := _time.get_parent()
		var beside := HBoxContainer.new()
		beside.add_theme_constant_override("separation", 10)
		cell.add_child(beside)
		_time.reparent(beside)
		_time.custom_minimum_size.x = 110
		_gap = UIKit.label("", 30, UIKit.CHALK, UIKit.HEAD)
		_gap.custom_minimum_size.x = 60
		beside.add_child(_gap)
	if not quiet:
		_cell(row, "Allowed", str(_allowed), 70).add_theme_color_override("font_color", Color(UIKit.CHALK, 0.65))
	if _leader > 0.0 or not to_beat.is_empty():
		_cell(row, "To beat", to_beat if not to_beat.is_empty() else UIKit.clock(_leader), 110).add_theme_color_override("font_color", UIKit.YELLOW)
	_faults = _cell(row, "Faults", "0", 80)
	_fence = _cell(row, "Next fence", "1", 100)
	# The jump-off is the clock and the time to beat, until there is a fault to show.
	if quiet:
		_faults.get_parent().visible = false
		_fence.get_parent().visible = false

	# One pip for each obstacle: empty, cleared or faulted.
	var pips := HBoxContainer.new()
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 6)
	pips.visible = not quiet
	top.add_child(pips)
	for i in _fences:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(26, 8)
		pips.add_child(pip)
		_pips.append(pip)
		_paint(i + 1, Color(UIKit.INK, 0.6))

	_notice = UIKit.label("", 40, UIKit.CHALK, UIKit.HEAD)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_top = 160
	_outline(_notice)
	_notice.modulate.a = 0
	add_child(_notice)

	# The verdict sits on its own dark plate, sized to its words.
	_verdict = PanelContainer.new()
	_verdict.add_theme_stylebox_override("panel", UIKit.board(0.86))
	_verdict.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_verdict.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_verdict.offset_top = 150 + Touch.insets(get_viewport()).y
	_verdict.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_verdict.modulate.a = 0
	add_child(_verdict)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", -6)
	_verdict.add_child(lines)
	_word = UIKit.label("", 64, UIKit.CHALK, UIKit.HEAD)
	_detail = UIKit.label("", 30, UIKit.CHALK, UIKit.HEAD)
	for node: Label in [_word, _detail]:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_outline(node)
		lines.add_child(node)

	if not _state:
		return
	_state.time_changed.connect(_on_time)
	_state.faults_changed.connect(_on_faults)
	_state.next_fence_changed.connect(_on_next_fence)
	if _state.has_signal("jump_result"):
		_state.jump_result.connect(_on_jump)
	if _state.has_signal("fence_down"):
		_state.fence_down.connect(_on_fence_down)
	if _state.has_signal("rebuild_started"):
		_state.rebuild_started.connect(func(_f: Node3D) -> void: flash("Clock stopped while the fence is rebuilt"))
		_state.rebuild_finished.connect(func(_f: Node3D) -> void: flash("6 seconds added"))
	if _state.has_signal("round_started"):
		_state.round_started.connect(func() -> void:
			# The jump-off is still telling you who leads.
			if not quiet:
				flash("Go")
			Chime.play(self, [783.99, 1046.5]))
	flash("The bell")


func flash(text: String, for_s := 1.8) -> void:
	_notice.text = text
	_notice.modulate.a = 1.0
	_clear_of_verdict()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(for_s)
	_tween.tween_property(_notice, "modulate:a", 0.0, 0.6)


## The passing line sits under the big word while that is up, not behind it.
func _clear_of_verdict() -> void:
	var top := 160.0
	if _verdict.modulate.a > 0.0:
		top = _verdict.offset_top + _verdict.get_combined_minimum_size().y + 6.0
	_notice.offset_bottom += top - _notice.offset_top
	_notice.offset_top = top


## The big word after a fence, with a smaller line under it.
func _shout(word: String, detail: String, colour: Color, detail_colour := UIKit.CHALK) -> void:
	_word.text = word
	_word.add_theme_color_override("font_color", colour)
	_detail.text = detail
	_detail.add_theme_color_override("font_color", detail_colour)
	_detail.visible = not detail.is_empty()
	_verdict.reset_size()
	_verdict.pivot_offset = _verdict.get_combined_minimum_size() / 2.0
	_verdict.scale = Vector2.ONE * 1.35
	_verdict.modulate.a = 1.0
	_clear_of_verdict()
	if _pop:
		_pop.kill()
	_pop = create_tween()
	_pop.tween_property(_verdict, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_interval(1.1)
	_pop.tween_property(_verdict, "modulate:a", 0.0, 0.35)


func _on_time(seconds: float) -> void:
	_time.text = UIKit.clock(seconds)
	_time.add_theme_color_override("font_color", UIKit.FAULT if seconds > _allowed else UIKit.CHALK)


func _on_faults(total: int) -> void:
	_faults.text = str(total)
	_faults.get_parent().visible = total > 0 or not quiet
	_faults.add_theme_color_override("font_color", UIKit.FAULT if total > 0 else UIKit.CHALK)
	if total > _shown_faults:
		_streak = 0
		Chime.play(self, [220.0, 164.81])
	_shown_faults = total


func _on_next_fence(number: int) -> void:
	_fence.text = str(number) if number > 0 and number <= _fences else "Finish"
	if number == 0 and _fences > 0 and not quiet:
		flash("Gallop for the finish")


func _on_jump(result: Dictionary) -> void:
	var quality: String = result.get("quality", "")
	_last_number = int(result.get("number", 0))
	if quality == "refused":
		var why: String = REASONS.get(String(result.get("reason", "")), "")
		why = why.left(1).to_upper() + why.substr(1)
		_streak = 0
		_paint(_last_number, UIKit.FAULT)
		_shout("Refusal", _and_again(why), BEHIND)
	elif result.get("rail_down", false) or _down.has(_last_number):
		# Already called by _on_fence_down; only the gap is still to give.
		if checks.has(_last_number) and _state and _gap:
			_gap.text = "%+.1f" % (_state.time - checks[_last_number])
	else:
		_streak += 1
		_paint(_last_number, UIKit.YELLOW)
		# The stand joins in for a run of clear fences, and at the last one.
		if _streak == 3:
			get_tree().call_group("arena_life", "excite", 0.35)
		if _last_number == _fences and _shown_faults == 0:
			get_tree().call_group("arena_life", "excite", 0.6)
		# The jump-off says nothing here: the mark, the gap and the crowd do.
		if quiet:
			if checks.has(_last_number) and _state and _gap:
				_gap.text = "%+.1f" % (_state.time - checks[_last_number])
			return
		var split := _split(_last_number)
		var detail := "%d in a row" % _streak if _streak > 1 else ""
		var colour := UIKit.CHALK
		if not is_nan(split):
			detail += "%s%s %.2f s" % [", " if not detail.is_empty() else "",
				"Ahead by" if split <= 0.0 else "Behind by", absf(split)]
			colour = AHEAD if split <= 0.0 else BEHIND
		# Clearing it without being asked is luck, and says so.
		var word: String = WORDS.get(quality, "Clear")
		if not result.get("asked", true):
			word = "She went on her own"
		_shout(word, detail, GOLD if quality == "perfect" else UIKit.CHALK, colour)
		# The bell climbs with the run of clear fences.
		var pitch := 659.25 * pow(2.0, mini(_streak - 1, 8) / 12.0)
		Chime.play(self, [pitch, pitch * 1.5] if quality == "perfect" else [pitch])


func _on_fence_down(number: int) -> void:
	_down[number] = true
	_streak = 0
	_paint(number, UIKit.FAULT)
	_shout("Fence down", _and_again(RAILS.get(String(_state.why_down(number)), "")), BEHIND)


## `said`, with the key to start over where there is a keyboard to press it on.
func _and_again(said: String) -> String:
	if Touch.in_use():
		return said
	return said + (". " if not said.is_empty() else "") + "R to start again"


## Seconds behind the time to beat (negative is ahead) at obstacle `number`.
func _split(number: int) -> float:
	if _leader <= 0.0 or number < 1 or number > _marks.size() or not _state or _state.time <= 0.0:
		return NAN
	return _state.time - _leader * _marks[number - 1]


func _paint(number: int, colour: Color) -> void:
	if number < 1 or number > _pips.size():
		return
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.border_color = Color(UIKit.CHALK, 0.7)
	box.set_border_width_all(1)
	_pips[number - 1].add_theme_stylebox_override("panel", box)


func _outline(node: Label) -> void:
	node.add_theme_color_override("font_outline_color", Color(UIKit.INK, 0.9))
	node.add_theme_constant_override("outline_size", 12)


func _cell(row: HBoxContainer, title: String, value: String, width: float) -> Label:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", -4)
	cell.custom_minimum_size.x = width
	cell.add_child(UIKit.caption(title, Color(UIKit.CHALK, 0.8)))
	# Barlow's default figures are proportional; fix the cell width instead.
	var number := UIKit.label(value, 46, UIKit.CHALK, UIKit.HEAD)
	cell.add_child(number)
	row.add_child(cell)
	return number
