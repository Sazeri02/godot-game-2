## The start list: five riders in the order they go. Before the bell it says
## what stands and who is still to come; afterwards the rest of the class ride,
## and are written in as their rounds happen. "Again" never has to wait for them.
extends Control

signal go_pressed
signal menu_pressed

const Jumpoff := preload("res://ui/jumpoff.gd")
const Catch := preload("res://ui/catch_ride.gd")
const RidingHelp := preload("res://ui/riding_help.gd")
const Stamp := preload("res://ui/stamp.gd")
const Touch := preload("res://ui/touch.gd")
const PLACES := ["", "First", "Second", "Third", "Fourth", "Fifth", "Sixth"]
## Between two pieces of news from the ring.
const BEAT_S := 0.85

## The class as Jumpoff.draw() made it.
var order: Array = []
## Empty before the round; the judge's result afterwards.
var result: Dictionary = {}
## Your best before this round, to say whether it was beaten.
var legs_before: Array = []
var best_before := 0.0
## What the owner of a borrowed horse says at the gate.
var owner_says := ""
var _controls: Label
var _head: Label
var _line: Label
## Where the time went, against whoever leads.
var _lost: Label
var _stamped: VBoxContainer
var _rows: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel())
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	sheet.offset_left = 48 + Touch.insets(get_viewport()).x
	sheet.offset_right = sheet.offset_left
	add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	sheet.add_child(column)

	var after := not result.is_empty()
	_head = UIKit.label("Jump-off", 64, UIKit.INK, UIKit.HEAD)
	column.add_child(_head)
	_line = UIKit.label("", 24)
	column.add_child(_line)
	_stamped = VBoxContainer.new()
	column.add_child(_stamped)
	column.add_child(UIKit.rule())
	var you := Jumpoff.place_of_you(order)
	for i in order.size():
		if i == you + 1 and not after:
			column.add_child(UIKit.label("After you, with their last five", 20, UIKit.PENCIL))
		column.add_child(_row(i, i <= you if after else i < you))
	column.add_child(UIKit.rule())

	if after:
		_lost = UIKit.label("", 24, UIKit.BIRO, UIKit.HAND)
		column.add_child(_lost)
		if owner_says:
			column.add_child(UIKit.label("%s: %s" % [Catch.about().from.get_slice(",", 0), owner_says], 23, UIKit.INK, UIKit.TYPE_BOLD))
		_write_you(you)
		_say(you)
	else:
		var level := "Class %d of %d" % [Jumpoff.level() + 1, Jumpoff.CLASSES.size()]
		_line.text = level + (", %d won running" % Jumpoff.run() if Jumpoff.run() > 1 else "")
		if Catch.id:
			_line.text = "On %s, for %s" % [Catch.about().name, Catch.about().from.get_slice(",", 0)]
		if Jumpoff.best() > 0.0:
			column.add_child(UIKit.label("Your best clear: %s" % UIKit.clock(Jumpoff.best()), 24, UIKit.BIRO, UIKit.HAND))
			column.add_child(UIKit.label("From 4 to 5 there's room between the wall and the first.", 24, UIKit.BIRO, UIKit.HAND))
		if (HorseController as Script).get_script_property_list().any(
				func(p: Dictionary) -> bool: return p.name == "hot"):
			_controls = UIKit.label(_how(), 22, UIKit.PENCIL)
			column.add_child(_controls)

	var go := UIKit.button("Again" if after else "Go in", true)
	go.custom_minimum_size = Vector2(440, 72)
	go.pressed.connect(go_pressed.emit)
	column.add_child(go)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	column.add_child(foot)
	# Room for one more thing to do after a round.
	var extra := VBoxContainer.new()
	extra.name = "Extra"
	extra.visible = false
	extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra.size_flags_stretch_ratio = 2.0
	extra.child_entered_tree.connect(func(_node: Node) -> void: extra.visible = true)
	foot.add_child(extra)
	var menu := UIKit.button("Menu")
	menu.custom_minimum_size.x = 160
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.pressed.connect(menu_pressed.emit)
	foot.add_child(menu)
	go.grab_focus.call_deferred()
	if after:
		_ride_the_rest(you)


## The first touch may come after the card is up.
func _process(_delta: float) -> void:
	if _controls:
		_controls.text = _how()


func _how() -> String:
	if Catch.id:
		# How much leg is for the rider to have found out.
		return "Thumb up is your leg, down sits up. Tap Jump." if Touch.in_use() \
			else "W is your leg, S sits up. A and D steer, Space to jump."
	if not RidingHelp.easier():
		if Touch.in_use():
			return "Thumb up is your leg. Short nudges, don't hold it.\nDown sits her up, then let go. Tap Jump to jump."
		return "W is your leg. Tap it, don't hold it. S sits her up, then let go.\nA and D steer, Space to jump."
	if Touch.in_use():
		return "Thumb up to go, down to sit up. Tap Jump."
	return "W to go, S to sit up, A and D to steer, Space to jump."


