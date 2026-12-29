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
const AHEAD := UIKit.INK
const BEHIND := UIKit.FAULT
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

	add_child(UIKit.top_shade())
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 14 + Touch.insets(get_viewport()).y
	top.add_theme_constant_override("separation", -4)
	add_child(top)
	if quiet:
		_clock_only(top)
	else:
		_whole_board(top)

	# One pip for each obstacle: empty, cleared or faulted.
	var pips := HBoxContainer.new()
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 6)
	pips.visible = not quiet
	top.add_child(pips)
	for i in _fences:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(26, 5)
		pips.add_child(pip)
		_pips.append(pip)
		_paint(i + 1, Color(UIKit.INK, 0.28))

	_notice = UIKit.label("", 32, UIKit.CHALK, UIKit.TYPE_BOLD)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_top = 172
	_notice.modulate.a = 0
	add_child(_notice)

	_verdict = PanelContainer.new()
	_verdict.add_theme_stylebox_override("panel", UIKit.board(0.86))
	_verdict.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_verdict.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_verdict.offset_top = 190 + Touch.insets(get_viewport()).y
	_verdict.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_verdict.modulate.a = 0
	add_child(_verdict)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", -6)
	_verdict.add_child(lines)
	_word = UIKit.label("", 58, UIKit.CHALK, UIKit.HEAD)
	_detail = UIKit.label("", 28, UIKit.CHALK, UIKit.TYPE_BOLD)
	for node: Label in [_word, _detail]:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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


## Against the clock: the clock, and under it what stands. The rest shows when there is some.
func _clock_only(top: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	top.add_child(row)
	# Either side as wide as the other, so that the clock keeps still.
	_faults = _cell(row, "", "", 150)
	_faults.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_faults.add_theme_font_size_override("font_size", 40)
	_time = UIKit.label("0.00", 84, UIKit.CHALK, UIKit.HEAD)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.custom_minimum_size.x = 230
	row.add_child(_time)
	_gap = _cell(row, "", "", 150)
	_gap.add_theme_font_size_override("font_size", 40)
	for side: Label in [_faults, _gap]:
		side.get_parent().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fence = UIKit.label("", 1)
	_fence.visible = false
	add_child(_fence)
	if not to_beat.is_empty():
		var stands := UIKit.label(to_beat, 38, UIKit.INK, UIKit.TYPE_BOLD)
		stands.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top.add_child(stands)
		# Said in words as she goes in; the figure stays when the words have gone.
		stands.modulate.a = 0.0
		var come := create_tween()
		come.tween_interval(4.0)
		come.tween_property(stands, "modulate:a", 1.0, 0.4)


func _whole_board(top: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	top.add_child(row)
	_time = _cell(row, "Time", "0.00", 130)
	_cell(row, "Allowed", str(_allowed), 70).add_theme_color_override("font_color", UIKit.PENCIL)
	if _leader > 0.0:
		_cell(row, "To beat", UIKit.clock(_leader), 110)
	_faults = _cell(row, "Faults", "0", 80)
	_fence = _cell(row, "Next fence", "1", 120)


func flash(text: String, for_s := 1.8) -> void:
	_notice.text = text
	_notice.modulate.a = 1.0
	_clear_of_verdict()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(for_s)
	_tween.tween_property(_notice, "modulate:a", 0.0, 0.6)


## The rider is on the floor. Nothing else is worth reading then.
func off(back_on: String) -> void:
	_notice.modulate.a = 0.0
	_shout("You're off", back_on, BEHIND, UIKit.CHALK, 4.0)


## The passing line sits under the big word while that is up, not behind it.
func _clear_of_verdict() -> void:
	var top := 118.0
	if _verdict.modulate.a > 0.0:
		top = _verdict.offset_top + _verdict.get_combined_minimum_size().y + 6.0
	_notice.offset_bottom += top - _notice.offset_top
	_notice.offset_top = top


## The big word after a fence, with a smaller line under it.
func _shout(word: String, detail: String, colour: Color, detail_colour := UIKit.CHALK, for_s := 1.1) -> void:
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
	_pop.tween_interval(for_s)
	_pop.tween_property(_verdict, "modulate:a", 0.0, 0.35)


func _on_time(seconds: float) -> void:
	_time.text = UIKit.clock(seconds)
	_time.add_theme_color_override("font_color", UIKit.FAULT if seconds > _allowed else UIKit.CHALK)


func _on_faults(total: int) -> void:
	_faults.text = ("%d" % total if total else "") if quiet else str(total)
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
			_show_gap()
	else:
		_streak += 1
		_paint(_last_number, UIKit.INK)
		# The stand joins in for a run of clear fences, and at the last one.
		if _streak == 3:
			get_tree().call_group("arena_life", "excite", 0.35)
		if _last_number == _fences and _shown_faults == 0:
			get_tree().call_group("arena_life", "excite", 0.6)
		# The jump-off says nothing here: the mark, the gap and the crowd do.
		if quiet:
			if checks.has(_last_number) and _state and _gap:
				_show_gap()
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
		_shout(word, detail, UIKit.CHALK, colour)
		# The bell climbs with the run of clear fences.
		var pitch := 659.25 * pow(2.0, mini(_streak - 1, 8) / 12.0)
		Chime.play(self, [pitch, pitch * 1.5] if quality == "perfect" else [pitch])


## White when you are up on them, red when you are down.
func _show_gap() -> void:
	var gap: float = _state.time - checks[_last_number]
	_gap.text = "%+.1f" % gap
	_gap.add_theme_color_override("font_color", UIKit.INK if gap <= 0.0 else UIKit.FAULT)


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
	_pips[number - 1].add_theme_stylebox_override("panel", box)


func _cell(row: HBoxContainer, title: String, value: String, width: float) -> Label:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", -4)
	cell.custom_minimum_size.x = width
	if title:
		cell.add_child(UIKit.caption(title))
	var number := UIKit.label(value, 42, UIKit.CHALK, UIKit.HEAD)
	cell.add_child(number)
	row.add_child(cell)
	return number
