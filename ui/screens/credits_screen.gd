## Attribution shown in the game, as the CC BY assets require. Keep in step with
## assets/CREDITS.md (the level tests check the links).
extends Control

signal closed

const CC_BY := "http://creativecommons.org/licenses/by/4.0/"
## [what, title, creator, source, licence, changes]
const CC_BY_WORKS := [
	["Horse", "Akhal-Teke Stallion, Rigged & Animated", "Animal Animator (animalanimator.com)",
		"https://sketchfab.com/3d-models/akhal-teke-stallion-rigged-animated-3d-model-3d6e93ffd4154c308ee2e35cfde3bc42",
		CC_BY, "Its skeleton, eyes, hair picture, trot and gallop. Tack and most animation are our own."],
	["Body and mane of the horse", "1801005 - Ping Pong", "artylobster",
		"https://sketchfab.com/3d-models/f753ec2a20c24063ac0b9bccd04329b2",
		CC_BY, "New shape, mane and coats, fitted to our skeleton."],
	["Muscles and skin of the coat", "Photographs on iNaturalist", "Donsky, Thomas Wilson, Sandy Wolkenberg, Emmett Collins-Sussman, olmagon, Hunter Hammil, Melissa Meadows, Bailey Duncan, Ricard Busquets Reverte, Fátima Helena Yáñez and Nico Hernandez",
		"https://www.inaturalist.org/observations/282439235",
		CC_BY, "Laid on the horse, turned into relief and baked into its coats. More of the photographs: [url]https://www.inaturalist.org/observations/372539502[/url] [url]https://www.inaturalist.org/observations/383288530[/url] [url]https://www.inaturalist.org/observations/225502900[/url] [url]https://www.inaturalist.org/observations/139055376[/url] [url]https://www.inaturalist.org/observations/175540588[/url] [url]https://www.inaturalist.org/observations/304020091[/url] [url]https://www.inaturalist.org/observations/369455406[/url] [url]https://www.inaturalist.org/observations/257538983[/url] [url]https://www.inaturalist.org/observations/370170871[/url] [url]https://www.inaturalist.org/observations/286116264[/url] [url]https://www.inaturalist.org/observations/201378809[/url] [url]https://www.inaturalist.org/observations/99349310[/url] [url]https://www.inaturalist.org/observations/54050986[/url] [url]https://www.inaturalist.org/observations/203734455[/url]"],
	["Spectators", "HSRD-100", "Digital Reality Lab",
		"https://huggingface.co/datasets/digitalrealitylab/HSRD-100",
		CC_BY, "Twelve scans of people, reduced, given joints, reposed and partly recoloured."],
	["Labrador on the gate", "PI360 DIY scanner - Goodboy textured", "x3msnake",
		"https://sketchfab.com/3d-models/70f577d790e14cf6bea3c687019b6848",
		CC_BY, "Ground cut away, reduced and rebaked."],
	["Dog asleep at the gate", "Sleeping dog", "sv.stats",
		"https://sketchfab.com/3d-models/080f713b50d547ccba7e7058d1b6673b",
		CC_BY, "Reduced and rebaked."],
	["Riders walking behind the rail", "1801005 - Ping Pong", "artylobster",
		"https://sketchfab.com/3d-models/f753ec2a20c24063ac0b9bccd04329b2",
		CC_BY, "New proportions, coat, mane and tack, turned into pictures."],
	["Horse's snort", "horse snort 2.wav", "ERH",
		"https://freesound.org/s/32043/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Galloping horse", "20070918.galloping.horse.wav", "dobroide",
		"https://freesound.org/s/41180/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Farrier in the yard", "Farrier - Hammering Horseshoe", "SilverPadfoot",
		"https://freesound.org/s/180238/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Farrier in the yard", "Farrier - Hammering Horseshoe", "SilverPadfoot",
		"https://freesound.org/s/180243/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Swallows", "Haarapääsky, laulu, kesä / A swallow, barn swallow singing on a wire, some distant other birds in the bg", "YleArkisto",
		"https://freesound.org/s/267269/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Horse's voice", "Horse Nicker 2.wav", "GoodListener",
		"https://freesound.org/s/322449/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Horse's snort", "Horse Snort 2.wav", "GoodListener",
		"https://freesound.org/s/322454/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Gate latch", "latch_close (2).flac", "Troutpack",
		"https://freesound.org/s/590114/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Tack and breath", "Horse In Harness", "Thimblerig",
		"https://freesound.org/s/642555/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Murmur of the crowd", "Mumbling crowd - people talking background sound", "imagefilm.berlin",
		"https://freesound.org/s/746444/",
		CC_BY, "Cut into short takes, filtered and levelled."],
	["Wood pigeon", "Wood Pigeon in the Rain", "naturenotesuk",
		"https://freesound.org/s/816581/",
		CC_BY, "Cut into short takes, filtered and levelled."],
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
	["Fishing boat on the sands", "Brighton Boat RX118", "artfletch",
		"https://sketchfab.com/3d-models/brighton-boat-rx118-ddc017282e254aaebd90d8d2e778dba8",
		CC_BY, "Ground cut away, reduced."],
	["White fishing boat on the sands", "Small Fishing Boat", "artfletch",
		"https://sketchfab.com/3d-models/small-fishing-boat-7e2f6cc030b6405c97606b1668d76beb",
		CC_BY, "Ground cut away, reduced."],
	["Rowing boat on the sands", "Old Boat", "donnichols",
		"https://sketchfab.com/3d-models/old-boat-a9ce4ca0cac14f448c72bb94ad193437",
		CC_BY, "Reduced, smaller picture."],
	["Driftwood", "Large Pine Driftwood (Pacific Northwest)", "Crew Froebel",
		"https://sketchfab.com/3d-models/large-pine-driftwood-pacific-northwest-95d1087e513e4fb992a27b7b8a05ca9e",
		CC_BY, "Cut from its ground, reduced."],
	["Lobster pots on the sands", "Lobster Pot", "Dari",
		"https://sketchfab.com/3d-models/lobster-pot-70315bbed83040ddb011e0ae398fee73",
		CC_BY, "Smaller picture."],
	["Fountain in the square", "Fontana dei Delfini", "iwalk",
		"https://sketchfab.com/3d-models/fontana-dei-delfini-6a96b7274b38435f8659c3942ac56f46",
		CC_BY, "Reduced, light baked again."],
]
## [what, link]
const OTHERS := [
	["Rider and crowd: MakeHuman Community system assets (CC0)", "https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html"],
	["Skies, sand, stone, brick, slate, timber and cobbles: Poly Haven (CC0)", "https://polyhaven.com"],
	["Hooves, poles, breath, applause, yard, sea, gulls, town square and snow: recordings by people on Freesound (CC0), listed in assets/CREDITS.md", "https://freesound.org"],
	["Loudspeaker of the next ring: Andy Minter, LibriVox (public domain)", "https://archive.org/details/some_experiences_of_irish_r_m_librivox"],
	["Turf: ambientCG (CC0)", "https://ambientcg.com"],
	["Hydrangeas: ffish.asia / floraZia.com (CC0)", "https://sketchfab.com/ffishAsia-and-floraZia"],
	["Fields, hedges, walls and the November sky: Poly Haven (CC0)", "https://polyhaven.com"],
	["Church bells: St Peter's, Langwathby, radio aporee (public domain)", "https://archive.org/details/aporee_54988_62864"],
	["Pots, tubs, buckets, trunk, broom, can and some plants: Poly Haven (CC0)", "https://polyhaven.com/models"],
	["The town square, the bay, winter sky, spruces, sand and snow: Poly Haven (CC0)", "https://polyhaven.com/hdris"],
	["Mountains round the lake: drawn from heights and air photographs, ©swisstopo", "https://www.swisstopo.admin.ch"],
	["Typeface: Besley, by Owen Earl (SIL Open Font Licence)", "https://openfontlicense.org"],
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
	add_child(UIKit.dim())
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(UIKit.label("Credits", 46, UIKit.INK, UIKit.HEAD))
	column.add_child(UIKit.rule())

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.custom_minimum_size = Vector2(980, 440)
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
