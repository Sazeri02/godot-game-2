## The game's flow: title -> course walk -> round -> result.
extends Node

const Course := preload("res://levels/courses/grand_prix_01.gd")
const ArenaScene := preload("res://levels/arena/grand_prix_arena.tscn")
const TitleScreen := preload("res://ui/screens/title_screen.gd")
const CourseWalk := preload("res://ui/screens/course_walk.gd")
const Hud := preload("res://ui/screens/hud.gd")
const StrideGauge := preload("res://ui/screens/stride_gauge.gd")
const ResultScreen := preload("res://ui/screens/result_screen.gd")
const PauseMenu := preload("res://ui/screens/pause_menu.gd")
const RidingHelp := preload("res://ui/riding_help.gd")
const Touch := preload("res://ui/touch.gd")
const PauseButton := preload("res://ui/screens/pause_button.gd")
const Rivals := preload("res://ui/rivals.gd")
## Gameplay's scenes. Until they exist, the round is a view of the course.
const HORSE_PATH := "res://gameplay/horse/horse.tscn"
const ROUND_STATE_PATH := "res://gameplay/scoring/round_state.tscn"

var arena: GrandPrixArena
var _camera: Camera3D
var _ui: CanvasLayer
var _track: MultiMeshInstance3D
var _orbit := 0.6
var _walking := false


func _ready() -> void:
	RidingHelp.apply()
	Touch.apply()
	_ui = CanvasLayer.new()
	add_child(_ui)
	show_title()


func _process(delta: float) -> void:
	if _camera and _camera.current:
		_orbit += delta * 0.035
		if _walking:
			_camera.position = Vector3(sin(_orbit * 0.6) * 10.0, 62.0, 33.0)
			_camera.look_at(Vector3(0, 0, 2))
		else:
			_camera.position = Vector3(sin(_orbit) * 34.0, 8.5, cos(_orbit) * 23.0)
			_camera.look_at(Vector3(sin(_orbit + 1.3) * 10.0, 1.0, 0))


func show_title() -> void:
	_load_arena()
	var title := TitleScreen.new()
	title.ride_pressed.connect(show_course_walk)
	_ui.add_child(title)


func show_course_walk() -> void:
	_load_arena()
	_walking = true
	_draw_track()
	var walk := CourseWalk.new()
	walk.bell_pressed.connect(start_round)
	_ui.add_child(walk)


func start_round() -> void:
	_load_arena()
	var horse: Node3D
	if ResourceLoader.exists(HORSE_PATH):
		horse = (load(HORSE_PATH) as PackedScene).instantiate() as Node3D
		horse.transform = arena.spawn_transform()
		arena.add_child(horse)
	var state: Node
	if ResourceLoader.exists(ROUND_STATE_PATH):
		state = (load(ROUND_STATE_PATH) as PackedScene).instantiate()
		arena.add_child(state)
	var hud := Hud.new()
	hud.setup(state, arena.time_allowed_s, Course.obstacle_count())
	_ui.add_child(hud)
	if horse:
		var gauge := StrideGauge.new()
		gauge.setup(horse)
		_ui.add_child(gauge)
	var pause := PauseMenu.new()
	pause.retry_pressed.connect(start_round)
	pause.title_pressed.connect(show_title)
	var tap := PauseButton.new()
	tap.pressed.connect(pause.toggle)
	_ui.add_child(tap)
	_ui.add_child(pause)
	if state:
		state.round_finished.connect(show_result)
		state.start_course()
		# The arena art carries the sound; the bell is the one thing it cannot hear.
		var audio := arena.find_child("Audio", true, false)
		if audio and audio.has_method("ring_bell"):
			audio.ring_bell()


func show_result(result: Dictionary) -> void:
	_clear_ui()
	var screen := ResultScreen.new()
	screen.setup(result, Rivals.standings(result, arena.time_allowed_s))
	screen.retry_pressed.connect(start_round)
	screen.title_pressed.connect(show_title)
	_ui.add_child(screen)


func _unhandled_input(event: InputEvent) -> void:
	# Restart is instant, from the saddle or the result card.
	if event.is_action_pressed("restart_round") and not _walking and not _ui.get_children().any(
			func(c: Node) -> bool: return c is TitleScreen):
		get_viewport().set_input_as_handled()
		start_round()


func _clear_ui() -> void:
	for child in _ui.get_children():
		_ui.remove_child(child)
		child.queue_free()


## A fresh arena each time puts every pole back.
func _load_arena() -> void:
	_clear_ui()
	_walking = false
	if arena:
		# Out of the tree at once, so group lookups only find the new one.
		remove_child(arena)
		arena.queue_free()
	arena = ArenaScene.instantiate()
	add_child(arena)
	_track = null
	if not _camera:
		_camera = Camera3D.new()
		_camera.fov = 55
		_camera.far = 500
		add_child(_camera)
	_camera.make_current()


## The rider's line, dashed on the sand.
func _draw_track() -> void:
	var curve := Course.track()
	var dash := BoxMesh.new()
	dash.size = Vector3(0.22, 0.02, 0.9)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = UIKit.IVORY
	dash.material = paint
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = dash
	var count := int(curve.get_baked_length() / 1.8)
	multi.instance_count = count
	for i in count:
		multi.set_instance_transform(i, curve.sample_baked_with_rotation(i * 1.8 + 0.5).translated(Vector3(0, 0.03, 0)))
	_track = MultiMeshInstance3D.new()
	_track.multimesh = multi
	arena.add_child(_track)
	for fence in arena.fences:
		var label := Label3D.new()
		label.text = str(fence.number) + fence.element
		label.font = UIKit.SANS_BOLD
		label.font_size = 96
		label.pixel_size = 0.022
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.modulate = UIKit.NAVY
		label.outline_modulate = UIKit.IVORY
		label.outline_size = 24
		label.position = fence.position + Vector3(0, 3.6, 0)
		arena.add_child(label)
