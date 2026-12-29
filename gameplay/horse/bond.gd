class_name Bond
extends RefCounted
## What a horse with a mind of its own makes of its rider. Trust and the things it has met are kept
## between rounds; tension lasts for one. Nothing here is random: every worry has a cause in the
## ground, the fence or the riding, shows in the horse first, and can be answered by riding.
##
## The controller asks it questions and tells it what happened. Without one, a horse has no opinions.

const SAVE_PATH := "user://bond.cfg"

const SEES_FROM := 25.0
## The doubt that makes the horse stop, and the least that a rider has to notice and answer.
const STOPS_AT := 0.45
const NOTICES_AT := 0.12
const FIRST_TRUST := 0.35
## However it has been ridden, a horse gives a new day a small chance.
const LEAST_TRUST := 0.05
## Share of a worry that goes when the horse knows the thing well. She will always look.
const FAMILIAR := 0.55
## Stops this soon after another, in seconds, are the same stop.
const SAME_STOP := 5.0
## How fast a leg and a pull change the reassurance the horse feels, per second.
const LEG := 0.4
const PULL := -0.5
## A hold shorter than this steadies the horse, a longer one is a fight.
const LONG_PULL := 0.9
const PAT_WINDOW := 2.0
## A horse that does not know its rider yet stops at anything with this much spook, however it is ridden.
const TOO_MUCH := 0.6
const STRANGER_TRUST := 0.2

## The partnership being ridden, or null when the horse is only a horse.
static var current: Bond
static var save_path := SAVE_PATH

var horse: StringName
var trust := FIRST_TRUST
var known := {}  ## kind of thing -> 0..1, how used to it the horse is
## How wound up the place itself makes it, before the first fence. Floodlights and a crowd: 0.3.
var atmosphere := 0.0
var tension := 0.0
var effort := 0.0  ## 0..1, how hard it is breathing
var doubt := 0.0  ## 0..1, about the thing it is looking at
## The thing the horse is worried about, or null.
var source: Node3D
## Radians left of straight ahead to the thing it is looking at.
var bearing := 0.0
## What changed the horse's mind this round: {fence, change, words}.
var story: Array[Dictionary] = []
## 0..1, how far stroking has settled a standing horse. Gone once it moves off.
var calm := 0.0
## They have only just met, and the rider's leg means nothing to it yet.
var stranger := false
## Ridden against the clock. Galloping winds it up, a collected turn brings it back.
var racing := false

var _meeting := false  # until it has jumped the first thing it stopped at
var _keeps := true
var _stops := 0  # in this first meeting
var _looks := {}  # kind of thing -> times it has stood and taken it in this round or meeting

var _reassured := 0.0
var _worst := 0.0  # how bad this thing would have been without the rider
var _answered := 0.0  # seconds of leg the rider gave it for this thing
var _pulled := 0.0  # seconds in the rider's hand without a break
var _since_hold := 9.0
var _wound_up := false
var _patted := true
var _good_jump := false
var _since_stop := INF
var _tightest := 0.0  # the most wound up it has been this round


## Rounds from now on are ridden as a partnership with this horse.
static func ride_with(id: StringName, buzz := 0.0) -> Bond:
	HorseRoster.chosen = id
	current = Bond.new()
	current.horse = id
	current.atmosphere = buzz
	current._load()
	return current


## The first ride on a horse. It stops at the first thing it does not like, has to be stroked before it
## listens, and by the third try goes whatever the rider does. A partnership already saved is left alone.
static func meet(id: StringName, buzz := 0.0) -> Bond:
	ride_with(id, buzz)
	var file := ConfigFile.new()
	current._keeps = file.load(save_path) != OK or not file.has_section(id)
	current._meeting = true
	current.stranger = true
	current.trust = STRANGER_TRUST
	current.known = {}
	return current


## Rounds from now on are ridden on a horse without opinions.
static func ride_alone() -> void:
	current = null


## A new round: the horse keeps its trust and its memory, and has calmed down.
func begin_round() -> void:
	tension = atmosphere * lerpf(1.2, 0.8, trust)
	_tightest = 0.0
	effort = 0.0
	story.clear()
	_since_stop = INF
	_wound_up = false
	calm = 0.0
	if not _meeting:
		_looks.clear()
	_forget_source()
	_patted = true
	_good_jump = false


# --- Every tick --------------------------------------------------------------------------------

