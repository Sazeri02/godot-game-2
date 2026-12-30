shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Long cloths on the poles, stiff with cold. INSTANCE_CUSTOM is the colour.
varying flat vec3 dye;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float down = -VERTEX.y;
	VERTEX.z += sin(TIME * 1.9 + root.x + down * 1.3) * 0.05 * down + VERTEX.x * sin(TIME * 1.2 + root.x * 2.0) * 0.25;
	VERTEX.x += sin(TIME * 1.3 + root.x * 0.7) * 0.03 * down;
	dye = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = dye * (0.93 + 0.07 * sin(UV.x * 40.0));
	BACKLIGHT = dye * 0.5;
	ROUGHNESS = 1.0;
}
