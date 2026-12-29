## The jump-off on Bramble: one short course in a small ring, five riders in a
## drawn order. Those before you have set the time; those after you can still
## beat it, or have a rail down trying. Win and the next class is stronger.
extends RefCounted

const Career := preload("res://ui/career.gd")
const Catch := preload("res://ui/catch_ride.gd")
const COURSE_PATH := "res://levels/courses/jumpoff.json"
const ROUNDS_PATH := "res://levels/courses/rounds/%s.json"
## Goes up when a fence moves or the riding changes, so times are never set
## against a round over another course.
const VERSION := 4
## Everyone who turns up, and how they ride. A style is a file of rounds really
## ridden over this course by levels/tools/ride_rounds.gd.
const RIDERS := {
	"Liz Pring": ["Old Sergeant", "careful"],
	"Ann Hartley": ["Pickle", "careful"],
	"Gary Mudge": ["Dolly Mixture", "average"],
	"Shannon Coles": ["Murphy's Law", "nosit"],
	"Sam Pring": ["Conker", "nosit"],
	"Harriet Tuckwell": ["Biscuit", "novice"],
	"Tom Pring": ["Bertie", "tidy"],
	"Dai Probert": ["Captain", "tidy"],
	"Kayleigh Mudge": ["Tango", "daring"],
	"Priya Loveridge": ["Fern Hill Jasper", "daring"],
	"Jess Tuckwell": ["Mudlark", "master"],
}
## Who is in each class. Winning one moves you up; the last goes on for good.
const CLASSES := [
	["Harriet Tuckwell", "Shannon Coles", "Sam Pring", "Ann Hartley"],
	["Liz Pring", "Shannon Coles", "Gary Mudge", "Kayleigh Mudge"],
	["Gary Mudge", "Dai Probert", "Priya Loveridge", "Sam Pring"],
	["Jess Tuckwell", "Kayleigh Mudge", "Tom Pring", "Priya Loveridge"],
]
## The gap is given twice, after these fences: one to settle by, one before the wall.
const CHECKS := [4, 6]
## Rounds shown beside a rider still to go.
const FORM := 5
## A stretch is only worth mentioning if this much went there.
const WORTH_SAYING := 0.25

## A rider from outside the class, in the shape of an entry, who goes just before you.
static var guest := {}
static var _rounds := {}


static func course() -> CourseData:
	return CourseData.from_dict(JSON.parse_string(FileAccess.get_file_as_string(COURSE_PATH)))


## Which class you are in, from 0.
static func level() -> int:
	if Catch.id:
		return 0
	return clampi(int(Career._load().get_value("jumpoff", "beaten", 0)), 0, CLASSES.size() - 1)


## Classes won one after the other, up to now.
static func run() -> int:
	if Catch.id:
		return 0
	return int(Career._load().get_value("jumpoff", "run", 0))


## Rounds ridden in all, on anything.
static func goes() -> int:
	return int(Career._load().get_value("jumpoff", "goes", 0))


## How much a horse has to look after you, 1 for somebody who has never ridden a round. Gone after four, or a win.
static func green() -> float:
	return 0.0 if run() > 0 or level() > 0 else clampf(1.0 - goes() / 4.0, 0.0, 1.0)


## Easier riding has times of its own, and so has every borrowed horse.
static func _kept(what: String) -> String:
	if Catch.id:
		return "%s_%d_%s" % [what, VERSION, Catch.id]
	return "%s_%d%s" % [what, VERSION, "_easier" if HorseController.easy else ""]


## Your quickest clear round, or 0.
static func best() -> float:
	return float(Career._load().get_value("jumpoff", _kept("best"), 0.0))


