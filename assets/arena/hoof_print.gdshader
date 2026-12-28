shader_type spatial;
render_mode depth_draw_never, shadows_disabled, diffuse_lambert_wrap;
// One hoof print: a horseshoe pressed into sand, or turf cut up by a studded shoe.
uniform vec3 pressed : source_color = vec3(0.24, 0.20, 0.16);
uniform vec3 thrown : source_color = vec3(0.62, 0.55, 0.45);
uniform float ragged = 0.0; // 1 for a divot in turf
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying flat vec2 offset;
varying flat float depth;

// Height across the print: below zero is pressed in, above is pushed up.
float height(vec2 p, float n) {
	p.y *= 0.88;
	float r = length(p) + (n - 0.5) * (0.10 + 0.45 * ragged);
	float wall = exp(-pow((r - 0.52) * 7.0, 2.0)) * (1.0 - ragged * 0.6) * smoothstep(-0.75, -0.2, -p.y + 0.35);
	float floor_of = smoothstep(0.66, 0.40, r);
	float rim = exp(-pow((r - 0.76) * 8.0, 2.0));
	return -0.55 * floor_of - 0.45 * wall + 0.5 * rim;
}

void vertex() {
	offset = fract(MODEL_MATRIX[3].xz * 3.17);
	depth = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float n = texture(noise_tex, UV * 0.8 + offset).r;
	float h = height(p, n);
	vec2 slope = vec2(height(p + vec2(0.06, 0.0), n) - h, height(p + vec2(0.0, 0.06), n) - h) / 0.06;
	ALBEDO = mix(pressed, thrown, smoothstep(-0.25, 0.35, h)) * (0.7 + 0.6 * n);
	NORMAL = normalize(NORMAL - (TANGENT * slope.x - BINORMAL * slope.y) * 0.38 * depth);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	float far = 1.0 - smoothstep(16.0, 34.0, length(VERTEX));
	ALPHA = smoothstep(1.0, 0.72, length(p) + (n - 0.5) * 0.3) * depth * far * (0.45 + 0.55 * smoothstep(0.08, 0.35, abs(h)));
}
