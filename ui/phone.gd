## Makes the screens readable in a hand: bigger lettering on a small screen, and
## a request to turn the phone when it is held upright.
extends CanvasLayer

const Touch := preload("res://ui/touch.gd")
## Screens shorter than this, in points, get larger menus.
const SMALL_POINTS := 600.0
const MOST := 1.6

var _cover: Control
var _paused_it := false


## How much larger to draw for a screen `tall` points high.
static func scale_for(tall: float) -> float:
	return clampf(620.0 / maxf(tall, 1.0), 1.0, MOST) if tall < SMALL_POINTS else 1.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover = PanelContainer.new()
	_cover.add_theme_stylebox_override("panel", _plain())
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var words := UIKit.label("Turn your phone sideways", 80, UIKit.CHALK, UIKit.HEAD)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cover.add_child(words)
	_cover.visible = false
	add_child(_cover)
	get_window().size_changed.connect(_fit)
	_fit()


static func _plain() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = UIKit.DARK
	return box


## A finger anywhere, menus included, means keys are no use to this rider.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and ResourceLoader.exists(Touch.AIDS_PATH):
		load(Touch.AIDS_PATH).set("in_use", true)


func _fit() -> void:
	var window := get_window()
	if not Touch.active():
		return
	var upright := window.size.y > window.size.x
	var tall := minf(window.size.x, window.size.y) / maxf(DisplayServer.screen_get_scale(window.current_screen), 1.0)
	window.content_scale_factor = 1.0 if upright else scale_for(tall)
	_cover.visible = upright
	if upright and not get_tree().paused:
		get_tree().paused = true
		_paused_it = true
	elif not upright and _paused_it:
		get_tree().paused = false
		_paused_it = false
