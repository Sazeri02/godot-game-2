## The tack room's looks: one more is earned every six stars, and the rider
## wears what was last chosen. The art that draws them is assets/horse.
extends RefCounted

const Career := preload("res://ui/career.gd")
const MODEL_SCRIPT := "res://assets/horse/horse_model.gd"
const STARS_EACH := 6
const SLOTS: Array[String] = ["jacket", "tack", "pad"]
const SLOT_NAMES := {"jacket": "Jacket", "tack": "Saddlery", "pad": "Saddle pad"}
## Owned from the start: the first of each slot. An empty pad is the horse's own.
const DEFAULTS := {"jacket": ["navy"], "tack": ["havana"], "pad": ["", "white_navy", "sand"]}
## In the order they are earned.
const EARNED := [
	["pad", "sky"], ["jacket", "black"], ["tack", "black"], ["pad", "navy_gold"],
	["jacket", "bottle_green"], ["tack", "london_tan"], ["jacket", "grey_herringbone"],
	["pad", "black_silver"], ["jacket", "burgundy"], ["tack", "oak_brass"],
	["jacket", "country_tweed"], ["jacket", "scarlet"],
]


## False until the art can dress the horse.
static func available() -> bool:
	return (load(MODEL_SCRIPT) as Script).get_script_method_list().any(
		func(m: Dictionary) -> bool: return m.name == "dress")


static func title(slot: String, id: String) -> String:
	return "The horse's own" if id.is_empty() else id.replace("_", " ").capitalize()


static func owned(slot: String) -> Array:
	var out: Array = DEFAULTS[slot].duplicate()
	var stars := Career.total_stars()
	for i in EARNED.size():
		if EARNED[i][0] == slot and stars >= (i + 1) * STARS_EACH:
			out.append(EARNED[i][1])
	return out


static func chosen(slot: String) -> String:
	var id: String = Career._load().get_value("tack", slot, DEFAULTS[slot][0])
	return id if id in owned(slot) else DEFAULTS[slot][0]


static func choose_next(slot: String) -> void:
	var have := owned(slot)
	var id: String = have[(have.find(chosen(slot)) + 1) % have.size()]
	var file := Career._load()
	file.set_value("tack", slot, id)
	file.save(Career.save_path)


## "2 stars to the Sky saddle pad", or empty once everything is owned.
static func next_reward() -> String:
	var stars := Career.total_stars()
	var index := stars / STARS_EACH
	if index >= EARNED.size() or not available():
		return ""
	var need := (index + 1) * STARS_EACH - stars
	var slot: String = EARNED[index][0]
	return "%d %s to the %s %s" % [need, "star" if need == 1 else "stars",
		title(slot, EARNED[index][1]).to_lower(), SLOT_NAMES[slot].to_lower()]


## Dresses every horse model under `root`.
static func dress(root: Node) -> void:
	for node in root.find_children("*", "Node3D", true, false):
		if node.has_method("dress"):
			node.call("dress", StringName(chosen("jacket")), StringName(chosen("tack")), StringName(chosen("pad")))