## Looks around, and takes in how it is being ridden. Returns the thing it has just noticed, or null.
func look(rider: HorseController, spooks: Array[Node], pace: float, steer: float, turning: float,
		delta: float) -> Node3D:
	var thing := _most_worrying(rider, spooks)
	var fresh := thing != source
	if fresh:
		if is_instance_valid(source) and source.is_in_group(&"spooks"):
			passed(source)
		_forget_source()
		source = thing
	_since_stop += delta
	_feel_the_hand(0.0 if racing and turning > 0.35 else pace, delta)
	_wind_down(rider, pace, turning, delta)
	if absf(rider.speed) > 1.5:
		calm = 0.0
	if source == null:
		doubt = move_toward(doubt, 0.0, 1.5 * delta)
		bearing = 0.0
		return null
	var to := source.global_position - rider.global_position
	bearing = wrapf(atan2(-to.x, -to.z) - rider.global_rotation.y, -PI, PI)
	var straight := 1.0 - clampf(absf(steer) * 1.4 - 0.2, 0.0, 1.0)
	if pace > 0.25:
		_reassured += LEG * straight * delta
		_answered += straight * delta
	elif pace < -0.25:
		_reassured += PULL * delta
		_answered -= delta
	_reassured = clampf(_reassured, 0.0 if _meeting else -0.2, 0.9)
	if stranger and _read_spook(source) >= TOO_MUCH:
		_reassured = 0.0
	var fright := worry(source) * _nearness(rider) * (1.0 - 0.85 * calm)
	doubt = clampf(fright - _reassured, 0.0, 1.0)
	_worst = maxf(_worst, fright)
	return source if fresh else null


## How much a thing bothers this horse today, before the rider says anything.
func worry(thing: Node3D) -> float:
	var spook := _read_spook(thing)
	if spook <= 0.0:
		return 0.0
	var used_to: float = known.get(_kind(thing), 0.0)
	return spook * (1.0 - FAMILIAR * used_to) * lerpf(1.15, 0.55, trust) + 0.25 * tension


## 0..1, how strongly the horse runs at its fences.
func rush() -> float:
	return clampf((tension - 0.25) / 0.75, 0.0, 1.0)


func is_worried_by(thing: Node3D) -> bool:
	return worry(thing) > NOTICES_AT and _read_spook(thing) > 0.0


## Did it have to be talked into the fence it is jumping?
func was_worried() -> bool:
	return _worst > 0.3


## Metres per second the horse adds to, or takes off, the pace it was asked for.
func own_pace() -> float:
	return 1.4 * rush() - 2.1 * minf(doubt, 0.8)


## Radians per second the horse drifts away from what it is looking at.
func drift(lateral: float, is_fence: bool) -> float:
	if source == null or doubt < NOTICES_AT:
		return 0.0
	if is_fence:
		return -signf(lateral if absf(lateral) > 0.05 else 1.0) * 0.1 * doubt
	return -signf(bearing if absf(bearing) > 0.01 else 1.0) * 0.4 * doubt


func will_stop(fence: Node3D) -> bool:
	return source == fence and doubt > STOPS_AT


## Is a lack of pace the horse's own doing?
func is_backing_off() -> bool:
	return doubt > 0.2


## How much the horse sorts out its own strides, against an ordinary one.
func stride_help() -> float:
	return lerpf(0.6, 1.7, trust) * (1.0 - 0.8 * rush())


## Share of a stride it finds by itself once a rider has talked it into something.
func own_strides() -> float:
	return 0.07 * clampf(_answered, 0.0, 1.0) if _worst > NOTICES_AT else 0.0


## Horses jump what worries them with air to spare, in metres.
func air() -> float:
	return 0.12 * minf(_worst / 0.5, 1.0)


## Extra takeoff speed it will find for a rider it believes in, in m/s.
func heart() -> float:
	var known_you := clampf((trust - 0.2) / 0.7, 0.0, 1.0) if racing else clampf((trust - 0.45) / 0.45, 0.0, 1.0)
	return 0.75 * known_you * (1.0 - 0.5 * rush())


# --- What happened -----------------------------------------------------------------------------