func _row(index: int, gone: bool) -> HBoxContainer:
	var entry: Dictionary = order[index]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var widths := [30, 210, 200, 54, 90]
	var cells := [str(index + 1), entry.name, entry.horse, "", ""]
	var labels: Array[Label] = []
	for i in cells.size():
		var written := i >= 3
		var cell := UIKit.label(cells[i], 25, UIKit.BIRO if written else UIKit.INK,
			UIKit.HAND if written else (UIKit.TYPE_BOLD if entry.has("you") else UIKit.TYPE))
		cell.custom_minimum_size.x = widths[i]
		row.add_child(cell)
		labels.append(cell)
	_rows.append(labels)
	if entry.has("you"):
		return row
	if gone:
		_write(index)
	elif result.is_empty() and entry.has("form"):
		# Across both columns: faults in each of the last rounds.
		labels[3].add_theme_color_override("font_color", UIKit.PENCIL)
		labels[3].custom_minimum_size.x = widths[3] + widths[4] + 14
		labels[3].text = "  ".join(entry.form.map(func(f: int) -> String: return "E" if f < 0 else str(f)))
		labels[4].visible = false
	return row


func _write(index: int) -> void:
	_put(index, order[index])


func _write_you(index: int) -> void:
	_put(index, result)


func _put(index: int, entry: Dictionary) -> void:
	var out := Jumpoff.is_out(entry)
	_rows[index][3].text = "Elim." if out else str(entry.faults)
	_rows[index][4].text = "" if out else UIKit.clock(entry.time)
	_rows[index][4].add_theme_color_override("font_color", UIKit.BIRO)


## Everyone who has gone, once the first `gone` rounds after yours are in.
func _in(up_to: int) -> Array:
	return order.slice(0, up_to + 1).filter(func(e: Dictionary) -> bool: return not e.has("you"))


## The headline as it stands with the riders up to `up_to` home.
func _say(up_to: int) -> void:
	var left := order.size() - 1 - up_to
	var out := Jumpoff.is_out(result)
	var place := Jumpoff.place(result, _in(up_to))
	if out:
		_head.text = "Eliminated"
	elif place > 1:
		_head.text = PLACES[place]
	else:
		_head.text = "You lead" if left > 0 else "You win"
	var said := ""
	if not out:
		said = Jumpoff.score(result)
		said = said.left(1).to_upper() + said.substr(1)
		if result.faults == 0 and best_before > 0.0 and result.time < best_before:
			said += ", your best yet"
	var lead := Jumpoff.leader(_in(up_to))
	_lost.text = Jumpoff.where_lost(result, lead, legs_before) if Jumpoff.visiting().is_empty() \
		else Jumpoff.against_guest(result)
	_lost.visible = not _lost.text.is_empty()
	if left > 0:
		said += (". " if not said.is_empty() else "") + "%d to go" % left
	elif place > 1 or out:
		if not lead.is_empty():
			said += (". " if not said.is_empty() else "") + "%s wins, %s" % [lead.name, Jumpoff.score(lead)]
	elif Jumpoff.run() > 1:
		said += ". %d won running" % Jumpoff.run()
	_line.text = said


## The rest of the class, one after the other: the gap to the lead at two
## fences with any rails so far, then the round.
func _ride_the_rest(you: int) -> void:
	for i in range(you + 1, order.size()):
		var entry: Dictionary = order[i]
		var mine := result.duplicate()
		var lead := Jumpoff.leader(_in(i - 1) + [mine])
		if not lead.is_empty() and lead.has("splits"):
			for at: int in Jumpoff.check_elements():
				await _beat()
				if entry.splits.size() <= at or lead.splits.size() <= at:
					break
				var down: int = 4 * entry.trouble.filter(func(t: int) -> bool: return t <= at).size()
				_rows[i][3].text = str(down)
				_rows[i][4].text = "%+.1f" % (entry.splits[at] - lead.splits[at])
				_rows[i][4].add_theme_color_override("font_color", UIKit.PENCIL)
		await _beat()
		_write(i)
		if not lead.is_empty() and Jumpoff.beat(entry, lead):
			get_tree().call_group("arena_life", "excite", 0.6)
		_say(i)
	if Jumpoff.place(result, _in(order.size() - 1)) == 1 and not Jumpoff.is_out(result):
		_stamped.add_child(Stamp.make("First"))
		if you < order.size() - 1:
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
