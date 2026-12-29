class_name YardThings
extends MeshInstance3D
## A barrow and broom, a tack trunk, buckets and a can left by the way in: one mesh, one picture.
## Built from scanned models (see assets/CREDITS.md); already placed in the venue's own metres.

const HERE := "res://assets/arena/evening/"


func _init() -> void:
	name = "YardThings"
	var scene: Node = (load(HERE + "yard_things.glb") as PackedScene).instantiate()
	mesh = (scene.find_children("*", "MeshInstance3D")[0] as MeshInstance3D).mesh
	scene.free()
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(HERE + "yard_things.webp")
	material.roughness = 0.85
	material.metallic_specular = 0.25
	material_override = material
	# Small things against a shaded wall: their shadows would double the triangles for little to see.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
