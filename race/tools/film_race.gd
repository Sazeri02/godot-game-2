extends SceneTree
## Films a stretch of a race ridden by test hands: -- outdir from_second seconds fps skill luck [every nth frame]
const Hands := preload("res://race/tools/hands.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var fps := int(a[3])
	var race := Race.new()
	race.luck = int(a[5])
	root.add_child(race)
	await process_frame
	var camera := RaceCamera.new()
	race.add_child(camera)
	camera.follow(race.player)
	var screen: Node = null
	if ResourceLoader.exists("res://race/race_screen.gd"):
		screen = (load("res://race/race_screen.gd") as Script).new()
		screen.race = race
		screen.camera = camera
		root.add_child(screen)
	var hands := Hands.new(a[4], int(a[5]))
	race.stand_in = hands.ride
	var start := float(a[1])
	RenderingServer.render_loop_enabled = false
	for i in 3: await process_frame
	race.start()
	while race.clock < start - 0.25: await process_frame
	if a.size() > 7: race.player._fall()
	RenderingServer.render_loop_enabled = true
	while race.clock < start: await process_frame
	var step := int(a[6]) if a.size() > 6 else 1
	for i in int(float(a[2]) * fps):
		# Frames nobody keeps are not drawn, except the last few before one that is.
		RenderingServer.render_loop_enabled = i % step > step - 4 or i % step == 0
		await process_frame
		if i % step == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [a[0], int(start * fps) + i], 0.9)
	hands.off = 0.0
	quit()
