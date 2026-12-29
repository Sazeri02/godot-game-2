extends Control

signal retry_pressed
signal title_pressed
signal next_pressed
signal jump_off_pressed
signal replay_pressed

## Set for a career class.
var stars := -1
var has_next := false
## Where the last button leads, when it is not the career or the main menu.
var back_label := ""
var has_jump_off := false
## A line under the buttons: the nearest reward, or how the daily counts.
var note := ""
## The placing and any new best, over the headline.
var tag := ""
## How near a clear round or the next place was.
var hook := ""

var _replay: Button

const Stars := preload("res://ui/stars.gd")
const Stamp := preload("res://ui/stamp.gd")
const Touch := preload("res://ui/touch.gd")
## FEI disobedience and time codes from RoundState.
const REASONS := {
	"refusals": "Two stops",
	"wrong_course": "Wrong course",
	"time_limit": "Over the time limit",
	"start_time": "Did not start in time",
}

var _result: Dictionary
var _standings: Array = []


func setup(result: Dictionary, standings: Array) -> void:
	_result = result
	_standings = standings


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.4)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 24)
	centre.add_child(cards)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel(0.96))
	card.custom_minimum_size.x = 500
	cards.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)

	var out: bool = _result.get("eliminated", false)
	column.add_child(UIKit.caption("Jump-off" if _result.get("jump_off", false) else "Result"))
	var headline := "Eliminated" if out else ("Clear round" if _result.faults == 0 else "%d faults" % _result.faults)
	column.add_child(UIKit.label(headline, 62, UIKit.INK, UIKit.HEAD))
	if not out and _result.faults == 0:
		column.add_child(Stamp.make("Clear"))
	elif out:
		column.add_child(Stamp.make("Eliminated"))
	column.add_child(UIKit.rule(120))
	if not tag.is_empty():
		column.add_child(UIKit.label(tag, 26, UIKit.INK, UIKit.TYPE_BOLD))
	if not hook.is_empty():
		column.add_child(UIKit.label(hook, 20, UIKit.INK))
	if stars >= 0:
		var row := Stars.make(stars, 3, 18.0)
		column.add_child(row)
		_pop_in(row)
		if _result.get("jump_off", false):
			column.add_child(UIKit.label("Stars for this class", 18, UIKit.PENCIL))
	if out:
		column.add_child(UIKit.label(REASONS.get(_result.get("reason", ""), "Round over"), 22, UIKit.PENCIL))
	else:
		_line(column, "Time", UIKit.clock(_result.time) + " s")
		for entry in [["time_allowed", "Time allowed", "%d s"], ["jumping_faults", "Jumping faults", "%d"], ["time_faults", "Time faults", "%d"]]:
			if _result.has(entry[0]):
				_line(column, entry[1], entry[2] % _result[entry[0]])
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	column.add_child(gap)
	# Two abreast under a thumb, where a single file would run off the screen.
	var buttons := GridContainer.new()
	buttons.columns = 2 if Touch.active() else 1
	buttons.add_theme_constant_override("h_separation", 10)
	buttons.add_theme_constant_override("v_separation", 10)
	column.add_child(buttons)
	var next: Button
	if has_jump_off:
		next = UIKit.button("Ride the jump-off", true)
		next.pressed.connect(jump_off_pressed.emit)
		buttons.add_child(next)
	elif has_next:
		next = UIKit.button("Next class", true)
		next.pressed.connect(next_pressed.emit)
		buttons.add_child(next)
	var again := UIKit.button("Ride again", next == null)
	again.pressed.connect(retry_pressed.emit)
	buttons.add_child(again)
	var back := UIKit.button(back_label if not back_label.is_empty() else ("Shows" if stars >= 0 else "Main menu"))
	back.pressed.connect(title_pressed.emit)
	buttons.add_child(back)
	_replay = UIKit.button("Watch replay")
	_replay.pressed.connect(replay_pressed.emit)
	_replay.visible = false
	buttons.add_child(_replay)
	if not note.is_empty():
		var line := UIKit.label(note, 18, UIKit.INK)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(line)
	(next if next else again).grab_focus.call_deferred()
	if not _standings.is_empty():
		_build_leaderboard(cards)


func _pop_in(node: Control) -> void:
	node.pivot_offset = node.custom_minimum_size / 2.0
	node.scale = Vector2.ONE * 2.2
	node.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(0.25)
	tween.tween_property(node, "modulate:a", 1.0, 0.1)
	tween.parallel().tween_property(node, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The recording is finished a moment after the result.
func offer_replay() -> void:
	if _replay:
		_replay.visible = true


## The class start list: names printed, the scores written in as they came.
func _build_leaderboard(cards: HBoxContainer) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel())
	cards.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	column.add_child(UIKit.label("Results", 36, UIKit.INK, UIKit.HEAD))
	column.add_child(_entry_row(["Pl.", "Rider", "Horse", "Faults", "Time"], UIKit.TYPE_BOLD, UIKit.INK, 18))
	column.add_child(UIKit.rule())
	for i in _standings.size():
		var entry: Dictionary = _standings[i]
		var out: bool = entry.eliminated
		var row := _entry_row(["" if out else str(i + 1), entry.name, entry.get("horse", ""),
			"Elim." if out else str(entry.faults), "" if out else UIKit.clock(entry.time)],
			UIKit.TYPE, UIKit.INK, 20)
		for scored: Label in [row.get_child(3), row.get_child(4)]:
			scored.add_theme_font_override("font", UIKit.HAND)
			scored.add_theme_color_override("font_color", UIKit.BIRO)
		if entry.you:
			# Run over with a highlighter, as you would your own name.
			var mark := PanelContainer.new()
			var ink := StyleBoxFlat.new()
			ink.bg_color = Color(UIKit.YELLOW, 0.55)
			mark.add_theme_stylebox_override("panel", ink)
			mark.add_child(row)
			column.add_child(mark)
		else:
			column.add_child(row)
		column.add_child(UIKit.rule(0, Color(UIKit.INK, 0.18)))


func _entry_row(cells: Array, font: Font, colour: Color, size: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var widths := [34, 170, 160, 58, 70]
	for i in cells.size():
		var cell := UIKit.label(cells[i], size, colour, font)
		cell.custom_minimum_size.x = widths[i]
		cell.clip_text = true
		if i >= 3:
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(cell)
	return row


func _line(column: VBoxContainer, title: String, value: String) -> void:
	var row := HBoxContainer.new()
	var name_label := UIKit.label(title, 22, UIKit.PENCIL)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(UIKit.label(value, 22, UIKit.INK, UIKit.TYPE_BOLD))
	column.add_child(row)