func jumped(jump: Dictionary, hit: float) -> void:
	var error := absf(jump.error)
	var was_afraid: bool = source == jump.fence and _worst > NOTICES_AT
	effort = minf(effort + 0.05, 1.0)
	_tighten(0.03 if racing else 0.07)  # Every fence makes her keener.
	_good_jump = not jump.rail_down and jump.asked and error < 0.7
	_patted = false
	if jump.get("saved", false):
		_change(-0.03, jump.number, "She got you out of that one.")
	elif jump.asked and error > 0.9:
		_change(-0.035, jump.number, "Too %s. She had to scramble." % ("long" if jump.error > 0.0 else "deep"))
	elif _pulled > 0.25:
		_change(-0.02, jump.number, "Still pulling at take-off.")
	elif not jump.rail_down and jump.asked and error < 0.35:
		_change(0.02, jump.number, "")
	elif not jump.rail_down and jump.asked:
		_change(0.008, jump.number, "")
	if hit > 0.4:
		_tighten(0.4 * hit)
		if error > 0.5:
			_change(-0.02, jump.number, "She hit that hard.")
	if was_afraid:
		var kind := _kind(source)
		var first: bool = known.get(kind, 0.0) < 0.2
		known[kind] = minf(known.get(kind, 0.0) + (0.4 if not jump.rail_down else 0.15), 1.0)
		var size := minf(_worst / 0.5, 1.0)
		if _answered < 0.3:
			_change(0.012 * size, jump.number, "Had a good look at the %s. Went anyway." % _name(kind))
		elif first:
			_change(0.055 * size, jump.number, "Backed off the %s, then went when you put your leg on." % _name(kind))
		else:
			_change(0.03 * size, jump.number, "Looked at the %s. Less than last time." % _name(kind) if known[kind] < 0.9 else "")
		if _meeting and not stranger:
			_meeting = false
			trust = maxf(trust, FIRST_TRUST)
			known[kind] = 0.4  # She has done it once. She will still look at the next one.
		_forget_source()
	_keep()


func stopped(number: int, reason: StringName) -> void:
	var again := _since_stop < SAME_STOP
	_since_stop = 0.0
	if again:
		return
	_tighten(0.2)
	_good_jump = false
	calm = 0.0
	_stops += 1
	if _meeting and _stops >= 3 and source != null:
		# Never stroked, but it has seen the thing three times now. Nobody is left standing here.
		stranger = false
		known[_kind(source)] = 1.0
	match reason:
		&"doubt":
			_change(-0.02, number, "Stopped at the %s. She needed more leg." % _name(_kind(source)))
		&"angle", &"line":
			_change(-0.04, number, "Stopped. You came in crooked.")
		&"pace":
			_change(-0.04, number, "Stopped. Not enough canter.")
		_:
			_change(-0.04, number, "Stopped. No balance left, and no distance.")
	_keep()


## A side of the track she was afraid of is behind her now.
func passed(thing: Node3D) -> void:
	if _worst > NOTICES_AT:
		var kind := _kind(thing)
		known[kind] = minf(known.get(kind, 0.0) + 0.2, 1.0)
		if doubt > 0.3:
			_tighten(0.12)


func stumbled(strength: float) -> void:
	_tighten(0.15 * strength)


## Returns false when there is nothing to pat the horse for.
func pat(since_landing: float, standing: bool) -> bool:
	if _patted or (since_landing > PAT_WINDOW and not standing):
		return false
	_patted = true
	tension = maxf(tension - 0.08, 0.0)
	if _good_jump:
		_change(0.012, 0, "")
	return true


func has_pat_due(since_landing: float) -> bool:
	return not _patted and since_landing <= PAT_WINDOW


## A hand on the neck of a standing horse. 1 is what it takes on a quiet day; one that came in hot needs
## more. `at` is the thing it has stopped in front of, or null. Returns true when it has just settled.
func stroke(amount: float, at: Node3D) -> bool:
	if calm >= 1.0:
		return false
	calm = minf(calm + amount / (1.0 + 1.5 * tension), 1.0)
	tension = maxf(tension - 0.25 * amount, 0.0)
	if calm < 1.0:
		return false
	if at != null and _read_spook(at) > 0.0:
		var kind := _kind(at)
		_looks[kind] = _looks.get(kind, 0) + 1
		if _looks[kind] == 1:
			_change(0.05, int(at.get(&"number")), "Stood and had a look at the %s." % _name(kind))
			known[kind] = minf(known.get(kind, 0.0) + (0.35 if _meeting else 0.2), 1.0)
		elif _meeting:
			known[kind] = 1.0
		stranger = false
	_keep()
	return true


func finished(clear: bool, got_home: bool) -> void:
	if got_home and tension < 0.3:
		_change(0.03 if clear else 0.015, 0, "Came back to you and finished relaxed." if _tightest > 0.4 else "")
	elif got_home and tension > 0.55:
		_change(0.0, 0, "Finished tense. Short holds, and more time between fences.")
	_keep()


