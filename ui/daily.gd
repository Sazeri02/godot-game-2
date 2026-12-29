## The daily course: the date picks one from a shipped pool, the same for
## everyone, changing at midnight UTC. The first round of the day is the one
## that counts.
extends RefCounted

const Career := preload("res://ui/career.gd")
const POOL_PATH := "res://levels/courses/daily.json"
const WEEKS := 53
const DAY_S := 86400
## Days ridden in a week that earn its rosette.
const WEEK_ROSETTE_DAYS := 3
const MONTHS := ["January", "February", "March", "April", "May", "June", "July",
	"August", "September", "October", "November", "December"]

static var _pool: Array = []


## Days since 1 January 1970, UTC.
static func today() -> int:
	return int(Time.get_unix_time_from_system()) / DAY_S


## Monday is 0. Day zero was a Thursday.
static func weekday(day: int) -> int:
	return (day + 3) % 7


static func week(day: int) -> int:
	return (day + 3) / 7


static func slot(day: int) -> int:
	return (week(day) % WEEKS) * 7 + weekday(day)


static func course(day: int) -> CourseData:
	if _pool.is_empty():
		_pool = JSON.parse_string(FileAccess.get_file_as_string(POOL_PATH))
	var out := CourseData.from_dict(_pool[slot(day)])
	var date := Time.get_date_dict_from_unix_time(day * DAY_S)
	out.id = "daily-%d" % day
	out.title = "Today's course, %d %s" % [date.day, MONTHS[date.month - 1]]
	return out


## {faults, time, eliminated} of the day's first round, or empty.
static func ranked(day: int) -> Dictionary:
	return Career._load().get_value("daily", str(day), {})


## Keeps the round if it is the first of its day. Returns whether it was.
static func record(day: int, result: Dictionary) -> bool:
	var file := Career._load()
	if file.has_section_key("daily", str(day)):
		return false
	file.set_value("daily", str(day), {"faults": result.get("faults", 0),
		"time": result.get("time", 0.0), "eliminated": result.get("eliminated", false)})
	file.save(Career.save_path)
	return true


static func days_ridden(in_week: int) -> int:
	var file := Career._load()
	var count := 0
	for d in 7:
		if file.has_section_key("daily", str(in_week * 7 - 3 + d)):
			count += 1
	return count


## Weeks whose rosette has been earned.
static func week_rosettes() -> int:
	var file := Career._load()
	if not file.has_section("daily"):
		return 0
	var days := {}
	for key in file.get_section_keys("daily"):
		var w := week(int(key))
		days[w] = days.get(w, 0) + 1
	return days.values().filter(func(n: int) -> bool: return n >= WEEK_ROSETTE_DAYS).size()
