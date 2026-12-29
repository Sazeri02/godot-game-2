shader_type spatial;
render_mode cull_disabled, unshaded;
// Birds on a ridge until `since`; then up, twice round the court, and home. INSTANCE_CUSTOM: four random numbers.
uniform float now = 0.0;
uniform float since = -99.0;
uniform vec2 horse;
uniform float hush;
uniform float murmur;
varying float grey;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = now - since - INSTANCE_CUSTOM.x * 0.9;
	float gone = smoothstep(0.0, 2.5, t) * (1.0 - smoothstep(13.0, 17.0, t));
	float flap = sin((t + INSTANCE_CUSTOM.y) * 34.0) * step(0.001, gone);
	float turn = t * 0.75 + INSTANCE_CUSTOM.y * 0.9;
	vec3 ring = vec3(cos(turn - 1.8) * (30.0 + INSTANCE_CUSTOM.z * 8.0), 15.0 + INSTANCE_CUSTOM.w * 5.0 + sin(turn * 2.0) * 2.0, sin(turn - 1.8) * (24.0 + INSTANCE_CUSTOM.z * 7.0));
	vec3 at = mix(root, ring, gone);
	vec3 v = VERTEX;
	if (gone > 0.001) {
		v.y += abs(v.x) * flap * 0.9;
		vec3 way = normalize(vec3(-sin(turn - 1.8), 0.0, cos(turn - 1.8)));
		v = -way * v.z + vec3(way.z, 0.0, -way.x) * v.x + vec3(0.0, v.y, 0.0);
	} else {
		v = mat3(MODEL_MATRIX) * vec3(v.x * 0.16, v.y + (0.12 - abs(v.z) * 0.2) * step(abs(v.x), 0.06), v.z);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + v, 1.0);
	grey = 0.16 + INSTANCE_CUSTOM.w * 0.16;
}

void fragment() {
	ALBEDO = vec3(grey, grey * 1.02, grey * 1.10);
}
