## Somebody else's horse for one class: who is asking, what they say about it, and
## what they have to say afterwards. What the horse is really like is gameplay's
## HorseWays, and an owner may well have that wrong. Nobody in the game says so.
extends RefCounted

const HORSES := {
	&"comet": {"name": "Dolly", "whose": "Shannon's mum's", "from": "Shannon's mum",
		"why": "Shannon's got two in the class\nand they're drawn together.",
		"says": "\"She goes left. Vet's looked,\nback lady's looked. You'll feel it.\nDon't go pulling at her.\"",
		"at": Vector3(22.6, 0, 9.6), "facing": 44.0},
	&"juniper": {"name": "Stan", "whose": "the riding school's", "from": "Jean, riding school",
		"why": "Their girl's gone home\nwith a migraine.",
		"says": "\"He's a saint, Stan. Needs plenty\nof leg, mind. Keep at him\nor he'll stop.\"",
		"at": Vector3(21.5, 0, 13.0), "facing": 60.0},
}
## Time to find out what you are sitting on.
const WARM_UP_S := 60.0

## The horse borrowed for the class being ridden, or empty on Bramble.
static var id := &""


static func about() -> Dictionary:
	return HORSES.get(id, {})


## Two fences on a big oval, one each way round.
static func warm_up() -> CourseData:
	return CourseData.from_dict({"id": "warm-up", "title": "Warm-up", "venue": "evening", "ring": [25, 18],
		"turn_radius": 6.0, "approach": 8, "landing": 5, "time_allowed": 60, "fences": [
			[1, "", "vertical", 3.0, 9.5, -90.0, 1.0, 0.0],
			[2, "", "oxer", -3.0, -9.5, 90.0, 1.1, 1.0]],
		"spawn": [-21.0, 9.5, -90.0], "start": [-14.0, 9.5, -90.0], "finish": [-14.0, -9.5, 90.0]})


## The owner, at the gate, after the round.
static func afterwards(result: Dictionary, ways: HorseWays) -> String:
	if ways == null:
		return ""
	var clear: bool = result.get("clear", false)
	if ways.horse == HorseRoster.COMET:
		if clear:
			return "\"She's not had a clear since August.\""
		if ways.swung > 0:
			return "\"You pulled at her. I did say.\""
		return "\"She's done worse. She's done a lot worse.\""
	if clear:
		return "\"He never goes like that for our girl.\""
	if ways.nagged > 3:
		return "\"You want to get after him a bit more.\""
	return "\"Good lad, Stan. Never mind the poles.\""
