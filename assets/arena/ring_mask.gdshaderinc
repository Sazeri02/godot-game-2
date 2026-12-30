// How far inside the rails a place is, in metres; less than nothing outside. A ring with up to 24 corners, in order.
uniform vec2 ring[24];
uniform int ring_corners = 0;

float inside(vec2 p) {
	float near = 1e6;
	bool within = false;
	for (int i = 0; i < ring_corners; i++) {
		vec2 a = ring[i];
		vec2 b = ring[(i + 1) % ring_corners];
		vec2 ab = b - a;
		vec2 ap = p - a;
		near = min(near, length(ap - ab * clamp(dot(ap, ab) / dot(ab, ab), 0.0, 1.0)));
		if ((a.y > p.y) != (b.y > p.y) && p.x < ab.x * (p.y - a.y) / ab.y + a.x) {
			within = !within;
		}
	}
	return within ? near : -near;
}