## A new class in the order they go, with {"you": true} where you are drawn.
## Each of the others rides a round of their own, so no two classes are alike.
static func draw(at_level := level()) -> Array:
	var order := []
	for name: String in CLASSES[at_level]:
		var all: Array = _ridden(RIDERS[name][1]).duplicate()
		all.shuffle()
		var today: Array = all[0]
		order.append({"name": name, "horse": RIDERS[name][0], "faults": int(today[0]),
			"trouble": today[1], "splits": today[2], "time": today[2][-1] if today[2].size() > 0 else 0.0,
			"form": all.slice(1, 1 + FORM).map(func(r: Array) -> int: return int(r[0]))})
	order.shuffle()
	var visitor := visiting().duplicate()
	if not visitor.is_empty():
		# Five rows is what a phone has room for.
		order.pop_back()
	var you := {"you": true, "name": "You", "horse": Catch.about().get("name", "Bramble"),
		"horse_id": Catch.id if Catch.id else HorseRoster.BRAMBLE}
	# The first time you go last and know what you have to do.
	var place := order.size() if at_level == 0 and best() == 0.0 else randi_range(0, order.size())
	order.insert(place, you)
	if not visitor.is_empty():
		visitor.guest = true
		order.insert(place, visitor)
	return order


## The guest, if you are on the horse they rode. On any other it is no contest.
static func visiting() -> Dictionary:
	var on := Catch.id if Catch.id else HorseRoster.BRAMBLE
	return guest if guest.get("horse_id", &"") == on else {}


## How you stand against the guest, whoever won the class.
static func against_guest(result: Dictionary) -> String:
	var said := "You beat %s" if beat(result, guest) else "%s is still ahead of you"
	if not is_out(result) and result.faults == guest.faults:
		said += " by %.2f" % absf(result.time - guest.time)
	return said.replace("%s", guest.name)


static func _ridden(style: String) -> Array:
	if not _rounds.has(style):
		_rounds[style] = JSON.parse_string(FileAccess.get_file_as_string(ROUNDS_PATH % style))
	return _rounds[style]


static func place_of_you(order: Array) -> int:
	return order.find_custom(func(e: Dictionary) -> bool: return e.has("you"))


## Fewest faults, then the clock. An eliminated round beats nobody.
static func beat(a: Dictionary, b: Dictionary) -> bool:
	var out_a: bool = a.get("eliminated", false) or a.faults < 0
	var out_b: bool = b.get("eliminated", false) or b.faults < 0
	if out_a or out_b:
		return out_b and not out_a
	return a.faults < b.faults or (a.faults == b.faults and a.time < b.time)


## The best of `entries`, or empty where nobody has got round.
static func leader(entries: Array) -> Dictionary:
	var first := {}
	for entry: Dictionary in entries:
		if not is_out(entry) and (first.is_empty() or beat(entry, first)):
			first = entry
	return first


static func is_out(entry: Dictionary) -> bool:
	return entry.get("eliminated", false) or entry.faults < 0


## Who leads as you go in, or empty.
static func to_beat(order: Array) -> Dictionary:
	return leader(order.slice(0, place_of_you(order)))


static func still_to_go(order: Array) -> Array:
	return order.slice(place_of_you(order) + 1)


## Where `entry` finishes among `entries`, from 1.
static func place(entry: Dictionary, entries: Array) -> int:
	return 1 + entries.filter(func(e: Dictionary) -> bool: return e != entry and beat(e, entry)).size()


## Obstacle number to the leader's clock there, for the fences where the gap is
## shown. None unless the one to beat went clear: only then is it a race.
static func checks(against: Dictionary) -> Dictionary:
	var out := {}
	if against.is_empty() or against.faults != 0:
		return out
	var course_now := course()
	for i in course_now.fences.size():
		if course_now.fences[i].number in CHECKS and i < against.splits.size():
			out[course_now.fences[i].number] = against.splits[i]
	return out


## Where those fences come among the elements, from 0, for reading splits.
static func check_elements() -> Array:
	var all := course().fences
	return range(all.size()).filter(func(i: int) -> bool: return all[i].number in CHECKS)


