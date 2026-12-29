extends SceneTree
## Rounds sent by link: what comes back is what was sent, and nothing a stranger
## writes gets further than the reader.

const Challenge := preload("res://ui/share/challenge.gd")

var _failed := 0


func _initialize() -> void:
	var sent := {"name": "Zoë O'Neil", "horse": "Bramble", "faults": 4, "time": 33.42,
		"splits": [1.38, 3.6, 8.45, 14.08, 33.42]}
	var token := Challenge.write(sent, 3)
	check(RegEx.create_from_string("^[A-Za-z0-9_-]+$").search(token) != null, "a link needs no escaping: " + token)
	var got := Challenge.read(token)
	check(got.name == sent.name and got.faults == 4 and got.version == 3, "name, faults and version survive")
	check(is_equal_approx(got.time, 33.42) and got.splits.size() == 5 and is_equal_approx(got.splits[2], 8.45), "times survive")
	check(Challenge.read(Challenge.write({"name": "", "faults": 0, "time": 30.0}, 1)).name == "A friend", "no name is a friend")

	for bad: Variant in ["", "x", "????", "AAAA", token.substr(0, 20), "A".repeat(5000)]:
		check(Challenge.read(bad).is_empty(), "nonsense is refused: " + str(bad).substr(0, 20))
	for row: Variant in [{}, [1, 1, "a", 0, 3000], [2, 1, "a", 0, 3000, []], [1, 1, 5, 0, 3000, []],
			[1, 1, "a", -4, 3000, []], [1, 1, "a", 0, 1, []], [1, 1, "a", 0, 9e9, []], [1, 1, "a", 0, 3000, ["x"]],
			[1, 1, "a", 0, 3000, [2000, 1000]], [1, 1, "a", 0, 3000, [4000]], [1, "1", "a", 0, 3000, []]]:
		var forged := Marshalls.utf8_to_base64(JSON.stringify(row)).replace("+", "-").replace("/", "_").rstrip("=")
		check(Challenge.read(forged).is_empty(), "forged: " + JSON.stringify(row))
	check(Challenge.clean_name("  <b>[url=x]Dana[/url]\n") == "burlxDanaurl", "no markup in a name: " + Challenge.clean_name("  <b>[url=x]Dana[/url]\n"))
	check(Challenge.clean_name("A".repeat(50)).length() == Challenge.NAME_LENGTH, "names are cut")
	check(not Challenge.write({"name": "x", "faults": 0, "time": 30.0}, 1).is_empty(), "splits are optional")
	print("ui: %s" % ("ok" if _failed == 0 else "%d failed" % _failed))
	quit(1 if _failed else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: " + what)
