## The shortest line a horse can ride between two places with headings, turning
## no tighter than a given radius (turn, straight, turn). Flat: x and z only.
extends RefCounted

const STEP := 1.0


## Points from `from` to `to`, about a metre apart. Headings in degrees as in the
## course data (0 = -Z, -90 = +X).
static func path(from: Vector3, from_heading: float, to: Vector3, to_heading: float, radius: float) -> PackedVector3Array:
	# Work in a plane where angles run anticlockwise from +x, with y = -z.
	var a := Vector2(from.x, -from.z)
	var b := Vector2(to.x, -to.z)
	var ha := deg_to_rad(from_heading) + PI / 2.0
	var hb := deg_to_rad(to_heading) + PI / 2.0
	var best: Array = []
	var best_length := INF
	# +1 turns left, -1 turns right.
	for first: int in [1, -1]:
		for last: int in [1, -1]:
			var c1 := a + Vector2.from_angle(ha + first * PI / 2.0) * radius
			var c2 := b + Vector2.from_angle(hb + last * PI / 2.0) * radius
			var between := c2 - c1
			var distance := between.length()
			var course := between.angle()
			var straight := distance
			if first != last:
				if distance < radius * 2.0:
					continue
				straight = sqrt(distance * distance - 4.0 * radius * radius)
				course += first * asin(radius * 2.0 / distance)
			var turn1 := fposmod((course - ha) * first, TAU)
			var turn2 := fposmod((hb - course) * last, TAU)
			# A turn of a whisker under a full circle is really no turn.
			if turn1 > TAU - 0.001:
				turn1 = 0.0
			if turn2 > TAU - 0.001:
				turn2 = 0.0
			var total := (turn1 + turn2) * radius + straight
			if total < best_length:
				best_length = total
				best = [first, last, turn1, straight, turn2, course]
	var points := PackedVector3Array()
	var at := a
	var heading := ha
	for leg: Array in [[best[0], best[2] * radius], [0, best[3]], [best[1], best[4] * radius]]:
		var left: float = leg[1]
		while left > 0.0001:
			points.append(Vector3(at.x, 0, -at.y))
			var step := minf(STEP, left)
			var turn: float = leg[0] * step / radius
			at += Vector2.from_angle(heading + turn / 2.0) * step
			heading += turn
			left -= step
	points.append(to)
	return points
