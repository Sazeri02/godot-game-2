class_name TouchAids
extends CanvasLayer
## Riding with two thumbs on a phone or tablet held sideways.
##
## Steering thumb: touch anywhere on its side and drag sideways; the pad appears under the thumb.
## Stride thumb: slide the strip up to lengthen and down to shorten. The strip stays where it is
## left until the horse has landed, so the thumb is free for the Jump button below it. A quick flick
## down is a half halt: a short hold that goes back to the stride it came from.
## On a horse with a Bond the thumb also reaches the horse itself: rub its neck while it stands. The
## Jump button is a pat whenever there is nothing to jump and something to pat it for.

## Against the clock there is one thing to do on that side: hold her with a thumb anywhere, and let go.

## Sizes in points (1/163 inch), so they are the same under the thumb on every screen.
const STEER_TRAVEL := 52.0
const STRIP_LENGTH := 150.0
const STRIP_REACH := 62.0  ## thumb travel from working canter to the end of the strip
const JUMP_RADIUS := 46.0
const EDGE := 22.0
## A thumb at rest is never quite still.
const SLACK := 0.08
const INK := Color(0.96, 0.93, 0.86)
const SHADE := Color(0.05, 0.05, 0.04)
const FLICK_TIME := 0.3
const FLICK_TRAVEL := Vector2(14.0, 48.0)  ## a longer swipe sets the strip
const HALF_HALT := 0.35  ## seconds the hold lasts
const RUB := 420.0  ## thumb travel that settles a horse on a quiet day
const RESTING := 0.12  ## what a hand that only lies there does, per second
const REACH := 74.0  ## how close to the neck a thumb has to land
## Neck and shoulder in the horse's own space, where the hand goes.
const NECK := [Vector3(0.0, 1.55, -0.55), Vector3(0.0, 1.95, -1.15)]
const HINT_AFTER := 2.5

## True from the start on phones and tablets, and anywhere else once a finger touches the ride.
static var in_use := OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android")
static var vibration := true
## Steer with the right thumb, stride and jump with the left.
static var swapped := false

@export var horse_path: NodePath = ^".."

## Where the strip is, -1 shortest to 1 longest.
var stride := 0.0

var _horse: HorseController
var _guide: TakeoffGuide
var _pads: Control
var _steer_finger := -1
var _steer_home := Vector2.ZERO
var _steer_at := Vector2.ZERO
var _strip_finger := -1
var _strip_at := Vector2.ZERO
var _strip_time := 0.0
var _strip_start := Vector2.ZERO
var _strip_was := 0.0  ## where the strip was when the thumb came down
var _holding := 0.0  ## seconds of half halt left
var _hand_finger := -1
var _hand_at := Vector2.ZERO
var _rubbed := false
var _stood := 0.0  ## seconds the horse has stood waiting for a hand
var _hint := 0.0
var _hand_shown := 0.0
var _jump_finger := -1
var _pressed: Dictionary = {}  # actions held down by a thumb right now
# How strongly each part is drawn, 0..1.
var _steer_shown := 0.0
var _strip_shown := 0.0
var _jump_shown := 0.0
var _now := 0.0


func _ready() -> void:
	_horse = get_node(horse_path) as HorseController
	_guide = _horse.get_node_or_null(^"TakeoffGuide") as TakeoffGuide
	layer = 0
	_pads = Control.new()
	_pads.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pads.draw.connect(_draw_pads)
	add_child(_pads)
	_horse.took_off.connect(func(_fence: Node3D, quality: StringName) -> void:
		_buzz(28 if quality == &"perfect" else 14, 0.75 if quality == &"perfect" else 0.35))
	_horse.landed.connect(func(impact: float) -> void:
		if not _horse.hot:
			stride = 0.0
		_buzz(40, 0.45 + 0.4 * impact))
	_horse.rail_rubbed.connect(func(_fence: Node3D) -> void: _buzz(16, 0.4))
	_horse.rail_knocked.connect(func(_fence: Node3D) -> void: _buzz_twice())
	_horse.refused.connect(func(_fence: Node3D, _why: StringName) -> void:
		stride = 0.0
		_buzz(140, 0.8))


func _exit_tree() -> void:
	_let_go()


func _notification(what: int) -> void:
	# A call, the pause menu or a swipe home: fingers never report lifting, so let go for them.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_let_go()


