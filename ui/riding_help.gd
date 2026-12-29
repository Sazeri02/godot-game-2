## The "Riding help" setting. Values match gameplay's TakeoffGuide.Help.
extends RefCounted

const GUIDE_PATH := "res://gameplay/assist/takeoff_guide.gd"
const SAVE_PATH := "user://settings.cfg"
const NAMES: Array[String] = ["Off", "Box only", "Full"]
const FULL := 2


static func level() -> int:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	return clampi(int(file.get_value("riding", "help", FULL)), 0, FULL)


## Full, Box only, Off, and round again.
static func next() -> void:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	file.set_value("riding", "help", (level() + FULL) % NAMES.size())
	file.save(SAVE_PATH)
	apply()


## Against the clock she only does what she is told. Easier, she keeps her own canter and finds her distances.
static func easier() -> bool:
	var file := ConfigFile.new()
	file.load(SAVE_PATH)
	return file.get_value("riding", "easier", false)


## Only saves it. The round you are in was started the other way and is kept as that, so the menu
## calls apply() when the next one begins.
static func easier_button() -> Button:
	var node := UIKit.button("")
	var refresh := func() -> void:
		node.text = "Easier riding: %s" % ("on" if easier() else "off")
	refresh.call()
	node.pressed.connect(func() -> void:
		var file := ConfigFile.new()
		file.load(SAVE_PATH)
		file.set_value("riding", "easier", not easier())
		file.save(SAVE_PATH)
		refresh.call())
	return node


static func apply() -> void:
	HorseController.easy = easier()
	if ResourceLoader.exists(GUIDE_PATH):
		load(GUIDE_PATH).set("help", level())


static func button() -> Button:
	var node := UIKit.button("")
	var refresh := func() -> void:
		node.text = ("Riding help: %s" % NAMES[level()])
	refresh.call()
	node.pressed.connect(func() -> void:
		next()
		refresh.call())
	return node
