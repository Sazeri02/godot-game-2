extends Control
## Two thumbs: the left one steers from wherever it lands, the right one jumps. Hold the right one and she is
## sent on; slide it down and you sit against her.

const TRAVEL := 46.0  ## points, 1/163 inch
const HOLD := 0.16  ## seconds after which a tap has become a push
const PALE := Color(1, 1, 1)

var race: Race
var _steer := -1
var _home := Vector2.ZERO
var _at := Vector2.ZERO
var _go := -1
var _go_home := Vector2.ZERO
var _go_at := Vector2.ZERO
var _held := 0.0
var _pressed := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	let_go()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		let_go()


func let_go() -> void:
	_steer = -1
	_go = -1
	for action: StringName in _pressed:
		Input.action_release(action)
	_pressed.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		TouchAids.in_use = true
		if event.pressed and not event.canceled:
			if (event.position.x < size.x * 0.5) != TouchAids.swapped:
				if _steer < 0:
					_steer = event.index
					_home = event.position
					_at = event.position
			elif _go < 0:
				_go = event.index
				_go_home = event.position
				_go_at = event.position
				_held = 0.0
				if not race.stand_in.is_valid():
					race.player.jump()
		elif event.index == _steer:
			_steer = -1
		elif event.index == _go:
			_go = -1
	elif event is InputEventScreenDrag:
		if event.index == _steer:
			_at = event.position
		elif event.index == _go:
			_go_at = event.position


func _points() -> float:
	var window := get_window()
	return size.y / maxf(window.size.y / maxf(DisplayServer.screen_get_scale(window.current_screen), 1.0), 1.0)


func _process(delta: float) -> void:
	visible = TouchAids.in_use
	if not visible:
		return
	var travel := TRAVEL * _points()
	var turn := 0.0
	if _steer >= 0:
		if absf(_at.x - _home.x) > travel:
			_home.x = _at.x - signf(_at.x - _home.x) * travel
		turn = clampf((_at.x - _home.x) / travel, -1.0, 1.0)
	turn = signf(turn) * pow(maxf(absf(turn) - 0.07, 0.0) / 0.93, 1.3)
	_press(&"steer_left", -turn)
	_press(&"steer_right", turn)
	_held += delta
	var down := (_go_at.y - _go_home.y) / travel
	_press(&"pace_up", 1.0 if _go >= 0 and _held > HOLD and down < 0.5 else 0.0)
	_press(&"pace_down", 1.0 if _go >= 0 and down > 0.7 else 0.0)
	queue_redraw()


func _press(action: StringName, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
		_pressed[action] = true
	elif _pressed.get(action, false):
		Input.action_release(action)
		_pressed[action] = false


func _draw() -> void:
	var points := _points()
	if _steer >= 0:
		draw_line(_home - Vector2(TRAVEL, 0) * points, _home + Vector2(TRAVEL, 0) * points, Color(PALE, 0.35), 2.0 * points, true)
		draw_circle(Vector2(clampf(_at.x, _home.x - TRAVEL * points, _home.x + TRAVEL * points), _home.y), 13.0 * points, Color(PALE, 0.7), true, -1.0, true)
	var right := not TouchAids.swapped
	var spot := Vector2(size.x - 66.0 * points if right else 66.0 * points, size.y - 58.0 * points)
	draw_arc(spot, 34.0 * points, 0.0, TAU, 64, Color(PALE, 0.8 if _go >= 0 else 0.38), 2.0 * points, true)
