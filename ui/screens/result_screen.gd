extends Control

signal retry_pressed
signal title_pressed

var _result: Dictionary


func setup(result: Dictionary) -> void:
	_result = result


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(UIKit.NAVY, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel(0.96))
	card.custom_minimum_size.x = 500
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)

	var out: bool = _result.get("eliminated", false)
	column.add_child(UIKit.caption("Result"))
	var headline := "Eliminated" if out else ("Clear round" if _result.faults == 0 else "%d faults" % _result.faults)
	column.add_child(UIKit.label(headline, 62, UIKit.IVORY, UIKit.SERIF))
	column.add_child(UIKit.rule(120))
	if out:
		column.add_child(UIKit.label(_result.get("reason", ""), 22, UIKit.MUTED))
	else:
		_line(column, "Time", UIKit.clock(_result.time) + " s")
		for entry in [["time_allowed", "Time allowed", "%d s"], ["jumping_faults", "Jumping faults", "%d"], ["time_faults", "Time faults", "%d"]]:
			if _result.has(entry[0]):
				_line(column, entry[1], entry[2] % _result[entry[0]])
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	column.add_child(gap)
	var again := UIKit.button("Ride again", true)
	again.pressed.connect(retry_pressed.emit)
	column.add_child(again)
	var back := UIKit.button("Main menu")
	back.pressed.connect(title_pressed.emit)
	column.add_child(back)
	again.grab_focus.call_deferred()


func _line(column: VBoxContainer, title: String, value: String) -> void:
	var row := HBoxContainer.new()
	var name_label := UIKit.label(title, 22, UIKit.MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(UIKit.label(value, 22, UIKit.IVORY, UIKit.SANS_BOLD))
	column.add_child(row)
