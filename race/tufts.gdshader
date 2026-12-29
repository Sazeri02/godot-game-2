shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, shadows_disabled;
// Grass that stays round the camera and stands on the hill. lie: height of the ground, one pixel a metre.
uniform sampler2D lie : filter_nearest, repeat_disable;
uniform sampler2D growth : filter_linear, repeat_disable; // red: how much grows, green: how straw-like
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 frame; // x and s of the first pixel, then size
uniform float patch_size = 34.0;
varying vec3 tone;

float ground_at(vec2 p) {
	vec2 q = vec2(p.x - frame.x, -p.y - frame.y);
	vec2 i = floor(q);
	vec2 f = q - i;
	ivec2 k = ivec2(clamp(i, vec2(0.0), frame.zw - 2.0));
	float a = texelFetch(lie, k, 0).r;
	float b = texelFetch(lie, k + ivec2(1, 0), 0).r;
	float c = texelFetch(lie, k + ivec2(0, 1), 0).r;
	float d = texelFetch(lie, k + ivec2(1, 1), 0).r;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec2 centre = CAMERA_POSITION_WORLD.xz + normalize(ahead.xz + vec2(0.0001)) * patch_size * 0.44;
	vec2 at = centre + mod(root.xz - centre, patch_size) - patch_size * 0.5;
	float gone = smoothstep(0.30, 0.5, length(at - centre) / patch_size);
	vec2 spot = vec2(at.x - frame.x, -at.y - frame.y) / frame.zw;
	vec3 grown = textureLod(growth, spot, 0.0).rgb;
	float big = textureLod(macro_tex, at * 0.009, 0.0).r;
	float mid = textureLod(macro_tex, at * 0.063, 0.0).r;
	float rank = smoothstep(0.45, 0.72, mid);
	float grow = (1.0 - gone) * smoothstep(0.25, 0.75, grown.r + (mid - 0.5) * 0.6) * (0.75 + 1.1 * rank);
	vec3 local = mat3(MODEL_MATRIX) * VERTEX * vec3(1.0, grow, 1.0);
	local.xz += vec2(0.8, 0.4) * (sin(TIME * 2.1 + at.x * 0.5 + at.y * 0.3) * 0.5 + 0.5) * local.y * 0.3;
	vec3 place = vec3(at.x, ground_at(at) - 0.01, at.y) + local * step(0.04, grow);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
	vec3 green = vec3(0.20, 0.225, 0.095);
	vec3 straw = vec3(0.40, 0.355, 0.225);
	float dry = clamp(smoothstep(0.40, 0.72, big * 0.6 + mid * 0.4) * 0.5 + 0.35 * step(0.6, fract(root.z * 5.71)) + grown.g + rank * 0.25, 0.0, 1.0);
	tone = mix(green, straw, dry) * mix(0.62, 1.25, COLOR.r) * (0.8 + 0.4 * fract(root.x * 7.13));
	tone += vec3(0.16, 0.15, 0.06) * COLOR.r * pow(max(dot(normalize(place - CAMERA_POSITION_WORLD), normalize(vec3(-0.57, 0.2, -0.68))), 0.0), 3.0);
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
