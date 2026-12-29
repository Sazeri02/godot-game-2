## The show photographer: one still of the best jump of a round, taken from its
## recording after the finish. Rides the real horse through the moment and puts
## it back, so nothing else in the ring notices.
extends Node

const SIZE := Vector2i(1200, 800)
## Ticks shown before the picture, for the mane, tail and reins to catch up.
const LEAD_IN := 40
## Metres of arena from the bottom to the top of the picture.
const FRAMING := 3.9
## Where to stand from the middle of the jump: ahead, to the side, up.
const PLACES: Array[Vector3] = [
	Vector3(6.0, 4.5, 1.0), Vector3(4.0, 6.0, 1.1), Vector3(7.5, 3.0, 1.3), Vector3(2.0, 7.0, 1.2),
	Vector3(8.0, 6.0, 1.6), Vector3(5.0, 3.6, 1.5),
]


## The jump worth printing: the highest that left the rails up, or {}.
## With `any`, a rail coming down will do.
## `fence` is its place in group jump_fences and `tick` the top of the flight.
static func best_jump(ride: RideRecording, any := false) -> Dictionary:
	if ride == null or ride.ticks() < 2:
		return {}
	var takeoffs := ride.events.filter(func(e: Array) -> bool: return e[1] == &"took_off")
	var spans := ReplayShots.jumps(ride)
	var best := {}
	for i in spans.size():
		var fence := int(takeoffs[i][2][0])
		if spans[i].x < ride.clock_from or not any and ride.events.any(func(e: Array) -> bool:
				return e[1] in [&"rail_knocked", &"rail_rubbed"] and int(e[2][0]) == fence):
			continue
		var top := spans[i].x
		for tick in range(spans[i].x, mini(spans[i].y, ride.ticks() - 1)):
			if ride.position(tick).y > ride.position(top).y:
				top = tick
		if best.is_empty() or ride.position(top).y > best.height:
			best = {"fence": fence, "tick": top, "height": ride.position(top).y}
	return best


## The picture, or null when no jump was good enough. `half_ring` keeps the camera inside the boards.
## `aside` puts the horse that many metres right of the middle, to leave room for words.
func take(ride: RideRecording, horse: HorseController, half_ring: Vector2, size := SIZE, aside := 0.0) -> Image:
	var jump := best_jump(ride)
	if jump.is_empty() and aside > 0.0:
		jump = best_jump(ride, true)
	var fences := get_tree().get_nodes_in_group(&"jump_fences")
	if jump.is_empty() or not is_instance_valid(horse) or jump.fence < 0 or jump.fence >= fences.size():
		return null
	var stood := horse.global_transform
	var pose := HorsePose.new()
	pose.copy_from(horse.pose)
	var speed := horse.speed
	var working := horse.is_physics_processing()
	horse.set_physics_process(false)
	# No frame goes by between these ticks, so each is drawn by hand: otherwise the picture is of a jump
	# that has only half blended in from the canter, with the rider still sitting up.
	var drawn := horse.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is ModelHorse)
	for tick in range(maxi(jump.tick - LEAD_IN, 0), jump.tick + 1):
		ride.read_pose(tick, horse.pose)
		horse.show_recorded(ride.transform(tick), 1.0 / RideRecording.TICKS_PER_SECOND)
		for visual: ModelHorse in drawn:
			visual.draw_now(1.0 / RideRecording.TICKS_PER_SECOND)
	horse.reset_physics_interpolation()

	var view := SubViewport.new()
	view.size = size
	view.msaa_3d = Viewport.MSAA_4X
	view.world_3d = get_viewport().find_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.2
	camera.far = 600.0
	view.add_child(camera)
	# The same print as the rest of the game.
	var film := ArenaFilm.new()
	view.add_child(film)
	add_child(view)
	var at := ride.transform(jump.tick)
	var aim := at.origin * Vector3(1.0, 0.72, 1.0) + Vector3.UP * 1.25 - at.basis.z * 0.45
	camera.global_position = _place(at, half_ring, fences)
	camera.look_at(aim)
	camera.fov = clampf(rad_to_deg(2.0 * atan(FRAMING * 0.5 / camera.global_position.distance_to(aim))), 12.0, 60.0)
	camera.h_offset = -aside
	camera.make_current()
	# The skeleton is drawn one frame after it is posed.
	for i in 2:
		await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	view.queue_free()
	if is_instance_valid(horse):
		for visual: ModelHorse in drawn:
			visual.draw_by_frames()
		horse.pose.copy_from(pose)
		horse.show_recorded(stood, 1.0 / RideRecording.TICKS_PER_SECOND)
		horse.speed = speed
		horse.reset_physics_interpolation()
		horse.set_physics_process(working)
	return picture


## The first place inside the boards with nothing standing in front of the horse.
static func _place(at: Transform3D, half_ring: Vector2, fences: Array) -> Vector3:
	var middle := at.origin * Vector3(1, 0, 1)
	var ahead := -at.basis.z
	var side := ahead.cross(Vector3.UP)
	var best := middle + ahead * 6.0 + side * 4.5 + Vector3.UP
	var least := INF
	for i in PLACES.size():
		for hand: float in [1.0, -1.0]:
			var place := middle + ahead * PLACES[i].x + side * PLACES[i].y * hand + Vector3.UP * PLACES[i].z
			var cost := i * 0.3
			cost += 20.0 * maxf(absf(place.x) - half_ring.x + 0.8, 0.0) + 20.0 * maxf(absf(place.z) - half_ring.y + 0.8, 0.0)
			for fence: Node3D in fences:
				var foot := fence.global_position * Vector3(1, 0, 1)
				if foot.distance_to(middle) < 2.5:
					continue
				var eye := place * Vector3(1, 0, 1)
				var near := Geometry3D.get_closest_point_to_segment(foot, eye, middle)
				cost += 6.0 * maxf(3.0 - near.distance_to(foot), 0.0)
			if cost < least:
				least = cost
				best = place
	return best
