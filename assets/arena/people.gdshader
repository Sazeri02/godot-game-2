shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Spectators rendered offline in a few poses. 0 to 17 sit (rest, clap, clap, cheer), 18 to 29 stand (rest, clap).
// INSTANCE_CUSTOM: person, a random number, brightness, mirrored.
uniform sampler2D sheet : source_color, filter_linear_mipmap;
uniform sampler2D dye : filter_linear_mipmap; // red: the top, green: the hat. These take a colour per person.
uniform float clapping = 0.0; // share of people who clap
uniform float cheering = 0.0; // share of people with their arms up
uniform float gain = 1.3;
uniform vec3 light = vec3(1.0); // the pictures were lit by the sun: this turns them to lamplight
uniform float evening = 0.0; // 1 for a dark stand: soft focus, dark clothes, no straw hats, light only from above
varying flat vec2 tile;
varying flat float bright;
varying flat vec3 top_colour;
varying flat vec3 hat_colour;

// Mostly linen, navy, sky blue and white, with a few strong colours, like a real summer crowd.
const vec3 TOPS[16] = vec3[](
	vec3(1.00, 0.97, 0.90), vec3(0.95, 0.96, 1.00), vec3(0.10, 0.15, 0.32), vec3(0.42, 0.58, 0.82),
	vec3(0.80, 0.70, 0.52), vec3(0.62, 0.74, 0.90), vec3(0.95, 0.62, 0.60), vec3(0.20, 0.32, 0.20),
	vec3(0.98, 0.90, 0.78), vec3(0.62, 0.10, 0.12), vec3(0.16, 0.36, 0.62), vec3(0.92, 0.72, 0.28),
	vec3(0.55, 0.60, 0.46), vec3(0.80, 0.30, 0.20), vec3(0.36, 0.34, 0.36), vec3(0.72, 0.82, 0.74));
const vec3 HATS[6] = vec3[](
	vec3(0.86, 0.68, 0.42), vec3(1.00, 0.94, 0.82), vec3(0.78, 0.58, 0.34), vec3(0.95, 0.80, 0.58),
	vec3(0.14, 0.18, 0.32), vec3(0.98, 0.96, 0.92));

void vertex() {
	float person = floor(INSTANCE_CUSTOM.x + 0.5);
	float luck = INSTANCE_CUSTOM.y;
	float other = fract(luck * 17.31);
	bool sits = person < 17.5;
	float beat = fract(TIME * (1.9 + luck * 1.1) + other);
	float pose = 0.0;
	if (other < clapping) {
		pose = sits ? (beat < 0.5 ? 1.0 : 2.0) : 1.0;
	}
	float hop = 0.0;
	if (luck < cheering) {
		pose = sits ? 3.0 : 1.0;
		hop = abs(sin(TIME * (5.0 + other * 2.0) + luck * 40.0)) * 0.10;
	}
	float index = sits ? person * 4.0 + pose : 72.0 + (person - 18.0) * 2.0 + pose;
	tile = vec2(mod(index, 12.0), floor(index / 12.0 + 0.001));
	vec3 root = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec2 to = normalize(CAMERA_POSITION_WORLD.xz - root.xz);
	float lean = sin(TIME * (0.4 + luck * 0.5) + other * 6.3) * 0.03 * VERTEX.y;
	vec3 at = root + vec3(to.y, 0.0, -to.x) * (VERTEX.x + lean) * size + vec3(0.0, VERTEX.y * size + hop, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	UV.x = mix(UV.x, 1.0 - UV.x, INSTANCE_CUSTOM.w);
	bright = INSTANCE_CUSTOM.z;
	top_colour = TOPS[int(fract(luck * 91.7) * 16.0)] * (0.85 + 0.3 * fract(luck * 53.1));
	hat_colour = HATS[int(fract(luck * 37.9) * 6.0)];
	// Most people wear a cap, a dark hat or nothing much: straw is one in four.
	if (fract(luck * 113.7) > 0.25) {
		hat_colour = mix(vec3(0.10, 0.08, 0.07), vec3(0.34, 0.27, 0.21), fract(luck * 201.3));
	}
	top_colour = mix(vec3(dot(top_colour, vec3(0.33))), top_colour, 0.72) * 0.86;
	// Hats become dark caps and hair at night.
	hat_colour = mix(hat_colour, mix(vec3(0.05, 0.045, 0.05), vec3(0.20, 0.13, 0.08), fract(luck * 71.3)), evening);
	top_colour = mix(top_colour, mix(vec3(dot(top_colour, vec3(0.33))), top_colour, 0.65) * 0.85, evening);
}

void fragment() {
	vec2 at = (tile + UV) / vec2(12.0, 8.0);
	float soft = evening * 0.4;
	vec4 c = texture(sheet, at, soft);
	vec2 part = texture(dye, at, soft).rg;
	vec3 tint = mix(mix(vec3(1.0), top_colour, part.r), hat_colour, part.g);
	float from_above = mix(1.0, mix(1.25, 0.30, smoothstep(0.15, 0.95, UV.y)), evening);
	ALBEDO = c.rgb * tint * light * gain * bright * from_above;
	ALPHA = c.a;
}
