## Root of the game: title -> round -> result.
extends Node

const ArenaScene := preload("res://levels/arena/grand_prix_arena.tscn")
const TitleScreen := preload("res://ui/screens/title_screen.gd")
const Hud := preload("res://ui/screens/hud.gd")
const ResultScreen := preload("res://ui/screens/result_screen.gd")
const PauseMenu := preload("res://ui/screens/pause_menu.gd")
## Gameplay's horse. Until it exists, the round shows a fly-over of the course.
const HORSE_PATH := "res://gameplay/horse/horse.tscn"

var arena: GrandPrixArena
var _camera: Camera3D
var _ui: CanvasLayer
var _orbit := 0.6


func _ready() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	show_title()


func _process(delta: float) -> void:
	if _camera and _camera.current:
		_orbit += delta * 0.035
		_camera.position = Vector3(sin(_orbit) * 34.0, 8.5, cos(_orbit) * 23.0)
		_camera.look_at(Vector3(sin(_orbit + 1.3) * 10.0, 1.0, 0))


func show_title() -> void:
	_load_arena()
	var title := TitleScreen.new()
	title.ride_pressed.connect(start_round)
	_ui.add_child(title)


func start_round() -> void:
	_load_arena()
	var horse: Node3D
	if ResourceLoader.exists(HORSE_PATH):
		horse = (load(HORSE_PATH) as PackedScene).instantiate() as Node3D
		horse.transform = arena.spawn_transform()
		arena.add_child(horse)
	# Only look inside this arena: the one being replaced is not freed yet.
	var state: Node
	for node in get_tree().get_nodes_in_group("round_state"):
		if arena.is_ancestor_of(node):
			state = node
	var hud := Hud.new()
	hud.setup(state, arena.time_allowed_s, arena.fences.size())
	_ui.add_child(hud)
	var pause := PauseMenu.new()
	pause.retry_pressed.connect(start_round)
	pause.title_pressed.connect(show_title)
	_ui.add_child(pause)
	if state:
		state.round_finished.connect(_on_finished)


func _on_finished(result: Dictionary) -> void:
	for child in _ui.get_children():
		child.queue_free()
	var screen := ResultScreen.new()
	screen.setup(result)
	screen.retry_pressed.connect(start_round)
	screen.title_pressed.connect(show_title)
	_ui.add_child(screen)


## A fresh arena each time puts every pole back.
func _load_arena() -> void:
	for child in _ui.get_children():
		child.queue_free()
	if arena:
		arena.queue_free()
	arena = ArenaScene.instantiate()
	add_child(arena)
	if not _camera:
		_camera = Camera3D.new()
		_camera.fov = 55
		_camera.far = 500
		add_child(_camera)
	_camera.make_current()
