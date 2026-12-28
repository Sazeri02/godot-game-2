shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Spectators rendered offline in a few poses. 0 to 17 sit (rest, clap, clap, cheer), 18 to 29 stand (rest, clap).
// INSTANCE_CUSTOM: person, a random number, brightness, mirrored.
uniform sampler2D sheet : source_color, filter_linear_mipmap;
uniform float clapping = 0.0; // share of people who clap
uniform float cheering = 0.0; // share of people with their arms up
uniform float gain = 1.3;
varying flat vec2 tile;
varying flat float bright;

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
}

void fragment() {
	vec4 c = texture(sheet, (tile + UV) / vec2(12.0, 8.0));
	ALBEDO = c.rgb * gain * bright;
	ALPHA = c.a;
}