# --- Fingers -----------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		in_use = true
		if event.pressed and not event.canceled:
			_touch(event.index, event.position)
		else:
			_lift(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _steer_finger:
			_steer_at = event.position
		elif event.index == _strip_finger:
			_slide_strip(event.position)
		elif event.index == _hand_finger:
			_rub(event.position)


func _touch(finger: int, at: Vector2) -> void:
	var points := _points()
	var steering_side := (at.x < _pads.size.x * 0.5) != swapped
	if _hand_finger < 0 and _on_the_horse(at):
		_hand_finger = finger
		_hand_at = at
	elif steering_side:
		if _steer_finger < 0:
			_steer_finger = finger
			_steer_home = at
			_steer_at = at
	elif _horse.hot:
		if _jump_finger < 0:
			_jump_finger = finger
	elif at.distance_to(_jump_centre()) < JUMP_RADIUS * 1.3 * points:
		_jump_finger = finger
		if _horse.accepts_input:
			_horse.ask_to_jump()
	elif _strip_finger < 0:
		_take_strip(finger, at)


func _take_strip(finger: int, at: Vector2) -> void:
	_strip_finger = finger
	_strip_at = at
	_strip_start = at
	_strip_time = 0.0
	_strip_was = stride
	_holding = 0.0


func _lift(finger: int) -> void:
	if finger == _steer_finger:
		_steer_finger = -1
	if finger == _strip_finger:
		_strip_finger = -1
		var down := (_strip_at.y - _strip_start.y) / _points()
		if _strip_time < FLICK_TIME and down > FLICK_TRAVEL.x and down < FLICK_TRAVEL.y and _horse.speed > 3.0:
			stride = _strip_was
			_holding = HALF_HALT
	if finger == _hand_finger:
		_hand_finger = -1
	if finger == _jump_finger:
		_jump_finger = -1


## Moves by how far the thumb moves, not to where it is, so touching the strip never jolts the pace.
func _slide_strip(at: Vector2) -> void:
	stride = clampf(stride - (at.y - _strip_at.y) / (STRIP_REACH * _points()), -1.0, 1.0)
	_strip_at = at
	if stride > 0.2 and _horse.accepts_input:
		_horse.move_off()  # From a halt, sliding up means go.


## A hand on the horse. Only while it stands: at a canter that part of the screen is for steering.
func _on_the_horse(at: Vector2) -> bool:
	if not _horse.accepts_input or not _horse.can_stroke():
		return false
	var neck := _neck_on_screen()
	if neck.is_empty():
		return false
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, neck[0], neck[1])) < REACH * _points()


## The withers and the poll on the canvas, or nothing when the camera does not see them.
func _neck_on_screen() -> PackedVector2Array:
	var camera := get_viewport().get_camera_3d()
	var out := PackedVector2Array()
	if camera == null:
		return out
	for spot: Vector3 in NECK:
		var world := _horse.get_global_transform_interpolated() * spot
		if camera.is_position_behind(world):
			return PackedVector2Array()
		out.append(camera.unproject_position(world))
	return out


func _rub(at: Vector2) -> void:
	_rubbed = true
	_horse.stroke(at.distance_to(_hand_at) / (RUB * _points()))
	_hand_at = at


func _let_go() -> void:
	_steer_finger = -1
	_strip_finger = -1
	_jump_finger = -1
	_hand_finger = -1
	_holding = 0.0
	for action: StringName in _pressed:
		if _pressed[action]:
			Input.action_release(action)
	_pressed.clear()


# --- Aids --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not in_use:
		return
	_strip_time += delta
	_holding = maxf(_holding - delta, 0.0)
	if _hand_finger >= 0:
		_horse.stroke(RESTING * delta)
	_work_steering()
	_work_strip()
	var blend := 1.0 - exp(-delta * 10.0)
	_steer_shown = lerpf(_steer_shown, 1.0 if _steer_finger >= 0 else 0.0, blend)
	_strip_shown = lerpf(_strip_shown, 1.0 if _strip_finger >= 0 else 0.55, blend)
	_jump_shown = lerpf(_jump_shown, 1.0 if _jump_finger >= 0 else 0.55, blend)
	var now := _guide != null and TakeoffGuide.help != TakeoffGuide.Help.NONE and _guide.is_good_moment()
	_now = lerpf(_now, 1.0 if now else 0.0, 1.0 - exp(-delta * 25.0))
	_hand_shown = lerpf(_hand_shown, float(_horse.can_pat()), blend)
	var waiting := _horse.can_stroke() and _horse.accepts_input and not _rubbed
	_stood = _stood + delta if waiting else 0.0
	_hint = lerpf(_hint, float(_stood > HINT_AFTER), 1.0 - exp(-delta * 4.0))
	_pads.queue_redraw()


func _work_steering() -> void:
	var travel := STEER_TRAVEL * _points()
	var turn := 0.0
	if _steer_finger >= 0:
		# The pad trails a thumb that slides past its edge, so turning back answers at once.
		var over := _steer_at - _steer_home
		if over.length() > travel:
			_steer_home = _steer_at - over.normalized() * travel
		turn = clampf((_steer_at.x - _steer_home.x) / travel, -1.0, 1.0)
	# Gentle near the middle for holding a line, all of it at the edge.
	var size := pow(maxf(absf(turn) - SLACK, 0.0) / (1.0 - SLACK), 1.5)
	_press(&"steer_left", size if turn < 0.0 else 0.0)
	_press(&"steer_right", size if turn > 0.0 else 0.0)


