uniform vec4 fences[20]; // x and z of each fence, and the way it is jumped
uniform vec2 fence_size[20]; // half its width, and its spread
uniform int fence_count = 0;

// Where horses leave the ground and come down.
float trodden(vec2 p) {
	float most = 0.0;
	for (int i = 0; i < fence_count; i++) {
		vec2 d = p - fences[i].xy;
		vec2 way = fences[i].zw;
		float on = dot(d, way);
		float side = dot(d, vec2(-way.y, way.x)) / (fence_size[i].x * 0.7);
		float up = (on + 2.1) / 1.5;
		float down = (on - fence_size[i].y - 2.5) / 1.7;
		most = max(most, max(exp(-up * up), exp(-down * down)) * exp(-side * side * 1.4));
	}
	return most;
}
