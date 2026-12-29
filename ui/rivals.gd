## The eleven computer riders and their horses: the same families who turn up
## to every show round here. All made up.
extends RefCounted

const ENTRIES := [
	["Jess Tuckwell", "Mudlark"], ["Harriet Tuckwell", "Biscuit"], ["Tom Pring", "Bertie"],
	["Sam Pring", "Conker"], ["Liz Pring", "Old Sergeant"], ["Gary Mudge", "Dolly Mixture"],
	["Kayleigh Mudge", "Tango"], ["Priya Loveridge", "Fern Hill Jasper"], ["Ann Hartley", "Pickle"],
	["Dai Probert", "Captain"], ["Shannon Coles", "Murphy's Law"],
]
const CLEARS := 4


## The other riders' rounds, drawn before the player's so there is a time to beat.
## In a jump-off they are the few who also went clear.
static func field(time_allowed: float, jump_off := false) -> Array:
	var order := ENTRIES.duplicate()
	order.shuffle()
	var table := []
	for i in (CLEARS if jump_off else order.size()):
		var faults := 0 if i < CLEARS else [4, 4, 4, 8, 8, 12].pick_random() as int
		var time := time_allowed * randf_range(0.82, 0.96)
		if jump_off:
			faults = [0, 0, 4, 4].pick_random()
			time = time_allowed * randf_range(0.76, 0.92)
		elif i >= CLEARS and randf() < 0.3:
			time = time_allowed + randf_range(0.1, 2.0)
			faults += ceili(time - time_allowed)
		table.append({"name": order[i][0], "horse": order[i][1], "you": false, "time": time, "faults": faults, "eliminated": false})
	_rank(table)
	return table


## The field with the player in it, best first. Eliminated riders go last.
static func placed(others: Array, result: Dictionary) -> Array:
	var table := others.duplicate()
	table.append(_you(result))
	_rank(table)
	return table


static func _you(result: Dictionary) -> Dictionary:
	return {"name": "You", "horse": result.get("horse", ""), "you": true, "time": result.get("time", 0.0),
		"faults": result.get("faults", 0), "eliminated": result.get("eliminated", false)}


static func _rank(table: Array) -> void:
	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.eliminated != b.eliminated:
			return b.eliminated
		if a.faults != b.faults:
			return a.faults < b.faults
		return a.time < b.time)