func _work_strip() -> void:
	if _horse.hot:
		_press(&"jump", 1.0 if _jump_finger >= 0 else 0.0)
		return
	var standing := _horse.asked_gait <= HorsePose.Gait.HALT
	# Stepping back from a fence needs the thumb kept there, unlike a shorter stride.
	_press(&"pace_down", 1.0 if standing and _strip_finger >= 0 and stride < -0.4 else 0.0)
	_horse.stride_setting = 0.0 if standing else (-1.0 if _holding > 0.0 else stride)
	# A strip left low is only a short stride. It is a pull while the thumb is on it.
	_horse.hand_on = _strip_finger >= 0 or _holding > 0.0


func _press(action: StringName, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
		_pressed[action] = true
	elif _pressed.get(action, false):
		Input.action_release(action)
		_pressed[action] = false


func _buzz(milliseconds: int, strength: float) -> void:
	if not vibration:
		return
	if in_use:
		Input.vibrate_handheld(milliseconds, clampf(strength, 0.0, 1.0))
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, strength * 0.5, strength, maxf(milliseconds / 1000.0, 0.08) * 1.6)


func _buzz_twice() -> void:
	_buzz(45, 1.0)
	await get_tree().create_timer(0.11).timeout
	_buzz(45, 1.0)


# --- Looks -------------------------------------------------------------------------------------

## Canvas units in one point.
func _points() -> float:
	var window := get_window()
	var tall := window.size.y / maxf(DisplayServer.screen_get_scale(window.current_screen), 1.0)
	return _pads.size.y / maxf(tall, 1.0)


## The part of the canvas clear of notch, corners and home bar.
func _safe_area() -> Rect2:
	var whole := Rect2(Vector2.ZERO, _pads.size)
	var window := get_window()
	var safe := Rect2(DisplayServer.get_display_safe_area())
	safe.position -= Vector2(window.position)
	var units := _pads.size.x / maxf(window.size.x, 1.0)
	safe = Rect2(safe.position * units, safe.size * units).intersection(whole)
	return safe if safe.size.x > whole.size.x * 0.5 and safe.size.y > whole.size.y * 0.5 else whole


## Middle of the column that the stride thumb works in.
func _column() -> float:
	var safe := _safe_area()
	var from_edge := (EDGE + JUMP_RADIUS) * _points()
	return safe.position.x + from_edge if swapped else safe.end.x - from_edge


func _jump_centre() -> Vector2:
	return Vector2(_column(), _safe_area().end.y - (EDGE * 0.7 + JUMP_RADIUS) * _points())


func _strip_centre() -> Vector2:
	return _jump_centre() - Vector2(0.0, (JUMP_RADIUS + 20.0 + STRIP_LENGTH * 0.5) * _points())


func _draw_pads() -> void:
	var points := _points()
	if _steer_shown > 0.01:
		_draw_steering(points)
	if in_use and _horse.hot:
		_draw_hold(points)
	elif in_use:
		_draw_strip(points)
		_draw_jump(points)
		if _hint > 0.01:
			_draw_hint(points)


## How much is wound up, round the resting place of the thumb.
func _draw_hold(points: float) -> void:
	var at := _jump_centre()
	_pads.draw_arc(at, 34.0 * points, 0.0, TAU, 64, Color(INK, 0.4), 2.0 * points, true)
	if _horse.coil > 0.0:
		_pads.draw_arc(at, 34.0 * points, -PI / 2.0, -PI / 2.0 + TAU * _horse.coil, 64, Color(INK, 0.95), 5.0 * points, true)


## A fingertip going up and down the neck, for a player who has not found it yet.
func _draw_hint(points: float) -> void:
	var neck := _neck_on_screen()
	if neck.is_empty():
		return
	var along := 0.5 - 0.5 * cos(_stood * 3.2)
	var at := neck[0].lerp(neck[1], along)
	_pads.draw_line(neck[0], neck[1], Color(INK, 0.25 * _hint), 3.0 * points, true)
	_pads.draw_circle(at, 15.0 * points, Color(INK, 0.55 * _hint), true, -1.0, true)


func _draw_steering(points: float) -> void:
	var travel := STEER_TRAVEL * points
	var fade := _steer_shown * 0.55
	_pads.draw_circle(_steer_home, travel * 1.25, Color(SHADE, fade * 0.4), true, -1.0, true)
	_pads.draw_arc(_steer_home, travel * 1.25, 0.0, TAU, 72, Color(INK, fade * 0.6), 1.5 * points, true)
	for side: float in [-1.0, 1.0]:
		_draw_chevron(_steer_home + Vector2(side * travel, 0.0), Vector2(side, 0.0), 7.0 * points, Color(INK, fade))
	var knob := _steer_home + Vector2(clampf(_steer_at.x - _steer_home.x, -travel, travel), 0.0)
	_pads.draw_circle(knob, 21.0 * points, Color(INK, fade), true, -1.0, true)


