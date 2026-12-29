shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Spectators who follow the round. The sheet holds 19 people seated (watching, clapping twice, hands on head, up and
// cheering, and two easier ways of sitting) and 10 standing (watching,
// clapping, arms up), each from in front, half and three quarters round, turned to face the ring.
// INSTANCE_CUSTOM: person (0 to 18 seated, 19 to 28 standing),
// a random number, brightness, 1 while a figure stands in for them (see near_guests.gd).
uniform sampler2D sheet : source_color, filter_linear_mipmap;
uniform sampler2D dye : filter_linear_mipmap;
uniform float now = 0.0;
uniform vec4 event; // where (x, z), when, and what: 0 claps, 1 groans, 2 everybody up; the fraction is how many
uniform vec4 before; // the one before that, which may still be dying away
uniform vec2 horse;
uniform float hush = 0.0; // a fence is coming: hands still, everybody leans in
uniform float murmur = 0.0;
uniform vec3 light = vec3(1.0);
uniform float roofed = 0.0; // how much of the light comes only from above
uniform vec3 rim = vec3(0.0); // low sun from behind them
varying flat vec2 tile;
varying flat float bright;
varying flat vec3 top_colour;

const vec3 TOPS[20] = vec3[](
	vec3(0.86, 0.83, 0.76), vec3(0.62, 0.66, 0.72), vec3(0.09, 0.12, 0.22), vec3(0.34, 0.45, 0.62),
	vec3(0.56, 0.48, 0.34), vec3(0.24, 0.28, 0.20), vec3(0.66, 0.40, 0.36), vec3(0.17, 0.25, 0.17),
	vec3(0.84, 0.76, 0.62), vec3(0.42, 0.09, 0.09), vec3(0.14, 0.27, 0.44), vec3(0.66, 0.46, 0.16),
	vec3(0.40, 0.43, 0.32), vec3(0.55, 0.22, 0.14), vec3(0.24, 0.23, 0.25), vec3(0.50, 0.40, 0.30),
	vec3(0.90, 0.88, 0.84), vec3(0.72, 0.76, 0.80), vec3(0.80, 0.62, 0.62), vec3(0.46, 0.52, 0.42));

// x: hands clapping, y: dismay, z: on their feet
vec3 answer(vec4 what, vec2 at, float luck, float other) {
	float t = now - what.z - distance(at, what.xy) / 30.0 - other * 0.35;
	if (t < 0.0 || t > 14.0) {
		return vec3(0.0);
	}
	float kind = floor(what.w);
	float share = fract(what.w);
	float taking_part = step(luck, share);
	if (kind < 0.5) {
		return vec3(taking_part * step(t, 2.0 + share * 2.6 * other), 0.0, taking_part * step(other, 0.02 * share) * step(t, 2.0));
	}
	if (kind < 1.5) {
		return vec3(0.0, taking_part * step(t, 1.3 + 1.4 * other), 0.0);
	}
	return vec3(step(t, 9.0 + 4.0 * other), 0.0, step(other, 0.10) * step(t, 7.0 + 5.0 * other));
}

void vertex() {
	float person = floor(INSTANCE_CUSTOM.x + 0.5);
	float luck = INSTANCE_CUSTOM.y;
	float other = fract(luck * 17.31);
	bool stands = person > 18.5;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 mood = max(answer(event, root.xz, luck, other), answer(before, root.xz, luck, other) * step(event.z + 0.4, now));
	float claps = max(mood.x, step(fract(luck * 7.7), murmur * 0.5)) * (1.0 - step(0.5, hush) * step(mood.x, 0.5));
	float beat = fract(now * (2.2 + luck * 1.3) + other);
	bool up = mood.z > 0.5;
	float pose = up ? 4.0 : mood.y > 0.5 ? 3.0 : claps > 0.5 ? (beat < 0.5 ? 1.0 : 2.0) : 0.0;
	if (pose < 0.5) {
		// Now and then somebody sits another way; before a fence more of them lean on their knees.
		float shift = fract(sin(floor(now / (11.0 + 9.0 * other) + luck * 7.0) * 12.99 + luck * 78.2) * 437.5);
		pose = hush > 0.5 && shift < 0.5 ? 5.0 : shift < 0.26 ? 0.0 : shift < 0.62 ? 5.0 : 6.0;
	}

	// Everyone faces the ring and turns part of the way after the horse.
	vec2 to = normalize(CAMERA_POSITION_WORLD.xz - root.xz);
	vec2 side = vec2(to.y, -to.x);
	vec2 there = normalize(horse - root.xz + vec2(0.001));
	vec2 home = normalize(MODEL_MATRIX[2].xz);
	vec2 face = normalize(home + there * 0.7 + vec2(fract(luck * 31.0) - 0.5, fract(luck * 47.0) - 0.5) * 1.1);
	float round_to = dot(face, side);
	float turned = degrees(atan(abs(round_to), dot(face, to)));
	float view = clamp(floor(turned / (stands && !up && claps < 0.5 ? 45.0 : 29.0) + 0.5), 0.0, 2.0);
	float index = !stands ? person * 21.0 + pose * 3.0 + view
			: up ? 432.0 + (person - 19.0) * 6.0 + view
			: claps > 0.5 && beat > 0.45 ? 429.0 + (person - 19.0) * 6.0 + view
			: 399.0 + (person - 19.0) * 3.0 + view;
	tile = vec2(mod(index, 26.0), floor(index / 26.0 + 0.001));

	vec2 card = stands && !up && !(claps > 0.5 && beat > 0.45) ? vec2(1.09, 1.98) : up || stands ? vec2(1.58, 2.17) : vec2(1.085, 1.49);
	float size = length(MODEL_MATRIX[1].xyz) * (1.0 - INSTANCE_CUSTOM.w);
	float high = VERTEX.y;
	card *= vec2(0.93 + 0.16 * fract(luck * 61.0), 1.0); // some are broader
	float lean = sin(now * (0.5 + luck * 0.6) + other * 6.3) * 0.018;
	float hop = up ? abs(sin(now * (6.0 + other * 3.0) + luck * 40.0)) * 0.10 : claps * abs(sin(beat * PI)) * 0.012;
	vec3 at = root + vec3(side.x, 0.0, side.y) * (VERTEX.x * card.x + lean * high * high) * size;
	at += vec3(there.x, 0.0, there.y) * high * (0.16 * hush - 0.12 * mood.y) * size;
	at.y += high * card.y * size + hop;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	UV.x = round_to < 0.0 ? 1.0 - UV.x : UV.x;
	UV = clamp(UV, vec2(0.012), vec2(0.988));
	bright = INSTANCE_CUSTOM.z;
	top_colour = TOPS[int(fract(luck * 91.7) * 20.0)] * (0.85 + 0.3 * fract(luck * 53.1));
}

void fragment() {
	vec2 cells = vec2(26.0, 19.0);
	vec4 c = texture(sheet, (tile + UV) / cells);
	float cloth = texture(dye, (tile + UV) / cells).r;
	float over = textureLod(sheet, (tile + vec2(UV.x, max(UV.y - 0.012, 0.0))) / cells, 0.0).a;
	vec3 above = vec3(mix(1.0, mix(1.35, 0.40, smoothstep(0.15, 0.95, UV.y)), roofed));
	c.rgb = mix(c.rgb, vec3(dot(c.rgb, vec3(0.33))) * vec3(0.72, 0.80, 0.98), smoothstep(0.004, 0.03, min(c.r, c.b) - c.g)); // see guests.gdshader
	ALBEDO = c.rgb * mix(vec3(1.0), top_colour, cloth) * light * bright * above + rim * c.rgb * (1.0 - over) * smoothstep(0.6, 0.1, UV.y);
	ALPHA = smoothstep(0.42, 0.85, c.a);
}
