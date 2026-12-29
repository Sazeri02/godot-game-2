extends Node
## Keeps the browser build smooth. The 3D view is drawn at no more than about 1080p
## (less on a phone or tablet) and scaled up; text and HUD stay at native resolution.
## A device that still cannot keep up gives away, a step at a time, what shows least.
##
## On the play link, "?fps" shows the frame rate, and "?quality=0" to "?quality=3"
## holds one step (0 is full quality). On a computer: "-- --fps" and "-- --quality=2".

const MAX_3D_PIXELS := 1920.0 * 1080.0
## A phone's screen is small and dense, and its graphics chip shares one battery.
const MAX_PHONE_PIXELS := 1440.0 * 810.0

## Step by step: share of the pixel budget, smooth edges, glow and lens film, shadow map size.
const STEPS: Array[Dictionary] = [
	{"pixels": 1.0, "msaa": true, "finish": true, "shadows": 0},
	{"pixels": 0.7, "msaa": true, "finish": true, "shadows": 0},
	{"pixels": 0.7, "msaa": false, "finish": false, "shadows": 2048},
	{"pixels": 0.45, "msaa": false, "finish": false, "shadows": 1024},
]
## Below this for two readings running, take a step.
const SLOW_FPS := 45.0
## A step must buy this much, or the limit is elsewhere (a phone saving power holds 30).
const WORTH := 1.1
const WINDOW_S := 3.0
## Loading and building a scene stutters, and says nothing about the device.
const SETTLE_S := 4.0

var step := 0
var _budget := MAX_3D_PIXELS
var _msaa := Viewport.MSAA_DISABLED
var _held := false
var _settled := false
var _wait := SETTLE_S
var _time := 0.0
var _frames := 0
var _slow := 0
var _before := 0.0
var _last_usec := 0
var _readout: Label
var _readout_time := 0.0
var _readout_frames := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var web := OS.has_feature("web")
	var asked := OS.get_cmdline_user_args()
	if web:
		# Godot puts the project's name on the tab; the project keeps its old name so saves survive.
		DisplayServer.window_set_title("Clear Round")
		if JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches"):
			_budget = MAX_PHONE_PIXELS
		for part: String in str(JavaScriptBridge.eval("location.search")).trim_prefix("?").split("&", false):
			asked.append("--" + part)
	_msaa = get_tree().root.msaa_3d
	for word in asked:
		if word == "--fps":
			_show_readout()
		elif word.begins_with("--quality="):
			step = clampi(word.get_slice("=", 1).to_int(), 0, STEPS.size() - 1)
			_held = true
	if not web and not _held and not _readout:
		set_process(false)
		return
	get_tree().root.size_changed.connect(_apply)
	get_tree().node_added.connect(_on_node_added)
	_apply()


static func scale_for(window: Vector2i, budget := MAX_3D_PIXELS) -> float:
	var pixels := maxf(window.x * window.y, 1.0)
	return clampf(sqrt(budget / pixels), 0.5, 1.0)


func _process(_delta: float) -> void:
	# The clock, not delta: delta is capped on a slow device.
	var now := Time.get_ticks_usec()
	var passed := (now - _last_usec) / 1e6 if _last_usec else 0.0
	_last_usec = now
	if passed <= 0.0 or passed > 0.5:
		return
	if _readout:
		_read_out(passed)
	if _held or _settled:
		return
	if _wait > 0.0:
		_wait -= passed
		return
	_time += passed
	_frames += 1
	if _time < WINDOW_S:
		return
	var fps := _frames / _time
	_time = 0.0
	_frames = 0
	if _before > 0.0 and fps < _before * WORTH:
		# The last step bought nothing: give the picture back and leave it alone.
		step -= 1
		_settled = true
		_apply()
		return
	_before = 0.0
	_slow = _slow + 1 if fps < SLOW_FPS else 0
	if _slow >= 2 and step < STEPS.size() - 1:
		_slow = 0
		_before = fps
		step += 1
		_wait = 1.0
		_apply()


func _apply() -> void:
	var root := get_tree().root
	var at: Dictionary = STEPS[step]
	root.scaling_3d_scale = scale_for(root.size, _budget * at.pixels)
	root.msaa_3d = _msaa if at.msaa else Viewport.MSAA_DISABLED
	if at.shadows > 0:
		RenderingServer.directional_shadow_atlas_set_size(at.shadows, true)
	for node in root.find_children("*", "WorldEnvironment", true, false):
		_finish(node, at.finish)
	for node in root.find_children("*", "CanvasLayer", true, false):
		_finish(node, at.finish)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment or node is ArenaFilm:
		# A new venue: wait for it to build, and set it to the step the last one reached.
		_wait = SETTLE_S
		_time = 0.0
		_frames = 0
		if not STEPS[step].finish:
			_finish.call_deferred(node, false)
		# The venue sets its own shadow map as it builds.
		if STEPS[step].shadows > 0:
			RenderingServer.directional_shadow_atlas_set_size.call_deferred(STEPS[step].shadows, true)


## Glow and the lens film. They are only ever taken away here: the next venue brings its own.
func _finish(node: Node, wanted: bool) -> void:
	if wanted or not is_instance_valid(node):
		return
	if node is WorldEnvironment and node.environment:
		node.environment.glow_enabled = false
	elif node is ArenaFilm:
		node.visible = false


func _show_readout() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_readout = Label.new()
	_readout.position = Vector2(70, 8)
	_readout.add_theme_font_size_override("font_size", 34)
	_readout.add_theme_color_override("font_outline_color", Color.BLACK)
	_readout.add_theme_constant_override("outline_size", 8)
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_readout)


func _read_out(passed: float) -> void:
	_readout_time += passed
	_readout_frames += 1
	if _readout_time < 0.5:
		return
	var view := Vector2(get_tree().root.size) * get_tree().root.scaling_3d_scale
	_readout.text = "%d fps  q%d  %dx%d" % [roundi(_readout_frames / _readout_time), step, view.x, view.y]
	_readout_time = 0.0
	_readout_frames = 0
