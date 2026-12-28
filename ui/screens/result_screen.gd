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
## FEI disobedience and time codes from RoundState.
const REASONS := {
	"refusals": "Second disobedience",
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
	shade.color = Color(UIKit.NAVY, 0.55)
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
	var headline := "Eliminated" if out else ("Clear round" if _result.faults == 0 else "%d penalties" % _result.faults)
	column.add_child(UIKit.label(headline, 62, UIKit.IVORY, UIKit.SERIF))
	column.add_child(UIKit.rule(120))
	if not tag.is_empty():
		column.add_child(UIKit.label(tag, 26, UIKit.BRASS, UIKit.SANS_BOLD))
	if not hook.is_empty():
		column.add_child(UIKit.label(hook, 20, UIKit.IVORY))
	if stars >= 0:
		var row := Stars.make(stars, 3, 18.0)
		column.add_child(row)
		_pop_in(row)
		if _result.get("jump_off", false):
			column.add_child(UIKit.label("Your stars for this class", 18, UIKit.MUTED))
	if out:
		column.add_child(UIKit.label(REASONS.get(_result.get("reason", ""), "Round over"), 22, UIKit.MUTED))
	else:
		_line(column, "Time", UIKit.clock(_result.time) + " s")
		for entry in [["time_allowed", "Time allowed", "%d s"], ["jumping_faults", "Jumping penalties", "%d"], ["time_faults", "Time penalties", "%d"]]:
			if _result.has(entry[0]):
				_line(column, entry[1], entry[2] % _result[entry[0]])
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	column.add_child(gap)
	var next: Button
	if has_jump_off:
		next = UIKit.button("Ride the jump-off", true)
		next.pressed.connect(jump_off_pressed.emit)
		column.add_child(next)
	elif has_next:
		next = UIKit.button("Next class", true)
		next.pressed.connect(next_pressed.emit)
		column.add_child(next)
	var again := UIKit.button("Ride again", next == null)
	again.pressed.connect(retry_pressed.emit)
	column.add_child(again)
	var back := UIKit.button(back_label if not back_label.is_empty() else ("Career" if stars >= 0 else "Main menu"))
	back.pressed.connect(title_pressed.emit)
	column.add_child(back)
	_replay = UIKit.button("Watch replay")
	_replay.pressed.connect(replay_pressed.emit)
	_replay.visible = false
	column.add_child(_replay)
	if not note.is_empty():
		var line := UIKit.label(note, 18, UIKit.BRASS)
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


func _build_leaderboard(cards: HBoxContainer) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel(0.96))
	card.custom_minimum_size.x = 460
	cards.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	card.add_child(column)
	column.add_child(UIKit.caption("Leaderboard"))
	for i in _standings.size():
		var entry: Dictionary = _standings[i]
		var colour := UIKit.BRASS if entry.you else UIKit.IVORY
		var row := HBoxContainer.new()
		var place := UIKit.label("–" if entry.eliminated else str(i + 1), 21, colour)
		place.custom_minimum_size.x = 40
		row.add_child(place)
		var rider := UIKit.label(entry.name, 21, colour)
		rider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(rider)
		var score := "EL" if entry.eliminated else "%d    %s" % [entry.faults, UIKit.clock(entry.time)]
		row.add_child(UIKit.label(score, 21, colour, UIKit.SANS_BOLD))
		column.add_child(row)


func _line(column: VBoxContainer, title: String, value: String) -> void:
	var row := HBoxContainer.new()
	var name_label := UIKit.label(title, 22, UIKit.MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(UIKit.label(value, 22, UIKit.IVORY, UIKit.SANS_BOLD))
	column.add_child(row)
