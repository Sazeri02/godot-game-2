class_name SoundBank
extends Resource
## The short recordings of the ride and the stand, several takes of everything, in one file.
## Every take of a kind is equally loud, so whoever plays one can say how loud it should be.

## Kind of sound -> its takes.
@export var takes: Dictionary[String, Array] = {}

var _order := {}


## Another take than the last few. `from` and `to` pick a part of the list, 0 to 1: knocks run from light to heavy.
func pick(kind: String, from := 0.0, to := 1.0) -> AudioStream:
	var list: Array = takes[kind]
	var first := int(from * (list.size() - 1))
	var count := maxi(int(ceilf(to * list.size())) - first, 1)
	var before: Array = _order.get_or_add(kind, [])
	var take := first + randi() % count
	for attempt in 6:
		if not take in before:
			break
		take = first + randi() % count
	before.append(take)
	if before.size() > mini(list.size() / 3, 4):
		before.pop_front()
	return list[take]
