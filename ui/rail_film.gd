## What plays behind the title: a round really ridden over the jump-off course, seen
## through the long lenses at the rail, over and over. The ride and the course it was
## ridden on are kept together in title_ride.bin (made by ui/tools/record_title.gd),
## so moving a fence in the game does not break it.
extends Node

const PATH := "res://ui/title_ride.bin"

var _ride: RideRecording
var _judge: RoundState
var _show: RoundReplay


static func read() -> Dictionary:
	var file := FileAccess.open_compressed(PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	return file.get_var() if file else {}


## The round in `kept`, or null when it was written down by an older game.
static func ride_in(kept: Dictionary) -> RideRecording:
	if kept.is_empty() or kept.width != RideRecording.width():
		return null
	var ride := RideRecording.new()
	ride.frames = kept.frames
	for event: Array in kept.events:
		ride.events.append(event)
	ride.rails = kept.rails
	ride.clock_from = kept.clock_from
	ride.horse = HorseRoster.BRAMBLE
	return ride


func start(ride: RideRecording) -> void:
	_ride = ride
	_judge = RoundState.new()
	_judge._recorder.recording = ride
	_roll()


func _roll() -> void:
	# The player was quicker than the film.
	if not is_inside_tree():
		return
	if _show:
		_show.queue_free()
	_show = RoundReplay.new()
	add_child(_show)
	_show.finished.connect(_roll, CONNECT_DEFERRED)
	_show.play(_judge)


func _exit_tree() -> void:
	if _judge:
		_judge.queue_free()
