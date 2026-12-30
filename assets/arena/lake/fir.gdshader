shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Spruces photographed by a mountain lake; each card turns to face the camera. INSTANCE_CUSTOM: which, mirrored, brightness.
uniform sampler2D firs : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec3 pick;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 to = normalize(CAMERA_POSITION_WORLD.xz - root.xz);
	vec3 at = root + vec3(to.y, 0.0, -to.x) * VERTEX.x * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	pick = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	vec4 c = texture(firs, vec2((pick.x + mix(UV.x, 1.0 - UV.x, pick.y)) / 4.0, UV.y));
	ALBEDO = mix(c.rgb * pick.z, vec3(0.50, 0.60, 0.74), 0.10);
	ALPHA = c.a * smoothstep(1.0, 0.95, UV.y);
}
