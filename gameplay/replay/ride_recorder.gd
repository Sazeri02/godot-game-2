class_name RideRecorder
extends Node
## Writes down a round as it is ridden. The judge owns one and starts it with the bell.

## The horse's signals that make sound or dust, so a replay can send them again.
const ONE_ARGUMENT: Array[StringName] = [&"landed", &"rail_rubbed", &"rail_knocked", &"saved"]
const TWO_ARGUMENTS: Array[StringName] = [&"footfall", &"took_off", &"refused", &"noticed"]
const NO_ARGUMENTS: Array[StringName] = [&"patted", &"eased"]
const LONGEST := 180 * RideRecording.TICKS_PER_SECOND

var recording: RideRecording

var _horse: HorseController
var _fences: Array[Node] = []
var _rails: Array[Node] = []
var _loose: Dictionary = {}  # rails that were off their cups a tick ago
var _left := 0  # ticks still to write once the round is over


func _ready() -> void:
	process_physics_priority = 100  # After the horse and the judge have moved.
	set_physics_process(false)


func start(horse: HorseController) -> void:
	recording = RideRecording.new()
	recording.horse = HorseRoster.chosen
	_fences = get_tree().get_nodes_in_group(&"jump_fences")
	_rails = get_tree().get_nodes_in_group(&"poles")
	_loose.clear()
	_left = LONGEST
	if _horse != horse:
		_horse = horse
		for what in ONE_ARGUMENT:
			horse.connect(what, _note.bind(what))
		for what in TWO_ARGUMENTS:
			horse.connect(what, _note_two.bind(what))
		for what in NO_ARGUMENTS:
			horse.connect(what, _write.bind([]).bind(what))
	set_physics_process(true)


## Keeps going a little, so the replay does not end on the finish line.
func finish(result: Dictionary, seconds := 1.5) -> void:
	if recording == null:
		return
	recording.result = result
	_left = mini(_left, roundi(seconds * RideRecording.TICKS_PER_SECOND))


func _physics_process(_delta: float) -> void:
	_left -= 1
	if _left < 0 or not is_instance_valid(_horse):
		set_physics_process(false)
		return
	for i in _rails.size():
		var rail := _rails[i] as RigidBody3D
		if not is_instance_valid(rail):
			continue
		var loose := not rail.freeze
		if (loose and not rail.sleeping) or loose != _loose.has(i):
			recording.add_rail(i, rail.global_transform)
		if loose:
			_loose[i] = true
		else:
			_loose.erase(i)
	recording.add_frame(_horse.global_transform, _horse.pose)


func _note(a: Variant, what: StringName) -> void:
	_write(what, [a])


func _note_two(a: Variant, b: Variant, what: StringName) -> void:
	_write(what, [a, b])


func _write(what: StringName, args: Array) -> void:
	if is_physics_processing():
		recording.add_event(what, args.map(func(a: Variant) -> Variant:
			return _fences.find(a) if a is Node else a))
