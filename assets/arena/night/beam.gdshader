shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// One widening shaft of light, always turned to face the camera round its own length.
instance uniform vec3 aim = vec3(0.0, -20.0, 0.0);
uniform vec3 tone : source_color = vec3(0.72, 0.84, 1.0);
uniform float strength = 0.22;

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 at = from + aim * VERTEX.y;
	vec3 side = normalize(cross(aim, CAMERA_POSITION_WORLD - at));
	at += side * VERTEX.x * mix(5.0, 24.0, VERTEX.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	UV = vec2(VERTEX.x * 2.0, VERTEX.y);
}

void fragment() {
	float across = pow(max(1.0 - UV.x * UV.x, 0.0), 2.0);
	float along = pow(max(1.0 - UV.y, 0.0), 1.6) * smoothstep(0.0, 0.03, UV.y);
	ALBEDO = tone * across * along * strength;
}
