## A round ends as a photograph: the best jump of it, or the one that went wrong, with
## the time across the bottom. Whoever is still to go rides meanwhile, and the
## standings change as they come home. "Again" never waits for them.
extends Control

signal go_pressed
signal menu_pressed

const Jumpoff := preload("res://ui/jumpoff.gd")
const Catch := preload("res://ui/catch_ride.gd")
const Touch := preload("res://ui/touch.gd")
const PLACES := ["", "First", "Second", "Third", "Fourth", "Fifth", "Sixth"]
const OUT := {"refusals": "Two stops", "wrong_course": "Wrong course", "time_limit": "Too slow", "start_time": "Never started", "fall": "Off"}
## Between two pieces of news from the ring.
const BEAT_S := 0.85

## The class as Jumpoff.draw() made it.
var order: Array = []
var result: Dictionary = {}
## Null when nothing was jumped: then the ring itself is the picture.
var picture: Image
## Your best before this round, to say whether it was beaten.
var legs_before: Array = []
var best_before := 0.0
## What the owner of a borrowed horse says at the gate.
var owner_says := ""
var _line: Label
## Where the time went, against whoever leads.
var _lost: Label
var _table: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if picture:
		var print_ := TextureRect.new()
		print_.texture = ImageTexture.create_from_image(picture)
		print_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		print_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		print_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		print_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(print_)
	add_child(UIKit.foot_shade())
	var inset := Touch.insets(get_viewport())
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sheet.offset_left = 56 + inset.x
	sheet.offset_right = sheet.offset_left
	sheet.offset_bottom = -40 - inset.w
	sheet.offset_top = sheet.offset_bottom
	add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	sheet.add_child(column)

	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 0)
	column.add_child(_table)
	column.add_child(UIKit.rule())
	column.add_child(_score())
	_line = UIKit.label("", 30, UIKit.INK, UIKit.TYPE_BOLD)
	column.add_child(_line)
	_lost = UIKit.label("", 23, UIKit.PENCIL)
	column.add_child(_lost)
	if owner_says:
		column.add_child(UIKit.label("%s: %s" % [Catch.about().from.get_slice(",", 0), owner_says], 23))
	column.add_child(UIKit.rule())

	var foot := HBoxContainer.new()
	column.add_child(foot)
	var go := UIKit.button("Again", true)
	go.pressed.connect(go_pressed.emit)
	foot.add_child(go)
	# Room for one more thing to do after a round.
	var extra := HBoxContainer.new()
	extra.name = "Extra"
	foot.add_child(extra)
	var menu := UIKit.button("Leave")
	menu.pressed.connect(menu_pressed.emit)
	foot.add_child(menu)
	for node: Control in [extra, menu]:
		node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go.grab_focus.call_deferred()
	var you := Jumpoff.place_of_you(order)
	_say(you)
	_ride_the_rest(you)


## The clock as large as it goes, and what was added to it in red.
func _score() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	if Jumpoff.is_out(result):
		row.add_child(UIKit.label(OUT.get(str(result.get("reason", "")), "Eliminated"), 104, UIKit.INK, UIKit.HEAD))
		return row
	row.add_child(UIKit.label(UIKit.clock(result.time), 120, UIKit.INK, UIKit.HEAD))
	var said := UIKit.label("Clear" if result.faults == 0 else "%d faults" % result.faults, 46,
		UIKit.INK if result.faults == 0 else UIKit.FAULT, UIKit.HEAD)
	said.size_flags_vertical = Control.SIZE_SHRINK_END
	# On the same foot as the clock.
	said.custom_minimum_size.y = 108
	row.add_child(said)
	return row


## Everyone who has gone, once the riders up to `up_to` are in.
func _in(up_to: int) -> Array:
	return order.slice(0, up_to + 1).filter(func(e: Dictionary) -> bool: return not e.has("you"))


## The standings and the line under the clock, with the riders up to `up_to` home.
func _say(up_to: int, riding := "") -> void:
	var left := order.size() - 1 - up_to
	var out := Jumpoff.is_out(result)
	var others := _in(up_to)
	var place := Jumpoff.place(result, others)
	var lead := Jumpoff.leader(others)
	var said := ""
	if out:
		said = "%s wins, %s" % [lead.name, Jumpoff.score(lead)] if left == 0 and not lead.is_empty() else ""
	elif place > 1:
		said = PLACES[place]
		if left == 0:
			said += ". %s wins" % lead.name
	else:
		said = "You lead" if left > 0 else "You win"
		if left == 0 and Jumpoff.run() > 1:
			said += ", %d running" % Jumpoff.run()
	if not out and result.faults == 0 and best_before > 0.0 and result.time < best_before:
		said += ". Your best yet"
	if riding:
		said += (". " if said else "") + riding
	elif left > 0:
		said += (". " if said else "") + "%d to go" % left
	_line.text = said
	_lost.text = Jumpoff.where_lost(result, lead, legs_before) if Jumpoff.visiting().is_empty() \
		else Jumpoff.against_guest(result)
	_lost.visible = not _lost.text.is_empty()
	_stand(others)


func _stand(others: Array) -> void:
	for child in _table.get_children():
		_table.remove_child(child)
		child.queue_free()
	var mine := result.duplicate()
	mine.you = true
	mine.name = "You"
	var all := others + [mine]
	all.sort_custom(Jumpoff.beat)
	for i in all.size():
		var entry: Dictionary = all[i]
		var out := Jumpoff.is_out(entry)
		var you: bool = entry.has("you")
		var row := HBoxContainer.new()
		var cells := ["" if out else str(i + 1), entry.name, "out" if out else "clear" if entry.faults == 0 else str(entry.faults),
			"" if out else UIKit.clock(entry.time)]
		var widths := [30, 230, 70, 90]
		for c in cells.size():
			var cell := UIKit.label(cells[c], 23, UIKit.INK if you else UIKit.PENCIL, UIKit.HEAD if you else UIKit.TYPE)
			cell.custom_minimum_size.x = widths[c]
			if c >= 2:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(cell)
		_table.add_child(row)


## The rest of the class, one after the other: the gap to the lead at two
## fences with any rails so far, then the round.
func _ride_the_rest(you: int) -> void:
	for i in range(you + 1, order.size()):
		var entry: Dictionary = order[i]
		var who: String = entry.name.get_slice(" ", 0)
		var lead := Jumpoff.leader(_in(i - 1) + [result])
		await _beat()
		_say(i - 1, "%s is in the ring" % who)
		if not lead.is_empty() and lead.has("splits"):
			for at: int in Jumpoff.check_elements():
				await _beat()
				if entry.splits.size() <= at or lead.splits.size() <= at:
					break
				var gap: float = entry.splits[at] - lead.splits[at]
				var down: int = entry.trouble.filter(func(t: int) -> bool: return t <= at).size()
				_say(i - 1, "%s has one down" % who if down == 1 else "%s has %d down" % [who, down] if down
					else "%s is %.1f %s" % [who, absf(gap), "up" if gap < 0.0 else "behind"])
		await _beat()
		if not lead.is_empty() and Jumpoff.beat(entry, lead):
			get_tree().call_group("arena_life", "excite", 0.6)
		_say(i)
	if you < order.size() - 1 and Jumpoff.place(result, _in(order.size() - 1)) == 1 and not Jumpoff.is_out(result):
		get_tree().call_group("arena_life", "excite", 1.0)


func _beat() -> void:
	# On a tween of this card, so that leaving the card stops the class.
	var wait := create_tween()
	wait.tween_interval(BEAT_S)
	await wait.finished


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		menu_pressed.emit()
