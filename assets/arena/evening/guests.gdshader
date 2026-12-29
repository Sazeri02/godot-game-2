shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The people nearest the ring, as scanned figures of 900 triangles. One mesh serves them all: every corner looks up who it
// belongs to and where that person's skin is in each pose, so a whole row is a single draw.
// INSTANCE_CUSTOM: person (0 to 11), a random number, brightness, 1 if they stand, 2 to 3 for how far through a stride they are.
uniform sampler2D poses : filter_nearest, repeat_disable; // a row for each person and pose; x, y, z and the slope
uniform sampler2D corners : filter_nearest, repeat_disable; // a row for each person; place on the picture, point, share of the head
uniform sampler2D colours : source_color, filter_linear_mipmap;
uniform sampler2D dye : filter_linear_mipmap;
uniform float now = 0.0;
uniform vec4 event; // see people_live.gdshader
uniform vec4 before;
uniform vec2 horse;
uniform float hush = 0.0;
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
// Ways to sit and to stand while nothing happens.
const int SITS[12] = int[](0, 1, 0, 4, 2, 5, 3, 23, 1, 7, 6, 8);
const int STANDS[12] = int[](12, 13, 12, 14, 13, 12, 14, 13, 12, 15, 16, 12);

float chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// x: hands clapping, y: dismay, z: on their feet; each comes and goes in a third of a second
vec3 answer(vec4 what, vec2 at, float luck, float other) {
	float t = now - what.z - distance(at, what.xy) / 30.0 - other * 0.35;
	float kind = floor(what.w);
	float share = fract(what.w);
	float part = step(luck, share);
	if (t < 0.0 || t > 14.0) {
		return vec3(0.0);
	}
	float come = smoothstep(0.0, 0.35, t);
	if (kind < 0.5) {
		float ends = 2.0 + share * 2.6 * other;
		return vec3(part * come * smoothstep(ends, ends - 0.4, t), 0.0, 0.0);
	}
	if (kind < 1.5) {
		float ends = 1.6 + 1.4 * other;
		return vec3(0.0, part * come * smoothstep(ends, ends - 0.6, t), 0.0);
	}
	float sits = 7.0 + 5.0 * other;
	return vec3(come * smoothstep(9.0 + 4.0 * other, 8.4 + 4.0 * other, t), 0.0, step(luck, 0.7) * smoothstep(0.1, 0.9, t) * smoothstep(sits, sits - 0.9, t));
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
	float other = fract(luck * 17.31);
	bool stands = INSTANCE_CUSTOM.w > 0.5;
	bool walks = INSTANCE_CUSTOM.w > 1.5;
	vec4 corner = texelFetch(corners, ivec2(VERTEX_ID, person), 0);
	int point = int(corner.z);
	int first = person * KINDS;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 mood = max(answer(event, root.xz, luck, other), answer(before, root.xz, luck, other) * step(event.z + 0.4, now));

	// Everyone shifts in their seat in their own time, never two at once.
	float turn = now / (7.0 + 9.0 * other) + luck * 53.0;
	float slot = floor(turn);
	float moved = smoothstep(0.0, 0.7 / (7.0 + 9.0 * other), fract(turn));
	int was = int(chance(slot - 1.0 + luck * 97.0) * 12.0);
	int is = int(chance(slot + luck * 97.0) * 12.0);
	int pose_was = stands ? STANDS[was] : SITS[was];
	int pose_is = stands ? STANDS[is] : SITS[is];
	vec3 at = vec3(0.0), out_ = vec3(0.0, 1.0, 0.0), neck = vec3(0.0);
	if (walks) {
		// Eight pictures of a stride for four of them, kept below everybody's poses.
		float step_ = (INSTANCE_CUSTOM.w - 2.0) * 8.0;
		int stride = 12 * KINDS + (person == 0 ? 0 : person - (person == 5 ? 4 : 5)) * 8;
		take(stride + int(step_) % 8, point, 1.0, at, out_, neck);
		take(stride + (int(step_) + 1) % 8, point, fract(step_), at, out_, neck);
		mood = vec3(0.0);
	} else {
		take(first + pose_was, point, 1.0, at, out_, neck);
		take(first + pose_is, point, moved, at, out_, neck);
	}
	if (hush > 0.0 && !stands && other < 0.55) {
		take(first + (other < 0.2 ? 4 : 0), point, hush, at, out_, neck);
	}
	float busy = max(mood.x, mood.y);
	if (busy > 0.0) {
		bool up = stands || mood.z > 0.02;
		float beat = 0.5 + 0.5 * sin(now * (17.0 + 9.0 * luck) + other * 40.0);
		if (mood.y > mood.x) {
			take(first + (up ? 19 : 11), point, mood.y, at, out_, neck);
		} else {
			vec3 a = at, n = out_, k = neck;
			take(first + (up ? 17 : 9), point, 1.0, a, n, k);
			take(first + (up ? 18 : 10), point, beat, a, n, k);
			if (up && luck < 0.10) {
				take(first + 20, point, 1.0, a, n, k);
				a.y += abs(sin(now * 7.0 + other * 6.0)) * 0.07 * mood.z;
			}
			float share = up && !stands ? max(mood.z, 0.0) : mood.x;
			a.z += up && !stands ? 0.30 : 0.0;
			at = mix(at, a, share);
			out_ = mix(out_, n, share);
			neck = mix(neck, k, share);
		}
	}

	// The head goes with the horse, the shoulders a little. Some are telling their neighbour something.
	vec2 there = horse - root.xz;
	vec2 home = MODEL_MATRIX[2].xz;
	float look = atan(there.x * home.y - there.y * home.x, dot(there, home));
	bool elsewhere = (pose_is == 7 || pose_is == 6 || pose_is == 14 || pose_is == 5) && hush < 0.5 && busy < 0.1;
	look = elsewhere ? (pose_is == 7 ? 0.0 : (fract(luck * 31.0) < 0.5 ? -1.0 : 1.0)) : clamp(look, -1.25, 1.25) * (0.75 + 0.35 * fract(luck * 47.0));
	look += sin(now * 0.7 + luck * 60.0) * 0.05;
	look *= walks ? 0.35 : 1.0;
	float chest = smoothstep(neck.y - 0.42, neck.y - 0.05, at.y);
	float angle = look * mix(0.28 * chest, 0.95, corner.w);
	at = neck + turned(at - neck, angle);
	out_ = turned(out_, angle);
	at.z += (0.05 * hush + 0.012 * sin(now * (0.5 + luck * 0.6) + other * 6.3)) * at.y;
	at.x *= 0.95 + 0.12 * fract(luck * 61.0);

	VERTEX = at;
	NORMAL = normalize(out_);
	UV = corner.xy;
	low = smoothstep(0.0, stands ? 0.5 : 0.75, at.y);
	COLOR.r = INSTANCE_CUSTOM.z;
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
