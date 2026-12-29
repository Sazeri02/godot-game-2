shader_type spatial;
render_mode unshaded, shadows_disabled;
// A dog that watches the horse go by. Lit like the people round it, see guests.gdshader.
uniform sampler2D coat : source_color, filter_linear_mipmap;
uniform float now = 0.0;
uniform vec2 horse;
uniform vec2 neck = vec2(0.40, 0.08); // how high and how far forward the head begins
uniform float wag = 0.0; // how far back the tail begins; 0 when it sits on it
uniform vec3 sun = vec3(1.12, 0.84, 0.56);
uniform vec3 to_sun = vec3(-0.5346, 0.4540, 0.7128);

vec2 turned(vec2 v, float a) {
	return vec2(v.x * cos(a) + v.y * sin(a), v.y * cos(a) - v.x * sin(a));
}

void vertex() {
	vec2 there = horse - MODEL_MATRIX[3].xz;
	vec2 home = MODEL_MATRIX[2].xz;
	float look = clamp(atan(there.x * home.y - there.y * home.x, dot(there, home)), -0.8, 0.8);
	// It loses interest now and then, and pants.
	look *= smoothstep(-0.5, 0.1, sin(now * 0.31) + 0.5 * sin(now * 0.83));
	float head = smoothstep(neck.x, neck.x + 0.10, VERTEX.y) * smoothstep(neck.y - 0.1, neck.y + 0.05, VERTEX.z);
	VERTEX.xz = turned(VERTEX.xz - vec2(0.0, neck.y), look * head) + vec2(0.0, neck.y);
	NORMAL.xz = turned(NORMAL.xz, look * head);
	VERTEX.y += head * 0.004 * sin(now * 19.0) * step(0.2, sin(now * 0.4));
	if (wag > 0.0 && VERTEX.z < -wag && VERTEX.y > 0.2) {
		VERTEX.x += (-wag - VERTEX.z + max(VERTEX.y - 0.28, 0.0)) * 0.45 * sin(now * 15.0) * smoothstep(-0.2, 0.5, sin(now * 0.6));
	}
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 above = mix(vec3(0.36, 0.27, 0.18), vec3(0.50, 0.52, 0.60), 0.5 + 0.5 * n.y);
	ALBEDO = texture(coat, UV).rgb * (sun * max(dot(n, to_sun), 0.0) + above);
}
