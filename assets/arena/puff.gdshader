shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Dust and loose earth hanging in the air: a soft ball broken up by noise. Particle colour carries the fade.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying flat vec2 offset;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	float turn = INSTANCE_CUSTOM.x;
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	vec2 corner = spin * VERTEX.xy * size;
	vec3 at = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * corner.x + INV_VIEW_MATRIX[1].xyz * corner.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	offset = vec2(turn * 1.37, turn * 0.71);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, UV * 0.55 + offset).r;
	float body = smoothstep(1.0, 0.1, r + (n - 0.5) * 1.1);
	ALBEDO = COLOR.rgb * (0.82 + 0.45 * n - 0.25 * (UV.y - 0.5));
	ALPHA = body * COLOR.a * smoothstep(1.0, 0.8, r);
}
