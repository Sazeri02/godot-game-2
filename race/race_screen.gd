extends CanvasLayer
## The race from flag to church: what is written on the picture, and what happens in which order.

signal leave_pressed

const Touch := preload("res://ui/touch.gd")
const Pads := preload("res://race/race_pads.gd")
const SAVE := "user://race.cfg"
const ORDINAL: Array[String] = ["", "1st", "2nd", "3rd", "4th", "5th", "Last"]
const COUNT: Array[String] = ["three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
const NAMED := {&"brush": "hedge", &"rails": "rails", &"wall": "wall", &"bullfinch": "bullfinch", &"log": "log", &"bales": "bales", &"ditch": "ditch", &"water": "brook"}

## At most one of these before every fence until the rider has the hang of it.
var race: Race
var camera: RaceCamera

var _hud: Control
var _place: Label
var _clock: Label
var _wind: ColorRect
var _under: ColorRect
var _tell: Label
var _end: Control
var _pads: Control
var _wait := 0.0
var _shout := 0.0
var _went_home := {}
var _worst := {"cost": 0.0, "words": ""}
var _pushed := 0.0
var _taught := 0
var _black: ColorRect
var _over := -1.0


func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	var inset := Touch.insets(get_viewport())
	# The corner of the picture is a little burnt in, or white figures are lost against a morning sky.
	var burnt := GradientTexture2D.new()
	burnt.gradient = Gradient.new()
	burnt.gradient.offsets = PackedFloat32Array([0.0, 0.4, 0.75, 1.0])
	burnt.gradient.colors = PackedColorArray([Color(UIKit.DARK, 0.42), Color(UIKit.DARK, 0.27), Color(UIKit.DARK, 0.07), Color(UIKit.DARK, 0.0)])
	burnt.width = 256
	burnt.height = 256
	burnt.fill = GradientTexture2D.FILL_RADIAL
	burnt.fill_from = Vector2.ZERO
	burnt.fill_to = Vector2(1.0, 0.0)
	var corner := TextureRect.new()
	corner.texture = burnt
	corner.size = Vector2(680 + inset.x, 440)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(corner)
	_place = _words("", 96)
	_place.position = Vector2(34 + inset.x, 6)
	_hud.add_child(_place)
	_clock = _words("", 40)
	_clock.position = Vector2(38 + inset.x, 118)
	_hud.add_child(_clock)
	# What she has left. It is only a line, and it goes red when there is nothing.
	_under = ColorRect.new()
	var under := _under
	under.color = Color(0, 0, 0, 0.28)
	under.position = Vector2(40 + inset.x, 184)
	under.size = Vector2(190, 5)
	_hud.add_child(under)
	_wind = ColorRect.new()
	_wind.position = under.position
	_wind.size = under.size
	_hud.add_child(_wind)
	_tell = _words("", 52)
	_tell.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_tell.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tell.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tell.offset_bottom = -44
	_tell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_child(_tell)
	_pads = Pads.new()
	_pads.race = race
	add_child(_pads)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	_taught = int(_read("taught", 0))
	race.finished.connect(_finished)
	var me := race.player
	me.crossed.connect(_crossed)
	me.propped.connect(func() -> void: _cost(6.0, "Nobody told her about the %s." % _what_now()))
	me.hit_thing.connect(func(what: StringName) -> void: _cost(5.0, "You rode her into a tree." if what != &"bale" else "You rode her into a bale."))
	me.fell.connect(func() -> void: _cost(40.0, "She came down at the %s." % _what_now()))
	me.splashed.connect(func(strength: float) -> void:
		if strength >= 1.0 and me.ground_now != RaceCountry.Ground.FORD:
			_cost(9.0, "She landed in the brook."))


func _words(text: String, size: int) -> Label:
	var node := UIKit.label(text, size, UIKit.INK, UIKit.HEAD if size >= 60 else UIKit.TYPE_BOLD)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Everybody back to the start. The first time there is a moment to look about.
func begin(first := true) -> void:
	if is_instance_valid(_end):
		_end.queue_free()
	get_tree().paused = false
	race.luck = 0
	race.line_up()
	camera.snap()
	camera.home = false
	_went_home.clear()
	_worst = {"cost": 0.0, "words": ""}
	_pushed = 0.0
	_over = -1.0
	_shout = 0.0
	_hud.visible = true
	_wait = 3.2 if first else 1.3
	_tell.text = "First to the church"


func _what_now() -> String:
	var line := RaceCountry.LINES[clampi(race.player._line, 0, RaceCountry.LINES.size() - 1)]
	var part := RaceCountry.part_at(line, race.player.at.x)
	if part.is_empty():
		part = line.parts[0]
	return NAMED.get(part[2], "fence")


func _cost(metres: float, words: String) -> void:
	if metres >= _worst.cost and race.running and not race.over:
		_worst = {"cost": metres, "words": words}


func _crossed(kind: StringName, quality: float, what: StringName) -> void:
	if kind == &"hit":
		_cost(12.0, "She put a foot in the %s." % NAMED[what] if what in [&"ditch", &"water"] else "She hit the %s." % NAMED.get(what, "fence"))
	if quality > 0.55 and _taught < 4 and not race.stand_in.is_valid():
		_taught += 1
		_write("taught", _taught)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			race.start()
			_shout = 0.9
			_tell.text = "Go on"
	elif _shout > 0.0:
		_shout -= delta
	elif race.running and not race.over:
		_tell.text = _lesson()
	var me := race.player
	_place.text = ORDINAL[race.place] if race.running else ""
	_clock.text = "%d:%04.1f" % [int(race.clock / 60.0), fmod(race.clock, 60.0)] if race.running else ""
	_wind.visible = race.running
	_under.visible = race.running
	_wind.size.x = 190.0 * me.wind
	_wind.color = Color.WHITE.lerp(Color(0.80, 0.09, 0.06), smoothstep(0.28, 0.12, me.wind))
	# On the floor: dark for a moment, then up.
	var since := RaceHorse.DOWN_FOR - me.down if me.down > 0.0 else 0.0
	_black.color.a = smoothstep(1.0, 1.25, since) * (1.0 - smoothstep(1.7, 2.2, since)) if me.down > 0.0 else 0.0
	if me.drive > 0.5:
		_pushed += delta
	for horse in race.horses:
		if horse.at.y >= RaceCountry.FINISH and not _went_home.has(horse):
			_went_home[horse] = race.clock
	if _over >= 0.0:
		_over += delta
		if _over > 2.4 and not is_instance_valid(_end):
			_show_end()


## Said only while it is still news.
func _lesson() -> String:
	var me := race.player
	if race.stand_in.is_valid() or me.down > 0.0:
		return ""
	var touch := Touch.active()
	var next := me.ahead()
	if _taught < 4 and not next.is_empty() and not me.airborne:
		var span := me.window(next)
		if next.gap < span[0] * 0.86 and next.gap > span[2]:
			return "Jump" if touch else "Space"
		if next.gap < 34.0:
			return "Tap on the right to jump" if touch else "Space to jump"
	if _pushed < 1.5 and me.at.y > 104.0 and me.at.y < 220.0 and me.wind > 0.4:
		return "Hold on the right to send her on" if touch else "Up arrow sends her on"
	if me.wind < 0.12 and _taught < 9 and me.at.y < 1100.0:
		return "She's blown. Let her breathe"
	return ""


func _finished(_at_place: int, _time: float) -> void:
	_over = 0.0
	_tell.text = ""
	camera.home = true


func _show_end() -> void:
	_hud.visible = false
	var me := race.player
	var mine: float = _went_home.get(me, race.clock)
	var order: Array[RaceHorse] = race.home()
	var place := order.find(me) + 1
	_write("rides", int(_read("rides", 0)) + 1)
	var best := float(_read("best", 9999.0))
	if mine < best:
		_write("best", mine)
	if place == 1:
		_write("won", int(_read("won", 0)) + 1)
	_end = Control.new()
	_end.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_end)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UIKit.panel(0.8))
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	sheet.offset_left = 60 + Touch.insets(get_viewport()).x
	_end.add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	sheet.add_child(column)
	column.add_child(_words(["", "Won it", "Second", "Third", "Fourth", "Fifth", "Last"][place], 120))
	var gap := ""
	if place == 1 and order.size() > 1:
		var second := order[1]
		gap = "%s was %s behind." % [race.name_of(second), _length(float(_went_home.get(second, race.clock)) - mine)]
	elif place > 1:
		gap = "%s beat you %s." % [race.name_of(order[0]), _by(mine - float(_went_home[order[0]]))]
	column.add_child(_words(gap, 38))
	if _worst.words != "" and place > 1:
		column.add_child(_words(_worst.words, 30))
	var time := "%d:%04.1f" % [int(mine / 60.0), fmod(mine, 60.0)]
	if best < 9000.0:
		time += ", your best yet" if mine < best else ", best %d:%04.1f" % [int(best / 60.0), fmod(best, 60.0)]
	column.add_child(_words(time, 30))
	var space := Control.new()
	space.custom_minimum_size.y = 18
	column.add_child(space)
	var again := UIKit.button("Again", true)
	again.pressed.connect(begin.bind(false))
	column.add_child(again)
	var back := UIKit.button("Leave")
	back.pressed.connect(leave_pressed.emit)
	column.add_child(back)
	again.grab_focus.call_deferred()


## How racing people say it: a length is a horse, about 2.4 m.
static func _length(seconds: float) -> String:
	var lengths := seconds * 13.5 / 2.4
	if lengths < 0.12: return "a nose"
	if lengths < 0.25: return "a head"
	if lengths < 0.45: return "a neck"
	if lengths < 0.8: return "half a length"
	if lengths < 1.5: return "a length"
	if lengths < 2.5: return "two lengths"
	if lengths < 20.0: return "%s lengths" % COUNT[mini(roundi(lengths), 20) - 3]
	return "a long way"


static func _by(seconds: float) -> String:
	return "by " + _length(seconds)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart_round") and race.running:
		begin(false)
		get_viewport().set_input_as_handled()


static func _read(key: String, fallback: Variant) -> Variant:
	var file := ConfigFile.new()
	file.load(SAVE)
	return file.get_value("race", key, fallback)


static func _write(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load(SAVE)
	file.set_value("race", key, value)
	file.save(SAVE)