func _draw_strip(points: float) -> void:
	var middle := _strip_centre()
	var half := STRIP_LENGTH * 0.5 * points
	var wide := 17.0 * points
	var fade := _strip_shown
	var track := StyleBoxFlat.new()
	track.bg_color = Color(SHADE, 0.4 * fade)
	track.border_color = Color(INK, 0.4 * fade)
	track.set_border_width_all(roundi(1.5 * points))
	track.set_corner_radius_all(roundi(wide))
	track.corner_detail = 12
	_pads.draw_style_box(track, Rect2(middle - Vector2(wide, half), Vector2(wide * 2.0, half * 2.0)))
	_draw_chevron(middle - Vector2(0.0, half - 9.0 * points), Vector2.UP, 6.0 * points, Color(INK, 0.7 * fade))
	_draw_chevron(middle + Vector2(0.0, half - 9.0 * points), Vector2.DOWN, 6.0 * points, Color(INK, 0.7 * fade))
	# Working canter, where the strip goes back to after a landing.
	_pads.draw_line(middle - Vector2(wide * 0.6, 0.0), middle + Vector2(wide * 0.6, 0.0), Color(INK, 0.5 * fade), 2.0 * points, true)
	var knob := middle - Vector2(0.0, stride * (half - 28.0 * points))
	_pads.draw_circle(knob, 14.0 * points, Color(INK, 0.95 * fade), true, -1.0, true)


func _draw_jump(points: float) -> void:
	var at := _jump_centre()
	var down := _jump_finger >= 0
	var size := JUMP_RADIUS * points * (0.94 if down else 1.0)
	var fade := maxf(_jump_shown, _now)
	_pads.draw_circle(at, size, Color(SHADE.lerp(INK, _now), lerpf(0.42, 0.85, _now) * fade), true, -1.0, true)
	_pads.draw_arc(at, size, 0.0, TAU, 72, Color(INK, 0.75 * fade), 2.0 * points, true)
	if _hand_shown > 0.01:
		_draw_hand(at, size, Color(INK, fade * _hand_shown))
	fade *= 1.0 - _hand_shown
	# A horse's flight over a rail says "jump" in every language.
	var ink := Color(INK.lerp(SHADE, _now), fade)
	var arc := PackedVector2Array()
	for i in 21:
		var t := i / 20.0 * 2.0 - 1.0
		arc.append(at + Vector2(t * size * 0.52, (t * t - 0.62) * size * 0.55))
	_pads.draw_polyline(arc, ink, 3.0 * points, true)
	_draw_chevron(arc[-1], (arc[-1] - arc[-3]).normalized(), 8.0 * points, ink)
	var rail := at + Vector2(0.0, size * 0.34)
	_pads.draw_line(rail - Vector2(size * 0.26, 0.0), rail + Vector2(size * 0.26, 0.0), ink, 3.0 * points, true)


## An open hand, seen from the back.
func _draw_hand(at: Vector2, size: float, ink: Color) -> void:
	const TIPS := [Vector2(-0.2, -0.36), Vector2(-0.04, -0.47), Vector2(0.12, -0.43), Vector2(0.26, -0.28)]
	const ROOTS := [Vector2(-0.16, 0.06), Vector2(-0.05, 0.02), Vector2(0.07, 0.02), Vector2(0.17, 0.07)]
	for i in 4:
		_draw_finger(at + ROOTS[i] * size, at + TIPS[i] * size, size * 0.1, ink)
	_draw_finger(at + Vector2(-0.12, 0.3) * size, at + Vector2(-0.4, 0.02) * size, size * 0.11, ink)
	var palm := StyleBoxFlat.new()
	palm.bg_color = ink
	palm.set_corner_radius_all(roundi(size * 0.14))
	_pads.draw_style_box(palm, Rect2(at + Vector2(-0.22, 0.0) * size, Vector2(0.45, 0.46) * size))


func _draw_finger(root: Vector2, tip: Vector2, wide: float, ink: Color) -> void:
	_pads.draw_line(root, tip, ink, wide, true)
	_pads.draw_circle(tip, wide * 0.5, ink, true, -1.0, true)


func _draw_chevron(tip: Vector2, way: Vector2, size: float, colour: Color) -> void:
	var across := way.orthogonal() * size
	_pads.draw_polyline([tip - way * size + across, tip, tip - way * size - across], colour, size * 0.38, true)