## True once, when a horse that was wound up has let it go.
func has_eased() -> bool:
	if tension > 0.45:
		_wound_up = true
	if _wound_up and tension < 0.2:
		_wound_up = false
		return true
	return false


# --- Inside ------------------------------------------------------------------------------------

func _change(by: float, fence: int, words: String) -> void:
	var before := trust
	# The better she knows you, the slower it grows. Losing it is as quick as ever.
	trust = clampf(trust + (by * 0.9 * (1.0 - trust) if by > 0.0 else by), LEAST_TRUST, 1.0)
	if words != "" and not story.any(func(told: Dictionary) -> bool: return told.words == words and told.fence == fence):
		story.append({"fence": fence, "change": trust - before, "words": words})


func _tighten(by: float) -> void:
	tension = clampf(tension + by * lerpf(1.2, 0.7, trust), 0.0, 1.0)
	_tightest = maxf(_tightest, tension)


func _feel_the_hand(pace: float, delta: float) -> void:
	_since_hold += delta
	if pace < -0.5:
		_pulled += delta
		if _pulled > LONG_PULL:
			_tighten(0.16 * delta)
		return
	if _pulled > 0.1 and _pulled < LONG_PULL and _since_hold > 0.8:
		tension = maxf(tension - 0.06, 0.0)  # Take and give: the half halt.
		_since_hold = 0.0
	_pulled = 0.0


func _wind_down(rider: HorseController, pace: float, turning: float, delta: float) -> void:
	var speed := absf(rider.speed)
	if racing:
		if speed > 8.0:
			_tighten(0.14 * delta)
		elif pace < -0.3 and turning > 0.35:
			tension = maxf(tension - 0.09 * delta, 0.0)
		elif speed < 7.2 and source == null:
			tension = maxf(tension - 0.03 * delta, 0.0)
	elif rider.pose.gait == HorsePose.Gait.GALLOP:
		_tighten(0.055 * delta)
	elif turning > 0.9 and speed > 7.0:
		_tighten(0.07 * delta)
	elif absf(pace) < 0.3 and turning < 0.75 and source == null:
		tension = maxf(tension - 0.025 * lerpf(0.8, 1.4, trust) * delta, 0.0)
	var working := clampf((speed - 4.0) / 5.0, 0.0, 1.0)
	effort = move_toward(effort, working, (0.035 if working > effort else 0.02) * delta)


func _nearness(rider: HorseController) -> float:
	if rider.worry_ahead != null and rider.worry_ahead.fence.node == source:
		return smoothstep(SEES_FROM + 2.0, 9.0, rider.worry_ahead.distance)
	var flat := source.global_position - rider.global_position
	flat.y = 0.0
	return smoothstep(_radius(source), 2.0, flat.length())


## The fence ahead comes first; beside the track it is whatever bothers her most.
func _most_worrying(rider: HorseController, spooks: Array[Node]) -> Node3D:
	if rider.worry_ahead != null:
		return rider.worry_ahead.fence.node
	var worst: Node3D = null
	var most := NOTICES_AT
	for node in spooks:
		var thing := node as Node3D
		var to := thing.global_position - rider.global_position
		to.y = 0.0
		if to.length() > _radius(thing) or to.normalized().dot(rider.forward()) < -0.1:
			continue
		var by := worry(thing)
		if by > most:
			most = by
			worst = thing
	return worst


func _forget_source() -> void:
	source = null
	_reassured = 0.0
	_worst = 0.0
	_answered = 0.0


static func _read_spook(thing: Node3D) -> float:
	var value: Variant = thing.get(&"spook")
	return value if value is float else float(thing.get_meta(&"spook", 0.0))


static func _kind(thing: Node3D) -> StringName:
	if thing == null:
		return &"fence"
	var value: Variant = thing.get(&"spook_kind")
	return StringName(value if value != null else thing.get_meta(&"spook_kind", &"fence"))


static func _radius(thing: Node3D) -> float:
	var value: Variant = thing.get(&"spook_radius")
	return value if value is float else float(thing.get_meta(&"spook_radius", 12.0))


static func _name(kind: StringName) -> String:
	return String(kind).replace("_", " ")


func _keep() -> void:
	if not _keeps or _meeting:
		return
	var file := ConfigFile.new()
	file.load(save_path)
	file.set_value(horse, "trust", trust)
	file.set_value(horse, "known", known)
	file.save(save_path)


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(save_path) == OK:
		trust = clampf(file.get_value(horse, "trust", FIRST_TRUST), LEAST_TRUST, 1.0)
		known = file.get_value(horse, "known", {})
