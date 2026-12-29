## A round written into a web address: who rode what, the faults and the clock.
## Whoever opens the address rides against it. Nothing is kept on a server, and
## what arrives was written by a stranger, so read() trusts none of it.
extends RefCounted

const KEY := "r"
## 1 had no horse in it and was always Bramble.
const FORMAT := 2
const FIELDS := {1: 6, 2: 8}
const NAME_LENGTH := 16
const LONGEST_S := 200.0
const MOST_SPLITS := 24
const HOME := "https://sazeri02.github.io/godot-game-2/"
const Career := preload("res://ui/career.gd")
const Catch := preload("res://ui/catch_ride.gd")

static var _arrived := {}
static var _looked := false


## `entry` as the jump-off keeps its riders: name, horse_id, faults, time, splits,
## and `easier` if it was ridden on easier riding.
static func write(entry: Dictionary, course_version: int) -> String:
	var splits: Array = entry.get("splits", []).map(func(s: float) -> int: return roundi(s * 100.0))
	var words := JSON.stringify([FORMAT, course_version, clean_name(entry.name), int(entry.faults),
		roundi(entry.time * 100.0), splits,
		str(entry.get("horse_id", HorseRoster.BRAMBLE)), 1 if entry.get("easier", false) else 0])
	return Marshalls.utf8_to_base64(words).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")


## The entry, with `version` added, or {} for anything that is not a whole round.
static func read(token: String) -> Dictionary:
	if token.length() > 600 or RegEx.create_from_string("^[A-Za-z0-9_-]+$").search(token) == null:
		return {}
	var padded := token.replace("-", "+").replace("_", "/")
	if padded.length() % 4 == 1:
		return {}
	padded += "=".repeat((4 - padded.length() % 4) % 4)
	var json := JSON.new()
	if json.parse(Marshalls.base64_to_raw(padded).get_string_from_utf8()) != OK:
		return {}
	var row: Variant = json.data
	if row is not Array or row.size() < 6 or row[2] is not String or row[5] is not Array:
		return {}
	for i: int in [0, 1, 3, 4]:
		if row[i] is not float or not is_finite(row[i]):
			return {}
	if row.size() != FIELDS.get(int(row[0]), -1) or row[5].size() > MOST_SPLITS:
		return {}
	var horse := HorseRoster.BRAMBLE
	var easier := false
	if row.size() > 6:
		if row[6] is not String or horse_name(row[6]).is_empty() or row[7] is not float:
			return {}
		horse = StringName(row[6])
		easier = row[7] == 1.0
	var time: float = row[4] / 100.0
	var faults := int(row[3])
	if time < 5.0 or time > LONGEST_S or faults < 0 or faults > 99:
		return {}
	var splits: Array[float] = []
	for at: Variant in row[5]:
		if at is not float or at < 0.0 or at / 100.0 > time + 0.01 \
				or (not splits.is_empty() and at / 100.0 < splits[-1]):
			return {}
		splits.append(at / 100.0)
	var rider := clean_name(row[2])
	return {"name": rider if not rider.is_empty() else "A friend", "horse": horse_name(horse), "horse_id": horse,
		"easier": easier, "faults": faults, "time": time, "splits": splits, "trouble": [], "version": int(row[1])}


## What she is called on the start list, or "" for a horse we haven't got.
static func horse_name(id: StringName) -> String:
	if id == HorseRoster.BRAMBLE:
		return "Bramble"
	return Catch.HORSES.get(id, {}).get("name", "")


## Letters, figures, spaces and what turns up in names. One line, and short.
static func clean_name(from: String) -> String:
	var out := ""
	for letter in from.strip_edges():
		var code := letter.unicode_at(0)
		if letter in " '-." or (code >= 48 and code <= 57) or letter.to_upper() != letter.to_lower():
			out += letter
	return out.substr(0, NAME_LENGTH).strip_edges()


static func address(token: String) -> String:
	var here := HOME
	if OS.has_feature("web"):
		var page: Variant = JavaScriptBridge.eval("location.origin + location.pathname", true)
		if page is String and page.begins_with("http"):
			here = page
	return "%s?%s=%s" % [here, KEY, token]


## The round in the address this game was opened with, or {}. Looks once.
static func arrived() -> Dictionary:
	if not _looked:
		_looked = true
		if OS.has_feature("web"):
			var token: Variant = JavaScriptBridge.eval(
				"new URLSearchParams(location.search).get('%s') || ''" % KEY, true)
			if token is String:
				_arrived = read(token)
	return _arrived


static func rider_name() -> String:
	return clean_name(str(Career._load().get_value("rider", "name", "")))


static func keep_name(rider: String) -> void:
	var file := Career._load()
	file.set_value("rider", "name", clean_name(rider))
	file.save(Career.save_path)


## What goes above the address in the message.
static func words(entry: Dictionary) -> String:
	var went := "Clear" if entry.faults == 0 else "%d faults" % entry.faults
	return "%s on %s in %.2f%s. Your turn." % [went, entry.horse, entry.time,
		", with easier riding on" if entry.get("easier", false) else ""]
