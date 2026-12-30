shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The scanned people of guests.gdshader, let out of their seats: each stands, runs, or holds on for dear life.
// INSTANCE_CUSTOM: person (0 to 11), a random number for the clothes, a pose from 0 to 23
// (or, below nought, minus one and how far through a stride they are), brightness.
uniform sampler2D poses : filter_nearest, repeat_disable; // a row for each person and pose; x, y, z and the slope
uniform sampler2D corners : filter_nearest, repeat_disable; // a row for each person; place on the picture, point, share of the head
uniform sampler2D colours : source_color, filter_linear_mipmap;
uniform sampler2D dye : filter_linear_mipmap;
uniform vec3 sun = vec3(1.02, 0.90, 0.75);
uniform vec3 to_sun = vec3(-0.5346, 0.4540, 0.7128);
uniform vec3 sky = vec3(0.52, 0.53, 0.56);
uniform vec3 ground = vec3(0.36, 0.27, 0.18);
varying flat vec3 top_colour;
varying float low;
varying flat float dyed;

const int KINDS = 24;
const vec3 TOPS[20] = vec3[](
	vec3(0.86, 0.83, 0.76), vec3(0.62, 0.66, 0.72), vec3(0.09, 0.12, 0.22), vec3(0.34, 0.45, 0.62),
	vec3(0.56, 0.48, 0.34), vec3(0.24, 0.28, 0.20), vec3(0.66, 0.40, 0.36), vec3(0.17, 0.25, 0.17),
	vec3(0.84, 0.76, 0.62), vec3(0.42, 0.09, 0.09), vec3(0.14, 0.27, 0.44), vec3(0.66, 0.46, 0.16),
	vec3(0.40, 0.43, 0.32), vec3(0.55, 0.22, 0.14), vec3(0.24, 0.23, 0.25), vec3(0.50, 0.40, 0.30),
	vec3(0.90, 0.88, 0.84), vec3(0.72, 0.76, 0.80), vec3(0.80, 0.62, 0.62), vec3(0.46, 0.52, 0.42));

float chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

vec3 slope(float n) {
	vec2 e = vec2(mod(n, 32.0), floor(n / 32.0)) / 31.0 * 2.0 - 1.0;
	vec3 s = vec3(e.x, 1.0 - abs(e.x) - abs(e.y), e.y);
	if (s.y < 0.0) {
		s.xz = (1.0 - abs(s.zx)) * vec2(s.x >= 0.0 ? 1.0 : -1.0, s.z >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(s);
}

void take(int row, int point, float share, inout vec3 at, inout vec3 out_, inout vec3 neck) {
	vec4 there = texelFetch(poses, ivec2(point, row), 0);
	at = mix(at, there.xyz, share);
	out_ = mix(out_, slope(there.w), share);
	neck = mix(neck, texelFetch(poses, ivec2(953, row), 0).xyz, share);
}

vec3 turned(vec3 v, float angle) {
	float s = sin(angle), c = cos(angle);
	return vec3(v.x * c + v.z * s, v.y, v.z * c - v.x * s);
}

void vertex() {
	int person = int(INSTANCE_CUSTOM.x + 0.5);
	float luck = INSTANCE_CUSTOM.y;
	vec4 corner = texelFetch(corners, ivec2(VERTEX_ID, person), 0);
	int point = int(corner.z);
	vec3 at = vec3(0.0), out_ = vec3(0.0, 1.0, 0.0), neck = vec3(0.0);
	if (INSTANCE_CUSTOM.z < -0.5) {
		float step_ = (-INSTANCE_CUSTOM.z - 1.0) * 8.0;
		int stride = 12 * KINDS + (person == 0 ? 0 : person - (person == 5 ? 4 : 5)) * 8;
		take(stride + int(step_) % 8, point, 1.0, at, out_, neck);
		take(stride + (int(step_) + 1) % 8, point, fract(step_), at, out_, neck);
	} else {
		take(person * KINDS + int(INSTANCE_CUSTOM.z), point, 1.0, at, out_, neck);
	}
	VERTEX = at;
	NORMAL = normalize(out_);
	UV = corner.xy;
	low = 1.0;
	COLOR.r = INSTANCE_CUSTOM.w;
	dyed = step(0.34, fract(luck * 23.9));
	top_colour = TOPS[int(fract(luck * 91.7) * 20.0)] * 0.82 * (0.85 + 0.3 * fract(luck * 53.1));
}

void fragment() {
	vec3 c = texture(colours, UV).rgb;
	// Two in three wear a top of another colour than the one they were scanned in.
	float cloth = texture(dye, UV).r;
	c = mix(c, top_colour * cloth * 2.0, smoothstep(0.05, 0.12, cloth) * dyed);
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.72, 0.80, 0.98), smoothstep(0.004, 0.03, min(c.r, c.b) - c.g)); // a scanned purple jumper that turned up everywhere
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz);
	float lit = max(dot(n, to_sun), 0.0);
	vec3 above = mix(ground, sky, 0.5 + 0.5 * n.y);
	float edge = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	ALBEDO = c * COLOR.r * (sun * lit + above * mix(0.45, 1.0, low) * (1.0 + 0.5 * edge));
}
