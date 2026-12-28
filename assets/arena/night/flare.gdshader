shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Halo round a bank of lamps, or a camera flash in the crowd. INSTANCE_CUSTOM: size, strength, flash speed (0 is steady), a random number.
uniform vec3 tone : source_color = vec3(0.80, 0.90, 1.0);
varying flat float power;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 at = root + (INV_VIEW_MATRIX[0].xyz * (VERTEX.x) + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * INSTANCE_CUSTOM.x;
	at += normalize(CAMERA_POSITION_WORLD - root) * 0.8;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	power = INSTANCE_CUSTOM.y;
	if (INSTANCE_CUSTOM.z > 0.0) {
		float t = TIME * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.w * 50.0;
		float turn = fract(sin(floor(t) * 12.9898 + INSTANCE_CUSTOM.w * 78.233) * 43758.5453);
		power *= step(0.72, turn) * exp(-fract(t) * 14.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float halo = pow(max(1.0 - d, 0.0), 3.0) * 0.42 + exp(-d * d * 60.0) * 1.3;
	float streak = exp(-abs(p.y) * 60.0) * pow(max(1.0 - abs(p.x), 0.0), 4.0) * 0.5;
	ALBEDO = tone * (halo + streak) * power;
}
