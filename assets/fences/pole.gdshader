shader_type spatial;
// Painted rail: bands of white and one colour, scuffs, soft dirt toward the underside.
uniform vec3 accent : source_color = vec3(0.05, 0.13, 0.30);
uniform vec3 second : source_color = vec3(0.05, 0.13, 0.30);
uniform float bands = 9.0;
uniform float half_width = 1.8;
uniform float plank = 0.0; // 1 = one long stripe instead of bands
uniform float half_height = 0.13;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float along = (local.x + half_width) / (2.0 * half_width);
	float band = mod(floor(clamp(along, 0.0, 0.9999) * bands), 2.0);
	float stripe = step(abs(local.y), half_height * 0.38);
	float coloured = mix(band, stripe, plank);
	float w = texture(wear, vec2(local.x * 0.6, atan(local.z, local.y) * 0.3)).r;
	// White, colour, white, second colour, and so on along the rail; planks have a thin second line.
	float turn = mod(floor(clamp(along, 0.0, 0.9999) * bands), 4.0);
	vec3 ink = mix(accent, second, max(step(2.5, turn) * (1.0 - plank), 0.0));
	vec3 paint = mix(vec3(0.80, 0.79, 0.75), ink, coloured);
	float line = step(half_height * 0.52, abs(local.y)) * step(abs(local.y), half_height * 0.68);
	paint = mix(paint, second, line * plank);
	paint = mix(paint, vec3(0.42, 0.33, 0.24), smoothstep(0.66, 0.74, w) * 0.55);
	ALBEDO = paint * mix(0.86, 1.04, w);
	ROUGHNESS = mix(0.34, 0.6, w);
	SPECULAR = 0.5;
}
