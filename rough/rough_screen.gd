class_name RoughScreen
extends CanvasLayer
## White words on the picture, two thumbs, and the button that starts it again.

signal again

const PALE := Color(1, 1, 1)
const TRAVEL := 46.0

var steer := 0.0  ## positive left
var pace := 0.0
var held := false
var aim := Vector2.ZERO  ## how far the pointer has moved since last asked
var pointer := false  ## the whole picture is for aiming, apart from the button
var over := false

var _corner: Label
var _small: Label
var _say: Label
var _end: VBoxContainer
var _said := 0.0
var _pads := Control.new()
var _thumb := -1
var _home := Vector2.ZERO
var _at := Vector2.ZERO
var _go := -1
var _touch := false
var _shade: Control
var _foot: Control  ## something dark behind the words, only while there are any
var _wait := 0.0
var _press_was := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var top := UIKit.top_shade(230.0)
	top.modulate.a = 0.7
	add_child(top)
	_foot = UIKit.foot_shade(250.0)
	_foot.modulate.a = 0.0
	add_child(_foot)
	_corner = _words(84, UIKit.HEAD)
	_corner.position = Vector2(38, 6)
	_small = _words(32, UIKit.TYPE_BOLD)
	_small.position = Vector2(42, 108)
	_say = _words(50, UIKit.TYPE_BOLD)
	_say.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_say.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_say.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_say.offset_bottom = -54
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pads.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pads.draw.connect(_draw_pads)
	add_child(_pads)


func _words(size: int, font: Font) -> Label:
	var node := UIKit.label("", size, UIKit.INK, font)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	return node


func corner(big: String, small := "") -> void:
	_corner.text = big
	_small.text = small


func say(words: String, seconds := 2.0) -> void:
	_say.text = words
	_said = seconds


func saying() -> bool:
	return _said > 0.0


func on_phone() -> bool:
	return _touch or DisplayServer.is_touchscreen_available()


## The end of a go: a headline, a line or two, and round again.
func finish(head: String, lines: Array[String]) -> void:
	over = true
	_wait = 0.7
	_say.text = ""
	corner("")
	_shade = UIKit.dim()
	_shade.color.a = 0.42
	add_child(_shade)
	_end = VBoxContainer.new()
	_end.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_end.offset_left = 110
	_end.alignment = BoxContainer.ALIGNMENT_CENTER
	_end.add_theme_constant_override("separation", 10)
	add_child(_end)
	_end.add_child(UIKit.label(head, 92, UIKit.INK, UIKit.HEAD))
	for line in lines:
		_end.add_child(UIKit.label(line, 36, UIKit.INK, UIKit.TYPE))
	_end.add_child(UIKit.rule())
	_end.add_child(UIKit.label("Tap to go again" if on_phone() else "Space to go again", 36, UIKit.INK, UIKit.TYPE_BOLD))


func begin() -> void:
	over = false
	for node: Node in [_end, _shade]:
		if is_instance_valid(node):
			node.queue_free()


func _again() -> void:
	if over and _wait <= 0.0:
		begin()
		again.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch = true
		if event.pressed and not event.canceled:
			_again()
			if event.position.x < _pads.size.x * (0.72 if pointer else 0.5):
				if _thumb < 0:
					_thumb = event.index
					_home = event.position
					_at = _home
			elif _go < 0:
				_go = event.index
		elif event.index == _thumb:
			_thumb = -1
		elif event.index == _go:
			_go = -1
	elif event is InputEventScreenDrag and event.index == _thumb:
		_at = event.position
		aim += event.relative * 1.4
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		aim += event.relative
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed:
		_again()
		if pointer and not OS.has_feature("editor") and not _touch:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _points() -> float:
	var window := get_window()
	return _pads.size.y / maxf(window.size.y / maxf(DisplayServer.screen_get_scale(window.current_screen), 1.0), 1.0)


func _process(delta: float) -> void:
	_wait -= delta
	if _said > 0.0:
		_said -= delta
		_say.modulate.a = clampf(_said * 4.0, 0.0, 1.0)
		_foot.modulate.a = _say.modulate.a
	var press := Input.is_action_pressed(&"jump") or (_go >= 0) or (pointer and not _touch and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if press and not _press_was:
		_again()
	_press_was = press
	held = press and not over
	steer = Input.get_axis(&"steer_right", &"steer_left")
	pace = Input.get_axis(&"pace_down", &"pace_up")
	if _thumb >= 0:
		var travel := TRAVEL * _points()
		if absf(_at.x - _home.x) > travel:
			_home.x = _at.x - signf(_at.x - _home.x) * travel
		if absf(_at.y - _home.y) > travel:
			_home.y = _at.y - signf(_at.y - _home.y) * travel
		if not pointer:
			steer = -(_at.x - _home.x) / travel
			pace = -(_at.y - _home.y) / travel
	_pads.queue_redraw()


func take_aim() -> Vector2:
	var out := aim
	aim = Vector2.ZERO
	return out


func _draw_pads() -> void:
	if not on_phone() or over:
		return
	var points := _points()
	if _thumb >= 0 and not pointer:
		_pads.draw_arc(_home, TRAVEL * points, 0, TAU, 48, Color(PALE, 0.3), 2.0 * points, true)
		_pads.draw_circle(_at, 13.0 * points, Color(PALE, 0.7), true, -1.0, true)
	var spot := Vector2(_pads.size.x - 66.0 * points, _pads.size.y - 58.0 * points)
	_pads.draw_arc(spot, 34.0 * points, 0.0, TAU, 64, Color(PALE, 0.85 if held else 0.4), (4.0 if held else 2.0) * points, true)
