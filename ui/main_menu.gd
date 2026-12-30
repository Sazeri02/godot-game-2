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
const RestartButton := preload("res://ui/screens/restart_button.gd")
const PauseButton := preload("res://ui/screens/pause_button.gd")
const Rivals := preload("res://ui/rivals.gd")
const NextMarker := preload("res://ui/screens/next_marker.gd")
const FinishBanner := preload("res://ui/screens/finish_banner.gd")
const Daily := preload("res://ui/daily.gd")
const School := preload("res://levels/courses/school.gd")
const SchoolLesson := preload("res://ui/screens/school_lesson.gd")
const AwayScreen := preload("res://ui/screens/away_screen.gd")
const FreeRide := preload("res://ui/screens/free_ride.gd")
const Phone := preload("res://ui/phone.gd")
const HorsesScreen := preload("res://ui/screens/horses_screen.gd")
const PracticeScreen := preload("res://ui/screens/practice_screen.gd")
const RailFilm := preload("res://ui/rail_film.gd")
const FirstGo := preload("res://ui/screens/first_go.gd")
const Photographer := preload("res://ui/share/photographer.gd")
const FirstDay := preload("res://ui/screens/first_day.gd")
const Jumpoff := preload("res://ui/jumpoff.gd")
const RoundPicture := preload("res://ui/screens/round_picture.gd")
const Catch := preload("res://ui/catch_ride.gd")
const CatchCard := preload("res://ui/screens/catch_card.gd")
const WarmUp := preload("res://ui/screens/warm_up.gd")
const Challenge := preload("res://ui/share/challenge.gd")
const ChallengeCard := preload("res://ui/screens/challenge_card.gd")
const SendCard := preload("res://ui/screens/send_card.gd")
const Partnership := preload("res://ui/partnership.gd")
const PartnershipScreen := preload("res://ui/screens/partnership_screen.gd")
const RosetteWall := preload("res://ui/screens/rosette_wall.gd")
const Rosette := preload("res://ui/rosette.gd")
const Tack := preload("res://ui/tack.gd")
const TackRoom := preload("res://ui/screens/tack_room.gd")
const MODEL_PATH := "res://assets/horse/horse.tscn"
const TakeoffGuide := preload("res://gameplay/assist/takeoff_guide.gd")
## Gameplay's scenes. Until they exist, the round is a view of the course.
const HORSE_PATH := "res://gameplay/horse/horse.tscn"
const ROUND_STATE_PATH := "res://gameplay/scoring/round_state.tscn"
## The recording is complete this long after the finish.
const RECORDING_S := 1.6
## Seconds on the ground before the next go starts by itself.
const BACK_ON_S := 3.6

var arena: GrandPrixArena
var _camera: Camera3D
var _ui: CanvasLayer
var _track: MultiMeshInstance3D
var _orbit := 0.6
var _walking := false
## On the title screen a horse and rider stand in the ring.
var _portrait := false
var _stand_z := 14.0
var _drift := 0.0
## The other riders in the round being ridden.
var _field: Array = []
## The course being ridden.
var course := CourseData.new()
var _state: RoundState
var _horse: Node3D
var _hud: Hud
## The jump-off's class in the order they go, and the clock at each fence so far.
var _order: Array = []
var _splits: Array[float] = []
var _getting_up := -1.0  ## seconds since the fall, or -1 in the saddle


func _ready() -> void:
	RidingHelp.apply()
	Touch.apply()
	_ui = CanvasLayer.new()
	add_child(_ui)
	_ui.child_entered_tree.connect(_fade_in)
	add_child(Phone.new())
	if not Challenge.arrived().is_empty():
		show_challenge(Challenge.arrived())
	else:
		show_title()


func _process(delta: float) -> void:
	if _camera and _camera.current:
		_orbit += delta * 0.035
		if _portrait:
			# A slow drift, a few metres across and back.
			_drift += delta
			var aside := Vector3(sin(_drift * 0.07) * 1.5, 0, 0)
			_camera.position = Vector3(-3.6, 1.35, _stand_z + 6.6) + aside
			_camera.look_at(Vector3(-4.0, 1.62, _stand_z) + aside)
		elif _walking and _is_away():
			var from: Array = AwayScreen.WALK[AwayScreen.last]
			_camera.position = from[0] + Vector3(sin(_orbit * 0.6) * 2.5, 0.0, 0.0)
			_camera.look_at(from[1])
		elif _walking:
			_camera.position = Vector3(sin(_orbit * 0.6) * 10.0, 62.0, 33.0)
			_camera.look_at(Vector3(0, 0, 2))
		else:
			_camera.position = Vector3(sin(_orbit) * 34.0, 8.5, cos(_orbit) * 23.0)
			_camera.look_at(Vector3(sin(_orbit + 1.3) * 10.0, 1.0, 0))


