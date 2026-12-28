class_name RideRecording
extends RefCounted
## One ridden round, tick by tick: the horse, what happened, and every rail that moved.
## A ghost needs only the horse, so save() leaves out the rest and stays near 100 KB.

const TICKS_PER_SECOND := 60
const VERSION := 1
const ROW := 9  ## one line of `rails`: tick, rail, position, rotation

## Position, heading and then every HorsePose field, one line per tick.
var frames := PackedFloat32Array()
## [tick, signal name, arguments]. Fences are stored as their place in group jump_fences.
var events: Array[Array] = []
var rails := PackedFloat32Array()
## The tick on which the clock started.
var clock_from := 0
var horse := HorseRoster.JUNIPER
## What the judge said at the end. Empty until then.
var result := {}


static func width() -> int:
	return 4 + HorsePose.FIELDS.size()


func ticks() -> int:
	return frames.size() / width()


func add_frame(at: Transform3D, pose: HorsePose) -> void:
	frames.append_array([at.origin.x, at.origin.y, at.origin.z, at.basis.get_euler().y])
	for field in HorsePose.FIELDS:
		frames.append(float(pose.get(field)))


func add_event(what: StringName, args: Array) -> void:
	events.append([ticks(), what, args])


func add_rail(index: int, at: Transform3D) -> void:
	var turn := at.basis.get_rotation_quaternion()
	rails.append_array([ticks(), index, at.origin.x, at.origin.y, at.origin.z, turn.x, turn.y, turn.z, turn.w])


## How many fences were jumped.
func jumps_over() -> int:
	return events.filter(func(e: Array) -> bool: return e[1] == &"took_off").size()


func position(tick: int) -> Vector3:
	var i := _line(tick)
	return Vector3(frames[i], frames[i + 1], frames[i + 2])


func transform(tick: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, frames[_line(tick) + 3]), position(tick))


func read_pose(tick: int, into: HorsePose) -> void:
	var i := _line(tick) + 4
	for field in HorsePose.FIELDS:
		match typeof(into.get(field)):
			TYPE_BOOL:
				into.set(field, frames[i] > 0.5)
			TYPE_INT:
				into.set(field, roundi(frames[i]))
			_:
				into.set(field, frames[i])
		i += 1


func _line(tick: int) -> int:
	return clampi(tick, 0, ticks() - 1) * width()


func save(path: String) -> Error:
	var file := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return FileAccess.get_open_error()
	var verdict := {}
	for key: String in ["time", "faults", "clear"]:
		verdict[key] = result.get(key)
	file.store_var({"version": VERSION, "width": width(), "frames": frames, "clock_from": clock_from,
			"horse": String(horse), "result": verdict})
	return OK


## Null when there is none, or when it was made by a version of the game that recorded differently.
static func load_from(path: String) -> RideRecording:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return null
	var data: Variant = file.get_var()
	if data is not Dictionary or data.get("version") != VERSION or data.get("width", 0) > width() \
			or data["frames"].is_empty():
		return null
	var out := RideRecording.new()
	out.frames = _widen(data["frames"], data["width"])
	out.clock_from = data["clock_from"]
	out.horse = StringName(data["horse"])
	out.result = data["result"]
	return out


## New pose fields go at the end of the line, so a ghost from before them only needs zeros there.
static func _widen(old: PackedFloat32Array, from: int) -> PackedFloat32Array:
	if from == width():
		return old
	var out := PackedFloat32Array()
	out.resize(old.size() / from * width())
	for i in old.size():
		@warning_ignore("integer_division")
		out[i / from * width() + i % from] = old[i]
	return out
