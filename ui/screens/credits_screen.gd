## Attribution shown in the game, as the CC BY assets require. Keep in step with
## assets/CREDITS.md (the level tests check the links).
extends Control

signal closed

const CC_BY := "http://creativecommons.org/licenses/by/4.0/"
## [what, title, creator, source, licence, changes]
const CC_BY_WORKS := [
	["Horse", "Akhal-Teke Stallion, Rigged & Animated", "Animal Animator (animalanimator.com)",
		"https://sketchfab.com/3d-models/akhal-teke-stallion-rigged-animated-3d-model-3d6e93ffd4154c308ee2e35cfde3bc42",
		CC_BY, "Mesh reduced and rebaked, coat regraded, tail rebuilt; tack and most animation are our own."],
	["Trees", "Oak trees pack", "LOLIPOP",
		"https://sketchfab.com/3d-models/oak-trees-pack-17var-lods-seasons-gameready-a5e4e64f9f1d4089bdcc6170a9333393",
		CC_BY, "Four trees taken, textures reduced."],
]
## [what, link]
const OTHERS := [
	["Rider and crowd: MakeHuman Community system assets (CC0)", "https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html"],
	["Sky, sand, grass, concrete and brick: Poly Haven (CC0)", "https://polyhaven.com"],
	["Typefaces: Cormorant Garamond and Barlow Semi Condensed (SIL Open Font Licence)", "https://openfontlicense.org"],
	["Made with Godot Engine (MIT licence)", "https://godotengine.org/license"],
]


static func text() -> String:
	var brass := UIKit.BRASS.to_html(false)
	var out := ""
	for work in CC_BY_WORKS:
		out += "[color=#%s]%s[/color]\n\"%s\" by %s\n[url]%s[/url]\nLicence CC BY 4.0: [url]%s[/url]\nChanges: %s\n\n" % [
			brass, work[0].to_upper(), work[1], work[2], work[3], work[4], work[5]]
	for other in OTHERS:
		out += "%s\n[url]%s[/url]\n\n" % other
	return out + "The arena structures and fences are our own models. All sponsor names are invented."


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(UIKit.NAVY, 0.8)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.panel(0.98))
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(UIKit.label("Credits", 46, UIKit.IVORY, UIKit.SERIF))
	column.add_child(UIKit.rule())

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.custom_minimum_size = Vector2(980, 570)
	body.add_theme_font_override("normal_font", UIKit.SANS)
	body.add_theme_font_size_override("normal_font_size", 18)
	body.add_theme_color_override("default_color", UIKit.IVORY)
	body.text = text()
	body.meta_clicked.connect(func(link: Variant) -> void: OS.shell_open(str(link)))
	column.add_child(body)

	var back := UIKit.button("Back")
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(close)
	column.add_child(back)
	back.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()