## Screens ease in rather than snapping.
func _fade_in(node: Node) -> void:
	var control := node as Control
	if control:
		control.modulate.a = 0.0
		control.create_tween().tween_property(control, "modulate:a", 1.0, 0.22)


func start_first_day() -> void:
	course = Partnership.first_day()
	_load_arena()
	HorseRoster.chosen = HorseRoster.BRAMBLE
	TakeoffGuide.help = TakeoffGuide.Help.ZONE_AND_STRIDES
	Partnership.meet()
	var horse := _spawn_horse()
	var day := FirstDay.new()
	day.arena = arena
	day.horse = horse as HorseController
	day.finished.connect(_end_first_day, CONNECT_DEFERRED)
	_ui.add_child(day)
	_add_pause(start_first_day, func() -> void:
		Partnership.finish_opening()
		show_title())


## One card, then the menu, where her courses come first.
func _end_first_day() -> void:
	Partnership.finish_opening()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel())
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(UIKit.label("First time over the wall", 64, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.label("There's a jump-off on at seven.", 24))
	var next := UIKit.button("Carry on", true)
	next.pressed.connect(show_jumpoff)
	column.add_child(next)
	_ui.add_child(card)
	next.grab_focus.call_deferred()


func show_title() -> void:
	RidingHelp.apply()
	Catch.id = &""
	var kept := RailFilm.read()
	var ride := RailFilm.ride_in(kept)
	course = CourseData.from_dict(JSON.parse_string(kept.course)) if ride else Jumpoff.course()
	_load_arena()
	if ride:
		HorseRoster.chosen = HorseRoster.BRAMBLE
		Partnership.saddle_up(false)
		_spawn_horse(true)
		var film := RailFilm.new()
		arena.add_child(film)
		film.start.call_deferred(ride)
	else:
		_stand_horse(HorseRoster.BRAMBLE)
	var title := TitleScreen.new()
	title.ride_pressed.connect(show_jumpoff)
	title.catch_pressed.connect(show_catch)
	title.race_pressed.connect(show_race)
	title.away_pressed.connect(show_away)
	title.practice_pressed.connect(show_practice)
	title.horses_pressed.connect(show_horses)
	_ui.add_child(title)


## Six horses, straight across country from one church to the next. Everything about it is in race/.
func show_race() -> void:
	_clear_ui()
	if arena:
		arena.queue_free()
		arena = null
	var race := Race.new()
	add_child(race)
	var screen: CanvasLayer = preload("res://race/race_screen.gd").new()
	screen.race = race
	var camera := RaceCamera.new()
	race.add_child(camera)
	camera.follow(race.player)
	screen.camera = camera
	race.add_child(screen)
	var leave := func() -> void:
		get_tree().paused = false
		race.queue_free()
		show_title()
	screen.leave_pressed.connect(leave, CONNECT_DEFERRED)
	_add_pause(screen.begin.bind(false), leave)
	screen.begin()


## Bramble and whoever is next to her, by the rail of the evening ring.
func show_horses() -> void:
	course = Jumpoff.course()
	course.fences = []
	_load_arena()
	for gate: String in ["Start", "Finish"]:
		(arena.get_node("Course/" + gate) as Node3D).visible = false
	var screen := HorsesScreen.new()
	screen.arena = arena
	screen.ride_pressed.connect(func(id: StringName) -> void:
		if id == HorseRoster.BRAMBLE:
			show_jumpoff()
		else:
			show_catch(id))
	screen.story_pressed.connect(start_first_day)
	screen.back_pressed.connect(show_title)
	_ui.add_child(screen)


func show_practice() -> void:
	course = Jumpoff.course()
	course.fences = []
	_load_arena()
	for gate: String in ["Start", "Finish"]:
		(arena.get_node("Course/" + gate) as Node3D).visible = false
	_stand_horse(Career.horse())
	var practice := PracticeScreen.new()
	practice.free_pressed.connect(show_free_ride)
	practice.bramble_pressed.connect(show_partnership)
	practice.career_pressed.connect(show_career)
	practice.continue_pressed.connect(func(chosen: CourseData) -> void:
		course = chosen
		show_course_walk())
	practice.daily_pressed.connect(show_daily)
	practice.school_pressed.connect(show_lesson.bind(0))
	practice.rosettes_pressed.connect(show_rosettes)
	practice.tack_pressed.connect(show_tack_room)
	practice.back_pressed.connect(show_title)
	_ui.add_child(practice)


## Bramble stands behind the list of her courses.
func show_partnership() -> void:
	_load_arena()
	_stand_horse(HorseRoster.BRAMBLE)
	var list := PartnershipScreen.new()
	list.course_chosen.connect(func(chosen: CourseData) -> void:
		course = chosen
		show_course_walk())
	list.back_pressed.connect(show_practice)
	_ui.add_child(list)


func _is_jumpoff() -> bool:
	return course.id == "jumpoff-ring"


## Somebody has a horse and nobody to ride it.
func show_catch(id: StringName) -> void:
	Catch.id = id
	course = Jumpoff.course()
	course.fences = []
	_load_arena()
	for gate: String in ["Start", "Finish"]:
		(arena.get_node("Course/" + gate) as Node3D).visible = false
	var card := CatchCard.new()
	card.arena = arena
	card.ride_pressed.connect(start_warm_up)
	card.back_pressed.connect(show_title)
	_ui.add_child(card)


func start_warm_up() -> void:
	RidingHelp.apply()
	course = Catch.warm_up()
	_load_arena()
	Partnership.saddle_up(false)
	HorseWays.borrow(Catch.id)
	TakeoffGuide.help = TakeoffGuide.Help.NONE
	var horse := _spawn_horse(true)
	var warm := WarmUp.new()
	warm.arena = arena
	warm.horse = horse as HorseController
	warm.finished.connect(show_jumpoff, CONNECT_DEFERRED)
	_ui.add_child(warm)
	_add_pause(start_warm_up, show_title)
	_canter(horse)


## Straight into the ring, cantering. Who leads is said on the way to the first fence.
func show_jumpoff() -> void:
	course = Jumpoff.course()
	_order = Jumpoff.draw()
	start_round()


## Straight back in: the same ring, the fences up, the horse already cantering.
func _again() -> void:
	if not is_instance_valid(_state) or not is_instance_valid(_horse):
		start_round()
		return
	get_tree().paused = false
	_clear_ui()
	RidingHelp.apply()
	# One go each: starting over is another class. Before the start line it is not.
	if _state.phase == RoundState.Phase.RUNNING:
		Jumpoff.retire()
	if _state.phase != RoundState.Phase.WAITING_FOR_START:
		_order = Jumpoff.draw()
	_splits.clear()
	_add_pause(_again, _leave)
	_state.restart()
	_ring_hud(_state, _horse)
	_canter(_horse)


func _canter(horse: Node3D) -> void:
	var ridden := horse as HorseController
	HorseController.minds_the_rider = Jumpoff.green() if _is_jumpoff() else 0.0
	ridden.move_off()
	ridden.speed = ridden.tuning.canter_speed.y


func _on_split(jump: Dictionary, state: RoundState) -> void:
	if state.phase != RoundState.Phase.RUNNING or str(jump.quality) == "refused" or state.next_index == 0:
		return
	# After a stop in the double the first part is jumped again.
	_splits.resize(state.next_index - 1)
	_splits.append(state.time)


## Somebody's round came with the address: theirs is the one to beat.
func show_challenge(guest: Dictionary) -> void:
	course = Jumpoff.course()
	_load_arena()
	_walking = true
	var card := ChallengeCard.new()
	card.guest = guest
	# A time over other fences is no use to anybody.
	card.stale = guest.version != Jumpoff.VERSION
	Jumpoff.guest = {} if card.stale else guest
	card.go_pressed.connect(func() -> void:
		if guest.horse_id == HorseRoster.BRAMBLE:
			show_jumpoff()
		else:
			show_catch(guest.horse_id))
	card.learn_pressed.connect(start_first_day)
	card.menu_pressed.connect(func() -> void:
		Jumpoff.guest = {}
		show_title())
	_ui.add_child(card)


## A button on the card after a round, to send that round to somebody.
func _offer_send(card: Control, result: Dictionary) -> void:
	var extra := card.find_child("Extra", true, false)
	if not extra or result.get("eliminated", false):
		return
	var to: String = Jumpoff.visiting().get("name", "")
	var on := Catch.id if Catch.id else HorseRoster.BRAMBLE
	var send := UIKit.button("Send it back to %s" % to if to else "Send it to a friend")
	send.pressed.connect(func() -> void:
		var sending := SendCard.new()
		sending.entry = {"name": "", "horse": Challenge.horse_name(on), "horse_id": on,
			"faults": result.faults, "time": result.time, "splits": result.get("splits", [])}
		sending.course_version = Jumpoff.VERSION
		sending.ride = _state.recording
		sending.horse = _horse as HorseController
		sending.half_ring = course.ring
		sending.answering = to
		sending.back_pressed.connect(func() -> void:
			sending.queue_free()
			card.visible = true
			send.grab_focus())
		card.visible = false
		_ui.add_child(sending))
	extra.add_child(send)


## No card and no list after a fall. Any press, and a moment later without one, she is under you again.
func _back_on(state: RoundState) -> void:
	_getting_up = 0.0
	if is_instance_valid(_hud):
		_hud.off(("Tap" if Touch.in_use() else "Space") + " to get back on")
	while is_instance_valid(state) and state.phase == RoundState.Phase.FINISHED and _getting_up >= 0.0:
		await get_tree().process_frame
		if not get_tree().paused:
			_getting_up += get_process_delta_time()
		if _getting_up > BACK_ON_S:
			_mount()


func _mount() -> void:
	_getting_up = -1.0
	_again()


func _input(event: InputEvent) -> void:
	# Not in the first moment: that press was still meant for the horse.
	if _getting_up < 0.5 or get_tree().paused:
		return
	var touch := event as InputEventScreenTouch
	if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept") or event.is_action_pressed("restart_round") \
			or touch != null and touch.pressed and not _on_pause(touch.position):
		get_viewport().set_input_as_handled()
		_mount()


func _on_pause(at: Vector2) -> bool:
	return _ui.get_children().any(func(c: Node) -> bool: return c is PauseButton and (c as Control).get_global_rect().has_point(at))


func _finish_jumpoff(result: Dictionary, state: RoundState) -> void:
	if result.reason == "fall":
		Jumpoff.record(result, _order)
		_back_on(state)
		return
	var splits := _splits.duplicate()
	if not result.eliminated:
		splits.append(result.time)
	result.splits = splits
	var legs := Jumpoff.best_legs()
	var best := Jumpoff.best()
	Jumpoff.record(result, _order)
	var ahead := Jumpoff.to_beat(_order)
	if result.clear and (ahead.is_empty() or Jumpoff.beat(result, ahead)):
		get_tree().call_group("arena_life", "excite", 1.0)
	# Long enough to see the last rail settle, no longer.
	await get_tree().create_timer(1.1).timeout
	if not is_instance_valid(state) or state.phase != RoundState.Phase.FINISHED:
		return
	var room := get_viewport().get_visible_rect().size
	var photographer := Photographer.new()
	add_child(photographer)
	var picture: Image = await photographer.take(state.recording, _horse as HorseController, course.ring,
		Vector2i(roundi(900.0 * room.x / room.y), 900), 1.5)
	photographer.queue_free()
	if not is_instance_valid(state) or state.phase != RoundState.Phase.FINISHED:
		return
	_clear_ui()
	var card := RoundPicture.new()
	card.picture = picture
	card.order = _order
	card.result = result
	card.legs_before = legs
	card.best_before = best
	if Catch.id:
		card.owner_says = Catch.afterwards(result, (_horse as HorseController).ways)
	card.go_pressed.connect(_again)
	card.menu_pressed.connect(show_title)
	_ui.add_child(card)
	_offer_send(card, result)


## The ring and the away shows are ridden the same way: she canters by herself.
func _is_quick() -> bool:
	return _is_jumpoff() or _is_away()


func _is_hers() -> bool:
	return course.id.begins_with("trio-")


func show_free_ride() -> void:
	_load_arena()
	var list := FreeRide.new()
	list.course_chosen.connect(func(chosen: CourseData) -> void:
		course = chosen
		show_course_walk())
	list.back_pressed.connect(show_practice)
	_ui.add_child(list)


func _is_free() -> bool:
	return course.id.begins_with("free-") or _is_away()


## A town square, a beach and a frozen lake.
func show_away() -> void:
	_clear_ui()
	if arena:
		remove_child(arena)
		arena.queue_free()
		arena = null
	var screen := AwayScreen.new()
	screen.course_chosen.connect(func(chosen: CourseData) -> void:
		course = chosen
		show_course_walk())
	screen.back_pressed.connect(show_title)
	_ui.add_child(screen)


func _is_away() -> bool:
	return course.id.begins_with("away-")


func show_career() -> void:
	_load_arena()
	var map := CareerMap.new()
	map.course_chosen.connect(func(chosen: CourseData) -> void:
		course = chosen
		show_course_walk())
	map.back_pressed.connect(show_practice)
	_ui.add_child(map)


func show_rosettes() -> void:
	_load_arena()
	var wall := RosetteWall.new()
	wall.back_pressed.connect(show_practice)
	_ui.add_child(wall)


## The player's horse, in the player's outfit, behind the menu.
func _stand_horse(horse: StringName) -> void:
	var model := (load(MODEL_PATH) as PackedScene).instantiate() as HorseModel
	_stand_z = 3.0 if course.venue == "evening" else 14.0
	model.position = Vector3(-2.6, 0, _stand_z)
	model.rotation_degrees.y = -68
	arena.add_child(model)
	model.wear(horse)
	Tack.dress(arena)
	_portrait = true
	_camera.fov = 33


## A horse stands by the grandstand to be dressed.
func show_tack_room() -> void:
	_load_arena()
	var model := (load(MODEL_PATH) as PackedScene).instantiate() as HorseModel
	model.position = Vector3(0, 0, 12)
	model.rotation_degrees.y = 100
	arena.add_child(model)
	model.wear(Career.horse())
	Tack.dress(arena)
	var shot := Camera3D.new()
	shot.fov = 40
	arena.add_child(shot)
	# The horse stands right of centre, clear of the card.
	shot.position = Vector3(-1.3, 1.8, 18.2)
	shot.look_at(Vector3(-1.3, 1.2, 12))
	shot.make_current()
	var room := TackRoom.new()
	room.changed.connect(Tack.dress.bind(arena))
	room.back_pressed.connect(show_practice)
	_ui.add_child(room)


func show_daily() -> void:
	course = Daily.course(Daily.today())
	show_course_walk()


## The riding school: its lessons, then a first round with the clock.
func show_lesson(index: int) -> void:
	if index >= School.LESSONS.size():
		course = School.round_course()
		start_round()
		return
	course = School.lesson(index)
	_load_arena()
	HorseRoster.chosen = HorseRoster.JUNIPER
	TakeoffGuide.help = TakeoffGuide.Help.ZONE_AND_STRIDES
	Partnership.saddle_up(false)
	var horse := _spawn_horse()
	var lesson := SchoolLesson.new()
	lesson.index = index
	lesson.arena = arena
	lesson.horse = horse
	lesson.passed.connect(show_lesson.bind(index + 1), CONNECT_DEFERRED)
	var gauge := StrideGauge.new()
	gauge.setup(horse)
	_ui.add_child(gauge)
	_ui.add_child(lesson)
	_add_pause(show_lesson.bind(index), show_title)


## `against_clock` switches on the quicker riding before she is in the ring.
func _spawn_horse(against_clock := false) -> Node3D:
	var horse := (load(HORSE_PATH) as PackedScene).instantiate() as Node3D
	horse.transform = arena.spawn_transform()
	if against_clock and "hot" in horse:
		horse.set("hot", true)
	arena.add_child(horse)
	Tack.dress(horse)
	return horse


func _add_pause(retry: Callable, leave: Callable) -> void:
	var pause := PauseMenu.new()
	pause.against_clock = _is_jumpoff()
	pause.retry_pressed.connect(retry)
	pause.title_pressed.connect(leave)
	var tap := PauseButton.new()
	tap.pressed.connect(pause.toggle)
	# Nothing shows through from behind it.
	pause.visibility_changed.connect(func() -> void:
		if is_instance_valid(_hud):
			_hud.visible = not pause.visible)
	_ui.add_child(tap)
	_ui.add_child(pause)


func _is_daily() -> bool:
	return course.id.begins_with("daily-")


func _daily_day() -> int:
	return int(course.id.get_slice("-", 1))


func _daily_note() -> String:
	var ranked := Daily.ranked(_daily_day())
	if ranked.is_empty():
		return "First round today counts. Riding help shows the box only."
	var score := "eliminated" if ranked.eliminated else "%d faults, %s s" % [ranked.faults, UIKit.clock(ranked.time)]
	return "Today's round is in: %s. This one is practice." % score


func _in_career() -> bool:
	return Career.index_of(course.id) >= 0


## Back out of a course to wherever it was chosen from.
func _leave() -> void:
	if _is_jumpoff():
		if is_instance_valid(_state) and _state.phase == RoundState.Phase.RUNNING:
			Jumpoff.retire()
		show_title()
	elif _in_career():
		show_career()
	elif _is_away():
		show_away()
	elif _is_free():
		show_free_ride()
	elif _is_hers():
		show_partnership()
	else:
		show_practice()


func show_course_walk() -> void:
	_load_arena()
	_walking = true
	_draw_track()
	var walk := CourseWalk.new()
	walk.course = course
	walk.quick = _is_quick()
	if _is_daily():
		walk.note = _daily_note()
	elif _is_hers():
		var about := Partnership.about(course.id)
		var lesson: String = about.get("lesson_touch", about.lesson) if Touch.in_use() else about.lesson
		walk.note = "%s\n%s" % [about.trick, lesson]
	walk.bell_pressed.connect(start_round)
	walk.back_pressed.connect(_leave)
	_ui.add_child(walk)


func start_round(jump_off := false) -> void:
	_load_arena()
	HorseRoster.chosen = Career.horse() if _in_career() or _is_free() else HorseRoster.JUNIPER
	if _is_hers():
		HorseRoster.chosen = HorseRoster.BRAMBLE
	if _is_quick():
		HorseRoster.chosen = HorseRoster.BRAMBLE
	Partnership.saddle_up(_is_hers() or _is_quick() and not Catch.id, course.venue)
	if _is_jumpoff() and Catch.id:
		HorseWays.borrow(Catch.id)
	RidingHelp.apply()
	if jump_off:
		# The obstacles left out leave the ring, so there is no doubt which they are.
		for fence in arena.fences.duplicate():
			if fence.number in Career.dropped(course.id):
				arena.fences.erase(fence)
				fence.get_parent().remove_child(fence)
				fence.queue_free()
	if _is_daily():
		TakeoffGuide.help = TakeoffGuide.Help.ZONE
	var horse: Node3D
	if ResourceLoader.exists(HORSE_PATH):
		horse = _spawn_horse(_is_quick())
	var state: RoundState
	if ResourceLoader.exists(ROUND_STATE_PATH):
		state = (load(ROUND_STATE_PATH) as PackedScene).instantiate()
		arena.add_child(state)
	_state = state
	_horse = horse
	_add_pause(_again if _is_jumpoff() else start_round.bind(jump_off), _leave)
	# Deferred so that the judge has found the horse when the bell goes.
	_ring.call_deferred(state, horse, jump_off)


func _ring(state: RoundState, horse: Node3D, jump_off: bool) -> void:
	if state and jump_off:
		state.ghost = RideRecording.load_from(_ghost_path())
		var fences: Array[Node3D] = []
		fences.assign(arena.fences)
		state.start_jump_off(fences, course.without(Career.dropped(course.id)).time_allowed_s())
	elif state:
		if _is_daily():
			state.ghost = RideRecording.load_from(_ghost_path())
		state.start_course()
	var allowed: float = state.time_allowed if state else arena.time_allowed_s
	_field = []
	var leader := 0.0
	var ridden := course.without(Career.dropped(course.id)) if jump_off else course
	if _is_daily():
		# No rivals without a server: the rider's own best clear round is the one to beat.
		if state and state.ghost and state.ghost.result.get("faults", 1) == 0:
			leader = state.ghost.result.time
	elif _is_jumpoff():
		if _order.is_empty():
			_order = Jumpoff.draw()
		_splits.clear()
		if state:
			state.jump_result.connect(_on_split.bind(state))
	elif course.id != "school-round" and not _is_hers():
		_field = Rivals.field(allowed, jump_off)
		leader = _field[0].time
	var hud := _ring_hud(state, horse, allowed, leader, ridden)
	# Say where we are as the bell goes; a jump-off says what changed instead.
	if not jump_off and not _is_jumpoff():
		hud.flash(course.title)
	if jump_off:
		hud.flash("Jump-off, against the clock. Fences %s are out." % " and ".join(Career.dropped(course.id).map(str)))
	# Away at the bell: nobody should have to find the gait keys to begin.
	if horse:
		(horse as HorseController).move_off()
		if _is_quick():
			_canter(horse)
	if state:
		state.round_finished.connect(_on_finished.bind(state))
		# The arena art carries the sound; the bell is the one thing it cannot hear.
		var audio := arena.find_child("Audio", true, false)
		if audio and audio.has_method("ring_bell"):
			audio.ring_bell()


func _ring_hud(state: RoundState, horse: Node3D, allowed := 0.0, leader := 0.0, ridden: CourseData = null) -> Hud:
	if not ridden:
		ridden = course
		allowed = state.time_allowed
	var hud := Hud.new()
	hud.setup(state, allowed, course.obstacle_count(), leader, _marks(ridden))
	if _is_jumpoff():
		var ahead := Jumpoff.to_beat(_order)
		hud.quiet = true
		hud.checks = Jumpoff.checks(ahead)
		if not ahead.is_empty():
			hud.to_beat = UIKit.clock(ahead.time) if ahead.faults == 0 else "%d in %s" % [ahead.faults, UIKit.clock(ahead.time)]
		var again := RestartButton.new()
		again.watch(state)
		again.pressed.connect(_again, CONNECT_DEFERRED)
		_ui.add_child(again)
	_ui.add_child(hud)
	_ui.move_child(hud, 0)
	if _is_jumpoff():
		hud.flash(Jumpoff.called(_order), 3.5)
	if horse and not _is_quick():
		var gauge := StrideGauge.new()
		gauge.setup(horse)
		_ui.add_child(gauge)
		_ui.move_child(gauge, 1)
	# In the jump-off the arrow goes once the course is known.
	if horse and _is_quick():
		var told := FirstGo.new()
		told.horse = horse as HorseController
		told.judge = state
		_ui.add_child(told)
	if horse and (not _is_jumpoff() or Jumpoff.best() == 0.0):
		var marker := NextMarker.new()
		marker.horse = horse as HorseController
		_ui.add_child(marker)
		_ui.move_child(marker, 0)
	if horse and horse.has_signal("saved") and not horse.is_connected("saved", _say_saved):
		horse.connect("saved", _say_saved)
		horse.connect("patted", _say_patted)
	_hud = hud
	return hud


func _say_saved(_fence: Variant) -> void:
	if is_instance_valid(_hud):
		_hud.flash("She saved you")


## In the jump-off the pat is seen, not announced.
func _say_patted() -> void:
	if is_instance_valid(_hud) and not _is_jumpoff():
		_hud.flash("Good girl")


## How far along the track each obstacle stands, 0 to 1, by obstacle number.
func _marks(ridden: CourseData) -> Array[float]:
	var line := ridden.track()
	var length := line.get_baked_length()
	var out: Array[float] = []
	out.resize(course.obstacle_count())
	var along := 0.0
	for fence: Dictionary in ridden.fences:
		# Forwards only, where the track passes a fence twice.
		var nearest := INF
		var at := along
		var probe := along
		while probe <= length:
			var gap := line.sample_baked(probe).distance_to(fence.position)
			if gap < nearest:
				nearest = gap
				at = probe
			if nearest < 2.0 and gap > 6.0:
				break
			probe += 1.0
		along = at
		out[fence.number - 1] = along / length
	return out


## Scores the round once: the verdict over the ride-out, then the card.
func _on_finished(result: Dictionary, state: RoundState) -> void:
	var jump_off: bool = result.get("jump_off", false)
	var allowed: float = result.get("time_allowed", arena.time_allowed_s)
	if course.id == "school-round":
		_finish_school(result)
		return
	if _is_jumpoff():
		_finish_jumpoff(result, state)
		return
	var card := {"result": result, "stars": -1, "jump_off": false, "replay": false, "note": "", "tag": ""}
	result.horse = HorseRoster.ABOUT[HorseRoster.chosen].name
	card.standings = [] if _is_hers() else Rivals.placed(_field, result)
	var place: int = 1 + card.standings.find_custom(func(e: Dictionary) -> bool: return e.you)
	if _in_career():
		if jump_off:
			# The third star is for winning.
			var won: bool = card.standings[0].you and not result.eliminated
			Career.record(course.id, {"faults": 0, "time": 0.0 if won else INF}, allowed)
			# A lost jump-off takes nothing from the first round's stars.
			card.stars = Career.stars(course.id)
		elif Career.has_jump_off(course.id):
			card.stars = Career.record(course.id, result, allowed, 2)
			card.jump_off = result.get("clear", false)
		else:
			card.stars = Career.record(course.id, result, allowed)
		Career.record_rosettes(course.id, card.standings, result.get("clear", false))
		if Career.record_best(course.id + ("-jumpoff" if jump_off else ""), result):
			card.tag = "New personal best"
		card.note = "\n".join([Tack.next_reward(), Career.next_reward()].filter(func(s: String) -> bool: return not s.is_empty()))
	elif _is_hers():
		# No places or stars here: what matters is what passed between the two of you.
		if not result.eliminated:
			Partnership.finish(course.id)
		card.note = "\n".join(Partnership.story())
	elif _is_daily():
		# Nobody else's rounds are known without a server.
		card.standings = []
		card.note = "That's your round for today." if Daily.record(_daily_day(), result) else _daily_note()
	if not result.eliminated and not _is_daily() and not _is_hers():
		card.tag = "%s of %d%s" % [_ordinal(place), card.standings.size(),
			"" if card.tag.is_empty() else ", " + card.tag]
	card.hook = "" if _is_hers() else _near_miss(result, card.standings, place)
	var banner := _banner(result, card, place, jump_off)
	await banner.done
	if not is_instance_valid(state) or not is_instance_valid(banner):
		return
	var waited: float = banner._age
	var screen := show_result(card)
	if waited < RECORDING_S:
		await get_tree().create_timer(RECORDING_S - waited).timeout
	if not is_instance_valid(state) or not is_instance_valid(screen):
		return
	if jump_off or _is_daily():
		_keep_ghost(state.recording)
	card.replay = true
	screen.offer_replay()
	screen.replay_pressed.connect(_watch.bind(state, card))


## How close it was, to send the rider straight back out.
func _near_miss(result: Dictionary, standings: Array, place: int) -> String:
	if result.eliminated:
		return ""
	if result.faults > 0:
		if result.faults == 4 and result.get("time_faults", 0) == 0:
			return "One fence from a clear round"
		if result.get("jumping_faults", 0) == 0:
			return "%.2f s over the time from a clear round" % (result.time - result.time_allowed)
	elif place > 1:
		var ahead: Dictionary = standings[place - 2]
		return "%.2f s behind %s" % [result.time - ahead.time, ahead.name]
	return ""


func _banner(result: Dictionary, card: Dictionary, place: int, jump_off: bool) -> FinishBanner:
	for child in _ui.get_children():
		# The gauge shows itself again each frame, so fade these out instead of hiding them.
		if child is Hud or child is StrideGauge or child is PauseButton or child is NextMarker:
			child.modulate.a = 0.0
		if child is NextMarker:
			child.queue_free()
	var banner := FinishBanner.new()
	banner.happy = result.get("clear", false)
	if result.eliminated:
		banner.headline = "Eliminated"
		banner.line = "R to go again"
	else:
		banner.headline = "Clear round" if banner.happy else "%d faults" % result.faults
		if jump_off and place == 1:
			banner.headline = "You win"
			banner.happy = true
		banner.line = "%s s" % UIKit.clock(result.time)
		if not card.tag.is_empty():
			banner.line += ", " + card.tag
	_ui.add_child(banner)
	if banner.happy:
		get_tree().call_group("arena_life", "excite", 1.0)
	return banner


func _ordinal(n: int) -> String:
	var tail: String = "th" if n % 100 in [11, 12, 13] else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, tail]


