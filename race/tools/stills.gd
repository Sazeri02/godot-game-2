extends SceneTree
## Pictures of places: -- outdir  x,s,height,lookx,looks,looky[;...]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var ground := RaceGround.new(RaceCountry.new())
	root.add_child(ground)
	var camera := Camera3D.new()
	camera.fov = 62.0
	camera.far = 1600.0
	root.add_child(camera)
	camera.make_current()
	var n := 0
	for spot in a[1].split(";"):
		var v := spot.split_floats(",")
		camera.look_at_from_position(ground._on_ground(v[0], v[1], v[2]), ground._on_ground(v[3], v[4], v[5]))
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%02d.jpg" % [a[0], n], 0.92)
		n += 1
	quit()
