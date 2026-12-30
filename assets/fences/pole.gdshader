shader_type spatial;
// Painted rail: bands of white and one colour, scuffs, soft dirt toward the underside.
uniform vec3 accent : source_color = vec3(0.05, 0.13, 0.30);
uniform vec3 second : source_color = vec3(0.05, 0.13, 0.30);
uniform vec3 plain : source_color = vec3(0.906, 0.901, 0.880); // between the coloured bands
uniform float bands = 9.0;
uniform float half_width = 1.8;
uniform float plank = 0.0; // 1 = one long stripe instead of bands
uniform float half_height = 0.13;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform float luck = 0.5; // how this pole has been treated: bright and new at 0, sun-bleached and chipped at 1
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float along = (local.x + sin(atan(local.z, local.y) * 2.0 + luck * 20.0) * 0.012 + half_width) / (2.0 * half_width);
	float band = mod(floor(clamp(along, 0.0, 0.9999) * bands), 2.0);
	float stripe = step(abs(local.y), half_height * 0.38);
	float coloured = mix(band, stripe, plank);
	float w = texture(wear, vec2(local.x * 0.6 + luck * 7.0, atan(local.z, local.y) * 0.3 + luck * 3.0)).r;
	float chip = texture(wear, vec2(local.x * 2.6 - luck * 5.0, atan(local.z, local.y) * 0.55 + luck)).r;
	// White, colour, white, second colour, and so on along the rail; planks have a thin second line.
	float turn = mod(floor(clamp(along, 0.0, 0.9999) * bands), 4.0);
	vec3 ink = mix(accent, second, max(step(2.5, turn) * (1.0 - plank), 0.0));
	vec3 paint = mix(plain, ink, coloured);
	float line = step(half_height * 0.52, abs(local.y)) * step(abs(local.y), half_height * 0.68);
	paint = mix(paint, second, line * plank);
	// Bands were masked by hand, so the edges wander, and the sun has had the colour out of the old ones.
	paint = mix(paint, vec3(dot(paint, vec3(0.33)) * 0.8 + 0.14), 0.10 + luck * 0.34);
	float ends = smoothstep(0.80, 1.0, abs(local.x) / half_width);
	float middle = 1.0 - smoothstep(0.0, 0.55, abs(local.x) / half_width);
	float bare = smoothstep(0.76 - 0.10 * luck - 0.10 * ends - 0.05 * middle, 0.80 - 0.10 * luck - 0.10 * ends - 0.05 * middle, chip);
	// Knocks come in patches: most of a pole is still sound.
	bare *= smoothstep(0.50, 0.62, texture(wear, vec2(local.x * 0.21 + luck * 11.0, luck * 5.0)).r + ends * 0.12);
	paint = mix(paint, vec3(0.31, 0.235, 0.16), bare * 0.85);
	paint = mix(paint, vec3(0.24, 0.19, 0.12), smoothstep(0.50, 0.72, w) * (0.18 + 0.30 * luck));
	ALBEDO = paint * mix(0.86, 1.04, w);
	ROUGHNESS = mix(0.48, 0.75, w);
	SPECULAR = 0.5;
}