func show_result(card: Dictionary) -> ResultScreen:
	_clear_ui()
	var screen := ResultScreen.new()
	screen.setup(card.result, card.standings)
	screen.stars = card.stars
	screen.has_jump_off = card.jump_off
	screen.note = card.get("note", "")
	screen.tag = card.get("tag", "")
	screen.hook = card.get("hook", "")
	if _is_free():
		screen.back_label = "Free ride"
	elif _is_hers():
		screen.back_label = "Bramble"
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


## The school's round ends with its rosette and no leaderboard.
func _finish_school(result: Dictionary) -> void:
	_clear_ui()
	var won: bool = not result.eliminated
	if won:
		Career.finish_school()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel(0.96))
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(UIKit.caption("Riding school"))
	column.add_child(UIKit.label("School's done" if won else "Not this time", 54, UIKit.INK, UIKit.HEAD))
	if won:
		var rosette := Rosette.make(Rosette.CLEAR, "✓", 110.0)
		rosette.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(rosette)
	var next := UIKit.button("Jump-off" if won else "Ride it again", true)
	next.pressed.connect(show_jumpoff if won else start_round)
	column.add_child(next)
	var back := UIKit.button("Main menu")
	back.pressed.connect(show_title)
	column.add_child(back)
	_ui.add_child(card)
	next.grab_focus.call_deferred()


