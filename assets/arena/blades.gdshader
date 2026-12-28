shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, shadows_disabled;
// A patch of short grass that stays under the camera: tufts wrap round as it moves.
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D shade_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform float patch_size = 26.0;
uniform vec3 tint : source_color = vec3(0.235, 0.335, 0.125);
varying vec3 tone;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec2 centre = CAMERA_POSITION_WORLD.xz + normalize(ahead.xz + vec2(0.0001)) * patch_size * 0.42;
	vec2 at = centre + mod(root.xz - centre, patch_size) - patch_size * 0.5;
	float gone = smoothstep(0.32, 0.5, length(at - centre) / patch_size);
	float wear = textureLod(wear_tex, at / vec2(80.0, 60.0) + 0.5, 1.0).r;
	float in_ring = step(abs(at.x), 39.8) * step(abs(at.y), 29.8);
	float grow = in_ring * (1.0 - gone) * (1.0 - smoothstep(0.25, 0.7, wear) * 0.85);
	vec3 local = mat3(MODEL_MATRIX) * VERTEX * vec3(1.0, grow, 1.0);
	local.xz += vec2(0.9, 0.3) * (sin(TIME * 1.7 + at.x * 0.7 + at.y * 0.4) * 0.5 + 0.4) * local.y * 0.25;
	vec3 place = vec3(at.x, -0.004, at.y) + local * step(0.03, grow);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
	float along = smoothstep(-0.12, 0.12, sin(at.x * 0.6283));
	float cross_way = smoothstep(-0.12, 0.12, sin(at.y * 0.6283));
	vec3 shade = textureLod(shade_tex, (at + vec2(100.0, 100.0)) / vec2(200.0, 160.0), 0.0).rgb * 1.15;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - vec3(at.x, 0.0, at.y));
	float through = pow(max(dot(-to_eye, normalize(vec3(-0.72, 0.2, 0.43))), 0.0), 3.0) * COLOR.r;
	float m = textureLod(macro_tex, at * 0.021, 0.0).r;
	tone = tint * mix(0.45, 1.25, COLOR.r) * (1.0 + (along - 0.5) * 0.30 + (cross_way - 0.5) * 0.14) * (0.8 + m * 0.4) * (0.85 + 0.3 * fract(root.x * 7.13)) * shade;
	tone += vec3(0.30, 0.36, 0.05) * through * shade;
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
