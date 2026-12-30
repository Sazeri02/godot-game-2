extends Node
## Three rough games to choose from. The address says which: rough/?loose, rough/?joust, rough/?tide.
## With nothing after the address, one after the other can be picked here. On a desktop: `-- --tide`.

const GAMES := {
	"loose": ["Loose", "You are the horse."],
	"joust": ["Joust", "One lance, one charge."],
	"tide": ["Tide", "Thirty ponies and the sea."],
}
var _menu: CanvasLayer


func _ready() -> void:
	var asked := ""
	if OS.has_feature("web"):
		asked = str(JavaScriptBridge.eval("location.search"))
	for part in OS.get_cmdline_user_args():
		asked += "&" + part.trim_prefix("--")
	for word in asked.trim_prefix("?").split("&", false):
		if GAMES.has(word.get_slice("=", 0)):
			_open.call_deferred(word.get_slice("=", 0))
			return
	_choose()


func _open(which: String) -> void:
	if _menu:
		_menu.queue_free()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.title = '%s'" % GAMES[which][0])
	# Let the last words be drawn before the long wait.
	await get_tree().process_frame
	await get_tree().process_frame
	add_child((load("res://rough/%s/%s.tscn" % [which, which]) as PackedScene).instantiate())


func _choose() -> void:
	_menu = CanvasLayer.new()
	add_child(_menu)
	var back := ColorRect.new()
	back.color = Color("1d2422")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(back)
	var list := VBoxContainer.new()
	list.set_anchors_preset(Control.PRESET_FULL_RECT)
	list.offset_left = 90
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 6)
	_menu.add_child(list)
	for which: String in GAMES:
		var row := Button.new()
		row.flat = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.text = "%s   %s" % GAMES[which]
		row.add_theme_font_override("font", UIKit.TYPE_BOLD)
		row.add_theme_font_size_override("font_size", 40)
		row.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		row.add_theme_color_override("font_color", Color(UIKit.INK, 0.6))
		row.add_theme_color_override("font_focus_color", UIKit.INK)
		row.custom_minimum_size.y = 84
		row.pressed.connect(_open.bind(which))
		list.add_child(row)
		if which == "loose":
			row.grab_focus.call_deferred()