## TV cameras take over the arena, then a fresh one comes back with the card.
func _watch(state: RoundState, card: Dictionary) -> void:
	_clear_ui()
	var replay := RoundReplay.new()
	arena.add_child(replay)
	var skip := UIKit.button("Skip replay")
	skip.position = Vector2(36, 36)
	skip.pressed.connect(replay.skip)
	_ui.add_child(skip)
	# The arena and the judge stay, so that the round can be watched again.
	replay.finished.connect(func() -> void:
		replay.queue_free()
		_camera.make_current()
		var screen := show_result(card)
		screen.offer_replay()
		screen.replay_pressed.connect(_watch.bind(state, card)), CONNECT_DEFERRED)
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
			func(c: Node) -> bool: return c is CatchCard or c is WarmUp or c is TitleScreen or c is PracticeScreen or c is FirstDay or c is CareerMap or c is FreeRide or c is PartnershipScreen or c is RosetteWall or c is TackRoom or c is HorsesScreen or c is SendCard or c is ChallengeCard):
		get_viewport().set_input_as_handled()
		if _is_jumpoff():
			_again()
		else:
			start_round()


func _clear_ui() -> void:
	for child in _ui.get_children():
		_ui.remove_child(child)
		child.queue_free()


## A fresh arena each time puts every pole back.
func _load_arena() -> void:
	_clear_ui()
	_walking = false
	_portrait = false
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
	_camera.fov = 55
	_camera.make_current()


## The rider's line, dashed on the sand.
func _draw_track() -> void:
	var curve := course.track()
	var dash := BoxMesh.new()
	dash.size = Vector3(0.22, 0.02, 0.9)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(0.10, 0.16, 0.34) if course.venue == "lake" else UIKit.CHALK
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
		label.font = UIKit.HEAD
		label.font_size = 96
		label.pixel_size = 0.022
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.modulate = UIKit.INK
		label.outline_modulate = UIKit.DARK
		label.outline_size = 24
		label.position = fence.position + Vector3(0, 3.6, 0)
		arena.add_child(label)
