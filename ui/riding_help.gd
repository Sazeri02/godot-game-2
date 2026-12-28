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


static func apply() -> void:
	if ResourceLoader.exists(GUIDE_PATH):
		load(GUIDE_PATH).set("help", level())


static func button() -> Button:
	var node := UIKit.button("")
	var refresh := func() -> void:
		node.text = ("Riding help: %s" % NAMES[level()]).to_upper()
	refresh.call()
	node.pressed.connect(func() -> void:
		next()
		refresh.call())
	return node