## Said as the bell goes: what stands, and who can still answer you.
static func called(order: Array) -> String:
	var at := place_of_you(order)
	var after := still_to_go(order).map(func(e: Dictionary) -> String: return e.name.get_slice(" ", 0))
	var said := "First to go"
	if at > 0:
		var ahead := to_beat(order)
		said = "Nobody home yet" if ahead.is_empty() \
			else "%s leads, %s" % [ahead.name.get_slice(" ", 0), score(ahead)]
	if after.is_empty():
		return said + ". You're last to go"
	if at == 0:
		return said
	var last: String = after.pop_back()
	return "%s. %s to go" % [said, last if after.is_empty() else ", ".join(after) + " and " + last]


static func score(entry: Dictionary) -> String:
	if is_out(entry):
		return "eliminated"
	return ("clear in %s" if entry.faults == 0 else "%d in %%s" % entry.faults) % UIKit.clock(entry.time)


## Keeps the class: moves up on a win and ends the run on anything else.
static func record(result: Dictionary, order: Array) -> void:
	var file := Career._load()
	var others := order.filter(func(e: Dictionary) -> bool: return not e.has("you"))
	var won: bool = not is_out(result) and place(result, others) == 1
	file.set_value("jumpoff", "goes", goes() + 1)
	# A class on somebody else's horse is theirs. It moves nothing of yours.
	if not Catch.id:
		file.set_value("jumpoff", "run", run() + 1 if won else 0)
	if won and not Catch.id:
		file.set_value("jumpoff", "beaten", mini(level() + 1, CLASSES.size() - 1))
	if result.get("clear", false):
		if best() == 0.0 or result.time < best():
			file.set_value("jumpoff", _kept("best"), result.time)
		var kept := best_legs()
		var ridden := legs(result.get("splits", []))
		for i in ridden.size():
			if i >= kept.size():
				kept.append(ridden[i])
			else:
				kept[i] = minf(kept[i], ridden[i])
		file.set_value("jumpoff", _kept("legs"), kept)
	file.save(Career.save_path)


## Walking out of a class part way loses it.
static func retire() -> void:
	if Catch.id:
		return
	var file := Career._load()
	file.set_value("jumpoff", "run", 0)
	file.save(Career.save_path)


## Seconds from each element to the next, the first from the start.
static func legs(splits: Array) -> Array:
	var out := []
	for i in splits.size():
		out.append(splits[i] - (splits[i - 1] if i > 0 else 0.0))
	return out


## Your quickest over each stretch in any clear round.
static func best_legs() -> Array:
	return (Career._load().get_value("jumpoff", _kept("legs"), []) as Array).duplicate()


## Where the time went: against `other` if they beat you on the clock, else
## against your own best over that stretch. Empty when there is nothing in it.
static func where_lost(result: Dictionary, other: Dictionary, mine_before: Array) -> String:
	var ridden := legs(result.get("splits", []))
	var course_now := course()
	if ridden.size() != course_now.fences.size() + 1:
		return ""
	var theirs := mine_before
	var racing: bool = not other.is_empty() and not is_out(other) and other.time < result.time \
			and other.splits.size() == ridden.size()
	if racing:
		theirs = legs(other.splits)
	if theirs.size() != ridden.size():
		return ""
	var worst := 0
	for i in ridden.size():
		if ridden[i] - theirs[i] > ridden[worst] - theirs[worst]:
			worst = i
	var lost: float = ridden[worst] - theirs[worst]
	if lost < WORTH_SAYING:
		return ""
	var stretch := _stretch(worst, course_now)
	if racing:
		return "%s was %.1f quicker %s." % [other.name.get_slice(" ", 0), lost, stretch]
	return "You've been %.1f quicker %s." % [lost, stretch]


static func _stretch(leg: int, course_now: CourseData) -> String:
	if leg == 0:
		return "to the first"
	var from: Dictionary = course_now.fences[leg - 1]
	if leg == course_now.fences.size():
		return "from the last to the finish"
	var to: Dictionary = course_now.fences[leg]
	return "from %d%s to %d%s" % [from.number, from.element, to.number, to.element]
