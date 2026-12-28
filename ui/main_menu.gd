## The game's flow: title -> course walk -> round -> result.
extends Node

const Career := preload("res://ui/career.gd")
const CareerMap := preload("res://ui/screens/career_map.gd")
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
## The recording is complete this long after the finish.
const RECORDING_S := 1.6

var arena: GrandPrixArena
var _camera: Camera3D
var _ui: CanvasLayer
var _track: MultiMeshInstance3D
var _orbit := 0.6
var _walking := false
## The course being ridden.
var course := CourseData.new()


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
	course = CourseData.new()
	_load_arena()
	var title := TitleScreen.new()
	title.ride_pressed.connect(show_course_walk)
	title.career_pressed.connect(show_career)
	_ui.add_child(title)


func show_career() -> void:
	_load_arena()
	var map := CareerMap.new()
	map.course_chosen.connect(func(chosen: CourseData) -> void:
		course = chosen
		show_course_walk())
	map.back_pressed.connect(show_title)
	_ui.add_child(map)


func _in_career() -> bool:
	return Career.index_of(course.id) >= 0


## Back out of a course to wherever it was chosen from.
func _leave() -> void:
	if _in_career():
		show_career()
	else:
		show_title()


func show_course_walk() -> void:
	_load_arena()
	_walking = true
	_draw_track()
	var walk := CourseWalk.new()
	walk.course = course
	walk.bell_pressed.connect(start_round)
	walk.back_pressed.connect(_leave)
	_ui.add_child(walk)


func start_round(jump_off := false) -> void:
	_load_arena()
	HorseRoster.chosen = Career.horse() if _in_career() else HorseRoster.JUNIPER
	var horse: Node3D
	if ResourceLoader.exists(HORSE_PATH):
		horse = (load(HORSE_PATH) as PackedScene).instantiate() as Node3D
		horse.transform = arena.spawn_transform()
		arena.add_child(horse)
	var state: RoundState
	if ResourceLoader.exists(ROUND_STATE_PATH):
		state = (load(ROUND_STATE_PATH) as PackedScene).instantiate()
		arena.add_child(state)
	var pause := PauseMenu.new()
	pause.retry_pressed.connect(start_round.bind(jump_off))
	pause.title_pressed.connect(_leave)
	var tap := PauseButton.new()
	tap.pressed.connect(pause.toggle)
	_ui.add_child(tap)
	_ui.add_child(pause)
	# Deferred so that the judge has found the horse when the bell goes.
	_ring.call_deferred(state, horse, jump_off)


func _ring(state: RoundState, horse: Node3D, jump_off: bool) -> void:
	if state and jump_off:
		state.ghost = RideRecording.load_from(_ghost_path())
		var fences: Array[Node3D] = []
		for fence in arena.fences:
			if not fence.number in Career.DROPPED:
				fences.append(fence)
		state.start_jump_off(fences)
	elif state:
		state.start_course()
	var hud := Hud.new()
	hud.setup(state, state.time_allowed if state else arena.time_allowed_s, course.obstacle_count())
	_ui.add_child(hud)
	_ui.move_child(hud, 0)
	if horse:
		var gauge := StrideGauge.new()
		gauge.setup(horse)
		_ui.add_child(gauge)
		_ui.move_child(gauge, 1)
	if state:
		state.round_finished.connect(_on_finished.bind(state))
		# The arena art carries the sound; the bell is the one thing it cannot hear.
		var audio := arena.find_child("Audio", true, false)
		if audio and audio.has_method("ring_bell"):
			audio.ring_bell()


## Scores the round once, then shows the card.
func _on_finished(result: Dictionary, state: RoundState) -> void:
	var jump_off: bool = result.get("jump_off", false)
	var allowed: float = result.get("time_allowed", arena.time_allowed_s)
	var card := {"result": result, "stars": -1, "jump_off": false, "replay": false}
	card.standings = Rivals.jump_off(result, allowed) if jump_off else Rivals.standings(result, allowed)
	if _in_career():
		if jump_off:
			# The third star is for winning.
			var won: bool = card.standings[0].you and not result.eliminated
			card.stars = Career.record(course.id, {"faults": 0, "time": 0.0 if won else INF}, allowed)
		elif Career.has_jump_off(course.id):
			card.stars = Career.record(course.id, result, allowed, 2)
			card.jump_off = result.get("clear", false)
		else:
			card.stars = Career.record(course.id, result, allowed)
	var screen := show_result(card)
	await get_tree().create_timer(RECORDING_S).timeout
	if not is_instance_valid(state) or not is_instance_valid(screen):
		return
	if jump_off:
		_keep_ghost(state.recording)
	card.replay = true
	screen.offer_replay()
	screen.replay_pressed.connect(_watch.bind(state, card))


func show_result(card: Dictionary) -> ResultScreen:
	_clear_ui()
	var screen := ResultScreen.new()
	screen.setup(card.result, card.standings)
	screen.stars = card.stars
	screen.has_jump_off = card.jump_off
	screen.retry_pressed.connect(start_round)
	screen.jump_off_pressed.connect(start_round.bind(true))
	screen.title_pressed.connect(_leave)
	var index := Career.index_of(course.id)
	if index >= 0:
		screen.has_next = index + 1 < Career.courses().size() and Career.is_open(index + 1)
		screen.next_pressed.connect(func() -> void:
			course = Career.courses()[index + 1]
			show_course_walk())
	_ui.add_child(screen)
	return screen


## TV cameras take over the arena, then a fresh one comes back with the card.
func _watch(state: RoundState, card: Dictionary) -> void:
	_clear_ui()
	var replay := RoundReplay.new()
	arena.add_child(replay)
	var skip := UIKit.button("Skip replay")
	skip.position = Vector2(36, 36)
	skip.pressed.connect(replay.skip)
	_ui.add_child(skip)
	replay.finished.connect(func() -> void:
		_load_arena()
		show_result(card), CONNECT_DEFERRED)
	replay.play(state)


func _ghost_path() -> String:
	return "user://ghost_%s.ride" % course.id


## The fastest round with the fewest faults is the one to beat.
func _keep_ghost(recording: RideRecording) -> void:
	if not recording or recording.result.get("eliminated", false):
		return
	var best := RideRecording.load_from(_ghost_path())
	if not best or recording.result.faults < best.result.faults \
			or (recording.result.faults == best.result.faults and recording.result.time < best.result.time):
		recording.save(_ghost_path())


func _unhandled_input(event: InputEvent) -> void:
	# Restart is instant, from the saddle or the result card.
	if event.is_action_pressed("restart_round") and not _walking and not _ui.get_children().any(
			func(c: Node) -> bool: return c is TitleScreen or c is CareerMap):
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
	arena.data = course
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
	var curve := course.track()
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
