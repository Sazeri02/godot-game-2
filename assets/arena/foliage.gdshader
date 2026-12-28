shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Tree leaves: cut-out cards, soft light through the leaves, slight breeze.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.05;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.5 + w.y * 0.7) * sway * clamp(VERTEX.y * 0.15, 0.0, 1.0);
	NORMAL = normalize(mix(NORMAL, normalize(VERTEX - vec3(0.0, 3.0, 0.0)), 0.75));
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	ALBEDO = t.rgb * tint;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = t.rgb * tint * 0.6;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
