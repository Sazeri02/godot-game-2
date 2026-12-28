## The eleven computer riders. Names are made up.
extends RefCounted

const NAMES: Array[String] = [
	"E. Marchetti", "J. van Dael", "C. Okafor", "L. Brandvold", "M. Duchesne", "R. Ashworth",
	"S. Kowalczyk", "A. Ferreira", "T. Nakamura", "H. Lindqvist", "P. O'Rourke",
]
const CLEARS := 4


## The player against the riders who also went clear.
static func jump_off(result: Dictionary, time_allowed: float) -> Array:
	var table := [_you(result)]
	var order := NAMES.duplicate()
	order.shuffle()
	for i in CLEARS:
		var faults: int = [0, 0, 4, 4].pick_random()
		table.append({"name": order[i], "you": false, "time": time_allowed * randf_range(0.84, 0.99),
			"faults": faults, "eliminated": false})
	_rank(table)
	return table


## Everyone including the player, best first. Eliminated riders go last.
static func standings(result: Dictionary, time_allowed: float) -> Array:
	var table := [_you(result)]
	var order := NAMES.duplicate()
	order.shuffle()
	for i in order.size():
		var faults := 0 if i < CLEARS else [4, 4, 4, 8, 8, 12].pick_random() as int
		var time := time_allowed * randf_range(0.91, 1.0)
		if i >= CLEARS and randf() < 0.3:
			time = time_allowed + randf_range(0.1, 2.0)
			faults += ceili(time - time_allowed)
		table.append({"name": order[i], "you": false, "time": time, "faults": faults, "eliminated": false})
	_rank(table)
	return table


static func _you(result: Dictionary) -> Dictionary:
	return {"name": "You", "you": true, "time": result.get("time", 0.0),
		"faults": result.get("faults", 0), "eliminated": result.get("eliminated", false)}


static func _rank(table: Array) -> void:
	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.eliminated != b.eliminated:
			return b.eliminated
		if a.faults != b.faults:
			return a.faults < b.faults
		return a.time < b.time)
