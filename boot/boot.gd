extends Node
## Opens the first game scene that exists, so no other folder has to edit project.godot.

const ENTRY_SCENES: Array[String] = [
	"res://ui/main_menu.tscn",
	"res://levels/grand_prix.tscn",
	"res://boot/placeholder.tscn",
]


func _ready() -> void:
	for path in ENTRY_SCENES:
		if ResourceLoader.exists(path):
			get_tree().change_scene_to_file.call_deferred(path)
			return
