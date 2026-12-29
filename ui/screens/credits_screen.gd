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
	["Clothes, hats and hair of the crowd", "MakeHuman community assets", "Elvaerwyn, punkduck, Mindfront and culturalibre",
		"http://www.makehumancommunity.org/clothes.html",
		CC_BY, "Recoloured, refitted, posed and turned into pictures. Tightjeans by punkduck is under CC BY 3.0. The people themselves, and hair by toigo and MRT, are CC0."],
	["Riders walking behind the rail", "1801005 - Ping Pong", "artylobster",
		"https://sketchfab.com/3d-models/f753ec2a20c24063ac0b9bccd04329b2",
		CC_BY, "New proportions, coat, mane and tack, turned into pictures."],
	["Clipped box by the fences", "Topiary bush - Bell shape - Sceaux Park", "Luis 3D",
		"https://sketchfab.com/3d-models/topiary-bush-bell-shape-sceaux-park-ac98e638a0994e9e96884d7189af56eb",
		CC_BY, "Its leaves turned into pictures, recoloured."],
	["Purple flowers", "Geranium flower", "MyVisoin",
		"https://sketchfab.com/3d-models/geranium-flower-e2b49bd91dcd4bc3aecbd65160a38756",
		CC_BY, "Gathered into a clump and turned into a picture."],
	["Conifers in tubs", "Cypress tree", "ElectroNick",
		"https://sketchfab.com/3d-models/cypress-tree-249d8cb553a8469e9d645713f8e96ed1",
		CC_BY, "Turned into a picture, recoloured."],
	["Straw bales", "Hay bales", "Zbrojmistrz",
		"https://sketchfab.com/3d-models/hay-bales-d6e087f9a2a9416c94918f0503943c17",
		CC_BY, "Its straw picture, lightened, on our own bales."],
	["Wheelbarrow", "Rusty Wheelbarrow", "MrM0lten",
		"https://sketchfab.com/3d-models/rusty-wheelbarrow-2be2971dbfa742c292bfff11451d5bb8",
		CC_BY, "Fewer triangles, smaller picture."],
]
## [what, link]
const OTHERS := [
	["Rider and crowd: MakeHuman Community system assets (CC0)", "https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html"],
	["Skies, sand, stone, brick, slate, timber and cobbles: Poly Haven (CC0)", "https://polyhaven.com"],
	["Turf: ambientCG (CC0)", "https://ambientcg.com"],
	["Hydrangeas: ffish.asia / floraZia.com (CC0)", "https://sketchfab.com/ffishAsia-and-floraZia"],
	["Pots, tubs, buckets, trunk, broom, can and some plants: Poly Haven (CC0)", "https://polyhaven.com/models"],
	["Typefaces: League Gothic, Kalam and Barlow Semi Condensed (SIL Open Font Licence)", "https://openfontlicense.org"],
	["Made with Godot Engine (MIT licence)", "https://godotengine.org/license"],
]


static func text() -> String:
	var brass := UIKit.RED.to_html(false)
	var out := ""
	for work in CC_BY_WORKS:
		out += "[color=#%s]%s[/color]\n\"%s\" by %s\n[url]%s[/url]\nLicence CC BY 4.0: [url]%s[/url]\nChanges: %s\n\n" % [
			brass, work[0], work[1], work[2], work[3], work[4], work[5]]
	for other in OTHERS:
		out += "%s\n[url]%s[/url]\n\n" % other
	return out + "The buildings, trees, stand and fences are our own models. All sponsor names are invented."


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.4)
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
	column.add_child(UIKit.label("Credits", 46, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.custom_minimum_size = Vector2(980, 570)
	body.add_theme_font_override("normal_font", UIKit.TYPE)
	body.add_theme_font_size_override("normal_font_size", 18)
	body.add_theme_color_override("default_color", UIKit.INK)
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
