shader_type spatial;
render_mode cull_disabled, unshaded;
varying float fold;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float swing = sin(TIME * 2.6 + root.x * 1.3 + root.z) * 0.5 + sin(TIME * 5.3 + root.x * 3.1) * 0.25;
	VERTEX.z += -VERTEX.y * swing * 0.8;
	VERTEX.x += VERTEX.y * sin(TIME * 3.7 + root.x * 2.0) * 0.15;
	fold = swing;
}

void fragment() {
	ALBEDO = COLOR.rgb * (1.0 + 0.35 * fold) * vec3(1.05, 0.90, 0.72);
}
